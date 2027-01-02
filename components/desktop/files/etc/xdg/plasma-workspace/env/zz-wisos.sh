# Read before Plasma starts. Puts WisOs defaults ahead of Debian's theme
# defaults. Anything the user changes in Settings still wins.
export XDG_CONFIG_DIRS="/usr/share/wisos/xdg:${XDG_CONFIG_DIRS:-/etc/xdg}"
# The face of the lock screen. The starter of the desktop takes it away for KDE's own panels.
export PLASMA_DEFAULT_SHELL=org.wisos.lock
# Saved passwords are locked with the password of the sign-in. Without one (the USB
# stick, or signing in by itself) a window full of technical questions would come.
wisos_wallet="${XDG_DATA_HOME:-$HOME/.local/share}/kwalletd/kdewallet"
if [ ! -e "$wisos_wallet.kwl" ] && [ ! -e "$wisos_wallet.salt" ]; then
    export XDG_CONFIG_DIRS="/usr/share/wisos/xdg-no-password:$XDG_CONFIG_DIRS"
fi
unset wisos_wallet
