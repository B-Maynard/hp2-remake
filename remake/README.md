# Chamber of Secrets Remake (Godot 4.8 + Rust)

Independent clean-room remake built with **Godot 4.8 stable** and an isolated **Rust GDExtension** workspace (`remake/rust/`). Requires no access to `original/` or private retail packages to build, test, or export.

## Layout

- `game/` — Godot 4.8 project (`project.godot`, `remake.gdextension`, scenes, actors, HUD, content JSON)
- `rust/` — Separate Cargo workspace:
  - `crates/remake-core` — Pure Rust gameplay rules (movement feel with coyote time + jump buffer, spell book, target priority & occlusion rules, pressure-plate puzzle state machine, session/transition guards, versioned atomic save service with backup recovery)
  - `crates/remake-gdext` — Godot 4.8 GDExtension bindings (`godot = "0.5.6"`, `api-4-7`)
- `specs/` — Plain-language reference observations, map ledger, interaction specs, asset ledger, decisions, and gameplay experiments
- `tests/` — Static checks, Rust unit tests, Godot headless integration/replay suites, and standalone export smoke checks
- `art_source/` — Editable source assets outside the export tree

## PC character playtest

With the local v9 stage library installed, gameplay and the opening use
the original PC character meshes by default. **F8** switches the active
cast between the original and edited meshes without changing the
animation time, collision, targeting or save. The choice lasts for one
launch. Without the private library the developer build shows the
controller bounds. Both static studies have been removed.

For the private Linux playtest, extract the archive into a new folder and
run `./Play.sh` in `Willow-Linux`. Select **New Game** in an empty slot for the
complete opening. Use `./Preview-Willow.sh` for the crash and level with
separate saves. Both ARM64 and x86-64 are included.

To test the full Willow route from this directory with the prepared v9
library and English audio installed, use a disposable save directory. The test
checks each camera cue, then steers, walks, jumps and casts through the
second upper gate. Omit `--watch-opening` to skip the cutscenes.
Omit `--reload-books` to play without reloading either checkpoint.

```bash
HP2_REMAKE_SAVE_DIR="$(mktemp -d)" "$GODOT4_BIN" --headless --path game \
  --fixed-fps 60 -- --run-test "$PWD/tests/test_willow_traversal.gd" --edited --watch-opening --reload-books
```

For the private Windows playtest, extract the whole archive and run
**Play.cmd** for the edited cast or **Play Original Cast.cmd** for the
reference cast. Select **New Game** in an empty slot. **Preview Willow.cmd**
starts at the arrival with separate saves. The launchers check the runtime
files before starting. Keep `win64`, `media/opening-v9` and `media/audio-v1`
together. The executable also discovers these libraries without overrides.
A standalone Godot export alone lacks both libraries.

Run with `-- --compare-harry` to inspect each pair with the same lighting
and animation clock. **Tab** cycles through Harry, Ron, Hermione, Dobby,
Draco, Fred, George, Lockhart, Lucius and Ginny. Append a lowercase character flag such as
`--dobby` or `--lucius` to start with a particular pair. Hermione only
appears in the viewer in this slice. Drag to rotate and pan, scroll to zoom, use
**H** to follow either palm, **B** to follow the back, **C** for waist, ankle or full body, **F** for the face or full body, **1–3** for
textured, clay and wireframe views, and
the arrow keys to change clips. **Space** pauses both. **Esc** opens the title.
Run with `-- --edited` to start with the alternate geometry and paint.

Harry’s edited model can load three optional PNGs beside `HarryEdit.stage`.
`Harry0.hd.png` covers hair, hands, sleeves and trousers. `Harry1.hd.png`
covers the robe, jumper and shoes. `Harry2.hd.png` covers the face, with a
local UV correction at the animated lip seam. Each missing map falls back
to its PC counterpart. The glasses mask stays shared. To compare the edited
geometry with its earlier paint, move these PNGs aside before launching.

Harry’s PC mesh has 494
animated points and 954 unique triangles. The edit has 18,449 points and
36,346 triangles on four material surfaces. The shirt collar, sweater,
trousers, shoes and robe are separate sections of the mesh. The sweater
lifts with the moving thigh. Folds at the ankles rest over the leather
uppers. Animation samples are packed across multiple texture rows when a
pose exceeds 8,192 points. The hair has 35 swept locks
joined to the scalp. The hood shares the neckline seam and hangs free below
it. Shoulder motion, gravity and a damped spring drive its baked animation.
The hood has no runtime collision with scenery. Both hands grow from the
original sleeve loops. The finger bends follow the PC hand tracks, with
a shared curl for the last three fingers. The glasses surface now has a
rounded cross section. The edited variant uses per-vertex shading at the
cuffs and knuckles and material-specific roughness and textile shading. The renderer uses two-sided
materials for the robe. The separate wand prop is absent in these variants.
The original targeting marker remains in the gameplay rig. Set
`HP2_EXPECT_PC_HARRY=1` for the player test to require both variants.

