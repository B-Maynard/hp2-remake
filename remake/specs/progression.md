# Progression and save specification

## Session ownership

A single `SessionManager` owns:
- Active profile slot (`0..=5`)
- Current visit ID and player checkpoint state
- Known spells, equipped spell, health (`current / max`), and collectibles (Bertie Bott's Beans, collected unique item IDs)
- Named boolean progression flags (one-time doors, puzzle unlocks, completed cutscenes)
- Pending travel lock (prevents re-entrant level transitions)
- Pending save synchronization (waits for any in-flight save before travel, load, or shutdown)

## Versioned save format (remake-native)

- **Namespace:** Isolated private remake directory (default `user://remake_saves/slot_<N>/`, overridable via `HP2_REMAKE_SAVE_DIR` for automated testing). Never reads or writes original game save files.
- **Files per slot:**
  - `save.json` — current validated snapshot (schema version `1`)
  - `save.json.bak` — last known good snapshot preserved before replacement
  - `save.json.tmp` — staged write flushed and validated prior to atomic rename
- **Atomic write & recovery contract:**
  1. Serialize snapshot with schema version, UTC timestamp, visit ID, player transform, health, spell book, inventory, unique collected IDs, and progression flags, plus an integrity checksum (FNV-1a 64-bit over canonical payload).
  2. Write to `save.json.tmp`, flush to disk, re-read and validate schema + checksum.
  3. Copy previous valid `save.json` to `save.json.bak` (if present), then atomically rename `save.json.tmp` → `save.json`.
  4. Emit `save_succeeded` notification (triggering the non-modal top-right **Game Saved** toast) ONLY after step 3 completes without error. Failed writes emit `save_failed` and preserve the existing `save.json`.
  5. On load, if `save.json` is corrupt or fails checksum validation, automatically attempt recovery from `save.json.bak` and report recovery status; if neither is valid, report slot unreadable without crashing.
  6. Any entry other than the staged write counts as occupied. New Game asks before overwriting damaged or incompatible data. If directory inspection fails, the slot stays occupied and reset fails.

## Player-facing save diagnostics

The bridge returns an `error_code` for failed saves and loads. Slot summaries use the same codes for invalid data. The menu and HUD look up `save.error.<code>` in the active catalog and fall back to `save.error.unknown`. Keep the technical `error` field out of player messages and event logs because it can include local paths.

A valid backup supplies both the displayed visit and its timestamp. When neither copy loads, report the primary failure unless the primary file is missing. In that case report the backup failure. The menu disables unreadable slots for both loading and starting a new game. A failed settings write restores the controls to the last saved values.

## Opening progression flags

| Flag / Objective ID | Set when | Persists across death/travel/reload | Repeat reward eligible |
| --- | --- | --- | --- |
| `intro_privet_done` | `PrivetDr` completes or is skipped | Yes | No |
| `intro_ford_done` | `FlyingFordCutScene` completes or is skipped | Yes | No |
| `willow_arrival_done` | `Adv1Willow` arrival beat completes or is skipped | Yes | No |
| `willow_gate_unlocked` | Courtyard pressure plate activated by `willow_block_01` | Yes | No (awarded once) |
| `test_room_exit_unlocked` | Test room pressure plate activated by `tr_block_01` | Yes | No (awarded once) |
| `willow_boss_defeated` | Phase 3 of `WillowBoss` defeated (triggers single transition to `Entryhall_hub`) | Yes | No (awarded once) |
| `entryhall_visited` | First arrival in `Entryhall_hub` | Yes | No |
| `lesson_passed_rictusempra` | `LessonRictusempra` completed at or above pass threshold (unlocks `Rictusempra` spell) | Yes | No (awarded once) |
| `challenge_cleared_rictusempra` | `ChallengeRictusempra` completed before timer expiry (awards Gold/Silver/Bronze house points once) | Yes | No (points awarded once) |
| `duel_01_won` | First victory in `Duel01` (+15 house points once) | Yes | No (points awarded once) |
| `quidditch_practice_caught` | First Golden Snitch catch in `QuidditchPractice` (+25 house points once) | Yes | No (points awarded once) |
