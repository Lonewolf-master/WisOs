# WisOs on an Arduino UNO Q, with a TV as its screen

**State:** WisOs installs without errors on a fresh Debian 13 for ARM64. *Nobody has tried it on a real UNO Q yet.* Speed, sound, Wi-Fi and the picture on a TV are unknown.

## What you need
- An UNO Q, best with 4 GB of memory. It must run Arduino's own system based on Debian 13.
- A USB-C hub with HDMI and its own power input. The board has no HDMI socket.
- An HDMI cable, a keyboard and a mouse. They plug into the hub.
- Internet, best without a data limit: about 1 GB is downloaded.

## Steps
1. Copy what you need to keep from the board to another place.
2. Connect the hub, the TV and the power. Arduino's own desktop must appear on the TV first. If it does not, stop here: WisOs cannot repair that.
3. Get the folder `wisos-board` from the WisOs team and copy it to the board.
4. Open a terminal in that folder and look whether the board is suited. This changes nothing:
   `bash install.sh --check`
5. Install: `sudo bash install.sh .`
6. Restart the board. The WisOs sign-in screen appears. Use the name and password of the board.
7. Letters too small on the TV? Start menu > **Screen size and privacy**.

## What is different on the board
- No Windows programs, no Windows games, no Android apps.
- No moving windows and no search index, to keep it quicker.
- No undo of updates: that needs another way of storing files than Arduino uses.
- The kernel and the start-up stay Arduino's. Update them with Arduino's tools.

## Go back
Write Arduino's system to the board again with Arduino's own flasher tool. This erases the board.
