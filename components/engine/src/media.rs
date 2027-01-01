//! Which music and films there are, for the Wis player.
//!
//!   shell-media list FOLDER...   all of them in these folders, as JSON
//!   shell-media beside FILE      those in its folder, and the place of this one among them
//!
//! Only names are read, never what is inside, so a damaged file cannot do harm here.
mod json;

use json::quoted;
use std::cmp::Ordering;
use std::ffi::OsStr;
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::{env, ffi, fs};

const MUSIC: [&str; 11] = ["mp3", "flac", "ogg", "oga", "opus", "m4a", "aac", "wav", "wma", "aiff", "ape"];
const FILMS: [&str; 13] = ["mp4", "mkv", "webm", "avi", "mov", "m4v", "ogv", "mpg", "mpeg", "ts", "wmv", "flv", "3gp"];
const COVERS: [&str; 6] = ["cover.jpg", "cover.png", "folder.jpg", "folder.png", "front.jpg", "front.png"];
/// More than anybody can look through; a strange folder must not use up the memory.
const MOST: usize = 20_000;

/// Whether it is a film; nothing when it is neither.
fn film(path: &Path) -> Option<bool> {
    let ending = path.extension()?.to_str()?.to_ascii_lowercase();
    if FILMS.contains(&ending.as_str()) { Some(true) } else { MUSIC.contains(&ending.as_str()).then_some(false) }
}

fn url(path: &Path) -> String {
    let mut out = String::from("file://");
    for byte in path.as_os_str().as_bytes() {
        if byte.is_ascii_alphanumeric() || b"/-_.~".contains(byte) {
            out.push(char::from(*byte));
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

/// A path, also when it comes as file://.
fn plain(text: &OsStr) -> PathBuf {
    let Some(rest) = text.as_bytes().strip_prefix(b"file://") else { return text.into() };
    let (mut out, mut at) = (Vec::new(), 0);
    while let Some(byte) = rest.get(at) {
        let code = rest.get(at + 1..at + 3).and_then(|two| std::str::from_utf8(two).ok()).and_then(|two| u8::from_str_radix(two, 16).ok());
        match (byte, code) {
            (b'%', Some(code)) => {
                out.push(code);
                at += 3;
            }
            _ => {
                out.push(*byte);
                at += 1;
            }
        }
    }
    ffi::OsString::from_vec(out).into()
}

/// Song 2 comes before song 10.
fn natural(one: &str, other: &str) -> Ordering {
    let (mut one, mut other) = (one, other);
    loop {
        let digits = |text: &str| text.find(|sign: char| !sign.is_ascii_digit()).unwrap_or(text.len());
        let (a, b) = (digits(one), digits(other));
        if a > 0 && b > 0 {
            let (left, right) = (one[..a].trim_start_matches('0'), other[..b].trim_start_matches('0'));
            let order = left.len().cmp(&right.len()).then_with(|| left.cmp(right));
            if order != Ordering::Equal {
                return order;
            }
            (one, other) = (&one[a..], &other[b..]);
            continue;
        }
        let (mut left, mut right) = (one.chars(), other.chars());
        match (left.next(), right.next()) {
            (None, None) => return Ordering::Equal,
            (None, _) => return Ordering::Less,
            (_, None) => return Ordering::Greater,
            (Some(a), Some(b)) => {
                let order = a.to_lowercase().cmp(b.to_lowercase());
                if order != Ordering::Equal {
                    return order;
                }
            }
        }
        (one, other) = (left.as_str(), right.as_str());
    }
}

fn look(folder: &Path, deep: u8, found: &mut Vec<PathBuf>) {
    let Ok(all) = fs::read_dir(folder) else { return };
    for one in all.flatten() {
        if found.len() >= MOST {
            return;
        }
        if one.file_name().as_bytes().starts_with(b".") {
            continue;
        }
        let path = one.path();
        // A link to a folder above would go round for ever.
        if one.file_type().is_ok_and(|kind| kind.is_dir()) {
            if deep > 0 {
                look(&path, deep - 1, found);
            }
        } else if film(&path).is_some() && path.is_file() {
            found.push(path);
        }
    }
}

fn order(found: &mut Vec<PathBuf>) {
    found.sort_by(|one, other| natural(&one.to_string_lossy(), &other.to_string_lossy()).then_with(|| one.cmp(other)));
    found.dedup();
}

fn answer(found: &[PathBuf]) -> String {
    let (mut last, mut cover) = (PathBuf::new(), String::new());
    let all: Vec<String> = found.iter().map(|path| {
        let folder = path.parent().unwrap_or(Path::new("/"));
        if folder != last {
            last = folder.to_owned();
            cover = COVERS.iter().map(|one| folder.join(one)).find(|one| one.is_file()).map_or(String::new(), |one| url(&one));
        }
        let text = |part: Option<&OsStr>| quoted(&part.unwrap_or_default().to_string_lossy());
        format!("{{\"name\":{},\"folder\":{},\"url\":{},\"cover\":{},\"film\":{}}}", text(path.file_stem()), text(folder.file_name()), quoted(&url(path)), quoted(&cover), film(path).unwrap_or(true))
    }).collect();
    format!("[{}]", all.join(","))
}

fn main() -> ExitCode {
    let words: Vec<ffi::OsString> = env::args_os().skip(1).collect();
    let mut found = Vec::new();
    match words.split_first() {
        Some((what, folders)) if what == "list" && !folders.is_empty() => {
            for folder in folders {
                look(&plain(folder), 8, &mut found);
            }
        }
        Some((what, [file])) if what == "beside" => {
            let Ok(path) = fs::canonicalize(plain(file)) else { return ExitCode::FAILURE };
            if let Some(folder) = path.parent() {
                look(folder, 0, &mut found);
            }
            // One with a strange ending was still asked for.
            found.push(path.clone());
            order(&mut found);
            let at = found.iter().position(|one| *one == path).unwrap_or(0);
            println!("{{\"at\":{at},\"all\":{}}}", answer(&found));
            return ExitCode::SUCCESS;
        }
        _ => {
            eprintln!("Usage: shell-media list FOLDER... | beside FILE");
            return ExitCode::from(2);
        }
    }
    order(&mut found);
    println!("{}", answer(&found));
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_go_to_addresses_and_back() {
        let odd = Path::new("/a b/100% é#?.mp3");
        assert_eq!(url(odd), "file:///a%20b/100%25%20%C3%A9%23%3F.mp3");
        assert_eq!(plain(OsStr::new(&url(odd))), odd);
        assert_eq!(plain(OsStr::new("/x%20y")), Path::new("/x%20y"));
        assert_eq!(plain(OsStr::new("file:///x%2")), Path::new("/x%2"));
    }

    #[test]
    fn order_as_people_count() {
        let mut all = vec!["b", "Song 10", "song 2", "song 02b", "é", "", "song"];
        all.sort_by(|one, other| natural(one, other));
        assert_eq!(all, ["", "b", "song", "song 2", "song 02b", "Song 10", "é"]);
    }
}
