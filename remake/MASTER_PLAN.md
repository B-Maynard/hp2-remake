# Chamber of Secrets PC remake • Master plan

**Planning baseline · 29 December 2026 · Godot 4.8 proposed**

**Write the remake from scratch in Godot.** The existing code in `original/` is for reference only. Cover every level and feature of the 2002 PC game, improve how it plays, and create new models, environments, animation, lighting, effects, interface and audio.

### Implementation rules

- Read the existing source, run the reference player and consult its tests to understand what players can do. Record those observations in plain language, including the goal, choices, constraints, outcome and any friction.
- Write all remake gameplay, tools and tests independently. Do not copy, translate, port, wrap, link or generate code from the existing implementation, scripts, fixtures or compatibility metadata. Keep reference tools confined to reference work.
- Design new scenes, components, data structures and algorithms around the gameplay goals. The original class hierarchy, callback order, physics formulas and engine limitations impose no design requirements.
- Review each change for code reuse and dependencies. Build, test and export the remake with `original/` unavailable. Review source changes separately because a standalone build alone cannot detect copied code.

### First playable milestone

 The first milestone a player should be able to judge is **New Game through the first controllable Willow checkpoint, followed by a successful save, quit and reload**. The first production decision comes earlier, when movement and targeting feel right on simple geometry.

This is a scope and verification plan. The checkout supplies source, tests and derived retail metadata. The retail installation, a playable Godot project and approved replacement assets are still outstanding.

## 1. Preserve the content and improve the gameplay

**One-to-one means complete level and feature coverage.** Preserve the purpose of each challenge and the player's ability to explore, solve puzzles and earn rewards. Redesign mechanics where doing so makes play more responsive, readable or satisfying. There is no requirement to implement a legacy version of a mechanic first.

| Preserve | Measure before rebuilding | May change deliberately |
| --- | --- | --- |
| Every campaign route, optional challenge, minigame, secret, collectible, replay and ending | Required and optional transitions, revisits, prerequisites, locks, rewards and final totals | Scene boundaries and internal loading strategy |
| Traversal routes, spell abilities, encounter roles and intended puzzle solutions | Jump limits, acceleration, camera clearance, target priority, reaction windows, recovery and retries | Movement response, camera behavior, targeting, enemy tactics, combat balance and feedback |
| Story beats, lesson feedback, ambient cues, dialogue triggers, skip behavior and control handoffs | Speaker, trigger, duration, interruptions, subtitle timing and resulting state | Newly produced performances, staging, sound design and original score |
| Menu actions, settings, controls, saves, status information and accessibility | Slot rules, save timing, visible feedback, input focus, persistence and language coverage | Layout treatment, rendering internals and serialized format |

### Gameplay improvements to prototype

The following are design candidates. Test them in the opening slice and later encounters before adopting them across the game.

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
| [Retail verifier](../original/Tests/RetailSmokeInputs.py) | The current profile requires 42 indexed map packages. Some serve menus, travel or cinematics. Start a ledger with one row per verified package and separate rows for every visit or mode. The exact list awaits retail import. |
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
4. **Produce presentation.** Create new icons, typography, menus, spell effects, environmental effects and cinematic assets. Plan newly recorded voices, Foley, ambience and original music by cue and dramatic purpose. Track localized text, voice duration, mix, ducking, looping, interruption and subtitle synchronization.
5. **Approve and package.** Require provenance and review for each asset and dependency. Scan exports for missing resources, unapproved placeholders, private captures and retail files. Check rights for the intended distribution before public release. New artwork alone does not settle permissions for existing characters, story or branding.

For each level, move through measured layout, playable greybox, objectives and retries, art and sound, lighting and performance, then end-to-end review. Repeat navigation and targeting tests after the art pass. A decorative beam that blocks a spell is a gameplay regression.

## 7. Delivery order and gates

| Milestone | Work | Exit evidence |
| --- | --- | --- |
| M0 · Reference | Import and verify the selected edition. Build the map ledger and record the opening route. Record opportunities to improve play alongside the asset inventory. | Every indexed package has a row, provenance is recorded, and a second run reproduces the opening event sequence. |
| M1 · Technical trial | In parallel with intake, evaluate the engine and language choice, then prototype movement, camera, targeting, saving and export with fresh code. | A standalone build from a clean checkout passes the room tests without access to `original/` or private media. Record the actual platform matrix. |
| M2 · Opening slice | Join M0 and M1. Build the title, opening sequence, first playable checkpoint and one representative interaction at final visual quality. | Start through the menu, watch or skip, gain control, interact, save, restart and continue. Playtest movement, camera and targeting. Record which improvements worked, which need revision and whether the intended challenges remain intact. |
| M3 · Repeatable production | Finish the first adventure, a hub return, a lesson and a full challenge. Prototype one duel, one flight session and a multi-phase encounter early. | Playtest combat, exploration and retries. Verify unlocks survive travel and death. A second area can be authored from the kit. Estimate production from measured work and revision time. |
| M4 · Full campaign | Build the remaining visits in dependency order. Maintain a continuous playable route. Finish special modes, encounters, optional rewards, cinematic sequences and ending. | Complete a fresh campaign and a separate completionist run through ordinary controls. Account for every branch, reward, replay and support package. |
| M5 · Content and release review | Finish replacement assets and locales. Exercise save upgrades, performance, accessibility, platform exports and clean installation. | No unexplained content gaps, progression blockers, save loss or unapproved assets. Publish only after separate approval. |

**Estimate after M3.** Count remaining reusable rooms, unique sets, rigs, animation clips, scripted encounters, voice minutes and test routes. Multiply each category by measured authoring and review effort. Account for shared dependencies once and report a range based on observed rework. Dividing total effort by 42 would treat a transition and a full adventure as equal.

## 8. Verification and decisions

- **Per change** run the remake’s own gameplay tests, Godot scene load and unload checks, duplicate-ID and broken-reference scans, and the affected replay. Keep first failures and executable identities.
- **Per milestone** check content coverage against the reference and gameplay quality against the remake’s design goals. Require exact results for protected progression rules such as unlocking the correct route and awarding each unique reward once. Evaluate movement, damage, timers and other tuning through playtests and remake-specific targets. Treat intentional improvements as expected behavior. Review camera framing and readability with paired captures. Use image regression against approved remake frames only.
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

**Next work package.** Prepare the verified retail inventory and record the four opening visits. In parallel, the independent engine trial can use an empty room, a capsule, two targets and a test save. Hold full environment production until playtests confirm that the new movement, camera and scale support the intended routes and improve the experience.
