# Activity log

What the coding agent did, what it found and what went wrong. Newest first. Times are UTC.
`CHANGELOG.md` lists features; this file shows the work behind them, so the founder can check we are on track.

## 29 December 2026
| Time | Activity | Result |
|---|---|---|
| 07:58 UTC (30 Dec) | Steam test 52706104394: `wis install steam` installed it (3 GB with its parts) | NOT PASSED: it waited at a warning about missing rules for game controllers. `steam-devices` (Debian main) added to the image; the test closes the warning. Pushed again |
| 07:48 UTC (30 Dec) | **DistroBridge and `wis` passed completely** (52705506003): saved settings survive a restart, the message channel offers nothing of the session, a WistOS package and an app store program install through `wis` | Next: Steam through `wis install steam`, on `try/steam` |
| 08:55 (30 Dec) | Found while reading: only the test let a second Windows program join the first; the Start menu did not. Now built into WinPodX as we ship it. Also built: a program that fails in Proton can move to the real Windows, and the choice is remembered; Microsoft 365 goes straight to Windows | Unit tests pass; not yet tried with a real Windows (waits for the running test) |
| 08:45 (30 Dec) | Test 52704870332: `wis install clocks` got Clocks from the app store and it opened (picture checked); a WistOS package installed and ran | NOT PASSED: the message channel's settings file missed a line and blocked replies (both fixed, tried on this PC in a scratch folder: a setting is saved); `wis remove -y` still asked a question (fixed). Pushed again |
| 07:39 (30 Dec) | Founder: every part must pass before an image is built, except what only the founder can test. Each other Linux version now has its own message channel, separate from the session, so programs can save settings. Real tests added for a WistOS package and an app store program through `wis` | Pushed to `try/distros` |
| 07:28 (30 Dec) | **`wis` passed** with real servers (52702950622): found Yazi only in Arch, added Arch, installed it in 5 seconds, its command worked, update and remove worked. DistroBridge passed again, now with Fedora 45 | Found in the logs: some programs from other Linux versions cannot save their settings, because they get no message channel. To be fixed with a filtered one (`xdg-dbus-proxy`) |
| 07:26 (30 Dec) | Founder: one command `wis` for all programs, without naming a Linux version. Built `wis install, remove, search, open, list, update, doctor`; commands of installed programs now work on the WistOS command line; DistroBridge moved from Fedora 43 (no longer supported) to 45 | 12 unit tests pass; searches answer in about 3 seconds; real test pushed to `try/distros` |
| 07:26 (30 Dec) | Windows run 7 (52695415343) never started: the download from Microsoft failed | Started again |
| 06:32 (30 Dec) | **DistroBridge passed** (52688873357) and **Proton passed** online and offline (52688655695), including opening 7-Zip from its Start menu entry | |
| 06:32 (30 Dec) | Real Windows, run 6 (52684051198): programs open in their own windows; a second joins the first; Windows reads and writes the user's Documents; 7-Zip works after trimming; pause, wake and shutdown work. Used space inside Windows 16.1 to 12.4 GB | NOT PASSED: my trimming had removed Notepad (now kept). Seen in the picture: the Store's window opens but shows an error page, so its "yes" was wrong; the test now needs real content. Defender is still on: Windows protects it from being switched off |
| 05:40 (30 Dec) | DistroBridge, first version (`distrobridge`): create, install, Start menu entries, open, hide, remove, rebuild, doctor. Real test 52687695652: one editor from Debian, Ubuntu, Fedora and Arch opened from the Start menu on the user's own files; 38 to 67 seconds each with download; picture checked | Run counts as NOT PASSED: two checks in the test were wrong (number of pictures; a folder of Debian's own). Corrected and pushed again |
| 05:40 (30 Dec) | Proton test 52686367030: everything passed except the new Start menu check | The entries were there; the test expected one and had made three itself. Now it also opens 7-Zip from its entry. Pushed again |
| 05:23 (30 Dec) | Founder: work on the other parts while a test runs. Built for Proton: double-click on `.exe` and `.msi`, Start menu entries with pictures, and umu in the image as one 0.4 MB file (GPL-3.0, unchanged), without 32-bit packages | Unit tests pass; real test pushed to `try/proton` |
| 05:15 (30 Dec) | Real Windows test, run 5 (52619501614): **the first real Windows program (Character Map) opened in its own window**, picture checked | The run itself counts as NOT PASSED: the tool that looks for windows (`wmctrl`) crashed and the test then hung until its time limit. Cause of the missing windows confirmed by Windows' own log: the hidden screen held the only sign-in. Now freed before a program opens. Seen in the picture: the window is cut off a little on the right |
| 22:01 | Proton test, run 6 (52622114422): **PASSED**, with and without a network. A Windows program read a letter in the user's Documents and wrote a new one there | One storage works for Proton. Not in the image yet: double-click, Start menu entries and the router are still to be built |
| 22:00 | Founder approved automatic earlier versions of the home folder (Snapper on Btrfs, not Git) | On the board, not built. Comes after WinPodX and Proton |
| 21:55 | **Founder: WistOS is one system with one storage; do not restrict the systems.** Windows and Proton programs now get the whole home folder. Closing off stays as an extra choice | Pushed for a real test: a Windows program must read and write the user's Documents. Android still has one folder |
| 21:50 | Multi-distro test (52620647888): **PASSED**, picture checked. Debian 13, Ubuntu 24.04, Fedora 43 and Arch at once, no special rights, shared home folder, own package tool, one window each | 31 to 39 seconds each with download; stop and start 1.2 seconds. Only the base is proven; DistroBridge itself is not built |
| 21:50 | Proton test, run 4 (52620745654): programs install and open closed off | NOT PASSED only because the privacy check could not see its answer. Check rewritten, run 5 started |
| 21:47 | Founder's WinPodX specification saved and compared with WinPodX. Started a test that the image is ready for Debian, Ubuntu, Fedora and Arch programs at once (`try/distros`) | Memory per program is not possible (one shared Windows); backup is missing in WinPodX |
| 21:47 | Proton test, run 3: opening `.exe` closed off from the user's files | **NOT PASSED:** nothing started, because the runtime could not write its lock file. One check also said "cannot read" although nothing had run. Both fixed, run 4 started |
| 21:41 | Proton test, run 2 (52619277002): **PASSED**, pictures checked. Notepad++ and 7-Zip (64 and 32-bit) install, open, close and open again, also without a network. First window after 16 seconds, later 3 to 4 | Costs 1.6 GB for Proton, 703 MB for its runtime and about 300 MB for each program. **A Windows program can read the user's files**, so programs must be closed off |
| 21:39 | Real Windows test, run 4 (52610260058): installing, trimming, Visual C++, 7-Zip setup, restart, pause and shutdown worked | **NOT PASSED: no program opened a window.** Each connection ended after 33 seconds. Likely cause: WinPodX asks for several sign-ins, which needs rdprrap (left out). Now one shared sign-in; run 5 pushed to `try/winpodx` |
| 21:39 | Proton test, run 1: stopped at unpacking, because the folder has `-x86_64` in its name | Fixed, run 2 started. Image check (`image_parts.sh`): run 1 found two faults in the check itself, run 2 passed |
| 21:35 | Checked the founder's WinPodX brief against what is built. Added a check of all image parts in a clean Debian 13 (`tests/winpodx/image_parts.sh`) | **Bug found and fixed:** the image would have got FreeRDP 3.15 from Debian 13 instead of the tested 3.34.1 from backports |
| 21:32 | Founder accepted the Proton review: reuse most of it, before DistroBridge. Pushed `try/proton`: umu 1.4.4, GE-Proton 11-20, 7-Zip (64 and 32-bit) and Notepad++ on a clean Debian 13, then again without a network | Running. umu is GPL-3.0 and used unchanged as its own package |
| 21:25 | Founder's specification for Proton (Windows games without Windows) saved and reviewed. Looked up licence and activity of Steam, umu, GE-Proton, Heroic, Lutris, Bottles and others | **Nothing copied, nothing built yet.** Starts after WinPodX passes. Wine-GE is archived, so not used |
| 21:15 | Founder's specification for DistroBridge (programs from other Linux versions) saved and reviewed. Read Distrobox 1.8.1.2 (GPL-3.0) | **Nothing copied, nothing built yet.** Starts after WinPodX passes. Distrobox gives its containers full access to the PC, which the specification forbids |
| 20:42 | Founder: a small Windows that we make from the user's own Microsoft file, not the ready-made Tiny11. No Store, no antivirus. Microsoft 365, small tools and business programs first. WinPodX goes into the WistOS image | Trimming script written, first test started. A finished Windows file never goes on Docker Hub: only Microsoft may share it |
| 20:30 | Third WinPodX test: Windows accepted Notepad's connection but **showed no window**, and closed the session after 33 seconds | Notepad is a Store program, which WinPodX opens through a script that ends at once. The next test tries ordinary programs, then Notepad again |
| 19:51 | Second WinPodX test: a real Windows 11 installed by itself on Debian 13 in under 15 minutes, 14 GB on disk, 51 programs in the Start menu, with no changed Windows system files. Then it **stopped before opening Notepad** | A fault in my test: a Windows command reports an error when it worked. Fixed |
| 19:22 | First WinPodX test **failed** before Windows started: my container file had a name Docker does not look for | Fixed. Cheap steps now run before the 7 GB download |
| 19:12 | Founder: use WinPodX instead of our own Windows code. Read it (commit `c17842d`, MIT) and wrote a test that opens Notepad with a real Windows on GitHub | **Nothing copied yet.** Decision 17 lists the defaults that WistOS must change |
| 19:03 | Founder asked for Graphify, to use fewer tokens. Installed version 0.9.137 (Apache-2.0) for this project only | A map of the code, made on this PC. Not part of WistOS and not pushed |
| 17:35 | Windows mode window written, and clicked through with KDE's parts in a container | Every button sent the right order. Found and fixed: the last page was broken when "Details" was open. Not tested with a real Windows, or on the WistOS desktop |
| 16:55 | `main` with Windows mode, step 3 (PR #10) passed everything | On Docker Hub as `latest` and `0.1.0-dev-d99df4e`, 2.58 GB |
| 16:23 | Windows mode, step 3 merged into `main` as PR #10, after its full build passed and its pictures were checked | Still switched off. Not tested with a real Windows |
| 15:34 | `main` with Windows mode up to pausing (PR #9) passed everything | On Docker Hub as `latest` and `0.1.0-dev-5699aea`, 2.58 GB |
| 14:10 | Windows mode, step 3 finished except repair: "opening" window, settings, and open programs kept when signing out | Found while reading it again and fixed: a saved Windows only loads with the same memory and processor size, so the size is now kept with it; and a shutdown could have been paused half way |
| 14:06 | The helper passed on a real Windows machine at GitHub | It lists programs and refuses files WistOS does not share. The program windows themselves are not tested yet |
| 14:03 | Windows mode, step 3: pause after 2 minutes without a program, save to disk 10 minutes later or when memory is short | Tested with a tiny real virtual PC: pause, save, continue, a damaged saved file, signing out. Two faults found and fixed: a stopped virtual PC was noticed late, and the helper's first message could get lost, so it now repeats it |
| 14:02 | `main` with the standard tools and undo passed everything | On Docker Hub as `latest` and `0.1.0-dev-810a16a`, 2.58 GB |
| 13:35 | Standard tools and undo passed their full builds. Pictures checked | Merged into `main` as PR #8. After going back and restarting, the change was gone and the personal file was still there, under BIOS and UEFI |
| 13:18 | Windows mode, step 2: a hidden Windows, one shared connection, a helper inside Windows and Start menu entries | Our own code: a Rust service without outside libraries, and two small PowerShell scripts. Tested with a stand-in Windows only. The end-to-end test found that a successful action was reported as a failure; fixed |
| 13:06 | Undo for updates written with Timeshift and Btrfs, on its own branch | The install test now changes the system, goes back and starts again to check |
| 13:06 | Compared WistOS with the standard tools of a desktop system | Most were already there through KDE. Added the missing ones: logs, disk use, VPN, scanner, printer drivers, colours, app permissions, screen rotation, calculator |
| 12:55 | Founder: study Wild OS and write our own, do not connect their code | Their packages are out. Making a full list of what theirs does, to rebuild from |
| 12:55 | Founder wants all of Wild OS's Windows features, with the virtual PC hidden | Wrote a recipe to reuse their packages, then took it out on the founder's decision |
| 12:30 | Windows VM: Windows installs by itself from the user's own installer file | Read how Wild OS (GPL-3.0) does it and wrote our own; no code copied. Tested with a stand-in disc and a real virtual PC, not yet with a real Windows installer |
| 12:25 | Batch 1 passed its full build: start-up, installation (BIOS and UEFI) and Android. Pictures checked | Merged into `main` as PR #7. The live desktop's log during installation showed snap layouts failing: my test never delivered the click there, because it read another log. Fixed on batch 2 |
| 12:25 | Windows firewall rules tested with real connections in a container | Windows' group reaches the internet and name lookup, but not this PC or the home network. Other programs are not affected |
| 12:22 | Windows VM: a firewall keeps it away from this PC and the home network, and Windows does not start without it | Written ourselves; the idea is also in Wild OS. The start checks pass. The rules themselves still need their test with real connections, because the connection was too slow to fetch the tools |
| 11:22 | Founder asked how Wild OS runs Windows. Cloned its Windows parts (commit `972562b`, GPL-3.0) to a local folder that is never pushed, and read them | **No code copied.** One idea used: no virtualization inside Windows, for speed |
| 11:14 | First version of the Windows VM written and started on this PC with Secure Boot firmware and an empty disc | Not tried with a real Windows installer or the security chip, and hidden in the menu until then. **Nothing copied** from other projects |
| 11:50 | Snap layouts: a real click moved the window to the left half, on three machines | Batch 1's full build started |
| 11:42 | The new click test failed on three machines: snap layouts never appeared, although the first check had passed | Qt holds back a window inside another element until that has a window. Confirmed in Qt's source; the picker is now the outermost element |
| 11:36 | Batch 1, quick test on three machines: everything passed except the installer page, which needs a whole new ISO | The snap layouts check only proved that it opens. The test now takes its picture and clicks a place with a mouse |
| 11:27 | The version with the shared folder and copy and paste passed every test and its pictures were checked | Merged into `main` |
| 11:08 | Founder asked for the macOS VM from the blueprint. Read the blueprint and checked Linux Subsystem for macOS and Darling again | **Not built; nothing copied.** The VM stays locked until there is a signed agreement with Apple. Darling, which needs no macOS, was suggested instead |
| 11:04 | Batch 1 written on this PC: snap layouts, first-start choices, installer page from the hardware check | Local tests pass. Nothing pushed until the running build is green (founder). This PC has no KDE, so the windows are untested |
| 10:57 | Shared folder fix, on three machines: two passed everything, one with a slow start. The third could not open the test app | Android lost the request to open the app, probably because it was still starting. **Open fault**, also in the version on Docker Hub: a second click should open the app. The test now reports each lost request |
| 10:50 | Full build with the shared folder and copy and paste failed one test: the folder was empty in Android | A timing fault that three earlier runs did not show. The folder was connected before Android's storage was ready. A small helper now waits, connects it, and reconnects it if it is lost. Quick tests now run on three machines at once |
| 10:43 | Founder: builds take too long, so build in batches | About three features share one full build, after a quick test of each |
| 10:29 | The version with Android passed every test and reached Docker Hub | `latest` and `0.1.0-dev-7b54f56`, 2.55 GB |
| 10:21 | Quick test of copy and paste with Android passed: nothing passes while it is off, both directions work when on, and turning it off works at once | Tested through the calls Android's clipboard uses, not by hand in an app. Skipping passwords is not tested. Full build started |
| 10:11 | The shared folder's full build stopped at the script checker | GitHub has an older version than the local one. The local check now uses the same version |
| 10:08 | Quick test of the shared folder passed: both sides see each other's changes, also from inside a running app, and a private file in Documents was not found anywhere in Android | Full build started |
| 10:04 | Shared folder: Android did not see a line the PC added to a file Android had made. An older version of the check had missed this | Android remembers file sizes forever. Read its source, then connected the folder directly, as Android does for `Android/data`. Being tested |
| 10:01 | Android and the small features passed every test and their pictures were checked | Merged into `main` |
| 09:33 | Quick Android test passed: start (64 s), install, list, open and remove, with no network | 5.7 GB memory in use in the live preview, which also keeps Android's 2.4 GB of files in memory. An installed PC still needs measuring |
| 09:27 | Island passed every test and its pictures were checked | Merged into `main` |
| 09:25 | Android from the download version: started offline in 70 s, installed, listed and opened an outside app in its own window. Removing failed again | Waydroid's removal does nothing on Android 13. Now opens Android's own confirm window. Added a quick test that reuses a finished ISO |
| 09:05 | Island build failed its new keyboard check in all six runs | The island was fine in the pictures; the check called the wrong command. Reproduced and fixed in a two-minute job instead of a full build |
| 08:49 | The new package check failed: scrcpy is not where the register said | Found in "contrib". Took it out and corrected the register |
| 08:49 | Founder: no office suite; apps can be installed online | Also took out the calculator, media player, scanning, disk space and partition apps |
| 08:44 | Founder: add small, easy features before the builds finish | Several added from the requirements list, with new boot checks and a package check |
| 08:45 | Island build passed, but its picture showed the file window losing the keyboard | KDE's pop-up window type always takes it. Changed the type and added a test; not merged until that passes |
| 08:46 | First Android test: it started offline after 87 s and installed an app; removing the app failed | The test used a built-in app, which Android cannot fully remove. Now uses a small outside app |
| 08:40 | Founder: offer the official Android files as a download on first boot, by choice | Rebuilt it that way. Waydroid's own server times out from the founder's connection, so the same files come from SourceForge |
| 08:32 | Read the licences behind the Android files | GPL-3.0 or a paid licence, not only Apache-2.0 as first noted. We must offer the source code before publishing |
| 08:30 | Founder asked if the records and project document are being followed; checked them | Missing from the register: both icon sets and the Android files. Added. Two changelog lines were out of date. Fixed |
| 08:20 | Android: checked the kernel, package and image sizes on GitHub, then built it | Debian's kernel supports it. Images: 1,037 MB to download, 801 MB packed, 2,390 MB on disk |
| 08:16 | Founder: the island belongs at the top centre | The first version sat in the taskbar. Rebuilt as a small floating window |
| 08:12 | Founder cancelled the ISO download | Follows progress through pictures instead |
| 07:35 | Founder asked for a "dynamic island", then features before more design | Wrote a small island of our own. Read four others (Alnyz, atoll, Arvin385, teodorgross); **nothing copied** |
| 07:20 | Closer look-alike build passed every test, screenshots checked | Merged into `main`. First Docker Hub upload follows if `main` passes too |
| 07:00 | Founder: likeness must cover menus, positions, fonts and Settings too | Planned in four steps, menus first. Compared nine projects; **nothing copied yet** |
| 06:50 | Checked the Dock and Side screenshots before merging | Found an App Store-like logo on the Templates folder and window buttons on the wrong side. Fixed both, then checked the icon sets by eye and removed more hidden logos |
| 06:48 | Founder: a close likeness is the goal, see the pitch | Brought back WhiteSur's Mac-style app icons, without real company logos |
| 06:45 | Look-alike build passed everything, including offline installs under BIOS and UEFI | First full pass of the installer |
| 06:35 | Founder asked for `main` to be pushed to Docker Hub | Added a publish step that runs after all tests. Waiting for the access token |
| 05:46 | Install tests **failed** for the four-style and look-alike builds, under BIOS and UEFI | A fault in the test, not the image: its stand-in for the disk page had the wrong name, so the installer refused to start. Renamed it. A startup error now ends the test at once instead of after 14 minutes |
| 05:31 | Look-alike build passed BIOS and UEFI boot tests | Icons look right in Classic and Centred. The window buttons were not visible: the test window closed before the picture was taken. Fixed, and an open window is now a required check |
| 05:15 | Founder gave a decision process | Installed as the `senior-architect` skill. Choices now go in `DECISIONS.md` |
| 05:14 | Four-style build passed BIOS and UEFI boot tests | Classic and Centred screenshots checked. Install tests still running |
| 05:00 | Founder asked for icons and screens exactly like Windows and macOS | Checked Wild OS: it uses the free Fluent icon set and its own logo, not Microsoft's files. We will do the same |
| 04:58 | First desktop style passed BIOS and UEFI tests | Checked the screenshot and merged it into `main` |
| 04:50 | Founder asked for every desktop style together, chosen while installing | Added Dock and Side styles, a style page in the installer, and tests that try all four |
| 04:47 | Installer build **failed** | The build machine lacked `apt-utils`. Also split the BIOS and UEFI boot loader lists, which would have failed next |
| 04:46 | Pushed the Centred layout and a style switcher | Quick checks passed; full test replaced by the newer push |
| 04:42 | Read Wild OS's snap-layouts code (commit `972562b`) | Worth adapting. **Nothing copied yet** |
| 04:35 | Pushed the offline installer and an automatic install test | Failed, see 04:47 |
| 04:32 | Found that installing without internet could not work | Boot loader packages were missing from the ISO |
| 04:31 | Pushed the first desktop style, changelog and weekly build | Full test running |
| 04:28 | Read Wild OS's layout, theme settings and package list (commit `972562b`) | Decided not to reuse its taskbar: too many linked parts. **Nothing copied** |
| 04:28 | Found the image showed the wrong version in the first boot log | Fixed, with a test |
| 04:23 | Founder merged pull request 1 into `main` | Pipeline, README and tech stack are on `main` |
| 04:22 | First ISO passed BIOS and UEFI boot tests | 2.3 GB, built in 12 minutes |
| 04:06 | Pushed the build pipeline | First full build started |

## Code taken from other projects
| Project | What | Licence | Status |
|---|---|---|---|
| Wild OS | Nothing so far. Snap layouts planned | GPL-3.0-or-later | Read online only |
| Fluent icons, Fluent KDE | Folder, file and app icons; window buttons | GPL-3.0 | Fetched while building, commits in `os/themes.sh` |
| WhiteSur icons, WhiteSur KDE | Folder and file icons; window buttons; panel theme; app icons without company logos | GPL-3.0 | Same |

Debian, KDE Plasma and Calamares are installed as normal Debian packages, not copied.
