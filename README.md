# WistOS

A Debian-based desktop operating system with an offline-first AI layer, made by combining existing open-source projects.

**Status: early development.** The image build, boot test and hardware check are written. There is no release yet, and the AI layer has not been started.

## Tech stack
| Part | Choice |
|---|---|
| Base | Debian 13, KDE Plasma, Wayland |
| Image and installer | live-build, Calamares |
| Background services | Rust |
| Desktop screens | QML and Kirigami |
| Local AI | llama.cpp |
| Local data | SQLite |
| Android apps | Waydroid |
| Windows apps | Wine, or a virtual machine on stronger PCs |

Reasons, measurements and trade-offs: [docs/architecture/TECH-STACK.md](docs/architecture/TECH-STACK.md)

## Commands
| Command | What it does |
|---|---|
| `./check.sh` | Runs the quick checks |
| `./components/hwcheck/wistos-hwcheck` | Shows which features this PC can run |
| `./os/build-in-container.sh` | Builds the ISO. Needs Docker and about 15 GB of free disk |
