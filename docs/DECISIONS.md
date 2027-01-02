# Decisions

Each design choice, the options and why. Newest first.

## 59. Who asks when files are copied (2 January 2027)
KDE's engine for files (KIO) opened KDE's own windows for "this file is already there", for errors and before deleting.

| Option | For | Against |
|---|---|---|
| Change KIO itself | Reaches every program | Must be fitted again at each update |
| New windows of our own in each design | Full freedom | More to keep, for a question that is short |
| **A small module that answers the engine's questions with our question window** | KIO has a place made for this; one window for all designs; KDE's comes back if ours cannot start | Only our programs use it; KDE's own programs still ask their way |

**Decision:** the third. The first answer is always the one that loses nothing ("Keep both"), and no answer means stop.

## 58. AMD64 first, ARM64 at the official release (founder, 2 January 2027)
WisOs is built and tested for AMD64 only for now. The ARM64 version follows at the official
release, and a version for phones is wished for after that.
- **Why:** the ARM64 test on GitHub must imitate the processor and ran out of its 4 hours. One
  system that works well comes before two that are half tested.
- **Price:** the one stick and the one SSD for both processors wait too (WOS-FR-046).
- **Still holds:** code stays free of parts that only work on AMD64, and what differs stands in `platform/`.

## 57. Our programs are the ones that open, before 0.2.0 is merged (founder, 2 January 2027)
**Question:** our Files, Settings and other programs were in the image, but KDE's still opened by default and stood in the list beside ours.

| Option | For | Against |
|---|---|---|
| Merge, and change it in the next image | Faster | The first image with our desktop still shows KDE in daily use |
| Remove KDE's programs | Nothing left to see | Our Settings still opens KDE's last pages; no way back when ours fails |
| **Ours by default, KDE's hidden but installed** | What the user sees is ours; a way back stays | The disk holds both for now |

**Decision:** the third. It replaces the condition in decision 47 that Dolphin stays the file manager. Folders, pictures, texts, songs and films, the pinned programs, the keys and "show in folder" of other programs go to ours. Questions of our programs are drawn by our own window; programs still ask in the words of KDE's helper, which takes over if ours cannot start. KDE programs that have no replacement yet wear our colours and window frame.

**What could fail**
- *A file is lost when a stick is pulled out while it moves:* the long desktop test now does exactly that.
- *Our question window does not start:* KDE's opens in its place, so an important question is never lost.
- *A password in a question could be read by others:* the answer goes through a pipe into memory that only the user can read, and is removed at once.

**Still KDE's own windows:** choosing a file, archives, PDF, the program store, disks, scanner, system messages and saved passwords.

## 56. Numbers of the releases (founder, 1 January 2027)
**Need (founder):** every release on Docker Hub its own rising number, a name and a description. Until now all were `0.1.0-dev` and a code.

| Option | For | Against |
|---|---|---|
| 1.0, 1.1, 1.2, then 2.0 | Short | A repair looks as large as a new feature |
| Year and month, such as 2027.01 | Shows the age | Says nothing about how large the change is |
| **Three parts, 0.2.0 (semantic versioning)** | The usual way; repairs, features and a new experience each have their place | One more number to explain |

**Decided:** `RELEASES.md` holds number, name and text; the image, the system and Docker Hub read it. A published number is never replaced: a build without a new number only moves `dev`. We start at 0.2.0 "Waterline". 1.0.0 is kept for the official launch.

## 55. Ten shapes of the Island, Pebble first (founder, 1 January 2027)
**Need (founder):** several Islands to choose from, one as the default, and the user can change it.

| Option | For | Against |
|---|---|---|
| One shape for each design, as before | Least to test | No choice |
| A file of its own for each shape | Each can differ in everything | Ten times the code; every new function must be built ten times |
| **One Island, ten outlines** (`island.js`) | Every function works in every shape at once; both designs share it | A shape cannot behave completely differently |

**Decided:** all ten, in both designs; each design remembers its own. Pebble is the default in both. Only Wave in Waterline rises from the line at the bottom; the others stand on top. While speaking, the bars of the music show instead of a zigzag.

**Limit:** the desktop is not told how loud a song is, so the bars show only that music plays. For speaking they follow the real voice.

## 54. News widgets: which sites (1 January 2027)
**Need (founder):** news by category instead of the weather, "from Google and others like Hugging Face".

| Option | For | Against |
|---|---|---|
| Google News' feeds | Every topic, every language | Its feed says: personal, non-commercial use only, anything else is forbidden. WisOs will be sold |
| A news service with a key | One contract, many sources | Costs money for each user, and one company sees what all of them read |
| **Feeds of sites that offer them, asked by the PC itself** | Free, no account, no company in between | Fewer topics, mostly English |

**Chosen:** the third. Only headline, site and link are kept. Users can add up to six feeds of their own.

**What could fail**
- *A site changes its mind or its address:* what was kept stays; the widget says when it has nothing.
- *A feed carries something harmful:* it is read as plain text; only web addresses can be opened.
- *Hugging Face and Hacker News say nothing clear about use in a product:* ask them before the launch, or leave them out.

## 53. Five new parts from the founder's pictures (1 January 2027)
The founder gave four pictures as ideas and asked for these. Only the ideas are used: no picture, name or logo of others ships.

| Part | What was asked | How |
|---|---|---|
| Folders | A second, thick folder style; the user switches in Settings | One more set beside ours, drawn by `draw_icons.py` |
| Music | A widget in the shape of a folder | A new look in the gallery; real song from any player |
| Side tab | Values of the PC at the edge; the user chooses which | Hides when not wanted; values from `Values.qml` |
| Speaking | Hold Ctrl for 5 seconds: the Island records, a wave follows the voice, and after letting go the words can be opened in a program | KWin tells only that Ctrl is held, so no typing is read. Words are made on this PC, without internet |
| Charging | Animation and sound until the cable is out, without disturbing the Island | Beside the time, one step a second |

**What could fail**
- *Ctrl is held for other reasons, such as choosing many files:* the Island shows a countdown, and any sound is thrown away unless the user keeps the words.
- *The speech model is large:* it is not in the image; the user downloads it once.

## 52. The engine of the Wis Player (1 January 2027)
**Question:** the founder wants a media player, shown in the Island. What plays?

| Option | For | Against |
|---|---|---|
| mpv with its plugin for play keys | Plays nearly everything, very mature | On Wayland it opens its own window, which looks like mpv; 3.5 MB and about ten more libraries |
| **Qt's own player engine (Qt Multimedia)** | Draws inside our window in both designs; uses the FFmpeg libraries that are in WisOs already; 2.4 MB | No play keys, so that part is ours; fewer special formats than mpv |
| Our own on GStreamer or FFmpeg | Full control | Years of work that others did |

**Decision:** the second. The missing part, telling the desktop what plays (MPRIS), is a small C++ module of ours, `org.wisos.engine`. The list of songs and films comes from a Rust helper. The player opens files of this PC only.

## 51. Compiled code wherever it can do the whole job (founder, 1 January 2027)
**Question:** decision 50 moved only the parts that run all the time to Rust. The founder: when C, C++ or Rust can do the job 100%, prefer it over Python, because a fast system is better.

**Measured on the developer's PC:** Python needs 72 ms before it does anything; a compiled helper needs 2 ms. Our helpers took 85 to 270 ms for each call, and a user waits for them at every click. So decision 50 was too narrow.

