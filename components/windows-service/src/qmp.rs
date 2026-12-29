//! Commands to QEMU, which runs the virtual PC.

use std::io::{self, BufRead, BufReader, Write};
use std::os::unix::net::UnixStream;
use std::path::Path;
use std::time::Duration;

/// Sends one command and returns QEMU's answer as text.
pub fn ask(socket: &Path, command: &str) -> io::Result<String> {
    let stream = UnixStream::connect(socket)?;
    stream.set_read_timeout(Some(Duration::from_secs(10)))?;
    let mut lines = BufReader::new(&stream).lines();
    let mut next = || lines.next().unwrap_or_else(|| Err(io::ErrorKind::UnexpectedEof.into()));
    next()?; // the greeting
    let mut answer = String::new();
    for command in [r#"{"execute": "qmp_capabilities"}"#, command] {
        writeln!(&stream, "{command}")?;
        // News about the virtual PC can come in between. An answer starts with one of these two.
        answer = loop {
            let line = next()?;
            if line.starts_with(r#"{"return""#) {
                break line;
            }
            if line.starts_with(r#"{"error""#) {
                return Err(io::Error::other(line));
            }
        };
    }
    Ok(answer)
}

pub fn simple(socket: &Path, name: &str) -> io::Result<String> {
    ask(socket, &format!(r#"{{"execute": "{name}"}}"#))
}

/// Writes the paused virtual PC to a file, or fails without harm.
pub fn save(socket: &Path, file: &Path, longest: Duration) -> io::Result<()> {
    let name = file
        .to_str()
        .filter(|name| !name.contains(['"', '\\']))
        .ok_or(io::ErrorKind::InvalidInput)?;
    // Full speed: the usual limit is meant for a network.
    ask(
        socket,
        r#"{"execute": "migrate-set-parameters", "arguments": {"max-bandwidth": 10000000000}}"#,
    )?;
    ask(
        socket,
        &format!(r#"{{"execute": "migrate", "arguments": {{"uri": "file:{name}"}}}}"#),
    )?;
    let done = wait_for(longest, || simple(socket, "query-migrate"));
    if done.is_err() {
        let _ = simple(socket, "migrate_cancel");
    }
    done
}

/// Waits until a saved virtual PC is completely back in memory.
pub fn loaded(socket: &Path) -> io::Result<()> {
    wait_for(Duration::from_secs(300), || {
        let status = simple(socket, "query-status")?;
        // "inmigrate" while loading, then stopped, because it was started with -S.
        Ok(if status.contains(r#""inmigrate""#) {
            "active"
        } else {
            r#""status": "completed""#
        }
        .into())
    })
}

fn wait_for(longest: Duration, look: impl Fn() -> io::Result<String>) -> io::Result<()> {
    let end = std::time::Instant::now() + longest;
    loop {
        let answer = look()?;
        if answer.contains(r#""status": "completed""#) {
            return Ok(());
        }
        if answer.contains(r#""status": "failed""#) || std::time::Instant::now() > end {
            return Err(io::Error::other(answer));
        }
        std::thread::sleep(Duration::from_millis(100));
    }
}
