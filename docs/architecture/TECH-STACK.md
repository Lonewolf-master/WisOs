# WistOS tech stack

29 December 2026. **Status: approved by the founder.** Nothing in the agent layer is built yet.

## The rule behind the choices
1. Programs that **run all the time** must be small: Rust.
2. Programs that **run briefly** may be easy to write: Bash or Python.
3. Anything **on screen** uses what KDE has already loaded: Qt/QML.
4. Anything **mature already** is reused, not rewritten.

The language is not the biggest cost. The AI model and virtual machines are. One 4B model file (about 2.7 GB) outweighs 200 idle Python services.

## Measured on the development laptop
Memory used by a nearly empty idle program. Real services will use more.

| Language | Memory (PSS) |
|---|---|
| Rust, waiting on a socket | 0.4 MiB |
| Python, asyncio + SQLite + JSON + HTTP modules | 12.9 MiB |
| Node.js, HTTP server | 25.7 MiB |

PSS is a program's own memory plus its fair share of memory used by several programs. One run each, so treat these as a guide.

## Approved stack
| Part | Choice | Why | What we give up |
|---|---|---|---|
| Base | Debian 13, KDE Plasma 6.3, Wayland | Stable, long support, familiar layout | Newest KDE features |
| Image | live-build, Calamares, GitHub Actions | Already written; build being tested | Slow builds |
| Updates | apt + Btrfs snapshots | Undo a bad update without a second system copy | Less strict than a read-only OS |
| Background services | **Rust** | Small, fast, prevents most memory bugs | Slower to compile |
| Desktop screens | **QML + Kirigami**, thin C++ host | Shares libraries with Plasma, looks native | Fewer web developers can help |
| Services talking | **D-Bus** | Linux standard; identifies the caller; works with polkit | Not for large data |
| Policy service | Rust, separate process, polkit for approval | No AI inside; reuses the system's password prompt | More design work |
| Sandbox | bubblewrap + Landlock + systemd limits | Starts fast, little memory | Weaker than a VM |
| Agent state | SQLite | One file, no server | One writer at a time, enough for one PC |
| AI model server | **llama.cpp**, one shared process | CPU and GPU, no extra wrapper | We must package and update it |
| Agent tools | MCP through `rmcp`, the official Rust library | Works with existing tools | Protocol still changes |
| Skills | `SKILL.md` + any language, sandboxed | Easy to contribute | Python skills use more memory while running |
| Listening / speaking | whisper.cpp / Piper or Kokoro | Works on a CPU, offline | Less natural than PersonaPlex |
| Android apps, optional download | Waydroid | Container, so lighter than a VM | Weak NVIDIA support |
| Phone mirroring | scrcpy, UxPlay | Mature | iPhone is view only |
| Windows apps | Wine first; QEMU/KVM + libvirt + FreeRDP for the rest | The VM is only for PCs that can carry it | VM needs a Windows licence |
| Browser | Chromium | Security updates from Debian | Uses much memory |

## Rejected
| Option | Reason |
|---|---|
| Electron | Ships its own browser with every app |
| Tauri | Good on other systems, but loads a web engine Plasma does not need |
| Python or Node for permanent services | Memory above, multiplied by every service |
| Go | A fair second choice; Rust gives tighter memory and direct Landlock use |
| C++ for services | Memory bugs are dangerous in a permission service |
| Ollama | Wraps the same kind of engine in another service; we need direct control of memory |
| vLLM | Made for GPU servers |
| Postgres, Redis, Docker for the core | Extra services for one user |

## Versions checked in Debian 13
| Package | Standard | Backports |
|---|---|---|
| Rust | 1.85.1 | 1.99.1 |
| Qt / Kirigami | 6.8.2 / 6.13 | none |
| bubblewrap | 0.12.0 | none |
| QEMU | 10.0.13 | 11.1.4 |
| UxPlay | 1.71.1 | none |
| scrcpy | none | 3.3.4 |
| Waydroid | none | 1.6.3 |
| llama.cpp, whisper.cpp, Piper | not found | not found |

- `rmcp` 3.17.1 needs Rust 1.88, so build with **Rust from backports**.
- We must build our own packages for llama.cpp and the voice tools, at a pinned version.
- Backports get less security attention than standard Debian. Use them only for the packages named here.

## Memory plan for an 8 GB PC (estimates)
| Part | GB |
|---|---|
| Desktop and system | 2.0 |
| Browser with a few tabs | 1.5 |
| 4B model, compressed | 2.7 |
| Model's working memory, 1 agent | 0.6 |
| WistOS services | 0.1 |
| **Total** | **6.9 of about 7.5 usable** |

This is tight. So on 8 GB: load the model only when asked, unload it when idle, run **one agent at a time**, and never run Android and the model together. Compressed memory (zram) helps with short peaks.

## Speed rules
- Start services only when needed (systemd socket or D-Bus activation).
- Agents take turns on one model and reuse the shared start of their prompts.
- Answer simple requests such as "how much disk is free?" with normal code, not the model.

## Model
Not chosen yet. First candidate: Qwen3.5-4B, reported as Apache-2.0 with a 2.74 GB compressed file. The tool-use scores I found come from vendors and blogs, so we test candidates ourselves on real WistOS tasks and an 8 GB PC.

## Main risks
- **Most code is written by an AI agent, and the founder does not review code.** Automatic tests, CodeRabbit and hands-on checks by the founder must catch mistakes. Security parts need an outside expert review before release.
- **Two languages (Rust and QML) must work together.** Keep the boundary simple: QML shows, Rust decides.
- **We become responsible for llama.cpp updates.**
- **The 8 GB plan may fail when measured.** Fallback: a smaller model, or agents only from 12 GB.

## Order
Now: Bash, live-build, QML. Rust starts with the policy service, after the OS release gate.