| Option | For | Against |
|---|---|---|
| Rewrite all 34 Python files at once | Quickly "done" | 6,857 lines that work and are tested become untested together, also those that change disks |
| **New parts compiled; old ones moved in order of how often a user waits for them** | The gain comes first where it is felt, each move is tested by the same tests | Two languages for a while |

**Decision:** the second. No new helper is written in Python when Rust or C++ can do it. Order: first what the desktop calls at a click (sums, choices, quick controls, desktop, files, alarms, notes, clipboard, menus), then programs such as the terminal window, last the rare tools (repair, portable SSD, next Debian), where safety counts more than 70 ms. Rust for helpers; C++ where the engine is Qt or KDE. What can be read by the window itself needs no helper at all: the Island reads the alarms from their file. The unit tests stay and run against the new program, so its behaviour must be the same. This replaces "short scripts stay Python" in decision 50.

## 50. Rust where speed or safety needs it (founder, 1 January 2027)
**Question:** the founder asks for Rust wherever necessary, for speed and memory safety. Which parts?

| Option | For | Against |
|---|---|---|
| Everything in Rust | One language, fastest | Months of rewriting what works; short scripts that only call KDE's tools gain nothing a user can feel |
| **What runs all the time, reads untrusted data in bulk, or grants permission** | The gain is where it counts | Two languages |
| Stay with Python and Bash | Nothing to compile | Each helper that keeps running costs 7 MB or more and three times the processor |

**Decision:** the second. Python and Bash are memory-safe too, so the reasons for Rust are speed, memory and strict checking. Measured on the first one, the engine of Wis Monitor: 51 ms of processor each look instead of 162, and 0.9 MB instead of 6.9 MB. Next: the menus of programs (`shell-menu`), which runs as long as the menu bar is on. The policy service and the agent core are in Rust from the start, as decided before.

**Rules:** no `unsafe`; no crates from outside unless one is recorded in the register; built with Debian's own compiler; a package for each kind of processor (`wisos-engine`).

## 49. Wis programs: every included program gets our face (founder, 1 January 2027)
**Question:** the included programs carry our names and icons, but their windows are still KDE's. Restyle them, replace them, or leave them?

| Option | For | Against |
|---|---|---|
| A theme for KDE's programs | Quick, all at once | Their shape, menus and "About" pages stay KDE's |
| **Our own small programs on existing engines** | Our design in every style, no foreign name; only the features people use, plus our own | Each one must be written and tested; fewer features than KDE's at first |
| Change KDE's programs themselves | All features from the start | Every change must be fitted again at each update |

**Decision:** the second, and the theme for whatever is not replaced yet. This goes further than decision 48: the terminal window is included, and new programs for everyday use are added. All of them share one frame, one set of functions and the colours of the chosen design.

**Conditions:** KDE's program stays installed until ours does the daily work and has passed its tests. Programs that can lose data (text, notes, files) need tests for a full disk and for closing without saving. An office suite is still not included. There is no logo for now.

## 48. Our interface on Linux's engines, everywhere (founder, 1 January 2027)
**Decision:** what decision 47 says for Files and Settings holds for the whole system: the interface is replaced by ours, the engine underneath stays, and we add to it or change it where that is possible.

**How we do it, in this order:** use the engine as it is; add beside it (an add-on or a shared function); send the change to its makers; change it ourselves only when nothing else works, in a package of its own with the reason written here. Every change of our own must be fitted again at each update, and the licence (often GPL) asks us to pass its source on.

**Order of work:** Settings, Files, then the small programs by how often they are used (pictures, text, calculator, screenshot, task monitor). Until ours is ready, KDE's program stays under our name. Large programs such as an office suite or a video editor are not redrawn.

## 47. Files and Settings: our own window, KDE's engine (founder, 1 January 2027)
**Question:** KDE's file manager (Dolphin) and Settings show KDE's name and look, and lack parts of the component list. Change them, or write our own?

| Option | For | Against |
|---|---|---|
| Change Dolphin itself | Everything works from the start | Our changes must be merged again at every KDE update; hard to give two faces; KDE's name in many places |
| **Our own window on KDE's engine (KIO)** | Our design in every style; updates of the engine just arrive; nothing tied to KDE's desktop | The window must be drawn, and Dolphin's small details are missing at first |
| Write everything | No KDE at all | Copying and deleting are where people lose data; years of tested work thrown away |

**Decision:** the second. The engine is not changed. What it lacks (folder colours, tags, Wis Share, Quick Look) is added beside it: as add-ons where KIO allows them, otherwise as shared functions that every design calls. Settings follows the same rule: our pages, KDE's and Linux's tools do the change.

**Conditions (the first one was replaced by decision 57):** Dolphin stays the file manager until ours has passed tests with a full disk, a stick pulled out while copying, no permission and equal names. Order: the image, then Settings, then Files. First step of Files: a small version that only browses and shows Quick Look, tried in Waterline, Horizon and Wayfire.

## 46. Every screen is WisOs (founder, 1 January 2027)
**Rule:** nobody should see Debian, KDE or other Linux branding, from the boot menu to the last window. The main colours are those of Waterline. There is no logo yet; the W of Waterline stands for it, and a new logo replaces two pictures (`mark.png`, `word.png`).

**Options for the screens before the desktop**
| Option | For | Against |
|---|---|---|
| A video or many frames | Any film is possible | Large, slow on old PCs, and not possible at sign-in |
| Each screen with a look of its own | Easy | The picture jumps four times |
| **One picture of a few parts, drawn the same everywhere (chosen)** | Nothing jumps; under 100 KB; one generator, `components/desktop/start_pictures.py` | Plymouth, Qt and GRUB each need their own short code |

**Limits we keep on purpose**
- The name of the folder of the signed starter stays `debian`: Secure Boot looks for it there. No user sees it.
- The system still says in its files that it is based on Debian, because programs and updates read that.
- Licences require that authors stay named. They get one page, "Licences and thanks", instead of being removed.

## 45. Waterline is the default desktop (founder, 1 January 2027)
The founder asked to put both designs into the system, with Waterline as the default, and to remove the old default look. Horizon follows as the second design.

| How it starts | For | Against |
|---|---|---|
| **Inside KDE's own service for the desktop (chosen)** | Starts, ends and returns after a crash at the same moments as KDE's; nothing else in KDE changes | We replace a few lines of KDE's service |
| A second service beside it | Separate | Both could run, or none |
| A sign-in session of its own | Clean | A second session to keep up to date |

- **Never an empty screen:** after four crashes within a minute, or when a part is missing, KDE's plain desktop comes instead.
- The style "Classic" is gone from the choice. Its layout stays hidden in the image, only for that emergency.
- Centred, Dock and Side remain as choices.
- **Main risk:** KDE's desktop also does unseen work, such as the volume keys, the clipboard history and the progress of copying. The test checks what we know of; the clipboard history is replaced by our own service (`wisos-clipboard`), in memory only unless the user chose otherwise, and never with what a password manager marks as secret.

**Wallpapers (founder, same day):** the founder supplied two; "Luminous teal waves" is the default everywhere, "Iridescent ribbon" comes along. The agent added "Dawn waves" and "Dusk waves", drawn by `components/desktop/waves.py` from formulas. The green hills stay as a choice. Waterline has its own picker, because KDE's page only talks to KDE's desktop. **Rule from the founder:** what depends on one particular desktop, we build ourselves. The supplied pictures are 1671 pixels wide and were enlarged to 2560; on a 4K screen a larger original would look sharper.

