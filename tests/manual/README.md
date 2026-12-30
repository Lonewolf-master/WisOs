# Testing WisOs by hand

These tests need a person, a real PC or your own accounts. Everything else is tested automatically.
You can stop after any part and go on another day. Do parts 1 to 3 first; the others can be in any order.

For each test, tick the box or write what went wrong. A photo of the screen helps a lot.

## What you need
- [ ] A USB stick of 8 GB or more. **Everything on it will be erased.**
- [ ] A PC to test on, best a spare one: 8 GB of memory or more (16 is better), 4 processor threads.
- [ ] About 100 GB of disk for WisOs, so that Windows, Steam and a game fit.
- [ ] Internet. Windows, Proton, Steam and the programs are downloads of many GB in total.
- [ ] For Windows: a Windows 11 **Pro** licence. Windows Home cannot show single programs.
- [ ] For parts 7 and 8: your Microsoft 365 and Steam accounts.

**Installing WisOs can erase a whole disk.** Copy your files somewhere else first. Do not install it on a PC whose files you still need.

---

## Part 1. Put WisOs on the USB stick
About 10 minutes, plus the download of 2.7 GB. Your work PC needs about 8 GB of free space and Docker.

1. Open a terminal and run these lines one by one:
   ```
   docker pull chidaluwisdomorima/wisos:latest
   docker create --name wisos-file chidaluwisdomorima/wisos:latest
   docker cp wisos-file:/wisos-amd64.iso ~/Downloads/
   docker cp wisos-file:/SHA256SUMS ~/Downloads/
   docker rm wisos-file
   ```
2. Check that the file is complete. It must answer `wisos-amd64.iso: OK`:
   ```
   cd ~/Downloads && sha256sum -c SHA256SUMS
   ```
3. Put the USB stick in. Open **Popsicle** (called "USB Flasher" in some menus), choose `wisos-amd64.iso`, choose the stick, and press Flash.
   Check the name and size of the stick before you press it.

- [ ] The check said OK and the stick was written.

## Part 2. Try WisOs from the stick
Nothing is installed in this part, and the PC's own disk is not changed.

1. Put the stick in the test PC and turn it on. Press the key for the boot menu: often F12, F9, F8 or Esc.
2. Choose the USB stick. WisOs starts by itself after five seconds.

- [ ] The desktop appears.
- [ ] Wi-Fi or cable internet works.
- [ ] You hear sound, for example from a video in the browser.
- [ ] The keyboard, touchpad and screen brightness work.
- [ ] Start menu > **About this PC**: it shows what this PC can run. Write down what it says about Windows programs: ______

If Windows programs are refused because virtualization is off, turn on "VT-x", "AMD-V" or "SVM" in the PC's BIOS or UEFI settings.

## Part 3. Install WisOs
1. Double-click **Install WisOs** on the desktop. It is in the Start menu too.
2. Choose **On this PC**, then answer the questions. On the disk page, **read twice which disk is chosen**. The last page shows what will change before anything happens.
3. When it is finished, restart and take the stick out.

- [ ] It installed and started from its own disk.
- [ ] You could sign in with your password.
- [ ] The desktop style you chose is there.
- [ ] Start menu > **Change desktop style**: try all four. Which do you like best? ______

---

## Part 4. Programs with `wis`
Open the terminal (Konsole).

1. Run `wis install clocks`. This one comes from the app store.
2. Run `wis install yazi`. This one comes from Arch Linux. The first program from another Linux version takes longer.
3. Run `wis list`.
4. Install a program that *you* use: `wis install NAME`. Which one? ______
5. Remove one: `wis remove NAME`.

- [ ] The programs installed and opened.
- [ ] They are in the Start menu.
- [ ] A program can open and save files in your Documents.
- [ ] You never had to know which Linux version a program comes from.

## Part 5. Double-click a Windows program (Proton)
This does not need Windows. It is the first time these screens are tested on a real desktop.

1. Download a small Windows program, such as the 7-Zip installer (`.exe`, 64-bit) from https://www.7-zip.org
2. Double-click it in the file manager.
3. The first time, WisOs asks to download Proton (about 1.3 GB). Say yes.
4. Install the program, then open it from the Start menu.

- [ ] The questions on the screen were easy to understand. If not, which one? ______
- [ ] The installer opened.
- [ ] The program is in the Start menu and opens from there.
- [ ] It also opens with the internet switched off.
- [ ] Right-click an `.exe`: "Open without access to my files" is offered.

## Part 6. Real Windows
**This is the most important test.** Real Windows passed on a test machine, with Microsoft's trial version. Nobody has yet set it up from the finished WisOs on a real desktop. Keep 40 GB free and plan about two hours, mostly waiting.

