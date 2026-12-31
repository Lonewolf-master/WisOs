# When something goes wrong

Start at the top. Each step is safe and keeps your files, unless it says otherwise.
*Tested* means an automatic test does exactly this for every version. *Not tested* means it should work, but nobody has proved it yet.

## A file is wrong, damaged or gone
1. Deleted: open the **Wastebasket** and bring it back.
2. Changed or damaged: right-click the file > **Earlier versions**. *(Tested)*
3. Gone for longer: right-click the **folder** it was in > **Earlier versions**, open an earlier day, and copy the file out. *(Tested)*

Earlier versions are on the same disk. If the disk breaks, they are gone too. **Keep a backup on another disk:** Start menu > **Back up my files**.

## A program does not work since an update
1. Open **Timeshift** from the Start menu.
2. Choose the newest entry from before the problem, then **Restore**. Your own files are not touched. *(Going back is tested. Timeshift's window is not.)*
3. Restart.

## WisOs does not start any more
1. Start the PC from the WisOs USB stick.
2. Open **Timeshift**, choose the PC's disk, and restore an earlier entry. *(Not tested)*
3. If that fails, copy your files to another disk with the file manager. An encrypted disk asks for its password first. *(Not tested)*
4. Only then install WisOs again. **This erases the disk.**

## The power failed or the PC froze
Hold the power button for ten seconds, then start again. The disk format (Btrfs) keeps the last complete state of each file. Work that was not saved is lost.

## The portable SSD was unplugged while WisOs was running
1. WisOs shows a message and turns the PC off after 30 seconds. *(Tested. In versions without the message, hold the power button for ten seconds.)*
2. Plug the SSD in firmly and start the PC from it again.
3. Look at the file you were working on. Up to about 10 seconds of work, and everything you had not saved, can be missing. *(Tested in virtual PCs)*

Do not plug it into another PC first to "look at it": start WisOs from it once, so it can put itself in order.

## The portable SSD does not start any more
1. Try another port, another cable, then another PC.
2. Start any PC from the WisOs stick and open the SSD in the file manager. It asks for the SSD's password. Copy your files to another disk. *(Not tested)*
3. A recovery system on the SSD itself is planned. Its place is kept free, but it is **not built yet**. So keep a backup.

## Windows programs do not open
1. Run `winpodx doctor` in the terminal and read what it says.
2. Run `winpodx pod restart`.
3. As a last step, set Windows up again: Start menu > **Set up Windows programs**. Programs inside Windows must then be installed again. Your files are safe, because they are not kept inside Windows.

## A program from another Linux version does not open
Run `distrobridge doctor`. If one version is broken: `distrobridge remove NAME`, then install the program again with `wis install`.

## A download is damaged
`cd ~/Downloads && sha256sum -c SHA256SUMS` must say `OK`. If not, download again.
To check that a file was really built by the WisOs project, with GitHub's `gh` program:
`gh attestation verify wisos-amd64.iso -R Lonewolf-master/WisOs`

## A forgotten password
- **Your sign-in password:** another administrator of the PC can set a new one in Settings > Users.
- **The disk password:** if you made a recovery key, type it at the start screen, in small letters and without spaces. Then open **Disk password and recovery key** from the Start menu and choose a new password. *(Tested on small test disks, not at the start screen)*
- **No recovery key and no backup:** the files are lost. Nobody can open the disk, and neither can we.

Make the key now: Start menu > **Disk password and recovery key**.

## Asking for help
Start menu > **Report for support** collects what a helper needs. Read it first. Nothing is sent by itself.