**One set of functions, several faces (founder, same day):** changing the design never changes what the system can do. Every design calls the same shared parts (windows, sound, light, messages, activities, search, wallpaper, actions). A test stops a design from doing system work itself. The Wayfire desktop must use the same parts.

## 44. Wayfire for the second desktop, and who designs which (founder, 1 January 2027)
The founder asked to add Wayfire, and gave the design of Classic WisOs to the agent. The founder designs the other desktop later.

- **Classic WisOs:** KDE's services and KWin, with our own shell in Quickshell. Design by the agent.
- **The founder's desktop:** Wayfire with Quickshell, as a second session chosen when signing in. Wayfire takes the place that Hyprland had in decision 42.
- Only one of them can run at a time: KWin and Wayfire both draw the whole screen, so they cannot be mixed in one session.

| For the second desktop | Good | Bad |
|---|---|---|
| **Wayfire (chosen)** | In Debian 13 itself, for AMD64 and ARM64; MIT licence; wobbly windows, cube, blur and own plug-ins | Smaller project; Debian has 0.9, the newest is 0.11 |
| Hyprland | More users, rich animations | Only in Debian's backports, changes quickly |
| KWin again | Everything we have works at once | Window animations are harder to write |

**Two designs for Classic (founder, same day):** the agent may make two. "Waterline" is accepted. Users will be able to choose between several designs.

**What Wayfire does not change:** the Dynamic Island is drawn by Quickshell, not by KWin or Wayfire. It can move the same way on both. Wayfire gives freedom for the *windows*: how they open, bend, and fly into the Dock or Island.

**Main risk:** our Dock, program name and workspaces use KDE's list of windows, which Wayfire does not offer. Snap layouts, night light, brightness and the Android and Windows windows also rest on KWin. Each needs a second way, and each doubles a test. So: first a small trial that lists what fails, then building.

## 43. A new main version is installed in a copy (31 December 2026)
**Need:** the move to the next Debian must survive a power cut at any moment. A test showed that ours did not.

| Option | For | Against |
|---|---|---|
| Change the running system, go back if it fails (before) | Simple | After a power cut the half-changed system must repair itself. It could not |
| Repair from the starter's menu or the stick | Independent of the broken system | The user must do it, at the worst moment |
| **Install in a Btrfs copy, then both change places in one step** | There is always one whole system | More steps; the starter is renewed after the change, still with the old kernel |

**What could fail**
- *The power goes out while the starter is renewed:* the old kernel and its drivers are still there and start the new system, which finishes the work.
- *A program keeps data in its own Btrfs part inside the system:* the move refuses to begin and names it.
- *Not enough space:* a copy costs only what changes; 12 GB must be free as before.

## 42. Several desktops on one WisOs, after layer 1 (founder, 31 December 2026)
Mandatory, and final. It replaces the last paragraph of decision 41: Hyprland is no longer only a possible extra.
- **Classic WisOs** stays KDE Plasma and always works.
- **A second session, Hyprland with Quickshell**, is installed beside it and chosen when signing in.
- **A Windows-inspired and a macOS-inspired design** follow, each from a repository the founder supplies. Each is judged alone: KDE if it can reproduce the design completely, without substitutes; otherwise Hyprland with Quickshell.
- **Order:** finish and report layer 1, then the second session, then study of both repositories and a written feasibility check, and only then building.

**Founder's answers, later that night:** Quickshell on top of KDE counts as a KDE solution, if it reproduces the design completely, with its animations. The macOS-inspired design comes first, from the open-source project WacOs. Copy what its licence allows, otherwise build the same thing ourselves. The founder will also send a list of more parts for layer 1; layer 1 is not complete before those are done.

**Risks to solve first:** Hyprland may have to be built and kept up to date by us, if Debian 13 does not have it. Every session adds tests, for both kinds of processor. The rule against Microsoft's and Apple's logos, icons, fonts and wallpapers still applies, and a repository without a licence cannot be copied.

## 41. KDE stays the foundation (founder, 31 December 2026)
| Option | Good | Bad |
|---|---|---|
| **KDE Plasma (chosen)** | Settings, sound, Bluetooth, printers, screens and screen reader included; familiar to Windows users | Its panels limit how far our own design can go |
| Hyprland with Quickshell | Freest design and animations | Those everyday parts must be collected or built; styles, snap layouts, island and many tests start again |

In the design step, after layer 1, we try Quickshell on top of KDE for our own panel, menus and island. One panel first, because some of its features are made for Hyprland. Hyprland may come later as an extra for advanced users.

## 40. The move to the next main version of Debian (31 December 2026, WOS-FR-057)
| Option | Good | Bad |
|---|---|---|
| Install it while the desktop runs | No waiting | Replaces the desktop while it is in use; Debian advises against it |
| **Download first, install at a restart, before the desktop (chosen)** | Nothing in use is replaced; works without network; systemd has this built in | The PC cannot be used for up to an hour |
| Install WisOs again from a new stick | Simple for us | The user loses programs and settings |

- Before it starts, WisOs takes a picture of the system. If the move fails, it goes back by itself. Files in the home folder are not part of the picture and stay.
- Sources of strangers are switched off during the move, because they may not have the new version.
- It refuses on battery, on connections that cost money, with less than 12 GB free, and when WisOs cannot take pictures of itself.
- **Nobody is offered it** until an update from us says so, after we tested it. Debian 14 is not out yet.
- **Main risk:** Debian's preview changes daily, so our test is an early warning and not a proof.

## 29. The WisOs browser is Wistoria (30 December 2026)
**Goal:** the browser is our own: a fork of Chromium, changed into an agentic WisOs browser with its own name and logo. The image holds Debian's unchanged Chromium today, as a stand-in.

| Way | For | Against |
|---|---|---|
| Debian's Chromium with our name, look, start page and a built-in agent panel | Soon; Debian delivers the security fixes | Not a fork; cannot change the browser's inside |
| **Our own small set of changes on Chromium's source, built by us** | A real fork; can change anything | About 100 GB to build, a build server, and a new build for every security release |
| Start from BrowserOS, a finished agentic fork | Most is done | AGPL-3.0, so ask first; we depend on their speed with fixes |

**Decided by the founder:** the first way only. The name is **Wistoria**, in full "The Wistoria agentic browser". The founder may change the name and logo later.

**How it is built**
- A menu entry with Debian's own file name in `/usr/local/share/applications`. It covers Debian's, and updates cannot overwrite it.
- The start page is a built-in extension. It works offline and uses the search engine the user chose. The agent panel goes into the same extension.
- The extension is packed and signed while the image is built, with a key that is thrown away. As a loose folder it loaded too late: from the second start on, DuckDuckGo's page came first. The very first start still uses the loose copy, because the packed one is only being added then.
- Not chosen: setting the page by policy. It always works, but the browser then says "Managed by your organization", and the user cannot change the page.
- The logo: two ribbons crossing to a W, purple for the web and teal for WisOs, with a gold dot for the assistant.
- Saved passwords: KDE's wallet opens with the sign-in password. Without a wallet (USB stick, automatic sign-in) the browser keeps them in its own file, which is not locked with a password. Before, a technical window about wallets hid the browser at its first start.

**Limits**
- It still says Chromium in the window title, on the "About" page and in its settings. Only a fork can change that.
- *Agentic* is the goal. No agent is in it yet: a web page could give an agent orders, so the permission service comes first.
- If the browser is stopped by force within ten seconds of its very first start, the next start shows DuckDuckGo's page once.
- A company or trademark check for the name has not been done.