1. Start menu > **Set up Windows programs**.
2. Tick the two boxes and press **Set up**. Microsoft's page opens.
3. Choose Windows 11 for x64, then your language, then Download. WisOs notices the file by itself.
4. Wait. You may close the window and keep using the PC.
5. When it says that Windows is ready, open these from the Start menu:

- [ ] Setting up finished without an error. How long did it take? ______
- [ ] **Notepad** opens in its own window. How many seconds did it take? ______
- [ ] **Calculator** opens beside Notepad, and Notepad stays open.
- [ ] **Microsoft Store** shows real apps, not an error page, and its window is whole.
- [ ] Install one free app from the Store. Does it open? ______
- [ ] In Notepad, save a file in Documents. Can you see it in the WisOs file manager?
- [ ] Close all Windows programs, wait 10 minutes, then open Notepad. It should come back within about 15 seconds.
- [ ] Restart the PC and open Notepad again.
- [ ] Enter your Windows key in the Settings program of Windows. Is it accepted?

Known: Windows' own antivirus (Defender) is still on. Windows does not let us switch it off.

## Part 7. Microsoft 365
Needs part 6.

1. In your browser, sign in at https://www.office.com and download the Office installer.
2. Double-click it. WisOs should send it to the real Windows.
3. Open Word and sign in with your account.

- [ ] Office installed.
- [ ] Word, Excel and PowerPoint open from the Start menu.
- [ ] You can sign in.
- [ ] Open, change and save a document from your own Documents.
- [ ] Copy text from Word to a WisOs program, and back.

## Part 8. Steam and a game
1. In the terminal: `wis install steam` (about 3 GB).
2. Open Steam from the Start menu and sign in.
3. Install a small game you own, or a free one.
4. For a game made for Windows only: in Steam, open Settings > Compatibility and switch on Steam Play for all titles.

- [ ] Steam opens and you can sign in.
- [ ] The game starts. Which game? ______
- [ ] It runs smoothly, with sound.
- [ ] A game controller works, if you have one.

Some online games refuse to run on any Linux system, because of their anti-cheat. That is not a fault in WisOs.

## Part 9. Sound and microphone in Windows programs
Needs part 6.

- [ ] A video or sound in a Windows program can be heard.
- [ ] The microphone works, for example in the Windows sound recorder or a call. This needs a WisOs newer than 30 December 2026.
- [ ] The microphone works in a call in the WisOs browser.

## Part 10. Android
1. In the terminal, run `wisos-android`. The first time it downloads about 1 GB and asks for your password.

- [ ] Android opens.
- [ ] An `.apk` file installs: `wis install FILE.apk`
- [ ] In Android's Files app, the folder **WisOs** shows your Documents, Pictures and other folders. (In the image of 30 December 2026 it shows only the **Android** folder of your home folder.)

## Part 11. Earlier versions of a file
Needs an installed WisOs that is newer than 30 December 2026.

1. Make a text file in Documents, and leave the PC on for over an hour.
2. Change the file and save it.
3. Right-click the file > **Earlier versions**. Choose the old one, then "Bring it back".

- [ ] The old text is back.
- [ ] Today's text is in the wastebasket.
- [ ] The words on the screen were easy to understand.

## Part 12. The overall feel
- [ ] Is anything slow? ______
- [ ] Is anything confusing? ______
- [ ] What did you miss from Windows or Android? ______
- [ ] What annoyed you most? ______

---

## When something goes wrong
Take a photo of the message, and write down which part and step it was. Then run the line that fits and keep what it prints:

| Problem with | Run in the terminal |
|---|---|
| Setting up Windows | `setup-windows-apps status` |
| Windows programs | `winpodx doctor` |
| Programs from other Linux versions | `distrobridge doctor` |
| `wis` | `wis doctor` |
| What this PC can run | `wisos-hwcheck` |
| Which WisOs this is | `cat /etc/wisos-release` |

Look through the text before you share it. It may show your user name or file names. Never send passwords or licence keys.

## Results
| Part | Date | Worked? | Notes |
|---|---|---|---|
| 1. USB stick | | | |
| 2. Trying it from the stick | | | |
| 3. Installing | | | |
| 4. `wis` | | | |
| 5. Double-click an `.exe` | | | |
| 6. Real Windows | | | |
| 7. Microsoft 365 | | | |
| 8. Steam and a game | | | |
| 9. Sound and microphone | | | |
| 10. Android | | | |
| 11. Earlier versions | | | |
| 12. Overall feel | | | |
