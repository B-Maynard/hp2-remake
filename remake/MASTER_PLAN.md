# Chamber of Secrets PC remake • Master plan

**Planning baseline · 29 December 2026 · Godot 4.8 proposed**

**Write the remake from scratch in Godot.** The existing code in `original/` is for reference only. Match the selected 2002 PC release level for level and line for line. Modernize presentation and controls within those constraints.

### Implementation rules

- Read the existing source, run the reference player and consult its tests to understand what players can do. Record those observations in plain language, including the goal, choices, constraints, outcome and any friction.
- Write all remake gameplay, tools and tests independently. Do not copy, translate, port, wrap, link or generate code from the existing implementation, scripts, fixtures or compatibility metadata. Keep reference tools confined to reference work.
- Design new scenes, components, data structures and algorithms around the gameplay goals. The original class hierarchy, callback order, physics formulas and engine limitations impose no design requirements.
- Review each change for code reuse and dependencies. Build, test and export the remake with `original/` unavailable. Review source changes separately because a standalone build alone cannot detect copied code.

### First playable milestone

 The first milestone a player should be able to judge is **New Game through the first controllable Willow checkpoint, followed by a successful save, quit and reload**. The first production decision comes earlier, when movement and targeting feel right on simple geometry.

This is a scope and verification plan. The checkout supplies source, tests and derived retail metadata. The Godot prototype has 24 registered visits. The supplied PC data passed the retail inventory checks. Independent media authentication, reference runs and asset approvals remain open.

## 1. Match the original levels and dialogue

**Level acceptance requires a one-to-one match.** Preserve each room’s dimensions, elevation, orientation, connections, collision, sightlines and traversal distances. Preserve the locations and behavior of entrances, exits, hazards, encounters, puzzle objects, secrets, collectibles, triggers and checkpoints. Check every revisit against its own story state. A condensed corridor, missing side room or new shortcut fails review even when the ending is reachable.

**Use the original dialogue verbatim.** For each supplied, verified language edition, preserve wording, speaker, order, conditions, timing, interruptions and repeats. Include optional conversations, hints, ambient speech, lessons, combat and alternate outcomes. Compare subtitles and spoken words separately where the original differs. Keep original recordings distinct from script accuracy. Record missing sources as open items. Never substitute a paraphrase, fresh translation or fallback line and count it as verified.

**Current evidence.** The [map ledger](specs/map_ledger.md) lists 23 candidate visits and one technical room. The [dialogue ledger](specs/dialogue_ledger.md) lists 15 prototype cues per language. No visit or cue has passed comparison with verified retail media. The original visit and cue totals remain unknown.

| Preserve | Measure before rebuilding | May change deliberately |
| --- | --- | --- |
| Every campaign route, optional challenge, minigame, secret, collectible, replay and ending | Required and optional transitions, revisits, prerequisites, locks, rewards and final totals | Scene boundaries and internal loading strategy |
| Traversal routes, spell abilities, encounter roles and intended puzzle solutions | Jump limits, acceleration, camera clearance, target priority, reaction windows, recovery and retries | Input handling, camera smoothing and visual feedback within the measured constraints |
| Exact dialogue and subtitles, triggers, skip behavior and control handoffs | Speaker, trigger, duration, interruptions, subtitle timing and resulting state | Subtitle wrapping, type size and mix levels |
| Menu actions, settings, controls, saves, status information and accessibility | Slot rules, save timing, visible feedback, input focus, persistence and language coverage | Layout treatment, rendering internals and serialized format |

### Gameplay improvements to prototype

Keep these experiments separate from the reference comparison. Reject changes that alter reachable space, challenge timing, progression, cue playback or the result of an interaction.

| Area | Change to try | How to judge it |
| --- | --- | --- |
| Movement | Buffer jump inputs just before landing and allow a brief grace period at edges. | Count missed jumps on repeated runs. Confirm players still need the intended route and abilities. |
| Camera | Ease around obstructions and let players control recentering. | Track how often the player or landing point disappears. Check narrow corridors on mouse and controller. |
| Spellcasting | Preview the selected target, stabilize selection between nearby objects and clarify failed casts. | Count unintended hits and ask players to explain misses. Keep occluded targets inaccessible. |
| Combat | Give enemy attacks distinct windups and clearer recovery windows. | Check whether players can identify the threat and choose a response. Preserve meaningful timing and spell choices. |
| Exploration and retries | Improve landmark visibility and shorten repeated downtime after failure. | Measure time back to meaningful play. Check that secrets still reward exploration and retries cannot duplicate rewards. |

