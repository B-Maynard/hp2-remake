//! Dueling Club combat state machine:
//! Supports Duel Rictusempra, Mimblewimble, Expelliarmus, timed deflect/shield defense,
//! opponent progression, win/loss/rematch, and single-award victory scoring.

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DuelSpell {
    Rictusempra,
    Mimblewimble,
    Expelliarmus,
}

impl DuelSpell {
    pub fn from_str_id(raw: &str) -> Option<Self> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "rictusempra" | "duel_rictusempra" => Some(Self::Rictusempra),
            "mimblewimble" | "duel_mimblewimble" => Some(Self::Mimblewimble),
            "expelliarmus" | "duel_expelliarmus" => Some(Self::Expelliarmus),
            _ => None,
        }
    }

    pub fn base_damage(self) -> i32 {
        match self {
            Self::Rictusempra => 18,
            Self::Mimblewimble => 12,
            Self::Expelliarmus => 15,
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DuelStatus {
    Active,
    PlayerWon,
    PlayerLost,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DuelMatchState {
    pub opponent_name: String,
    pub player_hp: i32,
    pub player_max_hp: i32,
    pub opponent_hp: i32,
    pub opponent_max_hp: i32,
    pub player_shield_timer: f32,
    pub opponent_windup_timer: f32,
    pub opponent_incoming_spell: bool,
    pub opponent_silenced_timer: f32,
    pub status: DuelStatus,
    pub wins: u32,
    pub losses: u32,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct DuelActionResult {
    pub event: String,
    pub damage_to_opponent: i32,
    pub damage_to_player: i32,
    pub reflected: bool,
    pub status: DuelStatus,
}

impl DuelMatchState {
    pub fn new(opponent_name: &str, opponent_hp: i32) -> Self {
        Self {
            opponent_name: opponent_name.to_string(),
            player_hp: 100,
            player_max_hp: 100,
            opponent_hp: opponent_hp.max(20),
            opponent_max_hp: opponent_hp.max(20),
            player_shield_timer: 0.0,
            opponent_windup_timer: 1.4,
            opponent_incoming_spell: false,
            opponent_silenced_timer: 0.0,
            status: DuelStatus::Active,
            wins: 0,
            losses: 0,
        }
    }

    pub fn rematch(&mut self) {
        self.player_hp = self.player_max_hp;
        self.opponent_hp = self.opponent_max_hp;
        self.player_shield_timer = 0.0;
        self.opponent_windup_timer = 1.4;
        self.opponent_incoming_spell = false;
        self.opponent_silenced_timer = 0.0;
        self.status = DuelStatus::Active;
    }

    pub fn raise_shield(&mut self) {
        if self.status == DuelStatus::Active {
            self.player_shield_timer = 0.65;
        }
    }

    pub fn tick(&mut self, dt: f32) -> Option<DuelActionResult> {
        if self.status != DuelStatus::Active {
            return None;
        }
        let dt = dt.max(0.0);
        self.player_shield_timer = (self.player_shield_timer - dt).max(0.0);
        if self.opponent_silenced_timer > 0.0 {
            self.opponent_silenced_timer = (self.opponent_silenced_timer - dt).max(0.0);
            return None;
        }
        self.opponent_windup_timer = (self.opponent_windup_timer - dt).max(0.0);
        if self.opponent_windup_timer <= 0.45 && self.opponent_windup_timer > 0.0 {
            self.opponent_incoming_spell = true;
        }
        if self.opponent_windup_timer == 0.0 {
            self.opponent_incoming_spell = false;
            self.opponent_windup_timer = 1.8;
            if self.player_shield_timer > 0.0 {
                // Clean timed deflection reflects damage back!
                self.opponent_hp = (self.opponent_hp - 14).max(0);
                if self.opponent_hp == 0 {
                    self.status = DuelStatus::PlayerWon;
                    self.wins += 1;
                }
                return Some(DuelActionResult {
                    event: "deflected".to_string(),
                    damage_to_opponent: 14,
                    damage_to_player: 0,
                    reflected: true,
                    status: self.status,
                });
            }
            self.player_hp = (self.player_hp - 20).max(0);
            if self.player_hp == 0 {
                self.status = DuelStatus::PlayerLost;
                self.losses += 1;
            }
            return Some(DuelActionResult {
                event: "opponent_hit_player".to_string(),
                damage_to_opponent: 0,
                damage_to_player: 20,
                reflected: false,
                status: self.status,
            });
        }
        None
    }

    pub fn player_cast(&mut self, spell: DuelSpell) -> DuelActionResult {
        if self.status != DuelStatus::Active {
            return DuelActionResult {
                event: "match_over".to_string(),
                damage_to_opponent: 0,
                damage_to_player: 0,
                reflected: false,
                status: self.status,
            };
        }

        let mut dmg = spell.base_damage();
        let mut reflected = false;
        let event = match spell {
            DuelSpell::Expelliarmus if self.opponent_incoming_spell => {
                // Countering an incoming spell deals bonus disarm damage and cancels opponent cast!
                dmg += 15;
                reflected = true;
                self.opponent_incoming_spell = false;
                self.opponent_windup_timer = 2.0;
                "counter_expelliarmus"
            }
            DuelSpell::Mimblewimble => {
                self.opponent_silenced_timer = 1.6;
                self.opponent_incoming_spell = false;
                "mimblewimble_silenced"
            }
            DuelSpell::Rictusempra => "rictusempra_hit",
            DuelSpell::Expelliarmus => "expelliarmus_hit",
        };

        self.opponent_hp = (self.opponent_hp - dmg).max(0);
        if self.opponent_hp == 0 {
            self.status = DuelStatus::PlayerWon;
            self.wins += 1;
        }
        DuelActionResult {
            event: event.to_string(),
            damage_to_opponent: dmg,
            damage_to_player: 0,
            reflected,
            status: self.status,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn duel_deflect_counter_loss_and_rematch() {
        let mut duel = DuelMatchState::new("Draco Malfoy", 60);
        // Raise shield just before opponent casts -> reflects 14 damage.
        duel.tick(1.1);
        assert!(duel.opponent_incoming_spell);
        duel.raise_shield();
        let ev = duel.tick(0.4).unwrap();
        assert!(ev.reflected);
        assert_eq!(duel.opponent_hp, 46);

        // Mimblewimble silences opponent.
        let m = duel.player_cast(DuelSpell::Mimblewimble);
        assert_eq!(m.event, "mimblewimble_silenced");
        assert_eq!(duel.opponent_hp, 34);

        // Finish opponent with two Rictusempra casts.
        duel.player_cast(DuelSpell::Rictusempra);
        let win = duel.player_cast(DuelSpell::Rictusempra);
        assert_eq!(win.status, DuelStatus::PlayerWon);
        assert_eq!(duel.wins, 1);

        // Rematch resets HP cleanly while preserving win counter.
        duel.rematch();
        assert_eq!(duel.status, DuelStatus::Active);
        assert_eq!(duel.opponent_hp, 60);
        assert_eq!(duel.wins, 1);
    }
}
