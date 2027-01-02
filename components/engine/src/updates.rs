//! Updates of this PC, made by Debian's own apt.
//!
//!   shell-updates state                     what waits, and whether something runs
//!   shell-updates check                     asks the internet for news; no password
//!   shell-updates set install|auto|auto-    asks for a password
//!   shell-updates look | change WHAT        the part that runs with all rights
//!
//! The work runs as a service of its own, so closing Settings never stops it halfway.
mod json;
mod settings;

use json::quoted;
use settings::{higher, run, variable, wait};
use std::env;
use std::fs;
use std::path::Path;
use std::process::ExitCode;
use std::time::{Duration, UNIX_EPOCH};

const SERVICE: &str = "wisos-updates.service";
const CHOICE: &str = "/etc/apt/apt.conf.d/90wisos-choice";

fn is_root() -> bool {
    fs::read_to_string("/proc/self/status").ok().and_then(|all| all.lines().find_map(|line| line.strip_prefix("Uid:").map(|ids| ids.split_whitespace().nth(1) == Some("0")))).unwrap_or(true)
}

/// "Inst curl [8.1] (8.2 Debian-Security:13/stable-security [amd64])": the name, and whether it is a security repair.
fn waiting(said: &str) -> Vec<(&str, bool)> {
    said.lines().filter_map(|line| line.strip_prefix("Inst ")).filter_map(|line| line.split_once(' ')).map(|(name, rest)| (name, rest.contains("-security") || rest.contains("-Security"))).collect()
}

fn state() -> String {
    let service = run(&["systemctl", "is-active", SERVICE]).1;
    let busy = service == "active" || service == "activating";
    // While apt writes, its lists are half done.
    let (known, said) = if busy { (false, String::new()) } else { wait(&["apt-get", "-s", "--with-new-pkgs", "upgrade"], Duration::from_secs(40)) };
    let all: Vec<String> = waiting(&said).iter().map(|one| format!("{{\"name\":{},\"security\":{}}}", quoted(one.0), one.1)).collect();
    let checked = fs::metadata("/var/lib/apt/lists/partial").and_then(|one| one.modified()).ok().and_then(|one| one.duration_since(UNIX_EPOCH).ok()).map_or(0, |one| one.as_secs());
    let auto = run(&["apt-config", "dump", "APT::Periodic::Unattended-Upgrade"]).1.contains("\"1\"");
    format!(
        "{{\"busy\":{busy},\"failed\":{},\"known\":{known},\"waiting\":[{}],\"checked\":{checked},\"auto\":{auto},\"restart\":{},\"live\":{}}}",
        service == "failed",
        all.join(","),
        Path::new("/run/reboot-required").exists(),
        Path::new("/run/live/medium").exists()
    )
}

/// One at a time: systemd refuses a second service with this name.
fn start(words: &[&str]) -> bool {
    run(&["systemctl", "reset-failed", SERVICE]);
    let mut all = vec!["systemd-run", "--quiet", "--unit", SERVICE, "--setenv=DEBIAN_FRONTEND=noninteractive"];
    all.extend(words);
    run(&all).0
}

fn change(what: &str) -> Option<bool> {
    let choice = if is_root() { CHOICE.to_owned() } else { variable("WISOS_CHOICE", CHOICE) };
    Some(match what {
        // Never takes a program away, keeps changed settings, and the PC stays on meanwhile.
        "install" => start(&[
            "systemd-inhibit", "--what=shutdown:sleep", "--who=WisOs", "--why=Updates are being installed", "apt-get", "-y", "--with-new-pkgs",
            "-o", "DPkg::Lock::Timeout=300", "-o", "Dpkg::Options::=--force-confdef", "-o", "Dpkg::Options::=--force-confold", "upgrade",
        ]),
        "auto" => !Path::new(&choice).exists() || fs::remove_file(&choice).is_ok(),
        "auto-" => fs::write(&choice, "// Chosen in Settings, Updates.\nAPT::Periodic::Unattended-Upgrade \"0\";\n").is_ok(),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    let good = match words[..] {
        ["state"] => {
            println!("{}", state());
            true
        }
        ["check"] => higher(&["look"]).0,
        ["set", what @ ("install" | "auto" | "auto-")] => higher(&["change", what]).0,
        // Without this option apt calls it a success when there is no internet.
        ["look"] => start(&["apt-get", "-o", "APT::Update::Error-Mode=any", "-o", "DPkg::Lock::Timeout=60", "update"]),
        ["change", what] => match change(what) {
            Some(good) => good,
            None => return ExitCode::from(2),
        },
        _ => {
            eprintln!("Usage: shell-updates state | check | set install|auto|auto-");
            return ExitCode::from(2);
        }
    };
    if good { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

#[cfg(test)]
mod tests {
    use super::waiting;

    #[test]
    fn reads_what_would_be_installed() {
        let said = "Reading package lists...\nInst curl [8.1] (8.2 Debian-Security:13/stable-security [amd64])\nInst wisos-shell [1] (2 WisOs:trixie [all])\nConf curl (8.2 Debian-Security:13/stable-security [amd64])\n";
        assert_eq!(waiting(said), [("curl", true), ("wisos-shell", false)]);
        assert!(waiting("0 upgraded, 0 newly installed").is_empty());
    }
}
