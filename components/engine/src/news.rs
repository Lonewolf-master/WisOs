//! Headlines for the news widgets, from the feeds that sites offer for this.
//!
//!   shell-news get CATEGORY     the newest headlines, as JSON; old ones without a network
//!   shell-news sources          which sites each category asks, as JSON
//!   shell-news own [ADDRESS...] the user's own feeds, in place of those before
//!
//! Only the headline, the name of the site and the way to the article are kept. What comes
//! from a site is text, never a command: no tags, no signs that steer, web addresses only.
mod json;
mod saving;
mod settings;

use json::quoted;
use settings::variable;
use std::fs;
use std::path::PathBuf;
use std::process::{Command, ExitCode, Stdio};
use std::time::{Duration, SystemTime};
use std::{env, thread};

const MOST: usize = 12;
/// Asked again only after this many seconds.
const FRESH: u64 = 3000;

/// Category, file, name, address. Global Voices (CC BY), The Conversation (CC BY-ND) and NASA
/// allow this in a product. Hugging Face and Hacker News offer their feeds to everybody, but
/// say nothing about products: to be asked before WisOs is sold. Google News forbids it.
const SOURCES: [(&str, &str, &str, &str); 9] = [
    ("World", "globalvoices", "Global Voices", "https://globalvoices.org/feed/"),
    ("Technology", "hackernews", "Hacker News", "https://news.ycombinator.com/rss"),
    ("Technology", "globalvoices-tech", "Global Voices", "https://globalvoices.org/-/topics/technology/feed/"),
    ("AI", "huggingface", "Hugging Face", "https://huggingface.co/blog/feed.xml"),
    ("AI", "conversation-ai", "The Conversation", "https://theconversation.com/topics/artificial-intelligence-ai-90/articles.atom"),
    ("Science", "conversation-science", "The Conversation", "https://theconversation.com/us/technology/articles.atom"),
    ("Science", "nasa", "NASA", "https://www.nasa.gov/news-release/feed/"),
    ("Business", "conversation-business", "The Conversation", "https://theconversation.com/topics/business-34339/articles.atom"),
    ("Health", "conversation-health", "The Conversation", "https://theconversation.com/topics/public-health-136/articles.atom"),
];

struct Feed {
    file: String,
    /// Empty: the feed says it itself.
    name: String,
    address: String,
}

#[derive(Debug, PartialEq)]
struct Headline {
    title: String,
    site: String,
    link: String,
    /// Seconds since 1970; 0 when the site does not tell.
    when: i64,
}

fn is_web(address: &str, start: &str) -> bool {
    address.len() < 2000 && address.len() > start.len() && address.starts_with(start) && address.chars().all(|one| !one.is_whitespace() && !one.is_control() && !"\"<>\\".contains(one))
}

fn own_file() -> PathBuf {
    PathBuf::from(variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", "")))).join("wisos-news.json")
}

fn own() -> Vec<String> {
    let all = fs::read_to_string(own_file()).ok().and_then(|text| json::read(&text));
    all.iter().flat_map(json::Value::list).map(|one| one.text().to_owned()).filter(|one| is_web(one, "https://")).take(6).collect()
}

fn feeds(category: &str) -> Vec<Feed> {
    if category == "My feeds" {
        // The name of the file comes from the address, so a new one never shows old news.
        let sum = |text: &str| text.bytes().fold(0xcbf2_9ce4_8422_2325_u64, |sum, one| (sum ^ u64::from(one)).wrapping_mul(0x100_0000_01b3));
        return own().into_iter().map(|address| Feed { file: format!("own-{:016x}", sum(&address)), name: String::new(), address }).collect();
    }
    SOURCES.iter().filter(|one| one.0 == category).map(|one| Feed { file: one.1.into(), name: one.2.into(), address: one.3.into() }).collect()
}

/// The feed as it was last seen, asked for again when that is long ago.
fn fetch(feed: &Feed) -> String {
    let folder = PathBuf::from(variable("XDG_CACHE_HOME", &format!("{}/.cache", variable("HOME", "")))).join("wisos/news");
    let (kept, tag, new) = (folder.join(format!("{}.xml", feed.file)), folder.join(format!("{}.tag", feed.file)), folder.join(format!("{}.new-{}", feed.file, std::process::id())));
    let age = fs::metadata(&kept).and_then(|one| one.modified()).ok().and_then(|one| SystemTime::now().duration_since(one).ok());
    if age.is_none_or(|one| one > Duration::from_secs(FRESH)) && fs::create_dir_all(&folder).is_ok() {
        let mut curl = Command::new("curl");
        curl.args(["--silent", "--fail", "--location", "--max-redirs", "4", "--proto", "=https", "--compressed", "--max-time", "40", "--max-filesize", "4000000", "--user-agent", "Mozilla/5.0 (feed reader)", "--output"]).arg(&new);
        // Nothing is sent again when it did not change.
        curl.arg("--etag-save").arg(&tag);
        if kept.exists() && tag.exists() {
            curl.arg("--etag-compare").arg(&tag);
        }
        let good = curl.arg("--url").arg(&feed.address).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|done| done.success());
        let found = fs::read(&new).unwrap_or_default();
        let _ = fs::remove_file(&new);
        if good && !found.is_empty() {
            let _ = saving::save(&kept, &found);
        } else if good {
            // The same as before: now it counts as new.
            let _ = fs::File::options().append(true).open(&kept).and_then(|file| file.set_modified(SystemTime::now()));
        }
    }
    fs::read(&kept).map(|one| String::from_utf8_lossy(&one).into_owned()).unwrap_or_default()
}

