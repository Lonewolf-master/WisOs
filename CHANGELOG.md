# Changelog

What is finished, what is being tested and what comes next. Read this first when continuing work.

**Status words:** *Built* = code written. *Boot-tested* = passed the automatic BIOS and UEFI tests. *Accepted* = the founder tested it and said yes.

## Feature tracker
| Feature | Requirement | Status |
|---|---|---|
| ISO build pipeline | WOS-FR-001 | Boot-tested |
| Hardware check | WOS-FR-038 | Boot-tested, and used by the installer page |
| No writes to the host disk | WOS-FR-010 | Boot-tested in live mode only |
| Windows-familiar desktop | WOS-FR-003 | Boot-tested |
| Four desktop styles: Classic, Centred, Dock, Side | WOS-FR-003, 036 | Boot-tested |
| Look-alike icons and window buttons | WOS-FR-003, 036 | Boot-tested |
| Island: music and copy progress in a small pill, top centre | WOS-FR-003, 036 | Boot-tested; clicking it open and real music are not |
| Full likeness, step 1: Start menus and Launchpad-style app grid | WOS-FR-003, 036 | Later, once everything works |
| Full likeness, step 2: fonts, spacing, icon positions, right-click menus | WOS-FR-003, 036 | Later |
| Full likeness, step 3: quick settings and notifications panel | WOS-FR-003, 036 | Later |
| Full likeness, step 4: Settings app layout | WOS-FR-003, 036 | Later |
| Choose a style while installing | WOS-FR-036 | Saving the choice is install-tested; the page itself is not |
| Snap layouts: Meta+Z, then choose a place | WOS-FR-004 | Works: passed the full build, live and installed, with a real mouse click |
| Installer that works offline | WOS-FR-005 | Boot-tested |
| First-start choices: screen size and privacy | WOS-FR-005 | The window appears once on an installed WistOS (full build). Choosing in it is not tested in WistOS yet |
| Installer page with the features this PC can run | WOS-FR-038 | The page's list is right and installing works (full build). Clicking through the page is not tested yet |
| Encrypted portable SSD | WOS-FR-008, 011 | Later. The live preview from USB already works |
| Android apps, an optional download | WOS-FR-017 to 020 | Boot-tested; the first-login question, download window and password step are not. Known fault: right after Android starts, an app sometimes needs a second click |
| My phone: Android screen on the PC over USB | WOS-FR-039 | Later. scrcpy needs a part from outside Debian, so it needs a review first |
| About this PC: features, free space, encryption | WOS-FR-012, 038 | Built |
| Drive health and printing | WOS-FR-012, 032 | Built; needs real hardware to test |
| Automatic security updates | WOS-FR-030, 033 | Built |
| Undo an update with Timeshift | WOS-FR-030 | Works: the full build changed the system, went back and restarted. Using Timeshift's own window is not tested |
| Standard system tools and settings pages | WOS-FR-032 | All present in the full build. Scanners, VPN and other devices need real hardware to test |
| Compressed memory for 8 GB PCs | NFR-003 | Built |
| Fonts for Windows documents, screen reader | WOS-FR-014, NFR-014 | Built |
| Windows mode, step 1: installs by itself, kept away from the home network | WOS-FR-027 | Built, switched off. Needs a test with a real Windows installer |
| Windows mode, step 2: each Windows program in its own window and in the Start menu | WOS-FR-027 | Built, switched off. Tested with a stand-in Windows only |
| Windows mode, step 3: Windows pauses when unused, then is saved to disk and gives its memory back. Open programs survive signing out. "Opening" window and settings | WOS-FR-027 | Built, switched off. Tested with a tiny virtual PC and stand-in windows, not with a real Windows. Repair is not written yet |
| Windows mode window: opens Microsoft's page, notices the download and installs by itself | WOS-FR-027 | Built, switched off. Clicked through with a stand-in helper, not with a real Windows |
| Windows programs through WinPodX, with a small Windows | WOS-FR-027 | Being tested with a real Windows. It replaces our own Windows mode above |
| `wis`: one command to install, open, update and remove any program | Founder, 30 December 2026; to be added to the SRS | Passed with real servers for a program from Arch. App store and WistOS packages are not yet tested for real. Not yet in an ISO |
| DistroBridge: programs from Debian, Ubuntu, Fedora and Arch in the Start menu | FR-D01 to D37, to be added to the SRS | Core built and passed with four real Linux versions. No window for it yet, and not yet in an ISO |
| Proton: Windows games and simple programs without Windows | FR-P01 to P33, to be added to the SRS | Opening and Start menu entries passed, online and offline. Double-click is built; its questions on the screen are not yet tested on a real desktop. Steam, games and the choice between Proton and WinPodX are not built |
| Earlier versions of files in the home folder | To be added to the SRS | Planned, after WinPodX and Proton |
| Folder shared with Android | WOS-FR-015 | Works: passed the full build |
| Clipboard shared with Android, off at first | WOS-FR-016 | Works: passed the full build |

## Unreleased (0.1.0-dev)
### Added
- "About this PC": what the PC can run, free space and whether the disk is encrypted.
- Printing, drive health in Settings and a screen reader.
- Fonts with the same widths as Calibri, Cambria, Arial and Times New Roman, so Windows documents keep their layout.
- Debian's security fixes install by themselves, except on metered connections and in the live preview.
- Compressed memory, so 8 GB PCs fill up later.
- A one-minute pipeline check that all listed packages can be installed together.
- Android apps through Waydroid. WistOS asks once after the first login; saying yes downloads about 1 GB, and after that Android works without internet. Refused on PCs that fail the hardware check.
- A quick test on GitHub (`try/` branches) that puts our newest files over a finished ISO, for minutes instead of a full build.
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
