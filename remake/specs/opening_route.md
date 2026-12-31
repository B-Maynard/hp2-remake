# Opening route specification

Fixture-based expectations pending [retail comparison](map_ledger.md) for the first playable milestone: **New Game through the first controllable Whomping Willow (`Adv1Willow`) checkpoint, followed by a successful save, quit, and reload**.

## 1. `Startup` (Title menu and profile selection)

- **Goal:** Launch directly into an interactive title menu (no external launcher, no exposed developer level selector) where the player can start a new game, load a saved slot, adjust options, or quit.
- **Choices:**
  - `New Game` → opens 6 profile slots (Slots 0–5, displayed 1–6).
  - `Load Game` → opens 6 profile slots; empty slots cannot be loaded; occupied slots show visit name, timestamp/summary, and load into the saved state.
  - `Options` → Display (resolution/fullscreen/cinematic black bars/subtitles), Audio (master/dialogue/effects/ambience/music), Gameplay (camera sensitivity, invert Y, auto-center), Input (keyboard/mouse/gamepad info).
  - `Quit` → waits for any pending save, then exits cleanly.
- **Constraints:**
  - Six profile slots (`0..=5`).
  - Starting a New Game on an **occupied** slot (including a corrupted slot with existing user data) MUST show an overwrite confirmation dialog with explicit **Confirm** and **Cancel** actions. Canceling returns to slot selection without modifying the existing slot.
  - Full keyboard, mouse, and gamepad navigation focus.
- **Outcome:** Confirmed New Game resets only the selected slot, binds it as the active session slot, freezes menu input, and transitions to `PrivetDr`.

## 2. `PrivetDr` (Opening cutscene)

- **Goal:** Establish the escape from Privet Drive and transition seamlessly to the flying car travel sequence.
- **Choices:** Watch the full sequence with timed dialogue subtitles, or press Skip (`Enter`, `Space`, or Gamepad `A`/`Start`) to advance/skip cleanly.
- **Constraints:**
  - Shared sequence completion path for both natural playback and skip.
  - Double-skipping or mashing Skip must NEVER trigger two transitions or skip past the destination visit's arrival state.
  - Disabling cinematic black bars in Display options removes letterbox bars while keeping subtitles, timing, and fades intact.
  - Skipping cleans up active subtitles and dialogue cues before transition.
- **Outcome:** Session transitions once to `FlyingFordCutScene`.

## 3. `FlyingFordCutScene` (Travel sequence)

- **Goal:** Bridge Privet Drive to the Hogwarts grounds arrival.
- **Choices:** Watch naturally or press Skip.
- **Constraints:**
  - Single-transition guard prevents duplicate loads.
  - Fade-out and audio ducking/handoff finish cleanly before `Adv1Willow` activates.
- **Outcome:** Session transitions once to `Adv1Willow`.

## 4. `Adv1Willow` (First controllable checkpoint)

- **Goal:** Hand player control cleanly from the brief arrival beat into active 3D exploration, let the player move, jump, aim, cast Flipendo on a representative puzzle, save progress, quit, and resume from the exact saved state after a full process restart.
- **Sequence:**
  1. Arrival cutscene begins (player control locked, camera frames the crash site and courtyard landmark).
  2. Natural end or Skip returns control to the player (`state_walking`), restoring the third-person camera and HUD.
  3. Player explores the courtyard, targets the movable Flipendo block (with target preview reticle differentiating movable vs. fixed scenery), pushes it onto the pressure plate to unlock the courtyard archway gate, and optionally collects Bertie Bott's Beans.
  4. Player saves via Pause Menu → Save Game, quick-save (`F5`), or stepping onto the checkpoint trigger.
  5. Save service snapshots versioned state, validates it, writes atomically to the remake's private save directory, and displays a non-modal top-right **Game Saved** notification only after verified disk persistence.
  6. Player quits, relaunches the application, chooses `Load Game` → Slot 0, and resumes inside `Adv1Willow` with saved position, facing, puzzle unlock state, inventory, and progression flags intact (and no duplicate reward awarded).
