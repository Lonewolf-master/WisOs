//! The calendar: one plain iCalendar file for each appointment, which other programs read too.
//!
//!   shell-dates list FROM TO                          what happens from day to day, as JSON
//!   shell-dates add DAY TIME|- REPEAT REMIND NAME     says its number
//!   shell-dates change ID DAY TIME|- REPEAT REMIND NAME
//!   shell-dates remove ID
//!   shell-dates ring                                  tells what is due; started by systemd
//!
//! DAY is 2027-01-31, TIME 09:30 or "-" for the whole day, REPEAT never, daily, weekly,
//! monthly or yearly, REMIND the minutes before, or "-". One clock of systemd always waits
//! for the next reminder; what was due while the PC was off is told at the next start.
mod json;
mod saving;
mod settings;

use json::quoted;
use settings::{run, variable};
use std::fs::{self, File};
use std::io::Read as _;
use std::path::PathBuf;
use std::process::{Command, ExitCode, Stdio};
use std::env;

const REPEATS: [&str; 5] = ["never", "daily", "weekly", "monthly", "yearly"];
/// Something for the whole day is told at nine, in minutes.
const MORNING: i64 = 9 * 60;
/// Eight years: the longest way from one 29 February to the next.
const FAR: i64 = 2930;
const SOUND: &str = "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga";

#[derive(Clone, Debug, PartialEq)]
struct Date {
    id: String,
    /// Days since 1 January 1970.
    day: i64,
    /// Minutes since midnight; nothing for the whole day.
    time: Option<i64>,
    repeat: usize,
    remind: Option<i64>,
    name: String,
}

/// Days since 1970 and back, by the rules of the calendar we use.
fn number(year: i64, month: i64, day: i64) -> i64 {
    let year = if month <= 2 { year - 1 } else { year };
    let era = year.div_euclid(400);
    let of_era = year.rem_euclid(400);
    let of_year = (153 * ((month + 9) % 12) + 2) / 5 + day - 1;
    era * 146_097 + of_era * 365 + of_era / 4 - of_era / 100 + of_year - 719_468
}

fn parts(day: i64) -> (i64, i64, i64) {
    let day = day + 719_468;
    let (era, of_era) = (day.div_euclid(146_097), day.rem_euclid(146_097));
    let year = (of_era - of_era / 1460 + of_era / 36_524 - of_era / 146_096) / 365;
    let of_year = of_era - (365 * year + year / 4 - year / 100);
    let part = (5 * of_year + 2) / 153;
    let month = if part < 10 { part + 3 } else { part - 9 };
    (era * 400 + year + i64::from(month <= 2), month, of_year - (153 * part + 2) / 5 + 1)
}

fn digits(text: &str) -> Option<i64> {
    if !text.is_empty() && text.bytes().all(|one| one.is_ascii_digit()) { text.parse().ok() } else { None }
}

/// From 20270131; a day that does not exist is none.
fn day_of(text: &str) -> Option<i64> {
    if text.len() != 8 {
        return None;
    }
    let (year, month, day) = (digits(text.get(..4)?)?, digits(text.get(4..6)?)?, digits(text.get(6..)?)?);
    let found = number(year, month, day);
    ((1..=12).contains(&month) && parts(found) == (year, month, day)).then_some(found)
}

fn time_of(text: &str) -> Option<i64> {
    let (hour, minute) = (digits(text.get(..2)?)?, digits(text.get(2..4)?)?);
    (hour < 24 && minute < 60).then_some(hour * 60 + minute)
}

fn day_text(day: i64) -> String {
    let (year, month, day) = parts(day);
    format!("{year:04}-{month:02}-{day:02}")
}

fn time_text(time: i64) -> String {
    format!("{:02}:{:02}", time / 60, time % 60)
}

fn escaped(text: &str) -> String {
    text.replace('\\', "\\\\").replace(';', "\\;").replace(',', "\\,")
}

fn plain(text: &str) -> String {
    let (mut all, mut signs) = (String::new(), text.chars());
    while let Some(one) = signs.next() {
        if one != '\\' {
            all.push(one);
            continue;
        }
        match signs.next() {
            Some('n' | 'N') => all.push(' '),
            Some(other) => all.push(other),
            None => {}
        }
    }
    all
}

impl Date {
    fn happens(&self, day: i64) -> bool {
        if day < self.day {
            return false;
        }
        let ((_, month, date), (_, first_month, first)) = (parts(day), parts(self.day));
        match self.repeat {
            0 => day == self.day,
            1 => true,
            2 => (day - self.day) % 7 == 0,
            // Like other calendars: the 31st is left out in a short month.
            3 => date == first,
            _ => (month, date) == (first_month, first),
        }
    }

