# Remake character remasters

Read the root guide, [master plan](MASTER_PLAN.md), [playtest instructions](README.md) and [asset ledger](specs/assets.md) first. Paths below are relative to `remake/` unless specified. Keep the remake independent of `original/`. Read its handbook before any reference work there. Keep the two projects' code, data, builds and saves separate. Do not commit, push or redistribute private media.

## Goal and boundaries

Use the supplied, verified PC character as the reference and editable starting mesh. Preserve proportions, personality, garment colours, insignia, silhouette, motion timing and story role. Keep an untouched PC variant next to each edited one. Improve the mesh itself, including its UVs, deformation and paint. Build new detail into the surface or stitch it to a real boundary. Avoid floating hair pieces, shoes, sleeve covers, badges, face shells or other props glued over problems.

The game defaults to the PC variant. Launch with `-- --edited` for remasters. F8 changes the whole active cast in place. Keep the current animation phase, jaw, seated state, collision capsule, controller, targeting and spell origin stable. Keep the standard build functional without private data.

## Locate and isolate the work

1. On Linux, the active library is normally `$HOME/.local/share/hp2-remake/opening-v9`. Check `HP2_REMAKE_OPENING_DIR`, then the paths in `game/presentation/opening/harry.gd`. Resolve symlinks before changing anything. An empty override disables external models. A packaged game checks `media/opening-v9` next to the architecture directory.
2. Use an absolute, private working directory outside the checkout. Copy the last good stage library to a fresh candidate. Preserve the known-good files and Forma revision for rollback. A hard-linked copy shares its contents until a file is replaced. Use independent copies or write new files and atomically rename them. Never truncate a shared file.
3. The local authoring workspace used for these models lives under the private artifact directory in `opening/heritage/`. Locate it by resolving the library link and walking up to `heritage`. Look for the private inventory and verification report in the artifact directory. Verify the supplied input set before a reference run. Inventory integrity alone does not authenticate original media. If only a packaged library is available, it supports runtime review. Recover the supplied mesh, rig, source maps, clip data and editable Forma project before reauthoring animation.
4. Keep raw packages, keys, machine-specific paths, authoring sessions, captures and saves out of Git and exports. Only include authorized prepared runtime assets in the user's private playtest. Use fresh save directories. Never restart the live JAAW instance.

A typical local test setup from this directory is

```bash
export REMAKE="$PWD"
export GODOT4_BIN=/absolute/path/to/godot
export HP2_REMAKE_OPENING_DIR=/absolute/path/to/candidate/stage
export HP2_REMAKE_SAVE_DIR="$(mktemp -d)"
./build_gdext.sh debug
"$GODOT4_BIN" --headless --path game --import
```

Use the project version of Godot and its matching export templates. The current baseline is Godot 4.8 with the Rust GDExtension. If the extension is already current, asset-only changes can be reviewed directly.

## Private authoring recipes

These are local working files, outside the repository. Check which ones exist before relying on them. The runtime does not invoke Python, Node or Forma.

| Location under `heritage/` | Purpose |
| --- | --- |
| `read.py`, `pose.py`, `bake.py`, `fingers.py`, `encode.py` | Read the supplied geometry, UV wedges, skeleton and clips, evaluate motion, compute normals and write stages |
| `tailor/`, `fit/` | Harry's clothing and the earlier trio work, including Hermione and Ron |
| `cast10/` | Dobby and Lockhart, plus the initial student pass |
| `cast11/` | Draco, Fred and George. See `base.py`, `design.py`, `arms.py`, `clothes.py`, `cowl.py`, `hair.py`, `knit.py`, `atlas.gd`, `forma.mjs`, `pack.py` and `go` |
| `ron11/` | Ron's corrected hood. This recipe shares the candidate stage directory with `cast11/` |

Work in a new sibling recipe. Inspect its paths and output names before running it. The scripts contain character-specific selections, source indices, dimensions, bone numbers, project IDs and temporary cache paths. A renamed student script cannot infer a new character's anatomy. Preserve the previous recipe and its protected inputs. For a future reproducible pass, record the source IDs, dependencies, clip list, texture provenance, Forma project and revision, and private output location.

