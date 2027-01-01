//! What runs on this PC, for Wis Monitor.
//!
//!   shell-tasks watch [SECONDS]     a line of JSON each time, until nobody reads it
//!   shell-tasks end|force PID...    asks programs to end, or ends them at once
//!
//! Parts of a program that belong together are one row. Only the user's own programs can
//! be ended, and never the parts that carry the desktop.
use std::collections::{BTreeMap, HashMap};
use std::fmt::Write as _;
use std::io::Write as _;
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::time::{Duration, Instant};
use std::{env, fs, thread};

/// Without these the screen goes black or the user is signed out.
const CARRIES: [&str; 24] = [
    "systemd", "(sd-pam)", "kwin_wayland", "kwin_wayland_wr", "Xwayland", "plasmashell", "ksmserver", "startplasma-way", "dbus-daemon",
    "dbus-broker", "dbus-broker-lau", "pipewire", "pipewire-pulse", "wireplumber", "kded6", "kglobalacceld", "sddm-helper", "waterline",
    "horizon", "wayfire", "init", "sddm", "agetty", "login",
];

struct Process {
    short: String,
    name: String,
    ticks: u64,
    born: String,
    memory: u64,
    mine: bool,
}

#[derive(Default)]
struct Totals {
    busy: u64,
    all: u64,
    memory: u64,
    used: u64,
    down: u64,
    up: u64,
    disk: u64,
}

#[derive(Default)]
struct Row {
    ticks: u64,
    memory: u64,
    pids: Vec<u32>,
    locked: bool,
}

/// Names of programs can hold any byte, so nothing may assume good text.
fn text(path: &Path) -> String {
    fs::read(path).map(|all| String::from_utf8_lossy(&all).into_owned()).unwrap_or_default()
}

fn number(text: Option<&str>) -> u64 {
    text.and_then(|one| one.parse().ok()).unwrap_or(0)
}

/// systemd writes odd signs in a name as \x2d.
fn plain(name: &str) -> String {
    let (mut out, mut rest) = (String::new(), name);
    while let Some(at) = rest.find("\\x") {
        out.push_str(&rest[..at]);
        if let Some(sign) = rest.get(at + 2..at + 4).and_then(|two| u8::from_str_radix(two, 16).ok()) {
            out.push(char::from(sign));
            rest = &rest[at + 4..];
        } else {
            out.push_str("\\x");
            rest = &rest[at + 2..];
        }
    }
    out + rest
}

/// The program in the name of a group: app-gnome-NAME-123.scope, app-NAME@random.service.
fn from_group(group: &str) -> Option<String> {
    let last = group.trim_end().split('/').rev().find(|part| part.starts_with("app-"))?;
    let (body, scope) = match (last.strip_suffix(".scope"), last.strip_suffix(".service")) {
        (Some(body), _) => (body, true),
        (_, Some(body)) => (body, false),
        _ => return None,
    };
    let mut body = body.strip_prefix("app-")?;
    for front in ["gnome-", "flatpak-"] {
        body = body.strip_prefix(front).unwrap_or(body);
    }
    if let Some((bus, rest)) = body.strip_prefix("dbus-:").and_then(|one| one.split_once('-')) {
        if bus.chars().all(|sign| sign.is_ascii_digit() || sign == '.') {
            body = rest;
        }
    }
    let body = match body.rsplit_once(if scope { '-' } else { '@' }) {
        Some((front, back)) if !front.is_empty() && (!scope || back.chars().all(|sign| sign.is_ascii_digit())) => front,
        _ => body,
    };
    Some(plain(body))
}

fn name_of(folder: &Path, short: &str) -> String {
    let all = text(&folder.join("cmdline"));
    let words: Vec<&str> = all.split('\0').collect();
    if short == "quickshell" || words[0].rsplit('/').next() == Some("quickshell") {
        // Our programs all run in it; which one stands behind "-p".
        let inside = words.iter().find_map(|one| one.strip_suffix(".qml")).and_then(|one| one.rsplit('/').next()).unwrap_or(short);
        return if CARRIES.contains(&inside) { inside.to_owned() } else { format!("wisos-{inside}") };
    }
    from_group(&text(&folder.join("cgroup"))).unwrap_or_else(|| short.to_owned())
}