    /// The first reminder after this minute, both counted from 1970 in the time of this place.
    fn due(&self, after: i64) -> Option<i64> {
        let back = self.time.unwrap_or(MORNING) - self.remind?;
        let from = (after - back).div_euclid(1440).max(self.day);
        (from..from + FAR).find(|day| self.happens(*day) && day * 1440 + back > after).map(|day| day * 1440 + back)
    }

    fn file(&self, now: i64) -> String {
        let bare = |day: i64| day_text(day).replace('-', "");
        let start = self.time.map_or_else(|| format!(";VALUE=DATE:{}", bare(self.day)), |time| format!(":{}T{}00", bare(self.day), time_text(time).replace(':', "")));
        let mut all = format!("BEGIN:VCALENDAR\nVERSION:2.0\nPRODID:-//WisOs//Calendar//EN\nBEGIN:VEVENT\nUID:{}\nDTSTAMP:{}T{}00Z\nDTSTART{start}\n", self.id, bare(now.div_euclid(1440)), time_text(now.rem_euclid(1440)).replace(':', ""));
        if self.repeat > 0 {
            all += &format!("RRULE:FREQ={}\n", REPEATS[self.repeat].to_uppercase());
        }
        // Long lines go on in the next one, after a space.
        let signs: Vec<char> = format!("SUMMARY:{}", escaped(&self.name)).chars().collect();
        all += &signs.chunks(18).map(|one| one.iter().collect::<String>()).collect::<Vec<_>>().join("\n ");
        if let Some(minutes) = self.remind {
            // For a whole day it counts from midnight, so nine o'clock lies after it.
            let before = if self.time.is_some() { minutes } else { minutes - MORNING };
            all += &format!("\nBEGIN:VALARM\nACTION:DISPLAY\nDESCRIPTION:Reminder\nTRIGGER:{}PT{}M\nEND:VALARM", if before < 0 { "" } else { "-" }, before.abs());
        }
        (all + "\nEND:VEVENT\nEND:VCALENDAR\n").replace('\n', "\r\n")
    }

    /// Nothing for what this calendar cannot show rightly, such as times of another place.
    fn read(id: &str, text: &str) -> Option<Self> {
        let text = text.replace("\r\n", "\n").replace("\n ", "").replace("\n\t", "");
        let mut one = Self { id: id.into(), day: i64::MIN, time: None, repeat: 0, remind: None, name: String::new() };
        let mut trigger = None;
        for line in text.lines() {
            let (key, value) = line.split_once(':').unwrap_or((line, ""));
            match key {
                "DTSTART" if !value.ends_with('Z') => {
                    let (day, time) = value.split_once('T')?;
                    (one.day, one.time) = (day_of(day)?, Some(time_of(time)?));
                }
                "DTSTART;VALUE=DATE" => one.day = day_of(value)?,
                "RRULE" => {
                    let rule = value.strip_prefix("FREQ=")?.to_lowercase();
                    one.repeat = REPEATS.iter().position(|name| *name == rule)?;
                }
                "SUMMARY" => one.name = plain(value),
                "TRIGGER" => {
                    let (late, rest) = value.strip_prefix('-').map_or((false, value), |rest| (true, rest));
                    let minutes = digits(rest.strip_prefix("PT")?.strip_suffix('M')?)?;
                    trigger = Some(if late { minutes } else { -minutes });
                }
                _ => {}
            }
        }
        one.remind = trigger.map(|minutes| if one.time.is_some() { minutes } else { minutes + MORNING });
        (one.day != i64::MIN).then_some(one)
    }
}

fn folder() -> PathBuf {
    PathBuf::from(variable("XDG_DATA_HOME", &format!("{}/.local/share", variable("HOME", "")))).join("wisos/calendar")
}

fn config() -> PathBuf {
    variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", ""))).into()
}

fn everything() -> Vec<Date> {
    fs::read_dir(folder()).into_iter().flatten().flatten().map(|one| one.path()).filter(|path| path.extension().is_some_and(|one| one == "ics"))
        .filter_map(|path| Date::read(&path.file_stem()?.to_string_lossy(), &fs::read_to_string(&path).ok()?)).collect()
}

/// The time here, in minutes since 1970 as the clock on the wall shows them.
fn now() -> Option<i64> {
    let said = run(&["date", "+%Y%m%d %H%M"]).1;
    let (day, time) = said.trim().split_once(' ')?;
    Some(day_of(day)? * 1440 + time_of(time)?)
}

fn told() -> PathBuf {
    folder().join("told")
}

/// Up to when everything was told already.
fn last(now: i64) -> i64 {
    fs::read_to_string(told()).ok().and_then(|one| digits(one.trim())).map_or(now, |one| one.min(now))
}

