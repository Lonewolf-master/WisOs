//! The service: the hidden Windows, the one connection and the requests.

use crate::apps::{self, App};
use crate::idle::{free_memory, Policy, Power, Step};
use crate::{paths, qmp, Places};
use std::fs;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::TcpListener;
use std::os::unix::fs::PermissionsExt;
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::thread;
use std::time::{Duration, Instant};

/// The longest line accepted from Windows or from a request.
const LONGEST: u64 = 8192;
/// Signing out may not take longer than systemd allows.
const LEAVING: Duration = Duration::from_secs(75);
/// Requests kept while Windows starts.
const WAITING: usize = 50;

struct State {
    /// The serial line, from the moment the virtual PC exists.
    line: Option<UnixStream>,
    /// The line to the helper in Windows, once it has said hello.
    helper: Option<UnixStream>,
    waiting: Vec<String>,
    apps: Vec<App>,
    windows: usize,
    power: Power,
    /// When a program was last open or asked for.
    busy: Instant,
    /// The "opening" window is on the screen.
    opening: bool,
}

struct Service {
    places: Places,
    folders: Vec<(String, PathBuf)>,
    state: Mutex<State>,
    ended: AtomicBool,
}

impl Service {
    fn state(&self) -> MutexGuard<'_, State> {
        self.state.lock().unwrap_or_else(PoisonError::into_inner)
    }

    fn ended(&self) -> bool {
        self.ended.load(Ordering::SeqCst)
    }

    /// Hands a line to the helper, now or when it is there.
    fn send(&self, line: String) -> Result<(), String> {
        let mut state = self.state();
        if self.ended() {
            return Err(AGAIN.into());
        }
        state.busy = Instant::now();
        if state.power == Power::Paused {
            self.order("cont").map_err(|error| format!("Windows could not be woken: {error}"))?;
            state.power = Power::Running;
        }
        if let Some(helper) = state.helper.as_mut() {
            if writeln!(helper, "{line}").is_ok() {
                return Ok(());
            }
            state.helper = None;
        }
        if state.waiting.len() >= WAITING {
            return Err("Windows is not answering.".into());
        }
        state.waiting.push(line);
        Ok(())
    }

    fn order(&self, name: &str) -> io::Result<()> {
        qmp::simple(&self.places.run.join("qmp"), name).map(|_| ())
    }

    /// The helper is there: hands it everything that waited.
    fn ready(&self, line: Option<UnixStream>) {
        let mut state = self.state();
        state.helper = line;
        let waiting = std::mem::take(&mut state.waiting);
        drop(state);
        for line in waiting {
            let _ = self.send(line);
        }
    }

    /// Continues Windows from its saved state.
    ///
    /// The saved state fits the disk only as it was when saving. It is thrown
    /// away before Windows runs again, so it can never be loaded a second time
    /// onto a disk that has changed since, which would damage Windows.
    fn wake(&self, windows: &mut Child) -> io::Result<()> {
        let end = Instant::now() + Duration::from_secs(20);
        let qemu = self.places.run.join("qmp");
        while (!qemu.exists() || self.state().line.is_none()) && Instant::now() < end && windows.try_wait()?.is_none() {
            thread::sleep(Duration::from_millis(50));
        }
        let loaded = qmp::loaded(&qemu);
        fs::remove_file(self.places.home.join("saved"))?;
        fs::File::open(&self.places.home)?.sync_all()?;
        let open = self.places.home.join("open");
        let windows = fs::read_to_string(&open)
            .ok()
            .and_then(|count| count.trim().parse().ok())
            .unwrap_or(0);
        let _ = fs::remove_file(open);
        if let Err(error) = loaded {
            if windows > 0 {
                notify("Windows could not continue where it was. Work that was not saved may be lost.");
            }
            return Err(error);
        }
        self.order("cont")?;
        let mut state = self.state();
        state.power = Power::Running;
        state.windows = windows;
        state.busy = Instant::now();
        drop(state);
        // The helper is still running in there. It does not say hello again.
        let line = self.state().line.as_ref().and_then(|line| line.try_clone().ok());
        self.ready(line);
        Ok(())
    }

    /// Pauses Windows and later saves it, while no program is open.
    fn rest(&self, policy: Policy) {
        while !self.ended() {
            thread::sleep(Duration::from_secs(1));
            // Held all the time, so no program can be asked for half way.
            let mut state = self.state();
            if state.windows > 0 || (state.helper.is_none() && state.power == Power::Running) {
                state.busy = Instant::now();
                continue;
            }
            let free = free_memory(&fs::read_to_string("/proc/meminfo").unwrap_or_default());
            let done = match policy.step(state.power, state.busy.elapsed(), free) {
                Step::Nothing => Ok(()),
                Step::Pause => self.order("stop").map(|()| state.power = Power::Paused),
                Step::Save => self.save(0, Duration::from_secs(300)),
            };
            if let Err(error) = done {
                eprintln!("resting: {error}");
                // It stays as it is. Do not try again every second.
                state.busy = Instant::now();
            }
        }
    }

    /// Writes the paused Windows to disk and ends it. Call it with the state held.
    /// `windows`: how many programs are open in it.
    fn save(&self, windows: usize, longest: Duration) -> io::Result<()> {
        let home = &self.places.home;
        let (part, saved) = (home.join("saved.part"), home.join("saved"));
        enough_space(home)?;
        if windows > 0 {
            fs::write(home.join("open"), windows.to_string())?;
        }
        // Only a complete state gets the real name.
        let done = qmp::save(&self.places.run.join("qmp"), &part, longest)
            .and_then(|()| fs::File::open(&part)?.sync_all())
            .and_then(|()| fs::rename(&part, &saved))
            .and_then(|()| fs::File::open(home)?.sync_all());
        if done.is_err() {
            let _ = fs::remove_file(&part);
            let _ = fs::remove_file(&saved);
            let _ = fs::remove_file(home.join("open"));
            return done;
        }
        // From here on, this Windows must not run again.
        self.ended.store(true, Ordering::SeqCst);
        self.order("quit")
    }

    /// The state, once Windows has been read back completely.
    fn awake(&self) -> MutexGuard<'_, State> {
        loop {
            let state = self.state();
            if state.power != Power::Waking || self.ended() {
                return state;
            }
            drop(state);
            thread::sleep(Duration::from_millis(50));
        }
    }

    /// The user signs out. Open programs are saved as they are, so unsaved work
    /// is still there next time and nobody has to answer a question.
    fn leave(&self) -> Result<String, String> {
        let mut state = self.awake();
        if state.helper.is_some() && state.power != Power::Stopping {
            match self.order("stop").and_then(|()| self.save(state.windows, LEAVING)) {
                Ok(()) => return Ok(String::new()),
                Err(error) => eprintln!("saving: {error}"),
            }
        }
        self.shut_down(&mut state)
    }

    fn shut_down(&self, state: &mut State) -> Result<String, String> {
        let failed = |error: io::Error| error.to_string();
        state.power = Power::Stopping;
        self.order("cont").map_err(failed)?;
        self.order("system_powerdown").map_err(failed)?;
        Ok(String::new())
    }

    /// Answers one request from a program on this PC.
    fn answer(self: &Arc<Self>, request: &str) -> Result<String, String> {
        match request.split_once('\t').unwrap_or((request, "")) {
            ("run", key) => {
                let app = self.state().apps.iter().find(|app| app.key() == key).cloned();
                let app = app.ok_or("This program is no longer in Windows.")?;
                self.tell_when_slow(&app.name);
                self.send(format!("run\t{}", app.id))?;
                Ok(String::new())
            }
            ("file", path) => {
                let path = Path::new(path);
                let name = paths::in_windows(path, &self.folders).ok_or_else(|| {
                    let names: Vec<_> = self.folders.iter().map(|(name, _)| name.as_str()).collect();
                    format!(
                        "Windows programs can only open files in these folders: {}. Move the file there first.",
                        names.join(", ")
                    )
                })?;
                self.tell_when_slow(&path.file_name().unwrap_or_default().to_string_lossy());
                self.send(format!("open\t{name}"))?;
                Ok(String::new())
            }
            ("leave", _) => self.leave(),
            ("shutdown", _) => self.shut_down(&mut self.awake()),
            ("status", _) => {
                let state = self.state();
                Ok(match (&state.helper, state.power) {
                    (_, Power::Paused) => "Windows is paused, because none of its programs is open.".into(),
                    (None, _) => "Windows is starting.".into(),
                    (Some(_), _) => format!("Windows is running, with {} open programs.", state.windows),
                })
            }
            _ => Err("Unknown request.".into()),
        }
    }

    /// The first program takes a while, because Windows has to start.
    fn tell_when_slow(self: &Arc<Self>, name: &str) {
        let mut state = self.state();
        if state.helper.is_some() || state.opening {
            return;
        }
        state.opening = true;
        let text = format!("Opening {name}. The first one takes a little longer.");
        let service = self.clone();
        thread::spawn(move || service.show_opening(&text));
    }

    /// Shows KDE's own progress window until the program is there.
    fn show_opening(&self, text: &str) {
        let shown = Command::new("kdialog")
            .args(["--title", "Windows programs", "--progressbar", text, "0"])
            .output();
        let (start, mut answered) = (Instant::now(), None);
        while !self.ended() && start.elapsed() < Duration::from_secs(300) {
            thread::sleep(Duration::from_millis(200));
            let state = self.state();
            if !state.opening {
                break;
            }
            // A program can also start without a new window. Do not wait for ever.
            if state.helper.is_some() && answered.get_or_insert_with(Instant::now).elapsed() > Duration::from_secs(20) {
                break;
            }
        }
        self.state().opening = false;
        // kdialog answers with where its window can be reached: a name and a path.
        let place = shown
            .map(|out| String::from_utf8_lossy(&out.stdout).trim().to_string())
            .unwrap_or_default();
        if let Some((name, path)) = place.split_once(' ') {
            let _ = Command::new("busctl")
                .args(["--user", "call", name, path, "org.kde.kdialog.ProgressDialog", "close"])
                .status();
        }
    }

    /// Handles one line from inside Windows. Nothing in it is trusted.
    fn hear(&self, line: &str, new: &mut Vec<App>, stream: &UnixStream) {
        match line.split_once('\t').unwrap_or((line, "")) {
            // Said every few seconds, because one can get lost.
            ("hello", "1") => {
                self.ready(stream.try_clone().ok());
            }
            ("app", rest) if new.len() < 1000 => new.extend(App::parse(rest)),
            ("apps-end", _) => {
                let list = std::mem::take(new);
                if let Err(error) = apps::save(&list, &self.places.home.join("apps"), &self.places.entries) {
                    eprintln!("Start menu entries: {error}");
                }
                self.state().apps = list;
            }
            ("windows", count) => {
                let mut state = self.state();
                let count = count.parse().unwrap_or(0);
                if count > state.windows {
                    state.opening = false;
                }
                // Said every few seconds, so the same "none" again is no activity.
                if count > 0 || count != state.windows {
                    state.busy = Instant::now();
                }
                state.windows = count;
            }
            ("failed", why) => {
                let why: String = why.chars().filter(|c| !c.is_control()).take(200).collect();
                eprintln!("Windows: {why}");
                self.state().opening = false;
                notify("Windows could not open that program.");
            }
            _ => {}
        }
    }

    /// Listens to the helper for as long as Windows runs.
    fn listen(&self) {
        while !self.ended() {
            let Ok(stream) = UnixStream::connect(self.places.run.join("helper")) else {
                thread::sleep(Duration::from_millis(200));
                continue;
            };
            let Ok(copy) = stream.try_clone() else { continue };
            self.state().line = stream.try_clone().ok();
            let mut reader = BufReader::new(copy);
            let mut new = Vec::new();
            while let Ok(Some(line)) = read_line(&mut reader) {
                self.hear(&line, &mut new, &stream);
            }
            let mut state = self.state();
            state.helper = None;
            state.line = None;
        }
    }

    /// Keeps the connection that brings the program windows here.
    fn show(&self, port: u16) {
        while !self.ended() {
            match self.connect(port) {
                Ok(mut viewer) => {
                    while !self.ended() && matches!(viewer.try_wait(), Ok(None)) {
                        thread::sleep(Duration::from_millis(500));
                    }
                    let _ = viewer.kill();
                    let _ = viewer.wait();
                }
                Err(error) => eprintln!("connection: {error}"),
            }
            // While Windows is still starting, this simply fails and tries again.
            thread::sleep(Duration::from_secs(2));
        }
    }

    fn connect(&self, port: u16) -> io::Result<Child> {
        let password = fs::read_to_string(self.places.home.join("password"))?;
        let mut options = vec![
            format!("/v:127.0.0.1:{port}"),
            "/u:WistOS".into(),
            format!("/p:{}", password.trim()),
            // Windows makes its own certificate; it is remembered per port.
            "/cert:tofu".into(),
            "/sec:nla".into(),
            // Headless: PowerShell alone would show an empty black window.
            r"/app:program:C:\Windows\System32\conhost.exe,cmd:--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\ProgramData\WistOS\helper.ps1".into(),
            "+clipboard".into(),
            "/sound:sys:pulse".into(),
            "/network:lan".into(),
            "/log-level:WARN".into(),
        ];
        options.extend(
            self.folders
                .iter()
                .map(|(name, folder)| format!("/drive:{name},{}", folder.display())),
        );
        // The password goes in through a pipe. On the command line, every
        // program on this PC could read it.
        let mut viewer = Command::new("xfreerdp3").arg("/args-from:stdin").stdin(Stdio::piped()).spawn()?;
        if let Some(mut input) = viewer.stdin.take() {
            writeln!(input, "{}", options.join("\n"))?;
        }
        Ok(viewer)
    }
}

