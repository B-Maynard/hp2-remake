# Harry Potter and the Chamber of Secrets · PC

| Directory | Start here |
| --- | --- |
| [original/](original/) | The existing Rust player and engine. [Play and import retail data](original/Docs/PLAYING.md) · [Build](original/Docs/BUILDING.md) · [Architecture](original/Docs/ARCHITECTURE.md) |
| [remake/](remake/) | [Master plan](remake/MASTER_PLAN.md) for a new Godot 4.8 project. Planning only. |

Run the existing Cargo, CMake and CTest commands **from `original/`**. Configure a fresh build directory if a local CMake cache refers to an earlier checkout path. The GitHub workflows and Homebrew tap remain at the repository root. The link at `original/.github` lets the existing workflow checks read those same files.

Keep personal game files outside the source tree. The root `reference/` directory is also ignored for private local reference material. Never put retail content inside the Godot project.

See the [license](LICENSE) and [third-party notices](original/NOTICE.md). The code license does not cover the retail game content.
