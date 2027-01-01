//! Notes and tasks: plain text files in Documents/Notes, readable without this program.
//!
//!   shell-notes list                    all notes, newest first, as JSON
//!   shell-notes read NAME               {"text", "stamp"}
//!   shell-notes write NAME STAMP        saves what comes in; STAMP is the one that was read
//!   shell-notes new NAME | rename NAME NEW | bin NAME
//!   shell-notes tasks                   every line "- [ ] ..." of all notes
//!   shell-notes tick NAME LINE TEXT     ticks a task, or opens it again
mod json;
mod saving;

use json::quoted;
use saving::{save, stamp};
use std::fs::{self, OpenOptions, Permissions};
use std::io::{self, Read as _, Write as _};
use std::os::unix::ffi::OsStrExt as _;
use std::os::unix::fs::{DirBuilderExt as _, PermissionsExt as _};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::time::UNIX_EPOCH;
use std::{env, str};

enum Trouble {
    /// These are no words of ours.
    Words,
    /// There is one already, or it changed meanwhile.
    Changed,
    Disk(io::Error),
}

impl From<io::Error> for Trouble {
    fn from(error: io::Error) -> Self {
        Self::Disk(error)
    }
}

type Answer = Result<String, Trouble>;

fn variable(name: &str) -> Option<PathBuf> {
    env::var_os(name).filter(|one| !one.is_empty()).map(PathBuf::from)
}

fn home() -> PathBuf {
    variable("HOME").unwrap_or_default()
}

fn folder() -> PathBuf {
    variable("WISOS_NOTES").unwrap_or_else(|| {
        let asked = Command::new("xdg-user-dir").arg("DOCUMENTS").output().ok().and_then(|one| String::from_utf8(one.stdout).ok()).unwrap_or_default();
        let documents = asked.trim_end_matches('\n');
        if documents.is_empty() { home().join("Documents") } else { documents.into() }.join("Notes")
    })
}

fn note(name: &str) -> Result<PathBuf, Trouble> {
    if name.is_empty() || name.contains(['/', '\0']) || name.starts_with('.') || name.len() > 200 {
        return Err(Trouble::Words);
    }
    Ok(folder().join(format!("{name}.md")))
}

/// This name, or with a number behind it when there is one already.
fn free(name: &str) -> Result<PathBuf, Trouble> {
    let (mut path, mut count) = (note(name)?, 2);
    while path.exists() {
        path = note(&format!("{name} {count}"))?;
        count += 1;
    }
    Ok(path)
}

fn name_of(path: &Path) -> String {
    quoted(&path.file_stem().unwrap_or_default().to_string_lossy())
}

/// What is written in a note is nobody else's business, so a new one is only the user's.
fn put(path: &Path, text: &[u8]) -> io::Result<()> {
    fs::create_dir_all(folder())?;
    let new = !path.exists();
    save(path, text)?;
    if new { fs::set_permissions(path, Permissions::from_mode(0o600)) } else { Ok(()) }
}

/// The line as its three parts: what stands before the sign, the sign, and the text of the task.
fn task(line: &str) -> Option<(&str, char, &str)> {
    let start = line.trim_start();
    let rest = start.strip_prefix("- [").or_else(|| start.strip_prefix("* ["))?;
    let sign = rest.chars().next().filter(|one| [' ', 'x', 'X'].contains(one))?;
    let words = rest[1..].strip_prefix("] ")?;
    Some((&line[..line.len() - rest.len()], sign, words))
}

fn when(path: &Path) -> u128 {
    fs::metadata(path).and_then(|one| one.modified()).ok().and_then(|one| one.duration_since(UNIX_EPOCH).ok()).map_or(0, |one| one.as_nanos())
}

/// Newest first. One that cannot be read is left out.
fn everything() -> Vec<(PathBuf, String)> {
    let mut all: Vec<(u128, PathBuf, String)> = fs::read_dir(folder()).into_iter().flatten().flatten().map(|one| one.path())
        .filter(|path| path.extension().is_some_and(|one| one == "md") && !path.file_name().unwrap_or_default().as_bytes().starts_with(b".") && path.is_file())
        .filter_map(|path| Some((when(&path), String::from_utf8_lossy(&fs::read(&path).ok()?).into_owned(), path))).map(|(time, text, path)| (time, path, text)).collect();
    all.sort_by(|one, other| other.0.cmp(&one.0).then_with(|| one.1.cmp(&other.1)));
    all.into_iter().map(|(_, path, text)| (path, text)).collect()
}

/// The day and time as the bin of the desktop wants them, here where the PC is.
fn now() -> String {
    Command::new("date").arg("+%Y-%m-%dT%H:%M:%S").output().ok().and_then(|one| String::from_utf8(one.stdout).ok()).map(|one| one.trim().to_owned()).unwrap_or_default()
}