fn entity(name: &str) -> Option<char> {
    Some(match name {
        "amp" => '&',
        "lt" => '<',
        "gt" => '>',
        "quot" => '"',
        "apos" => '\'',
        "nbsp" => ' ',
        "ndash" => '–',
        "mdash" => '—',
        "lsquo" => '‘',
        "rsquo" => '’',
        "ldquo" => '“',
        "rdquo" => '”',
        "hellip" => '…',
        _ => {
            let number = name.strip_prefix('#')?;
            char::from_u32(number.strip_prefix(['x', 'X']).map_or_else(|| number.parse(), |hex| u32::from_str_radix(hex, 16)).ok()?)?
        }
    })
}

fn decoded(text: &str) -> String {
    let (mut all, mut rest) = (String::new(), text);
    while let Some(start) = rest.find('&') {
        all.push_str(&rest[..start]);
        rest = &rest[start..];
        let end = rest.char_indices().take(12).find(|one| one.1 == ';').map(|one| one.0);
        if let Some((sign, end)) = end.and_then(|end| Some((entity(&rest[1..end])?, end))) {
            all.push(sign);
            rest = &rest[end + 1..];
        } else {
            all.push('&');
            rest = &rest[1..];
        }
    }
    all + rest
}

/// What a person reads: no tags, one line, and no signs that turn the writing around.
fn clean(text: &str) -> String {
    let text = text.trim();
    let text = text.strip_prefix("<![CDATA[").and_then(|one| one.strip_suffix("]]>")).unwrap_or(text);
    let (mut all, mut tag) = (String::new(), false);
    // Some sites pack their tags twice.
    for one in decoded(&decoded(text)).chars() {
        match one {
            '<' => tag = true,
            '>' if tag => tag = false,
            _ if tag => {}
            '\u{200b}'..='\u{200f}' | '\u{202a}'..='\u{202e}' | '\u{2066}'..='\u{2069}' | '\u{feff}' => {}
            _ => all.push(if one.is_control() { ' ' } else { one }),
        }
    }
    all.split_whitespace().collect::<Vec<_>>().join(" ").chars().take(300).collect()
}

/// The inside of the first <name ...>, and what stands in its tag.
fn part<'a>(text: &'a str, name: &str) -> Option<(&'a str, &'a str)> {
    let open = format!("<{name}");
    let mut from = 0;
    loop {
        let start = from + text[from..].find(&open)? + open.len();
        let end = start + text[start..].find('>')?;
        let about = &text[start..end];
        if about.is_empty() || about.starts_with([' ', '\n', '\t', '\r', '/']) {
            if about.ends_with('/') {
                return Some((about, ""));
            }
            let inside = &text[end + 1..];
            return Some((about, &inside[..inside.find(&format!("</{name}>"))?]));
        }
        from = end;
    }
}

fn attribute<'a>(about: &'a str, name: &str) -> Option<&'a str> {
    let rest = &about[about.find(&format!(" {name}="))? + name.len() + 2..];
    let sign = rest.chars().next().filter(|one| ['"', '\''].contains(one))?;
    rest[1..].split(sign).next()
}

