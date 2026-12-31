# Adv1Willow · One-to-One Level Blueprint

**Reference package:** `Maps/Adv1Willow.unr` (verified 2002 PC retail edition, playable region `X < 5000`; the `X > 9000` duplicate is the `00020FlyingFordEnd` cutscene stage).
**Coordinate conversion:** Non-mirrored 1-to-1 mapping at `0.021 m / UU`, normalized vertically to main courtyard ground `Z = -512`:
- `Godot X = UE X * 0.021` (East `+X`, West `-X`)
- `Godot Y = (UE Z + 512) * 0.021` (Up `+Y`, courtyard floor = `0.0 m`)
- `Godot Z = UE Y * 0.021` (North `+Z`, South `-Z`)

The private playtest derives static collision from the visible playable courtyard.
It excludes the distant crash set, masked foliage and the closed copies of the
Lumos walls and ledge. The interactive movers provide their own collision.
The standalone build keeps the procedural courtyard and its colliders.

Crossing Gate 2 at `Trigger7` (PC X 213, Y −2952) fires `LoadGroundsHub`.
The remake loads `Grounds_hub` here. The PC destination is `Grounds_Night`.
The position of the remote level-change actor is outside the walkable exit.

## Structural & Gameplay Template Policy

Every remade map and dungeon in `remake/` MUST use its corresponding original retail `.unr` map as a **one-to-one architectural and gameplay template**:
- Preserve every room, corridor, elevation change, pit, ledge, secret alcove, door, mover, trigger, hazard, collectible, save point, and progression lock.
- Author all environment geometry, lighting, atmosphere, and props cleanly inside `remake/game/` without runtime dependence on `original/` or raw retail packages.

## Section-by-Section Layout (`Adv1Willow`)

