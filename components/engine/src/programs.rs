//! Which programs start by themselves, and which one opens what.
//!
//!   shell-programs get              both, as JSON
//!   shell-programs start ID on|off  a program that is in the list of those that start
//!   shell-programs add ID           an installed program starts by itself from now on
//!   shell-programs remove ID        not any more; only what can be added again is removed
//!   shell-programs open KIND ID     this program opens that kind from now on
//!   shell-programs ending WORD      who can open files with this ending, as JSON
//!   shell-programs opens WORD ID    this program opens them from now on
//!
//! ID is the name of its .desktop file. Only files of the user are written, without a
//! password, and only programs that are installed can be chosen.
mod json;
mod saving;
mod settings;

use json::quoted;
use settings::{run, variable, write};
use std::collections::btree_map::Entry;
use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::{env, fs};

/// The first of each kind decides who can open it; the others follow where the program can.
const KINDS: [(&str, &[&str]); 9] = [
    ("web", &["x-scheme-handler/https", "x-scheme-handler/http", "text/html", "application/xhtml+xml"]),
    ("mail", &["x-scheme-handler/mailto"]),
    ("folders", &["inode/directory"]),
    ("pictures", &["image/jpeg", "image/png", "image/webp", "image/gif", "image/bmp", "image/tiff", "image/avif", "image/heif"]),
    ("music", &["audio/mpeg", "audio/flac", "audio/mp4", "audio/ogg", "audio/x-vorbis+ogg", "audio/x-opus+ogg", "audio/x-wav", "audio/vnd.wave"]),
    ("films", &["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo", "video/mpeg"]),
    ("texts", &["text/plain", "text/markdown", "text/x-log"]),
    ("documents", &["application/pdf"]),
    ("archives", &["application/zip", "application/x-7z-compressed", "application/vnd.rar", "application/x-tar", "application/x-compressed-tar", "application/x-xz-compressed-tar"]),
];

struct Program {
    path: PathBuf,
    about: HashMap<String, String>,
}

impl Program {
    fn says(&self, key: &str) -> &str {
        self.about.get(key).map_or("", String::as_str)
    }

    fn has(&self, key: &str, word: &str) -> bool {
        self.says(key).split(';').any(|one| one == word)
    }

    /// In the language of the user where there is one.
    fn name(&self) -> &str {
        let language = ["LC_ALL", "LC_MESSAGES", "LANG"].iter().map(|one| variable(one, "")).find(|one| !one.is_empty()).unwrap_or_default();
        let long = language.split(['.', '@']).next().unwrap_or("");
        let short = long.split('_').next().unwrap_or("");
        [format!("Name[{long}]"), format!("Name[{short}]"), "Name".into()].iter().map(|key| self.says(key)).find(|one| !one.is_empty()).unwrap_or("")
    }

    fn here(&self) -> bool {
        let needs = self.says("TryExec");
        let found = needs.is_empty() || if needs.starts_with('/') { Path::new(needs).exists() } else { variable("PATH", "/usr/bin").split(':').any(|one| Path::new(one).join(needs).exists()) };
        let shown = self.says("OnlyShowIn");
        found && self.says("Type") == "Application" && self.says("Hidden") != "true" && (shown.is_empty() || self.has("OnlyShowIn", "KDE")) && !self.has("NotShowIn", "KDE")
    }
}

fn read(path: &Path) -> Option<Program> {
    let all = fs::read(path).ok()?;
    let (mut ours, mut about) = (false, HashMap::new());
    for line in String::from_utf8_lossy(&all).lines() {
        if line.starts_with('[') {
            ours = line.trim() == "[Desktop Entry]";
        } else if let (true, Some((key, value))) = (ours, line.split_once('=')) {
            about.insert(key.trim().to_owned(), value.trim().to_owned());
        }
    }
    Some(Program { path: path.to_owned(), about })
}

fn home() -> String {
    variable("XDG_CONFIG_HOME", &format!("{}/.config", variable("HOME", "")))
}

fn data() -> Vec<PathBuf> {
    let own = variable("XDG_DATA_HOME", &format!("{}/.local/share", variable("HOME", "")));
    let all = variable("XDG_DATA_DIRS", "/usr/local/share:/usr/share");
    [own.as_str()].into_iter().chain(all.split(':')).filter(|one| !one.is_empty()).map(|one| Path::new(one).join("applications")).collect()
}

