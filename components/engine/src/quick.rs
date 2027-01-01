//! What the quick controls ask of the system, through the parts Linux and KDE already have.
//!
//!   shell-quick state                     everything the controls show, as JSON
//!   shell-quick airplane on|off           all radios; "off" brings back only what was on
//!   shell-quick vpn UUID on|off
//!   shell-quick screens one|other|same|right|left|back    "back": as it was before the last change
//!   shell-quick screen NAME mode ID | scale 100-300 | turn normal|left|right|inverted
//!   shell-quick warmth 2000-6500          colour of the night light, in kelvin
//!   shell-quick sticky on|off             keys such as Shift stay pressed
//!   shell-quick press reader|larger|smaller|normal|invert
//!   shell-quick near                      devices nearby that can take files, as JSON
//!   shell-quick send ID [FILE...]         sends these files there; without any it asks for them
mod json;
mod settings;

use json::{Value, quoted};
use settings::{read, run, setting, variable, wait, write};
use std::collections::HashSet;
use std::path::PathBuf;
use std::process::ExitCode;
use std::time::Duration;
use std::{env, fs, thread};

/// Shortcuts that KDE's parts offer under these names.
const PRESS: [(&str, &str, &str); 5] = [
    ("reader", "kaccess", "Toggle Screen Reader On and Off"), ("larger", "kwin", "view_zoom_in"), ("smaller", "kwin", "view_zoom_out"),
    ("normal", "kwin", "view_actual_size"), ("invert", "kwin", "Invert"),
];

// Radios

fn config() -> PathBuf {
    variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", ""))).into()
}

fn airplane() -> String {
    let there = fs::read_dir(variable("WISOS_RADIOS", "/sys/class/rfkill")).is_ok_and(|mut all| all.next().is_some());
    format!("{{\"there\":{there},\"on\":{}}}", config().join("wisos-airplane").exists())
}

fn bluetooth(to: &str) -> bool {
    run(&["bluetoothctl", "power", to]).0
}

fn set_airplane(on: bool) -> bool {
    let kept = config().join("wisos-airplane");
    if on == kept.exists() {
        return true;
    }
    if on {
        let mut was: Vec<&str> = ["wifi", "wwan"].into_iter().filter(|one| run(&["nmcli", "radio", one]).1 == "enabled").collect();
        let mut good = run(&["nmcli", "radio", "all", "off"]).0;
        if wait(&["bluetoothctl", "show"], Duration::from_secs(5)).1.contains("Powered: yes") {
            was.push("bluetooth");
            good &= bluetooth("off");
        }
        // Also when one part failed: switching it off again must bring the rest back.
        return fs::create_dir_all(config()).and_then(|()| fs::write(kept, was.join(" "))).is_ok() && good;
    }
    let Ok(was) = fs::read_to_string(&kept) else { return false };
    if fs::remove_file(kept).is_err() {
        return false;
    }
    let mut good = true;
    for one in was.split_whitespace() {
        // Each one is asked, also when another did not come back.
        good &= if one == "bluetooth" { bluetooth("on") } else { run(&["nmcli", "radio", one, "on"]).0 };
    }
    good
}

// Private networks

/// nmcli puts a stroke before signs that would part the columns.
fn bare(text: &str) -> String {
    let mut signs = text.chars();
    let mut out = String::new();
    while let Some(sign) = signs.next() {
        out.push(if sign == '\\' { signs.next().unwrap_or(sign) } else { sign });
    }
    out
}

fn vpns() -> String {
    let (_, text) = run(&["nmcli", "-t", "-f", "UUID,TYPE,ACTIVE,NAME", "connection", "show"]);
    let found: Vec<String> = text.lines().filter_map(|line| {
        let mut parts = line.splitn(4, ':');
        let (id, kind, active, name) = (parts.next()?, parts.next()?, parts.next()?, parts.next()?);
        ["vpn", "wireguard"].contains(&kind).then(|| format!("{{\"id\":{},\"name\":{},\"on\":{}}}", quoted(id), quoted(&bare(name)), active == "yes"))
    }).collect();
    format!("[{}]", found.join(","))
}

// Screens

fn number(value: &Value) -> Option<f64> {
    if let Value::Number(number) = value { Some(*number) } else { None }
}

#[derive(Clone)]
struct Mode {
    id: String,
    size: (f64, f64),
    rate: f64,
}

#[derive(Clone)]
struct Screen {
    name: String,
    shown: String,
    on: bool,
    place: (f64, f64),
    scale: f64,
    turn: &'static str,
    modes: Vec<Mode>,
    now: String,
}

/// How a screen can stand, and the number KDE has for it.
const TURNS: [(&str, f64); 4] = [("normal", 1.0), ("left", 2.0), ("inverted", 4.0), ("right", 8.0)];

