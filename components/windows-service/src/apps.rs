//! The Windows programs in the Start menu.
//!
//! Names come from inside Windows, so they are not trusted: an entry holds only
//! a cleaned name and a number made from the program's id, never a command.

use std::fs;
use std::io;
use std::path::Path;

const PREFIX: &str = "wistos-windows-app-";
const FILES: &str = "wistos-windows-app-files.desktop";
const MOST: usize = 1000;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct App {
    pub name: String,
    /// What Windows calls it.
    pub id: String,
}

impl App {
    /// From the rest of a line "app <name> <id>". None when it is unusable.
    pub fn parse(text: &str) -> Option<Self> {
        let (name, id) = text.split_once('\t')?;
        let clean = |text: &str| !text.trim().is_empty() && text.len() <= 400 && !text.chars().any(char::is_control);
        (clean(name) && clean(id)).then(|| Self {
            name: name.trim().into(),
            id: id.into(),
        })
    }

    /// A short name for files and commands (FNV-1a, 64 bits).
    pub fn key(&self) -> String {
        let hash = self.id.bytes().fold(0xcbf2_9ce4_8422_2325_u64, |hash, byte| {
            (hash ^ u64::from(byte)).wrapping_mul(0x0100_0000_01b3)
        });
        format!("{hash:016x}")
    }

    fn entry(&self) -> String {
        format!(
            "[Desktop Entry]\nType=Application\nName={}\nComment=Windows program\nExec=wistos-windows run {}\nIcon=application-x-ms-dos-executable\nCategories=X-WistOS-Windows;\n",
            self.name.replace('\\', r"\\"),
            self.key()
        )
    }
}

pub fn load(file: &Path) -> Vec<App> {
    fs::read_to_string(file)
        .unwrap_or_default()
        .lines()
        .filter_map(App::parse)
        .collect()
}

/// Remembers the list and makes the Start menu match it.
pub fn save(apps: &[App], file: &Path, entries: &Path) -> io::Result<()> {
    let apps = &apps[..apps.len().min(MOST)];
    fs::create_dir_all(entries)?;
    let mut wanted = vec![FILES.to_string()];
    for app in apps {
        let name = format!("{PREFIX}{}.desktop", app.key());
        write_if_new(&entries.join(&name), &app.entry())?;
        wanted.push(name);
    }
    // Double-clicking a Windows program works only for users who have Windows.
    write_if_new(
        &entries.join(FILES),
        "[Desktop Entry]\nType=Application\nName=Open in Windows\nExec=wistos-windows file %f\nIcon=application-x-ms-dos-executable\nNoDisplay=true\nMimeType=application/vnd.microsoft.portable-executable;application/x-ms-dos-executable;application/x-msdownload;application/x-msi;\n",
    )?;
    for entry in fs::read_dir(entries)?.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.starts_with(PREFIX) && !wanted.contains(&name) {
            fs::remove_file(entry.path())?;
        }
    }
    let list: String = apps.iter().map(|app| format!("{}\t{}\n", app.name, app.id)).collect();
    write_if_new(file, &list)
}

fn write_if_new(file: &Path, text: &str) -> io::Result<()> {
    if fs::read_to_string(file).is_ok_and(|old| old == text) {
        return Ok(());
    }
    fs::write(file, text)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_name_from_windows_cannot_add_lines_or_commands() {
        assert_eq!(App::parse("Word\nExec=rm\tid"), None);
        assert_eq!(App::parse("\tid"), None);
        assert_eq!(App::parse("no id"), None);
        let app = App::parse("A\\nExec=evil\tC:\\x.exe; rm -rf %f").unwrap();
        let entry = app.entry();
        assert!(entry.contains(r"Name=A\\nExec=evil"));
        assert_eq!(entry.lines().filter(|line| line.starts_with("Exec=")).count(), 1);
        assert!(!entry.contains("rm -rf"));
    }

    #[test]
    fn the_start_menu_follows_the_list() {
        let root = std::env::temp_dir().join(format!("wistos-apps-{}", std::process::id()));
        let (entries, file) = (root.join("applications"), root.join("apps"));
        fs::create_dir_all(&entries).unwrap();
        fs::write(entries.join("mine.desktop"), "x").unwrap();
        let word = App {
            name: "Word".into(),
            id: "word.exe".into(),
        };
        let paint = App {
            name: "Paint".into(),
            id: "Paint!App".into(),
        };
        let count = || fs::read_dir(&entries).unwrap().count();
        save(&[word.clone(), paint.clone()], &file, &entries).unwrap();
        assert_eq!(count(), 4);
        assert_eq!(load(&file), [word, paint.clone()]);
        save(&[paint], &file, &entries).unwrap();
        assert_eq!(count(), 3);
        assert!(entries.join("mine.desktop").exists());
        fs::remove_dir_all(root).unwrap();
    }
}