fn process(folder: &Path, me: u64) -> Option<Process> {
    let (stat, status) = (text(&folder.join("stat")), text(&folder.join("status")));
    // Parts of Linux itself have no memory of their own.
    if !status.contains("VmRSS") {
        return None;
    }
    // A name may hold brackets and spaces, so the last bracket counts.
    let (open, close) = (stat.find('(')?, stat.rfind(')')?);
    let short = stat.get(open + 1..close)?.to_owned();
    let rest: Vec<&str> = stat.get(close + 2..)?.split_whitespace().collect();
    let line = |key: &str| number(status.lines().find_map(|one| one.strip_prefix(key)).and_then(|one| one.split_whitespace().next()));
    Some(Process {
        name: name_of(folder, &short),
        ticks: number(rest.get(11).copied()) + number(rest.get(12).copied()),
        born: (*rest.get(19)?).to_owned(),
        memory: (line("RssAnon:") + line("VmSwap:")) * 1024,
        mine: line("Uid:") == me,
        short,
    })
}

fn processes(proc: &Path, me: u64) -> HashMap<u32, Process> {
    let Ok(all) = fs::read_dir(proc) else { return HashMap::new() };
    // One that ends while it is read is simply not there.
    all.flatten().filter_map(|one| Some((one.file_name().to_str()?.parse().ok()?, process(&one.path(), me)?))).collect()
}

fn is_disk(name: &str) -> bool {
    let digits = |one: &str| !one.is_empty() && one.chars().all(|sign| sign.is_ascii_digit());
    let letters = |one: &str| !one.is_empty() && one.chars().all(|sign| sign.is_ascii_lowercase());
    // Whole disks only: their parts would be counted twice.
    name.strip_prefix("nvme").and_then(|one| one.split_once('n')).is_some_and(|(a, b)| digits(a) && digits(b))
        || ["sd", "vd"].iter().any(|front| name.strip_prefix(front).is_some_and(letters))
        || name.strip_prefix("mmcblk").is_some_and(digits)
}

fn totals(proc: &Path) -> Totals {
    let mut sum = Totals::default();
    let cpu: Vec<u64> = text(&proc.join("stat")).lines().next().unwrap_or("").split_whitespace().skip(1).take(8).map(|one| number(Some(one))).collect();
    sum.all = cpu.iter().sum();
    sum.busy = sum.all - cpu.get(3).unwrap_or(&0) - cpu.get(4).unwrap_or(&0);
    let memory = text(&proc.join("meminfo"));
    let line = |key: &str| number(memory.lines().find_map(|one| one.strip_prefix(key)).and_then(|one| one.split_whitespace().next())) * 1024;
    sum.memory = line("MemTotal:");
    sum.used = sum.memory.saturating_sub(line("MemAvailable:"));
    for one in text(&proc.join("net/dev")).lines().skip(2) {
        let Some((name, numbers)) = one.split_once(':') else { continue };
        if ["lo", "veth", "docker", "podman", "waydroid", "tun"].iter().any(|front| name.trim().starts_with(front)) {
            continue;
        }
        let numbers: Vec<&str> = numbers.split_whitespace().collect();
        sum.down += number(numbers.first().copied());
        sum.up += number(numbers.get(8).copied());
    }
    for one in text(&proc.join("diskstats")).lines() {
        let parts: Vec<&str> = one.split_whitespace().collect();
        if parts.get(2).is_some_and(|name| is_disk(name)) {
            sum.disk += (number(parts.get(5).copied()) + number(parts.get(9).copied())) * 512;
        }
    }
    sum
}

fn quoted(text: &str) -> String {
    let mut out = String::from("\"");
    for sign in text.chars() {
        match sign {
            '"' | '\\' => {
                out.push('\\');
                out.push(sign);
            }
            sign if u32::from(sign) < 0x20 => {
                let _ = write!(out, "\\u{:04x}", u32::from(sign));
            }
            sign => out.push(sign),
        }
    }
    out.push('"');
    out
}

/// What each program used between two looks, as one line of JSON.
fn compare(old: &HashMap<u32, Process>, new: &HashMap<u32, Process>, before: &Totals, now: &Totals, seconds: f64) -> String {
    let passed = now.all.saturating_sub(before.all).max(1) as f64;
    let rate = |to: u64, from: u64| (to.saturating_sub(from) as f64 / seconds.max(0.001)) as u64;
    let mut rows: BTreeMap<(&str, bool), Row> = BTreeMap::new();
    for (pid, one) in new {
        let row = rows.entry((&one.name, one.mine)).or_default();
        // A number can be given to a new program; then its old time does not count.
        row.ticks += old.get(pid).filter(|was| was.born == one.born).map_or(0, |was| one.ticks.saturating_sub(was.ticks));
        row.memory += one.memory;
        row.pids.push(*pid);
        row.locked |= locked(one);
    }
    let mut out = format!(
        "{{\"cpu\":{:.1},\"memory\":{},\"room\":{},\"down\":{},\"up\":{},\"disk\":{},\"rows\":[",
        now.busy.saturating_sub(before.busy) as f64 / passed * 100.0, now.used, now.memory,
        rate(now.down, before.down), rate(now.up, before.up), rate(now.disk, before.disk)
    );
    for (i, ((name, mine), row)) in rows.iter().enumerate() {
        let _ = write!(
            out, "{}{{\"name\":{},\"mine\":{mine},\"cpu\":{:.1},\"memory\":{},\"pids\":{:?},\"locked\":{}}}",
            if i > 0 { "," } else { "" }, quoted(name), row.ticks as f64 / passed * 100.0, row.memory, row.pids, row.locked
        );
    }
    out + "]}"
}

