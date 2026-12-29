//! Shows Windows programs as ordinary windows.
//!
//!   windows-service serve        run the hidden Windows (started by systemd)
//!   windows-service run ID       start a program from the Start menu
//!   windows-service file PATH    open a file or an installer in Windows
//!   windows-service status       say what is happening
//!   windows-service leave        put Windows away, because the user signs out
//!   windows-service shutdown     shut Windows down completely
//!
//! Windows allows one connection at a time. So all programs share one: its
//! first program is our helper, which has no window and starts the others.

mod apps;
mod idle;
mod paths;
mod qmp;
mod serve;

use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::process::{Command, ExitCode};
use std::time::{Duration, Instant};

/// Where things are kept. The same places as in the `wistos-windows` script.
pub struct Places {
    /// Windows itself, its password and the list of its programs.
    pub home: PathBuf,
    /// Sockets, gone after signing out.
    pub run: PathBuf,
    /// Start menu entries of this user.
    pub entries: PathBuf,
    /// The user's own folder.
    pub user: PathBuf,
}

impl Places {
    fn find() -> Result<Self, String> {
        let user = PathBuf::from(std::env::var_os("HOME").ok_or("HOME is not set")?);
        let data = std::env::var_os("XDG_DATA_HOME").map_or_else(|| user.join(".local/share"), PathBuf::from);
        let run = std::env::var_os("XDG_RUNTIME_DIR").ok_or("XDG_RUNTIME_DIR is not set")?;
        Ok(Self {
            home: data.join("wistos/windows"),
            run: PathBuf::from(run).join("wistos-windows"),
            entries: data.join("applications"),
            user,
        })
    }

    pub fn socket(&self) -> PathBuf {
        self.run.join("service")
    }
}

/// Sends one request to the service, starting it when needed.
fn ask(places: &Places, request: &str, start: bool) -> Result<String, String> {
    let end = Instant::now() + Duration::from_secs(30);
    loop {
        match ask_once(places, request, start) {
            // It was just being saved. As soon as that is done, it can be woken.
            Err(why) if why == serve::AGAIN && Instant::now() < end => std::thread::sleep(Duration::from_millis(200)),
            answer => return answer,
        }
    }
}

fn ask_once(places: &Places, request: &str, start: bool) -> Result<String, String> {
    let deadline = Instant::now() + Duration::from_secs(15);
    let mut started = false;
    let mut stream = loop {
        match UnixStream::connect(places.socket()) {
            Ok(stream) => break stream,
            Err(_) if !start => return Ok("Windows is not running.".into()),
            Err(error) if Instant::now() > deadline => return Err(format!("Windows did not start: {error}")),
            Err(_) if !started => {
                started = true;
                let done = Command::new("systemctl")
                    .args(["--user", "start", "wistos-windows.service"])
                    .status();
                if !done.is_ok_and(|status| status.success()) {
                    return Err("The service for Windows programs could not be started.".into());
                }
            }
            Err(_) => std::thread::sleep(Duration::from_millis(100)),
        }
    };
    writeln!(stream, "{request}").map_err(|error| error.to_string())?;
    let mut answer = String::new();
    BufReader::new(stream).read_line(&mut answer).map_err(|error| error.to_string())?;
    match answer.trim_end_matches('\n').split_once('\t') {
        Some(("ok", text)) => Ok(text.into()),
        Some((_, text)) => Err(text.into()),
        None => Err("The service for Windows programs gave no answer.".into()),
    }
}

fn act() -> Result<String, String> {
    let places = Places::find()?;
    let words: Vec<String> = std::env::args().skip(1).collect();
    match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["serve"] => serve::serve(places).map(|()| String::new()),
        ["run", id] => ask(&places, &format!("run\t{id}"), true),
        ["file", path] => {
            let whole = std::fs::canonicalize(path).map_err(|error| format!("{path}: {error}"))?;
            let whole = whole
                .to_str()
                .filter(|text| !text.contains(['\t', '\n']))
                .ok_or("This file name cannot be used in Windows.")?;
            ask(&places, &format!("file\t{whole}"), true)
        }
        [word @ ("status" | "leave")] => ask(&places, word, false),
        // A saved Windows has to be woken first.
        ["shutdown"] => ask(&places, "shutdown", places.home.join("saved").exists()),
        _ => Err("Use: windows-service serve | run ID | file PATH | status | leave | shutdown".into()),
    }
}

fn main() -> ExitCode {
    match act() {
        Ok(text) => {
            if !text.is_empty() {
                println!("{text}");
            }
            ExitCode::SUCCESS
        }
        Err(why) => {
            eprintln!("{why}");
            ExitCode::FAILURE
        }
    }
}
