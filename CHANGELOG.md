# Changelog

What is finished, what is being tested and what comes next. Read this first when continuing work.

**Status words:** *Built* = code written. *Boot-tested* = passed the automatic BIOS and UEFI tests. *Accepted* = the founder tested it and said yes.

## Feature tracker
| Feature | Requirement | Status |
|---|---|---|
| ISO build pipeline | WOS-FR-001 | Boot-tested |
| Hardware check | WOS-FR-038 | Boot-tested, and used by the installer page |
| Signed updates of WisOs' own parts | WOS-FR-030, WOS-NFR-022 | Built. Passed in a fresh Debian with practice keys; the full build, an address and the real key are still to come |
| Encrypted WisOs on an external SSD, step 1 | WOS-FR-007 to 011 | Built. Passed on three virtual PCs, one with Secure Boot; the full build and real PCs are still to come |
| No writes to the host disk | WOS-FR-010 | Boot-tested in live mode only |
| Windows-familiar desktop | WOS-FR-003 | Boot-tested |
| Desktop styles: Waterline (default), Centred, Dock, Side | WOS-FR-003, 036 | Waterline built and in test; it replaces Classic. The other three are boot-tested |
| Look-alike icons and window buttons | WOS-FR-003, 036 | Boot-tested |
| Island: music and copy progress in a small pill, top centre | WOS-FR-003, 036 | Boot-tested; clicking it open and real music are not |
| Copied texts: a list to paste again, in every design | WOS-FR-003 | Built, unit-tested. Passed the desktop trial of 1 January; the full build is still to come |
| Widgets in every design: 57, in 4,389 combinations of look and colour | WOS-FR-003, 036 | Built, drawing checked. Passed the desktop trial of 1 January; the full build is still to come |
| Large date on the desktop in three designs; the number date on the lock and sign-in screens | WOS-FR-003 | Passed the desktop trial of 1 January; the full build is still to come |
| News widgets: 7 categories in 3 shapes, and up to 6 feeds of the user | WOS-FR-003 | Helper unit-tested, tried with the real sites. Passed the desktop trial of 1 January with test headlines. Needs the internet |
| Wis Calendar: appointments, repeating days, reminders, shown in the Island | WOS-FR-003 | Unit-tested. Passed the desktop trial of 1 January; the full build is still to come |
| Lock screen: song with its buttons, and the battery | WOS-FR-003 | Passed the desktop trial of 1 January; the battery needs a real laptop |
| Speech to text with held Ctrl, offline (whisper.cpp) | WOS-FR-003 | Understood a real recorded speech, every word. Not tried with a microphone. The speech file, 60 MB, is downloaded once |
| Ten shapes and three sizes of the Island, Pebble first, in both designs | WOS-FR-003, 036 | Opens in both designs; desktop trial running |
| Our own questions while copying and before deleting, on KDE's file engine | WOS-FR-003 | Written; compiling and desktop test are next |
| Wis Screenshot: the screen stands still, draw a part, copy, save or change it | WOS-FR-003 | Opens in both designs; desktop trial running. The Print key still opens KDE's |
| Another key than Ctrl for speaking | WOS-FR-003 | Opens in both designs; desktop trial running |
| Fingerprint for the lock screen | WOS-FR-003 | Page written and opens. Needs a PC with a reader; signing in and changes to the system still ask for the password |
| Releases with rising numbers, a name and a description (`RELEASES.md`) | WOS-FR-001 | Tested with a pretend Docker Hub; first real use is 0.2.0 |
| Tab at the side with values of the PC; music widget in the shape of a folder; thick folders; charging in the Island | WOS-FR-003 | Seen in the desktop trial of 1 January. Charging needs a real laptop |
| Right-click menu in the Dock of both designs | WOS-FR-003 | Built. Passed the desktop trial of 1 January; the full build is still to come |
| Choosing a Wi-Fi network inside both designs | WOS-FR-003 | Built. Passed the desktop trial of 1 January; the full build is still to come |
| Quick controls in both designs: airplane mode, second screen, sending files, ease of use, private network, choice of loudspeaker, warmth of the night light, Bluetooth devices, own order | WOS-FR-003 | Built, engine unit-tested (11). Passed the desktop trial of 1 January; the full build is still to come. Needs a real PC: a second screen, a phone nearby, Bluetooth |
| Menu bar with the menus of programs, system menu, desktops, hot corners, stage, full screen on its own desktop, folders in the Dock, stacks of files on the desktop | WOS-FR-003 | Built for both designs, rules unit-tested. Passed the desktop trial of 1 January; the full build is still to come. The stage shows icons, no live pictures; programs not made with Qt often show no menus in the bar |
| Own Files on KDE's engine: four views, Quick Look, tabs, places and drives, labels, colours of folders, search and kept searches, details, sending | WOS-FR-003 | First version written, its function unit-tested with real files (7). Passed the desktop trial of 1 January; the full build is still to come. Dolphin stays the file manager until the safety tests pass. Missing: cloud places |
| Search: what was used lately, things done by typing them, the web when asked; light of the keyboard; another user | WOS-FR-003 | Built, unit-tested. Passed the desktop trial of 1 January; the full build is still to come |
| Wis Terminal: own window on VTE; pages, side by side, find, asks before pasting commands and before ending what runs, common commands in plain words | WOS-FR-003 | Built and tried on the developer's PC in both colours. Passed the desktop trial of 1 January; the full build is still to come. KDE's Konsole stays until then |
| The Island in both designs: search, timers, position in the song, quick actions | WOS-FR-003 | Written. Passed the desktop trial of 1 January; the full build is still to come |
| Wis Text: pages, find and replace, line numbers, colours for programs; unsaved texts come back | WOS-FR-003 | First version written; its work on files unit-tested (7). Passed the desktop trial of 1 January; the full build is still to come |
| Wis Player: music and films, play keys, shown in the Island, goes on where a film was left | WOS-FR-003 | First version written; its library helper unit-tested (4). Passed the desktop trial of 1 January; the full build is still to come |
| Wis Pictures: looking, slide show, turn, cut, light; changes are saved as a copy without the place | WOS-FR-003 | First version written, its work on photos unit-tested (3). Passed the desktop trial of 1 January; the full build is still to come |
| Wis Calculator, Wis Notes (with tasks), Wis Monitor and Wis Clock (alarms, timers, stopwatch, other cities) | WOS-FR-003 | First versions written; their functions are unit-tested (14). Passed the desktop trial of 1 January; the full build is still to come. KDE's stay until then |
| Settings: 30 choices on our own pages (light and dark, letters, movement, windows, ease of use, lock, sleep, keyboard, mouse, touchpad) from one shared table | WOS-FR-003 | Built, unit-tested (6). Passed the desktop trial of 1 January; the full build is still to come. Eight of KDE's pages are no longer opened |
| Battery and Focus panels in both designs | WOS-FR-003 | Built. Passed the desktop trial of 1 January; the full build is still to come |
| Boot menu, starting animation, sign-in and loading screen in Waterline's look | WOS-FR-003 | Built. Not yet tested |
| Own Settings with 20 sections, on KDE's and Linux's tools | WOS-FR-003 | First version built. Passed the desktop trial of 1 January; the full build is still to come |
| Lock screen in Waterline's look | WOS-FR-003 | Built. Passed the desktop trial of 1 January; the full build is still to come |
| Our own shell, Quickshell on KWin: Waterline, then Horizon | WOS-FR-003, 036 | Waterline is in the image files, not yet through a full build. Horizon is written and in its first desktop test |
| Full likeness, step 1: Start menus and Launchpad-style app grid | WOS-FR-003, 036 | Later, once everything works |
| Full likeness, step 2: fonts, spacing, icon positions, right-click menus | WOS-FR-003, 036 | Later |
| Full likeness, step 3: quick settings and notifications panel | WOS-FR-003, 036 | Later |
| Full likeness, step 4: Settings app layout | WOS-FR-003, 036 | Later |
| Choose a style while installing | WOS-FR-036 | Saving the choice is install-tested; the page itself is not |
| Snap layouts: Meta+Z, then choose a place | WOS-FR-004 | Works: passed the full build, live and installed, with a real mouse click |
| Installer that works offline | WOS-FR-005 | Boot-tested |
| First-start choices: screen size and privacy | WOS-FR-005 | The window appears once on an installed WisOs (full build). Choosing in it is not tested in WisOs yet |
| Installer page with the features this PC can run | WOS-FR-038 | The page's list is right and installing works (full build). Clicking through the page is not tested yet |
| Encrypted portable SSD | WOS-FR-008, 011 | Step 1 passed on virtual PCs. New layout with room for ARM64 in test. Not tried on a real SSD |
| Android apps, an optional download | WOS-FR-017 to 020 | Boot-tested; the first-login question, download window and password step are not. Known fault: right after Android starts, an app sometimes needs a second click |
| My phone: Android screen on the PC over USB | WOS-FR-039 | Built with scrcpy from Debian, installed when first used. Not tried with a phone. iPhone: not possible yet |
| About this PC: features, free space, encryption | WOS-FR-012, 038 | Built |
| Drive health and printing | WOS-FR-012, 032 | Built; needs real hardware to test |
| Automatic security updates | WOS-FR-030, 033 | Built |
| Undo an update with Timeshift | WOS-FR-030 | Works: the full build changed the system, went back and restarted. Using Timeshift's own window is not tested |
| Standard system tools and settings pages | WOS-FR-032 | All present in the full build. Scanners, VPN and other devices need real hardware to test |
| Survives power loss | NFR-005 | Passed on an installed WisOs in a virtual PC, three cuts. Real SSDs, a cut during a system update, and crashing programs are not tested |
| Portable SSD unplugged by accident: message, PC turns off, about 6 seconds of work lost | WOS-FR-047, NFR-005 | Passed in the quick test on a virtual PC. Real SSDs and loose cables are not tested |
| Remove programs in a window | WOS-FR-026, 040 | Built, small tests pass. The window opens on the desktop; removing in it is not tested there |
| Say whether an Android app can use the internet, before installing | WOS-FR-020 | Built, small tests pass |
| Guides: privacy, updates with the browser, parts, speed goals | NFR-002, 009, 012, 018, 022; WOS-FR-022 | Written. The speed goals are not measured on real PCs, the network traffic is not recorded |
| No crash reports sent in the background | NFR-012 | Written; in the next full build |
| Go on after plugging the SSD in again | WOS-FR-047 | Experiment. Passed with a pretend disk (52872911637), not with a desktop or a real SSD |
| Recovery key, new disk password | WOS-FR-050 | Built. Passed on small real encrypted disks; not at the start screen or on an installed WisOs |
| Owner's name on the password screen | WOS-FR-058 | Built, not seen yet |
| Low-data mode and data use | WOS-FR-052 | Built, small tests pass. Discover's own downloads are not checked |
| Check this PC before installing | WOS-FR-053 | Built, tried on one real PC |
| Report for support | WOS-FR-056 | Built, tried on one real PC |
| Guest session | WOS-FR-055 | Built, its test needs the full build |
| Move in from Windows: files and bookmarks | WOS-FR-054 | Built, tested with a pretend Windows disk. Wi-Fi names are not copied |
| Backup on another disk | WOS-FR-051 | KDE's Kup, with a Start menu entry. A file was backed up and restored in the quick test. Not tried with a real second disk |
| Repair system on the portable SSD | WOS-FR-049 | Check, go back and reading files passed on a pretend SSD. Starting it is not tested yet |
| Crashes stay small; record of network traffic; reminder about security repairs | NFR-005, 009, 029 | Crashed parts came back, and only debian.org and fwupd.org were contacted (quick tests). The reminder is not seen on a desktop |
| WisOs on the Arduino UNO Q, shown on a TV over HDMI | WOS-FR-034 | An installer for the board passed on a plain Debian 13 for ARM64 (2.8 GB). Not tried on a real board. No separate TV edition: 035 is dropped |
| Both kinds of processor on one SSD, and one stick for both | WOS-FR-046 | Adding a second system passed on a pretend SSD. Joining the two sticks is in test |
| Move to the next main version of Debian, with going back | WOS-FR-057 | Passed against Debian's preview of 14 in a container: all our packages stayed. The start before the desktop, going back after a fault and after a power cut are in test. Not offered to anybody |
| All our own windows open on the desktop | NFR-014 | 15 windows opened and looked at (quick test 52879845079). All show one same icon, which is still open. Used with the keyboard only: the first-start questions; other buttons are not pressed |
| Data that updates cost each month | NFR-028 | Measured: 400 to 700 MB. In the updates guide |
| Compressed memory for 8 GB PCs | NFR-003 | Built |
| Fonts for Windows documents, screen reader | WOS-FR-014, NFR-014 | Built |
| Windows setup window: opens Microsoft's page, notices the download and installs by itself | WOS-FR-027 | In the Start menu. Clicked through with a stand-in helper; not yet with a real Windows on a real desktop |
| Windows programs through WinPodX, with a small Windows and the Microsoft Store | WOS-FR-027 | Passed with a real Windows (test version). Not tested: Microsoft 365, sound, a user's own Windows 11 Pro |
| Windows programs use the user's own Documents, Pictures, Music, Videos and Downloads | WOS-FR-043 | Tested with a real Windows; in the next image |
| Android sees all visible folders of the user | WOS-FR-015 | Passed with a real Android on three machines; not in a full build yet |
| "Get programs": a window for `wis` | WOS-FR-040 | Built, and searches tried against the real stores; the window opens on the desktop; installing in it is not tested there |
| Microphone in Windows programs | WOS-FR-027 | Passed with a real Windows and a pretend microphone. Not tested with a real one |
| Offer the WisOs version when a Windows program cannot work | WOS-FR-045 | Built, tested without a desktop; not boot-tested |
| `wis`: one command to install, open, update and remove any program | WOS-FR-040 | Passed with real servers: a program from Arch, one from the app store and a WisOs package. Not yet in an ISO |
| DistroBridge: programs from Debian, Ubuntu, Fedora and Arch in the Start menu | WOS-FR-041 | Core built and passed with four real Linux versions. In the ISO. "Get programs" is its window |
| Proton: Windows games and simple programs without Windows | WOS-FR-042 | Opening and Start menu entries passed, online and offline. Double-click is built; its questions on the screen are not yet tested on a real desktop. Choosing between Proton, real Windows and a WisOs version is built, with small tests. Games need a real graphics card |
| Steam with `wis install steam` | WOS-FR-042 | Passed up to its sign-in window. Signing in and games need the founder |
| Earlier versions of files in the home folder: right-click, bring one back | WOS-FR-044 | Passed on a real Btrfs disk. Not boot-tested; the right-click menu is not tested on a desktop |
| Works without internet; user accounts, lock screen | WOS-FR-006, 013, NFR-001 | Tested; in the next image |
| Wistoria, our browser: name, logo, start page | WOS-FR-021 to 024 | Built on Debian's Chromium, being tested. **No agent in it yet** |
| Signed images | NFR-021, 022 | Written; the first signature comes with the next publish |
| Guides: recovery, support list, licences | NFR-006, 015, 020 | Written, and in the image from the next build |
| New WisOs versions for an installed WisOs | WOS-FR-030 | Signed updates are built (see above). They need a public address and the real key, at the official launch |
| Folder shared with Android | WOS-FR-015 | Works: passed the full build |
| Clipboard shared with Android, off at first | WOS-FR-016 | Works: passed the full build |

