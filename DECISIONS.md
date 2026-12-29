# Decisions

Each design choice, the options and why. Newest first.

## 2. Look-alike icons and window buttons (29 December 2026)
**Need:** Classic, Centred and Dock should look as close as possible to Windows and macOS, without shipping Microsoft's or Apple's own files.

| Option | For | Against |
|---|---|---|
| Keep the files in this repo | Simple; builds without GitHub | Thousands of files we do not maintain |
| **Fetch fixed commits while building** | Exact, checked by Git, small repo | The build needs GitHub to be reachable |
| Debian icon packages | Automatic updates | None looks close enough |

**What could fail**
- *A source changes or disappears:* commits are fixed, and the build stops early if a file is missing.
- *Company logos slip in:* files with those names are removed, and WhiteSur's app icons are left out because they imitate Apple's apps. Names cannot catch everything, so screenshots are checked by eye.
- *A theme breaks after a KDE update:* the boot test checks the files, and the weekly build repeats it.

## 1. Desktop styles from standard KDE parts (29 December 2026)
**Need:** four styles that a person can choose while installing and change later.

| Option | For | Against |
|---|---|---|
| Reuse Wild OS's desktop | Finished look | Needs dozens of its packages and changed KDE libraries |
| **KDE look-and-feel packages** | Small, supported by KDE, easy to switch | Less control over the Start menu |
| Write our own shell | Full control | Months of work and high risk |

**What could fail**
- *A switch leaves half of the old style:* the boot test switches through all four and checks each one.
- *Switching resets panel changes:* the app says so before it starts.
