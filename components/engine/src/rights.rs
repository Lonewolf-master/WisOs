//! What programs from the app store may do. They run in a closed room; each opening can be shut.
//!
//!   shell-rights get                  each program with the openings it asks for, as JSON
//!   shell-rights set ID RIGHT on|off  for this user only; counts when the program starts again
//!
//! "on" gives back exactly what the program came with, and never more than that.
mod json;
mod settings;

use json::quoted;
use settings::{run, wait};
use std::env;
use std::process::ExitCode;
use std::time::Duration;

/// Name, key in the program's papers, what of it counts, option to give, option to take.
const RIGHTS: [(&str, &str, &[&str], &str, &str); 4] = [
    ("internet", "shared", &["network"], "--share=", "--unshare="),
    ("files", "filesystems", &[], "--filesystem=", "--nofilesystem="),
    ("devices", "devices", &["all"], "--device=", "--nodevice="),
    ("sound", "sockets", &["pulseaudio"], "--socket=", "--nosocket="),
];

/// The entries of one key under [Context].
fn entries<'a>(papers: &'a str, key: &str) -> Vec<&'a str> {
    let mut inside = false;
    for line in papers.lines() {
        if line.starts_with('[') {
            inside = line.trim() == "[Context]";
            continue;
        }
        match line.split_once('=') {
            Some((name, value)) if inside && name == key => return value.split(';').filter(|one| !one.is_empty()).collect(),
            _ => {}
        }
    }
    Vec::new()
}

/// What the program came with. A folder that is its own, such as its settings, is no opening.
fn asked(papers: &str, right: usize) -> Vec<&str> {
    let (_, key, counts, _, _) = RIGHTS[right];
    entries(papers, key).into_iter().filter(|one| !one.starts_with('!') && if counts.is_empty() { !one.starts_with("xdg-run") && !one.starts_with("xdg-config") } else { counts.contains(one) }).collect()
}

/// "home:ro" and "home" are the same place.
fn place(entry: &str) -> &str {
    ["ro", "rw", "create"].iter().find_map(|end| entry.strip_suffix(end).and_then(|one| one.strip_suffix(':'))).unwrap_or(entry)
}

fn is_open(now: &str, right: usize, asked: &[&str]) -> bool {
    let have = entries(now, RIGHTS[right].1);
    asked.iter().any(|one| have.iter().any(|other| place(other) == place(one)))
}

fn steps(papers: &str, right: usize, open: bool) -> Vec<String> {
    let (_, _, _, give, take) = RIGHTS[right];
    asked(papers, right).iter().map(|one| if open { format!("{give}{one}") } else { format!("{take}{}", place(one)) }).collect()
}

fn programs() -> Vec<(String, String)> {
    let (_, list) = wait(&["flatpak", "list", "--app", "--columns=application,name"], Duration::from_secs(20));
    list.lines().filter_map(|line| line.split_once('\t')).map(|(id, name)| (id.trim().to_owned(), name.trim().to_owned())).filter(|one| one.0.contains('.') && !one.0.starts_with('-')).collect()
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["get"] => {
            let all: Vec<String> = programs().iter().map(|(id, name)| {
                let (papers, now) = (run(&["flatpak", "info", "--show-metadata", id]).1, run(&["flatpak", "info", "--show-permissions", id]).1);
                let rights: Vec<String> = (0..RIGHTS.len()).filter_map(|right| {
                    let wanted = asked(&papers, right);
                    (!wanted.is_empty()).then(|| format!("{{\"id\":\"{}\",\"on\":{}}}", RIGHTS[right].0, is_open(&now, right, &wanted)))
                }).collect();
                format!("{{\"id\":{},\"name\":{},\"rights\":[{}]}}", quoted(id), quoted(name), rights.join(","))
            }).collect();
            println!("[{}]", all.join(","));
            ExitCode::SUCCESS
        }
        ["set", id, right, to @ ("on" | "off")] => {
            let (Some(right), true) = (RIGHTS.iter().position(|one| one.0 == right), programs().iter().any(|one| one.0 == id)) else { return ExitCode::from(2) };
            let steps = steps(&run(&["flatpak", "info", "--show-metadata", id]).1, right, to == "on");
            let mut all = vec!["flatpak", "override", "--user"];
            all.extend(steps.iter().map(String::as_str));
            all.push(id);
            if !steps.is_empty() && run(&all).0 { ExitCode::SUCCESS } else { ExitCode::FAILURE }
        }
        _ => {
            eprintln!("Usage: shell-rights get | set ID internet|files|devices|sound on|off");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::{asked, is_open, steps};

    const PAPERS: &str = "[Application]\nname=org.x.Y\nshared=no\n\n[Context]\nshared=network;ipc;\nsockets=x11;wayland;\ndevices=dri;\nfilesystems=home:ro;xdg-config/kdeglobals:ro;~/Games;\n";

    #[test]
    fn only_what_the_program_came_with() {
        assert_eq!(asked(PAPERS, 0), ["network"]);
        assert_eq!(asked(PAPERS, 1), ["home:ro", "~/Games"]);
        assert!(asked(PAPERS, 2).is_empty() && asked(PAPERS, 3).is_empty());
        assert_eq!(steps(PAPERS, 1, true), ["--filesystem=home:ro", "--filesystem=~/Games"]);
        assert_eq!(steps(PAPERS, 1, false), ["--nofilesystem=home", "--nofilesystem=~/Games"]);
        assert_eq!(steps(PAPERS, 0, false), ["--unshare=network"]);
    }

    #[test]
    fn knows_what_was_shut() {
        assert!(is_open(PAPERS, 1, &asked(PAPERS, 1)));
        assert!(!is_open("[Context]\nfilesystems=!home;!~/Games;\n", 1, &asked(PAPERS, 1)));
        assert!(!is_open("[Context]\nshared=ipc;\n", 0, &["network"]));
    }
}
