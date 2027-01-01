# Read before Plasma starts. Puts WisOs defaults ahead of Debian's theme
# defaults. Anything the user changes in Settings still wins.
export XDG_CONFIG_DIRS="/usr/share/wisos/xdg:${XDG_CONFIG_DIRS:-/etc/xdg}"
# The face of the lock screen. The starter of the desktop takes it away for KDE's own panels.
export PLASMA_DEFAULT_SHELL=org.wisos.lock
