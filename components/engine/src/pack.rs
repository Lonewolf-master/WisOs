//! Packed files (ZIP, 7z, tar and others), through libarchive's bsdtar.
//!
//!   shell-pack list FILE                 what is inside, as JSON
//!   shell-pack take FILE FOLDER [NAME…]  unpacks all, or only these, into FOLDER
//!   shell-pack make FILE NAME…           packs these into a new FILE; its ending says how
//!
//! Nothing that is there already is ever replaced. Unpacking happens in a hidden folder and
//! only appears when it is complete. A password comes through the standard input.
//! Answers: 0 and the new path; 1 failed; 2 wrong words; 3 a password is needed or was wrong.
mod json;

use json::quoted;
use std::io::{Read as _, Write as _};
use std::os::unix::fs::DirBuilderExt as _;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::{env, fs, process, thread};

/// A list longer than this is cut: nobody reads it, and it would fill the memory.
const MOST: usize = 20_000;
const ENDINGS: [&str; 9] = [".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst", ".tgz", ".zip", ".7z", ".tar", ".cbz"];

enum Trouble {
    Failed,
    Words,
    Password,
}

fn tar(words: &[&str], input: &[u8]) -> Result<Vec<u8>, Trouble> {
    let mut child = Command::new("bsdtar").args(words).env("LC_ALL", "C.UTF-8").stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn().map_err(|_| Trouble::Failed)?;
    let (pipe, error) = (child.stdin.take(), child.stderr.take());
    let input = input.to_vec();
    // All three at once, or a full pipe would stop everything.
    let feed = thread::spawn(move || pipe.map(|mut pipe| pipe.write_all(&input)));
    let listen = thread::spawn(move || {
        let mut text = Vec::new();
        if let Some(error) = error {
            let _ = error.take(1 << 16).read_to_end(&mut text);
        }
        String::from_utf8_lossy(&text).to_lowercase()
    });
    let done = child.wait_with_output().map_err(|_| Trouble::Failed)?;
    let _ = feed.join();
    let said = listen.join().unwrap_or_default();
    if done.status.success() {
        Ok(done.stdout)
    } else if said.contains("passphrase") || said.contains("encrypt") {
        Err(Trouble::Password)
    } else {
        Err(Trouble::Failed)
    }
}

/// bsdtar writes signs it does not trust as \n or \012. The name stays as it is written:
/// the same words are handed back to it.
fn rows(text: &str) -> Vec<(String, bool, u64)> {
    text.lines()
        .filter_map(|line| {
            // -rw-r--r--  0 user group  1234 Jan  2 01:30 the name.txt
            let mut rest = line;
            let mut parts = Vec::new();
            for _ in 0..8 {
                rest = rest.trim_start();
                let (part, after) = rest.split_once(' ')?;
                parts.push(part);
                rest = after;
            }
            let folder = parts[0].starts_with('d');
            // "name -> where it leads"
            let name = if parts[0].starts_with('l') { rest.split(" -> ").next()? } else { rest };
            let name = name.trim_start_matches("./").trim_end_matches('/');
            (!name.is_empty() && name != ".").then(|| (name.to_owned(), folder, parts[4].parse().unwrap_or(0)))
        })
        .collect()
}

fn list(file: &str) -> Result<String, Trouble> {
    let text = tar(&["-tvf", file], b"")?;
    let all = rows(&String::from_utf8_lossy(&text));
    let bytes: u64 = all.iter().map(|one| one.2).sum();
    let shown: Vec<String> = all.iter().take(MOST).map(|(name, folder, size)| format!("{{\"name\":{},\"folder\":{folder},\"size\":{size}}}", quoted(name))).collect();
    Ok(format!("{{\"count\":{},\"bytes\":{bytes},\"cut\":{},\"items\":[{}]}}", all.len(), all.len() > MOST, shown.join(",")))
}

/// The name without what says how it is packed.
fn stem(name: &str) -> &str {
    let small = name.to_ascii_lowercase();
    let known = ENDINGS.iter().find(|end| small.ends_with(*end) && small.len() > end.len()).map(|end| name.len() - end.len());
    &name[..known.or_else(|| name.rfind('.').filter(|at| *at > 0)).unwrap_or(name.len())]
}

fn ending(name: &str) -> &str {
    &name[stem(name).len()..]
}

/// "name", or "name (1)" when that is taken.
fn free(folder: &Path, stem: &str, end: &str) -> PathBuf {
    let mut path = folder.join(format!("{stem}{end}"));
    let mut number = 1;
    while path.symlink_metadata().is_ok() {
        path = folder.join(format!("{stem} ({number}){end}"));
        number += 1;
    }
    path
}

/// For bsdtar a name is a pattern. These signs then mean themselves.
fn plain(name: &str) -> String {
    name.chars().flat_map(|one| "*?[]\\".contains(one).then_some('\\').into_iter().chain([one])).collect()
}

