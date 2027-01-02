//! Alarms, timers and the time elsewhere, for Wis Clock.
//!
//!   shell-alarm list                          {"alarms": [...], "timers": [...]}
//!   shell-alarm add HH:MM DAYS [NAME]         DAYS: "once", or days such as Mon,Tue
//!   shell-alarm on|off|remove ID
//!   shell-alarm timer SECONDS [NAME]          rings after that time
//!   shell-alarm stop ID                       ends a timer that still runs
//!   shell-alarm zones [NAME...]               minutes from UTC now; without names, which there are
//!   shell-alarm ring ID                       started by systemd
//!
//! Linux's own timekeeper, systemd, wakes this up, so it rings with the window closed and
//! after a restart. It cannot ring while the PC sleeps or is off.
mod json;
mod settings;

use json::{Value, quoted};
use settings::{run, variable};
use std::fs::{self, File};
use std::io::{self, Read as _};
use std::path::{Path, PathBuf};
use std::process::{self, Command, ExitCode, Stdio};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use std::{env, thread};

const DAYS: [&str; 7] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
const SOUND: &str = "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga";
const ZONES: &str = "/usr/share/zoneinfo";
/// A timer that is due rings late when the PC slept, so it is kept this long, in seconds.
const LATE: f64 = 86400.0;

struct Alarm {
    id: String,
    time: String,
    days: Vec<String>,
    name: String,
    on: bool,
}

struct Timer {
    id: String,
    name: String,
    end: f64,
    all: f64,
}

#[derive(Default)]
struct Everything {
    alarms: Vec<Alarm>,
    timers: Vec<Timer>,
}

fn now() -> f64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0.0, |one| one.as_secs_f64())
}

fn config() -> PathBuf {
    variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", ""))).into()
}

fn load() -> Everything {
    let Some(all) = fs::read_to_string(config().join("wisos-alarms.json")).ok().and_then(|text| json::read(&text)) else { return Everything::default() };
    let text = |one: &Value, key: &str| one.get(key).text().to_owned();
    let number = |one: &Value, key: &str| if let Value::Number(number) = one.get(key) { *number } else { 0.0 };
    Everything {
        alarms: all.get("alarms").list().iter().map(|one| Alarm {
            id: text(one, "id"), time: text(one, "time"), days: one.get("days").list().iter().map(|day| day.text().to_owned()).collect(), name: text(one, "name"), on: one.get("on") == &Value::Bool(true),
        }).collect(),
        timers: all.get("timers").list().iter().map(|one| Timer { id: text(one, "id"), name: text(one, "name"), end: number(one, "end"), all: number(one, "all") }).filter(|one| one.end > now() - LATE).collect(),
    }
}

impl Everything {
    fn shown(&self) -> String {
        let alarms: Vec<String> = self.alarms.iter().map(|one| {
            let days: Vec<String> = one.days.iter().map(|day| quoted(day)).collect();
            format!("{{\"id\":{},\"time\":{},\"days\":[{}],\"name\":{},\"on\":{}}}", quoted(&one.id), quoted(&one.time), days.join(","), quoted(&one.name), one.on)
        }).collect();
        let timers: Vec<String> = self.timers.iter().map(|one| format!("{{\"id\":{},\"name\":{},\"end\":{},\"all\":{}}}", quoted(&one.id), quoted(&one.name), one.end, one.all)).collect();
        format!("{{\"alarms\":[{}],\"timers\":[{}]}}", alarms.join(","), timers.join(","))
    }

    fn save(&self) -> bool {
        let folder = config();
        let beside = folder.join(format!("wisos-alarms.{}", process::id()));
        let done = fs::create_dir_all(&folder).and_then(|()| fs::write(&beside, self.shown() + "\n")).and_then(|()| fs::rename(&beside, folder.join("wisos-alarms.json")));
        if done.is_err() {
            let _ = fs::remove_file(beside);
        }
        done.is_ok()
    }
}

fn systemctl(words: &[&str]) -> bool {
    run(&[&["systemctl", "--user"], words].concat()).0
}

fn date(words: &[&str]) -> String {
    run(&[&["date"], words].concat()).1
}

