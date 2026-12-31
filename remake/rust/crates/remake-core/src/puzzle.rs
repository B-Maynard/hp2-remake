//! Deterministic pressure-plate and locked-exit puzzle state machine.

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PressurePlatePuzzle {
    pub block_id: String,
    pub plate_id: String,
    pub exit_id: String,
    pub progress_flag: String,
    pub plate_activated: bool,
    pub exit_unlocked: bool,
    pub reward_grants: u32,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum PuzzleEvent {
    PlateActivated,
    ExitUnlocked,
    ProgressAwarded(String),
}

impl PressurePlatePuzzle {
    pub fn new(block_id: &str, plate_id: &str, exit_id: &str, progress_flag: &str) -> Self {
        Self {
            block_id: block_id.to_string(),
            plate_id: plate_id.to_string(),
            exit_id: exit_id.to_string(),
            progress_flag: progress_flag.to_string(),
            plate_activated: false,
            exit_unlocked: false,
            reward_grants: 0,
        }
    }

    /// Commits pressure-plate overlap in explicit deterministic order.
    /// Awards progress at most once even if re-triggered or reset.
    pub fn on_block_entered_plate(&mut self, incoming_block_id: &str) -> Vec<PuzzleEvent> {
        if incoming_block_id != self.block_id {
            return Vec::new();
        }
        let mut events = Vec::new();
        if !self.plate_activated {
            self.plate_activated = true;
            events.push(PuzzleEvent::PlateActivated);
        }
        if !self.exit_unlocked {
            self.exit_unlocked = true;
            events.push(PuzzleEvent::ExitUnlocked);
        }
        if self.reward_grants == 0 {
            self.reward_grants = 1;
            events.push(PuzzleEvent::ProgressAwarded(self.progress_flag.clone()));
        }
        events
    }

    /// Resets the physical block/plate state for room testing without allowing duplicate rewards.
    pub fn reset_physical_state(&mut self) {
        self.plate_activated = false;
        self.exit_unlocked = false;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exit_stays_locked_until_correct_block_activates_plate_and_awards_once() {
        let mut puzzle = PressurePlatePuzzle::new(
            "tr_block_01",
            "tr_plate_01",
            "tr_exit_door_01",
            "test_room_exit_unlocked",
        );
        assert!(!puzzle.exit_unlocked);

        // Wrong object does nothing.
        assert!(puzzle.on_block_entered_plate("tr_pillar_fixed_01").is_empty());
        assert!(!puzzle.exit_unlocked);

        // Correct block activates plate, unlocks exit, awards progress once.
        let events = puzzle.on_block_entered_plate("tr_block_01");
        assert_eq!(
            events,
            vec![
                PuzzleEvent::PlateActivated,
                PuzzleEvent::ExitUnlocked,
                PuzzleEvent::ProgressAwarded("test_room_exit_unlocked".to_string()),
            ]
        );
        assert!(puzzle.exit_unlocked);
        assert_eq!(puzzle.reward_grants, 1);

        // Re-triggering does not duplicate events or rewards.
        assert!(puzzle.on_block_entered_plate("tr_block_01").is_empty());
        assert_eq!(puzzle.reward_grants, 1);

        // Physical reset relocks door for test repeatability, but solving again NEVER awards twice.
        puzzle.reset_physical_state();
        assert!(!puzzle.exit_unlocked);
        let replay = puzzle.on_block_entered_plate("tr_block_01");
        assert_eq!(
            replay,
            vec![PuzzleEvent::PlateActivated, PuzzleEvent::ExitUnlocked]
        );
        assert_eq!(puzzle.reward_grants, 1);
    }
}