For each experiment, record the player problem, proposed change, affected levels, intended benefit, risks and playtest result. Compare the reference experience with the new design on the same task. Choose whether to keep, revise or discard the change. Turn successful improvements into remake requirements and write fresh regression tests. Treat bugs and awkward controls as candidates for correction. Track Rust-edition additions such as controller support separately so their origin stays clear.

## 2. What the repository establishes

Source baseline `1f8aa95d0a8dde62eb58de628815d3a07df80428`, now under [original/](../original/). Paths below are relative to that directory unless marked otherwise.

| Evidence | Finding and planning consequence |
| --- | --- |
| [Cargo workspace](../original/Cargo.toml) and [architecture](../original/Docs/ARCHITECTURE.md) | Cargo resolves 38 workspace members including generated script partitions. The overview groups these into fewer systems. Follow actual owners when investigating behavior. |
| [Frozen metadata](../original/Build/ScriptInputs/README.md) and [ownership list](../original/Build/script_gameplay_ownership.json) | The layout snapshot includes 827 HGame, 293 HPParticle, 239 HProps and 156 HPModels class records. These are leads for investigation. One class can represent many instances or none in play. Most scripts are generated. Only one authored function appears on the ownership list. |
| [Retail verifier](../original/Tests/RetailSmokeInputs.py) | The current profile requires 42 indexed map packages. Some serve menus, travel or cinematics. Start a ledger with one row per verified package and separate rows for every visit or mode. The private intake inventory records all 42 package digests. |
| [Campaign fixture](../original/Tests/Fixtures/campaign/new-game-privet-intro.json) | A menu-driven route covers the intro, fast-forward, handoff and a gameplay save. It lists no completed objective maps. Its own repeat runs disagree on some frames, RNG calls and save bytes. Compare ordered player events and resulting state across engines. |
| [Gameplay code](../original/crates/hp2-engine/src/gameplay/flipendo.rs) and [adapter](../original/crates/hp2-engine/src/gameplay/retail/flipendo.rs) | Investigate which objects a cast can move, how a player recognizes them and where they must land to solve a puzzle. Design the new interaction around these outcomes. |
| [Performance notes](../original/Docs/PERFORMANCE.md) and [HUD fixtures](../original/Tests/Fixtures/) | Useful scenes, inputs and stress cases are already named. A prior frame-time measurement or an uncalibrated input script cannot certify a new build. |

Use the supplied Rust implementation for hypotheses and repeatable observations. Record the executable identity for every run. If an independent retail executable is available, capture disagreements separately and resolve them against the selected PC edition. Never label a comparison against the Rust player as an independent retail comparison.

## 3. Establish the reference before building levels

1. **Intake.** Record the supplied edition, language, patch, media digest and source. An ISO can contain only an installer. Prefer an installed PC directory containing `Maps`, `System` and `Textures`, or a supported archive of that installation. Inspect the media before choosing an import path. Keep private inputs outside Godot and Git.
2. **Prepare.** Follow [the import guide](../original/Docs/PLAYING.md). From a built player distribution, use the following command with a new empty destination. Keep personal saves untouched.

   ```sh
   "$HP2_IMPORT" --retail-root "$INSTALLED_PC_GAME" --profile retail-only \
     --link-mode copy --output "$PRIVATE_RETAIL_ROOT"
   ```

3. **Verify before launch.** Make an independent file inventory with relative paths, byte sizes, SHA-256 values and manifest digest. Run `Tests/RetailSmokeInputs.py`’s `verify_retail` against it and retain the returned index identities. Check the required package identities against the selected release. Record discrepancies instead of filling missing entries from another edition. File integrity alone cannot establish media provenance.
4. **Observe.** Run the unmodified player with an explicit executable, verified data root, isolated user directories and a fresh `HP2_ARTIFACT_DIR`. Capture a continuous playthrough, a completionist route and focused failure/retry runs. Include normal and skipped scenes. Keep an input log, timestamped events, screenshots and before/after state for each boundary. Pass explicit paths to older tools. Some defaults point to obsolete app bundles or non-retail data.
5. **Reconcile.** Join the map index, observed transitions, class records, actor placements and player-facing objectives. Investigate every unvisited package and every unreachable reward. Classify support-only packages with evidence. Block sign-off on unexplained mismatches. Keep raw reference captures local. Commit reviewed facts, stable IDs and tests.

### Minimum records to maintain

| Record | Required fields |
| --- | --- |
| Map and visit | Package ID and digest, role, visit ID, prerequisites, entrance, exits, return point, checkpoints, optional branches, failure destination, corresponding Godot scene |
| Level comparison | Visit and story state, coordinate conversion, room and object measurements, collision checks, matched views, route replay and discrepancies |
| Dialogue occurrence | Edition, locale, visit, branch, source cue ID, speaker, trigger, subtitle and speech comparison, start/end, skip and next event |
| Interaction | Visit, stable object ID, starting state, input, conditions, ordered events, resulting state, reset rule, reference run and remake test |
| Progression | Objective ID, flags read and written, item or score delta, persistence across death, travel and reload, repeat eligibility |
| Asset | Asset ID, uses, dimensions, rig or material family, source and license, author, revision, collision or audio requirements, review status |
| Evidence | Edition, run ID, build, device, settings, fixture, checkpoint, expected result, observed result, tolerance, discrepancy and owner |