Use a Python environment with NumPy, SciPy and Pillow. Run from the private `heritage/` folder with that folder and the artifact root on `PYTHONPATH`. The current helper calls Python to produce the candidate, runs the Forma MCP client through Node with `tsx`, then packs the checked mesh. `O` points to `heritage/`, `F` to the installed Forma workspace containing `scripts/client.ts`. Configure `PORT` and `DATA_DIR` for the dedicated local Forma instance. Keep credentials private. Recreate any missing volatile motion caches with the matching recipe's `base.py`. Check the input clip names and sample rates first. The initial extraction utilities can overwrite existing maps.

For orientation, these are the steps used for an existing student recipe. Review and redirect the outputs to the new candidate before running them.

```bash
cd "$O"
export PYTHONPATH="$O:$O/../..:${PYTHONPATH:-}"
mkdir -p /dev/shm/pc-cast
python cast11/base.py Fred
"$GODOT4_BIN" --headless --path "$REMAKE/game" --script "$O/cast11/atlas.gd"
bash cast11/go Fred
```

The atlas script expects the previous base sheets and approved swatches and writes all three student sheets. Run it only when repacking those maps. Stage writing follows the recipe's own output path, independently of the game's environment override.

## Inspect, edit and bake

1. Record original point and unique triangle counts, bounds, pivot, parts in order, mask flags, texture dimensions, UV islands, bone hierarchy and every clip's start, length and duration. Examine the PC model front, side and back in motion. Mark the eye line, nose, mouth, hairline, neckline, shoulders, wrists, waist, ankles and floor. Inspect the atlas at full size. Some apparently separate patterns are halves of one image split at the texture border.
2. Maintain point indices separately from per-corner UVs. Convert source forward, lateral, up to Godot lateral, up, forward at 0.021 metres per unit. Reverse triangle winding and the corresponding UV corners together when crossing the Forma convention. Check one asymmetric landmark. Deduplicate opposite-winding copies when rendering double-sided. Also inspect coincident surfaces with different indices. Confirm how they move before merging or removing them. Distinct UV seams, separate garments, lip interiors and mirrored skin can share positions.
3. Bake the original clips first. Store rest separately from playback. The current characters use 16 samples per second with original clip durations. Keep the original loop treatment and the same in-place root correction on locomotion. Record bone transforms and jaw-open deltas. Match the base clip dictionary exactly. Use each character's own tracks. Fred and George each have only idle in this slice.
4. Subdivide selectively. The current student pass uses two midpoint levels with shared edge points and separate UV interpolation per triangle. Apply the same interpolation weights to every pose and jaw delta. Smooth by region, preserving seams, sharp folds and facial landmarks. Apply sculpt offsets in the relevant bone's moving frame. Added points need a position for every sample. A new cut through an animated edge must use the same interpolation fraction in every frame. Preserve jaw weights for any lip cuts.
5. Use **Forma MCP** for the model work. For a new project import the source mesh through `model_batch` with `primitive.mesh`. Save the target ID. For revisions, query the existing target with `mesh_query`, use its current version with `source.set` on the same node, then check the returned bounds and counts. Inspect the edited geometry and compare paged vertices, faces and UVs with the candidate. Keep geometry and motion in the same point order. Refresh the version if another edit intervened. Never overwrite an unrelated target. Save a recoverable revision and record its identifier.
6. Recalculate normals per pose after all edits. Verify finite coordinates, valid indices, winding, surface names, animation lengths, foot height and arm reach. Check the actual posed mesh at the start, middle, maximum bend and end of each motion. Inspect idle loops across the wrap. Compare the exported result with the source in the game.

## Sculpting and painting checks

