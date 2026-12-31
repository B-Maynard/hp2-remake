# Architecture and production decisions

Decisions tracked per Section 8 of `MASTER_PLAN.md`.

| Decision | Status | Recorded Choice & Evidence | Decide By |
| --- | --- | --- | --- |
| **Reference edition and languages** | `inventory_checked` | Supplied PC image, USA profile with additional French and Spanish audio. The 42-map retail inventory passed. Confirm media authenticity and release identity independently. | M0 |
| **Engine and renderer** | `decided_for_trial` | **Godot 4.8 stable** (`4.8.stable.official.6b1d9928d`) on Linux arm64 host. Desktop `Forward+` configured in `project.godot` (headless CI tests run under `--headless` with dummy/headless renderer). | M1 |
| **Gameplay language & binding** | `decided_for_trial` | **Hybrid Rust GDExtension + thin GDScript scene glue.** Independent Cargo workspace under `remake/rust/` split into `remake_core` (pure Rust gameplay rules, movement feel, targeting, interactions, atomic save service, tested directly via `cargo test`) and `remake_gdext` (`godot = "0.5.6"`, `api-4-7` forward-compatible with Godot 4.8 stable). GDScript handles lightweight Godot scene wiring and UI signals while `remake_core` owns protected rules and save invariants. | M1 |
| **Platform matrix (M1)** | `recorded` | Verified on **Linux arm64** (`aarch64-unknown-linux-gnu`, Godot 4.8.stable.official, Rust 1.100.1). Windows x64, Linux x64, and macOS arm64 remain to be qualified separately when target hardware/runners are exercised. | M1 |
| **Save compatibility & namespace** | `decided` | New versioned JSON save format (`schema_version = 1`) stored in private remake directory (`user://remake_saves/`, overridable via `HP2_REMAKE_SAVE_DIR`). Completely isolated from original game saves. Legacy save importer deferred as a separate read-only requirement. | M1 |
| **Placeholder art policy (M1–M3)** | `decided` | Primitive geometric shapes (`BoxMesh`, `CapsuleMesh`, `CylinderMesh`, `SphereMesh`) and the modular `RoomKit` builder with clear silhouettes, lighting, and color-coded readability are used for M1–M3 playable verification; tracked in `specs/assets.md` for replacement via Forma MCP 3D models before art-direction lock. | M2–M3 |
| **Prototype audio** | `decided` | Use the original PC sound effects, ambience, voices and music locally. Defer new recordings and composition. Local playback is connected for the opening. | M2 |
| **Art direction & hardware target** | `pending` | Hold final art lock until Forma MCP hero assets and side-by-side gameplay-camera lighting pass are reviewed. | M2 |
| **Schedule & release permissions** | `pending` | Estimate after M3 repeatable production pass. | M3 |
