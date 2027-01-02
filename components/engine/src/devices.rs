//! The devices of this PC and what went wrong since it started. Only reads.
//!
//!   shell-devices parts      JSON: name, maker, kind, at ("inside" or "usb"), driver, state
//!   shell-devices problems   JSON: seen ("all" or "mine"), items: who, what, count, when (the newest first)
//!
//! State: "good", "idle" (nothing drives it, which can be right) or "bad" (a part that should work has no driver).
mod json;
mod settings;

use json::quoted;
use settings::{run, wait};
use std::collections::HashMap;
use std::process::ExitCode;
use std::time::Duration;

const MOST: usize = 200;

/// "Web\x20Camera" and "Web_Camera" as people write it.
fn plain(text: &str) -> String {
    let mut out = String::new();
    let mut rest = text;
    while let Some(at) = rest.find("\\x") {
        out.push_str(&rest[..at]);
        match rest.get(at + 2..at + 4).and_then(|code| u8::from_str_radix(code, 16).ok()).filter(u8::is_ascii) {
            Some(sign) => {
                out.push(sign as char);
                rest = &rest[at + 4..];
            }
            None => {
                out.push_str("\\x");
                rest = &rest[at + 2..];
            }
        }
    }
    out.push_str(rest);
    out.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// By the class that every PCI part tells about itself.
fn inside(class: &str) -> (&'static str, bool) {
    let class = format!("{:0>6}", class.to_lowercase());
    match (&class[..2], &class[..4]) {
        ("01", _) => ("storage", true),
        ("02", _) => ("network", true),
        ("03", _) => ("picture", true),
        ("04", _) => ("sound", true),
        (_, "0c03") => ("usb", true),
        ("0d", _) => ("wireless", true),
        _ => ("board", false),
    }
}

fn outside(classes: &[&str]) -> &'static str {
    for (class, kind) in [("14", "camera"), ("7", "printer"), ("8", "storage"), ("224", "wireless"), ("1", "sound"), ("3", "input"), ("2", "network")] {
        if classes.contains(&class) {
            return kind;
        }
    }
    "other"
}

fn parts(text: &str) -> String {
    let blocks: Vec<HashMap<&str, &str>> = text.split("\n\n").map(|block| block.lines().filter_map(|line| line.strip_prefix("E: ")?.split_once('=')).collect()).collect();
    let mut found = Vec::new();
    for one in &blocks {
        let of = |key: &str| one.get(key).copied().unwrap_or_default();
        let path = of("DEVPATH");
        let (kind, at, driver, state) = match (of("SUBSYSTEM"), of("DEVTYPE")) {
            ("pci", _) => {
                // Bridges only join the others.
                if format!("{:0>6}", of("PCI_CLASS")).starts_with("06") {
                    continue;
                }
                let (kind, needed) = inside(of("PCI_CLASS"));
                let driver = of("DRIVER");
                (kind, "inside", driver, if !driver.is_empty() { "good" } else if needed { "bad" } else { "idle" })
            }
            ("usb", "usb_device") => {
                if of("TYPE").starts_with("9/") {
                    continue;
                }
                let faces: Vec<_> = blocks.iter().filter(|face| face.get("DEVTYPE") == Some(&"usb_interface") && face.get("DEVPATH").and_then(|one| one.rsplit_once('/')).is_some_and(|(up, _)| up == path)).collect();
                let classes: Vec<&str> = faces.iter().filter_map(|face| face.get("INTERFACE")?.split('/').next()).collect();
                let driver = faces.iter().find_map(|face| face.get("DRIVER")).copied().unwrap_or_default();
                // Programs can speak to USB themselves, as with printers and fingerprint readers.
                (outside(&classes), "usb", driver, if driver.is_empty() { "idle" } else { "good" })
            }
            _ => continue,
        };
        let told = plain(of("ID_MODEL_ENC"));
        let name = if at == "usb" && told.chars().any(char::is_alphabetic) { told } else { plain(of("ID_MODEL_FROM_DATABASE")) };
        let maker = plain(Some(of("ID_VENDOR_FROM_DATABASE")).filter(|one| !one.is_empty()).unwrap_or(of("ID_VENDOR_ENC")));
        let code = if at == "usb" { format!("{}:{}", of("ID_VENDOR_ID"), of("ID_MODEL_ID")) } else { of("PCI_ID").to_lowercase() };
        found.push(format!("{{\"name\":{},\"maker\":{},\"kind\":\"{kind}\",\"at\":\"{at}\",\"driver\":{},\"state\":\"{state}\",\"code\":{}}}", quoted(&name), quoted(&maker), quoted(driver), quoted(&code)));
    }
    format!("[{}]", found.join(","))
}

/// The same trouble with other numbers is the same trouble.
fn alike(text: &str) -> String {
    let mut out = String::new();
    for sign in text.chars() {
        if !sign.is_ascii_digit() {
            out.push(sign);
        } else if !out.ends_with('#') {
            out.push('#');
        }
    }
    out
}

