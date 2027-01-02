//! What our Files asks besides the folder itself. Copying, moving and the bin are
//! done by KDE's engine, never here. This reads, and writes only labels and colours.
//!
//!   shell-files places                 drives and the user's folders, as JSON
//!   shell-files recent                 the last files that were opened, as JSON
//!   shell-files mount|eject DEVICE     for example /dev/sdb1
//!   shell-files about URL              what is known of one file, as JSON
//!   shell-files times URL              when each file of a folder was changed, as JSON
//!   shell-files tag URL on|off NAME    a label, as KDE's programs know them
//!   shell-files colour URL NAME|none   the colour of a folder
mod address;
mod json;
mod settings;

use json::{Value, quoted};
use settings::{folder, run, variable, wait};
use std::fmt::Write as _;
use std::fs::{self, File};
use std::io::{ErrorKind, Read as _};
use std::os::unix::fs::MetadataExt as _;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};
use std::time::Duration;
use std::{env, str};

const LABEL: &str = "user.xdg.tags";
const COLOURS: [&str; 10] = ["red", "orange", "yellow", "green", "cyan", "blue", "violet", "magenta", "brown", "grey"];
const MOST: usize = 5000;
/// The system's own parts are no drives for the user.
const HIDDEN: [&str; 8] = ["/boot", "/efi", "/usr", "/var", "/run/live", "/lib/live", "[SWAP]", "/snap"];
/// Not drives by themselves: something else opens them first.
const INNER: [&str; 6] = ["", "swap", "crypto_LUKS", "squashfs", "LVM2_member", "linux_raid_member"];

/// A path on this PC, or nothing: labels and colours need a real file.
fn local(url: &str) -> Option<PathBuf> {
    let rest = url.strip_prefix("file://")?;
    let rest = rest.strip_prefix("localhost").unwrap_or(rest);
    let rest = &rest[..rest.find(['?', '#']).unwrap_or(rest.len())];
    let path = address::path(format!("file://{rest}").as_ref());
    (rest.starts_with('/') && !path.as_os_str().as_encoded_bytes().contains(&0)).then_some(path)
}

// Drives and folders

fn whole(value: &Value) -> f64 {
    match value {
        Value::Number(number) => *number,
        other => other.text().parse().unwrap_or(0.0),
    }
}

struct Drive {
    removable: bool,
    name: String,
    shown: String,
}

fn look(one: &Value, removable: bool, found: &mut Vec<Drive>) {
    let removable = removable || [one.get("rm"), one.get("hotplug")].contains(&&Value::Bool(true));
    for child in one.get("children").list() {
        look(child, removable, found);
    }
    let places: Vec<&str> = one.get("mountpoints").list().iter().map(Value::text).filter(|place| !place.is_empty()).collect();
    if INNER.contains(&one.get("fstype").text()) || one.get("parttypename").text().contains("EFI") {
        return;
    }
    if !places.is_empty() && places.iter().all(|place| *place == "/" || HIDDEN.iter().any(|one| place.starts_with(one))) {
        return;
    }
    let size = whole(one.get("size"));
    let label = one.get("label").text();
    let name = match label {
        "" if size < 1e9 => format!("{:.0} MB", size / 1e6),
        "" => format!("{:.0} GB", size / 1e9),
        _ => label.to_owned(),
    };
    let url = places.first().map_or(String::new(), |place| address::of(place.as_ref()));
    let shown = format!(
        "{{\"device\":{},\"name\":{},\"size\":{size:.0},\"free\":{:.0},\"url\":{},\"removable\":{removable}}}",
        quoted(one.get("path").text()), quoted(&name), whole(one.get("fsavail")), quoted(&url)
    );
    found.push(Drive { removable, name, shown });
}

