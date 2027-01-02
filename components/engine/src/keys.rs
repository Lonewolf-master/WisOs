//! Which keyboard layouts there are and which this user types with.
//!
//!   shell-keys get                 as JSON: "now" and "all"
//!   shell-keys set LAYOUT[:KIND]…  one to four, the first is the usual one; at once
//!
//! For example: shell-keys set us de:nodeadkeys
mod json;
mod settings;

use json::quoted;
use settings::{read, run, setting, variable, write};
use std::process::ExitCode;
use std::{env, fs};

/// Linux keeps no more than this many at a time.
const MOST: usize = 4;

/// Name for the computer, such as "de:nodeadkeys", and name for people.
fn known() -> Vec<(String, String)> {
    let all = fs::read_to_string(variable("WISOS_XKB", "/usr/share/X11/xkb/rules/evdev.lst")).unwrap_or_default();
    let (mut part, mut found) = ("", Vec::new());
    for line in all.lines() {
        if let Some(name) = line.strip_prefix("! ") {
            part = name.trim();
        } else if let Some((code, rest)) = line.trim().split_once(char::is_whitespace) {
            let rest = rest.trim();
            match (part, rest.split_once(": ")) {
                // Not a keyboard of a language, but a place for one's own.
                ("layout", _) if code != "custom" => found.push((code.to_owned(), rest.to_owned())),
                ("variant", Some((layout, name))) => found.push((format!("{layout}:{code}"), name.to_owned())),
                _ => {}
            }
        }
    }
    found.sort_by(|one, other| one.1.cmp(&other.1));
    found
}

fn pairs(layouts: &str, kinds: &str) -> Vec<String> {
    let mut kinds = kinds.split(',');
    layouts.split(',').map(str::trim).map(|layout| (layout, kinds.next().unwrap_or("").trim())).filter(|one| !one.0.is_empty())
        .map(|(layout, kind)| if kind.is_empty() { layout.to_owned() } else { format!("{layout}:{kind}") }).collect()
}

/// The user's own, or else those of the whole PC.
fn now() -> Vec<String> {
    let all = read("kxkbrc");
    let mine = |key: &str| setting(&all, "Layout", key).unwrap_or("");
    if mine("Use") == "true" && !mine("LayoutList").is_empty() {
        return pairs(mine("LayoutList"), mine("VariantList"));
    }
    let (_, said) = run(&["localectl", "status"]);
    let of = |key: &str| said.lines().find_map(|line| line.trim().strip_prefix(key)).map_or("", str::trim).to_owned();
    let found = pairs(&of("X11 Layout:"), &of("X11 Variant:"));
    if found.is_empty() { vec!["us".into()] } else { found }
}

fn get() -> String {
    let all: Vec<String> = known().iter().map(|(code, name)| format!("{{\"code\":{},\"name\":{}}}", quoted(code), quoted(name))).collect();
    format!("{{\"now\":[{}],\"all\":[{}]}}", now().iter().map(|one| quoted(one)).collect::<Vec<_>>().join(","), all.join(","))
}

fn set(wanted: &[String]) -> bool {
    let known = known();
    let twice = wanted.iter().enumerate().any(|(place, one)| wanted[..place].contains(one));
    if wanted.is_empty() || wanted.len() > MOST || twice || !wanted.iter().all(|one| known.iter().any(|other| other.0 == *one)) {
        return false;
    }
    let half = |second: bool| wanted.iter().map(|one| one.split_once(':').map_or(if second { "" } else { one.as_str() }, |(layout, kind)| if second { kind } else { layout })).collect::<Vec<_>>().join(",");
    write(&[], "kxkbrc", "Layout", "LayoutList", &half(false)) && write(&[], "kxkbrc", "Layout", "VariantList", &half(true))
        && write(&["--type", "bool"], "kxkbrc", "Layout", "Use", "true")
        // The window manager listens to this.
        && run(&["busctl", "--user", "emit", "/Layouts", "org.kde.keyboard", "reloadConfig"]).0
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    match words.split_first() {
        Some((first, [])) if first == "get" => println!("{}", get()),
        Some((first, rest)) if first == "set" => {
            if !set(rest) {
                return ExitCode::FAILURE;
            }
        }
        _ => {
            eprintln!("Usage: shell-keys get | set LAYOUT[:KIND]...");
            return ExitCode::from(2);
        }
    }
    ExitCode::SUCCESS
}