## 38. WisOs on an Arduino UNO Q, with a TV as its screen (founder, 31 December 2026)
**There is no TV edition.** The founder connects an Arduino UNO Q to the TV with HDMI. The TV seems smart, but it is only the screen: WisOs runs on the Arduino. The board takes the place of the Raspberry Pi in WOS-FR-034. The separate TV screen of WOS-FR-035 is dropped.

**Facts:** ARM64 processor (Qualcomm QRB2210), 2 GB memory with 16 GB storage or 4 GB with 32 GB. The picture comes out of its one USB-C socket, so it needs a USB-C hub with HDMI and power. Reviewers call its desktop slow and online video weak.

| Option | For | Against |
|---|---|---|
| Our ARM64 stick image | One image for all | That image expects the start system of a PC. This board starts from its inner storage in Qualcomm's own way |
| **Arduino's own Debian 13 system, with WisOs parts on top** | Start, picture and Wi-Fi come from the maker and keep being updated. Same Debian as WisOs | Bound to Arduino's kernel |
| Our own system from the ground up | Full control | Much work, and we would repeat what Arduino already maintains |

**Chosen:** the second. First install WisOs parts on a running board; make an image of our own later with Arduino's recipes (arduino/arduino-deb-images, BSD-3-Clause, active in December 2026).
**Limits to expect:** no Windows programs, no Windows games, probably no Android on this board. The full WisOs desktop may be too heavy for it. Measure memory, start time and 1080p video on the real board first. If needed, switch off effects and background parts there. Letters must be large enough to read from a sofa.
**Order:** after the PC version, as the requirements say (Must-Later).

## 39. Repairs from the SSD itself (31 December 2026)
The recovery part of the portable SSD holds a complete copy of the stick, reached from the start menu. The other choice, a small rescue system of our own, would be a second system to build and keep safe. The copy costs about 3 of the 8 GB kept for it. It can lag behind: updates of the SSD do not change it.
Going back also puts kernels aside whose drivers are gone, because the kernels lie in a part that "undo" does not reach.

## 37. New requirements 40 to 58 (founder approved all, 31 December 2026)
WOS-FR-040 to 048 write down what was decided or built already. The system architect proposed the rest and the founder approved them:
- 049 recovery on the SSD, 050 recovery key and password change, 051 backup on another disk, 052 low-data mode, 053 check the PC before installing, 054 move in from Windows, 055 guest session, 056 report for support, 057 move to the next Debian version, 058 owner's name on the password screen
- NFR-028 data cost, NFR-029 declared support period

**Why these:** each prevents lost files, or answers the pitch: expensive data, shared PCs, people coming from Windows.
**Risk:** more promises than one builder can keep. Order: what protects files first (049 to 051), then data cost (052).

## 36. When the portable SSD is unplugged by accident (founder's question, 31 December 2026)
**Options:** run WisOs fully from memory; warn and turn off; freeze and continue when the SSD is back.
**Choice:** warn and turn off now, and lose less: changes go to the SSD every few seconds. Freeze and continue is an experiment. It is used only if repeated unplugging never damages a file.
**Why:** running from memory needs too much of it on an 8 GB PC and still loses new work. Continuing is risky: an SSD that lost power may have forgotten data it had reported as saved.
**Weak points:** text never saved in a program is still lost. Real SSDs and loose cables are not tested. A short, tight cable and a clip should come with SSDs we sell.

## 35. No password while running from the stick (founder, 30 December 2026)
Before WisOs is installed there is nothing to protect: signing in needs only Enter or a click. The screen does not lock by itself and the PC does not go to sleep. Debian's hidden password "live" is removed at each start from the stick.

An installed WisOs and a portable SSD always have the password the user chose, and lock as usual.