fn places() -> String {
    let home = PathBuf::from(variable("HOME", "/"));
    let mut folders = vec![format!("{{\"name\":\"Home\",\"url\":{},\"kind\":\"home\"}}", quoted(&address::of(&home)))];
    for name in ["DESKTOP", "DOCUMENTS", "DOWNLOAD", "MUSIC", "PICTURES", "VIDEOS"] {
        let place = folder(name);
        // A folder that is switched off points at the home folder itself.
        if place != home && place.is_dir() {
            let shown = place.file_name().unwrap_or_default().to_string_lossy();
            folders.push(format!("{{\"name\":{},\"url\":{},\"kind\":\"{}\"}}", quoted(&shown), quoted(&address::of(&place)), name.to_lowercase()));
        }
    }
    let said = run(&["lsblk", "--json", "--bytes", "--output", "PATH,LABEL,SIZE,FSTYPE,MOUNTPOINTS,RM,HOTPLUG,TYPE,PARTTYPENAME,FSAVAIL"]).1;
    let mut drives = Vec::new();
    for one in json::read(&said).unwrap_or(Value::Null).get("blockdevices").list() {
        look(one, false, &mut drives);
    }
    drives.sort_by(|one, other| other.removable.cmp(&one.removable).then_with(|| one.name.cmp(&other.name)));
    format!("{{\"folders\":[{}],\"drives\":[{}]}}", folders.join(","), drives.into_iter().map(|one| one.shown).collect::<Vec<_>>().join(","))
}

fn is_device(text: &str) -> bool {
    text.strip_prefix("/dev/").is_some_and(|rest| !rest.is_empty() && rest.chars().all(|one| one.is_ascii_alphanumeric() || "/_-".contains(one)))
}

fn eject(device: &str) -> bool {
    // Writing what is still waiting can take long on a slow stick.
    if !wait(&["udisksctl", "unmount", "--block-device", device], Duration::from_secs(600)).0 {
        return false;
    }
    let disk = run(&["lsblk", "--noheadings", "--output", "PKNAME", device]).1;
    let disk = disk.lines().next().map(str::trim).filter(|one| !one.is_empty()).map_or(device.to_owned(), |one| format!("/dev/{one}"));
    // Other parts may still be in use; then the stick simply keeps its power.
    wait(&["udisksctl", "power-off", "--block-device", &disk], Duration::from_secs(30));
    true
}

// Kinds of files

/// What the system calls each kind of file, by the end of its name.
struct Kinds(Vec<(u32, String, String)>);

impl Kinds {
    fn new() -> Self {
        let mut all = Vec::new();
        for folder in variable("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(':') {
            let text = fs::read_to_string(Path::new(folder).join("mime/globs2")).unwrap_or_default();
            all.extend(text.lines().filter_map(|line| {
                let mut parts = line.split(':');
                let (weight, kind, name) = (parts.next()?.parse().ok()?, parts.next()?, parts.next()?);
                // A few rules are only for capital letters, such as .C; the common ones do.
                (parts.next() != Some("cs")).then(|| (weight, name.to_lowercase(), kind.to_owned()))
            }));
        }
        Self(all)
    }

    /// The heaviest rule counts, then the longest: .tar.gz before .gz.
    fn of(&self, name: &str) -> &str {
        let name = name.to_lowercase();
        let fits = |rule: &str| rule.strip_prefix('*').map_or(rule == name, |end| !end.contains(['*', '[', '?']) && name.ends_with(end));
        self.0.iter().filter(|one| fits(&one.1)).max_by_key(|one| (one.0, one.1.len())).map_or("", |one| &one.2)
    }
}

// Lately

