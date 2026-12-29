# Windows mode

Runs Windows programs as ordinary windows. A real Windows works hidden in the
background and is paused when no Windows program is open.

This is **Wild OS Windows mode** by the Wild OS developers, built from one fixed
version of https://github.com/wildorigins/wildos (GPL-3.0). `build.sh` fetches
that version, applies the changes listed in `prepare.py` and builds separate
Debian packages. They stay under GPL-3.0; the source is that version plus the
two files here. The rest of WistOS does not contain their code.

Not included: Windows itself. The user needs their own Windows 11 Pro licence.
