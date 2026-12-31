#!/usr/bin/env python3
"""Records which names and addresses WisOs contacts by itself.

Starts the ISO in a virtual PC with internet, touches nothing, makes the daily
jobs run at once, and reads every packet that left. An unknown name is a failure:
either stop it, or explain it in docs/guides/PRIVACY.md and add it here.
  traffic_test.py ISO [--minutes 5]
"""
import argparse
import base64
import ipaddress
import re
import struct
import sys
import tempfile
import time
import subprocess
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boot_test

# Each of these is explained in docs/guides/PRIVACY.md.
KNOWN = (r"(.+\.)?debian\.org", r"(.+\.)?debian\.map\.fastly(dns)?\.net", r"(.+\.)?debian\.pool\.ntp\.org", r"(.+\.)?fwupd\.org",
         r"(.+\.)?flathub\.org")
LOCAL = (r".+\.local", r".+\.arpa", r"local", r"localhost", r"wisos", r"_.+")

# The daily jobs would otherwise come hours later.
SCRIPT = """sleep 60
echo "WISOS-INFO online $(ip route show default)" >/dev/ttyS0
systemctl start --no-block apt-daily.service fwupd-refresh.service
sleep SECONDS
for unit in apt-daily fwupd-refresh systemd-timesyncd; do
    echo "WISOS-INFO $unit $(systemctl show -p Result,ExecMainStatus --value $unit.service | tr '\\n' ' ')" >/dev/ttyS0
done
echo "WISOS-RECORDED" >/dev/ttyS0
"""


def packets(data):
    """The Ethernet frames in a pcap file."""
    order = "<" if data[:4] == b"\xd4\xc3\xb2\xa1" else ">"
    at = 24
    while at + 16 <= len(data):
        size = struct.unpack(f"{order}I", data[at + 8:at + 12])[0]
        yield data[at + 16:at + 16 + size]
        at += 16 + size


def read_name(message, at):
    """A name in a DNS message, and where the message goes on."""
    words, after = [], None
    for _ in range(128):
        size = message[at]
        if size >= 192:
            after = after or at + 2
            at = (size & 63) << 8 | message[at + 1]
        elif size == 0:
            return ".".join(words).lower(), after or at + 1
        else:
            words.append(message[at + 1:at + 1 + size].decode("ascii", "replace"))
            at += 1 + size
    raise ValueError("a name without an end")


def answers(message):
    """The question of a DNS message and the addresses in its answer."""
    questions, count = struct.unpack("!HH", message[4:8])
    name, at = "", 12
    for _ in range(questions):
        name, at = read_name(message, at)
        at += 4
    found = []
    for _ in range(count):
        _, at = read_name(message, at)
        kind, _, _, size = struct.unpack("!HHIH", message[at:at + 10])
        if kind in (1, 28):
            found.append(str(ipaddress.ip_address(message[at + 10:at + 10 + size])))
        at += 10 + size
    return name, found


def contacts(data):
    """Names that were asked for, and addresses outside contacted without a name."""
    names, named, addresses = set(), set(), {}
    for frame in packets(data):
        kind = frame[12:14]
        if kind == b"\x08\x00":
            start = 14 + (frame[14] & 15) * 4
            protocol, target = frame[23], ipaddress.ip_address(frame[30:34])
        elif kind == b"\x86\xdd":
            start, protocol, target = 54, frame[20], ipaddress.ip_address(frame[38:54])
        else:
            continue
        port_from, port_to = struct.unpack("!HH", frame[start:start + 4]) if protocol in (6, 17) and len(frame) >= start + 4 else (0, 0)
        if protocol == 17 and 53 in (port_from, port_to):
            try:
                name, found = answers(frame[start + 8:])
            except (ValueError, IndexError, struct.error):
                continue
            names.add(name)
            named.update(found)
        if target.is_global and not target.is_multicast and not getattr(target, "is_site_local", False):
            addresses.setdefault(str(target), set()).add(port_to)
    return names, {address: ports for address, ports in addresses.items() if address not in named}


def judge(names, unnamed):
    """What nobody has explained yet."""
    unknown = [name for name in sorted(names) if name and "." in name and not any(re.fullmatch(one, name) for one in (*KNOWN, *LOCAL))]
    return unknown + [f"{address} without a name, port {sorted(ports)}" for address, ports in sorted(unnamed.items())]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--minutes", type=float, default=5)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    encoded = base64.b64encode(SCRIPT.replace("SECONDS", str(int(args.minutes * 60))).encode()).decode()
    unit = ("[Unit]\nAfter=graphical.target\n[Service]\nType=exec\nStandardOutput=journal\n"
            f"ExecStart=/bin/bash -c 'echo {encoded} | base64 -d | bash'\n")
    # Our recorder takes the place of the self-test, which would open programs.
    drop = base64.b64encode(unit.encode()).decode()
    record = out / "traffic.pcap"
    with tempfile.TemporaryDirectory(prefix="wisos-traffic-") as tmp:
        work = Path(tmp)
        serial, disk = out / "serial-traffic.log", work / "host.img"
        serial.write_text("")
        boot_test.make_host_disk(disk)
        command = boot_test.command(args.iso.resolve(), "uefi", work, disk, serial, 4096, (
            "-netdev", "user,id=net", "-device", "virtio-net-pci,netdev=net", "-object", f"filter-dump,id=dump,netdev=net,file={record}",
            "-smbios", f"type=11,value=io.systemd.credential.binary:systemd.extra-unit.wisos-traffic.service={drop}",
            # The self-test opens the browser and more, which nobody does "by itself".
            "-smbios", "type=11,value=io.systemd.credential:systemd.unit-dropin.wisos-selftest.service=[Unit]\nConditionPathExists=/never\n",
            "-smbios", "type=11,value=io.systemd.credential:systemd.unit-dropin.graphical.target=[Unit]\nWants=wisos-traffic.service\n"))
        # "-nic none" would also switch off the card that is recorded.
        at = command.index("-nic")
        del command[at:at + 2]
        vm = subprocess.Popen(command)
        end = time.monotonic() + args.minutes * 60 + 420
        try:
            while "WISOS-RECORDED" not in serial.read_text(errors="replace"):
                if vm.poll() is not None or time.monotonic() > end:
                    print(serial.read_text(errors="replace")[-3000:])
                    print("FAIL: the recording did not finish")
                    return 1
                time.sleep(2)
        finally:
            vm.terminate()
            vm.wait(20)
    print("\n".join(line for line in serial.read_text(errors="replace").splitlines() if line.startswith("WISOS-INFO")))
    data = record.read_bytes()
    names, unnamed = contacts(data)
    print(f"{len(data) / 10**6:.1f} MB in and out. Names asked for:")
    print("\n".join(f"  {name}" for name in sorted(names)))
    # Without these, nothing was really recorded.
    problems = [] if any("debian.org" in name for name in names) else ["not even the update servers were seen"]
    problems += [f"unexplained: {one}" for one in judge(names, unnamed)]
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