fn locked(one: &Process) -> bool {
    !one.mine || CARRIES.contains(&one.short.as_str()) || CARRIES.contains(&one.name.as_str())
}

fn watch(proc: &Path, me: u64, pause: Duration) {
    let (mut old, mut before, mut then) = (processes(proc, me), totals(proc), Instant::now());
    thread::sleep(pause.min(Duration::from_millis(500)));
    loop {
        let (new, now, at) = (processes(proc, me), totals(proc), Instant::now());
        let line = compare(&old, &new, &before, &now, (at - then).as_secs_f64());
        // The window was closed.
        if writeln!(std::io::stdout(), "{line}").is_err() {
            return;
        }
        (old, before, then) = (new, now, at);
        thread::sleep(pause);
    }
}

fn end(proc: &Path, me: u64, pids: &[u32], how: &str) -> bool {
    let running = processes(proc, me);
    let allowed: Vec<String> = pids.iter().filter(|pid| **pid > 1 && running.get(pid).is_some_and(|one| !locked(one))).map(u32::to_string).collect();
    !allowed.is_empty() && Command::new("kill").arg(how).arg("--").args(allowed).status().is_ok_and(|done| done.success())
}

fn main() -> ExitCode {
    let proc = PathBuf::from(env::var_os("WISOS_PROC").unwrap_or_else(|| "/proc".into()));
    let me = fs::metadata("/proc/self").map_or(u64::MAX, |one| one.uid().into());
    let words: Vec<String> = env::args().skip(1).collect();
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    match words[..] {
        ["watch"] => watch(&proc, me, Duration::from_secs(2)),
        ["watch", seconds] => match seconds.parse::<f64>() {
            Ok(seconds) if (0.0..=3600.0).contains(&seconds) => watch(&proc, me, Duration::from_secs_f64(seconds.max(0.2))),
            _ => return ExitCode::from(2),
        },
        [what @ ("end" | "force"), ref pids @ ..] if !pids.is_empty() => {
            let Ok(pids) = pids.iter().map(|one| one.parse()).collect::<Result<Vec<u32>, _>>() else { return ExitCode::from(2) };
            if !end(&proc, me, &pids, if what == "end" { "-TERM" } else { "-KILL" }) {
                return ExitCode::FAILURE;
            }
        }
        _ => {
            eprintln!("Usage: shell-tasks watch [SECONDS] | end PID... | force PID...");
            return ExitCode::from(2);
        }
    }
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_of_groups() {
        for (group, name) in [
            ("0::/user.slice/app.slice/app-org.kde.dolphin-1234.scope\n", "org.kde.dolphin"),
            ("0::/app.slice/app-gnome-firefox\\x2desr-77.scope", "firefox-esr"),
            ("0::/app.slice/app-chromium@ab12.service", "chromium"),
            ("0::/app.slice/app-dbus-:1.2-org.kde.kwalletd.service", "org.kde.kwalletd"),
            ("0::/app.slice/app-flatpak-org.gimp.GIMP-9.scope/inside", "org.gimp.GIMP"),
            ("0::/app.slice/app-x-y.service", "x-y"),
        ] {
            assert_eq!(from_group(group).as_deref(), Some(name), "{group}");
        }
        assert_eq!(from_group("0::/init.scope"), None);
        assert_eq!(plain("a\\xzz\\x2"), "a\\xzz\\x2");
        assert_eq!(plain("é\\x2dü"), "é-ü");
    }

    #[test]
    fn whole_disks_only() {
        for (name, yes) in [("nvme0n1", true), ("nvme0n1p2", false), ("sda", true), ("sda1", false), ("vda", true), ("mmcblk0", true), ("mmcblk0p1", false), ("loop0", false), ("sd", false)] {
            assert_eq!(is_disk(name), yes, "{name}");
        }
    }

    #[test]
    fn odd_names_stay_good_json() {
        assert_eq!(quoted("a\"b\\c\nd é"), "\"a\\\"b\\\\c\\u000ad é\"");
    }
}