fn when(alarm: &Alarm) -> String {
    if !alarm.days.is_empty() {
        return format!("{} *-*-* {}:00", alarm.days.join(","), alarm.time);
    }
    // Once: the next time the clock shows this.
    let day = if alarm.time > date(&["+%H:%M"]) { date(&["+%F"]) } else { date(&["--date", &format!("@{:.0}", now() + 86400.0), "+%F"]) };
    format!("{day} {}:00", alarm.time)
}

fn switch(alarm: &mut Alarm, on: bool) -> bool {
    alarm.on = on;
    let name = format!("wisos-alarm-{}.timer", alarm.id);
    let units = config().join("systemd/user");
    if !on {
        systemctl(&["disable", "--now", &name]);
        let gone = fs::remove_file(units.join(name));
        systemctl(&["daemon-reload"]);
        return gone.is_ok() || gone.is_err_and(|error| error.kind() == io::ErrorKind::NotFound);
    }
    let text = format!("[Unit]\nDescription=Alarm of Wis Clock\n[Timer]\nOnCalendar={}\nAccuracySec=1s\nUnit=wisos-alarm@{}.service\n[Install]\nWantedBy=timers.target\n", when(alarm), alarm.id);
    fs::create_dir_all(&units).and_then(|()| fs::write(units.join(&name), text)).is_ok() && systemctl(&["daemon-reload"]) && systemctl(&["enable", "--now", &name])
}

/// It stands in a message and in a file of ours, never in a command.
fn words_of(name: &str) -> String {
    name.replace(|sign: char| sign.is_control(), " ").trim().chars().take(80).collect()
}

fn new_id() -> Option<String> {
    let mut four = [0; 4];
    File::open("/dev/urandom").and_then(|mut file| file.read_exact(&mut four)).ok()?;
    Some(format!("{:08x}", u32::from_be_bytes(four)))
}

fn ring(id: &str) -> bool {
    let mut all = load();
    let (title, kind) = if let Some(place) = all.timers.iter().position(|one| one.id == id) {
        let timer = all.timers.remove(place);
        all.save();
        (if timer.name.is_empty() { "The time is up".to_owned() } else { timer.name }, "Timer".to_owned())
    } else if let Some(alarm) = all.alarms.iter_mut().find(|one| one.id == id) {
        let said = (if alarm.name.is_empty() { alarm.time.clone() } else { alarm.name.clone() }, format!("Alarm, {}", alarm.time));
        if alarm.days.is_empty() {
            switch(alarm, false);
            all.save();
        }
        said
    } else {
        return false;
    };
    let message = Command::new("notify-send").args(["--app-name=Clock", "--icon=wisos-clock", "--urgency=critical", "--wait", "--action=stop=Stop", "--action=later=5 minutes more", "--", &title, &kind]).stdout(Stdio::piped()).spawn();
    let patience = variable("WISOS_RING", "180").parse().unwrap_or(180);
    let begin = Instant::now();
    let mut message = message.ok();
    // Also without a message: the sound is what wakes somebody.
    while begin.elapsed() < Duration::from_secs(patience) && message.as_mut().is_none_or(|one| matches!(one.try_wait(), Ok(None))) {
        if !Command::new("pw-play").arg(SOUND).stdout(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|done| done.success()) {
            thread::sleep(Duration::from_secs(1));
        }
    }
    let Some(mut message) = message else { return false };
    if matches!(message.try_wait(), Ok(None)) {
        // Nobody was there. The message stays in the list; only the sound ends.
        let _ = message.kill();
        let _ = message.wait();
        return true;
    }
    let mut answer = String::new();
    let _ = message.stdout.take().map(|mut out| out.read_to_string(&mut answer));
    answer.trim() != "later" || start_timer(300, &title)
}

fn start_timer(seconds: u32, name: &str) -> bool {
    let (Some(id), Ok(program)) = (new_id(), env::current_exe()) else { return false };
    let mut all = load();
    all.timers.push(Timer { id: id.clone(), name: words_of(name), end: now() + f64::from(seconds), all: f64::from(seconds) });
    all.save() && run(&["systemd-run", "--user", "--quiet", "--collect", &format!("--unit=wisos-timer-{id}"), &format!("--on-active={seconds}"), "--timer-property=AccuracySec=200ms", &program.to_string_lossy(), "ring", &id]).0
}

