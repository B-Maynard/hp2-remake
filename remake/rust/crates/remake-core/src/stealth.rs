//! Stealth detection meter (Muggle/Prefect sightlines) and Polyjuice disguise
//! actor-swap rules (`SleepingGoyle` / `HarryToGoyleTrigger`).

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ActorIdentity {
    Harry,
    GoyleDisguise,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StealthSequenceState {
    pub identity: ActorIdentity,
    pub detection_meter: f32, // 0.0..=1.0
    pub caught_count: u32,
    pub goyle_sleeping: bool,
    pub disguise_duration_sec: f32,
    pub disguise_remaining_sec: f32,
    pub infiltrated_common_room: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StealthTickResult {
    pub detection_meter: f32,
    pub caught: bool,
    pub identity: ActorIdentity,
    pub disguise_expired: bool,
}

impl Default for StealthSequenceState {
    fn default() -> Self {
        Self {
            identity: ActorIdentity::Harry,
            detection_meter: 0.0,
            caught_count: 0,
            goyle_sleeping: false,
            disguise_duration_sec: 45.0,
            disguise_remaining_sec: 0.0,
            infiltrated_common_room: false,
        }
    }
}

impl StealthSequenceState {
    pub fn reset(&mut self) {
        *self = Self::default();
    }

    pub fn knock_out_goyle(&mut self) {
        self.goyle_sleeping = true;
    }

    pub fn trigger_harry_to_goyle(&mut self) -> bool {
        if !self.goyle_sleeping {
            return false;
        }
        self.identity = ActorIdentity::GoyleDisguise;
        self.disguise_remaining_sec = self.disguise_duration_sec;
        self.detection_meter = 0.0;
        true
    }

    /// Steps detection gauge and disguise timer.
    /// In Goyle disguise, prefect detection rate is reduced to zero unless disguise wears off.
    pub fn tick(&mut self, dt: f32, in_sight_cone: bool) -> StealthTickResult {
        let dt = dt.max(0.0);
        let mut disguise_expired = false;

        if self.identity == ActorIdentity::GoyleDisguise {
            self.disguise_remaining_sec = (self.disguise_remaining_sec - dt).max(0.0);
            if self.disguise_remaining_sec == 0.0 {
                self.identity = ActorIdentity::Harry;
                disguise_expired = true;
            }
        }

        let effective_spotted = in_sight_cone && self.identity == ActorIdentity::Harry;
        if effective_spotted {
            self.detection_meter = (self.detection_meter + dt * 0.65).min(1.0);
        } else {
            self.detection_meter = (self.detection_meter - dt * 0.35).max(0.0);
        }

        let mut caught = false;
        if self.detection_meter >= 1.0 {
            caught = true;
            self.caught_count += 1;
            self.detection_meter = 0.0;
        }

        StealthTickResult {
            detection_meter: self.detection_meter,
            caught,
            identity: self.identity,
            disguise_expired,
        }
    }

    pub fn complete_infiltration(&mut self) -> bool {
        if self.identity != ActorIdentity::GoyleDisguise {
            return false;
        }
        self.infiltrated_common_room = true;
        // Restore Harry cleanly upon sequence exit.
        self.identity = ActorIdentity::Harry;
        self.disguise_remaining_sec = 0.0;
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stealth_detection_resets_and_polyjuice_enables_infiltration() {
        let mut s = StealthSequenceState::default();
        // Cannot transform before Goyle is sleeping.
        assert!(!s.trigger_harry_to_goyle());

        // Being spotted fills detection meter and catches Harry cleanly.
        let r1 = s.tick(1.0, true);
        assert!(!r1.caught && r1.detection_meter > 0.6);
        let r2 = s.tick(0.8, true);
        assert!(r2.caught);
        assert_eq!(s.caught_count, 1);
        assert_eq!(s.detection_meter, 0.0);

        // Knock out Goyle -> transform -> prefect sightline no longer detects Harry.
        s.knock_out_goyle();
        assert!(s.trigger_harry_to_goyle());
        assert_eq!(s.identity, ActorIdentity::GoyleDisguise);
        let r3 = s.tick(2.0, true);
        assert!(!r3.caught);
        assert_eq!(r3.detection_meter, 0.0);

        // Completing infiltration succeeds and restores Harry.
        assert!(s.complete_infiltration());
        assert_eq!(s.identity, ActorIdentity::Harry);
        assert!(s.infiltrated_common_room);
    }
}
