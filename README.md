# WisOs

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
| Windows apps | Proton, or a small Windows through WinPodX on stronger PCs |

Reasons, measurements and trade-offs: [docs/architecture/TECH-STACK.md](docs/architecture/TECH-STACK.md)

## Help
- [When something goes wrong](docs/guides/RECOVERY.md)
- [What works on which PC](docs/guides/SUPPORT.md)
- [Whose work WisOs is made of](docs/guides/LICENCES.md)

## How the project is organised
[CONTRIBUTING.md](CONTRIBUTING.md) explains the folders. [Decisions](docs/DECISIONS.md) and the [activity log](docs/ACTIVITY.md) show why and when.

## Testing by hand
Steps for a person with a real PC: [tests/manual/README.md](tests/manual/README.md)

## Commands
| Command | What it does |
|---|---|
| `./check.sh` | Runs the quick checks |
| `./components/hwcheck/wisos-hwcheck` | Shows which features this PC can run |
| `./image/build-in-container.sh` | Builds the ISO. Needs Docker and about 15 GB of free disk |
