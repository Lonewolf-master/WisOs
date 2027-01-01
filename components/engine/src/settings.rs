//! KDE's settings files and its programs: read by us, written by KDE's own writer.
// Not every program uses all of it.
#![allow(dead_code)]

use std::collections::HashMap;
use std::io::Read as _;
use std::path::Path;
use std::process::{Command, Stdio};
use std::sync::mpsc;
use std::time::Duration;
use std::{env, fs, thread};

pub type Settings = HashMap<(String, String), String>;

/// Whether it worked, and what it said. One that hangs is ended after eight seconds.
pub fn run(words: &[&str]) -> (bool, String) {
    wait(words, Duration::from_secs(8))
}

/// The same with another patience.
pub fn wait(words: &[&str], patience: Duration) -> (bool, String) {
    let Ok(mut child) = Command::new(words[0]).args(&words[1..]).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn() else {
        return (false, String::new());
    };
    let (tell, told) = mpsc::channel();
    if let Some(mut out) = child.stdout.take() {
        thread::spawn(move || {
            let mut text = Vec::new();
            let _ = out.read_to_end(&mut text);
            let _ = tell.send(String::from_utf8_lossy(&text).trim().to_owned());
        });
    }
    let text = told.recv_timeout(patience);
    if text.is_err() {
        let _ = child.kill();
    }
    let good = child.wait().is_ok_and(|done| done.success());
    (good && text.is_ok(), text.unwrap_or_default())
}

pub fn variable(name: &str, instead: &str) -> String {
    env::var(name).ok().filter(|one| !one.is_empty()).unwrap_or_else(|| instead.to_owned())
}

/// One settings file: first what the system says, then what the user changed.
pub fn read(name: &str) -> Settings {
    let system = variable("XDG_CONFIG_DIRS", "/etc/xdg");
    let home = variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", "")));
    let mut found = Settings::new();
    for folder in system.split(':').rev().chain([home.as_str()]) {
        let Ok(all) = fs::read(Path::new(folder).join(name)) else { continue };
        let mut group = String::new();
        for line in String::from_utf8_lossy(&all).lines() {
            if line.starts_with('[') {
                // [AC][Display] is a group inside a group.
                group = line.split('[').skip(1).filter_map(|one| one.split_once(']')).map(|one| one.0).collect::<Vec<_>>().join("/");
            } else if let Some((key, value)) = line.split_once('=') {
                let key = key.trim();
                // Name[de] is the same setting in a language.
                let key = if key.ends_with(']') { key.rfind('[').map_or(key, |at| &key[..at]) } else { key };
                found.insert((group.clone(), key.to_owned()), value.trim().to_owned());
            }
        }
    }
    found
}

pub fn setting<'a>(all: &'a Settings, group: &str, key: &str) -> Option<&'a str> {
    all.get(&(group.to_owned(), key.to_owned())).map(String::as_str)
}

/// "how" are further words for KDE's own writer, such as --notify.
pub fn write(how: &[&str], file: &str, group: &str, key: &str, value: &str) -> bool {
    let mut words = vec!["kwriteconfig6"];
    words.extend(how);
    words.extend(["--file", file]);
    for one in group.split('/') {
        words.extend(["--group", one]);
    }
    words.extend(["--key", key, value]);
    run(&words).0
}