fn screen(one: &Value) -> Screen {
    let id = |value: &Value| number(value).map_or_else(|| value.text().to_owned(), |one| one.to_string());
    let name = one.get("name").text().to_owned();
    let words: Vec<&str> = [one.get("vendor").text(), one.get("model").text()].into_iter().filter(|word| !word.is_empty()).collect();
    let part = |key: &str, half: &str| number(one.get(key).get(half)).unwrap_or(0.0);
    Screen {
        shown: if words.is_empty() { name.clone() } else { words.join(" ") },
        name,
        on: one.get("enabled") == &Value::Bool(true),
        place: (part("pos", "x"), part("pos", "y")),
        scale: number(one.get("scale")).filter(|one| *one > 0.0).unwrap_or(1.0),
        turn: TURNS.iter().find(|turn| number(one.get("rotation")) == Some(turn.1)).map_or("normal", |turn| turn.0),
        modes: one.get("modes").list().iter().filter_map(|mode| {
            let size = mode.get("size");
            Some(Mode { id: id(mode.get("id")), size: (number(size.get("width"))?, number(size.get("height"))?), rate: number(mode.get("refreshRate")).unwrap_or(0.0) })
        }).collect(),
        now: id(one.get("currentModeId")),
    }
}

impl Screen {
    fn mode(&self) -> Option<&Mode> {
        self.modes.iter().find(|one| one.id == self.now)
    }

    /// Its width on the desk, after turning and enlarging.
    fn wide(&self) -> f64 {
        self.mode().or(self.modes.first()).map_or(1920.0, |mode| (if ["left", "right"].contains(&self.turn) { mode.size.1 } else { mode.size.0 } / self.scale).round())
    }

    /// In percent. Smaller than this, the windows of Settings would not fit any more.
    fn scales(&self) -> Vec<u32> {
        let short = self.mode().map_or(0.0, |mode| mode.size.0.min(mode.size.1));
        (4..=12).map(|one| one * 25).filter(|one| *one == 100 || short * 100.0 / f64::from(*one) >= 480.0).collect()
    }

    fn told(&self) -> String {
        let modes: Vec<String> = self.modes.iter().map(|one| format!("{{\"id\":{},\"wide\":{},\"high\":{},\"rate\":{}}}", quoted(&one.id), one.size.0, one.size.1, one.rate)).collect();
        format!("{{\"name\":{},\"shown\":{},\"scale\":{},\"scales\":{:?},\"turn\":\"{}\",\"mode\":{},\"modes\":[{}]}}",
            quoted(&self.name), quoted(&self.shown), (self.scale * 100.0).round(), self.scales(), self.turn, quoted(&self.now), modes.join(","))
    }

    /// The words for kscreen-doctor that make it as it is now.
    fn as_it_is(&self) -> Vec<String> {
        let name = format!("output.{}", self.name);
        if !self.on {
            return vec![format!("{name}.disable")];
        }
        let mut words = vec![format!("{name}.enable")];
        words.extend(self.mode().map(|mode| format!("{name}.mode.{}", mode.id)));
        words.extend([format!("{name}.scale.{}", self.scale), format!("{name}.rotation.{}", self.turn), format!("{name}.position.{},{}", self.place.0, self.place.1)]);
        words
    }
}

fn outputs() -> Vec<Screen> {
    let said = json::read(&run(&["kscreen-doctor", "-j"]).1).unwrap_or(Value::Null);
    let mut found: Vec<&Value> = said.get("outputs").list().iter().filter(|one| one.get("connected") == &Value::Bool(true)).collect();
    // The screen of a laptop comes first, then the one that counts most.
    found.sort_by(|one, other| {
        let key = |one: &Value| (!["eDP", "LVDS", "DSI"].iter().any(|kind| one.get("name").text().starts_with(kind)), number(one.get("priority")).filter(|one| *one > 0.0).unwrap_or(99.0));
        let (one, other) = (key(one), key(other));
        one.0.cmp(&other.0).then(one.1.total_cmp(&other.1))
    });
    found.into_iter().map(screen).collect()
}

#[allow(clippy::float_cmp)] // Both come from the same text, as whole numbers.
fn arrangement(found: &[Screen]) -> &'static str {
    let on: Vec<&Screen> = found.iter().filter(|one| one.on).collect();
    match on[..] {
        _ if found.len() < 2 => "one",
        [] => "one",
        [_] => if found[0].on { "one" } else { "other" },
        [first, second, ..] if first.place == second.place => "same",
        [first, second, ..] => if second.place.0 < first.place.0 { "left" } else { "right" },
    }
}