/// One clock, for whatever comes first.
fn wait_for_next(after: i64) -> bool {
    let units = config().join("systemd/user");
    let name = "wisos-dates.timer";
    let Some(next) = everything().iter().filter_map(|one| one.due(after)).min() else {
        run(&["systemctl", "--user", "disable", "--now", name]);
        let _ = fs::remove_file(units.join(name));
        return run(&["systemctl", "--user", "daemon-reload"]).0;
    };
    let text = format!("[Unit]\nDescription=Next reminder of Wis Calendar\n[Timer]\nOnCalendar={} {}:00\nAccuracySec=1s\nPersistent=true\n[Install]\nWantedBy=timers.target\n", day_text(next.div_euclid(1440)), time_text(next.rem_euclid(1440)));
    fs::create_dir_all(&units).and_then(|()| fs::write(units.join(name), text)).is_ok()
        && [&["daemon-reload"][..], &["enable", name], &["restart", name]].iter().all(|words| run(&[&["systemctl", "--user"], *words].concat()).0)
}

fn note(now: i64) -> bool {
    fs::create_dir_all(folder()).and_then(|()| saving::save(&told(), format!("{now}\n").as_bytes())).is_ok()
}

fn ring() -> bool {
    let Some(now) = now() else { return false };
    let since = last(now);
    let mut due: Vec<(i64, Date)> = everything().into_iter().filter_map(|one| Some((one.due(since)?, one))).filter(|one| one.0 <= now).collect();
    due.sort_by_key(|one| one.0);
    // First written down: when a message fails, it must not come again and again.
    let good = note(now);
    for (when, one) in due.iter().take(8) {
        let day = (when + one.remind.unwrap_or(0)).div_euclid(1440);
        let date = match day - now.div_euclid(1440) {
            0 => "Today".into(),
            1 => "Tomorrow".into(),
            _ => day_text(day),
        };
        let text = one.time.map_or_else(|| date.clone(), |time| format!("{date}, {}", time_text(time)));
        let _ = Command::new("notify-send").args(["--app-name=Calendar", "--icon=wisos-calendar", "--urgency=critical", "--", &one.name, &text]).status();
    }
    if !due.is_empty() {
        let _ = Command::new("pw-play").arg(SOUND).stdout(Stdio::null()).stderr(Stdio::null()).status();
    }
    wait_for_next(now) && good
}

fn from_words(id: String, words: &[&str]) -> Option<Date> {
    let [day, time, repeat, remind, name] = words else { return None };
    let name: String = name.replace(char::is_control, " ").trim().chars().take(200).collect();
    let dashed = |text: &str| text.len() == 10 && text.as_bytes()[4] == b'-' && text.as_bytes()[7] == b'-';
    Some(Date {
        id,
        day: day_of(&day.replace('-', "")).filter(|_| dashed(day))?,
        time: if *time == "-" { None } else { Some(time_of(&time.replace(':', "")).filter(|_| time.len() == 5)?) },
        repeat: REPEATS.iter().position(|one| one == repeat)?,
        remind: if *remind == "-" { None } else { Some(digits(remind).filter(|one| *one <= 40_320)?) },
        name: if name.is_empty() { return None } else { name },
    })
}

fn is_id(id: &str) -> bool {
    !id.is_empty() && id.len() <= 128 && !id.starts_with('.') && id.bytes().all(|one| one.is_ascii_alphanumeric() || b"-_.@".contains(&one))
}

fn keep(one: &Date) -> bool {
    let Some(now) = now() else { return false };
    // From now on: nobody wants to hear of what was over before it was written down.
    let since = last(now);
    fs::create_dir_all(folder()).and_then(|()| saving::save(&folder().join(format!("{}.ics", one.id)), one.file(now).as_bytes())).is_ok() && (told().exists() || note(now)) && wait_for_next(since.max(now))
}

