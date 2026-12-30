# Read before Plasma starts. Puts WisOS defaults ahead of Debian's theme
# defaults. Anything the user changes in Settings still wins.
export XDG_CONFIG_DIRS="/usr/share/wisos/xdg:${XDG_CONFIG_DIRS:-/etc/xdg}"
