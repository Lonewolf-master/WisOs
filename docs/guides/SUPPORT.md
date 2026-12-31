# What works on which PC

- **Tested:** an automatic test does this for every version.
- **Partly:** built, but not proved on real hardware.
- **No:** will not work, or is not built.

Run `wisos-hwcheck` or open **About this PC** to see what *your* PC can run.

## PCs
| Part | State | Notes |
|---|---|---|
| Processor: 64-bit Intel or AMD | Tested | In a virtual PC only |
| 64-bit ARM processors | No | A test image starts in a virtual PC. Not published |
| Raspberry Pi, Apple M-series | No | Raspberry Pi is planned |
| 8 GB of memory | Partly | The least for WisOs. Tests use 4 GB, and 12 GB with Android |
| Older start-up (BIOS) and newer (UEFI) | Tested | |
| Secure Boot | Partly | The signed starter is included |
| Graphics cards | Partly | The test machines have none, so games and speed are unproved |
| Wi-Fi, Bluetooth, sound, camera, printers, fingerprint readers | Partly | Debian's drivers. Needs real PCs |
| Installing beside another system | Partly | Back up first |
| Portable SSD: made, encrypted, used on other PCs | Tested | In virtual PCs only. Needs UEFI and at least 128 GB |
| Portable SSD of any brand, USB or Thunderbolt | Partly | Built for all of them. No real one tried yet |
| Power failure, or the portable SSD unplugged by accident | Tested | In virtual PCs only. Saved files survive, the last seconds of work can be lost |

## Programs
| From | State | Notes |
|---|---|---|
| WisOs and the app store | Tested | |
| Debian, Ubuntu, Fedora, Arch | Tested | Through `wis` or Get programs |
| Android apps (`.apk`) | Tested | No Google apps. Programs made only for phone processors may fail |
| Windows, simple programs (Proton) | Tested | |
| Windows, most others (real Windows) | Tested | Needs Windows 11 Pro, 4 processor threads and 40 GB. Tested with Microsoft's trial version |
| Microsoft 365 | Partly | Needs an account to test |
| Steam | Partly | Works up to signing in. Games are not tested |
| Online games with strict anti-cheat | No | Their makers block Linux |
| Heavy 3D programs in Windows | No | Windows gets no graphics card |
| macOS programs | No | Apple's licence does not allow it |

## Without internet
The desktop, files, documents, installed programs, Windows and Android work offline once they are set up. Internet is needed to get programs, to update, and to set up Windows, Android and Proton.
