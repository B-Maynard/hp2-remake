//! Combat health, damage, healing, invulnerability windows, and death/respawn rules.
//! Preserves unlocked progression flags, spells, and unique collectibles across death.

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CombatConfig {
    pub invulnerability_sec: f32,
    pub respawn_health_ratio: f32,
}

impl Default for CombatConfig {
    fn default() -> Self {
        Self {
            invulnerability_sec: 0.9,
            respawn_health_ratio: 1.0,
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DamageOutcome {
    Damaged,
    Invulnerable,
    Defeated,
    AlreadyDefeated,
}

#[derive(Clone, Debug, PartialEq)]
pub struct CombatantHealth {
    pub current: i32,
    pub max: i32,
    pub invuln_remaining: f32,
}

impl CombatantHealth {
    pub fn new(max: i32) -> Self {
        let clamped = max.max(1);
        Self {
            current: clamped,
            max: clamped,
            invuln_remaining: 0.0,
        }
    }

    pub fn tick(&mut self, dt: f32) {
        self.invuln_remaining = (self.invuln_remaining - dt.max(0.0)).max(0.0);
    }

    pub fn apply_damage(&mut self, amount: i32, cfg: &CombatConfig) -> DamageOutcome {
        if self.current <= 0 {
            return DamageOutcome::AlreadyDefeated;
        }
        if self.invuln_remaining > 0.0 {
            return DamageOutcome::Invulnerable;
        }
        let dmg = amount.max(0);
        self.current = (self.current - dmg).max(0);
        if self.current == 0 {
            self.invuln_remaining = 0.0;
            DamageOutcome::Defeated
        } else {
            self.invuln_remaining = cfg.invulnerability_sec;
            DamageOutcome::Damaged
        }
    }

    pub fn heal(&mut self, amount: i32) -> i32 {
        let before = self.current;
        self.current = (self.current + amount.max(0)).min(self.max);
        self.current - before
    }

    pub fn respawn(&mut self, cfg: &CombatConfig) {
        let restored = ((self.max as f32) * cfg.respawn_health_ratio.clamp(0.1, 1.0)).round() as i32;
        self.current = restored.clamp(1, self.max);
        self.invuln_remaining = cfg.invulnerability_sec;
    }
}

/// Enemy attack cycle with distinct windup telegraph and readable recovery window.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EnemyActionState {
    Idle,
    Windup,
    Attack,
    Recovery,
    Stunned,
    Defeated,
}

#[derive(Clone, Debug, PartialEq)]
pub struct EnemyCombatState {
    pub id: String,
    pub health: CombatantHealth,
    pub state: EnemyActionState,
    pub state_timer: f32,
    pub windup_sec: f32,
    pub attack_sec: f32,
    pub recovery_sec: f32,
    pub stun_sec: f32,
}

impl EnemyCombatState {
    pub fn new(id: &str, max_hp: i32) -> Self {
        Self {
            id: id.to_string(),
            health: CombatantHealth::new(max_hp),
            state: EnemyActionState::Idle,
            state_timer: 0.6,
            windup_sec: 0.85,
            attack_sec: 0.30,
            recovery_sec: 1.10,
            stun_sec: 1.80,
        }
    }

    pub fn tick(&mut self, dt: f32, player_in_range: bool) -> EnemyActionState {
        let dt = dt.max(0.0);
        self.health.tick(dt);
        if self.state == EnemyActionState::Defeated {
            return self.state;
        }
        self.state_timer = (self.state_timer - dt).max(0.0);
        if self.state_timer > 0.0 {
            return self.state;
        }
        match self.state {
            EnemyActionState::Idle => {
                if player_in_range {
                    self.state = EnemyActionState::Windup;
                    self.state_timer = self.windup_sec;
                }
            }
            EnemyActionState::Windup => {
                self.state = EnemyActionState::Attack;
                self.state_timer = self.attack_sec;
            }
            EnemyActionState::Attack => {
                self.state = EnemyActionState::Recovery;
                self.state_timer = self.recovery_sec;
            }
            EnemyActionState::Recovery | EnemyActionState::Stunned => {
                self.state = EnemyActionState::Idle;
                self.state_timer = 0.45;
            }
            EnemyActionState::Defeated => {}
        }
        self.state
    }

    pub fn hit_by_spell(&mut self, damage: i32, stuns: bool) -> DamageOutcome {
        let cfg = CombatConfig {
            invulnerability_sec: 0.25,
            respawn_health_ratio: 1.0,
        };
        let outcome = self.health.apply_damage(damage, &cfg);
        match outcome {
            DamageOutcome::Defeated => {
                self.state = EnemyActionState::Defeated;
                self.state_timer = 0.0;
            }
            DamageOutcome::Damaged if stuns => {
                self.state = EnemyActionState::Stunned;
                self.state_timer = self.stun_sec;
            }
            _ => {}
        }
        outcome
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn invulnerability_prevents_double_hit_and_respawn_restores_health() {
        let cfg = CombatConfig::default();
        let mut hp = CombatantHealth::new(100);
        assert_eq!(hp.apply_damage(40, &cfg), DamageOutcome::Damaged);
        assert_eq!(hp.current, 60);
        assert_eq!(hp.apply_damage(40, &cfg), DamageOutcome::Invulnerable);
        hp.tick(1.0);
        assert_eq!(hp.apply_damage(70, &cfg), DamageOutcome::Defeated);
        assert_eq!(hp.current, 0);
        hp.respawn(&cfg);
        assert_eq!(hp.current, 100);
    }

    #[test]
    fn enemy_cycles_through_windup_attack_recovery_and_stun() {
        let mut enemy = EnemyCombatState::new("firecrab_01", 30);
        assert_eq!(enemy.tick(0.7, true), EnemyActionState::Windup);
        assert_eq!(enemy.tick(0.9, true), EnemyActionState::Attack);
        assert_eq!(enemy.tick(0.35, true), EnemyActionState::Recovery);
        assert_eq!(enemy.hit_by_spell(15, true), DamageOutcome::Damaged);
        assert_eq!(enemy.state, EnemyActionState::Stunned);
        enemy.tick(0.3, true);
        assert_eq!(enemy.hit_by_spell(20, true), DamageOutcome::Defeated);
        assert_eq!(enemy.state, EnemyActionState::Defeated);
    }
}