/// A program in the folder "kde" is called "kde-name.desktop".
fn collect(folder: &Path, before: &str, deep: u8, all: &mut BTreeMap<String, Program>) {
    for one in fs::read_dir(folder).into_iter().flatten().flatten() {
        let (path, name) = (one.path(), format!("{before}{}", one.file_name().to_string_lossy()));
        if name.ends_with(".desktop") {
            // The first one found counts: what the user has comes before the system.
            if let (Entry::Vacant(place), Some(program)) = (all.entry(name), read(&path)) {
                place.insert(program);
            }
        } else if deep > 0 && path.is_dir() {
            collect(&path, &format!("{name}-"), deep - 1, all);
        }
    }
}

fn installed() -> BTreeMap<String, Program> {
    let mut all = BTreeMap::new();
    for folder in data() {
        collect(&folder, "", 3, &mut all);
    }
    all.retain(|_, one| one.here());
    all
}

fn starting() -> BTreeMap<String, Program> {
    let mut all = BTreeMap::new();
    collect(&Path::new(&home()).join("autostart"), "", 0, &mut all);
    all.retain(|_, one| one.says("Type") == "Application");
    all
}

/// What opens each kind, in the order in which Linux looks it up.
fn chosen() -> HashMap<String, Vec<String>> {
    let mut folders = vec![PathBuf::from(home())];
    folders.extend(variable("XDG_CONFIG_DIRS", "/etc/xdg").split(':').map(PathBuf::from));
    folders.extend(data());
    let mut all: HashMap<String, Vec<String>> = HashMap::new();
    for file in folders.iter().flat_map(|one| [one.join("kde-mimeapps.list"), one.join("mimeapps.list")]) {
        let text = fs::read(file).unwrap_or_default();
        let mut ours = false;
        for line in String::from_utf8_lossy(&text).lines() {
            if line.starts_with('[') {
                ours = line.trim() == "[Default Applications]";
            } else if let (true, Some((kind, programs))) = (ours, line.split_once('=')) {
                all.entry(kind.trim().to_owned()).or_default().extend(programs.split(';').map(|one| one.trim().to_owned()).filter(|one| !one.is_empty()));
            }
        }
    }
    all
}

fn line(id: &str, one: &Program, more: &str) -> String {
    format!("{{\"id\":{},\"name\":{},\"icon\":{}{more}}}", quoted(id), quoted(one.name()), quoted(one.says("Icon")))
}

fn get() -> String {
    let (programs, chosen) = (installed(), chosen());
    let starts: Vec<String> = starting().iter().map(|(id, one)| line(id, one, &format!(",\"on\":{}", one.says("Hidden") != "true"))).collect();
    let opens: Vec<String> = KINDS.iter().map(|(kind, types)| {
        let able: Vec<_> = programs.iter().filter(|(_, one)| one.has("MimeType", types[0])).collect();
        let now = chosen.get(types[0]).into_iter().flatten().find(|id| programs.contains_key(*id)).map_or("", String::as_str);
        // What is hidden from the list of programs is not offered here either, unless the user has it in use.
        let options: Vec<String> = able.iter().filter(|(id, one)| one.says("NoDisplay") != "true" || id.as_str() == now).map(|(id, one)| line(id, one, "")).collect();
        format!("{{\"kind\":{},\"now\":{},\"options\":[{}]}}", quoted(kind), quoted(now), options.join(","))
    }).collect();
    format!("{{\"starts\":[{}],\"opens\":[{}]}}", starts.join(","), opens.join(","))
}

/// The same file with another "Hidden". Nothing else in it changes.
fn hide(text: &str, hidden: bool) -> String {
    let (mut ours, mut done, mut all) = (false, false, Vec::new());
    for one in text.lines() {
        if one.starts_with('[') {
            ours = one.trim() == "[Desktop Entry]";
        } else if ours && one.split_once('=').is_some_and(|(key, _)| key.trim() == "Hidden") {
            continue;
        }
        all.push(one.to_owned());
        if ours && !done {
            all.push(format!("Hidden={hidden}"));
            done = true;
        }
    }
    all.join("\n") + "\n"
}

fn put(from: &Path, hidden: bool, to: &Path) -> bool {
    let Ok(text) = fs::read_to_string(from) else { return false };
    // Behind a link may stand the program's own file; hiding that one would hide the program.
    if to.is_symlink() && fs::remove_file(to).is_err() {
        return false;
    }
    to.parent().is_some_and(|folder| fs::create_dir_all(folder).is_ok()) && saving::save(to, hide(&text, hidden).as_bytes()).is_ok()
}

