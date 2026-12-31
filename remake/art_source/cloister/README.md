# Star Cloister

The Entry Hall uses this original Gothic interior study. The prototype supplies
the 29 m clear span, 7 m spring line and trigger positions. These dimensions
have no retail sign-off. The meshes contain no retail data.

## Authoring

Import the default export from `kit.mjs` in Node. Send that operations array
to Forma MCP's `model_batch` in a fresh empty project. `masonry.mjs` converts
millimetres to metres and batches geometry by finish. The seeded variations
in stone courses, paving and candle heights are repeatable. `carving.mjs`
builds the rosettes, hinges, blind arcade, mosaic and runner decoration.
`reliquary.mjs` builds the hourglass assembly. `heraldry.mjs` builds the
shared curved shield and four original animal reliefs. Each layer uses a
closed contour of straight segments and Bézier curves in shield coordinates.
The enamel sits at 493 mm along +Z and the raised figures face the room. Use `asset_export`
on the resulting revision and check the GLB validation report before replacing
`game/presentation/models/star_cloister.glb`.

The current GLB comes from Forma project `star-cloister-11`, revision 1.
It has 145,315 triangles and 118 surfaces before instancing. Forma verified
the export with zero errors or warnings. The groups share the origin for
placement as individual parts. Opening the GLB alone shows them superimposed.

## Assembly

[The hall script](../../game/worlds/entryhall_hub/star_cloister.gd) places the groups.
Keep the part and finish names stable. Y is up and the wall face points along +Z.

| Parts | Placement |
| --- | --- |
| Ashlar, Window | 5.8 m wide wall module and optional projecting tracery |
| Pier, Lamp | 7 m clustered pier and lantern offset 0.43 m toward the room |
| Paving | 5.8 m square with 8 × 8 cut flags, top at or just below zero |
| Vault, Beam | Turn vault 180° about X at the spring line. Beams span 29 m. Shared normals follow the curve of each web and rib. Godot blends the stone texture in world space |
| Wheel, Candles | Place together with one origin below a beam |
| Gateway, Pennon | Align to the inside face of each portal. Tint the light and velvet independently |
| Runner, Dais, Mosaic | Center aisle, 8.5 × 4.5 m landing and star inlay at 1.2 m |
| Hourglass | 3.705 m counter with fluted plinth, bronze canopy, clear glass and separate jewel meshes |
| Lion, Serpent, Eagle, Badger | Instance one badge per counter at its local origin |

The four displays show static jewel levels. The red, green, blue and amber
accents are instance materials on the stones and enamel. The glass uses a
[view-dependent shader](../../game/presentation/materials/blown_glass.gdshader)
that approximates window and candle reflections. The bare GLB has an opaque
glass placeholder. Preview the assembled kit in the Godot Entry Hall.
The north wall's inner two sconces sit higher to clear the canopy finials.

Godot supplies the shared stone albedo and normal textures from FastNoiseLite,
the colored glass accents and the lights. The GLB is visual only. Wall trim
and piers can project inside the box colliders. The four corner colliders,
landing, door volumes and floor use the existing prototype dimensions.
Run `python3 remake/tests/run_tests.py` from the repository root after reimport.
