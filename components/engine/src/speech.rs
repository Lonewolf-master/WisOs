//! Speech to text, on this PC only: nothing that is said leaves it.
//!
//!   shell-speech state             {"engine": bool, "file": bool}
//!   shell-speech fetch             gets the speech file once; says "percent N", then "ready"
//!   shell-speech listen            records until "stop" comes in; says "level N" while it does,
//!                                  then "thinking", then "text ..." or "nothing"
//!   shell-speech hear FILE         the same for a recording (WAV)
//!   shell-speech keep notes|text   what comes in becomes a new note or text; says where
//!   shell-speech forget            deletes the speech file
//!
//! When something is wrong it says "trouble" and one word: engine, file, microphone,
//! network, disk or locked. What is recorded stays in memory and is never written down.
mod json;
mod saving;
mod settings;

use json::quoted;
use std::fs::{self, Permissions};
use std::io::{self, BufRead as _, Read as _, Write as _};
use std::os::unix::fs::PermissionsExt as _;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, ExitCode, Stdio};
use std::sync::{Arc, Mutex, mpsc};
use std::time::Duration;
use std::{env, thread};

/// Made by OpenAI (MIT), in the form that whisper.cpp reads. The address names one exact
/// version, and the sum proves that nothing else arrived.
const FROM: &str = "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-base-q5_1.bin";
const SUM: &str = "422f1ae452ade6f30a004d7e5c6a43195e4433bc370bf23fac9cc591f01a8898";
const SIZE: u64 = 59_707_625;
/// Samples in a second, and in one step of the wave.
const RATE: usize = 16_000;
const STEP: usize = RATE / 12;
/// Five minutes. Longer would fill the memory when a key is stuck.
const MOST: usize = RATE * 300;
/// Below this loudness nobody spoke, and from silence the engine invents words such as "you".
const SILENCE: u16 = 350;
/// So many steps must be louder: a quarter of a second. One click of a key is shorter.
const SPOKEN: usize = 3;

type Answer = Result<(), &'static str>;

fn engine() -> PathBuf {
    settings::variable("WISOS_SPEECH", "/usr/lib/wisos/speech/whisper-cli").into()
}

fn file() -> PathBuf {
    let data = settings::variable("XDG_DATA_HOME", &format!("{}/.local/share", settings::variable("HOME", "")));
    Path::new(&data).join("wisos/speech/base.bin")
}

fn there(path: &Path) -> bool {
    fs::metadata(path).is_ok_and(|one| one.len() == SIZE)
}

fn say(words: &str) {
    // When nobody listens any more, the next read ends this program.
    let _ = writeln!(io::stdout().lock(), "{words}");
}

fn fetch() -> Answer {
    let to = file();
    if there(&to) {
        say("ready");
        return Ok(());
    }
    fs::create_dir_all(to.parent().ok_or("disk")?).map_err(|_| "disk")?;
    let part = to.with_extension("part");
    // A whole one with a wrong sum would never be right by going on with it.
    if fs::metadata(&part).is_ok_and(|one| one.len() >= SIZE) {
        fs::remove_file(&part).map_err(|_| "disk")?;
    }
    let mut curl = Command::new("curl")
        .args(["--silent", "--fail", "--location", "--proto", "=https", "--proto-redir", "=https", "--connect-timeout", "20"])
        .args(["--speed-limit", "500", "--speed-time", "60", "--retry", "3", "--continue-at", "-", "--output"])
        .arg(&part).arg(FROM).stdin(Stdio::null()).spawn().map_err(|_| "network")?;
    let done = loop {
        if let Some(done) = curl.try_wait().map_err(|_| "network")? {
            break done;
        }
        say(&format!("percent {}", fs::metadata(&part).map_or(0, |one| one.len() * 100 / SIZE).min(99)));
        thread::sleep(Duration::from_millis(700));
    };
    match done.code() {
        Some(0) => {}
        Some(23) => return Err("disk"),
        _ => return Err("network"),
    }
    let sum = Command::new("sha256sum").arg("--").arg(&part).output().map_err(|_| "disk")?;
    if !sum.stdout.starts_with(SUM.as_bytes()) {
        let _ = fs::remove_file(&part);
        return Err("file");
    }
    fs::rename(&part, &to).map_err(|_| "disk")?;
    say("ready");
    Ok(())
}

