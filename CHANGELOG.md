# Changelog

What is finished, what is being tested and what comes next. Read this first when continuing work.

**Status words:** *Built* = code written. *Boot-tested* = passed the automatic BIOS and UEFI tests. *Accepted* = the founder tested it and said yes.

## Feature tracker
| Feature | Requirement | Status |
|---|---|---|
| ISO build pipeline | WOS-FR-001 | Boot-tested |
| Hardware check | WOS-FR-038 | Boot-tested; not connected to the installer |
| No writes to the host disk | WOS-FR-010 | Boot-tested in live mode only |
| Windows-familiar desktop | WOS-FR-003 | Boot-tested |
| Four desktop styles: Classic, Centred, Dock, Side | WOS-FR-003, 036 | Boot-tested |
| Look-alike icons and window buttons | WOS-FR-003, 036 | Boot-tested |
| Island: music and copy progress in a small pill | WOS-FR-003, 036 | Built |
| Full likeness, step 1: Start menus and Launchpad-style app grid | WOS-FR-003, 036 | Later, once everything works |
| Full likeness, step 2: fonts, spacing, icon positions, right-click menus | WOS-FR-003, 036 | Later |
| Full likeness, step 3: quick settings and notifications panel | WOS-FR-003, 036 | Later |
| Full likeness, step 4: Settings app layout | WOS-FR-003, 036 | Later |
| Choose a style while installing | WOS-FR-036 | Saving the choice is install-tested; the page itself is not |
| Snap layouts, adapted from Wild OS | WOS-FR-004 | Later. Basic snapping already comes with KDE Plasma |
| Installer that works offline | WOS-FR-005 | Boot-tested |
| First-run display and privacy choices | WOS-FR-005 | Not started |
| Encrypted portable SSD | WOS-FR-008, 011 | Later. The live preview from USB already works |
| Android apps, off until turned on | WOS-FR-017 to 020 | Built; the Android test has not passed yet, and the licence review of the Android files is open |
| Folder and clipboard shared with Android | WOS-FR-015, 016 | Next |

## Unreleased (0.1.0-dev)
### Added
- Android apps through Waydroid, included in the ISO so they need no internet. Off until turned on, and refused on PCs that fail the hardware check.
- A pipeline test that starts Android, installs an app, opens it and removes it.
- `preview.sh`: opens the ISO in a window without installing it.
- The island: a small pill at the top centre that shows music and copy progress, with controls when clicked.
- Windows-familiar desktop: Start menu, pinned apps, tray and clock on a bottom taskbar, with our own wallpaper, colour and Start icon.
- Four desktop styles: Classic (Start on the left), Centred (Start in the middle), Dock (menu bar on top, dock below) and Side (our own dark look with one slim bar on the left).
- Look-alike icons and window buttons: Fluent for Classic and Centred, WhiteSur for Dock, now with its app and settings icons. Free GPL-3.0 sets, with company logos removed.
- Each `main` build that passes every test is packed for Docker Hub as `chidaluwisdomorima/wisos`.
- A style page in the installer, and "Change desktop style" to switch later.
- `ACTIVITY.md`, a log of the work behind each feature.
- Boot tests for the desktop style and the version number.
- WistOS installer: language, keyboard, user, disk and optional encryption, with our name and colours. It checks RAM and disk space first.
- Install test: installs WistOS on an empty virtual disk with no internet, then starts it from that disk.
- Weekly automatic build of `main`, to catch Debian updates that break the image.
- This changelog.

### Changed
- Quick checks run side by side: about 9 seconds instead of 14.
- Each push builds once. Pull requests no longer start a second build.

### Fixed
- Dock window buttons are on the left. KDE ignored our setting because it was in the wrong file.
- Apple, App Store, Finder and Windows logos that hid under everyday icon names are gone.
- Installing without internet: the boot loader packages are now on the ISO.
- The image called itself "WistOS 13 (trixie)" instead of its own version.

### Removed
- The KDE and Debian welcome window at first login.

## 29 December 2026: first bootable image
### Added
- Debian 13 and KDE Plasma live image, built on GitHub.
- Automatic boot tests under BIOS and UEFI, including a fake internal disk that must stay unchanged.
- Hardware check that decides which features a PC can install.
- README and approved tech stack.