fn bin(path: &Path) -> io::Result<()> {
    let trash = variable("XDG_DATA_HOME").unwrap_or_else(|| home().join(".local/share")).join("Trash");
    for part in ["files", "info"] {
        fs::DirBuilder::new().recursive(true).mode(0o700).create(trash.join(part))?;
    }
    let name = path.file_stem().unwrap_or_default().to_string_lossy().into_owned();
    let address: String = path.as_os_str().as_bytes().iter().map(|one| if one.is_ascii_alphanumeric() || b"/-_.~".contains(one) { char::from(*one).to_string() } else { format!("%{one:02X}") }).collect();
    let mut count = 1;
    loop {
        let kept = if count == 1 { format!("{name}.md") } else { format!("{name} {count}.md") };
        let (to, info) = (trash.join("files").join(&kept), trash.join("info").join(format!("{kept}.trashinfo")));
        count += 1;
        if to.exists() {
            continue;
        }
        // Whoever makes this file first has the name.
        let mut file = match OpenOptions::new().write(true).create_new(true).open(&info) {
            Err(error) if error.kind() == io::ErrorKind::AlreadyExists => continue,
            file => file?,
        };
        let done = write!(file, "[Trash Info]\nPath={address}\nDeletionDate={}\n", now()).and_then(|()| fs::rename(path, &to).or_else(|error| {
            // Documents may lie on another disk.
            if error.kind() == io::ErrorKind::CrossesDevices { fs::copy(path, &to).and_then(|_| fs::remove_file(path)) } else { Err(error) }
        }));
        if done.is_err() {
            let _ = fs::remove_file(info);
        }
        return done;
    }
}

fn run(words: &[&str]) -> Answer {
    Ok(match *words {
        ["list"] => {
            let all: Vec<String> = everything().iter().map(|(path, text)| {
                let open = text.lines().filter(|line| task(line).is_some_and(|one| one.1 == ' ')).count();
                let begin: String = text.chars().take(4000).collect();
                format!("{{\"name\":{},\"changed\":{},\"text\":{},\"open\":{open}}}", name_of(path), when(path) / 1_000_000, quoted(&begin))
            }).collect();
            format!("[{}]", all.join(","))
        }
        ["read", name] => {
            let path = note(name)?;
            let seen = stamp(&path);
            format!("{{\"text\":{},\"stamp\":{}}}", quoted(&String::from_utf8_lossy(&fs::read(&path)?)), quoted(&seen))
        }
        ["write", name, seen] => {
            let mut text = Vec::new();
            io::stdin().read_to_end(&mut text)?;
            let mut path = note(name)?;
            // Somebody else changed it meanwhile: both are kept.
            if ![seen, "0"].contains(&stamp(&path).as_str()) {
                path = free(&format!("{name} (mine)"))?;
            }
            put(&path, &text)?;
            format!("{{\"name\":{},\"stamp\":{}}}", name_of(&path), quoted(&stamp(&path)))
        }
        ["new", name] => {
            let path = free(name)?;
            put(&path, b"")?;
            format!("{{\"name\":{}}}", name_of(&path))
        }
        ["rename", name, new] => {
            let (path, to) = (note(name)?, note(new)?);
            if to.exists() {
                return Err(Trouble::Changed);
            }
            fs::rename(path, &to)?;
            format!("{{\"name\":{}}}", name_of(&to))
        }
        ["bin", name] => {
            bin(&note(name)?)?;
            "{}".into()
        }
        ["tasks"] => {
            let all: Vec<String> = everything().iter().flat_map(|(path, text)| {
                text.lines().enumerate().filter_map(|(i, line)| {
                    let (_, sign, words) = task(line)?;
                    Some(format!("{{\"note\":{},\"line\":{i},\"text\":{},\"done\":{}}}", name_of(path), quoted(words), sign != ' '))
                }).collect::<Vec<_>>()
            }).collect();
            format!("[{}]", all.join(","))
        }
        ["tick", name, line, words] => {
            let path = note(name)?;
            let line: usize = line.parse().map_err(|_| Trouble::Words)?;
            let all = fs::read(&path)?;
            let mut lines: Vec<&[u8]> = all.split(|one| *one == b'\n').collect();
            let now = lines.get(line).and_then(|one| str::from_utf8(one).ok()).ok_or(Trouble::Changed)?;
            let bare = now.strip_suffix('\r').unwrap_or(now);
            // The note may have changed since the list was made.
            let (before, sign, _) = task(bare).filter(|one| one.2 == words).ok_or(Trouble::Changed)?;
            let new = format!("{before}{}{}", if sign == ' ' { 'x' } else { ' ' }, &now[before.len() + 1..]);
            lines[line] = new.as_bytes();
            put(&path, &lines.join(&b'\n'))?;
            "{}".into()
        }
        _ => return Err(Trouble::Words),
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match run(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Ok(answer) => {
            println!("{answer}");
            ExitCode::SUCCESS
        }
        Err(Trouble::Words) => {
            eprintln!("Usage: shell-notes list | read NAME | write NAME STAMP | new NAME | rename NAME NEW | bin NAME | tasks | tick NAME LINE TEXT");
            ExitCode::from(2)
        }
        Err(Trouble::Changed) => ExitCode::from(3),
        Err(Trouble::Disk(error)) => {
            eprintln!("{error}");
            ExitCode::from(4)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn what_is_a_task() {
        assert_eq!(task("  - [ ] Buy é"), Some(("  - [", ' ', "Buy é")));
        assert_eq!(task("* [X] "), Some(("* [", 'X', "")));
        for line in ["- [] x", "- [y] x", "- [ ]x", "[ ] x", "", "- [é] x"] {
            assert_eq!(task(line), None, "{line}");
        }
    }
}