fn open(kind: &str, id: &str) -> bool {
    let programs = installed();
    let (Some((_, types)), Some(program)) = (KINDS.iter().find(|one| one.0 == kind), programs.get(id)) else { return false };
    if !program.has("MimeType", types[0]) {
        return false;
    }
    let mut good = types.iter().filter(|one| program.has("MimeType", one)).all(|one| write(&[], "mimeapps.list", "Default Applications", one, &format!("{id};")));
    if kind == "web" {
        // KDE's programs look here first.
        good &= write(&[], "kdeglobals", "General", "BrowserApplication", id);
    }
    // KDE keeps a list of its own, which has to be made again.
    good && run(&["kbuildsycoca6"]).0
}

/// Lines of a list that every program brings its part of, such as "50:application/pdf:*.pdf".
fn lists(name: &str) -> String {
    data().iter().filter_map(|one| one.parent().map(|one| one.join("mime").join(name))).filter_map(|one| fs::read(one).ok()).map(|one| String::from_utf8_lossy(&one).into_owned() + "\n").collect()
}

fn type_in(globs: &str, ending: &str) -> Option<String> {
    let wanted = format!("*.{}", ending.trim_start_matches('.').to_lowercase());
    let mut best: Option<(u32, &str)> = None;
    for line in globs.lines() {
        let mut parts = line.splitn(4, ':');
        let (Some(weight), Some(kind), Some(glob)) = (parts.next().and_then(|one| one.parse().ok()), parts.next(), parts.next()) else { continue };
        if glob == wanted && best.is_none_or(|one| weight > one.0) {
            best = Some((weight, kind));
        }
    }
    best.map(|one| one.1.to_owned())
}

/// The kind itself, then what it is a sort of: a program for texts can open a page of code.
fn family(kind: &str) -> Vec<String> {
    let parents = lists("subclasses");
    let mut all = vec![kind.to_owned()];
    let mut next = 0;
    while next < all.len() {
        for line in parents.lines() {
            match line.split_once(' ') {
                Some((child, parent)) if child == all[next] && !all.iter().any(|one| one == parent) => all.push(parent.to_owned()),
                _ => {}
            }
        }
        next += 1;
    }
    if kind.starts_with("text/") && !all.iter().any(|one| one == "text/plain") {
        all.push("text/plain".to_owned());
    }
    all.retain(|one| one != "application/octet-stream");
    all
}

fn able(ending: &str) -> Option<(String, Vec<(String, Program)>)> {
    let kind = type_in(&lists("globs2"), ending)?;
    let family = family(&kind);
    let programs = installed().into_iter().filter(|(_, one)| one.says("NoDisplay") != "true" && family.iter().any(|kind| one.has("MimeType", kind))).collect();
    Some((kind, programs))
}

fn ending(word: &str) -> String {
    let Some((kind, programs)) = able(word) else { return "{\"kind\":\"\",\"now\":\"\",\"options\":[]}".to_owned() };
    let chosen = chosen();
    let now = family(&kind).iter().find_map(|kind| chosen.get(kind).into_iter().flatten().find(|id| programs.iter().any(|one| one.0 == **id)).cloned()).unwrap_or_default();
    let options: Vec<String> = programs.iter().map(|(id, one)| line(id, one, "")).collect();
    format!("{{\"kind\":{},\"now\":{},\"options\":[{}]}}", quoted(&kind), quoted(&now), options.join(","))
}

fn opens(word: &str, id: &str) -> bool {
    able(word).is_some_and(|(kind, programs)| programs.iter().any(|one| one.0 == id) && write(&[], "mimeapps.list", "Default Applications", &kind, &format!("{id};")) && run(&["kbuildsycoca6"]).0)
}

fn act(words: &[String]) -> Option<bool> {
    let words: Vec<&str> = words.iter().map(String::as_str).collect();
    let folder = Path::new(&home()).join("autostart");
    Some(match words[..] {
        ["start", id, now @ ("on" | "off")] => starting().get(id).is_some_and(|one| put(&one.path, now == "off", &folder.join(id))),
        ["add", id] => installed().get(id).is_some_and(|one| put(&one.path, false, &folder.join(id))),
        ["remove", id] => starting().get(id).is_some_and(|one| installed().contains_key(id) && fs::remove_file(&one.path).is_ok()),
        ["open", kind, id] => open(kind, id),
        ["opens", word, id] => opens(word, id),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    if words == ["get"] {
        println!("{}", get());
        return ExitCode::SUCCESS;
    }
    if words.len() == 2 && words[0] == "ending" {
        println!("{}", ending(&words[1]));
        return ExitCode::SUCCESS;
    }
    match act(&words) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => {
            eprintln!("This could not be changed: {}", words.join(" "));
            ExitCode::FAILURE
        }
        None => {
            eprintln!("Usage: shell-programs get | start ID on|off | add ID | remove ID | open KIND ID | ending WORD | opens WORD ID");
            ExitCode::from(2)
        }
    }
}