/// Words for kscreen-doctor, or nothing when these screens cannot do it.
fn orders(what: &str, first: &Screen, second: &Screen) -> Option<Vec<String>> {
    let (a, b) = (format!("output.{}", first.name), format!("output.{}", second.name));
    Some(match what {
        "one" => vec![format!("{a}.enable"), format!("{a}.position.0,0"), format!("{b}.disable")],
        "other" => vec![format!("{b}.enable"), format!("{b}.position.0,0"), format!("{a}.disable")],
        "right" | "left" => {
            let places = if what == "right" { (0.0, first.wide()) } else { (second.wide(), 0.0) };
            vec![format!("{a}.enable"), format!("{b}.enable"), format!("{a}.position.{},0", places.0), format!("{b}.position.{},0", places.1)]
        }
        // The same picture needs a size that both screens know.
        _ => {
            let size = |mode: &Mode| (mode.size.0.to_bits(), mode.size.1.to_bits());
            let known: HashSet<_> = second.modes.iter().map(size).collect();
            let best = first.modes.iter().filter(|one| known.contains(&size(one))).max_by(|one, other| (one.size.0 * one.size.1).total_cmp(&(other.size.0 * other.size.1))).map(size)?;
            let mut words = Vec::new();
            for (one, name) in [(first, a), (second, b)] {
                let mode = one.modes.iter().filter(|mode| size(mode) == best).max_by(|one, other| one.rate.total_cmp(&other.rate))?;
                words.extend([format!("{name}.enable"), format!("{name}.mode.{}", mode.id), format!("{name}.scale.1"), format!("{name}.position.0,0")]);
            }
            words
        }
    })
}

fn arrange(words: &[String]) -> bool {
    run(&["kscreen-doctor"].into_iter().chain(words.iter().map(String::as_str)).collect::<Vec<_>>()).0
}

fn kept() -> PathBuf {
    env::var_os("XDG_RUNTIME_DIR").filter(|one| !one.is_empty()).map_or_else(config, PathBuf::from).join("wisos-screens.json")
}

/// Changes the screens, after the way back is written down. Without that nothing is changed.
fn change(found: &[Screen], words: &[String]) -> bool {
    // First what gets switched on: there is always at least one screen with a picture.
    let before: Vec<String> = found.iter().filter(|one| one.on).chain(found.iter().filter(|one| !one.on)).flat_map(Screen::as_it_is).map(|one| quoted(&one)).collect();
    fs::write(kept(), format!("[{}]", before.join(","))).is_ok() && arrange(words)
}

/// One screen gets another size, scale or turn; those beside it make room.
#[allow(clippy::float_cmp)] // Places are whole numbers from the same text.
fn set_screen(name: &str, what: &str, to: &str) -> bool {
    let found = outputs();
    let mut next = found.clone();
    let Some(one) = next.iter_mut().find(|one| one.on && one.name == name) else { return false };
    match what {
        "mode" if one.modes.iter().any(|mode| mode.id == to) => {
            to.clone_into(&mut one.now);
            // A scale that fitted the old size may be too large for this one.
            let most = f64::from(one.scales().last().copied().unwrap_or(100)) / 100.0;
            one.scale = one.scale.min(most);
        }
        "scale" => match to.parse::<u32>() {
            Ok(percent) if one.scales().contains(&percent) => one.scale = f64::from(percent) / 100.0,
            _ => return false,
        },
        "turn" => match TURNS.iter().find(|turn| turn.0 == to) {
            Some(turn) => one.turn = turn.0,
            None => return false,
        },
        _ => return false,
    }
    let mut row: Vec<&mut Screen> = next.iter_mut().filter(|one| one.on).collect();
    row.sort_by(|one, other| one.place.0.total_cmp(&other.place.0));
    // Only when they stand side by side. The same picture, or one above the other, stays.
    if row.windows(2).all(|two| two[0].place.0 < two[1].place.0 && two[0].place.1 == two[1].place.1) {
        let mut x = 0.0;
        for one in row {
            one.place.0 = x;
            x += one.wide();
        }
    }
    let words: Vec<String> = next.iter().filter(|one| one.on).flat_map(Screen::as_it_is).collect();
    change(&found, &words)
}

fn set_screens(what: &str) -> bool {
    if what == "back" {
        let Some(words) = fs::read_to_string(kept()).ok().and_then(|text| json::read(&text)) else { return false };
        let words: Vec<String> = words.list().iter().map(|one| one.text().to_owned()).collect();
        return !words.is_empty() && (arrange(&words) || arrange(&words));
    }
    let found = outputs();
    let [first, second, ..] = &found[..] else { return false };
    let Some(words) = orders(what, first, second) else { return false };
    change(&found, &words)
}

fn screens() -> String {
    let found = outputs();
    let on: Vec<String> = found.iter().filter(|one| one.on).map(Screen::told).collect();
    format!("{{\"names\":[{}],\"now\":\"{}\"}},\"outputs\":[{}]", found.iter().map(|one| quoted(&one.shown)).collect::<Vec<_>>().join(","), arrangement(&found), on.join(","))
}