/// An Atom entry has several links; the one without "rel", or with "alternate", is the article.
fn link(item: &str) -> Option<String> {
    let mut rest = item;
    while let Some(start) = rest.find("<link") {
        rest = &rest[start..];
        let (about, inside) = part(rest, "link")?;
        let found = if inside.trim().is_empty() {
            attribute(about, "href").filter(|_| attribute(about, "rel").is_none_or(|one| one == "alternate")).unwrap_or("")
        } else {
            inside
        };
        let found = decoded(found.trim().trim_start_matches("<![CDATA[").trim_end_matches("]]>").trim());
        if is_web(&found, "https://") || is_web(&found, "http://") {
            return Some(found);
        }
        rest = &rest[5..];
    }
    None
}

/// "2027-01-01T10:00:00Z" or "Fri, 01 Jan 2027 10:00:00 +0100".
fn seconds(text: &str) -> Option<i64> {
    let number = |text: &str| text.parse::<i64>().ok();
    let (year, month, day, time, zone) = if text.as_bytes().get(4) == Some(&b'-') {
        (number(text.get(..4)?)?, number(text.get(5..7)?)?, number(text.get(8..10)?)?, text.get(11..19)?, text.get(19..).unwrap_or("").trim_start_matches(|one: char| one == '.' || one.is_ascii_digit()))
    } else {
        let words: Vec<&str> = text.split_once(',').map_or(text, |one| one.1).split_whitespace().collect();
        let month = "JanFebMarAprMayJunJulAugSepOctNovDec".find(words.get(1)?.get(..3)?)? / 3;
        (number(words.get(2)?)?, i64::try_from(month).ok()? + 1, number(words.first()?)?, *words.get(3)?, *words.get(4).unwrap_or(&""))
    };
    if !(1970..3000).contains(&year) || !(1..=12).contains(&month) || !(1..=31).contains(&day) {
        return None;
    }
    let clock: Vec<i64> = time.split(':').filter_map(number).collect();
    let bare = zone.replace(':', "");
    let away = bare.strip_prefix(['+', '-']).and_then(|one| if one.len() == 4 { number(one) } else { None }).map_or(0, |one| (one / 100 * 60 + one % 100) * 60);
    let away = if bare.starts_with('-') { -away } else { away };
    let of_year = if month <= 2 { year - 1 } else { year };
    let days = of_year * 365 + of_year / 4 - of_year / 100 + of_year / 400 + (153 * ((month + 9) % 12) + 2) / 5 + day - 1 - 719_468;
    Some(days * 86_400 + clock.first()? * 3600 + clock.get(1)? * 60 + clock.get(2).unwrap_or(&0) - away)
}

fn headlines(text: &str, name: &str) -> Vec<Headline> {
    let kind = if text.contains("<entry") { "entry" } else { "item" };
    let first = text.find(&format!("<{kind}")).unwrap_or(text.len());
    let site = if name.is_empty() { part(&text[..first], "title").map_or(String::new(), |one| clean(one.1).chars().take(40).collect()) } else { name.into() };
    let end = format!("</{kind}>");
    let mut found = Vec::new();
    for piece in text[first..].split(&end).take(40) {
        let Some(item) = piece.find(&format!("<{kind}")).map(|start| &piece[start..]) else { continue };
        let title = part(item, "title").map_or(String::new(), |one| clean(one.1));
        let Some(link) = link(item).filter(|_| !title.is_empty()) else { continue };
        let when = ["pubDate", "published", "dc:date", "updated"].iter().find_map(|name| seconds(part(item, name)?.1.trim())).unwrap_or(0);
        found.push(Headline { title, site: site.clone(), link, when });
    }
    found
}

/// The newest first, but each site gets its turn: one that writes much must not hide the others.
fn mixed(mut all: Vec<Vec<Headline>>) -> Vec<Headline> {
    for one in &mut all {
        one.sort_by_key(|one| -one.when);
    }
    all.sort_by_key(|one| one.first().map_or(0, |one| -one.when));
    let mut sites: Vec<_> = all.into_iter().map(Vec::into_iter).collect();
    let mut found: Vec<Headline> = Vec::new();
    while found.len() < MOST {
        let round: Vec<Headline> = sites.iter_mut().filter_map(Iterator::next).collect();
        if round.is_empty() {
            break;
        }
        for one in round {
            if found.iter().all(|other| other.title != one.title) {
                found.push(one);
            }
        }
    }
    found.truncate(MOST);
    found
}

