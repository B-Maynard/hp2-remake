//! Multi-phase boss encounter state machine (e.g., Whomping Willow).
//! Guarantees readable windup/attack/vulnerable recovery windows, phase retries on death,
//! and exactly one victory transition.

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BossPhaseWindow {
    Windup,
    Strike,
    Vulnerable,
    Transitioning,
    Defeated,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MultiPhaseBoss {
    pub encounter_id: String,
    pub victory_flag: String,
    pub phase: u32,
    pub max_phases: u32,
    pub phase_hp: i32,
    pub phase_max_hp: i32,
    pub window: BossPhaseWindow,
    pub window_timer: f32,
    pub victory_transitions_fired: u32,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BossHitResult {
    pub accepted: bool,
    pub reason: String,
    pub phase: u32,
    pub phase_hp: i32,
    pub phase_advanced: bool,
    pub victory_triggered: bool,
}

impl MultiPhaseBoss {
    pub fn new(encounter_id: &str, victory_flag: &str, max_phases: u32, hp_per_phase: i32) -> Self {
        Self {
            encounter_id: encounter_id.to_string(),
            victory_flag: victory_flag.to_string(),
            phase: 1,
            max_phases: max_phases.max(1),
            phase_hp: hp_per_phase.max(1),
            phase_max_hp: hp_per_phase.max(1),
            window: BossPhaseWindow::Windup,
            window_timer: 1.0,
            victory_transitions_fired: 0,
        }
    }

    pub fn tick(&mut self, dt: f32) -> BossPhaseWindow {
        if self.window == BossPhaseWindow::Defeated {
            return self.window;
        }
        self.window_timer = (self.window_timer - dt.max(0.0)).max(0.0);
        if self.window_timer > 0.0 {
            return self.window;
        }
        let speed_scale = 1.0 + 0.15 * ((self.phase - 1) as f32);
        match self.window {
            BossPhaseWindow::Windup => {
                self.window = BossPhaseWindow::Strike;
                self.window_timer = (0.45 / speed_scale).max(0.25);
            }
            BossPhaseWindow::Strike => {
                self.window = BossPhaseWindow::Vulnerable;
                self.window_timer = (2.4 / speed_scale).max(1.4);
            }
            BossPhaseWindow::Vulnerable | BossPhaseWindow::Transitioning => {
                self.window = BossPhaseWindow::Windup;
                self.window_timer = (1.15 / speed_scale).max(0.7);
            }
            BossPhaseWindow::Defeated => {}
        }
        self.window
    }

    /// Damage is accepted ONLY during the readable Vulnerable recovery window.
    pub fn apply_weakpoint_hit(&mut self, damage: i32) -> BossHitResult {
        if self.window == BossPhaseWindow::Defeated {
            return BossHitResult {
                accepted: false,
                reason: "already_defeated".to_string(),
                phase: self.phase,
                phase_hp: 0,
                phase_advanced: false,
                victory_triggered: false,
            };
        }
        if self.window != BossPhaseWindow::Vulnerable {
            return BossHitResult {
                accepted: false,
                reason: "guarded_wait_for_recovery".to_string(),
                phase: self.phase,
                phase_hp: self.phase_hp,
                phase_advanced: false,
                victory_triggered: false,
            };
        }

        self.phase_hp = (self.phase_hp - damage.max(1)).max(0);
        if self.phase_hp > 0 {
            return BossHitResult {
                accepted: true,
                reason: "weakpoint_hit".to_string(),
                phase: self.phase,
                phase_hp: self.phase_hp,
                phase_advanced: false,
                victory_triggered: false,
            };
        }

        if self.phase < self.max_phases {
            self.phase += 1;
            self.phase_hp = self.phase_max_hp;
            self.window = BossPhaseWindow::Transitioning;
            self.window_timer = 0.8;
            return BossHitResult {
                accepted: true,
                reason: "phase_advanced".to_string(),
                phase: self.phase,
                phase_hp: self.phase_hp,
                phase_advanced: true,
                victory_triggered: false,
            };
        }

        self.window = BossPhaseWindow::Defeated;
        self.window_timer = 0.0;
        let first_victory = self.victory_transitions_fired == 0;
        if first_victory {
            self.victory_transitions_fired = 1;
        }
        BossHitResult {
            accepted: true,
            reason: "victory".to_string(),
            phase: self.phase,
            phase_hp: 0,
            phase_advanced: false,
            victory_triggered: first_victory,
        }
    }

    /// Retry from the start of the current phase boundary when the player falls.
    pub fn retry_current_phase(&mut self) {
        if self.window == BossPhaseWindow::Defeated {
            return;
        }
        self.phase_hp = self.phase_max_hp;
        self.window = BossPhaseWindow::Windup;
        self.window_timer = 1.0;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn boss_requires_vulnerable_window_retries_phase_and_fires_victory_once() {
        let mut boss = MultiPhaseBoss::new("willow_boss", "willow_boss_defeated", 3, 20);
        // Guarded during windup.
        assert!(!boss.apply_weakpoint_hit(20).accepted);

        // Advance windup -> strike -> vulnerable.
        assert_eq!(boss.tick(1.1), BossPhaseWindow::Strike);
        assert_eq!(boss.tick(0.5), BossPhaseWindow::Vulnerable);

        // Finish phase 1.
        let p1 = boss.apply_weakpoint_hit(20);
        assert!(p1.accepted && p1.phase_advanced && !p1.victory_triggered);
        assert_eq!(boss.phase, 2);

        // Simulate partial phase 2 damage then player death -> retry resets phase 2 HP only.
        boss.tick(0.9);
        boss.tick(1.2);
        boss.tick(0.5);
        assert_eq!(boss.window, BossPhaseWindow::Vulnerable);
        assert!(boss.apply_weakpoint_hit(10).accepted);
        assert_eq!(boss.phase_hp, 10);

        boss.retry_current_phase();
        assert_eq!(boss.phase, 2);
        assert_eq!(boss.phase_hp, 20);
        assert_eq!(boss.window, BossPhaseWindow::Windup);

        // Complete phases 2 and 3.
        for expected_victory in [false, true] {
            boss.tick(1.2);
            boss.tick(0.6);
            assert_eq!(boss.window, BossPhaseWindow::Vulnerable);
            let res = boss.apply_weakpoint_hit(20);
            assert_eq!(res.victory_triggered, expected_victory);
            if !expected_victory {
                boss.tick(0.9);
            }
        }
        assert_eq!(boss.victory_transitions_fired, 1);
        // Extra hits after defeat never fire victory again.
        assert!(!boss.apply_weakpoint_hit(20).victory_triggered);
        assert_eq!(boss.victory_transitions_fired, 1);
    }
}