Ron and Hermione share the same pose layout convention. Each pair uses
its own original clip list. Both edits have shaped hair, articulated hands,
lined hoods and layered uniforms. The jumper fronts are continuous across
the chest, with thickness at the lower hem. Ron’s face, hands, hair and
brown denim share the first sheet. Ron has two replacement maps and
Hermione has three, including her separate hair atlas. The files use
the same naming convention as Harry’s. Harry’s nose has a revised bridge
and tip on the existing topology. Run `tests/test_pc_cast.gd` with
`-- --run-test` and the absolute test path to verify the local cast.

The other pairs retain the PC clip lists and timing. Dobby has
six clips, Draco has five, and Lockhart has four. Fred and George each have
one idle clip. The twins share `Fred0.hd.png` for their face, hands, sleeves
and trousers. Each has an individual robe and jumper map. Both are seated
in the rescue car. Their full bodies are visible in the comparison viewer.

Run `-- --compare-harry --lucius` for Lucius’s idle, right-hand gesture,
two-handed gesture and walk. Press **B** to follow the crown and ponytail,
then drag to inspect the tie in profile. The tail moves with the head and
shoulders using baked motion. Keep `LuciusEdit.stage` and `HandoffEdit.stage`
beside their PC versions in `opening-v9`. Both edits use `Lucius0.hd.png`
and `Lucius1.hd.png` at 1254 × 1254. F8 switches both Lucius and Ginny
during the two diary shots without interrupting the shared animation.

Run `-- --compare-harry --ginny` to compare Ginny’s idle, angry reply and
walk. Press **F** to follow her face as she leans forward, **H** to inspect
her grip on the cauldron and **B** to view the hood. Keep `GinnyEdit.stage`,
`HandoffEdit.stage`, `Ginny0.hd.png` and `Ginny1.hd.png` together in the
private `opening-v9` library alongside the original stages and Lucius maps.
Both edited models use the same face and uniform sheets. The cauldron,
books and diary retain their original paint and motion.

Keep the 1881 × 1254 uniform sheets (`Draco1.hd.png`, `Fred1.hd.png` and
`George1.hd.png`) together with their matching edited stages. The knit and
insignia use new UVs. Ron also shares the updated hood lining. Original PC
stages still use their original paint. See [the remaster guide](AGENTS.md)
for authoring, inspection and packaging.

## Local PC opening

Start **New Game** from the Godot project to see the opening through the first
playable Willow checkpoint. The full sequence uses the local PC voices and
a prepared local stage library with three shared texture atlases. The player looks
under the OS data directory in
`hp2-remake/opening-v9`. Set `HP2_REMAKE_OPENING_DIR` to an absolute folder to
override it, or to an empty string to disable the local models. Keep the folder,
Forma projects and captures outside the checkout and standard exports.
The authorized private package uses prepared runtime files only. Its
compact stages store lossless 16-bit motion deltas. The decoder also
accepts loose v9 stages.
Generate the compact replacements with `python tools/pack_opening.py SOURCE NEW_DIR`
using NumPy and zstd. Overlay these edited files on a staging copy of the
approved runtime subset. Keep the original PC stages and texture sheets.
Before delivery, extract into a clean folder and run `test_local_audio.gd`
with `--expect-opening --edited`, `test_storm_scenery.gd` and
`test_player_model.gd` with `HP2_EXPECT_PC_HARRY=1`. Verify the playtest
uses the packaged files with both library overrides unset.

The [opening scenery kit](art_source/storm/README.md) supplies the standalone
house, car and flight scenery. With local sets installed it adds window frames,
bookshop fittings and material overlays. The PC flight uses its authored
skyline. The PC Willow stage uses the gameplay origin and unit scale,
with the remake's collision, moving platforms and triggers. Both paths use the
same eight playable Willow areas and the separate boss arena. No new controls
or save conversion are needed.

Each visit loads its own cast and sets. Missing models select the standalone
scenery for that visit. Missing voice packs select the shorter
bundled script. The full PC cue order covers Privet Drive, the bedroom,
the rescue, the bookshop, the station, the flight and the crash. The supporting cast and the owl use sampled PC animation on
the original meshes. The camera and staging are newly authored. Harry uses
the same animated mesh as the playable character. Keep the stage files and
texture atlases together. Earlier libraries use different geometry and pivots.

To check the full local route with an empty save directory, run from the
repository root with Godot 4.8. Repeat with `fr_CA` and `es` for the other
installed recordings. The regular suite isolates both external libraries.

```sh
HP2_REMAKE_SAVE_DIR="$(mktemp -d)" "$GODOT4_BIN" --headless --language en \
  --path remake/game -- --run-test "$PWD/remake/tests/test_local_audio.gd" --expect-opening
```

## Build & Verify

```sh
# 1. Build and install the Rust GDExtension shared library
./remake/build_gdext.sh debug
./remake/build_gdext.sh release

# 2. Run static checks, Rust unit tests, and Godot 4.8 headless integration tests
python3 remake/tests/run_tests.py

# 3. Export a standalone Linux arm64 build and smoke-test it
/home/ubuntu/.cache/godot-4.8/Godot_v4.8-stable_linux.arm64 \
  --headless --path remake/game \
  --export-release "Linux arm64" ../exports/linux-arm64/hp2_remake.arm64

python3 remake/tests/run_tests.py --export-bin remake/exports/linux-arm64/hp2_remake.arm64
```