## Towards 0.2.0 (what users read stands in RELEASES.md)
### Added
- Wis Archives: looks into packed files and unpacks all or a part. "Unpack here" and "Pack as ZIP" stand in the menu of Files. Nothing that is there is ever replaced.
- Wis Documents: reads PDF, finds words, copies, prints and opens documents with a password.
- Wis Devices: every part of the PC, whether it has a driver, and what went wrong since the start.
- **The search finds the pages of our Settings,** and no button opens KDE's settings window any more.
- **"What opens what"** offers only programs that are in the list of programs.
- **Easier to read:** names on the desktop and clear widgets on light pictures, and the names in Horizon's controls.
- **Stillness** shows only the time; the widgets step aside.
- **Lock screen:** after a wrong password you can go on typing at once; no letter is lost.
- **Privacy and design questions** show what you chose before.
- **About this PC** on an installed WisOs no longer says that WisOs cannot be installed.
- **About this PC** no longer lists macOS, and the backup window shows only the backup.
- **Message after a crash:** when the system misses a crash at first, it looks again after 10 seconds.
- **New README** with pictures, download and install steps.
- **Wis Text:** letters can be read in dark colours.
- **Text size with Android open:** on a PC without a graphics card the screen gave no answer, so the size did not change. Android's window now steps aside for that moment and comes back.
- "About this PC": what the PC can run, free space and whether the disk is encrypted.
- Printing, drive health in Settings and a screen reader.
- Fonts with the same widths as Calibri, Cambria, Arial and Times New Roman, so Windows documents keep their layout.
- Debian's security fixes install by themselves, except on metered connections and in the live preview.
- Compressed memory, so 8 GB PCs fill up later.
- A one-minute pipeline check that all listed packages can be installed together.
- Android apps through Waydroid. WisOs asks once after the first login; saying yes downloads about 1 GB, and after that Android works without internet. Refused on PCs that fail the hardware check.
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
- WisOs installer: language, keyboard, user, disk and optional encryption, with our name and colours. It checks RAM and disk space first.
- Install test: installs WisOs on an empty virtual disk with no internet, then starts it from that disk.
- Weekly automatic build of `main`, to catch Debian updates that break the image.
- This changelog.

### Changed
- Our own programs open folders, pictures, texts, songs and films. KDE's versions are hidden from the list and no longer hold the keys (Windows key with E and I, Print, Ctrl+Alt+T).
- Questions and messages of WisOs programs have our own window. Programs that are still KDE's wear our colours, light and dark. The window frame is KDE's in our colours for now.
- "Show in folder" of a browser opens our Files with the file chosen.
- Quick checks run side by side: about 9 seconds instead of 14.
- Each push builds once. Pull requests no longer start a second build.

### Fixed
- Dock window buttons are on the left. KDE ignored our setting because it was in the wrong file.
- Apple, App Store, Finder and Windows logos that hid under everyday icon names are gone.
- Installing without internet: the boot loader packages are now on the ISO.
- The image called itself "WisOs 13 (trixie)" instead of its own version.

### Removed
- The KDE and Debian welcome window at first login.

## 29 December 2026: first bootable image
### Added
- Debian 13 and KDE Plasma live image, built on GitHub.
- Automatic boot tests under BIOS and UEFI, including a fake internal disk that must stay unchanged.
- Hardware check that decides which features a PC can install.
- README and approved tech stack.
