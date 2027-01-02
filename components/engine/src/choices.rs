//! The simple choices of Settings. Which there are stands in choices.json, for every design.
//!
//!   shell-choices get             all choices of this PC and what is chosen, as JSON
//!   shell-choices set ID OPTION   only what stands in that file can be set
//!   shell-choices follow light|dark   the time of day changed; counts only when the user wants that
//!
//! KDE and Linux keep the settings; "after" says who has to be told that one changed.
//! Written are files of the user only: no administrator, no password.
mod json;
mod settings;

use json::{Value, quoted};
use settings::{Settings, read, run, setting, variable, write};
use std::collections::HashMap;
use std::path::PathBuf;
use std::process::ExitCode;
use std::{env, fs};

const DEVICE: &str = "org.kde.KWin.InputDevice";

#[allow(clippy::float_cmp)] // Both are read from text, so the same text gives the same number.
fn same(one: &str, other: &str) -> bool {
    match (one.parse::<f64>(), other.parse::<f64>()) {
        (Ok(one), Ok(other)) => one == other,
        _ => one.eq_ignore_ascii_case(other),
    }
}

/// The option that fits what the files say, or "" when somebody set something else.
fn chosen<'a>(choice: &'a Value, files: &mut HashMap<String, Settings>) -> &'a str {
    let options = choice.get("options").list();
    let Some(usual) = options.iter().find(|one| one.at(0) == choice.get("default")) else { return "" };
    let now: Vec<String> = choice.get("keys").list().iter().zip(usual.at(2).list()).map(|(key, instead)| {
        let file = files.entry(key.at(0).text().to_owned()).or_insert_with(|| read(key.at(0).text()));
        setting(file, key.at(1).text(), key.at(2).text()).unwrap_or(instead.text()).to_owned()
    }).collect();
    options.iter().find(|one| now.iter().zip(one.at(2).list()).all(|(now, value)| same(now, value.text()))).map_or("", |one| one.at(0).text())
}

fn place(device: &str) -> String {
    format!("/org/kde/KWin/InputDevice/{device}")
}

/// Mice or touchpads, as the window manager knows them.
fn devices(what: &str) -> Vec<String> {
    let (good, text) = run(&["busctl", "--user", "--json=short", "call", "org.kde.KWin", "/org/kde/KWin/InputDevice", "org.freedesktop.DBus.Properties", "Get", "ss", "org.kde.KWin.InputDeviceManager", "devicesSysNames"]);
    let Some(all) = good.then(|| json::read(&text)).flatten() else { return Vec::new() };
    let wanted = if what == "touchpad" { ["b", "true", "b", "true"] } else { ["b", "true", "b", "false"] };
    all.get("data").at(0).get("data").list().iter().map(|one| one.text().to_owned()).filter(|name| {
        let (good, kind) = run(&["busctl", "--user", "get-property", "org.kde.KWin", &place(name), DEVICE, "pointer", "touchpad"]);
        good && kind.split_whitespace().eq(wanted)
    }).collect()
}

fn property(device: &str, name: &str) -> String {
    let (good, text) = run(&["busctl", "--user", "get-property", "org.kde.KWin", &place(device), DEVICE, name]);
    if good { text.split_whitespace().last().unwrap_or("").to_owned() } else { String::new() }
}

/// KDE's own helper also tells every open program. Its folder carries the kind of processor.
fn changer() -> String {
    let found = fs::read_dir("/usr/lib").into_iter().flatten().flatten().map(|one| one.path().join("libexec/plasma-changeicons")).find(|one| one.exists());
    variable("WISOS_CHANGEICONS", &found.map_or_else(|| "plasma-changeicons".to_owned(), |one| one.display().to_string()))
}

