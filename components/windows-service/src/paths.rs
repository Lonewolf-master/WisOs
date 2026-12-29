//! Which folders Windows sees, and what it calls the files in them.

use std::path::{Path, PathBuf};

/// Shared unless the user's own list says otherwise. A harmful Windows program
/// can change everything in them, so the whole home folder is never the default.
const USUAL: [&str; 2] = ["Documents", "Downloads"];

/// The shared folders: from `folders`, one name in the home folder per line.
pub fn shared(user: &Path, list: Option<&str>) -> Vec<(String, PathBuf)> {
    let names: Vec<&str> = list.map_or_else(|| USUAL.to_vec(), |text| text.lines().map(str::trim).collect());
    names
        .into_iter()
        // One plain, visible folder name. The rest would confuse FreeRDP or leave the home folder.
        .filter(|name| !name.is_empty() && !name.starts_with('.') && !name.contains(['/', ',', '\\', '"', '\t']))
        .map(|name| (name.to_string(), user.join(name)))
        .filter(|(_, folder)| folder.is_dir())
        .collect()
}

/// What Windows calls a file, or None when it cannot see it.
pub fn in_windows(file: &Path, folders: &[(String, PathBuf)]) -> Option<String> {
    folders.iter().find_map(|(name, folder)| {
        let whole = folder.canonicalize().ok()?;
        let rest = file.strip_prefix(&whole).ok()?.to_str()?;
        // A backslash is part of a name here, and a folder there.
        (!rest.is_empty() && !rest.contains('\\')).then(|| format!(r"\\tsclient\{name}\{}", rest.replace('/', r"\")))
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn home(name: &str) -> PathBuf {
        let home = std::env::temp_dir().join(format!("wistos-paths-{}-{name}", std::process::id()));
        for folder in ["Documents/Work", "Downloads", "Secret", ".ssh"] {
            std::fs::create_dir_all(home.join(folder)).unwrap();
        }
        home.canonicalize().unwrap()
    }

    #[test]
    fn only_shared_folders_are_visible() {
        let home = home("visible");
        let folders = shared(&home, None);
        let seen = |file: &str| in_windows(&home.join(file), &folders);
        assert_eq!(
            seen("Documents/Work/a b.docx").as_deref(),
            Some(r"\\tsclient\Documents\Work\a b.docx")
        );
        assert_eq!(seen("Secret/a.docx"), None);
        assert_eq!(seen("Documents/a\\b.docx"), None);
        std::fs::remove_dir_all(home).unwrap();
    }

    #[test]
    fn a_strange_list_cannot_share_more() {
        let home = home("strange");
        let folders = shared(&home, Some("Secret\n../..\n/etc\n.ssh\nDocuments,x\n\nMissing\n"));
        assert_eq!(folders.iter().map(|(name, _)| name.as_str()).collect::<Vec<_>>(), ["Secret"]);
        std::fs::remove_dir_all(home).unwrap();
    }
}
