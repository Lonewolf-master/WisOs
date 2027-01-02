//! Hot corners, desktops and full screen, through KDE's window manager.
//!
//!   shell-desk state                  corners and full screen, as JSON
//!   shell-desk corner CORNER WHAT     topleft|topright|bottomleft|bottomright
//!                                     none|windows|desktops|program|desk|lock
//!   shell-desk fullscreen on|off      a full-screen window gets a desktop of its own
//!   shell-desk add PLACE              one more desktop, counted from 0
//!   shell-desk remove|go ID
//!   shell-desk rename ID NAME         another name for a desktop
//!   shell-desk folder                 asks for a folder and prints its address
mod address;
mod json;
mod settings;

use json::quoted;
use settings::{Settings, read, run, setting, variable, wait, write};
use std::env;
use std::process::ExitCode;
use std::time::Duration;

/// `KWin` counts the edges clockwise from the top, and keeps them in two kinds of places.
const CORNERS: [(&str, u32, &str); 4] = [("topright", 1, "TopRight"), ("bottomright", 3, "BottomRight"), ("bottomleft", 5, "BottomLeft"), ("topleft", 7, "TopLeft")];
/// What a corner can do; the last is what a new user has.
const LISTS: [(&str, &str, &str, &str); 3] = [("windows", "Effect-overview", "BorderActivate", "7"), ("desktops", "Effect-overview", "GridBorderActivate", ""), ("program", "Effect-windowview", "BorderActivateClass", "")];
const WORDS: [(&str, &str); 2] = [("desk", "ShowDesktop"), ("lock", "LockScreen")];
/// `KWin` knows these too; a corner must not be left in one of them.
const OTHERS: [&str; 3] = ["BorderActivate", "BorderActivateAll", "BorderActivateClassCurrentDesktop"];

fn edges(all: &Settings, group: &str, key: &str, usual: &str) -> Vec<u32> {
    setting(all, group, key).unwrap_or(usual).split(',').filter_map(|one| one.trim().parse().ok()).collect()
}

fn corner(all: &Settings, number: u32, word: &str) -> &'static str {
    if let Some(list) = LISTS.iter().rev().find(|one| edges(all, one.1, one.2, one.3).contains(&number)) {
        return list.0;
    }
    let said = setting(all, "ElectricBorders", word).unwrap_or("None");
    WORDS.iter().find(|one| one.1.eq_ignore_ascii_case(said)).map_or("none", |one| one.0)
}

/// `KWin` reads its settings again; its effects are asked one by one.
fn again() -> bool {
    let mut good = run(&["busctl", "--user", "call", "org.kde.KWin", "/KWin", "org.kde.KWin", "reconfigure"]).0;
    for effect in ["overview", "windowview"] {
        good &= run(&["busctl", "--user", "call", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "reconfigureEffect", "s", effect]).0;
    }
    good
}

fn set_corner(number: u32, word: &str, what: &str) -> bool {
    let all = read("kwinrc");
    let mut good = write(&[], "kwinrc", "ElectricBorders", word, WORDS.iter().find(|one| one.0 == what).map_or("None", |one| one.1));
    for (name, group, key, usual) in LISTS.into_iter().chain(OTHERS.map(|key| ("", "Effect-windowview", key, ""))) {
        let was = edges(&all, group, key, usual);
        let mut now: Vec<u32> = was.iter().copied().filter(|one| *one != number).collect();
        if name == what {
            now.push(number);
        }
        if now != was {
            good &= write(&[], "kwinrc", group, key, &now.iter().map(u32::to_string).collect::<Vec<_>>().join(","));
        }
    }
    again() && good
}

fn is_id(text: &str) -> bool {
    text.len() == 36 && text.chars().all(|one| one.is_ascii_hexdigit() || one == '-')
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    Some(match *words {
        ["state"] => {
            let all = read("kwinrc");
            let corners: Vec<String> = CORNERS.iter().map(|one| format!("\"{}\": {}", one.0, quoted(corner(&all, one.1, one.2)))).collect();
            println!("{{\"corners\": {{{}}}, \"fullscreen\": {}}}", corners.join(", "), setting(&all, "Plugins", "wisos-fullscreenEnabled") == Some("true"));
            true
        }
        ["corner", name, what] => {
            let (_, number, word) = CORNERS.into_iter().find(|one| one.0 == name)?;
            if what != "none" && !LISTS.iter().map(|one| one.0).chain(WORDS.map(|one| one.0)).any(|one| one == what) {
                return None;
            }
            set_corner(number, word, what)
        }
        ["fullscreen", to @ ("on" | "off")] => write(&["--type", "bool"], "kwinrc", "Plugins", "wisos-fullscreenEnabled", if to == "on" { "true" } else { "false" }) && again(),
        ["add", place] if place.parse::<u32>().is_ok() => run(&["busctl", "--user", "call", "org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "createDesktop", "us", place, ""]).0,
        ["remove", ident] if is_id(ident) => run(&["busctl", "--user", "call", "org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "removeDesktop", "s", ident]).0,
        ["go", ident] if is_id(ident) => run(&["busctl", "--user", "set-property", "org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "current", "s", ident]).0,
        ["rename", ident, name] if is_id(ident) && !name.trim().is_empty() => {
            let name: String = name.trim().chars().take(40).collect();
            run(&["busctl", "--user", "call", "org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager", "setDesktopName", "ss", "--", ident, &name]).0
        }
        ["folder"] => {
            // Somebody chooses, so this may take as long as it takes.
            let (good, place) = wait(&["kdialog", "--title", "A folder for the Dock", "--getexistingdirectory", &variable("HOME", "/")], Duration::from_secs(86400));
            if good {
                println!("{}", address::of(place.as_ref()));
            }
            good
        }
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => ExitCode::FAILURE,
        None => {
            eprintln!("Usage: shell-desk state | corner CORNER WHAT | fullscreen on|off | add PLACE | remove ID | go ID | rename ID NAME | folder");
            ExitCode::from(2)
        }
    }
}