/// One line, or None at the end. A line that never ends is an error.
fn read_line(reader: &mut impl BufRead) -> io::Result<Option<String>> {
    let mut bytes = Vec::new();
    reader.take(LONGEST).read_until(b'\n', &mut bytes)?;
    if bytes.is_empty() {
        return Ok(None);
    }
    if bytes.last() != Some(&b'\n') && bytes.len() as u64 >= LONGEST {
        return Err(io::Error::new(io::ErrorKind::InvalidData, "line too long"));
    }
    Ok(Some(String::from_utf8_lossy(&bytes).trim_end_matches(['\r', '\n']).to_string()))
}

/// Saving needs as much space as Windows has memory, at most. Leave the user 4 GB.
fn enough_space(folder: &Path) -> io::Result<()> {
    let answer = Command::new("df").args(["--output=avail", "-k"]).arg(folder).output()?;
    let free: u64 = String::from_utf8_lossy(&answer.stdout)
        .lines()
        .last()
        .and_then(|line| line.trim().parse().ok())
        .unwrap_or(0);
    // The script notes how much memory it gave: "megabytes processors".
    let size = fs::read_to_string(folder.join("size")).unwrap_or_default();
    let memory: u64 = size.split_whitespace().next().and_then(|word| word.parse().ok()).unwrap_or(8192);
    if free < (memory + 4096) * 1024 {
        return Err(io::Error::other("not enough free space"));
    }
    Ok(())
}

