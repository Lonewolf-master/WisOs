# Activity log

What the coding agent did, what it found and what went wrong. Newest first. Times are UTC.
`CHANGELOG.md` lists features; this file shows the work behind them, so the founder can check we are on track.

## 29 December 2026
| Time | Activity | Result |
|---|---|---|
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

Debian, KDE Plasma and Calamares are installed as normal Debian packages, not copied.