fn list(from: i64, to: i64) -> String {
    let all = everything();
    let mut found: Vec<(i64, i64, String)> = all.iter().flat_map(|one| {
        (from..=to).filter(|day| one.happens(*day)).map(move |day| {
            let remind = one.remind.map_or("\"-\"".into(), |one| quoted(&one.to_string()));
            (day, one.time.unwrap_or(-1), format!("{{\"id\":{},\"day\":{},\"first\":{},\"time\":{},\"repeat\":{},\"remind\":{remind},\"name\":{}}}", quoted(&one.id), quoted(&day_text(day)), quoted(&day_text(one.day)), quoted(&one.time.map_or("-".into(), time_text)), quoted(REPEATS[one.repeat]), quoted(&one.name)))
        })
    }).collect();
    found.sort();
    format!("[{}]", found.into_iter().map(|one| one.2).collect::<Vec<_>>().join(","))
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    Some(match *words {
        ["list", from, to] => {
            let (from, to) = (day_of(&from.replace('-', ""))?, day_of(&to.replace('-', ""))?);
            if to - from > 400 {
                return None;
            }
            println!("{}", list(from, to));
            true
        }
        ["add", ref rest @ ..] => {
            let mut four = [0; 8];
            File::open("/dev/urandom").and_then(|mut file| file.read_exact(&mut four)).ok()?;
            let one = from_words(format!("{:016x}", u64::from_be_bytes(four)), rest)?;
            let good = keep(&one);
            println!("{}", quoted(&one.id));
            good
        }
        ["change", id, ref rest @ ..] if is_id(id) => {
            let one = from_words(id.into(), rest)?;
            folder().join(format!("{id}.ics")).is_file() && keep(&one)
        }
        ["remove", id] if is_id(id) => fs::remove_file(folder().join(format!("{id}.ics"))).is_ok() && now().is_some_and(wait_for_next),
        ["ring"] => ring(),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => ExitCode::FAILURE,
        None => {
            eprintln!("Usage: shell-dates list FROM TO | add DAY TIME|- REPEAT REMIND|- NAME | change ID DAY TIME|- REPEAT REMIND|- NAME | remove ID | ring");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn one(words: [&str; 5]) -> Date {
        from_words("a".into(), &words).expect("good words")
    }

    fn day(text: &str) -> i64 {
        day_of(text).expect("a day")
    }

    #[test]
    fn days_and_back() {
        assert_eq!((day("19700101"), day("20270101")), (0, 20_819));
        for number in -800_000..800_000 {
            let (year, month, date) = parts(number);
            assert_eq!(super::number(year, month, date), number);
        }
        for wrong in ["20270229", "20271301", "20270100", "2027011", "2027-1-1"] {
            assert_eq!(day_of(wrong), None, "{wrong}");
        }
        assert!(day_of("20280229").is_some());
    }

    #[test]
    fn what_comes_again() {
        let happens = |repeat, first, asked| one([first, "-", repeat, "-", "x"]).happens(day(asked));
        assert!(happens("never", "2027-01-31", "20270131") && !happens("never", "2027-01-31", "20270201"));
        assert!(happens("weekly", "2027-01-29", "20270205") && !happens("weekly", "2027-01-29", "20270122"));
        assert!(happens("monthly", "2027-01-31", "20270331") && !happens("monthly", "2027-01-31", "20270228"));
        assert!(happens("yearly", "2024-02-29", "20280229") && !happens("yearly", "2024-02-29", "20270301"));
    }

    #[test]
    fn reminders() {
        let at = |text: &str, time: i64| day(text) * 1440 + time;
        // A day before the first of the month is the last of the one before.
        let rent = one(["2027-01-01", "08:00", "monthly", "1440", "Rent"]);
        assert_eq!(rent.due(at("20270201", 0)), Some(at("20270228", 480)));
        // Ten minutes after midnight, told an hour before: on the day before.
        let late = one(["2027-03-05", "00:10", "never", "60", "Call"]);
        assert_eq!(late.due(at("20270301", 0)), Some(at("20270304", 1390)));
        assert_eq!(late.due(at("20270304", 1390)), None);
        let whole = one(["2024-02-29", "-", "yearly", "0", "Birthday"]);
        assert_eq!(whole.due(at("20270101", 0)), Some(at("20280229", MORNING)));
        assert_eq!(one(["2027-01-01", "-", "daily", "-", "x"]).due(0), None);
    }

    #[test]
    fn a_file_and_back() {
        for words in [["2027-01-31", "09:05", "weekly", "10", "Zoë; a, b \\ and a very long name that needs more than one line of the file"], ["2027-12-01", "-", "never", "1440", "x"], ["2027-12-01", "-", "yearly", "0", "y"], ["2027-12-01", "23:59", "never", "-", "z"]] {
            let first = one(words);
            let text = first.file(0);
            assert!(text.lines().all(|line| line.len() <= 75) && text.ends_with("END:VCALENDAR\r\n"), "{text}");
            assert_eq!(Date::read("a", &text), Some(first));
        }
        assert_eq!(Date::read("a", "DTSTART:20270101T100000Z"), None);
        assert_eq!(Date::read("a", "DTSTART:20270101T100000\nRRULE:FREQ=WEEKLY;BYDAY=MO"), None);
    }

    #[test]
    fn words_that_are_wrong() {
        for words in [["2027-02-30", "-", "never", "-", "x"], ["20270201", "-", "never", "-", "x"], ["2027-02-01", "9:30", "never", "-", "x"], ["2027-02-01", "24:00", "never", "-", "x"], ["2027-02-01", "-", "often", "-", "x"], ["2027-02-01", "-", "never", "-5", "x"], ["2027-02-01", "-", "never", "-", " \n"]] {
            assert_eq!(from_words("a".into(), &words), None, "{words:?}");
        }
        assert!(!is_id("../x") && !is_id("") && is_id("0123abcd"));
    }
}
