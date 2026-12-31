# Opening scenery

The [scenery script](../../game/presentation/storm/scenery.gd) places 28 original
modules from Forma project `storm-1798687574055`, revision 1. The exported
library has 84 mesh surfaces, 23,529 triangles and no animation clips. Forma
reported zero validation errors and zero warnings. The modules share an origin
for individual placement. Opening the entire GLB shows the pieces superimposed.

## Rebuild

1. Import the default export of `kit.mjs` in Node. Submit the operations together
   using Forma MCP `model_batch` in a fresh project. Keep the node and finish names
   intact. The recipe shares the millimetre-based helpers in
   [masonry.mjs](../cloister/masonry.mjs). The exported axes are +Y up and +Z
   toward the room.
2. Run `asset_export` on that revision. Check the validation result and replace
   `game/presentation/models/storm.glb` with the verified GLB.
3. From `remake`, run `node art_source/storm/tiles.mjs` with Node 22.2 or later.
   It bakes eight seamless 512 × 512 data maps from periodic noise and analytic
   profiles. The red, green and blue channels store pigment, height and
   weathering. Keep linear sampling, lossless compression and mipmaps enabled.
4. Run Godot 4.8 with `--headless --path game --import`. Check
   `tests/test_storm_scenery.gd` once with an empty `HP2_REMAKE_OPENING_DIR` and
   once with the optional local stage library. Use separate scratch save directories.

## Placement and review

The street and flight scenes have standalone and local-library paths. The
latter applies detail over the existing paint, using the original UVs on
animated surfaces. The set pieces attach to the street or moving terrain.
The open bedroom window stays clear. The shorter dialogue route skips several
interior shots.

The playable courtyard batches wall details per section. Movers, lids, the
canopy, the trapped figure and the car retain separate pivots. The boss arena
uses the same tree at a smaller scale. Collision, interaction volumes and
progression stay in the world scripts. Review the stairwell in both states,
the courtyard before and after the rescue, and the glowing boss target in all
three phases. Keep local stage files, saves and review images outside the project.