fn notify(text: &str) {
    let shown = Command::new("kdialog")
        .args(["--title", "Windows programs", "--passivepopup", text, "6"])
        .spawn();
    if let Ok(mut shown) = shown {
        thread::spawn(move || shown.wait());
    }
}

/// The answer when Windows is just being saved: the request must be made anew.
pub const AGAIN: &str = "again";

fn start_windows(port: u16) -> Result<Child, String> {
    Command::new("wistos-windows")
        .arg("hidden")
        .env("WISTOS_WINDOWS_PORT", port.to_string())
        .spawn()
        .map_err(|error| error.to_string())
}

pub fn serve(places: Places) -> Result<(), String> {
    let text = |error: io::Error| error.to_string();
    if !fs::read_to_string(places.home.join("setup.log"))
        .unwrap_or_default()
        .contains("wistos-ready")
    {
        return Err("Windows is not installed yet.".into());
    }
    fs::create_dir_all(&places.run).map_err(text)?;
    fs::set_permissions(&places.run, fs::Permissions::from_mode(0o700)).map_err(text)?;
    if UnixStream::connect(places.socket()).is_ok() {
        return Err("The service is already running.".into());
    }
    let _ = fs::remove_file(places.socket());
    for old in [places.run.join("helper"), places.run.join("qmp"), places.home.join("saved.part")] {
        let _ = fs::remove_file(old);
    }
    let saved = places.home.join("saved").exists();
    let listener = UnixListener::bind(places.socket()).map_err(text)?;

    // A free port on this PC only. Two users can run Windows at the same time.
    let port = TcpListener::bind("127.0.0.1:0")
        .and_then(|free| free.local_addr())
        .map_err(text)?
        .port();
    let mut windows = start_windows(port)?;

    let list = fs::read_to_string(places.home.join("folders")).ok();
    let service = Arc::new(Service {
        folders: paths::shared(&places.user, list.as_deref()),
        state: Mutex::new(State {
            line: None,
            helper: None,
            waiting: Vec::new(),
            apps: apps::load(&places.home.join("apps")),
            windows: 0,
            power: if saved { Power::Waking } else { Power::Running },
            busy: Instant::now(),
            opening: false,
        }),
        ended: AtomicBool::new(false),
        places,
    });
    let (listen, show, requests) = (service.clone(), service.clone(), service.clone());
    thread::spawn(move || listen.listen());
    let show = thread::spawn(move || show.show(port));
    thread::spawn(move || {
        for stream in listener.incoming().flatten() {
            let service = requests.clone();
            thread::spawn(move || {
                let _ = stream.set_read_timeout(Some(Duration::from_secs(5)));
                if let Ok(Some(request)) = read_line(&mut BufReader::new(&stream)) {
                    let (word, text) = match service.answer(&request) {
                        Ok(text) => ("ok", text),
                        Err(why) => ("failed", why),
                    };
                    let _ = writeln!(&stream, "{word}\t{text}");
                }
            });
        }
    });

    if saved {
        if let Err(error) = service.wake(&mut windows) {
            // The user was told if programs were open in it.
            eprintln!("continuing: {error}");
            let _ = windows.kill();
            let _ = windows.wait();
            let _ = fs::remove_file(service.places.run.join("qmp"));
            windows = start_windows(port)?;
            service.state().power = Power::Running;
        }
    }
    let choice = fs::read_to_string(service.places.home.join("idle")).ok();
    if let Some(policy) = Policy::read(choice.as_deref()) {
        let rest = service.clone();
        thread::spawn(move || rest.rest(policy));
    }

    let status = windows.wait().map_err(text)?;
    service.ended.store(true, Ordering::SeqCst);
    let _ = show.join();
    let _ = fs::remove_file(service.places.socket());
    if status.success() {
        Ok(())
    } else {
        Err("Windows stopped with an error.".into())
    }
}