/// The value of one attribute, with the signs that XML writes differently.
fn attribute(tag: &str, name: &str) -> String {
    let Some((_, rest)) = tag.split_once(&format!(" {name}=")) else { return String::new() };
    let Some(mark) = rest.chars().next().filter(|one| "\"'".contains(*one)) else { return String::new() };
    let value = rest[1..].split(mark).next().unwrap_or("");
    [("&quot;", "\""), ("&apos;", "'"), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")].iter().fold(value.to_owned(), |text, one| text.replace(one.0, one.1))
}

/// From the list all Linux programs write to. What is gone by now is left out.
fn recent() -> String {
    let data = variable("XDG_DATA_HOME", &format!("{}/.local/share", variable("HOME", "")));
    let text = fs::read(Path::new(&data).join("recently-used.xbel")).unwrap_or_default();
    let text = String::from_utf8_lossy(&text).replace(['\n', '\t'], " ");
    let mut rows: Vec<(String, String)> = text.split("<bookmark ").skip(1).filter_map(|part| {
        let tag = format!(" {}", part.split_once('>')?.0);
        let when = attribute(&tag, "visited");
        Some((if when.is_empty() { attribute(&tag, "modified") } else { when }, attribute(&tag, "href")))
    }).collect();
    rows.sort_by(|one, other| other.0.cmp(&one.0));
    let kinds = Kinds::new();
    // On a network drive that is away, asking would take long, so only the PC itself counts.
    let found: Vec<String> = rows.iter().filter_map(|one| local(&one.1)).filter(|path| !["/tmp", "/run", "/mnt", "/media"].iter().any(|one| path.starts_with(one)) && path.is_file()).take(8).map(|path| {
        let name = path.file_name().unwrap_or_default().to_string_lossy().into_owned();
        let kind = Some(kinds.of(&name)).filter(|one| !one.is_empty()).unwrap_or("text/plain");
        format!("{{\"name\":{},\"url\":{},\"icon\":{}}}", quoted(&name), quoted(&address::of(&path)), quoted(&kind.replace('/', "-")))
    }).collect();
    format!("[{}]", found.join(","))
}

// One file

/// Linux's own small programs do what Rust itself has no words for.
fn ask(program: &str, words: &[&str], path: &Path) -> Option<Vec<u8>> {
    Command::new(program).args(words).arg(path).output().ok().filter(|one| one.status.success()).map(|one| one.stdout)
}

fn writable(path: &Path) -> bool {
    ask("test", &["-w"], path).is_some()
}

fn labels(path: &Path) -> Vec<String> {
    let all = ask("getfattr", &["--absolute-names", "--only-values", "--name", LABEL], path).unwrap_or_default();
    String::from_utf8_lossy(&all).split(',').filter(|one| !one.is_empty()).map(str::to_owned).collect()
}

/// Not on a drive without labels, or when the file is not ours to change.
fn set_label(path: &Path, name: &str, on: bool) -> bool {
    let was = labels(path);
    let mut now: Vec<&str> = was.iter().map(String::as_str).filter(|one| *one != name).collect();
    if on {
        now.push(name);
    }
    if now.is_empty() {
        return was.is_empty() || ask("setfattr", &["--remove", LABEL], path).is_some();
    }
    // As numbers, so that no sign in it means anything to that program.
    let value = now.join(",").bytes().fold(String::from("0x"), |mut all, one| {
        let _ = write!(all, "{one:02x}");
        all
    });
    ask("setfattr", &["--name", LABEL, "--value", &value], path).is_some()
}

fn begin(path: &Path) -> String {
    let mut all = Vec::new();
    let _ = File::open(path).and_then(|file| file.take(6000).read_to_end(&mut all));
    String::from_utf8_lossy(&all).into_owned()
}

fn about(path: &Path) -> String {
    let found = match fs::metadata(path) {
        Ok(found) => found,
        Err(error) => return format!("{{\"trouble\":\"{}\"}}", if error.kind() == ErrorKind::NotFound { "gone" } else { "closed" }),
    };
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    let kinds = Kinds::new();
    let kind = if found.is_dir() { "inode/directory" } else { kinds.of(&name) };
    let (mut text, mut count, mut colour, mut trouble) = (String::new(), -1, String::new(), "");
    if found.is_dir() {
        match fs::read_dir(path) {
            Ok(all) => count = i64::try_from(all.count()).unwrap_or(-1),
            Err(_) => trouble = ",\"trouble\":\"closed\"",
        }
        let own = begin(&path.join(".directory"));
        colour = own.lines().find_map(|line| line.strip_prefix("Icon=folder-")).filter(|one| COLOURS.contains(one)).unwrap_or("").to_owned();
    } else if found.is_file() && !["image/", "video/", "audio/"].iter().any(|one| kind.starts_with(one)) {
        // Only true files: reading from a pipe or a device could wait for ever.
        let start = begin(path);
        // The last letter may be cut in two.
        let sure = start.chars().count().saturating_sub(4);
        if !start.contains('\0') && !start.chars().take(sure).any(|one| one == '\u{fffd}') {
            text = start;
        }
    }
    let link = fs::read_link(path).unwrap_or_default();
    format!(
        "{{\"name\":{},\"kind\":{},\"size\":{},\"changed\":{},\"labels\":[{}],\"writable\":{},\"link\":{},\"text\":{},\"count\":{count},\"colour\":{}{trouble}}}",
        quoted(&name), quoted(kind), found.len(), changed(&found), labels(path).iter().map(|one| quoted(one)).collect::<Vec<_>>().join(","), writable(path),
        quoted(&link.to_string_lossy()), quoted(&text), quoted(&colour)
    )
}

/// In thousandths of a second, as the windows count.
fn changed(one: &fs::Metadata) -> i64 {
    one.mtime() * 1000 + one.mtime_nsec() / 1_000_000
}

fn times(path: &Path) -> String {
    let found: Vec<String> = fs::read_dir(path).into_iter().flatten().flatten().take(MOST)
        .filter_map(|one| Some(format!("{}:{}", quoted(&one.file_name().to_string_lossy()), changed(&one.metadata().ok()?)))).collect();
    format!("{{{}}}", found.join(","))
}

/// KDE keeps this in the folder itself, in a hidden file; the rest of that file stays.
fn set_colour(path: &Path, name: &str) -> bool {
    if !path.is_dir() || !writable(path) {
        return false;
    }
    let (file, icon) = (path.join(".directory"), format!("folder-{name}"));
    let Some(file) = file.to_str() else { return false };
    let mut words = vec!["kwriteconfig6", "--file", file, "--group", "Desktop Entry", "--key", "Icon"];
    words.extend(if name == "none" { vec!["--delete", ""] } else { vec![icon.as_str()] });
    // The engine watches the folder, not the hidden file; the new time makes it look again.
    run(&words).0 && ask("touch", &["--no-create"], path).is_some()
}

/// Nothing when these are no words of ours.
fn act(words: &[&str]) -> Option<bool> {
    let say = |text: String| {
        println!("{text}");
        true
    };
    Some(match *words {
        ["places"] => say(places()),
        ["recent"] => say(recent()),
        ["mount", device] if is_device(device) => wait(&["udisksctl", "mount", "--block-device", device], Duration::from_secs(60)).0,
        ["eject", device] if is_device(device) => eject(device),
        ["about", url] => say(about(&local(url)?)),
        ["times", url] => say(times(&local(url)?)),
        ["tag", url, to @ ("on" | "off"), name] if !name.trim().is_empty() && !name.contains(',') && name.chars().count() <= 40 => set_label(&local(url)?, name.trim(), to == "on"),
        ["colour", url, name] if name == "none" || COLOURS.contains(&name) => set_colour(&local(url)?, name),
        _ => return None,
    })
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args_os().skip(1).map(|one| one.to_string_lossy().into_owned()).collect();
    match act(&words.iter().map(String::as_str).collect::<Vec<_>>()) {
        Some(true) => ExitCode::SUCCESS,
        Some(false) => ExitCode::FAILURE,
        None => {
            eprintln!("Usage: shell-files places | recent | mount DEVICE | eject DEVICE | about URL | times URL | tag URL on|off NAME | colour URL NAME|none");
            ExitCode::from(2)
        }
    }
}
