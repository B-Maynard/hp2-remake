# Map and visit ledger

The [master plan](../MASTER_PLAN.md) requires a separate retail comparison for each visit and story state. The tables describe the [prototype catalog](../game/content/visits.json). The private `map_digests.json` records names, sizes and SHA-256 digests from the supplied PC data. Scene mappings remain provisional. The opening fixture supplies four route expectations. No verified retail run is available.

| Metric | Count |
| --- | --- |
| Indexed packages | 42 of 42 passed the retail inventory check |
| Registered prototype scenes | 24 including one technical room |
| Independently matched visits | 0 of an unknown retail total |

## Level comparison checklist

1. Record the edition, package identity, entrance, story flags and visit ID. Account for multiple visits to one package and multiple scenes within one visit. Document support packages separately.
2. Establish one coordinate conversion for the map with fixed landmarks. Compare floor plans, heights, slopes, door clearances, platforms and collision bounds. Record measurement precision before comparison. Never rescale individual rooms to fit.
3. Check both directions for missing and extra connections, objects, spawns and triggers. Compare locations, counts, facing, activation bounds and state changes. Pair views from the same position, direction and field of view.
4. Replay required and optional routes with ordinary controls. Test locked paths, secrets, death, retry, return travel and save/reload. Compare events, rewards and [dialogue](dialogue_ledger.md) in order.
5. Record the run ID, build, reviewer and discrepancies. Require an independent repeat with no unexplained differences before marking a visit matched. Keep source files, saves, measurements containing private data and captures outside Git and exports.

## Built visits (M1–M3)

| Visit ID | Package ID & Digest | Role | Prerequisites | Entrance | Exits | Return / Failure | Checkpoints | Godot Scene | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `TestRoomFlipendo` | N/A (remake-only) | Technical trial room (M1) | None | Spawn pad | Locked north exit door | Room reset (`R`) | N/A | `res://worlds/test_room/flipendo_test_room.tscn` | `built` (automated tests passing) |
| `Startup` | `Maps/startup.unr` | Title menu & 6-slot profile selector | App launch | Boot handoff | `PrivetDr` (New Game), saved visit (Load), app exit | Return to title on cancel/quit | None | `res://worlds/startup/startup_menu.tscn` | `built` (automated tests passing) |
| `PrivetDr` | `Maps/PrivetDr.unr` | Opening story cutscene & control handoff | New Game slot selected | Intro sequence start | `FlyingFordCutScene` | Skip completes sequence cleanly | None | `res://worlds/privet_dr/privet_dr.tscn` | `built` (automated tests passing) |
| `FlyingFordCutScene` | `Maps/FlyingFordCutScene.unr` | Intermediate travel sequence | `PrivetDr` completed/skipped | Travel sequence start | `Adv1Willow` | Skip completes sequence cleanly | None | `res://worlds/flying_ford/flying_ford_cutscene.tscn` | `built` (automated tests passing) |
| `Adv1Willow` | `Maps/Adv1Willow.unr` | Whomping Willow opening adventure (8 sections: courtyard, Alohomora chest pit, 3 Lumos gargoyles, Dragon fountain, Flipendo luggage & block arena, 2 Save Books, 2 Secrets, Ron rescue, 16-step rising staircase, Hesper Starkey Bronze Wizard Card) | `FlyingFordCutScene` completed/skipped | Arrival cutscene → courtyard spawn | `Grounds_hub` (cross Gate 2) | Save Books #1 & #2 + checkpoint reload | Arrival, Save Book #1, Save Book #2, post-rescue | `res://worlds/adv1_willow/adv1_willow.tscn` | `built` (continuous traversal tested, see [adv1_willow_layout.md](adv1_willow_layout.md)) |
| `WillowBoss` | Pending retail reconciliation | Multi-phase Whomping Willow boss encounter (M3) | Courtyard gate unlocked | Boss clearing spawn | `Entryhall_hub` (single victory transition) | Phase-boundary retry preserving unlocks | Phase 1–3 boundaries | `res://worlds/adv1_willow/willow_boss.tscn` | `built` (automated tests passing) |
| `Entryhall_hub` | `Maps/Entryhall_hub.unr` | Central Hogwarts hub (modular `RoomKit`, M3) | `WillowBoss` defeated | Main hall entrance | `LessonRictusempra`, `ChallengeRictusempra` (gated on Rictusempra), `Duel01`, `QuidditchPractice`, `Adv1Willow`, `Grandstaircase_hub`, `Grounds_hub`, `GreatHall_G`, `BasiliskBoss` | Hub respawn / save | Hub save point | `res://worlds/entryhall_hub/entryhall_hub.tscn` | `built` (automated tests passing) |
| `LessonRictusempra` | Pending retail reconciliation | Rictusempra spell-tracing lesson (M3) | Hub access | Classroom camera | `ChallengeRictusempra`, `Entryhall_hub` | Retry lesson prompts | Lesson pass flag | `res://worlds/lessons/lesson_rictusempra.tscn` | `built` (automated tests passing) |
| `ChallengeRictusempra` | Pending retail reconciliation | Timed Rictusempra star challenge (modular `RoomKit`, M3) | `Rictusempra` learned | Challenge entrance | `Entryhall_hub` (finish portal) | Retry challenge timer | One-time house points | `res://worlds/challenges/challenge_rictusempra.tscn` | `built` (automated tests passing) |
| `Duel01` | `Maps/Duel01.unr` | Early Dueling Club prototype (M3) | Hub access | Dueling stage | `Entryhall_hub` | Rematch | One-time victory house points | `res://worlds/duel/duel_01.tscn` | `built` (automated tests passing) |
| `QuidditchPractice` | Pending retail reconciliation | Early Quidditch flight & Snitch chase prototype (M3) | Hub access | Pitch aerial start | `Entryhall_hub` | Restart flight | One-time Snitch house points | `res://worlds/quidditch/quidditch_practice.tscn` | `built` (automated tests passing) |

## Built visits (M4)

All thirteen scenes await package mapping and retail comparison.

| Visit ID | Godot scene |
| --- | --- |
| `Grandstaircase_hub` | `res://worlds/hubs/grandstaircase_hub.tscn` |
| `Grounds_hub` | `res://worlds/hubs/grounds_hub.tscn` |
| `GreatHall_G` | `res://worlds/hubs/great_hall.tscn` |
| `LessonSkurge` | `res://worlds/lessons/lesson_skurge.tscn` |
| `ChallengeSkurge` | `res://worlds/challenges/challenge_skurge.tscn` |
| `LessonDiffindo` | `res://worlds/lessons/lesson_diffindo.tscn` |
| `ChallengeDiffindo` | `res://worlds/challenges/challenge_diffindo.tscn` |
| `LessonSpongify` | `res://worlds/lessons/lesson_spongify.tscn` |
| `ChallengeSpongify` | `res://worlds/challenges/challenge_spongify.tscn` |
| `BeanBonusRoom` | `res://worlds/bonus/bean_bonus_room.tscn` |
| `SlytherinInfiltration` | `res://worlds/stealth/slytherin_infiltration.tscn` |
| `AragogBoss` | `res://worlds/bosses/aragog_boss.tscn` |
| `BasiliskBoss` | `res://worlds/bosses/basilisk_boss.tscn` |
