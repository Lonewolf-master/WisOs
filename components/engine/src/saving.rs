//! Saving a file so that neither a full disk nor a power cut leaves half of it.
// Not every program uses all of it.
#![allow(dead_code)]

use std::fs::{self, OpenOptions};
use std::io::{self, Seek as _, Write as _};
use std::os::unix::fs::MetadataExt as _;
use std::path::Path;
use std::process::{self, Command};

/// The old one stays whole until the new one is complete.
pub fn save(path: &Path, bytes: &[u8]) -> io::Result<()> {
    swap(path, bytes).unwrap_or_else(|| over(path, bytes))
}

/// Changes with every change of the file; "0" when there is none.
pub fn stamp(path: &Path) -> String {
    fs::metadata(path).map_or("0".into(), |one| format!("{}.{}.{}", one.mtime(), one.mtime_nsec(), one.size()))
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