/// Our two designs have colours of their own; the others take the usual ones. The window frame takes
/// its colours from them. Our own frame waits until it is clear that it does not hold up the desktop.
fn paint(look: &str) -> bool {
    let home = PathBuf::from(variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", "/"))));
    let design = fs::read_to_string(home.join("wisos-desktop")).or_else(|_| fs::read_to_string(variable("WISOS_DEFAULT_DESKTOP", "/usr/share/wisos/desktop-default")));
    let name = match design.as_deref().map_or("waterline", str::trim) {
        "waterline" => "Waterline",
        "horizon" => "Horizon",
        _ => return run(&["plasma-apply-colorscheme", if look == "dark" { "BreezeDark" } else { "BreezeLight" }]).0,
    };
    let wanted = format!("WisOs{name}{}", if look == "dark" { "Dark" } else { "Light" });
    let good = run(&["plasma-apply-colorscheme", &wanted]).0;
    for (key, value) in [("library", "org.kde.breeze"), ("theme", "Breeze")] {
        run(&["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", key, value]);
    }
    run(&["busctl", "--user", "call", "org.kde.KWin", "/KWin", "org.kde.KWin", "reconfigure"]);
    good
}

fn is_auto() -> bool {
    setting(&read("kdeglobals"), "WisOs", "Look") == Some("auto")
}

fn is_dark() -> &'static str {
    let all = read("kdeglobals");
    let colour = setting(&all, "Colors:Window", "BackgroundNormal").unwrap_or("239,240,241");
    let sum: u32 = colour.split(|sign: char| !sign.is_ascii_digit()).filter_map(|one| one.parse::<u32>().ok()).take(3).map(|one| one.min(255)).sum();
    if sum < 384 { "dark" } else { "light" }
}

const LETTERS: &str = "Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1";

fn letters() -> String {
    setting(&read("kdeglobals"), "General", "font").unwrap_or(LETTERS).split(',').nth(1).unwrap_or("").to_owned()
}

fn set_letters(to: &str) -> bool {
    let Ok(to) = to.parse::<u32>() else { return false };
    let all = read("kdeglobals");
    let now = setting(&all, "General", "font").unwrap_or(LETTERS);
    let fixed = format!("Noto Sans Mono,{}", now.split_once(',').map_or("10", |one| one.1));
    let mut good = true;
    for (key, less) in [("font", 0), ("menuFont", 0), ("toolBarFont", 0), ("smallestReadableFont", 2), ("fixed", 0)] {
        let font = setting(&all, "General", key).unwrap_or(if key == "fixed" { &fixed } else { now });
        let size = to.saturating_sub(less).to_string();
        let parts: Vec<&str> = font.split(',').enumerate().map(|(i, one)| if i == 1 { size.as_str() } else { one }).collect();
        good &= write(&["--notify"], "kdeglobals", "General", key, &parts.join(","));
    }
    good
}

fn table() -> Vec<Value> {
    let path = variable("WISOS_CHOICES", "/usr/share/wisos/shell/choices.json");
    match fs::read_to_string(path).ok().and_then(|text| json::read(&text)) {
        Some(Value::List(all)) => all,
        _ => Vec::new(),
    }
}

fn everything() -> String {
    let power = PathBuf::from(variable("WISOS_POWER", "/sys/class/power_supply"));
    let battery = fs::read_dir(power).is_ok_and(|all| all.flatten().any(|one| one.file_name().to_string_lossy().starts_with("BAT")));
    let (mut files, mut known, mut found) = (HashMap::new(), HashMap::new(), Vec::new());
    for choice in &table() {
        if choice.get("need").text() == "battery" && !battery {
            continue;
        }
        let options = choice.get("options").list();
        let now = match choice.get("special").text() {
            "input" => {
                let what = choice.get("what").text();
                let Some(first) = known.entry(what.to_owned()).or_insert_with(|| devices(what)).first() else { continue };
                let now = property(first, choice.get("property").text());
                if now.is_empty() {
                    continue;
                }
                options.iter().find(|one| same(one.at(0).text(), &now)).map_or("", |one| one.at(0).text()).to_owned()
            }
            "dark" => if is_auto() { "auto" } else { is_dark() }.to_owned(),
            "letters" => letters(),
            _ => chosen(choice, &mut files).to_owned(),
        };
        let text = |key: &str| quoted(choice.get(key).text());
        let shown: Vec<String> = options.iter().map(|one| format!("[{},{}]", quoted(one.at(0).text()), quoted(one.at(1).text()))).collect();
        found.push(format!(
            "{{\"id\":{},\"page\":{},\"name\":{},\"hint\":{},\"words\":{},\"switch\":{},\"options\":[{}],\"now\":{}}}",
            text("id"), text("page"), text("name"), text("hint"), text("words"),
            options.first().is_some_and(|one| one.at(1).text().is_empty()), shown.join(","), quoted(&now)
        ));
    }
    format!("[{}]", found.join(","))
}

