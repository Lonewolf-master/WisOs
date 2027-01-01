//! Printers, through CUPS: which there are, what waits, and adding one that was found.
//!
//!   shell-print state | nearby       what this PC has; what the network and USB offer
//!   shell-print use NAME             this user's usual printer
//!   shell-print test NAME            prints a short page
//!   shell-print cancel JOB           one's own job
//!   shell-print add|remove|go NAME   for all users; asks for a password
//!   shell-print change WHAT NAME     the part of these three that runs with all rights
mod json;
mod settings;

use json::quoted;
use settings::{higher, wait};
use std::env;
use std::process::ExitCode;
use std::time::Duration;

const PAGE: &str = "/usr/share/wisos/print-test.txt";

/// CUPS' own tools, always in English, as their words are read here.
fn cups(words: &[&str]) -> (bool, String) {
    let mut all = vec!["env", "LC_ALL=C"];
    all.extend(words);
    wait(&all, Duration::from_secs(20))
}

/// What CUPS itself takes as a name, and never something that reads like an option.
fn name_is_good(name: &str) -> bool {
    !name.is_empty() && name.len() <= 127 && !name.starts_with('-') && !name.chars().any(|one| one.is_whitespace() || one.is_control() || "/#?\\'\"".contains(one))
}

/// "NAME network none ipp://…": what was found and is not set up here.
fn found(list: &str) -> Vec<(&str, &str)> {
    list.lines()
        .filter_map(|line| {
            let words: Vec<&str> = line.split_whitespace().collect();
            let (name, kind, place) = (*words.first()?, *words.get(1)?, *words.last()?);
            let safe = ["ipp://", "ipps://", "dnssd://"].iter().any(|start| place.starts_with(start));
            (kind != "permanent" && safe && name_is_good(name)).then_some((name, place))
        })
        .collect()
}

fn answer(printers: &str, usual: &str, jobs: &str) -> String {
    let usual = usual.rsplit_once(": ").map_or("", |parts| parts.1.trim());
    let all: Vec<String> = printers
        .lines()
        .filter_map(|line| {
            let (name, rest) = line.strip_prefix("printer ")?.split_once(' ')?;
            let state = if rest.starts_with("disabled") { "stopped" } else if rest.starts_with("now printing") { "printing" } else { "ready" };
            Some(format!("{{\"name\":{},\"state\":\"{state}\",\"usual\":{}}}", quoted(name), name == usual))
        })
        .collect();
    let waiting: Vec<String> = jobs.lines().filter_map(|line| line.split_whitespace().next()).filter(|job| job.rsplit_once('-').is_some_and(|parts| parts.1.parse::<u32>().is_ok())).map(quoted).collect();
    format!("{{\"printers\":[{}],\"jobs\":[{}]}}", all.join(","), waiting.join(","))
}

fn change(what: &str, name: &str) -> Option<bool> {
    if !name_is_good(name) {
        return None;
    }
    match what {
        // The address is looked up here. Nobody can hand one over to the part with all rights.
        "add" => {
            let (_, list) = cups(&["lpstat", "-l", "-e"]);
            let place = found(&list).into_iter().find(|one| one.0 == name).map(|one| one.1.to_owned());
            Some(place.is_some_and(|place| cups(&["lpadmin", "-p", name, "-E", "-v", &place, "-m", "everywhere"]).0))
        }
        "remove" => Some(cups(&["lpadmin", "-x", name]).0),
        "go" => Some(cups(&["cupsenable", name]).0),
        _ => None,
    }
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    let good = match words[..] {
        ["state"] => {
            // Without any printer CUPS calls that an error; it is an empty list.
            let user = env::var("USER").unwrap_or_default();
            let jobs = if name_is_good(&user) { cups(&["lpstat", "-u", &user]).1 } else { String::new() };
            println!("{}", answer(&cups(&["lpstat", "-p"]).1, &cups(&["lpstat", "-d"]).1, &jobs));
            cups(&["lpstat", "-r"]).1.contains("is running")
        }
        ["nearby"] => {
            let (_, list) = cups(&["lpstat", "-l", "-e"]);
            let names: Vec<String> = found(&list).iter().map(|one| quoted(one.0)).collect();
            println!("[{}]", names.join(","));
            true
        }
        ["use", name] if name_is_good(name) => cups(&["lpoptions", "-d", name]).0,
        ["test", name] if name_is_good(name) => cups(&["lp", "-d", name, PAGE]).0,
        ["cancel", job] if name_is_good(job) => cups(&["cancel", job]).0,
        ["add" | "remove" | "go", name] if name_is_good(name) => higher(&["change", words[0], name]).0,
        ["change", what, name] => match change(what, name) {
            Some(good) => good,
            None => return ExitCode::from(2),
        },
        _ => {
            eprintln!("Usage: shell-print state | nearby | use NAME | test NAME | cancel JOB | add NAME | remove NAME | go NAME");
            return ExitCode::from(2);
        }
    };
    if good { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

#[cfg(test)]
mod tests {
    use super::{answer, found, name_is_good};

    #[test]
    fn reads_what_cups_says() {
        let printers = "printer Office is idle.  enabled since Fri\nprinter Old disabled since Fri -\n\tPaused\nprinter Photo now printing Photo-7.  enabled since Fri";
        assert_eq!(
            answer(printers, "system default destination: Office", "Photo-7   ana   1024   Fri"),
            r#"{"printers":[{"name":"Office","state":"ready","usual":true},{"name":"Old","state":"stopped","usual":false},{"name":"Photo","state":"printing","usual":false}],"jobs":["Photo-7"]}"#
        );
        assert_eq!(answer("", "no system default destination", ""), r#"{"printers":[],"jobs":[]}"#);
    }

    #[test]
    fn only_new_printers_with_a_known_kind_of_address() {
        let list = "Office permanent ipp://localhost/printers/Office ipp://10.0.0.9/ipp/print\nHP_Hall network none ipps://HP.local:631/ipp/print\nOdd network none file:///etc/shadow\n-x network none ipp://a/";
        assert_eq!(found(list), [("HP_Hall", "ipps://HP.local:631/ipp/print")]);
    }

    #[test]
    fn names_that_are_no_names() {
        for bad in ["", "-x", "a b", "a/b", "a#b", "a\nb"] {
            assert!(!name_is_good(bad), "{bad:?}");
        }
        assert!(name_is_good("Büro_2"));
    }
}