/// A recording as the engine wants to hear it: a WAV file, but only in memory.
fn wav(samples: &[i16]) -> Vec<u8> {
    let long = u32::try_from(samples.len() * 2).unwrap_or(0);
    let rate = RATE as u32;
    let mut all = Vec::with_capacity(samples.len() * 2 + 44);
    all.extend(b"RIFF");
    all.extend((long + 36).to_le_bytes());
    all.extend(b"WAVEfmt ");
    all.extend(16u32.to_le_bytes());
    for one in [1u16, 1] {
        all.extend(one.to_le_bytes());
    }
    all.extend(rate.to_le_bytes());
    all.extend((rate * 2).to_le_bytes());
    for one in [2u16, 16] {
        all.extend(one.to_le_bytes());
    }
    all.extend(b"data");
    all.extend(long.to_le_bytes());
    all.extend(samples.iter().flat_map(|one| one.to_le_bytes()));
    all
}

/// The engine writes "[BLANK_AUDIO]" or "(music)" for what is no speech.
fn clean(heard: &str) -> String {
    heard.lines().map(str::trim).filter(|one| {
        !one.is_empty() && ![('[', ']'), ('(', ')'), ('*', '*')].iter().any(|(a, b)| one.starts_with(*a) && one.ends_with(*b))
    }).collect::<Vec<_>>().join(" ")
}

fn understand(sound: Vec<u8>) -> Answer {
    say("thinking");
    // What comes in through a pipe is only written out with --output-txt.
    let cores = thread::available_parallelism().map_or(2, usize::from).clamp(1, 4).to_string();
    let mut child = Command::new(engine()).arg("--model").arg(file())
        .args(["--language", "auto", "--no-timestamps", "--no-prints", "--suppress-nst", "--output-txt", "--threads", &cores, "--file", "-"])
        .stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn().map_err(|_| "engine")?;
    let (mut words, mut heard) = (child.stdin.take().ok_or("engine")?, child.stdout.take().ok_or("engine")?);
    thread::spawn(move || words.write_all(&sound));
    let (tell, told) = mpsc::channel();
    thread::spawn(move || {
        let mut all = Vec::new();
        let _ = heard.read_to_end(&mut all);
        let _ = tell.send(all);
    });
    // One that hangs is ended.
    let Ok(all) = told.recv_timeout(Duration::from_secs(240)) else {
        let _ = child.kill();
        let _ = child.wait();
        return Err("engine");
    };
    if !child.wait().is_ok_and(|one| one.success()) {
        return Err("engine");
    }
    let text = clean(&String::from_utf8_lossy(&all));
    say(&if text.is_empty() { "nothing".into() } else { format!("text {}", quoted(&text)) });
    Ok(())
}

fn spoken(samples: &[i16]) -> bool {
    samples.chunks(STEP).filter(|step| step.iter().any(|one| one.unsigned_abs() >= SILENCE)).count() >= SPOKEN
}

/// A recording that is there already. Its first 44 bytes say what it is.
fn hear(path: &str) -> Answer {
    prepared()?;
    let sound = fs::read(path).map_err(|_| "file")?;
    let samples: Vec<i16> = sound.get(44..).unwrap_or_default().chunks_exact(2).map(|one| i16::from_le_bytes([one[0], one[1]])).collect();
    if spoken(&samples) {
        return understand(sound);
    }
    say("nothing");
    Ok(())
}

fn prepared() -> Answer {
    if !engine().is_file() {
        return Err("engine");
    }
    if there(&file()) { Ok(()) } else { Err("file") }
}

/// From 0 to 100, for the wave. The ear hears small steps of quiet sounds better.
fn level(samples: &[i16]) -> u32 {
    let loudest = samples.iter().map(|one| one.unsigned_abs()).max().unwrap_or(0);
    ((f64::from(loudest) / 32768.0).sqrt() * 100.0).round() as u32
}

fn end(child: &Mutex<Child>) {
    if let Ok(mut one) = child.lock() {
        let _ = one.kill();
    }
}

