# Gameplay improvement experiments

Tracked per Section 1 of `MASTER_PLAN.md`.

## Experiment 1: Movement — Jump buffering & coyote time

- **Player problem:** Strict single-frame ground checks on platform edges and just before landing cause frustrating missed jumps during platforming routes.
- **Proposed change:** Allow a `0.12s` coyote-time grace period after walking off a ledge and a `0.12s` jump-input buffer prior to landing.
- **Affected levels:** All traversable levels (`test_room_flipendo`, `Adv1Willow`, future hubs/challenges).
- **Intended benefit:** Responsive, predictable jumping without extending maximum horizontal jump distance beyond intended gaps.
- **Risks:** Excessively long grace periods could let players clear unintended gaps; cap both windows strictly at `0.12s` and never refresh coyote time mid-air.
- **Status:** `prototyping` (implemented in `remake_core::movement`, covered by unit tests; awaiting human playtest sign-off).

## Experiment 2: Camera — Obstruction easing & player recentering

- **Player problem:** Tight corners and pillars can hide the player or landing spot; automatic recentering can fight manual aim.
- **Proposed change:** Spring-arm collision easing around solid obstructions, mouse/gamepad manual orbit with vertical clamp (`-55°` to `+35°`), and an explicit recenter button (`C` / Right-Stick Click) that smoothly aligns behind the player.
- **Affected levels:** `test_room_flipendo`, `Adv1Willow`, narrow corridors.
- **Intended benefit:** Keeps player and spell targets visible without jerking aim unexpectedly.
- **Risks:** Sudden camera pop when exiting tight occlusion; smoothed spring distance mitigates snaps.
- **Status:** `prototyping` (implemented in `player_rig.tscn` / `player_controller.gd`).

## Experiment 3: Spellcasting — Target preview, selection hysteresis & miss clarity

- **Player problem:** Players can hit the wrong nearby prop or fail to understand why a cast did nothing when a target is blocked or non-interactive.
- **Proposed change:** Continuous target preview reticle driven by `remake_core::targeting`: ranks visible legal targets above fixed props, enforces line-of-sight occlusion rejection, applies a `0.15` hysteresis score bonus to keep the current target stable, and surfaces explicit feedback (`Ready`, `Fixed`, `Blocked`, `Cooldown`).
- **Affected levels:** `test_room_flipendo`, `Adv1Willow`, all puzzle/combat visits.
- **Intended benefit:** Players can predict which object will move before pressing Cast and immediately understand blocked/invalid shots.
- **Risks:** Hysteresis too large could feel sticky when intentionally switching targets; capped at `0.15` score margin so deliberate aim switches immediately.
- **Status:** `prototyping` (implemented in `remake_core::targeting`, covered by unit and test-room automated tests).
