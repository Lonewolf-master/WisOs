//! The language of programs, and the country for dates, numbers and money.
//!
//!   shell-language get              what is chosen and what there is, as JSON
//!   shell-language language CODE    from the next sign-in on, for this user only
//!   shell-language country CODE     the same
//!   shell-language make CODE        adds a language to the system; for an administrator
//!
//! Linux makes the rules of a language only when somebody needs them. That is the one step
//! that needs a password, and it can do nothing but add a language Linux knows.
mod json;
mod saving;
mod settings;

use json::quoted;
use settings::{read, run, setting, variable, wait, write};
use std::path::Path;
use std::process::ExitCode;
use std::time::Duration;
use std::{env, fs};

const COUNTRY: [&str; 8] = ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER", "LC_ADDRESS", "LC_TELEPHONE", "LC_NAME"];

fn place(name: &str, usual: &str) -> String {
    variable(name, usual)
}

/// All that Linux can make, such as "de_DE.UTF-8". Only those for letters of all kinds.
fn known() -> Vec<String> {
    let all = fs::read_to_string(Path::new(&place("WISOS_I18N", "/usr/share/i18n")).join("SUPPORTED")).unwrap_or_default();
    all.lines().filter_map(|line| line.split_once(' ')).filter(|(code, signs)| signs.trim() == "UTF-8" && code.contains('_')).map(|(code, _)| code.to_owned()).collect()
}

/// "de_DE.UTF-8" is "de_DE.utf8" in the list of those that are made.
fn same(one: &str, other: &str) -> bool {
    let plain = |code: &str| code.to_lowercase().replace("utf-8", "utf8").replace(".utf8", "");
    plain(one) == plain(other)
}

fn made(code: &str) -> bool {
    run(&["locale", "-a"]).1.lines().any(|one| same(one, code))
}

/// Without the kind of letters: "sr_RS.UTF-8@latin" is "sr_RS@latin".
fn bare(code: &str) -> String {
    code.replace(".UTF-8", "")
}

/// Its name in English, as the file about it says.
fn names(code: &str) -> (String, String) {
    let file = Path::new(&place("WISOS_I18N", "/usr/share/i18n")).join("locales").join(bare(code));
    let all = fs::read(file).unwrap_or_default();
    let text = String::from_utf8_lossy(&all);
    let find = |key: &str| text.lines().find_map(|line| line.strip_prefix(key)).map_or("", |rest| rest.trim().trim_matches('"')).to_owned();
    (find("language "), find("territory "))
}

/// What the user chose, or else what the system says.
fn now() -> (String, String) {
    let all = read("plasma-localerc");
    let system = variable("LANG", "en_US.UTF-8");
    let language = setting(&all, "Formats", "LANG").filter(|one| !one.is_empty()).unwrap_or(&system).to_owned();
    let country = setting(&all, "Formats", "LC_TIME").filter(|one| !one.is_empty()).map_or_else(|| variable("LC_TIME", &language), str::to_owned);
    (language, country)
}

fn get() -> String {
    let (language, country) = now();
    let all: Vec<String> = known().iter().map(|code| {
        let (spoken, land) = names(code);
        format!("{{\"code\":{},\"language\":{},\"country\":{}}}", quoted(code), quoted(&spoken), quoted(&land))
    }).collect();
    format!("{{\"language\":{},\"country\":{},\"all\":[{}]}}", quoted(&language), quoted(&country), all.join(","))
}

/// Makes sure that Linux has it; asks for an administrator only when it does not.
fn ready(code: &str) -> bool {
    made(code) || (wait(&["pkexec", "/usr/lib/wisos/shell-language", "make", code], Duration::from_secs(300)).0 && made(code))
}

fn set(what: &str, code: &str) -> bool {
    if !known().iter().any(|one| one == code) || !ready(code) {
        return false;
    }
    let country = |code: &str| COUNTRY.iter().all(|key| write(&[], "plasma-localerc", "Formats", key, code));
    if what == "country" {
        return country(code);
    }
    // Another language is not another country: dates and money stay as they were.
    let before = now().1;
    country(&before) && write(&[], "plasma-localerc", "Formats", "LANG", code) && write(&[], "plasma-localerc", "Translations", "LANGUAGE", &bare(code))
}

fn make(code: &str) -> bool {
    if !known().iter().any(|one| one == code) {
        return false;
    }
    let list = Path::new(&place("WISOS_ETC", "/etc")).join("locale.gen");
    let old = fs::read_to_string(&list).unwrap_or_default();
    let line = format!("{code} UTF-8");
    if !old.lines().any(|one| one.trim() == line) {
        let apart = if old.is_empty() || old.ends_with('\n') { "" } else { "\n" };
        if saving::save(&list, format!("{old}{apart}{line}\n").as_bytes()).is_err() {
            return false;
        }
    }
    let good = wait(&["locale-gen"], Duration::from_secs(240)).0;
    if !good {
        let _ = saving::save(&list, old.as_bytes());
    }
    good
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let good = match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["get"] => {
            println!("{}", get());
            true
        }
        [what @ ("language" | "country"), code] => set(what, code),
        ["make", code] => make(code),
        _ => {
            eprintln!("Usage: shell-language get | language CODE | country CODE | make CODE");
            return ExitCode::from(2);
        }
    };
    if good { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}