fn listen() -> Answer {
    prepared()?;
    // Somebody at a locked PC must not be able to use its microphone.
    if settings::run(&["busctl", "--user", "call", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "GetActive"]).1.trim() == "b true" {
        return Err("locked");
    }
    let mut child = Command::new("pw-record").args(["--raw", "--rate", "16000", "--channels", "1", "--format", "s16", "-"])
        .stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn().map_err(|_| "microphone")?;
    let mut sound = child.stdout.take().ok_or("microphone")?;
    let child = Arc::new(Mutex::new(child));
    let (hand, other) = (Arc::clone(&child), Arc::new(Mutex::new(false)));
    let dropped = Arc::clone(&other);
    thread::spawn(move || {
        // "stop", anything else, or the end of the desktop: recording never goes on alone.
        let mut word = String::new();
        let _ = io::stdin().lock().read_line(&mut word);
        if word.trim() != "stop" {
            if let Ok(mut one) = dropped.lock() {
                *one = true;
            }
        }
        end(&hand);
    });
    let mut samples: Vec<i16> = Vec::new();
    let mut bytes = [0; STEP * 2];
    while samples.len() < MOST && sound.read_exact(&mut bytes).is_ok() {
        let from = samples.len();
        samples.extend(bytes.chunks_exact(2).map(|one| i16::from_le_bytes([one[0], one[1]])));
        say(&format!("level {}", level(&samples[from..])));
    }
    end(&child);
    if let Ok(mut one) = child.lock() {
        let _ = one.wait();
    }
    if other.lock().is_ok_and(|one| *one) {
        return Ok(());
    }
    if samples.is_empty() {
        return Err("microphone");
    }
    if !spoken(&samples) {
        say("nothing");
        return Ok(());
    }
    understand(wav(&samples))
}

/// A new file with the day in its name; one that is there is never written over.
fn keep(kind: &str) -> Answer {
    let mut text = String::new();
    io::stdin().read_to_string(&mut text).map_err(|_| "disk")?;
    let documents = settings::folder("DOCUMENTS");
    let (folder, ending) = match kind {
        "notes" => (env::var_os("WISOS_NOTES").map_or_else(|| documents.join("Notes"), PathBuf::from), "md"),
        _ => (documents.join("Spoken"), "txt"),
    };
    fs::create_dir_all(&folder).map_err(|_| "disk")?;
    let name = settings::run(&["date", "+Spoken %-d %B %Y, %H.%M"]).1.trim().replace('/', "-");
    let (mut path, mut count) = (folder.join(format!("{name}.{ending}")), 2);
    while path.exists() {
        path = folder.join(format!("{name} ({count}).{ending}"));
        count += 1;
    }
    saving::save(&path, format!("{}\n", text.trim_end()).as_bytes()).map_err(|_| "disk")?;
    fs::set_permissions(&path, Permissions::from_mode(0o600)).map_err(|_| "disk")?;
    say(&format!("kept {}", quoted(&path.to_string_lossy())));
    Ok(())
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    let done = match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["state"] => {
            say(&format!("{{\"engine\":{},\"file\":{}}}", engine().is_file(), there(&file())));
            Ok(())
        }
        ["fetch"] => fetch(),
        ["listen"] => listen(),
        ["hear", path] => hear(path),
        ["keep", kind @ ("notes" | "text")] => keep(kind),
        ["forget"] => fs::remove_file(file()).map_err(|_| "disk"),
        _ => {
            eprintln!("Usage: shell-speech state | fetch | listen | hear FILE | keep notes|text | forget");
            return ExitCode::from(2);
        }
    };
    if let Err(what) = done {
        say(&format!("trouble {what}"));
        return ExitCode::FAILURE;
    }
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn what_is_no_speech() {
        assert_eq!(clean(" Hello there.\n [BLANK_AUDIO]\n (music)\n\n How are you?\n"), "Hello there. How are you?");
        assert_eq!(clean("[BLANK_AUDIO]\n*sighs*"), "");
    }

    #[test]
    fn silence_and_a_click_are_no_speech() {
        let mut sound = vec![0; RATE];
        assert!(!spoken(&sound) && !spoken(&[]));
        sound[STEP + 5] = 20_000;
        sound[STEP * 2 + 5] = -20_000;
        assert!(!spoken(&sound));
        sound[STEP * 3] = i16::MIN;
        assert!(spoken(&sound));
    }

    #[test]
    fn the_recording() {
        let all = wav(&[1, -2]);
        assert_eq!(all.len(), 48);
        assert_eq!(&all[40..], [4, 0, 0, 0, 1, 0, 254, 255]);
        assert_eq!((level(&[]), level(&[0, 0]), level(&[i16::MIN]), level(&[-8192])), (0, 0, 100, 50));
    }
}