fn get(category: &str) -> String {
    let asked: Vec<_> = feeds(category).into_iter().map(|feed| thread::spawn(move || headlines(&fetch(&feed), &feed.name))).collect();
    let all = mixed(asked.into_iter().filter_map(|one| one.join().ok()).collect());
    let all: Vec<String> = all.iter().map(|one| format!("{{\"title\":{},\"site\":{},\"link\":{},\"when\":{}}}", quoted(&one.title), quoted(&one.site), quoted(&one.link), one.when)).collect();
    format!("[{}]", all.join(","))
}

fn sources() -> String {
    let mut names: Vec<&str> = SOURCES.iter().map(|one| one.0).collect();
    names.dedup();
    let all: Vec<String> = names.iter().map(|name| format!("{}:[{}]", quoted(name), SOURCES.iter().filter(|one| one.0 == *name).map(|one| quoted(one.2)).collect::<Vec<_>>().join(","))).collect();
    format!("{{{}}}", all.join(","))
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    Some(match *words {
        ["get", category] if category == "My feeds" || SOURCES.iter().any(|one| one.0 == category) => {
            println!("{}", get(category));
            true
        }
        ["sources"] => {
            println!("{}", sources());
            true
        }
        ["own", ref addresses @ ..] if addresses.len() < 7 && addresses.iter().all(|one| is_web(one, "https://")) => {
            let text = format!("[{}]\n", addresses.iter().map(|one| quoted(one)).collect::<Vec<_>>().join(","));
            let file = own_file();
            file.parent().is_some_and(|one| fs::create_dir_all(one).is_ok()) && saving::save(&file, text.as_bytes()).is_ok()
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
            eprintln!("Usage: shell-news get CATEGORY | sources | own [https://ADDRESS...]");
            ExitCode::from(2)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rss_and_atom() {
        let rss = "<rss><channel><title>My <b>site</b></title><item><title><![CDATA[One &amp; <i>two</i>]]></title><link>https://a.example/1?x=1&amp;y=2</link><pubDate>Fri, 01 Jan 2027 10:00:00 +0100</pubDate></item><item><title>No way there</title><link>javascript:alert(1)</link></item><item><title></title><link>https://a.example/2</link></item></channel></rss>";
        assert_eq!(headlines(rss, ""), [Headline { title: "One & two".into(), site: "My site".into(), link: "https://a.example/1?x=1&y=2".into(), when: 1_798_794_000 }]);
        let atom = "<feed><title>F</title><entry><link rel=\"edit\" href=\"https://a.example/no\"/><link rel=\"alternate\" href=\"https://a.example/yes\"/><title type=\"html\">It&#8217;s</title><published>2027-01-01T09:00:00Z</published></entry></feed>";
        assert_eq!(headlines(atom, "N"), [Headline { title: "It’s".into(), site: "N".into(), link: "https://a.example/yes".into(), when: 1_798_794_000 }]);
    }

    #[test]
    fn what_is_broken_stays_quiet() {
        for text in ["", "<item", "<item><title>", "<item></item>", "<entry><link", "<item><title>x</title><link/></item>", "&#xffffffff; <item><title>&</title><link>https://</link></item>", "é<itemé></item>"] {
            assert_eq!(headlines(text, ""), [], "{text}");
        }
        assert_eq!(clean("a\u{202e}b &lt;script&gt;x&lt;/script&gt;\n c &unknown; &"), "ab x c &unknown; &");
        for wrong in ["", "2027", "2027-13-01T00:00:00Z", "Fri, 01 Foo 2027 10:00:00", "é é é é"] {
            assert_eq!(seconds(wrong), None, "{wrong}");
        }
    }

    #[test]
    fn each_site_gets_its_turn() {
        let one = |title: &str, when| Headline { title: title.into(), site: String::new(), link: String::new(), when };
        let all = mixed(vec![vec![one("a1", 9), one("a2", 8), one("a3", 7)], vec![one("b1", 1), one("a2", 0)], Vec::new()]);
        assert_eq!(all.iter().map(|one| one.title.as_str()).collect::<Vec<_>>(), ["a1", "b1", "a2", "a3"]);
    }

    #[test]
    fn addresses() {
        assert!(is_web("https://a.example/feed", "https://"));
        for wrong in ["http://a.example", "file:///etc/passwd", "https://", "https://a b", "https://a\n", "-o/x"] {
            assert!(!is_web(wrong, "https://"), "{wrong}");
        }
    }
}
