#!/bin/bash
# Loads the Windows firewall rules in a throwaway container and tries real
# connections. Needs Docker and a network.
set -euo pipefail
cd "$(dirname "$0")/.."
# Kept as an image, so running this again needs no download.
docker build -q -t wistos-firewall-test - >/dev/null <<'IMAGE'
FROM debian:trixie
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends nftables iproute2 perl-base
IMAGE
docker run --rm --network bridge --cap-add NET_ADMIN -v "$PWD/os/config/includes.chroot/usr/share/wistos:/rules:ro" wistos-firewall-test bash -euc '
    groupadd wistos-windows
    nft -f /rules/windows-firewall.nft
    # Stand-ins: a PC at home, this PC, and a server on the internet.
    ip address add 192.168.77.5/32 dev lo
    ip address add 203.0.113.5/32 dev lo
    for port in 53 8080; do
        perl -MIO::Socket::INET -e "\$s = IO::Socket::INET->new(LocalPort => $port, Listen => 9, ReuseAddr => 1) or die; while (\$s->accept) {}" &
    done
    sleep 1
    reaches() { # GROUP ADDRESS PORT
        perl -MIO::Socket::INET -e "
            \$g = getgrnam(shift); \$( = \$g; \$) = \"\$g \$g\";
            exit(IO::Socket::INET->new(PeerAddr => shift, PeerPort => shift, Timeout => 3) ? 0 : 1)" "$@"
    }
    failed=0
    try() { # yes|no GROUP ADDRESS PORT
        local want=$1 got=no; shift
        if reaches "$@"; then got=yes; fi
        echo "$([[ $got == "$want" ]] && echo ok || echo WRONG) $*: $got"
        [[ $got == "$want" ]] || failed=1
    }
    try no wistos-windows 192.168.77.5 8080
    try no wistos-windows 127.0.0.1 8080
    try no wistos-windows "$(hostname -i)" 8080
    try yes wistos-windows 203.0.113.5 8080
    try yes wistos-windows 192.168.77.5 53
    try yes users 192.168.77.5 8080
    try yes users 127.0.0.1 8080
    kill $(jobs -p)
    exit $failed
'