- **Face and hair.** Check the brow, bridge, tip, nostrils, cheeks, lips and chin in profile and three-quarter view. Smooth the nose across several rings, retaining projection. Check the expression with the jaw moving. Fit eye and lip UVs to the actual painted landmarks. For hair, follow the scalp, open a small root in the source, bridge to a tapered lock and carry the tips with the head. Avoid spikes and repeated comb-like strips.
- **Hands.** Locate each wrist, thumb and finger axis independently. Preserve working fingers and their motion, particularly Dobby's. For mitten hands, remove the old cap, order the cuff boundary, join it to the wrist and palm, and connect fingers through shared webbing. Inspect both hands and the thumb saddle at rest and under flexion. Keep the lining inside the cuff and the hand clear of it.
- **Clothing.** Identify the actual garment boundaries in both geometry and UV space. Preserve a continuous chest. Turn the knit under only at its lower hem. Layer the robe above the shirt, the shirt over the waistband, and trousers over shoes. Taper facings at joins. Avoid raising interior diagonal triangle edges. Check cuffs and fabric at the seat, knees and ankles while posed.
- **Hoods.** Anchor at the neckline, drape the centre and sides from the moving spine and shoulders, turn the rim and return the lining. Keep the inner surface clear of the animated back panel from the first row onward. Test the collar from behind and both sides. Use a continuous fabric island away from crests and trim. Secondary motion is baked per clip. It cannot dynamically collide with scenery.
- **Hems and legs.** Check for overlapping thigh faces even if the point IDs differ. On both twins an extra set of inner-leg faces separated during smoothing. Remove the redundant faces before subdivision. Preserve the spacing and order of the final several rows of a robe. Moving only its last row can fold the trim over its neighbours. Verify the inside and outside of the hem, including the corners.
- **Maps.** Use the imagegen skill with the supplied maps as references for repaints. Preserve aspect ratio, crops, island alignment, palette and material identity. Check painted details against the original at gameplay distance. Use separate, uninterrupted swatches for distorted lettering, vertical ribs and crests. Pack them alongside existing islands with safe margins for filtering. Split triangles at material boundaries and remap UVs on the mesh. Do not span unrelated islands with a triangle. Keep matching mesh and map revisions together.
- **Student-specific checks.** Draco has a warm brown vertically ribbed jumper and collar, green trim and a silver snake. Fred wears a blue F and George a green G. They share `Fred0.hd.png` for the face and body and have distinct `Fred1.hd.png` and `George1.hd.png` sheets. Check both initials, both lion crests and the adjacent lapels. The three updated uniform sheets are 1881 × 1254. Their UVs address the original square plus a right-hand strip of 627-pixel swatches.

## Stage format and game integration

- Keep `Name.stage` unchanged. Write `NameEdit.stage` beside it. Use the same part names and order, embedded source maps, mask flags and clip dictionary. External `Name0.hd.png`, `Name1.hd.png` and subsequent sheets are loaded by part name on the edited variant. Keep Harry's glasses mask shared. The loader can fall back to embedded paint. For repacked UVs the matching HD sheet is essential, so verify its presence and dimensions explicitly.
- See `game/presentation/opening/archive.gd` and `retail.gdshader`. A stage begins with a four-byte little-endian header length, JSON, then binary spans relative to the payload. Parts hold triangle-corner positions, normals, UVs, lookups and encoded maps. The motion buffer consists of half-float RGBA planes for positions, normals and jaw deltas in that order. Each plane spans all frames. The first lookup component selects the animated point. Edited surfaces encode twice the material category plus occlusion in the second component. The runtime flattens wide poses across rows of up to 8192 texels. Check the packed height limit as well. Point count alone is not a quality target.
- Add each new pair to `harry.gd` in `HarryModel.CAST`. Use `library.gd` for placement and the matching scene director for staging. Reuse the actor, material overrides and animation clock on F8. Reserve any old shared atlas slots so PC references still use original paint. Never let the edited mesh poison the original texture cache.
- In `compare.gd` add the original point groups to `FOCUS` in cast order for right hand, left hand, back, waist and ankle. Add face and body framing in `FRAMING`. Check the tallest gesture and lowest crouch with the letterbox visible. Add clip labels to both `game/content/ui_en.json` and `ui_fr.json`. Preserve the source spelling of clip keys. A lowercase character argument selects the pair.

