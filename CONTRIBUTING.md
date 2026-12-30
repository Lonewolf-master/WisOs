# How this project is organised

| Folder | Content |
|---|---|
| `components/` | One folder for each feature. `files/` lies exactly as on an installed WisOs, `tests/` holds its tests |
| `platform/` | Package lists and sources: `common` for every processor, `amd64` only for Intel and AMD |
| `image/` | Puts everything together and builds the stick image |
| `packaging/` | Debian packages of our own parts, and signed updates |
| `tests/` | Tests of the whole system in virtual PCs |
| `docs/` | Guides for users, decisions, activity log, archive |

## Rules
- A file belongs to one feature only. `image/assemble.sh` stops if two features bring the same file.
- A new feature gets a folder in `components/` with `files/` and `tests/`.
- What differs between processors goes to `platform/`, never as a copy of a feature.
- Run `./check.sh` before each commit. It takes seconds.
- Changes reach `main` only after the full pipeline has passed.
- Outside code is fetched by its exact version, with its licence recorded in `docs/guides/LICENCES.md`.

The project has no licence of its own yet. Until it has one, others may read the code but not reuse it.