/// Nothing when there is no such choice.
fn change(name: &str, option: &str) -> Option<bool> {
    let all = table();
    let choice = all.iter().find(|one| one.get("id").text() == name)?;
    let to = choice.get("options").list().iter().find(|one| one.at(0).text() == option)?;
    match choice.get("special").text() {
        "input" => {
            let property = choice.get("property").text();
            let shape = if property == "pointerAcceleration" { "d" } else { "b" };
            let found = devices(choice.get("what").text());
            // Every one is told, also when another did not listen.
            let told: Vec<bool> = found.iter().map(|one| run(&["busctl", "--user", "set-property", "org.kde.KWin", &place(one), DEVICE, property, shape, option]).0).collect();
            return Some(!told.is_empty() && told.iter().all(|one| *one));
        }
        // With "auto" the desktop says when, because it has the clock.
        "dark" => return Some(write(&["--notify"], "kdeglobals", "WisOs", "Look", option) && (option == "auto" || paint(option))),
        "letters" => return Some(set_letters(option)),
        _ => {}
    }
    for (key, value) in choice.get("keys").list().iter().zip(to.at(2).list()) {
        if !write(&["--notify"], key.at(0).text(), key.at(1).text(), key.at(2).text(), value.text()) {
            return Some(false);
        }
    }
    match choice.get("after").text() {
        "pointer" => {
            let all = read("kcminputrc");
            let theme = setting(&all, "Mouse", "cursorTheme").unwrap_or("breeze_cursors");
            return Some(run(&["plasma-apply-cursortheme", theme, "--size", to.at(2).at(0).text()]).0);
        }
        "pointer-colour" => {
            let size = setting(&read("kcminputrc"), "Mouse", "cursorSize").unwrap_or("24").to_owned();
            return Some(run(&["plasma-apply-cursortheme", to.at(2).at(0).text(), "--size", &size]).0);
        }
        // Each design has its own colours, so the second kind of folder stands beside each.
        "folders" => {
            let all = read("kdeglobals");
            let now = setting(&all, "Icons", "Theme").unwrap_or("");
            let base = now.strip_suffix("-Thick").or_else(|| now.strip_suffix("-Yellow")).unwrap_or(now);
            let base = if base.starts_with("WisOs-") { base } else { "WisOs-Waterline" };
            let wanted = match option {
                "thick" => format!("{base}-Thick"),
                "yellow" => format!("{base}-Yellow"),
                _ => base.to_owned(),
            };
            return Some(run(&[&changer(), &wanted]).0);
        }
        // Other programs have one colour for light and dark, which stands beside the option.
        "accent" => {
            let colour = to.at(3).text();
            return Some(if colour.is_empty() {
                run(&["kwriteconfig6", "--notify", "--file", "kdeglobals", "--group", "General", "--key", "AccentColor", "--delete", ""]).0
            } else {
                run(&["plasma-apply-colorscheme", "--accent-color", colour]).0
            });
        }
        // KDE's helper for sticks reads its file only when it starts, and ends itself when it is off.
        "sticks" => {
            let on = option == "on";
            let call = ["busctl", "--user", "call", "org.kde.kded6", "/kded", "org.kde.kded6"];
            for more in [&["unloadModule", "s", "device_automounter"][..], &["setModuleAutoloading", "sb", "device_automounter", if on { "true" } else { "false" }], &["loadModule", "s", "device_automounter"]] {
                if on || more[0] != "loadModule" {
                    run(&[&call[..], more].concat());
                }
            }
        }
        "kwin" => drop(run(&["busctl", "--user", "call", "org.kde.KWin", "/KWin", "org.kde.KWin", "reconfigure"])),
        "lock" => drop(run(&["busctl", "--user", "call", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.kde.screensaver", "configure"])),
        "power" => {
            for one in ["reparseConfiguration", "refreshStatus"] {
                run(&["busctl", "--user", "call", "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", one]);
            }
        }
        // The others read their file again by themselves, because it is written with a notice.
        _ => {}
    }
    Some(true)
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["get"] => println!("{}", everything()),
        // From the desktop, in the morning and in the evening.
        ["follow", now @ ("light" | "dark")] => {
            if is_auto() && is_dark() != now && !paint(now) {
                return ExitCode::FAILURE;
            }
        }
        ["set", name, option] => match change(name, option) {
            Some(true) => {}
            Some(false) => return ExitCode::FAILURE,
            None => return ExitCode::from(2),
        },
        _ => {
            eprintln!("Usage: shell-choices get | set ID OPTION | follow light|dark");
            return ExitCode::from(2);
        }
    }
    ExitCode::SUCCESS
}
