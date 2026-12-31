# How the parts of WisOs fit together

For people who maintain WisOs. Each part is a folder in `components/`, can be tested alone, and talks to the others only through the commands and files below.

| Part | Others use it through | It relies on |
|---|---|---|
| `hwcheck` | `wisos-hwcheck --feature NAME` (exit code 0 = allowed), limits in `features.json` | Nothing of ours |
| `installer` | `wisos-install`; saves the answers in `/var/lib/wisos/choices/` | `hwcheck`, `portable`, `desktop` |
| `portable` | `/usr/lib/wisos/portable list, prepare, install`; marks an SSD with `/etc/wisos-portable` | Debian's installer (Calamares) |
| `desktop` | `wisos-style`, `wisos-welcome` | KDE Plasma |
| `browser` | The normal `chromium` command | Debian's Chromium |
| `android` | `wisos-android` | `hwcheck`, Waydroid |
| `windows` | `/usr/lib/wisos/windows-app`, `setup-windows-apps` | `hwcheck`, Proton, WinPodX |
| `linux-programs` | `distrobridge` | Podman |
| `wis` | `wis`; reads the list of alternatives of `windows` | The three parts above, Flatpak, apt |
| `files-history` | `/usr/lib/wisos/earlier` | Snapper, Btrfs |
| `disk-password` | `wisos-disk-password`, `/usr/lib/wisos/disk-password`; the owner's text in `/etc/wisos/owner` | cryptsetup, `desktop` (start screen) |
| `data` | `wisos-data`; `/usr/lib/wisos/metered` (exit code 0 = data costs money) | NetworkManager, vnStat |
| `guest` | `wisos-guest` | systemd |
| `move-in` | `wisos-move-in` | udisks |
| `support` | `wisos-check --text`, `wisos-report --text` | `hwcheck` |
| `updates` | `/usr/lib/wisos/snapshot` | Timeshift, apt |
| `system` | `wisos-pc`, `/usr/lib/wisos/selftest` | All of them, only to check them |

## Rules that keep parts replaceable
- A part never reads another part's private files, only what is named above.
- Everything asks `hwcheck` before it installs something large.
- Each program runs as the user. It asks for the password only for the step that needs it.
- What differs between processors is in `platform/`, or behind one check for the processor.

## Replacing a part
Keep its command and its exit codes, run its tests in `components/NAME/tests`, then the full build. Example: another way to run Windows programs only has to answer to `windows-app open FILE`.
