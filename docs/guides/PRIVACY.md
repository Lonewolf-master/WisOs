# What leaves your PC

WisOs has no account, no advertising and no counting of users. We receive nothing from your PC.
This list comes from the settings and the programs in the image. A test starts WisOs, touches nothing for five minutes, runs the daily jobs and records every packet. On 31 December 2026 it saw only Debian's update servers and fwupd.org. It does not cover later hours, the browser, or programs you add.

## By itself, without a click
| What | Goes to | What they can see | Turn it off |
|---|---|---|---|
| Looking for updates, once a day | Debian's servers | Your internet address, and which packages are fetched | Discover > Settings |
| Setting the clock | Debian's time servers | Your internet address | Settings > Date & Time |
| Looking for updates of the PC's own firmware | fwupd.org | Your internet address | `sudo systemctl disable --now fwupd-refresh.timer` |
| Lists of dangerous websites, updates of small browser parts, and a check whether you are signed in at Google. Only while the browser is open | Google (googleapis.com, gvt1.com, accounts.google.com), because the browser is built on Chromium | Your internet address and the browser's version | Browser > Settings > Privacy and security |
| Your PC's name, so printers and shared folders are found | The local network only | People on the same Wi-Fi | `sudo systemctl disable --now avahi-daemon.socket avahi-daemon` |

To make updates wait on an expensive connection: Start menu > **Data use** > turn on low-data mode. It also shows how much data the PC used.

## Only when you do something
- **Search or open a website:** the site and the search engine see it, as in every browser.
- **Get programs:** the words you type go to the app store (Flathub) and to the lists of Ubuntu, Fedora and Arch.
- **Android, Windows, Proton:** downloaded from their makers when you set them up. After that, each program decides itself what it sends. Real Windows sends data to Microsoft.
- **Android apps:** before installing, WisOs says whether the app can use the internet.

## Never sent by WisOs itself
Your files, passwords, what you type, which programs you use, and reports about crashes. KDE's sending of crash reports is blocked.

## What stays on the PC
Recently used files and copied text, if you allow it: Start menu > **Screen size and privacy**. On a portable SSD all of it is locked with your password.

## Limits
- A borrowed PC can be set up to record what you type. No system on an SSD can prevent that.
- WisOs does not hide your internet address.