/// "Region/City"; what has no region is an old name.
fn cities(folder: &Path, before: &str, found: &mut Vec<String>) {
    for one in fs::read_dir(folder).into_iter().flatten().flatten() {
        let name = format!("{before}{}", one.file_name().to_string_lossy());
        if one.path().is_dir() {
            if !["Etc", "SystemV", "US", "posix", "right"].contains(&name.as_str()) {
                cities(&one.path(), &format!("{name}/"), found);
            }
        } else if !before.is_empty() {
            found.push(name);
        }
    }
}

fn zones(names: &[&str]) -> String {
    if names.is_empty() {
        let mut found = Vec::new();
        cities(Path::new(ZONES), "", &mut found);
        found.sort();
        return format!("[{}]", found.iter().map(|one| quoted(one)).collect::<Vec<_>>().join(","));
    }
    let found: Vec<String> = names.iter().filter_map(|name| {
        let known = name.chars().all(|one| one.is_ascii_alphanumeric() || "/_+-".contains(one)) && !name.starts_with('/') && Path::new(ZONES).join(name).is_file();
        // Such as +0530. An unknown name would quietly give the time of London.
        let said = known.then(|| Command::new("date").arg("+%z").env("TZ", name).output().ok())??.stdout;
        let all: i32 = String::from_utf8(said).ok()?.trim().parse().ok()?;
        Some(format!("{}:{}", quoted(name), all / 100 * 60 + all % 100))
    }).collect();
    format!("{{{}}}", found.join(","))
}

fn is_time(text: &str) -> bool {
    let part = |from: usize, most: u32| text.get(from..from + 2).filter(|one| one.bytes().all(|sign| sign.is_ascii_digit())).and_then(|one| one.parse().ok()).is_some_and(|one: u32| one < most);
    text.len() == 5 && part(0, 24) && text.get(2..3) == Some(":") && part(3, 60)
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    Some(match *words {
        ["list"] => {
            let mut all = load();
            all.timers.retain(|one| one.end > now() - 5.0);
            println!("{}", all.shown());
            true
        }
        ["zones", ref names @ ..] => {
            println!("{}", zones(names));
            true
        }
        ["add", at, days, ref name @ ..] if is_time(at) && name.len() < 2 => {
            let asked: Vec<&str> = if days == "once" { Vec::new() } else { days.split(',').collect() };
            if !asked.iter().all(|one| DAYS.contains(one)) {
                return None;
            }
            let Some(id) = new_id() else { return Some(false) };
            let mut alarm = Alarm { id, time: at.into(), days: DAYS.iter().filter(|one| asked.contains(one)).map(|one| (*one).into()).collect(), name: words_of(name.first().unwrap_or(&"")), on: true };
            let good = switch(&mut alarm, true);
            let mut all = load();
            all.alarms.push(alarm);
            all.alarms.sort_by(|one, other| one.time.cmp(&other.time));
            all.save() && good
        }
        [what @ ("on" | "off" | "remove"), id] => {
            let mut all = load();
            let Some(place) = all.alarms.iter().position(|one| one.id == id) else { return Some(false) };
            let good = switch(&mut all.alarms[place], what == "on");
            if what == "remove" {
                all.alarms.remove(place);
            }
            all.save() && good
        }
        ["timer", seconds, ref name @ ..] if name.len() < 2 && seconds.bytes().all(|one| one.is_ascii_digit()) => {
            let seconds = seconds.parse().ok().filter(|one| (1..=359_999).contains(one))?;
            start_timer(seconds, name.first().unwrap_or(&""))
        }
        ["stop", id] if id.len() == 8 && id.bytes().all(|one| one.is_ascii_hexdigit()) => {
            let mut all = load();
            all.timers.retain(|one| one.id != id);
            all.save() && systemctl(&["stop", &format!("wisos-timer-{id}.timer")])
        }
        ["ring", id] => ring(id),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => ExitCode::FAILURE,
        None => {
            eprintln!("Usage: shell-alarm list | add HH:MM once|DAYS [NAME] | on|off|remove ID | timer SECONDS [NAME] | stop ID | zones [NAME...] | ring ID");
            ExitCode::from(2)
        }
    }
}