fn problems(text: &str, all: bool) -> String {
    let mut found: Vec<(String, String, String, usize, u64)> = Vec::new();
    let mut places: HashMap<(String, String), usize> = HashMap::new();
    for one in text.lines().filter_map(json::read) {
        let what = one.get("MESSAGE").text().trim();
        if what.is_empty() {
            continue;
        }
        let who = [one.get("SYSLOG_IDENTIFIER").text(), one.get("_COMM").text()].into_iter().find(|name| !name.is_empty()).unwrap_or("?");
        let when = one.get("__REALTIME_TIMESTAMP").text().parse::<u64>().unwrap_or(0) / 1_000_000;
        let short: String = what.chars().take(400).collect();
        let place = *places.entry((who.to_owned(), alike(&short))).or_insert(found.len());
        if let Some(same) = found.get_mut(place) {
            same.3 += 1;
            (same.1, same.4) = (short, when);
        } else {
            found.push((who.to_owned(), short, one.get("PRIORITY").text().to_owned(), 1, when));
        }
    }
    found.sort_by_key(|one| std::cmp::Reverse(one.4));
    let rows: Vec<String> = found.iter().take(MOST).map(|(who, what, level, count, when)| format!("{{\"who\":{},\"what\":{},\"grave\":{},\"count\":{count},\"when\":{when}}}", quoted(who), quoted(what), matches!(level.as_str(), "0" | "1" | "2"))).collect();
    format!("{{\"seen\":\"{}\",\"items\":[{}]}}", if all { "all" } else { "mine" }, rows.join(","))
}

fn main() -> ExitCode {
    let words: Vec<String> = std::env::args().skip(1).collect();
    let (good, text) = match words.first().map(String::as_str) {
        Some("parts") => {
            let (good, text) = run(&["udevadm", "info", "--export-db"]);
            (good, parts(&text))
        }
        Some("problems") => {
            let (good, text) = wait(&["journalctl", "-b", "-p", "3", "-n", "3000", "-o", "json", "--no-pager", "--output-fields=MESSAGE,SYSLOG_IDENTIFIER,_COMM,PRIORITY"], Duration::from_secs(20));
            // Only some users may read what the system itself wrote.
            let (_, groups) = run(&["id", "-nG"]);
            let all = groups.split_whitespace().any(|one| ["root", "adm", "systemd-journal"].contains(&one));
            (good, problems(&text, all))
        }
        _ => {
            eprintln!("Usage: shell-devices parts|problems");
            return ExitCode::from(2);
        }
    };
    if good {
        println!("{text}");
    }
    ExitCode::from(u8::from(!good))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names() {
        assert_eq!(inside("C0330"), ("usb", true));
        assert_eq!(plain("Web\\x20Camera\\x20\\x20HD"), "Web Camera HD");
        assert_eq!(plain("a\\xzz b"), "a\\xzz b");
        assert_eq!(alike("error 12 at 0x3f"), "error # at #x#f");
    }

    #[test]
    fn every_part_once() {
        let text = "P: a\nE: DEVPATH=/devices/a\nE: SUBSYSTEM=pci\nE: PCI_CLASS=20000\nE: PCI_ID=8086:A1\nE: ID_MODEL_FROM_DATABASE=Net \"1\"\nE: ID_VENDOR_FROM_DATABASE=Intel\n\n\
            P: b\nE: DEVPATH=/devices/b\nE: SUBSYSTEM=pci\nE: PCI_CLASS=60400\n\n\
            P: u\nE: DEVPATH=/devices/u\nE: SUBSYSTEM=usb\nE: DEVTYPE=usb_device\nE: TYPE=239/2/1\nE: ID_MODEL_ENC=Cam\\x20X\nE: ID_VENDOR_ID=1\nE: ID_MODEL_ID=2\n\n\
            P: u1\nE: DEVPATH=/devices/u/1\nE: SUBSYSTEM=usb\nE: DEVTYPE=usb_interface\nE: INTERFACE=14/1/0\nE: DRIVER=uvcvideo\n\n\
            P: u2\nE: DEVPATH=/devices/u2\nE: SUBSYSTEM=usb\nE: DEVTYPE=usb_interface\nE: INTERFACE=8/1/0\nE: DRIVER=other\n";
        assert_eq!(
            parts(text),
            r#"[{"name":"Net \"1\"","maker":"Intel","kind":"network","at":"inside","driver":"","state":"bad","code":"8086:a1"},{"name":"Cam X","maker":"","kind":"camera","at":"usb","driver":"uvcvideo","state":"good","code":"1:2"}]"#
        );
    }

    #[test]
    fn the_same_trouble_once() {
        let line = |what: &str, when: u64| format!("{{\"MESSAGE\":\"{what}\",\"SYSLOG_IDENTIFIER\":\"kernel\",\"PRIORITY\":\"2\",\"__REALTIME_TIMESTAMP\":\"{when}000000\"}}\n");
        let text = line("disk 1 slow", 5) + &line("other", 6) + &line("disk 2 slow", 9) + "{\"MESSAGE\":[1,2]}\nnot json\n";
        assert_eq!(problems(&text, false), r#"{"seen":"mine","items":[{"who":"kernel","what":"disk 2 slow","grave":true,"count":2,"when":9},{"who":"kernel","what":"other","grave":true,"count":1,"when":6}]}"#);
    }
}
