//! A path as the address of a file, the way all programs write it, and back.
// Not every program uses both.
#![allow(dead_code)]

use std::ffi::{OsStr, OsString};
use std::os::unix::ffi::{OsStrExt as _, OsStringExt as _};
use std::path::{Path, PathBuf};

pub fn of(path: &Path) -> String {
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
pub fn path(text: &OsStr) -> PathBuf {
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
    OsString::from_vec(out).into()
}
