#!/usr/bin/env python3
"""The traffic recorder reads packets correctly and lets nothing unknown pass."""
import ipaddress
import struct
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent / "boot"))
import traffic_test as tool


def frame(target, protocol, port_from, port_to, body=b""):
    head = bytearray(20)
    head[0], head[9] = 0x45, protocol
    head[16:20] = ipaddress.ip_address(target).packed
    return bytes(12) + b"\x08\x00" + bytes(head) + struct.pack("!HHHH", port_from, port_to, 0, 0) + body


def dns(name, address=None):
    asked = b"".join(bytes([len(word)]) + word.encode() for word in name.split(".")) + b"\0"
    body = struct.pack("!HHHHHH", 1, 0, 1, 1 if address else 0, 0, 0) + asked + struct.pack("!HH", 1, 1)
    if address:
        body += b"\xc0\x0c" + struct.pack("!HHIH", 1, 1, 60, 4) + ipaddress.ip_address(address).packed
    return body


def record(*frames):
    return b"\xd4\xc3\xb2\xa1" + bytes(20) + b"".join(struct.pack("<IIII", 0, 0, len(one), len(one)) + one for one in frames)


class Traffic(unittest.TestCase):
    def test_known_and_unknown(self):
        names, unnamed = tool.contacts(record(
            frame("10.0.2.3", 17, 4000, 53, dns("security.debian.org")), frame("10.0.2.15", 17, 53, 4000, dns("security.debian.org", "151.101.2.132")),
            frame("151.101.2.132", 6, 5000, 80), frame("10.0.2.3", 17, 4000, 53, dns("count.example.com")), frame("8.8.4.4", 6, 5000, 443),
            frame("224.0.0.251", 17, 5353, 5353), frame("192.168.1.9", 6, 5000, 80)))
        self.assertEqual(names, {"security.debian.org", "count.example.com"})
        self.assertEqual(unnamed, {"8.8.4.4": {443}})
        self.assertEqual(len(tool.judge(names, unnamed)), 2)

    def test_a_name_that_only_looks_known(self):
        self.assertEqual(tool.judge({"debian.org.example.com", "notdebian.org", "deb.debian.org", "2.debian.pool.ntp.org"}, {}),
                         ["debian.org.example.com", "notdebian.org"])


if __name__ == "__main__":
    unittest.main()
