//! Reading and saving texts for Wis Text, without changing anything nobody asked for.
//!
//!   shell-text read FILE                               the text and how it was written, as JSON
//!   shell-text write FILE STAMP CODING ENDS            saves what comes in; STAMP is the one that was read
//!   shell-text keep ID FILE STAMP CODING ENDS          remembers a text that is not saved yet
//!   shell-text kept | drop ID                          those texts; forgets one
//!
//! Ends with 3 when somebody else changed the file meanwhile, 5 when it is no text,
//! 6 when it is too large, 4 when the disk or the rights say no.
mod json;

use json::{Value, quoted};
use std::fs::{self, OpenOptions};
use std::io::{self, Read as _, Seek as _, Write as _};
use std::os::unix::fs::{DirBuilderExt as _, MetadataExt as _, OpenOptionsExt as _};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::{env, process};

/// The window holds the whole text; more than this makes it slow.
const MOST: u64 = 16 << 20;

enum Trouble {
    Changed,
    NoText,
    Large,
    Disk(io::Error),
}

impl From<io::Error> for Trouble {
    fn from(error: io::Error) -> Self {
        Self::Disk(error)
    }
}

/// Changes with every change of the file; "0" when there is none.
fn stamp(path: &Path) -> String {
    fs::metadata(path).map_or("0".into(), |one| format!("{}.{}.{}", one.mtime(), one.mtime_nsec(), one.size()))
}

fn decode(bytes: &[u8]) -> Option<(String, &'static str)> {
    let wide = |rest: &[u8], big: bool| {
        let all: Vec<u16> = rest.chunks_exact(2).map(|two| if big { u16::from_be_bytes([two[0], two[1]]) } else { u16::from_le_bytes([two[0], two[1]]) }).collect();
        (rest.len() % 2 == 0).then(|| String::from_utf16(&all).ok()).flatten()
    };
    if let Some(rest) = bytes.strip_prefix(b"\xff\xfe") {
        return Some((wide(rest, false)?, "utf-16le"));
    }
    if let Some(rest) = bytes.strip_prefix(b"\xfe\xff") {
        return Some((wide(rest, true)?, "utf-16be"));
    }
    if bytes.contains(&0) {
        return None;
    }
    if let Some(rest) = bytes.strip_prefix(b"\xef\xbb\xbf") {
        return Some((String::from_utf8(rest.to_vec()).ok()?, "utf-8-mark"));
    }
    // What is not UTF-8 is nearly always the old western one, where each byte is a sign.
    Some(match std::str::from_utf8(bytes) {
        Ok(text) => (text.to_owned(), "utf-8"),
        Err(_) => (bytes.iter().map(|one| char::from(*one)).collect(), "latin-1"),
    })
}

/// The bytes, and the coding that was really used.
fn encode<'a>(text: &str, coding: &'a str) -> (Vec<u8>, &'a str) {
    match coding {
        "utf-16le" => (b"\xff\xfe".iter().copied().chain(text.encode_utf16().flat_map(u16::to_le_bytes)).collect(), coding),
        "utf-16be" => (b"\xfe\xff".iter().copied().chain(text.encode_utf16().flat_map(u16::to_be_bytes)).collect(), coding),
        "utf-8-mark" => ([b"\xef\xbb\xbf", text.as_bytes()].concat(), coding),
        "latin-1" => match text.chars().map(|one| u8::try_from(u32::from(one)).ok()).collect() {
            Some(bytes) => (bytes, coding),
            // A sign the old coding does not have, such as an emoji.
            None => (text.as_bytes().to_vec(), "utf-8"),
        },
        _ => (text.as_bytes().to_vec(), "utf-8"),
    }
}

fn read(path: &Path) -> Result<String, Trouble> {
    let path = fs::canonicalize(path)?;
    let about = fs::metadata(&path)?;
    // A pipe or a device would never end.
    if !about.is_file() {
        return Err(Trouble::NoText);
    }
    if about.len() > MOST {
        return Err(Trouble::Large);
    }
    let seen = stamp(&path);
    let (text, coding) = decode(&fs::read(&path)?).ok_or(Trouble::NoText)?;
    let (all, windows) = (text.matches('\n').count(), text.matches("\r\n").count());
    // Only when every line ends so; a mixed file stays mixed.
    let ends = if all > 0 && all == windows { "crlf" } else { "lf" };
    let text = if ends == "crlf" { text.replace("\r\n", "\n") } else { text };
    let locked = OpenOptions::new().write(true).open(&path).is_err();
    Ok(format!("{{\"path\":{},\"text\":{},\"stamp\":{},\"coding\":\"{coding}\",\"ends\":\"{ends}\",\"locked\":{locked}}}", quoted(&path.to_string_lossy()), quoted(&text), quoted(&seen)))
}

/// Into a new file that then takes the place of the old one: a full disk or a power cut
/// leaves the old one whole. Nothing when that would lose its owner or its other names.
fn swap(path: &Path, bytes: &[u8]) -> Option<io::Result<()>> {
    let mut name = std::ffi::OsString::from(format!(".writing-{}-", process::id()));
    name.push(path.file_name()?.to_string_lossy().chars().take(40).collect::<String>());
    let beside = path.with_file_name(name);
    if let Ok(old) = fs::metadata(path) {
        // Rights, labels and everything else that hangs on the file.
        let copied = Command::new("cp").args(["--attributes-only", "--preserve=all", "--"]).args([path, &beside]).stderr(process::Stdio::null()).status();
        let same = fs::metadata(&beside).is_ok_and(|new| (new.uid(), new.gid(), new.mode()) == (old.uid(), old.gid(), old.mode()));
        if old.nlink() > 1 || !same || !copied.is_ok_and(|done| done.success()) {
            let _ = fs::remove_file(&beside);
            return None;
        }
    }
    let done = (|| {
        let mut file = OpenOptions::new().write(true).create(true).truncate(true).open(&beside)?;
        file.write_all(bytes)?;
        file.sync_all()?;
        fs::rename(&beside, path)
    })();
    if done.is_err() {
        let _ = fs::remove_file(&beside);
    }
    Some(done)
}

