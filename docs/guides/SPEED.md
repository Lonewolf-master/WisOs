# Speed and memory: what we aim for

**These are goals, not promises.** They are proposed and have not been measured on real PCs.

| | Small PC | Middle PC | Strong PC |
|---|---|---|---|
| Example | 8 GB, 2 cores, SATA SSD | 8 to 16 GB, 4 cores, SSD | 16 GB or more, 8 cores, NVMe |
| Turn on until sign-in | 45 s | 30 s | 20 s |
| The same from a portable SSD, without typing the password | 60 s | 45 s | 30 s |
| Memory used after signing in | 2 GB | 2 GB | 2.5 GB |
| Browser opens, first time | 6 s | 4 s | 2 s |
| Android app opens, Android already running | 8 s | 5 s | 3 s |

## Measured so far, in a virtual PC only
| | Value |
|---|---|
| Start of the system, from the stick | 14 s, without the PC's own start-up |
| Memory used, with some tests just run | 1.8 GB |
| With Android running | 5.7 GB |

A virtual PC shows whether a new version became slower. It does not show how fast a real PC is.

## Measuring on your PC
1. Restart, sign in and wait one minute.
2. Open the terminal and run `systemd-analyze` and `free -m`.
3. Send us both answers with the name of the PC.

A version that is more than a fifth slower than the one before is a fault to look into.
