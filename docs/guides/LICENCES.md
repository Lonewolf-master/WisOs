# Whose work WisOs is made of

WisOs joins finished open-source projects. Each keeps its own licence and authors. The licence of every Debian package is on the PC in `/usr/share/doc/PACKAGE/copyright`, and its source is at https://sources.debian.org

## Added on top of Debian
| Project | Version | Licence | Changed by us | Updates |
|---|---|---|---|---|
| [WinPodX](https://github.com/kernalix7/winpodx) | 0.13.0, `c17842d4` | MIT | Yes: no full Windows desktop, no replaced Windows files | By hand, with each WisOs version |
| [FreeRDP](https://github.com/FreeRDP/FreeRDP) | 3.34.1 from Debian backports | Apache-2.0 | Yes: one repair from the project itself | Until Debian has the repair |
| [umu-launcher](https://github.com/Open-Wine-Components/umu-launcher) | 1.4.4 | GPL-3.0 | No | By hand |
| Icon themes and window frames by [vinceliuice](https://github.com/vinceliuice) | Fixed commits in `components/desktop/themes.sh` | GPL-3.0 | Yes: files with company logos removed | By hand |

Wistoria, the browser, is Debian's [Chromium](https://www.chromium.org) (BSD and other licences) with our name, logo and start page. Its inside is not changed.

## Fetched later, only when the user asks
| What | From | Terms |
|---|---|---|
| Android (LineageOS, by Waydroid) | Waydroid's server, checked | Open source |
| Proton (GE-Proton) | GitHub, checked | Open source, with parts under their own terms |
| Windows | The user's own file from Microsoft | The user's own licence |
| Ubuntu, Fedora, Arch, Debian programs | Each project's own servers | Each program's own |
| App store programs | Flathub | Each program's own. Some are not open source |

## Security updates
- **Debian packages, Chromium included:** Debian's security team, installed automatically every day. No restart is forced.
- **App store programs and other Linux versions:** when the user runs `wis update`.
- **The projects in the first table, and WisOs' own parts:** only with a new WisOs version. An installed WisOs cannot get those by itself yet. This is a known gap.

Windows, Microsoft, Android, Google, macOS, Apple, Steam and other names belong to their owners. WisOs is not connected to them.