## 34. One install icon, and the first question decides (founder, 30 December 2026)
| Option | For | Against |
|---|---|---|
| Two icons on the desktop | Both ways are visible at once | More to understand; the SSD entry also stayed in the menu of an installed WisOs |
| A choice inside the installer's disk page | One window | That page lists internal disks. A wrong click there could erase the PC |
| **One icon that first asks "On this PC" or "On a portable SSD"** (founder's idea) | One way in; the SSD path still never shows an internal disk | One more question |

Closing the question changes nothing.

## 33. Layout of the SSD, with room for ARM64 (30 December 2026)
**Need:** decision 31. A second system must fit on the SSD later, without erasing it.

| Option | For | Against |
|---|---|---|
| Two systems in one Btrfs area | Simplest, shares all free space | Undo (Timeshift) accepts only one system in each area |
| Two encrypted parts | Fully separate | Two passwords, sizes fixed for ever |
| **One encrypted part with volumes (LVM) in it** | One password, sizes can change later, undo works for each system | One more layer |

- Parts: starter 1 GB, kernels 2 GB for each system, recovery 8 GB, and the rest encrypted. The parts for ARM64 and recovery are empty for now.
- The first system gets all the encrypted space. Adding ARM64 makes it smaller first. Tested on a pretend disk: a file was unharmed.
- The SSD opens only its own volumes, never those of the PC it is plugged into.
- The password may be tried as often as needed, so a typing mistake never ends in a technical screen.
- The start parts are hidden in the file manager.

**What could fail:** making a system smaller needs free space in it. The step that adds ARM64 must check that first.

## 32. Folders by feature, and by architecture (founder, 30 December 2026)
**Need:** a commercial product for two architectures. Today nearly all our programs lie in one folder, `os/config/includes.chroot` (the old place).

**Choice:** `components/` with one folder for each feature and its tests, `platform/` with common, amd64 and arm64, `image/`, `packaging/`, `tests/` for the whole system, `docs/`. Not a tree for each architecture: the code would exist twice and drift apart.

**When:** after the SSD test passes and before ARM64, as a change of its own with a full build.
**What could fail:** *a file gets lost or changes its rights on the way.* The list of files in the packages is compared before and after.

## 31. Two architectures, AMD64 and ARM64 (founder, 30 December 2026)
**Decision:** WisOs is made for both, as one product for paying users with many kinds of computers. One SSD can hold both systems. Audit approved: `wisos-system` and the themes serve both, each system has its own Debian.

| Option for the SSD | For | Against |
|---|---|---|
| Fixed partitions for each system | Simple | Two or three passwords, sizes hard to change |
| Both systems in one Btrfs | Free space is shared | Timeshift (undo) accepts one system in each file system |
| **One encrypted area with a volume (LVM) for each system and one for the user's files** | One password, sizes can change, undo works | One more layer |

- Order: finish the AMD64 SSD with room for ARM64, an ARM64 image, both on one SSD, one stick for both, real devices.
- Proton and Steam do not exist for ARM64. Users must see this before they download.
- Only devices we tested are called supported.

## 30. WisOs on a portable SSD (founder, 30 December 2026)
**Need:** WOS-FR-007 to 012, and the founder's specification v1.0 for the SSD.

**Founder's choices:** the whole system is encrypted, not only the user's data. Shared storage is optional and off. Recovery lives on the SSD itself. The smallest SSD is 128 GB.

| Option for the setup program | For | Against |
|---|---|---|
| The installer as it is | Nothing to build | Lists internal disks, writes to the PC's boot list, sets its clock, searches its disks for other systems |
| An installer of our own | Full control | Years of work on copying, users and languages again |
| **The installer with our own disk step and starter step** | Small, and the rest is tested already | We own the step that erases a disk |

- Every brand and every kind of case works: USB, Thunderbolt and USB4 (founder: the SSD must be universal). Internal disks are never listed; in doubt a disk counts as internal.
- Just before erasing, the disk is checked again by its size and by the number Linux gave it when it was plugged in. Serial numbers are not used: cheap cases have none.
- One encrypted area (LUKS2) with two Btrfs parts, for system and home, that share the free space. Open: the starter (512 MB) and the kernels (2 GB).
- The starter lies where every UEFI PC looks, so no PC has to remember the SSD. Updates of the starter follow the same rule.
- The password is shown while typing and allows only plain letters: it is typed early at start, maybe on another keyboard.
- Only 64-bit PCs with UEFI.

**What could fail**
- *The PC is not trustworthy:* it can record the password. We cannot prevent that and must say so.
- *Somebody changes the open parts of a found SSD:* Secure Boot covers the starter and the kernel, not everything beside them. Known limit.
- *An undone update no longer fits the kernels, which lie outside the undo:* to be solved with recovery (step 3).

## 28. How an installed WisOs gets new versions of itself (30 December 2026)
**Need:** WOS-FR-030 and NFR-022. Today only Debian's updates arrive. Our own parts are loose files in the image, so a fix of ours needs a new installation.

| Option | For | Against |
|---|---|---|
| Install again from a new image | Nothing to build | Users lose time and may lose files; security fixes of ours never arrive |
| A program of ours that downloads and replaces files | Quick to write | Our own updater, with our own security holes; no clean removal |
| **Our parts as Debian packages, in a signed package source** | Debian's own tested way: signatures, versions, dependencies, removal, and `wis update` works at once | We must split our files into packages and guard one signing key |

**What could fail**
- *The signing key leaks:* someone could send harmful updates to every WisOs. See the key decision below.
- *An update breaks the PC:* the picture of the system is taken before every change already (decision 14), and updates only go out after the full build passes.
- *Users changed a settings file:* Debian asks or keeps theirs. Updates that run by themselves must always keep theirs.

**The signing key (founder, 30 December 2026):** a main key and a smaller working key.
- *Main key:* held by the founder in two places, locked with a long passphrase, never on GitHub. The passphrase is kept somewhere else.
- *Working key:* on GitHub, expires, and stamps the updates. Each release waits for the founder's approval.
- *If the working key is stolen:* the main key can stamp an update by itself. That update brings a new working key and withdraws the old one.
- *If the main key or its passphrase is lost:* no new working key can be made, and users must add a new key by hand.
- Until the first real users, only practice keys are used, made inside a test and thrown away. The image has no source of updates of ours yet.

**How it is built:** `wisos-system` holds our programs and settings, `wisos-themes` the large icons with a number of their own, and `wisos-source` the address and the public key. Files of the installer stay loose. Updates install by themselves, like Debian's security fixes, and keep settings the user changed.

**Where updates come from (founder, 30 December 2026):** a separate public project on GitHub, `WisOs-updates`, with finished packages only. The main project can then become private without cutting anyone off.

**Still open**
- An attacker on the network can hold back updates without being noticed: our lists have no end date, because each new stamp needs the founder.

## 27. Android sees all visible folders of the user (30 December 2026)
**Need (founder):** one storage for all systems. Replaces the single folder of decision 8.

| Option | For | Against |
|---|---|---|
| The whole home folder | Exactly one storage | Every Android app, also without asking, could read saved browser passwords and keys in hidden folders |
| **All visible folders** | The user sees all their files in both systems | Files that lie loose in the home folder are not shown; a new folder appears after a restart |
| One folder | Small | The user must move files around |

- bindfs, a finished Debian package, translates between Android's users and ours. It runs as the user, never as root.
- Hidden folders hold settings, not the user's own files, so nobody misses them.

**What could fail**
- *An Android app spies on Documents or deletes them:* it can. The setup message says so, and earlier versions (decision 20) bring deleted files back.
- *bindfs is slow with many files:* to be measured on a real PC.

## 26. When a Windows program cannot work, offer the WisOs version (30 December 2026)
**Need (founder):** the user should not be left with an error when WisOs has another way.

| Option | For | Against |
|---|---|---|
| Offer it before opening | Often the better program | Gets in the way of programs that work |
| **Offer it only after a failure, or when this PC cannot run Windows** | Never in the way | The user has waited for a failure first |
| Search the app store by name | No list to keep | Finds wrong or look-alike programs |

We keep our own list of 45 programs. The name inside the file is only compared with the list; it is never shown or run. Nothing is installed without a yes.

**What could fail**
- *A name fits by chance:* names are compared as whole words, and the user still has to say yes.
- *A program leaves the app store:* the user gets a plain message. The list was checked on 30 December 2026 and needs a check before each release.

## 25. The microphone in Windows programs (30 December 2026)
**Need:** calls and recordings in Windows programs.
**Choice:** always connected, as sound is. By FreeRDP's design it is opened only while a program in Windows records; whether the desktop then shows its microphone sign is still to be checked. Asking each time would mean closing and opening the connection to Windows.

## 24. Our own virtual PC for Windows is removed (30 December 2026)
**Need:** WinPodX with a small Windows passed with a real Windows, so two ways to run Windows are one too many.

| Option | For | Against |
|---|---|---|
| Keep both | A second way if WinPodX fails | Double the work and the faults; the old one never met a real Windows |
| **Remove ours** | One way, tested with a real Windows | We depend on WinPodX; its version is fixed |

**What changes for the user**
- Limits: 8 GB of memory (Windows gets 4), 40 GB of disk and 4 processor threads. The memory limit follows the founder's specification; only a PC with 16 GB was tested.
- The old code had a firewall between Windows and the home network. WinPodX has none, so Windows programs can use the network as other programs do. This follows decision 19; closing it off can be a choice later.

## 23. Whole windows for Microsoft Store programs (30 December 2026)
**Need:** Store programs showed only a small piece of their window. FreeRDP 3.34.1 ignores a second window size within one second, and these programs open tiny and then grow.

| Option | For | Against |
|---|---|---|
| Debian 13's own FreeRDP 3.15 | Nothing to build | Lacks a later repair for windows that change size |
| Wait for FreeRDP | No work | The repair is proposed (14784), not accepted; no date |
| **Debian's 3.34.1 with that one repair** | One small condition, easy to check | We build a package; the image takes some minutes longer |

**What could fail**
- *We miss security updates:* our version is only a little higher than Debian's, so Debian's next one replaces ours.
- *That next one lacks the repair:* cut-off windows would return. The Windows test measures window sizes; check it when Debian updates FreeRDP.
- *FreeRDP accepts the repair:* the build then stops and says that our copy can go.

## 22. The base stays Debian 13 (30 December 2026)
**Need:** the founder's `wis` document describes an Arch-based system with separate home folders. WisOs is built on Debian 13, and the founder decided on one shared storage the day before.

| Option | For | Against |
|---|---|---|
| **Stay on Debian 13** | Everything built and tested so far works on it; slow, tested updates; Arch programs come through `wis` anyway | Newest desktop features come later |
| Change to Arch | Newest software | Build, installer, boot tests, Android and Windows parts start again; updates break things more often |

The home folder stays shared (decision 19). The founder may overrule both.

## 21. One command, `wis install NAME` (30 December 2026)
**Need:** the user names a program and never has to know which Linux version it belongs to (founder).

| Option | For | Against |
|---|---|---|
| `wis apt install` | Known to Debian users | Names one system, which is what the user should not need to know |
| `wis app install` | Tidy groups | One more word each time |
| **`wis install`** | Shortest; same form as `apt install` | None. The two others work as well |

**Order when several places have it:** WisOs, the app store, Ubuntu, Fedora, Arch. The first fits best and needs the least space. `--from` chooses another.

**`wis` is not root.** It refuses to run with `sudo`, and calls `sudo` itself only when WisOs must change. Programs from other Linux versions need no password at all.

**What could fail**
- *Two different programs share a name:* the description and the source are shown before anything is installed.
- *A Linux version's server is down:* the others still answer, and the user is told who did not.
- *A command would replace one of WisOs's own:* never done; WisOs's own command stays.
- *Privacy:* the name searched for is sent to the servers of Ubuntu, Fedora, Arch and Flathub, and nothing else. Installing works only online.

## 20. Earlier versions of the home folder (29 December 2026)
**Approved by the founder. Built on 30 December 2026.** Changes to the plan while building:
- Bringing a file back moves today's file to the wastebasket, so going back can itself be undone.
- A folder is opened as it was, and never replaced as a whole.
- A program may ask for an extra picture, at most one every ten minutes. It cannot delete any.
- Old ones go sooner when less than a fifth of the disk is free. *Known weakness:* a harmful program could fill the disk to make them go.

| Option | For | Against |
|---|---|---|
| Git | Known, exact history | Made for code: slow and large with photos, videos and games |
| Timeshift, which we use for the system | Already there | Goes back as a whole; made for the system, not for single files |
| **Snapper on Btrfs** | Finished, in Debian 13, quick, keeps only changes | We write the right-click menu and the timing |

- Every hour if something changed (kept 24 hours), daily (7 days), weekly (4 weeks), and before a new Windows program is opened for the first time (7 days).
- Old ones go automatically, sooner when the disk gets full.
- The Windows disk and downloaded game files are left out: they change a lot and would fill the disk.
- Right-click, "Earlier versions": brings back one file and leaves the rest alone.

**What could fail**
- *It is taken for a backup:* it is on the same disk. The window must say so and point to KDE's backup tool.
- *A harmful program deletes the snapshots:* they must belong to root, so that programs of the user can read but not delete them.

## 19. One system, one storage (29 December 2026)
**Founder's decision:** WisOs joins all kinds of systems into one universal system. Programs from WisOs, Windows, Android and other Linux versions work on the same files. They are not walled off from each other.

| Option | For | Against |
|---|---|---|
| One shared folder for each system | A harmful program reaches little | The user must move files around; it feels like several systems |
| **The whole home folder for all** (founder) | Feels like one system | A harmful program from anywhere can read, change or delete all personal files |

- Proton: programs see all files, and their Documents, Downloads, Desktop, Music, Pictures and Videos are the user's own.
- Windows (WinPodX): sees the whole home folder as a network drive. Making its own Documents the same folder comes after its windows work.
- Other Linux versions: the whole home folder (decided earlier the same day).
- Android: still one folder. To be widened.
- Each program keeps its own *settings* apart, so that two programs cannot break each other. That is not a wall around files.
- Still true: no program from another system runs as root on the PC.
- For a program the user does not trust there is a separate, optional way to open it closed off (`windows-app try`).

**What could fail:** the small Windows has no antivirus, and now one harmful program can damage all files. Walls are not the answer here, so being able to go back is: automatic snapshots of the home folder. **Approved by the founder**, see decision 20.

## 18. The small Windows (29 December 2026)
The founder wants a small Windows like Tiny11, not a full one.

| Option | For | Against |
|---|---|---|
| Ready-made Tiny11 from archive.org | One click, about 8 GB installed | Changed by a stranger, from November 2025, and nothing says it may be shared |
| Tiny11's own scripts on the user's file | Known result | They have no licence, so we may not copy them. They need a Windows PC |
| Rebuild Microsoft's file on Linux | Small from the start | Removing apps from outside means editing Windows' internal lists by hand |
| **Trim right after installing, with Microsoft's own tools** (founder chose our own; the method is ours) | Simple, repeatable, keeps updates and WebView2 | The installing itself still needs about 15 GB for a while |

- Founder's choices: no antivirus. The Microsoft Store was out at first, then **kept**, because any program that needs no strong graphics card should be able to run.
- **Risk accepted:** nothing in Windows warns of harmful programs. At first Windows saw one shared folder only; decision 19 changed that.
- Windows Update stays on.
- No finished Windows is ever published, on Docker Hub or elsewhere. WisOs holds only the tools.

## 17. WinPodX replaces our own Windows mode (29 December 2026)
**Founder's decision:** use WinPodX as the base, not WinApps, and never show a full Windows desktop. This replaces decisions 12, 13, 15 and 16 where they differ.

Read at commit `c17842d` (0.13.0, MIT, last release 18 December 2026). It still runs a real Windows 11 in the background, as ours did; no Windows program can be shown this way without one. It adds much that we had not built: finding programs, icons, file types, repair, growing the disk, many languages.

| Order of work | For | Against |
|---|---|---|
| Remove our code first, then add WinPodX | Clean | Nothing to fall back on if it fails |
| **Prove Notepad first, then remove ours** | Matches the founder's brief | Two versions for a short time; ours stays switched off |

| Where to prove it | For | Against |
|---|---|---|
| The founder's PC | Real hardware | 14 GB free, too little |
| **GitHub's machines, with Microsoft's free 90-day test version** | Real Windows, repeatable, nothing for the founder to do | Not real hardware; about an hour |

**What WisOs must set differently from WinPodX's defaults**

| WinPodX's default | Why it does not fit | WisOs |
|---|---|---|
| Replaces a part of Windows' remote desktop (rdprrap), for 25 connections at once | Microsoft's licence limits this. An update can break it, and antivirus programs may flag it | Left out. The test checks whether programs can share one connection instead |
| Windows sees the whole home folder, including SSH keys | A harmful program could read or change everything | One chosen folder |
| Downloads Windows by itself | Decision 16: the user gets it from Microsoft | The user's own file (`--win-iso`) |
| Offers a ready-made Tiny11 | A changed Windows from an unknown maker | Not offered. See decision 18 |
| Never pauses (0 = off); pausing keeps the memory in use | Uses 6 GB all the time | Pause, later stop |
| Can hide that it is a virtual PC | Made to get past checks in other programs | Stays off |

## 16. The Windows mode window and how Windows is fetched (29 December 2026)
**Need:** one friendly window that sets Windows up, with no technical words (founder).

| Way to get Windows | For | Against |
|---|---|---|
| Download it in the background, posing as a browser | No clicks | Microsoft tries to block this, and it breaks when the page changes |
| **Open Microsoft's page, notice the finished file and go on** (founder) | Microsoft's normal way, lasts longer | The user chooses the language and clicks Download |

| Way to draw the window | Added to the ISO |
|---|---|
| Python with PySide6 | 15 MB download |
| Python with PyQt6 (GPL) | 3 MB download |
| **KDE's QML runner, with a small helper program** | 0.04 MB download |

**Kept clear on purpose:** the window says that Windows comes from Microsoft and needs a Windows 11 Pro licence, and the user accepts Microsoft's terms there. The virtual PC is not mentioned.

**What could go wrong, and the answer**
- *The wrong file is used:* only a large, finished Windows 11 file for normal PCs is taken by itself. The disc is checked again before anything is installed. The user can also choose a file.
- *Windows Setup hangs where nobody sees it:* "Details" shows a picture of what Windows shows.
- *The progress is not exact:* Windows gives no numbers, so it follows how much was written, and stays below 100% until Windows reports that it is ready.
- *Cancel is pressed by mistake:* it asks first, and never removes a Windows that is ready.

## 15. Giving memory back when Windows is unused (29 December 2026)
| Option | For | Against |
|---|---|---|
| Only pause it | Wakes at once | Keeps all its memory |
| Shut it down | Simple, frees everything | A full Windows start each time |
| **Pause, then save to disk** | Quick at first, then frees everything and continues where it was | Needs disk space, and an old saved state could damage Windows |

**Chosen:** pause after 2 minutes, save after 12, or earlier when less than 10% of memory is free. The user can change the times or switch it off.

**What could go wrong, and the answer**
- *An old state loaded onto a changed disk damages Windows.* The saved file is deleted before Windows runs again, so it can be used only once.
- *A half-written or damaged file.* Only a complete file gets the real name. If it cannot be loaded, Windows starts normally; no program was open.
- *A full disk.* It does not save with less than 12 GB free, and stays paused.
- *Unsaved work when the PC shuts down.* A question at that moment is unreliable. Windows is saved with its programs open, and continues at the next sign-in. If saving fails (no space, or more than 75 seconds), Windows is shut down normally, and unsaved work can be lost.
- *A different size.* A saved Windows loads only with the same memory and processors, so both are kept with it. New settings apply after a full shutdown.
- *The virtual disk is SATA, not NVMe,* because QEMU cannot save a virtual PC with NVMe. It may be slower; not measured yet.

## 14. Undo a bad update (29 December 2026)

| Option | For | Against |
|---|---|---|
| **Timeshift on Btrfs** | Finished, in Debian, has its own window; a snapshot is instant and small | New installations use Btrfs in place of ext4 |
| Timeshift with file copies on ext4 | No change of disk format | Slow, and needs many GB |
| Snapper | Works with Btrfs too | Made for experts; needs a different disk layout |

**Chosen: Timeshift on Btrfs**, as the tech stack already planned.

- A snapshot is made before programs are installed, updated or removed. The newest five are kept, and the user's own are never deleted.
- Personal files are never part of it, so going back does not lose documents.
- Large files that change all the time, such as a Windows disk, are slower on Btrfs. Windows mode must turn off copy-on-write for its folder.

What could go wrong:
- *WisOs does not start after an update:* the user starts the WisOs USB stick and goes back with Timeshift there. Choosing a snapshot in the start menu is not built.
- *A snapshot fails:* the update continues, because a security fix matters more.
- *It is not a backup:* a broken disk loses the snapshots too. Personal files are backed up with Kup, in Settings.

## 13. Windows programs: our own Windows mode, with every feature of Wild OS's (29 December 2026)

The founder wants all features of Wild OS's Windows mode, with nothing of the virtual PC showing, written by us.

| Option | For | Against |
|---|---|---|
| Use their packages | Fastest | Still changing every day; ties WisOs to their system; GPL-3.0 |
| **Study theirs, write our own** (founder) | Ours to shape, one style of code, no dependence on them | Slower; we find some of their problems again |

How:
- We write down what each feature does, then build from that list. No code is copied or translated, so ours is not bound to their licence.
- Finished, stable projects still do the heavy work: QEMU, FreeRDP, swtpm and KDE. FreeRDP must be 3.32 or newer (Debian backports has 3.34), because Wild OS found that 3.15 draws only the first picture of a window.
- The service that starts, pauses and stops Windows is written in Rust. The helper inside Windows is small and added only where Windows' own tools are not enough.
- Windows 11 allows one connection at a time, so all programs share one. Its first program is our helper, which has no window and starts the others.
- WisOs and the helper talk over a virtual serial line, with a few simple commands. It needs no extra driver in Windows. Names coming from Windows are not trusted: a Start menu entry holds a cleaned name and a number, never a command from Windows.
- Windows sees Documents and Downloads only, unless the user lists other folders. A harmful Windows program can change every file in a shared folder.
- The user downloads Windows from Microsoft's website. We do not imitate a browser to get around Microsoft's block.

## 12. Windows VM, step 1 (29 December 2026)
**Need:** run Windows programs with the user's own licence (WOS-FR-027).

| Option | For | Against |
|---|---|---|
| libvirt, as in the tech stack | Many tools use it | A service with high rights, and more to set up |
| Quickemu (MIT) | Mature | Also downloads Windows and other systems, which we do not want |
| **QEMU, started by our own small command** | Runs with the user's own rights; about 150 lines | We maintain the options ourselves |

**Choices:** the user brings Microsoft's installer file and a licence; WisOs downloads no Windows. The parts are installed from Debian when needed, so the ISO does not grow. Windows gets at most half of the memory. Showing single Windows programs as normal windows is step 2.

**What could fail**
- *Opening it twice damages the disk:* a lock allows one at a time.
- *A setup overwrites an existing Windows:* refused; removing it is a separate step with a question.
- *A virus in Windows reaches other PCs at home:* the virtual PC runs in its own group, and a firewall lets that group reach the internet only. IPv6 is off for it, because home devices can have public IPv6 addresses. If the firewall is off, Windows does not start.
- *Installing asks too many questions:* a small second disc answers them. The user accepts Microsoft's licence in WisOs first and enters their own key later in Windows. Microsoft's published key on the disc only selects the Pro edition and does not activate it.
- *The password on that disc leaks:* it is random, readable by the user only, and the disc is deleted at the next start after Windows reports that it is installed. The password itself stays in a private file, because the user needs it.
- *Windows does not accept the virtual PC:* unknown until tried with a real installer.

## 11. Batch 1: snap layouts, first-start choices, installer features (29 December 2026)
| Snap layouts | For | Against |
|---|---|---|
| Adapt the Wild OS window effect | Complete, also suggests windows for the other places | 14 files tied to its own design; we would have to maintain them |
| **A small one of our own** | About 170 lines that use only KDE's own parts | No suggestions for the other places, and nothing appears when hovering the maximize button |

**Choices**
- **First start:** only screen size and privacy, because the installer already asks for user, language and keyboard. A new size goes back by itself after 20 seconds without an answer, so nobody is stuck with an unreadable screen.
- **Installer:** the hardware check writes the page when the live system starts. Nothing is downloaded while installing, so that keeps working offline. The check looks at the largest disk; Android's own setup checks again for the real one.

## 10. One full build for several features (29 December 2026)
**Need:** the founder finds the builds too slow. Each feature cost two full builds, one on its branch and one on `main`, of about 25 minutes each.

| Option | For | Against |
|---|---|---|
| One build per feature | A failure points to one feature | Two builds for every feature |
| **Batches of about three, each feature checked first with the quick test** | About a third of the full builds | A failure must be traced to a feature |
| One very large batch | Fewest builds | Hard to find what broke, and long waits before the founder can try anything |

**Choices:** each feature stays a separate commit, so one that fails can be taken out. Risky work, such as updates with undo and disk encryption, still gets its own build.

## 9. Small everyday features (29 December 2026)
**Need:** the founder asked for small, easy features while the large builds run.

| Option | For | Against |
|---|---|---|
| Write our own tools | Our own look | More code to maintain for solved problems |
| **Debian and KDE packages, with one tiny helper** | Maintained by others, small, offline | Mixed look until the design work |

**Choices**
- *Updates:* only security fixes install by themselves. Larger updates stay the user's choice until an update can be undone.
- *Printing:* `cups-browsed` is locked, because it accepts offers from the whole network and had serious holes in 2024. Some old network printers must be added by hand.
- *Apps:* no office suite or other optional apps in the ISO. Users install them online (founder).
- *Phone screen:* taken out again. scrcpy is in Debian's "contrib" section, because it needs a part from outside Debian. That part needs its own review.

**What could fail**
- *An automatic fix breaks something:* rare for security fixes, but there is no undo yet. Snapshots are on the board.
- *Someone has no internet to install apps:* the ISO still has files, documents, pictures, text and a browser.

## 8. Sharing a folder and the clipboard with Android (29 December 2026)
**Both are built and being tested.**
**Need:** move files between WisOs and Android apps, and copy and paste between them, with the user in control (WOS-FR-015, 016).

| Option for files | For | Against |
|---|---|---|
| Share the whole home folder | Nothing to explain | Every Android app with file access could read everything |
| **Share one folder made for this** | Small, clear limit | The user must move files into it |
| Copy files through a window | No shared folder at all | Slow, and makes two copies |

**Choices:** one shared folder and nothing else from the home folder. The clipboard uses the part Waydroid already has, with an on/off switch, and stays **off** at first, because passwords are often copied.

**What could fail**
- *Android and WisOs use different file owners:* files made on one side could be read-only on the other. The test must write from both sides.
- *A program swaps the folder for a link to private files:* the shared folder's location must belong to the system, not the user.
- *Android keeps an old copy of a file the PC has changed:* seen in a test. Android's storage layer never looks again at a file's size. The folder is therefore connected directly, past that layer. **The cost:** Android's storage permission does not guard this folder, so every Android app can read and change what is in it. The user must be told this.
- *Android's storage is not ready yet, or restarts:* seen in a test, on a slower start. A small helper inside Android waits, connects the folder and keeps checking every 15 seconds. Until it is connected, Android apps see an empty folder that they cannot write to.
- *A copied password reaches an Android app:* off by default, and the switch must say so.

**How the clipboard connects (29 December 2026).** Waydroid needs a helper module called `pyclip`, which Debian does not have.

| Option | For | Against |
|---|---|---|
| Add `pyclip` from the internet | Made for this | A package from outside Debian to keep safe and updated |
| Our own helper with `wl-clipboard` | Works on other desktops | One more package, and we must skip passwords ourselves |
| **Our own helper that asks Klipper, KDE's clipboard program** | No new package; Klipper leaves out what password managers mark as secret | Works only on KDE |

The helper looks at the user's switch on every use, so turning it off works at once. **Still a risk:** a password copied by hand, or from a program that does not mark it, looks like any other text. The switch says so.

## 7. How Android gets onto the PC (29 December 2026)
**Need:** Android apps (WOS-FR-017 to 020), only on PCs that can run them.

| Option | For | Against |
|---|---|---|
| Put it in the ISO, switched off | Works offline from the start | We would have to offer the matching source code (GPL-3.0); ISO grows by about 0.8 GB |
| **Offer the official download on first login (founder)** | Waydroid gives out the files, not us; small ISO; the user chooses | Needs the internet once, about 1 GB |
| Use Waydroid's own updater for the download | Newest version by itself | Its server cannot be reached from the founder's connection; versions we have not tested |

**Choices:** we first built option 1; the founder replaced it with option 2 the same day.
- An installed WisOs asks once, after the first login. "Android apps" in the Start menu asks again whenever the user wants.
- The files are Waydroid's official ones from SourceForge, at exact versions we tested, checked by SHA-256.
- A stopped download continues later. People without internet can use files from a USB stick.
- After setup, Android runs without internet. No Google apps. The service stays locked until the hardware check passes.

**What could fail**
- *A slow connection:* about 1 GB took too long in our own test, so the download continues after a break and is never required.
- *SourceForge removes a file:* the pipeline downloads the same files on every build, so we would notice.
- *Android security fixes:* the versions are fixed, so each WisOs version must bring a newer list.
- *Apps that need Google services, or only support ARM phones:* expect many of them not to work.
- *Some graphics cards:* Android may be slow or fail. Needs tests on real PCs.

## 6. The island (29 December 2026)
**Need:** the founder wants a "dynamic island", then working features before more design.

| Option | For | Against |
|---|---|---|
| Install a finished one | Many features | 4,000 to 39,000 lines; most go online for weather or lyrics, or run shell commands |
| **Write a small widget from KDE's own parts** | About 250 lines, offline, no commands | Fewer features at first |

**Choices:** music and copy progress only, because KDE already shows notifications. In Dock it sits in the middle of the menu bar; in the other styles it floats at the top middle of the screen and hides when idle (founder: top centre everywhere). It stays above windows, so it can cover the middle of a maximised window's title, but not a full-screen video. We call it "the island", because "Dynamic Island" is Apple's name.

**What could fail**
- *A KDE update breaks it:* the boot test looks for errors in every style.
- *It is used to approve AI actions later:* it may show them, but only the policy service decides.

## 5. Copy every layer of the familiar desktops (29 December 2026)
**Postponed by the founder the same day:** working features come first.
**Need:** the founder wants menus, icon positions, fonts and Settings to feel like Windows and macOS too, not only the main screen.

| Option | For | Against |
|---|---|---|
| Install one complete look-alike pack | Fastest; everything matches | The ones found are new, with few users, and run commands with full user access |
| **Pick a part per layer, reviewed and fixed to one commit** | Small, testable, replaceable | More work to make parts match |
| Write every part ourselves | Full control | Slowest |

**First candidates, code size checked but not run yet:** Tiled Menu (Classic; its internet features must be removed), a small menu of our own (Centred; OnzeMenu is from 2023 and lists no Plasma 6 version), AppBay (Dock app grid; runs no commands and uses no network), Control Station (quick settings).

**What could fail**
- *A widget breaks after a KDE update or stops the panel loading:* fixed commits, a boot test that opens each menu, and KDE's own menu as fallback.
- *A widget goes online or runs commands:* read the code and remove that part before it ships.
- *KDE's Settings app cannot be rearranged:* add our own front page with familiar categories that opens KDE's pages.

## 4. How close the look-alikes go (29 December 2026)
**Need:** the pitch says unfamiliar screens stop people leaving Windows 10, so a close likeness is the point (founder).

| Option | For | Against |
|---|---|---|
| Only generic icons | No legal question | Loses the familiarity we are selling |
| **Close look-alikes, without real company logos** | Feels known at once | Each icon set must be checked by eye |
| Everything, logos included | Closest | A redrawn Apple or Windows logo is still their trademark |

**What could fail**
- *A logo hides under an everyday name:* it did. The computer icon had Apple's logo. All icon folders except the small action and status icons were checked by eye; the build stops if known ones return.
- *The likeness itself is challenged:* copying a general style is common, but ask a lawyer before selling hardware with it.

## 3. Publishing to Docker Hub (29 December 2026)
**Need:** the founder wants each `main` build on Docker Hub as `chidaluwisdomorima/wisos`.

| Option | For | Against |
|---|---|---|
| **Pack the tested ISO in an empty image** | Exactly the file we tested; simple | Cannot be started with `docker run` |
| Turn the system files into a container | `docker run` gives a shell | No desktop, boot or installer, and a second product to test |
| Attach the ISO to GitHub Releases | Normal place for an ISO | Limited to 2 GB per file; ours is 2.3 GB |

**What could fail**
- *An untested build goes public:* the step needs every boot and install test to pass, on `main` only.
- *The token leaks:* it is stored as a GitHub secret, sent only to the login step, and can be revoked alone.
- *People expect a container:* the download steps must say it carries an ISO.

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