// Files to what is nearby

fn is_device(id: &str) -> bool {
    id.len() >= 8 && id.chars().all(|one| one.is_ascii_alphanumeric() || "_-".contains(one)) && !id.starts_with('-')
}

fn near() -> Vec<(String, String)> {
    run(&["kdeconnect-cli", "--list-available", "--id-name-only"]).1.lines().filter_map(|line| {
        let (id, name) = line.split_once(' ').unwrap_or((line, ""));
        is_device(id).then(|| (id.to_owned(), if name.is_empty() { id } else { name }.to_owned()))
    }).collect()
}

fn send(id: &str, files: &[&str]) -> bool {
    let asked;
    let mut files = files.to_vec();
    if files.is_empty() {
        // Somebody chooses, so this may take as long as it takes.
        asked = wait(&["kdialog", "--title", "Send files", "--icon", "document-send", "--multiple", "--separate-output", "--getopenfilename", &variable("HOME", "/")], Duration::from_secs(86400));
        files = asked.1.lines().filter(|line| !line.is_empty()).collect();
        if !asked.0 || files.is_empty() {
            return true;
        }
    }
    let name = near().into_iter().find(|one| one.0 == id).map_or("the other device".into(), |one| one.1);
    let sent = files.iter().filter(|file| wait(&["kdeconnect-cli", "--device", id, "--share", file], Duration::from_secs(30)).0).count();
    let text = if sent < files.len() { format!("{sent} of {} files are on their way to {name}.", files.len()) } else { format!("On the way to {name}: {sent}") };
    run(&["notify-send", "--app-name=WisOs", "--icon=document-send", "Sending files", &text]);
    sent == files.len()
}

fn state() -> String {
    // Each part answers in its own time.
    let (vpns, screens) = thread::scope(|all| {
        let vpns = all.spawn(vpns);
        let screens = screens();
        (vpns.join().unwrap_or_else(|_| "[]".into()), screens)
    });
    let warmth: u32 = setting(&read("kwinrc"), "NightColor", "NightTemperature").and_then(|one| one.parse().ok()).unwrap_or(4500);
    let keys = read("kaccessrc");
    let on = |group: &str, key: &str| setting(&keys, group, key) == Some("true");
    format!("{{\"airplane\":{},\"vpns\":{vpns},\"screens\":{screens},\"warmth\":{warmth},\"sticky\":{},\"reader\":{}}}", airplane(), on("Keyboard", "StickyKeys"), on("ScreenReader", "Enabled"))
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    Some(match *words {
        ["state"] => {
            println!("{}", state());
            true
        }
        ["near"] => {
            println!("[{}]", near().iter().map(|one| format!("{{\"id\":{},\"name\":{}}}", quoted(&one.0), quoted(&one.1))).collect::<Vec<_>>().join(","));
            true
        }
        ["airplane", to @ ("on" | "off")] => set_airplane(to == "on"),
        // A private network may ask for its password first, so this can take long.
        ["vpn", id, to @ ("on" | "off")] if id.len() == 36 && id.chars().all(|one| one.is_ascii_hexdigit() || one == '-') => wait(&["nmcli", "connection", if to == "on" { "up" } else { "down" }, "uuid", id], Duration::from_secs(90)).0,
        ["screens", what @ ("one" | "other" | "same" | "right" | "left" | "back")] => set_screens(what),
        ["screen", name, what @ ("mode" | "scale" | "turn"), to] => set_screen(name, what, to),
        ["warmth", kelvin] if kelvin.len() == 4 && kelvin.parse().is_ok_and(|one: u32| (2000..=6500).contains(&one)) => write(&["--notify", "--type", "int"], "kwinrc", "NightColor", "NightTemperature", kelvin),
        ["sticky", to @ ("on" | "off")] => write(&["--notify", "--type", "bool"], "kaccessrc", "Keyboard", "StickyKeys", if to == "on" { "true" } else { "false" }),
        ["press", name] => {
            let (_, part, key) = PRESS.into_iter().find(|one| one.0 == name)?;
            run(&["busctl", "--user", "call", "org.kde.kglobalaccel", &format!("/component/{part}"), "org.kde.kglobalaccel.Component", "invokeShortcut", "s", key]).0
        }
        ["send", id, ref files @ ..] if is_device(id) && !files.iter().any(|one| one.starts_with('-')) => send(id, files),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => ExitCode::FAILURE,
        None => {
            eprintln!("Usage: shell-quick state | airplane on|off | vpn UUID on|off | screens one|other|same|right|left|back | screen NAME mode|scale|turn TO | warmth KELVIN | sticky on|off | press NAME | near | send ID [FILE...]");
            ExitCode::from(2)
        }
    }
}