/// A hidden place of our own. It goes when this is over, whatever happened.
struct Hidden(PathBuf);
impl Hidden {
    fn new(folder: &Path) -> Result<Self, Trouble> {
        let path = free(folder, &format!(".wisos-pack-{}", process::id()), "");
        fs::DirBuilder::new().mode(0o700).create(&path).map_err(|_| Trouble::Failed)?;
        Ok(Self(path))
    }
}
impl Drop for Hidden {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn take(file: &str, folder: &str, names: &[&str], password: &[u8]) -> Result<PathBuf, Trouble> {
    let (file, folder) = (fs::canonicalize(file).map_err(|_| Trouble::Failed)?, fs::canonicalize(folder).map_err(|_| Trouble::Failed)?);
    let hidden = Hidden::new(&folder)?;
    let inside = hidden.0.join("new");
    fs::create_dir(&inside).map_err(|_| Trouble::Failed)?;
    let (from, to) = (file.to_string_lossy(), inside.to_string_lossy());
    // It refuses names that lead out of the folder, and links that would.
    let mut words = vec!["-xf", &from, "-C", &to, "--no-same-owner", "--"];
    let asked: Vec<String> = names.iter().map(|one| plain(one)).collect();
    words.extend(asked.iter().map(String::as_str));
    tar(&words, password)?;
    let mut all = fs::read_dir(&inside).map_err(|_| Trouble::Failed)?.flatten();
    let (first, second) = (all.next().ok_or(Trouble::Failed)?, all.next());
    // One thing alone comes as itself; more come in a folder with the name of the file.
    let (what, name) = if second.is_none() { (first.path(), first.file_name().to_string_lossy().into_owned()) } else { (inside, stem(&file.file_name().unwrap_or_default().to_string_lossy()).to_owned()) };
    let end = if what.is_dir() { "" } else { ending(&name) };
    let goal = free(&folder, &name[..name.len() - end.len()], end);
    fs::rename(&what, &goal).map_err(|_| Trouble::Failed)?;
    Ok(goal)
}

fn make(file: &str, names: &[&str]) -> Result<PathBuf, Trouble> {
    let file = PathBuf::from(file);
    let name = file.file_name().ok_or(Trouble::Words)?.to_string_lossy().into_owned();
    let small = name.to_ascii_lowercase();
    if names.is_empty() || !ENDINGS.iter().any(|end| small.ends_with(end) && small.len() > end.len()) {
        return Err(Trouble::Words);
    }
    let folder = fs::canonicalize(file.parent().filter(|one| !one.as_os_str().is_empty()).unwrap_or(Path::new("."))).map_err(|_| Trouble::Failed)?;
    let hidden = Hidden::new(&folder)?;
    let packed = hidden.0.join(format!("new{}", ending(&name).to_ascii_lowercase()));
    let to = packed.to_string_lossy();
    // "./" so that no name reads like an option or like "@another.tar"; it is taken off again inside.
    let mut words = vec!["-a".to_owned(), "-cf".to_owned(), to.into_owned(), "-s".to_owned(), ",^\\./,,".to_owned()];
    for one in names {
        let one = fs::canonicalize(Path::new(one).parent().filter(|up| !up.as_os_str().is_empty()).unwrap_or(Path::new("."))).map_err(|_| Trouble::Failed)?.join(Path::new(one).file_name().ok_or(Trouble::Words)?);
        words.extend(["-C".to_owned(), one.parent().unwrap_or(Path::new("/")).to_string_lossy().into_owned(), format!("./{}", one.file_name().unwrap_or_default().to_string_lossy())]);
    }
    tar(&words.iter().map(String::as_str).collect::<Vec<_>>(), b"")?;
    let goal = free(&folder, stem(&name), ending(&name));
    fs::rename(&packed, &goal).map_err(|_| Trouble::Failed)?;
    Ok(goal)
}

fn password() -> Vec<u8> {
    let mut text = Vec::new();
    let _ = std::io::stdin().take(4096).read_to_end(&mut text);
    text
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    let done = match words[..] {
        ["list", file] => list(file),
        ["take", file, folder, ref names @ ..] => take(file, folder, names, &password()).map(|one| one.display().to_string()),
        ["make", file, ref names @ ..] => make(file, names).map(|one| one.display().to_string()),
        _ => Err(Trouble::Words),
    };
    match done {
        Ok(text) => {
            println!("{text}");
            ExitCode::SUCCESS
        }
        Err(Trouble::Failed) => ExitCode::from(1),
        Err(Trouble::Words) => ExitCode::from(2),
        Err(Trouble::Password) => ExitCode::from(3),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_and_endings() {
        assert_eq!((stem("a.tar.gz"), ending("a.tar.gz")), ("a", ".tar.gz"));
        assert_eq!((stem("My.Photos.ZIP"), ending("My.Photos.ZIP")), ("My.Photos", ".ZIP"));
        assert_eq!((stem(".zip"), stem("a"), stem("b.iso")), (".zip", "a", "b"));
        assert_eq!(plain("a[1]*.txt"), "a\\[1\\]\\*.txt");
    }

    #[test]
    fn rows_of_the_list() {
        let text = "drwxr-xr-x  0 me me       0 Jan  2 01:30 a b/\n-rw-r--r--  0 0      0          12 Jan  2  2026 a b/c  d.txt\nlrwxrwxrwx  0 me me 0 Jan  2 01:30 link -> /etc\n";
        assert_eq!(rows(text), [("a b".to_owned(), true, 0), ("a b/c  d.txt".to_owned(), false, 12), ("link".to_owned(), false, 0)]);
    }
}