/// Into the file itself; what stood there comes back when it fails.
fn over(path: &Path, bytes: &[u8]) -> io::Result<()> {
    let old = fs::read(path)?;
    let mut file = OpenOptions::new().write(true).open(path)?;
    let mut put = |all: &[u8]| {
        file.rewind()?;
        file.write_all(all)?;
        file.set_len(all.len() as u64)?;
        file.sync_all()
    };
    put(bytes).inspect_err(|_| {
        let _ = put(&old);
    })
}

fn write(path: &Path, seen: &str, coding: &str, ends: &str, text: &str) -> Result<String, Trouble> {
    // Through a link to the file itself, so the link stays one.
    let path = fs::canonicalize(path).unwrap_or_else(|_| path.to_owned());
    let now = stamp(&path);
    if seen != "any" && now != "0" && now != seen {
        return Err(Trouble::Changed);
    }
    let text = if ends == "crlf" { text.replace('\n', "\r\n") } else { text.to_owned() };
    let (bytes, coding) = encode(&text, coding);
    if now != "0" {
        // A folder one may write in does not make every file in it one's own.
        OpenOptions::new().write(true).open(&path)?;
    }
    match swap(&path, &bytes) {
        Some(done) => done?,
        None => over(&path, &bytes)?,
    }
    Ok(format!("{{\"path\":{},\"stamp\":{},\"coding\":\"{coding}\"}}", quoted(&path.to_string_lossy()), quoted(&stamp(&path))))
}

fn drafts() -> PathBuf {
    let set = |name: &str| env::var_os(name).filter(|one| !one.is_empty()).map(PathBuf::from);
    set("XDG_STATE_HOME").unwrap_or_else(|| set("HOME").unwrap_or_default().join(".local/state")).join("wisos-text")
}

fn draft(id: &str) -> Option<PathBuf> {
    (!id.is_empty() && id.len() <= 20 && id.chars().all(|one| one.is_ascii_alphanumeric())).then(|| drafts().join(id))
}

/// First a line that says what it belongs to, then the text.
fn keep(id: &Path, about: [&str; 4], text: &str) -> io::Result<()> {
    fs::DirBuilder::new().recursive(true).mode(0o700).create(drafts())?;
    let beside = id.with_extension("new");
    let mut file = OpenOptions::new().write(true).create(true).truncate(true).mode(0o600).open(&beside)?;
    writeln!(file, "[{}]", about.map(quoted).join(","))?;
    file.write_all(text.as_bytes())?;
    file.sync_all()?;
    fs::rename(beside, id)
}

fn kept() -> String {
    let mut all: Vec<PathBuf> = fs::read_dir(drafts()).map(|all| all.flatten().map(|one| one.path()).filter(|one| one.extension().is_none()).collect()).unwrap_or_default();
    all.sort();
    let found: Vec<String> = all.iter().filter_map(|path| {
        let all = fs::read_to_string(path).ok()?;
        let (about, text) = all.split_once('\n')?;
        let about: Value = json::read(about)?;
        let part = |place| quoted(about.at(place).text());
        Some(format!("{{\"id\":{},\"path\":{},\"stamp\":{},\"coding\":{},\"ends\":{},\"text\":{}}}", quoted(path.file_name()?.to_str()?), part(0), part(1), part(2), part(3), quoted(text)))
    }).collect();
    format!("[{}]", found.join(","))
}

fn incoming() -> Result<String, Trouble> {
    let mut text = String::new();
    io::stdin().take(MOST * 4).read_to_string(&mut text)?;
    Ok(text)
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<Result<String, Trouble>> {
    Some(match *words {
        ["read", path] => read(Path::new(path)),
        ["write", path, seen, coding, ends] => incoming().and_then(|text| write(Path::new(path), seen, coding, ends, &text)),
        ["keep", id, path, seen, coding, ends] => {
            let id = draft(id)?;
            incoming().and_then(|text| Ok(keep(&id, [path, seen, coding, ends], &text)?)).map(|()| "{}".into())
        }
        ["kept"] => Ok(kept()),
        ["drop", id] => match fs::remove_file(draft(id)?) {
            Err(error) if error.kind() != io::ErrorKind::NotFound => Err(error.into()),
            _ => Ok("{}".into()),
        },
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(Ok(answer)) => {
            println!("{answer}");
            ExitCode::SUCCESS
        }
        Some(Err(trouble)) => ExitCode::from(match trouble {
            Trouble::Changed => 3,
            Trouble::NoText => 5,
            Trouble::Large => 6,
            Trouble::Disk(error) => {
                eprintln!("{error}");
                4
            }
        }),
        None => {
            eprintln!("Usage: shell-text read FILE | write FILE STAMP CODING ENDS | keep ID FILE STAMP CODING ENDS | kept | drop ID");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_coding_comes_back_the_same() {
        for bytes in [&b"plain"[..], "é\u{a0}😀".as_bytes(), b"\xef\xbb\xbfx", b"caf\xe9", b"\xff\xfea\0\x3d\xd8\x00\xde", b"\xfe\xff\0a", b""] {
            let (text, coding) = decode(bytes).unwrap();
            assert_eq!(encode(&text, coding), (bytes.to_vec(), coding));
        }
        assert!(decode(b"\x7fELF\0").is_none());
        assert_eq!(encode("é 😀", "latin-1").1, "utf-8");
    }
}
