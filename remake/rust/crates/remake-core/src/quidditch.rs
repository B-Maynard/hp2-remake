//! Quidditch broomstick flight physics helper and Golden Snitch chase/catch state machine.

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct QuidditchMatchState {
    pub player_score: i32,
    pub opponent_score: i32,
    pub boost_energy: f32,
    pub snitch_progress: f32,
    pub snitch_catch_radius: f32,
    pub snitch_caught: bool,
    pub elapsed_sec: f32,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct QuidditchTickResult {
    pub in_catch_window: bool,
    pub snitch_progress: f32,
    pub snitch_caught: bool,
    pub player_score: i32,
}

impl Default for QuidditchMatchState {
    fn default() -> Self {
        Self {
            player_score: 0,
            opponent_score: 0,
            boost_energy: 1.0,
            snitch_progress: 0.0,
            snitch_catch_radius: 4.5,
            snitch_caught: false,
            elapsed_sec: 0.0,
        }
    }
}

impl QuidditchMatchState {
    pub fn reset(&mut self) {
        *self = Self::default();
    }

    pub fn pass_ring(&mut self) {
        if self.snitch_caught {
            return;
        }
        self.boost_energy = (self.boost_energy + 0.35).min(1.0);
        self.player_score += 10;
    }

    pub fn tick(
        &mut self,
        dt: f32,
        distance_to_snitch: f32,
        boosting: bool,
        grab_pressed: bool,
    ) -> QuidditchTickResult {
        if self.snitch_caught {
            return QuidditchTickResult {
                in_catch_window: false,
                snitch_progress: 1.0,
                snitch_caught: true,
                player_score: self.player_score,
            };
        }
        let dt = dt.max(0.0);
        self.elapsed_sec += dt;

        if boosting && self.boost_energy > 0.0 {
            self.boost_energy = (self.boost_energy - dt * 0.35).max(0.0);
        } else {
            self.boost_energy = (self.boost_energy + dt * 0.12).min(1.0);
        }

        let in_window = distance_to_snitch <= self.snitch_catch_radius;
        if in_window {
            self.snitch_progress = (self.snitch_progress + dt * 0.75).min(1.0);
            if grab_pressed || self.snitch_progress >= 1.0 {
                self.snitch_caught = true;
                self.snitch_progress = 1.0;
                self.player_score += 150;
            }
        } else {
            self.snitch_progress = (self.snitch_progress - dt * 0.25).max(0.0);
        }

        QuidditchTickResult {
            in_catch_window: in_window,
            snitch_progress: self.snitch_progress,
            snitch_caught: self.snitch_caught,
            player_score: self.player_score,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quidditch_rings_boost_and_snitch_catch_award_150_points() {
        let mut q = QuidditchMatchState::default();
        q.pass_ring();
        assert_eq!(q.player_score, 10);

        let far = q.tick(0.5, 18.0, true, true);
        assert!(!far.in_catch_window);
        assert!(!far.snitch_caught);

        let close = q.tick(0.2, 2.5, false, true);
        assert!(close.in_catch_window);
        assert!(close.snitch_caught);
        assert_eq!(close.player_score, 160);

        // Subsequent ticks cannot re-award Snitch points.
        let after = q.tick(0.5, 1.0, false, true);
        assert_eq!(after.player_score, 160);
    }
}
