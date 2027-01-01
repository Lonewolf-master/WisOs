//! The firewall of this PC (ufw): on or off, and the few doors that people need open.
//! This one runs with all rights, so it knows a fixed list of names and takes nothing else.
//!
//!   shell-wall state                 as somebody who signed in: asks for the next two itself
//!   shell-wall set on|off|DOOR|DOOR- opens a door, or closes it with a minus; asks for a password
//!   shell-wall look | change WHAT    the part that runs with all rights
mod json;
mod settings;

use json::quoted;
use settings::{run, variable, wait};
use std::env;
use std::process::ExitCode;
use std::time::Duration;

const DOORS: [(&str, &[&str]); 4] = [
    ("phone", &["1714:1764/udp", "1714:1764/tcp"]),
    ("files", &["445/tcp"]),
    ("terminal", &["22/tcp"]),
    ("printers", &["631/tcp"]),
];

fn wall(words: &[&str]) -> (bool, String) {
    let tool = variable("WISOS_UFW", "/usr/sbin/ufw");
    // With all rights nobody may put another program in its place.
    let tool = if is_root() { "/usr/sbin/ufw" } else { tool.as_str() };
    let mut all = vec![tool];
    all.extend(words);
    run(&all)
}

fn is_root() -> bool {
    std::fs::read_to_string("/proc/self/status").ok().and_then(|all| all.lines().find_map(|line| line.strip_prefix("Uid:").map(|ids| ids.split_whitespace().nth(1) == Some("0")))).unwrap_or(true)
}

/// "ufw allow 22/tcp" gives "22/tcp". Others, such as those for one address, are shown as they are.
fn answer(status: &str, added: &str) -> String {
    let rules: Vec<&str> = added.lines().filter_map(|line| line.trim().strip_prefix("ufw ")).collect();
    let has = |port: &str| {
        let (number, _) = port.split_once('/').unwrap_or((port, ""));
        rules.iter().any(|rule| rule.strip_prefix("allow ").is_some_and(|open| open == port || open == number))
    };
    let open = |ports: &[&str]| ports.iter().all(|port| has(port));
    let ours: Vec<&str> = DOORS.iter().filter(|door| open(door.1)).flat_map(|door| door.1.iter().copied()).collect();
    let others: Vec<String> = rules.iter().filter(|rule| !rule.strip_prefix("allow ").is_some_and(|one| ours.iter().any(|port| *port == one || port.split('/').next() == Some(one)))).map(|rule| quoted(rule)).collect();
    let doors: Vec<String> = DOORS.iter().filter(|door| open(door.1)).map(|door| quoted(door.0)).collect();
    format!("{{\"on\":{},\"open\":[{}],\"others\":[{}]}}", status.lines().any(|line| line.trim() == "Status: active"), doors.join(","), others.join(","))
}

fn change(what: &str) -> Option<bool> {
    match what {
        "on" => return Some(wall(&["--force", "enable"]).0),
        "off" => return Some(wall(&["disable"]).0),
        _ => {}
    }
    let (name, close) = what.strip_suffix('-').map_or((what, false), |name| (name, true));
    let ports = DOORS.iter().find(|door| door.0 == name)?.1;
    // All of them, also when one is as it should be already.
    Some(ports.iter().fold(true, |good, port| {
        let done = if close { wall(&["delete", "allow", port]) } else { wall(&["allow", port]) };
        good && done.0
    }))
}

/// The same program once more with all rights; the PC asks whether this person may.
fn higher(words: &[&str]) -> (bool, String) {
    let me = env::current_exe().map(|path| path.to_string_lossy().into_owned()).unwrap_or_default();
    let mut all = vec!["pkexec", me.as_str()];
    all.extend(words);
    // Somebody has to find and type a password meanwhile.
    wait(&all, Duration::from_secs(300))
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    let good = match words[..] {
        ["state"] => {
            let (good, said) = higher(&["look"]);
            print!("{said}");
            good
        }
        ["set", what] => higher(&["change", what]).0,
        ["look"] => {
            let (good, status) = wall(&["status"]);
            let (fine, added) = wall(&["show", "added"]);
            if good && fine {
                println!("{}", answer(&status, &added));
            }
            good && fine
        }
        ["change", what] => match change(what) {
            Some(good) => good,
            None => return ExitCode::from(2),
        },
        _ => {
            eprintln!("Usage: shell-wall state | set on|off|phone|files|terminal|printers (with - to close)");
            return ExitCode::from(2);
        }
    };
    if good { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

#[cfg(test)]
mod tests {
    use super::answer;

    #[test]
    fn reads_what_the_firewall_says() {
        let added = "Added user rules (see 'ufw status' for running firewall):\nufw allow 1714:1764/udp\nufw allow 1714:1764/tcp\nufw allow 22\nufw allow from 10.0.0.2 to any port 445\nufw deny 631/tcp\n";
        assert_eq!(answer("Status: active\n\nTo", added), r#"{"on":true,"open":["phone","terminal"],"others":["allow from 10.0.0.2 to any port 445","deny 631/tcp"]}"#);
        // One half of the phone's door is not enough.
        assert_eq!(answer("Status: inactive", "ufw allow 1714:1764/tcp"), r#"{"on":false,"open":[],"others":["allow 1714:1764/tcp"]}"#);
        assert_eq!(answer("Status: inactive", "(None)"), r#"{"on":false,"open":[],"others":[]}"#);
    }
}