## Controls (Playable Prototype)

- `WASD` / Arrow Keys / Left Stick — Move
- `Space` / Gamepad `A` — Jump (with 0.12s coyote time and 0.12s jump buffer)
- Mouse / Right Stick — Orbit camera; `C` / Right-Stick Click — Recenter camera
- `Left Click` / `E` / Gamepad `X` — Cast equipped spell
- `Q` / Gamepad `RB` — Cycle equipped spell
- `Enter` / `Space` / Gamepad `A` — Skip cutscene
- `F5` — Quick-save; `Esc` / Gamepad `Start` — Pause menu
- `R` — Reset test room (`TestRoomFlipendo`)

## Localization and verification

Choose **Options → Text language** on the title screen. Automatic follows
Godot’s locale, including any `--language` override. English and Français
override that choice across restarts. This setting is independent of save
slots and selects the matching opening voice pack when installed. Missing regional keys fall back to the language, then English.

For a new text locale, add matching `ui_<locale>.json` and
`dialogue_<locale>.json` in `game/content`. Add its code and native name
to `TEXT_LOCALES` and `LANGUAGE_NAMES` in `game/app/session_manager.gd`.
Keep positional format tokens in order and retain named tokens such as
`{points}`. Keep `speaker` stable and use `speaker_name` for translated
display names. Give each subtitle its own duration in seconds.

Run these commands from the repository root.

```sh
python3 -m unittest discover -s remake/tests/release
python3 remake/tests/release/check_localization.py --strict --pseudo remake/exports/dialogue_pseudo.json
python3 remake/tests/release/clean_checkout_check.py --preset "Linux arm64"
python3 remake/tests/perf/run_perf.py --runs 5 --frames 300
```

The strict check counts the displayed speaker prefix in the 17 characters
per second limit. Its two-line estimate and literal scan are heuristics.
Check wrapping and glyphs with a rendered window. For example, on Linux
with Xvfb, set `GODOT4_BIN` to the Godot executable and run from the repository root.

```sh
HP2_REMAKE_SAVE_DIR="$(mktemp -d)" xvfb-run -a "$GODOT4_BIN" \
  --path remake/game --language fr_CA --resolution 1024x768 \
  --rendering-method gl_compatibility --audio-driver Dummy \
  -- --run-test "$PWD/remake/tests/test_locale_layout.gd"
```

Repeat at 1280×720 and with `--language en`. The pseudo-locale file is for
layout testing outside the shipping content tree.

The clean check snapshots unignored remake sources and builds them in a
temporary directory. Add `--release` to exercise the release export.
The development scan reports pending asset reviews as warnings. Run
`tests/release/scan_release.py` with `--release --export-dir DIR` from
the remake directory to enforce approvals.

The frame probe uses isolated saves and samples visits without player input.
Headless mode advances the simulation at 60 fixed steps per simulated second
and measures elapsed wall time. A dash in the static memory column means
the engine did not report usage. Use `--windowed --resolution 1920x1080`
on target hardware for rendered measurements. Long windows that cross a
scene transition fail the check. Reports live under `remake/exports/perf/`.

## Local PC audio

The game looks for `hp2-remake/audio-v1` under Godot’s OS data directory
(`~/.local/share` on Linux by default). Set `HP2_REMAKE_AUDIO_DIR` to an
absolute library directory to override it. Set it to an empty string to
exercise the silent prototype with bundled fallback subtitles. No retail
media is required to build or export.

To prepare a fresh external library, use Python 3 and PyAV 16 with FFmpeg.
Use the verified extracted PC data directory containing `System`, `Sounds`
and `Music`. The optional French and Spanish arguments supply the matching
local text files for those language packs. Keep all inputs and output outside
the checkout. Run from the repository root.

```sh
python3 remake/tools/prepare_audio.py "$PRIVATE_RETAIL_ROOT" "$HOME/.local/share/hp2-remake/audio-v1" \
  --french "$FRENCH_DIALOG_FILE" --spanish "$SPANISH_DIALOG_FILE"
```

The tool reads version 79 packages, converts XA and PCM clips to WAV, and
rewrites the Ogg containers to remove invalid legacy comments. It verifies
the compressed music packets byte for byte. Only the offline conversion
step needs PyAV. The library includes private localized text.

New Game uses the local language of the text selection for voiced opening
sequences. Automatic follows the system locale, including Spanish for the
opening when available. Spanish menus are still unavailable. If a clip or
subtitle entry is missing, that sequence uses the bundled prototype script.
Changing language has no effect on saves. The remaining campaign sequences
still need cue mapping.

Run the optional library test with a disposable save directory. Repeat with
`fr_CA` and `es` when the corresponding voices are installed. The normal
test runner disables external audio to verify the fallback path.

```sh
HP2_REMAKE_SAVE_DIR="$(mktemp -d)" "$GODOT4_BIN" --headless --language en \
  --path remake/game -- --run-test "$PWD/remake/tests/test_local_audio.gd"
```