| # | Section | UE Bounds (`X`, `Y`, `Z`) | Godot Bounds (`X`, `Z`, `Y`) | Key Gameplay Elements |
| --- | --- | --- | --- | --- |
| 1 | **Circular Whomping Willow Courtyard** | `X [-1280..1344]`, `Y [-1152..1344]`, `Z -512` | `R ≈ 27 m`, `Y = 0.0 m` | Spawn `(17.3, 0.05, 4.66)` after arrival crash cutscene. Towering Whomping Willow `(4.2, 0, 0.31)` holding Ron `(4.96, 7.39, -4.10)` and crashed Ford Anglia `(-1.47, 13.6, -7.57)`. Three sweeping Whomping Root hazard clusters dividing East/West/South sectors. |
| 2 | **Alohomora Chest Pit & Gargoyle #1** | `X [-1152..-192]`, `Y [1312..1920]`, `Z -640..-512` | `X [-24.2..-4.0]`, `Z [27.6..40.3]`, `Y [-2.69..0.0]` | North archway with one-way closing bars (`Block01`), 6 stone steps down into pit (`Y = -2.69 m`), `ChestWood4` (Alohomora → 4 beans), two climbable low ledges (`+1.34 m` each) West, `gargoyle4` (Lumos) dispelling `FirstLumosGargoyleWall` (`Mover38`). |
| 3 | **Save Book #1, Dragon Fountain & Flipendo Luggage** | `X [-2064..-900]`, `Y [-128..1704]`, `Z -512..-352` | `X [-43.3..-18.9]`, `Z [-2.7..35.8]`, `Y [0.0..3.36]` | One-way bars (`Block02`), `SavePoint0` (Save Book #1), octagonal Dragon Fountain (`StatueDragon1` + 4 `Dragonhead`s; Flipendo rotates dragon & spawns 2 beans), West corridor (`LuggageAreaBacktrackBlocker`), `FlipendoLuggage` (`Mover41`) pushed `-256 UU` (`-5.38 m` in Z) to climb onto West Overlook Ledge (`Y = +3.36 m`), dropping into South Courtyard. |
| 4 | **South Alcove (Secret #1) & Freeing Ron** | `X [-582..434]`, `Y [-1712..-986]`, `Z -512` | `X [-12.2..9.1]`, `Z [-36.0..-20.7]`, `Y = 0.0` | `ChestWood6` (Alohomora → Chocolate Frog), `Secret01door` (Alohomora secret wall with light rays) revealing Secret Area #1 + `ChestWood5` (4 beans). South Willow approach activates `SaveRon` sensitive branch knot; Flipendo frees Ron, launches the Ford Anglia away, and opens `RonGate` (`Mover17`) on the East wall. |
| 5 | **East Lumos Ledge & Save Book #2** | `X [1344..1856]`, `Y [-960..-192]`, `Z -512..-352` | `X [28.2..39.0]`, `Z [-20.2..-4.0]`, `Y [0.0..3.36]` | Through `RonGate` (one-way bars `Block04`), `gargoyle3` (Lumos) materializes `LumosLedge` (`Mover24`, `Y = +1.34 m`) to climb up to `SavePoint1` (Save Book #2, `Y = +3.36 m`), with `Block03` rising behind. |
| 6 | **Circular Jump & Flipendo Block Arena** | `X [960..2368]`, `Y [-2112..-960]`, `Z -512..-352` | `X [20.2..49.7]`, `Z [-44.4..-20.2]`, `Y [0.0..3.36]` | Sunken octagonal stone pit (`Y = 0.0 m`) surrounded by raised perimeter jumping ledges (`Y = +3.36 m`) holding 6 jelly beans and 1 Chocolate Frog. Tall pushable Flipendo Block (`GridMover1`) in center pit pushes East so Harry can climb onto the East Exit Ledge (`Y = +3.36 m`). |
| 7 | **East Corridor, Gargoyle #3 & Rising Staircase** | `X [2112..2880]`, `Y [-2912..-1408]`, `Z -512..-256` | `X [44.4..60.5]`, `Z [-61.2..-29.6]`, `Y [0.0..5.38]` | Drop from East Ledge to mossy corridor (`Y = 0.0 m`), `gargoyle2` (Lumos) dispels `LumosDoor01` (`Mover1`), Flipendo wall button (`Mover23`) triggers 16 sequential rising stone steps (`Mover2..34`) climbing West from `Y = 0.0 m` to `Y = +5.38 m`. |
| 8 | **Upper Courtyard, Secret #2, Wizard Card & Exit** | `X [-128..2112]`, `Y [-3712..-2496]`, `Z -256..-224` | `X [-2.7..44.4]`, `Z [-77.9..-52.4]`, `Y [5.38..6.05]` | South branch: `Secret02` (Alohomora gate `Mover19` → Secret Area #2 + `ChestWood2`, 4 beans). West auto-gate `Gate1` (`Mover4`) into Wizard Card Courtyard with two Dragonhead water basins, two Knights, and Bronze Wizard Card `WCStarkey` (**Hesper Starkey**). West auto-gate `Gate2` (`Mover3`) into Exit Courtyard (`LoadGroundsHub` → onward to Hogwarts). |

## Verified Collectibles & Secrets Inventory

- **Loose Jelly Beans:** 6 reachable on the Jump Arena ledges. Three additional placements are beyond the north-east wall in the prepared map. The continuous route collects 20 beans including the chests and fountain.
- **Wood Chests (Alohomora):** 4 (`ChestWood4` = 4 beans, `ChestWood6` = Chocolate Frog, `ChestWood5` in Secret #1 = 4 beans, `ChestWood2` in Secret #2 = 4 beans)
- **Bonus Fountain Beans (Flipendo):** 2 (`FountainDragonBeans`)
- **Loose Chocolate Frog:** 1 (Jump Arena South ledge)
- **Secret Areas:** 2 (`Secret01door`, `Secret02`)
- **Save Books:** 2 (`SavePoint0` West courtyard, `SavePoint1` East ledge)
- **Wizard Card:** 1 Bronze (`WCStarkey` — Hesper Starkey)
