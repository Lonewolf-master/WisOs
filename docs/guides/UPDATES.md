# How WisOs is kept up to date

| Part | Comes from | When | Can it be undone? |
|---|---|---|---|
| Security repairs of the system | Debian | By itself, every day | Yes, with Timeshift |
| Other updates of the system | Debian | When you click in Discover, or `wis update` | Yes, with Timeshift |
| **The browser** | Debian's security team | By itself, every day | Yes, with Timeshift |
| Programs from the app store | Flathub | Discover or `wis update` | No |
| Programs from Ubuntu, Fedora, Arch | Their own servers | `wis update` | No |
| Our own parts | WisOs' signed source | **Not running yet.** Starts with the official launch | Yes, with Timeshift |
| Parts we take from other projects | With each WisOs version | See LICENCES.md | With the WisOs version |

Every package is signed, and a package with a wrong signature is refused. Nothing restarts the PC by itself.

## The browser
Wistoria is Debian's Chromium with our name, logo and start page. We do not change its program code, so Debian's security repairs arrive unchanged.

1. Google repairs a fault in Chromium.
2. Debian builds the new version and signs it as a security update.
3. WisOs installs it within about a day of Debian's release. Restart the browser to use it.

**Who watches this:** the WisOs team, with each new image. The build installs Debian's newest version and the tests open it.
**If Debian were to stop or fall far behind:** we would have to build Chromium ourselves or change to another browser engine. Decide this before it is needed; it is a lot of work.

Check your version: open `chrome://version` in the browser. Newest at Debian: https://security-tracker.debian.org/tracker/source-package/chromium

## How long
WisOs tells you at sign-in when half a year of support is left, and when no security repairs came for a month.

WisOs is built on Debian 13. Debian supports it fully until August 2028 and in a smaller form until June 2030. Moving an installed WisOs to Debian 14 is planned, not built.
