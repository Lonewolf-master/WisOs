#!/bin/bash
# Puts WisOs on a small ARM64 board that already runs its maker's Debian 13, such
# as the Arduino UNO Q. The maker's kernel, starter, Wi-Fi and screen support stay.
# Not in the WisOs image. Run it as root on the board:
#   install.sh FOLDER     the folder holds wisos-system and wisos-themes (.deb)
#   install.sh --check    only say whether the board is suited
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin DEBIAN_FRONTEND=noninteractive
stop() { echo "$1" >&2; exit 1; }

arch="$(dpkg --print-architecture)"
# shellcheck source=/dev/null
version="$(. /etc/os-release && echo "$ID ${VERSION_ID:-}")"
memory=$(($(awk '/^MemTotal/{print $2}' /proc/meminfo) / 1024))
free=$(($(df --output=avail -k /usr | tail -1) / 1024 / 1024))
echo "Processor $arch, $version, $memory MB memory, $free GB free"
[[ "$arch" == arm64 ]] || stop "This is for ARM64 boards. For a PC, use the WisOs stick."
[[ "$version" == "debian 13" ]] || stop "WisOs needs Debian 13 on the board. Update the board with its maker's tool first."
((free >= 6)) || stop "WisOs needs 6 GB of free space on the board."
((memory >= 3300)) || echo "Warning: less than 4 GB of memory. The desktop will be slow, and the browser can run out of memory."
[[ "${1:-}" != --check ]] || exit 0
[[ $EUID -eq 0 && -d "${1:-}" ]] || { sed -n '2,7s/^# \?//p' "$0" >&2; exit 2; }
folder="$(cd "$1" && pwd)"

# The desktop and its everyday programs. Left out: Windows, Android and games,
# which this processor cannot run well, and everything about installing on disks.
packages=(kde-plasma-desktop sddm plasma-nm plasma-pa plasma-firewall bluedevil powerdevil kscreen xdg-desktop-portal-kde
    plasma-discover plasma-discover-backend-flatpak flatpak dolphin konsole kate ark okular gwenview kde-spectacle
    chromium chromium-sandbox libpam-kwallet5 kdialog libkscreen-bin qml-qt6 qml6-module-org-kde-plasma-plasma5support
    fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation fonts-noto-color-emoji orca unattended-upgrades
    network-manager pipewire-audio apparmor ufw python3-dbus python3-gi plymouth
    systemsettings plasma-systemmonitor kinfocenter accountsservice kde-config-sddm kwalletmanager kde-config-flatpak
    kio-extras kdeconnect kcalc curl vnstat pciutils usbutils sound-theme-freedesktop pipewire-bin libnotify-bin)
echo "sddm shared/default-x-display-manager select sddm" | debconf-set-selections
apt-get update -q
apt-get install -qy --no-install-recommends "${packages[@]}"
apt-get install -qy --no-install-recommends "$folder"/wisos-themes_*.deb "$folder"/wisos-system_*.deb

echo /usr/bin/sddm >/etc/X11/default-display-manager
for other in lightdm gdm3; do
    if systemctl list-unit-files "$other.service" 2>/dev/null | grep -q "^$other"; then systemctl disable "$other.service"; fi
done
systemctl enable sddm.service NetworkManager.service ufw.service apparmor.service
# The maker's own tools reach the board over SSH. The firewall must not lock them out.
if systemctl is-enabled ssh.service >/dev/null 2>&1; then ufw allow 22/tcp; fi
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
systemctl --global mask drkonqi-sentry-postman.service drkonqi-sentry-postman.timer drkonqi-sentry-postman.path

# Icons of what cannot work here stay out of the Start menu.
mkdir -p /usr/local/share/applications
grep -lE '^Exec=(wisos-android|setup-windows-apps|/usr/lib/wisos/windows-app|wisos-install|wisos-repair)' /usr/share/applications/*.desktop | while read -r entry; do
    printf '[Desktop Entry]\nType=Application\nName=Not on this board\nHidden=true\n' >"/usr/local/share/applications/${entry##*/}"
done

# A small processor: no moving windows, no search index of all files.
mkdir -p /etc/xdg
printf '[KDE]\nAnimationDurationFactor=0\n' >/etc/xdg/kdeglobals
printf '[Basic Settings]\nIndexing-Enabled=false\n' >/etc/xdg/baloofilerc
echo "WisOs is on this board. Restart it now."