## Test in the actual game

From `remake/`, set the absolute candidate and save paths above. Run the cast test with the original selection as the starting point. Run the audio test with the prepared audio library. The save and reload tests must share one fresh save directory.

```bash
export HP2_EXPECT_PC_HARRY=1
run_remake_check() {
    local test_file="$PWD/tests/test_$1.gd"
    shift
    "$GODOT4_BIN" --headless --path game --language en -- --run-test "$test_file" "$@"
}
run_remake_check pc_cast
run_remake_check player_model
run_remake_check local_audio --expect-opening
export HP2_REMAKE_SAVE_DIR="$(mktemp -d)"
run_remake_check opening_slice_save
run_remake_check opening_slice_reload
"$GODOT4_BIN" --path game -- --compare-harry --draco
"$GODOT4_BIN" --path game -- --edited
```

- Check the exit status, `TEST_PASS` lines and error log for each test. Confirm part names, dimensions and references to the matching texture in the running game. A successful loader can still show a low-resolution fallback. Add coverage in `tests/test_pc_cast.gd` for a new packing rule or shared map.
- Compare the PC model on the left with the edit on the right. Use Tab to cycle characters, both arrow keys for motions and Space to pause. Drag to orbit and scroll to zoom. Try F for the face, H for both hands, B for the back, C for clothing and 1–3 for shading. Inspect the full silhouette, profile, front, rear, both three-quarter views, collar from above, hem from below and feet. Look for seams in textured mode and intersecting or stretched triangles in the other modes. Check neighbouring characters when changing shared code or sheets.
- Use a real renderer for visual review. On a displayless Linux machine run the viewer or an external test script with `xvfb-run -a`, `--rendering-method gl_compatibility`, a fixed resolution and `--fixed-fps 30`. For reproducible captures select the pair, sample the pose, await a process frame and `RenderingServer.frame_post_draw`, then save the viewport to private scratch space. Inspect the images. Repeat after each correction. Headless tests alone cannot show a clipped letter, torn hem or bad nose profile.
- Play the opening with the edited cast through the Willow checkpoint. Check faces in dialogue, hands near props, eyelines, foot contact and clearance against the environment. Check the twins seated in the rescue car and Draco in the bookshop. Toggle F8 while moving and seated. Verify no jump in playback or placement. Check the player in motion, spellcasting, saving and reloading. Record which scenes, motions and platforms were visually reviewed and which had automated coverage only.

## Promote and package

1. Update `specs/assets.md` with counts, Forma revision, map and clip counts, shared sheets, provenance and status. Document new controls and paths in `README.md`. Keep private source artwork, scripts, version IDs and regeneration notes with the private authoring project. Compare the candidate against the last library. Only intended files should differ.
2. For a private Linux test, use matching export templates and a release GDExtension for each target. Review the presets first. If a target is missing, create a matching preset in a separate staging copy. Keep the normal project export free of private data. Asset-only updates may reuse a verified matching executable and PCK. Re-export when game code changes.
3. In the authorized private package, put the binary, PCK and native extension in the architecture directory. Keep the prepared runtime subset in sibling `media/opening-v9` and approved audio in `media/audio-v1`. Include launchers, usage notes, notices and SHA256SUMS. Ensure launchers resolve relative to their own location, preserve arguments and choose the correct architecture. Check that any staging links became real files in the archive. Exclude raw inputs, Forma data, unrelated audio, captures, personal paths and saves.
4. Extract each finished archive into a clean path containing spaces. Verify `sha256sum -c SHA256SUMS`. Use a clean HOME and XDG directories, unset both media overrides, set a fresh save directory and run the tests against `./Play.sh` in place of the editor command. Boot the character shortcuts and `./Edited.sh`. Verify the packaged game actually loads the revised artwork. State when a target was tested under emulation.
5. After validation, promote the complete candidate library together. For a symlink install, check its existing target and atomically replace the link. Keep the previous library for rollback. If a defect appears, restore the previous matching set and diagnose the mesh, map and runtime separately. Never overwrite a real directory with a link.