Use separate statuses for **indexed → observed → specified → built → independently checked**. Show unknown totals as unknown. Report package coverage, completed routes, tested interactions and approved assets separately.

### Opening route seeded from the campaign fixture

| Visit | Observable checkpoint | Additional evidence needed |
| --- | --- | --- |
| `Startup` | Retail title, New Game, slot 0, no debug level selection | Occupied slot confirmation, cancel path and controller focus |
| `PrivetDr` | Intro starts, skip releases cutscene control, scripted transition follows | Unskipped timing, repeated skip and dialogue cleanup |
| `FlyingFordCutScene` | Intermediate travel is recorded in order | Natural end, skip around the transition, fade and sound ownership |
| `Adv1Willow` | Walking → cutscene → walking, visible environment, gameplay save written | Verify actionable input, restart the process, reload and continue to the next objective |

The checked-in fixture binds a manual save for testing. Establish normal save opportunities through play. Use direct map opens only for diagnostics. They bypass the very state the campaign test needs to preserve.

## 4. Proposed Godot architecture

Use **Godot 4.8 stable** as the first candidate. The [official archive](https://godotengine.org/download/archive/) lists the stable release on 10 December 2026. Record the exact editor, export template and dependency versions after a clean export test. Start with a desktop Forward+ renderer trial. Compare lighting quality, shader startup, memory and frame pacing on representative hardware before fixing the renderer.

The remake language is an independent design decision. Rust remains a candidate for newly written gameplay. Evaluate [godot-rust](https://godot-rust.github.io/book/) through GDExtension in a **separate** Cargo workspace. First prove loading a scene, receiving input, editing an exported property, calling a Rust method, unloading and launching an exported build on each target. Confirm 4.8 compatibility before pinning bindings. If this fails, review the engine and binding version pair before authoring dependent content.

Proposed layout under `remake/` once implementation begins.

```text
game/              Godot root, project.godot and extension descriptor
  app/             boot, menu, loading and scene transitions
  actors/          player, creatures, interactables and reusable components
  worlds/          scenes by stable map and visit ID
  presentation/    UI, animation, sound, materials, lighting and effects
  content/         reviewed definitions and localization keys
rust/              independent gameplay rules, Godot bindings and tests
art_source/        editable originals outside the export tree
specs/             reviewed inventories, route definitions and decisions
tests/             input replays, state checks and export smoke tests
```

| Owner | Responsibility | Failure to guard against |
| --- | --- | --- |
| Application and session | One session owns slot, progression, inventory and travel. A transition freezes input, resolves pending saves, loads the destination, restores visit state and hands back control. | Two transitions fire on one skip, or an old scene keeps receiving events. |
| Player and camera | Prototype with CharacterBody3D and Camera3D. Sample input actions, resolve motion on fixed ticks, then update aim and camera. Keep gameplay collision independent of the visible rig. | Smoothing, slope handling or camera obstruction changes a jump or target choice. |
| Interaction rules | Typed definitions describe spells, actors and conditions. Commit changes in an explicit order. Emit UI, animation and sound events from the committed result. | A delayed animation callback grants a second reward or a skipped scene loses an unlock. |
| World scenes | Compose reusable rooms, triggers, movers, spawners and encounter controllers. Use stable object IDs across scene revisions. Keep persistent changes separate from temporary instances. | Revisiting a hub respawns a unique item or leaves a required door locked. |
| Presentation | Control scenes for menus and HUD, animation timelines for shots, separate buses for dialogue, effects, ambience and music. Use a shared sequence completion path for skip and playback. | Muting, pausing or removing cinematic bars loses a subtitle or blocks progress. |
| Save service | Snapshot versioned state into a private remake directory. Write asynchronously, validate, then atomically replace. Preserve the last good save. Wait on travel, load and shutdown. | Failed writes show success, corrupt another slot or alter original saves. |

Keep the two applications independent. The remake exports its own content and requires no original engine, generated compatibility libraries, retail package loader or original installation to run. A new save format is proposed. An importer for legacy saves would need separate verification and read-only input handling.

## 5. Feature work and acceptance

Use the following as the initial backlog. Names in the evidence column come from source or test fixtures. Confirm availability, counts and tuning against the chosen retail edition.

| Workstream | Reference leads | Acceptance exercise |
| --- | --- | --- |
| Front end and controls | `retail_frontend_actions.rs` checks six slots. Inspect `ui_pages.rs`, `ui_mirror.rs`, `input_owner.rs` and the settings restart fixtures. | Create, cancel overwrite, load and quit. Test pause, key rebinding and return, gamepad navigation, display rollback, audio mix, raw mouse, subtitles and persisted settings after restart. |
| Movement and camera | `pawn_native_move_owner.rs`, `camera_owner.rs`, `Adv1TutManager` | Measure starts, stops, turns, jumps, ledges, falls, landing, moving platforms and tight corners. Bracket the longest successful and shortest failed jump. Repeat with mouse and pad at different render rates. |
| Spell targeting and puzzles | [Interaction audit](../original/Build/spell_interaction_audit.py), Flipendo policy and target classes | Cover starting Alohomora, Lumos and Flipendo, then lesson unlocks for Rictusempra, Skurge, Diffindo and Spongify. For every target test locked, legal, blocked, missed, interrupted, repeated and reset cases. Confirm targeting priority with two candidates. |
| Lessons and challenges | `SpellLessonShape`, `ChallengeScoreManager`, `ChallengeStar`, `Ch2Skurge` | Record prompts, input windows, scores, stars, timers, retries, exit rules and repeat rewards. Check just below, at and above each threshold. |
| Hubs and campaign | `game_travel_owner.rs`, `Entryhall_hub`, `Grandstaircase_hub`, `Grounds_hub`, `GreatHall_G` | Traverse all entrances in both applicable directions. Test revisits before and after unlocks, changing occupants, shortcuts, secret areas, house events and forced transitions. |
| Creatures and bosses | `CreatureGenerator`, `firecrab`, `GNOME`, `CornishPixie`, `WhompingWillow`, `Aragog`, `Basilisk` | Catalogue perception, patrols, damage, resistances, knockback, hazards, phase triggers and victory. Die and retry at every phase boundary. Check health UI and exactly one victory transition. |
| Scripted and special sequences | `MuggleMeterManager`, `HarryToGoyleTrigger`, `SleepingGoyle`, `CutSceneManager` | Test detection, transformations, actor swaps, timed pursuits, scripted hazards and recovery. Compare state after natural playback and skip at every permitted boundary. |
| Inventory and economy | `StatusManager`, `VendorManager`, `CauldronMixing`, `CardLockTrigger`, `BeanRoomTimerManager` | Reconcile beans, ingredients, potions, equipment, bronze/silver/gold cards, locks, health upgrades and house points. Check insufficient funds, exact price, duplicate pickups, bonus timers and save/load after purchase. |
| Dueling | `Duel01`, `Duellist`, `hud_enemy_duel_casts_acceptance_retail.txt` | Verify initiation, opponent progression, duel Rictusempra, Mimblewimble and Expelliarmus, defense, win, loss, rematch, score and return to the hub. |
| Quidditch | `QuidditchLessonDirector`, `QuidditchDirector`, `Snitch`, `QuidScoreManager` | Cover tutorial, flight inputs, chase and catch windows, collisions, equipment effects, opponent schedule, commentary, result, standings and return flow. |
| HUD, dialogue and localization | `ui_hud.rs`, [UI notes](../original/Docs/UI_REWRITE.md), language and countdown fixtures | Verify every HUD state, popup queue, subtitle, loading fade and accessibility setting. Exercise long strings, font fallback, aspect ratios and controller prompts. Track voice and text locales independently. |
| Persistence and ending | `game_save_owner.rs`, `save_slot_recovery.rs`, [notification tests](../original/Tests/RetailSaveNotificationSmoke.py) | Check checkpoints, automatic and manual saves where supported, death, hub return, missing or interrupted saves, last playable state, credits and available post-completion actions. |

**First gameplay test.** In a new test room, place a movable block beside a fixed object and put a pressure plate across the room. Ask players to predict which target the spell will hit, move the block onto the plate and open the exit. Test a blocked shot, a rapid second cast and a reset. Record unintended selections and whether players understood each outcome. The exit must stay locked until the plate is activated and grant progress only once. The team is free to choose how the block moves.

## 6. New asset production

Start with a single playable area under representative lighting. Approve scale, contrast, texture detail, silhouettes and movement readability before producing a large library. Obtain reference approval for art direction with a side-by-side review at gameplay camera distance. Preserve sightlines, landmark visibility, traversable space and puzzle cues.

1. **Block out.** Establish world scale from measured player height, travel time, doorway clearance and jump range. Survey each room's entrances, hazards, camera limits, shortcuts and collectibles. Lock gameplay collision before detailing surfaces.
2. **Build a kit.** Create new modular architecture, terrain, foliage, props and material families. Validate grid snaps, pivots, seams, UVs, light leaks, navigation, occlusion and levels of detail in the test room. Track unique hero pieces separately.
3. **Rig and animate.** Use Forma MCP for newly generated 3D models. Retain editable sources and controlled glTF/GLB exports. Prove skeleton scale, skinning, attachment points, facial controls, locomotion, casts, hits and interactions on a representative rig before expanding the cast. Author distinct rigs for creatures with different motion needs.
4. **Produce presentation.** Create new icons, typography, menus, spell effects, environmental effects and cinematic assets. Use the original sound effects, ambience, voice recordings and music from the user’s verified PC installation for this prototype. Defer replacement audio production. Load the files locally from outside the project and keep them out of version control and exports. Track missing cues by language. Missing audio must leave subtitles, controls and progression working.
5. **Approve and package.** Require provenance and review for each asset and dependency. Scan exports for missing resources, unapproved placeholders, private captures and retail files. Check rights for the intended distribution before public release. New artwork alone does not settle permissions for existing characters, story or branding.

For each level, move through measured layout, playable greybox, objectives and retries, art and sound, lighting and performance, then end-to-end review. Repeat navigation and targeting tests after the art pass. A decorative beam that blocks a spell is a gameplay regression.

## 7. Delivery order and gates

| Milestone | Work | Exit evidence | Status |
| --- | --- | --- | --- |
| M0 · Reference | Import and verify the selected edition. Build the map ledger and record the opening route. Record opportunities to improve play alongside the asset inventory. | Every indexed package has a row, provenance is recorded, and a second run reproduces the opening event sequence. | In progress (inventory complete, reference runs pending) |
| M1 · Technical trial | In parallel with intake, evaluate the engine and language choice, then prototype movement, camera, targeting, saving and export with fresh code. | A standalone build from a clean checkout passes the room tests without access to `original/` or private media. Record the actual platform matrix. | **Completed (Linux arm64)** |
| M2 · Opening slice | Join M0 and M1. Build the title, opening sequence, first playable checkpoint and one representative interaction at final visual quality. | Start through the menu, watch or skip, gain control, interact, save, restart and continue. Playtest movement, camera and targeting. Record which improvements worked, which need revision and whether the intended challenges remain intact. | **Playable prototype built (primitive shapes)** |
| M3 · Repeatable production | Finish the first adventure, a hub return, a lesson and a full challenge. Prototype one duel, one flight session and a multi-phase encounter early. | Playtest combat, exploration and retries. Verify unlocks survive travel and death. A second area can be authored from the kit. Estimate production from measured work and revision time. | **Playable prototypes built (primitive shapes)** |
| M4 · Full campaign | Build the remaining visits in dependency order. Maintain a continuous playable route. Finish special modes, encounters, optional rewards, cinematic sequences and ending. | Complete a fresh campaign and a separate completionist run through ordinary controls. Account for every branch, reward, replay and support package. | **24-visit prototype with scripted route checks** |
| M5 · Content and release review | Finish replacement assets and locales. Exercise save upgrades, performance, accessibility, platform exports and clean installation. | No unexplained content gaps, progression blockers, save loss or unapproved assets. Publish only after separate approval. | **In progress · Linux arm64 automated checks passed, asset approval open** |

### Execution checklist

Checked implementation tasks describe the prototype. Only the explicit retail comparisons below establish fidelity.

#### M0 · Reference & specifications
- [x] Establish independent `remake/` folder layout (`game/`, `rust/`, `art_source/`, `specs/`, `tests/`)
- [x] Create minimum spec ledgers (`specs/map_ledger.md`, `specs/opening_route.md`, `specs/interactions.md`, `specs/progression.md`, `specs/assets.md`, `specs/decisions.md`, `specs/experiments.md`)
- [x] Record plain-language opening route expectations seeded from repository fixtures (`Startup`, `PrivetDr`, `FlyingFordCutScene`, `Adv1Willow`)
- [x] Define one-to-one level and verbatim dialogue acceptance criteria in §1. Reconcile the visit ledger with the 24 registered scenes and inventory the four prototype dialogue sequences in both languages.
- [x] Import the supplied PC data, run the retail-only importer check and verify all 539 entries against an independent private inventory. Record SHA-256 digests for all 42 indexed map packages.
- [ ] Confirm release identity against a trusted baseline and capture unmodified reference playthroughs. The supplied image also contains an unofficial executable, excluded from the import.

#### M1 · Technical trial (Godot 4.8 + Rust GDExtension)
- [x] Evaluate Godot 4.8 stable (`4.8.stable.official.6b1d9928d`) with desktop Forward+ renderer configuration
- [x] Create independent Rust Cargo workspace (`remake/rust/`: `remake-core` + `remake-gdext` using `godot 0.5.6`, `api-4-7`)
- [x] Prove GDExtension contract in Godot 4.8: scene loading, exported property editing, Rust method invocation, input reception, and clean unload (`tests/test_gdext_contract.gd`)
- [x] Prototype movement feel with fixed-tick velocity, 0.12s coyote time, and 0.12s jump buffering (`remake-core::movement` + `player_rig.tscn`)
- [x] Prototype third-person spring-arm camera with obstruction easing, mouse/gamepad orbit, and recenter (`C` / Right-Stick Click)
- [x] Prototype spell target preview, legal-over-fixed priority, selection hysteresis, occlusion rejection, and cooldown handling (`remake-core::targeting`)
- [x] Build First Gameplay Test Room (`worlds/test_room/flipendo_test_room.tscn`) with movable block, adjacent fixed pillar, occluder wall, pressure plate, locked exit door, and reset (`R`) — verified by `tests/test_flipendo_room.gd`
- [x] Implement isolated versioned atomic save service with checksum validation, `.bak` recovery, and non-modal top-right **Game Saved** toast (`remake-core::save`)
- [x] Export standalone Linux arm64 build and pass room & GDExtension tests without access to `original/` or private media (`exports/linux-arm64/`)
- [x] Build and package the unsigned Windows x64 prototype with the Godot 4.8 embedded game pack and Rust release DLL. Verify ZIP integrity and run the extension, opening save and fresh-process reload tests headlessly under Wine 10 and Box64 on Linux arm64 (`exports/ChamberOfSecretsRemake-Windows-x64-current.zip`).
- [ ] Verify native Windows x64 graphics, audio, input, save paths and clean installation. Qualify Linux x64 and macOS arm64 separately.

#### M2 · Opening slice (New Game → `Adv1Willow` → Save → Restart → Reload)
- [ ] Compare the opening route through the first Willow save and reload against the verified edition. Check room measurements and every opening cue with full playback, interruption and skip.
- [x] Build single `SessionManager` autoload owning slot binding, travel lock, flags, unique collectibles, settings, and save notifications (`game/app/session_manager.gd`)
- [x] Build retail-style `Startup` title menu with 6 save slots, overwrite confirmation + Cancel path, Load Game, Options (Display/Audio/Gameplay), and Quit (`worlds/startup/startup_menu.tscn`)
- [x] Build `PrivetDr` opening diorama and shared sequence/skip controller with double-skip protection (`worlds/privet_dr/privet_dr.tscn`)
- [x] Build `FlyingFordCutScene` travel diorama and clean transition handoff (`worlds/flying_ford/flying_ford_cutscene.tscn`)
- [x] Build `Adv1Willow` first controllable courtyard checkpoint with arrival cutscene → walking handoff, primitive crashed car, swaying Whomping Willow landmark, unique collectible beans, Flipendo courtyard gate puzzle, Pause menu, and `F5` quick-save (`worlds/adv1_willow/adv1_willow.tscn`)
- [x] Verify end-to-end New Game → skip/cutscenes → interact → save → process restart → overwrite-cancel → load → restored position/unlocks/items (`tests/test_opening_slice_save.gd`, `tests/test_opening_slice_reload.gd`)
- [x] Verify natural subtitle progression through all three opening sequences, mid-line subtitle toggles, independent cinematic bars, cleanup and walking handoff (`tests/test_subtitles.gd`). The test advances cue timers directly.
- [x] Wait for actual scene changes in travel tests and reproduce the opening save path at a simulated 10 fps (`tests/test_opening_slice_save.gd`)
- [ ] Run human playtests of movement, camera, and targeting improvements and record keep/revise decisions
- [x] Use the [animated Harry pair](README.md#pc-character-playtest) in the private playtest. Keep the collision and spell origin independent.
- [x] Simplify Harry’s robes, sculpt both hands and refine his face and hair. Check the imported expression texture and wand alignment.
- [ ] Rig and animate Harry. Review his silhouette, clothing and wand alignment in motion.
- [x] Connect local playback of music, ambience, effects and 37 opening voice cues with matching English, French and Spanish text. Check the mixer, clip durations, skip and scene transitions in `tests/test_local_audio.gd`.
- [ ] Compare opening cue order, timing, overlap and mix with reference playback. Extend local audio coverage to the remaining campaign.

#### M3 · Repeatable production (modular kit, hub, lesson, challenge, duel, Quidditch & boss)
- [x] Build reusable modular primitive architecture & travel kit (`actors/room_kit.gd`, `actors/portal_trigger.gd`, `actors/challenge_star.gd`) and author multiple rooms from it
- [x] Implement combat health, damage, invulnerability windows, death & respawn preserving all unlocks (`remake-core::combat`)
- [x] Complete first adventure with multi-phase Whomping Willow encounter: distinct windup → strike → vulnerable recovery windows, phase-boundary retry on death, and single victory transition (`remake-core::encounter`, `worlds/adv1_willow/willow_boss.tscn`)
- [x] Build `Entryhall_hub` central hub with bidirectional portals and spell-gated unlocks (`worlds/entryhall_hub/entryhall_hub.tscn`)
- [x] Build `LessonRictusempra` timed prompt lesson with below/at/above pass threshold and persistent `Rictusempra` unlock (`remake-core::lesson`, `worlds/lessons/lesson_rictusempra.tscn`)
- [x] Build `ChallengeRictusempra` timed star challenge course authored from `RoomKit` with Gold/Silver/Bronze thresholds and one-time house points (`worlds/challenges/challenge_rictusempra.tscn`)
- [x] Prototype early Dueling Club (`Duel01`) with Duel Rictusempra, Mimblewimble, Expelliarmus, timed shield deflection, win/loss/rematch, and hub return (`remake-core::duel`, `worlds/duel/duel_01.tscn`)
- [x] Prototype early Quidditch flight session (`QuidditchPractice`) with rings, boost, Golden Snitch chase/catch window, scoring, and hub return (`remake-core::quidditch`, `worlds/quidditch/quidditch_practice.tscn`)
- [x] Verify M3 loop end-to-end including unlocks surviving travel, death/respawn, and save/reload (`tests/test_m3_production_loop.gd`)
- [ ] Run human playtests on M3 combat/exploration/retries and produce the post-M3 effort estimate after the art/kit pass

#### M4 · Full campaign (remaining hubs, spells, economy, stealth, bosses & ending)
- [ ] Verify every visit and story-state variant against the level checklist, including optional paths, backtracking and failure routes.
- [x] Build remaining connected hubs: `Grandstaircase_hub`, `Grounds_hub`, and `GreatHall_G` with bidirectional portal travel (`worlds/hubs/`)
- [x] Complete all remaining spell lessons, challenges, and spell mechanics: `Skurge` (clears ectoplasm), `Diffindo` (severs vines), `Spongify` (energizes spring pads) across `LessonSkurge`/`ChallengeSkurge`, `LessonDiffindo`/`ChallengeDiffindo`, and `LessonSpongify`/`ChallengeSpongify`
- [x] Implement full economy, Vendor Desk (insufficient-funds / exact-price / unique guards), Cauldron Wiggenweld potion brewing & drinking, Bronze/Silver/Gold Wizard Cards, Card-Locked Door, and timed `BeanBonusRoom` (`remake-core::economy`, `worlds/bonus/bean_bonus_room.tscn`)
- [x] Implement stealth detection meter (`Muggle/Prefect` sightlines) and `SleepingGoyle` / `HarryToGoyleTrigger` Polyjuice disguise swap (`remake-core::stealth`, `worlds/stealth/slytherin_infiltration.tscn`)
- [x] Build multi-phase `AragogBoss` (Forbidden Forest, unlocking Chamber of Secrets) and `BasiliskBoss` (Chamber of Secrets, with phase-boundary death retry) (`worlds/bosses/`)
- [x] Build `GreatHall_G` House Cup Ending Ceremony, Credits, and post-completion free-roam return to `Entryhall_hub` with full save/reload persistence
- [x] Verify the scripted M4 route on Godot 4.8 and a standalone Linux arm64 release export, including ending score substitution, credits skip, return to the hub and persisted inventory (`tests/test_m4_full_campaign.gd`)
- [ ] Complete fresh and completionist playthroughs using ordinary controls. The scripted checks use direct travel and gameplay calls.
- [ ] Classify every retail package and reconcile all campaign, optional and support maps with the visit ledger

#### M5 · Content and release review
- [ ] Reconcile every dialogue occurrence by locale, including missing and extra lines. Review spoken audio, subtitle text and timing separately. Resolve every mismatch before sign-off.
- [x] Add English and French text catalogs with 156 UI keys each, covering all 24 visit titles, and 15 opening and ending subtitle cues per language. Verify regional fallback from `fr_CA` to French.
- [x] Add Automatic, English and Français to Options. Verify selection survives a restart and older settings retain their preferences (`tests/test_language.gd`, `tests/test_subtitles.gd`, Rust settings tests).
- [x] Localize cast outcomes, targeting prompts, boss phases, duel events, challenge grades, disguise status and slot summaries using stable gameplay values. Report backup recovery separately from the save label.
- [x] Validate speaker identity, translated display names, timing at 17 characters per second, line estimates, keys and placeholders (`tests/release/check_localization.py --strict` and six Python regression tests).
- [x] Render Options and all 15 subtitle cues in English and French at 1024×768 and 1280×720 on Linux arm64. The project and release export passed glyph, two-line and clipping checks with Xvfb and Mesa llvmpipe (`tests/test_locale_layout.gd`).
- [x] Run static checks, 25 Rust tests, eleven Godot project checks and nine standalone Linux arm64 release checks (`tests/run_tests.py`). Also run the scripted M3 and M4 routes in French on the export.
- [x] Verify isolated Linux arm64 debug and release builds, first import, export and standalone smoke tests (`tests/release/clean_checkout_check.py`). Debug built dependencies from scratch. Release reused cached third-party dependencies and rebuilt both remake crates.
- [x] Run five whole-process M4 route timings (`tests/perf_benchmark.py`) and five headless runs across all 24 visits (`tests/perf/run_perf.py`). Each visit had 30 warm-up frames and 300 samples per run. All 105 saves succeeded across 21 playable visits. Host load was high and rendering was disabled.
- [x] Scan the Linux arm64 release export for private content and missing resources (`tests/release/scan_release.py`). The development scan passed. Strict release mode flagged 19 placeholder assets and one draft UI theme.
- [x] Localize save, load and settings failures in English and French. Check backup recovery, inaccessible slots, failed writes and stale menu selections in `tests/test_save_diagnostics.gd`. Check toast wrapping at 1024×768 and 1280×720 in `tests/test_locale_layout.gd`.
- [ ] Review French translations with a fluent playtester and confirm the release language list.
- [ ] Verify font fallback, accessibility and subtitle synchronization with the original voice recordings on target devices. Check the mix, ducking, music loops and interruptions.
- [ ] Review and approve all replacement assets and pass the strict release scan.
- [ ] Finish the remaining Forma models, animation and lighting. Review the Harry draft alongside the completed environment.
- [ ] Qualify 60 fps @ 1080p desktop GPU performance, accessibility, and multi-platform exports (Windows x64, Linux x64, macOS arm64) before release approval

**Estimate after M3.** Count remaining reusable rooms, unique sets, rigs, animation clips, scripted encounters, audio cues to integrate and test routes. Multiply each category by measured authoring and review effort. Account for shared dependencies once and report a range based on observed rework. Dividing total effort by 42 would treat a transition and a full adventure as equal.

## 8. Verification and decisions

- **Per change** run the remake’s own gameplay tests, Godot scene load and unload checks, duplicate-ID and broken-reference scans, and the affected replay. Keep first failures and executable identities.
- **Per milestone** check content coverage against the reference and gameplay quality against the remake’s design goals. Require exact results for protected progression rules such as unlocking the correct route and awarding each unique reward once. Evaluate movement, damage, timers and other tuning through playtests and remake-specific targets. Recheck the level and dialogue criteria after each design change. Reopen affected comparisons when scenes or cues change. Review camera framing and readability with paired captures. Use image regression against approved remake frames only.
- **Per release candidate** exercise every indexed map, every required transition, all optional modes, repeated death and recovery, cold restarts, interrupted saves and long sessions. Test packaged builds on real target devices with audio and input enabled. Retain separate evidence for each platform.
- **Provisional performance goal** is 60 fps at 1080p on an agreed baseline desktop. Collect at least five comparable runs per workload. Report median, p95 and p99 frame time, worst hitch, CPU and GPU time, peak memory, load time and save latency. Include crowded hubs, fast flight, effects-heavy rooms and cold shader startup. Choose memory and loading budgets from the slice before scaling up.

### Decisions to record before expanding production

| Decision | Working proposal | Decide by |
| --- | --- | --- |
| Reference edition and languages | Start with the supplied PC installation. Inventory every locale and edition-specific difference. | M0 |
| Engine and platforms | Godot 4.8 desktop trial on the available Linux arm64 host. Qualify Windows x64, Linux x64/arm64 and macOS arm64 separately. Evaluate browser support separately. | M1 |
| Compatibility | New save namespace. Estimate legacy saves, mods, browser support and Rust-edition extras as separate requirements. | M1 |
| Art direction and hardware | Approve one finished room, one character rig, one effect and one HUD view at the target camera distance. Choose minimum hardware. | M2 |
| Schedule and release | Base staffing and cost on the representative content pass. Establish distribution permissions before any public delivery. | M3 |

**Next work package.** Confirm the PC release identity and capture reference playback. Start with `Startup` → `PrivetDr` → `FlyingFordCutScene` → `Adv1Willow`. Compare the first controllable area and all opening dialogue against the two ledgers. Repeat through a clean save and reload. Resolve mismatches before using this slice as the template for later levels.
