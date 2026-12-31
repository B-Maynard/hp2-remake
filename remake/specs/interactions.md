# Interaction and spell specification

Plain-language gameplay rules authored independently for the remake.

## Spell roster

| Spell ID | Starting book | Unlock source | Core gameplay purpose |
| --- | --- | --- | --- |
| `alohomora` | Yes | Available from start | Unlock magical locks, chests, and secret panels. |
| `lumos` | Yes | Available from start | Illuminate wand tip, reveal hidden passages/gargoyles. |
| `flipendo` | Yes | Available from start | Knock back/push movable blocks, flip switches, stun small creatures. |
| `rictusempra` | No | Lesson unlock | Stun/flip combat enemies in adventure and duels. |
| `skurge` | No | Lesson unlock | Clear ectoplasm barriers and hazards. |
| `diffindo` | No | Lesson unlock | Sever ropes, vines, and magical tendrils. |
| `spongify` | No | Lesson unlock | Activate spring pads for high jumps. |

## Representative interaction: Flipendo movable block & pressure plate puzzle

- **Visits:** `test_room_flipendo`, `Adv1Willow` (opening courtyard gate)
- **Stable object IDs:**
  - Test room: `tr_block_01` (movable block), `tr_pillar_fixed_01` (fixed non-movable obstacle), `tr_plate_01` (pressure plate), `tr_exit_door_01` (locked exit door), `tr_reset_switch_01` (puzzle reset)
  - Adv1Willow: `willow_block_01`, `willow_pillar_01`, `willow_plate_01`, `willow_gate_01`, `willow_checkpoint_01`, `willow_bean_01..03`
- **Targeting rules:**
  1. Only targets within spell range and aiming cone are eligible.
  2. Line-of-sight raycast verifies the target is not occluded by solid geometry; occluded targets are NEVER castable or highlighted as valid.
  3. Among visible candidates, legal targets for the equipped spell outrank fixed/non-interactive scenery.
  4. Selection hysteresis (small stickiness bonus for the currently previewed target) prevents rapid flickering when two candidates stand side-by-side.
  5. The HUD reticle previews target state: `Ready` (valid interactive target), `Fixed` (non-pushable scenery), `Blocked` (occluded), or `None` (no candidate).
- **Cast outcomes:**
  - **Legal hit on movable block:** Applies a deterministic horizontal push impulse away from the player (with optional small lift/slide response), sets a brief cast cooldown, emits audio/visual impact event, and advances the block toward the pressure plate.
  - **Blocked / occluded shot:** Fails cleanly with a readable `Blocked` feedback cue; target does not move.
  - **Fixed object:** Rejects push with a readable `NoEffect` feedback cue; fixed object remains stationary.
  - **Rapid second cast during cooldown:** Rejected cleanly (`Cooldown`); never doubles impulse or corrupts state.
- **Pressure plate & exit door rules:**
  - When `movable_block` overlaps the pressure plate capture zone, the plate commits to `Activated`.
  - Exit door transitions from `Locked` → `Unlocked` in an explicit ordered state commit.
  - Completion progress flag (e.g., `puzzle_test_room_solved` / `willow_courtyard_gate_open`) is awarded **exactly once**. Subsequent block nudges, re-entries, or room resets cannot award duplicate progress or duplicate rewards.
- **Reset rule (test room):**
  - Activating reset returns `tr_block_01` to its starting position and resets the physical plate latch if the puzzle is not yet locked in, or resets the block for replay testing while preserving one-time reward protection.

## M3 Encounters, Lessons, Dueling & Quidditch interactions

- **Whomping Willow Multi-Phase Boss (`WillowBoss`):**
  - 3 phases with readable `Windup` (amber telegraph) → `Strike` (red slam) → `Vulnerable` (emerald root-knot recovery window).
  - Weakpoint damage is accepted ONLY during `Vulnerable`; hits during `Windup`/`Strike` return readable feedback.
  - Player defeat retries cleanly at the current phase boundary with full health while preserving all unlocked progression flags/spells.
  - Defeating Phase 3 triggers **exactly one** victory transition to `Entryhall_hub`.
- **Rictusempra Lesson & Timed Challenge (`LessonRictusempra`, `ChallengeRictusempra`):**
  - 4 timed spell-trace prompts with pass threshold `70`; failing below threshold does not unlock `Rictusempra`; passing unlocks and equips `Rictusempra` once and opens `PortalChallenge` in `Entryhall_hub`.
  - Timed course with 4 `ChallengeStar` collectibles (`Bronze`/`Silver`/`Gold` grades) awarding house points once and failing cleanly on timer expiry.
- **Dueling Club (`Duel01`) & Quidditch Practice (`QuidditchPractice`):**
  - `Duel01`: Duel Rictusempra, Mimblewimble (silences opponent cast timer), Expelliarmus (bonus disarm counter on incoming spell), timed Shield deflection, win/loss/rematch, and hub return.
  - `QuidditchPractice`: stadium flight, ring boosts (`+10` pts), Golden Snitch catch radius & grab window (`+150` pts once), and hub return.
