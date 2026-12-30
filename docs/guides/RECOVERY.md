# When something goes wrong

Start at the top. Each step is safe and keeps your files, unless it says otherwise.
*Tested* means an automatic test does exactly this for every version. *Not tested* means it should work, but nobody has proved it yet.

## A file is wrong, damaged or gone
1. Deleted: open the **Wastebasket** and bring it back.
2. Changed or damaged: right-click the file > **Earlier versions**. *(Tested)*
3. Gone for longer: right-click the **folder** it was in > **Earlier versions**, open an earlier day, and copy the file out. *(Tested)*

Earlier versions are on the same disk. If the disk breaks, they are gone too. **Keep a backup on another disk:** Settings > Backups.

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
- **The disk encryption password:** nobody can recover it, and neither can we. The files are lost without a backup.
