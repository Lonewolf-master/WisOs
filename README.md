<div align="center">

# WisOs

**One computer for everything you use. Your files stay yours, and the important things work without the internet.**

A product of **Wistoria**

[**See the demo**][demo] · [**Download**](#download) · [**Install**](#install) · [How it works](#how-it-works) · [Help](#help)

<img src="docs/guides/pictures/waterline.jpg" alt="The WisOs desktop with the Waterline design, the large date and the Island at the top" width="820">

</div>

> **Test version 0.2.0 "Waterline".** WisOs is ready to try, not yet for your daily work. Please try it from a USB stick or on a spare PC. Version 1.0.0 will be the official launch.

## What is WisOs?
WisOs is a complete operating system for laptops and desktop PCs. You can use it in place of Windows, beside it, or carry it with you on an encrypted SSD.

It is made for people who do not want to buy a new computer, do not always have internet, and still need their Android, Windows and work programs in one place.

## A look at WisOs
<!-- The demo link stands once, at the very end of this file. Replace it there with the official website. -->

| | |
|---|---|
| <img src="docs/guides/pictures/waterline.jpg" alt="Waterline"><br>**Waterline**, the first design | <img src="docs/guides/pictures/horizon.jpg" alt="Horizon"><br>**Horizon**: the sky follows the time of day |
| <img src="docs/guides/pictures/island.jpg" alt="The open Island"><br>**The Island**: search, music, timers, copying and calendar | <img src="docs/guides/pictures/island-shapes.jpg" alt="Ten shapes of the Island"><br>**Ten shapes** to choose from |
| <img src="docs/guides/pictures/files.jpg" alt="Files"><br>**Files**, in light and dark | <img src="docs/guides/pictures/programs.jpg" alt="The list of programs"><br>**Programs**: find one, or type a sum |
| <img src="docs/guides/pictures/lock-screen.jpg" alt="The lock screen"><br>**Lock screen** with the date and your music | |

## What you can do with it

### A desktop of your own
- **Two new designs,** Waterline and Horizon, and three classic layouts. Changing the design never changes your files.
- **The Island** at the top shows what is going on: music, copying, timers, charging and messages. Click it to search or to control them.
- **57 widgets** in many looks and colours: clocks, calendar, music, memory, notes and news by category.
- **Speak instead of typing:** hold a key, talk, and choose where the text goes. Your voice stays on the PC.

### Programs that are already there
Files, Settings, Terminal, Text, Notes, Calendar, Clock, Calculator, Pictures, Player, Monitor, Screenshot, and the **Wistoria** browser.

### Programs from everywhere
| From | How |
|---|---|
| **WisOs** | Open **Get programs**, or type `wis install NAME` |
| **Android** | Android apps open in windows beside your other programs |
| **Windows** | Many simple programs open with a double-click. Others run in a real Windows, with your own Windows 11 Pro licence |

All of them use the same Documents, Pictures, Music, Videos and Downloads.

### Safe and private
- **Encryption** for the whole disk, with a recovery key.
- **Go back:** undo a system change, or bring back an earlier version of a file.
- **Nothing is collected.** WisOs sends no usage data and no crash reports. [What leaves your PC](docs/guides/PRIVACY.md)
- **Low-data mode:** automatic downloads wait when your connection is metered.
- **Guest session:** everything a guest did is erased afterwards.

### WisOs in your pocket
Install WisOs on an external SSD and use it on other PCs. Your files, settings and programs travel with you, encrypted. The disk inside the other PC is not used.

## How it works
```text
 You
  │
  ▼
 Designs          Waterline · Horizon · classic layouts     how it looks
  │
  ▼
 Shared functions search · files · sound · network · ...    the same in every design
  │
  ▼
 Programs         WisOs · Android · Windows                 one set of folders for all
  │
  ▼
 Protected system encryption · firewall · going back        keeps it safe
```

1. **A design is only the face.** All designs call the same functions, so you can change the look at any time.
2. **Every kind of program sees the same files.** Nothing has to be copied from one side to the other.
3. **Your PC decides what it can run.** Before installing, WisOs checks the memory, the disk and the processor. It explains every feature that the PC cannot run.
4. **Every version is tested by machines first.** WisOs is started, installed, used and unplugged on virtual PCs before it is published.

**Coming later:** a helper with artificial intelligence that works on the PC itself. It will have to ask for permission, and it can never give permission to itself. It is not part of this version.

## What your PC needs
| | At least | Better |
|---|---|---|
| **Processor** | 64-bit Intel or AMD, 2 cores | 4 cores |
| **Memory** | 8 GB | 16 GB |
| **Disk** | 32 GB | 100 GB, for Android and Windows programs |
| **USB stick** | 8 GB | |
| **Portable SSD** | 128 GB, and a PC that starts with UEFI | |

ARM processors are not supported in this version. [What works on which PC](docs/guides/SUPPORT.md)

## Download
For now WisOs is published on [Docker Hub](https://hub.docker.com/r/chidaluwisdomorima/wisos). You need Docker and about 8 GB of free space. The parcel only carries the image; it is not a program to run in Docker.

On Linux, open a terminal and run:

```bash
cd ~/Downloads
docker pull chidaluwisdomorima/wisos:latest
docker create --name wisos-file chidaluwisdomorima/wisos:latest
docker cp wisos-file:/wisos-amd64.iso .
docker cp wisos-file:/SHA256SUMS .
docker rm wisos-file
```

Then check that the file is complete. The answer must be `wisos-amd64.iso: OK`:

```bash
sha256sum -c SHA256SUMS
```

[What is new in each version](RELEASES.md)

## Install
> **Installing can erase a whole disk.** Copy your files to another place first.

### 1. Make the USB stick
Write `wisos-amd64.iso` to the stick with a program for USB images, such as [balenaEtcher](https://etcher.balena.io). **Everything on the stick is erased**, so check its name and size first.

### 2. Try WisOs without installing
1. Put the stick in and turn the PC on.
2. Press the key for the start menu of the PC: often **F12**, **F9**, **F8** or **Esc**.
3. Choose the stick. The desktop opens, and nothing on your PC is changed.

### 3. Install it
1. Double-click **Install WisOs**.
2. Choose **this PC** or **a portable SSD**.
3. Answer the questions: language, keyboard, your name, the disk, and whether to encrypt it.
4. **Read twice which disk is chosen.** The last page shows every change before it happens.
5. Restart, and take the stick out when WisOs says so.

Installing works without the internet.

### 4. First steps
| You want to | Do this |
|---|---|
| Find anything | Click the **Island**, or press the Windows key and type |
| Get a program | Open **Get programs** |
| Change the design | Open **Change desktop style** |
| Change the Island | **Settings** > **Line and Island** |
| See what this PC can run | Open **About this PC** |
| Keep your files safe | Open **Back up my files** |

## What is tested, and what is not
Starting, installing, encryption, the portable SSD, Android and Windows programs are tested on **virtual PCs**. Real hardware, such as Wi-Fi cards, graphics cards, printers, fingerprint readers and SSDs of different brands, still needs testing. The [support list](docs/guides/SUPPORT.md) says it part by part.

## Help
- [When something goes wrong](docs/guides/RECOVERY.md)
- [What works on which PC](docs/guides/SUPPORT.md)
- [Updates, and how much data they use](docs/guides/UPDATES.md)
- [What leaves your PC](docs/guides/PRIVACY.md)
- [Test WisOs step by step](tests/manual/README.md)

Found a fault? Open **Report for support** in WisOs, read the report, and add it to a [new issue](https://github.com/Lonewolf-master/WisOs/issues).

## For developers
[CONTRIBUTING.md](CONTRIBUTING.md) explains the folders. [Decisions](docs/DECISIONS.md) and the [activity log](docs/ACTIVITY.md) show why and when.

| Command | What it does |
|---|---|
| `./check.sh` | Runs the quick checks |
| `./components/hwcheck/wisos-hwcheck` | Shows which features this PC can run |
| `./image/build-in-container.sh` | Builds the image. Needs Docker and about 15 GB of free disk |

## Legal
WisOs is a commercial product of Wistoria. The names WisOs and Wistoria and the WisOs designs belong to Wistoria. The terms of use come with the official launch.

Parts made by others keep their own licences: [licences and notices](docs/guides/LICENCES.md).

<!-- DEMO LINK: replace the address below with the official website. -->
[demo]: #a-look-at-wisos
