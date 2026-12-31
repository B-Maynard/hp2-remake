//! Spell target prioritization, occlusion rejection, selection hysteresis, and cast resolution.

use serde::{Deserialize, Serialize};

use crate::spells::SpellId;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TargetKind {
    PushableBlock,
    Switch,
    Lock,
    Gargoyle,
    FixedObstacle,
    Creature,
    Ectoplasm,
    VineRope,
    SpongifyPad,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TargetCandidate {
    pub id: String,
    pub kind: TargetKind,
    pub distance: f32,
    /// Cosine of angle between camera/player forward direction and direction to target (`-1.0..=1.0`).
    pub aim_dot: f32,
    /// True when solid level geometry blocks line of sight between wand origin and target.
    pub occluded: bool,
    /// Horizontal unit direction from caster to target (XZ plane).
    pub push_dir_x: f32,
    pub push_dir_z: f32,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TargetPreviewState {
    None,
    Ready,
    Fixed,
    Blocked,
    Cooldown,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TargetPreview {
    pub target_id: Option<String>,
    pub state: TargetPreviewState,
    pub label: String,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CastResolution {
    pub outcome: String,
    pub target_id: Option<String>,
    pub impulse_x: f32,
    pub impulse_y: f32,
    pub impulse_z: f32,
    pub message: String,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TargetingConfig {
    pub max_range: f32,
    pub min_aim_dot: f32,
    pub hysteresis_bonus: f32,
    pub flipendo_push_speed: f32,
    pub flipendo_lift_speed: f32,
}

impl Default for TargetingConfig {
    fn default() -> Self {
        Self {
            max_range: 14.0,
            min_aim_dot: 0.65,
            hysteresis_bonus: 0.15,
            flipendo_push_speed: 6.5,
            flipendo_lift_speed: 1.2,
        }
    }
}

#[derive(Clone, Debug, Default)]
pub struct TargetSelector {
    pub config: TargetingConfig,
    pub active_target_id: Option<String>,
    pub cooldown_remaining: f32,
}

impl TargetSelector {
    pub fn new(config: TargetingConfig) -> Self {
        Self {
            config,
            active_target_id: None,
            cooldown_remaining: 0.0,
        }
    }

    pub fn tick_cooldown(&mut self, dt: f32) {
        self.cooldown_remaining = (self.cooldown_remaining - dt.max(0.0)).max(0.0);
    }

    pub fn is_legal_target(spell: SpellId, kind: TargetKind) -> bool {
        match spell {
            SpellId::Flipendo => matches!(kind, TargetKind::PushableBlock | TargetKind::Switch | TargetKind::Creature),
            SpellId::Alohomora => matches!(kind, TargetKind::Switch | TargetKind::Lock),
            SpellId::Rictusempra => matches!(kind, TargetKind::Creature),
            SpellId::Skurge => matches!(kind, TargetKind::Ectoplasm),
            SpellId::Diffindo => matches!(kind, TargetKind::VineRope),
            SpellId::Spongify => matches!(kind, TargetKind::SpongifyPad),
            SpellId::Lumos => matches!(kind, TargetKind::Gargoyle),
        }
    }

    fn score_candidate(&self, spell: SpellId, c: &TargetCandidate) -> Option<f32> {
        if c.distance <= 0.01 || c.distance > self.config.max_range || c.aim_dot < self.config.min_aim_dot {
            return None;
        }
        let dist_factor = 1.0 - (c.distance / self.config.max_range);
        let aim_factor = (c.aim_dot - self.config.min_aim_dot) / (1.0 - self.config.min_aim_dot).max(0.01);
        let mut score = aim_factor * 1.4 + dist_factor * 0.6;

        // Visible legal targets strongly outrank fixed scenery and occluded targets.
        if !c.occluded && Self::is_legal_target(spell, c.kind) {
            score += 2.0;
        } else if !c.occluded {
            score += 0.5;
        } else {
            score -= 1.0;
        }

        if self.active_target_id.as_deref() == Some(c.id.as_str()) && !c.occluded {
            score += self.config.hysteresis_bonus;
        }
        Some(score)
    }

    pub fn preview(&mut self, spell: SpellId, candidates: &[TargetCandidate]) -> TargetPreview {
        let mut best: Option<(&TargetCandidate, f32)> = None;
        for c in candidates {
            if let Some(score) = self.score_candidate(spell, c) {
                match best {
                    None => best = Some((c, score)),
                    Some((_, best_score)) if score > best_score => best = Some((c, score)),
                    _ => {}
                }
            }
        }

        let Some((winner, _)) = best else {
            self.active_target_id = None;
            return TargetPreview {
                target_id: None,
                state: if self.cooldown_remaining > 0.0 {
                    TargetPreviewState::Cooldown
                } else {
                    TargetPreviewState::None
                },
                label: String::new(),
            };
        };

        self.active_target_id = if winner.occluded {
            None
        } else {
            Some(winner.id.clone())
        };

        if self.cooldown_remaining > 0.0 {
            return TargetPreview {
                target_id: Some(winner.id.clone()),
                state: TargetPreviewState::Cooldown,
                label: "Recharging...".to_string(),
            };
        }

        if winner.occluded {
            return TargetPreview {
                target_id: Some(winner.id.clone()),
                state: TargetPreviewState::Blocked,
                label: "Line of sight blocked".to_string(),
            };
        }

        if Self::is_legal_target(spell, winner.kind) {
            TargetPreview {
                target_id: Some(winner.id.clone()),
                state: TargetPreviewState::Ready,
                label: format!("{} ready", spell.display_name()),
            }
        } else {
            TargetPreview {
                target_id: Some(winner.id.clone()),
                state: TargetPreviewState::Fixed,
                label: "Cannot move fixed object".to_string(),
            }
        }
    }

    pub fn cast(&mut self, spell: SpellId, candidates: &[TargetCandidate]) -> CastResolution {
        if self.cooldown_remaining > 0.0 {
            return CastResolution {
                outcome: "cooldown".to_string(),
                target_id: self.active_target_id.clone(),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Spell recharging".to_string(),
            };
        }

        let preview = self.preview(spell, candidates);
        let Some(target_id) = preview.target_id.clone() else {
            self.cooldown_remaining = spell.cooldown_sec() * 0.5;
            return CastResolution {
                outcome: "no_target".to_string(),
                target_id: None,
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "No valid target".to_string(),
            };
        };

        let Some(chosen) = candidates.iter().find(|c| c.id == target_id) else {
            return CastResolution {
                outcome: "no_target".to_string(),
                target_id: None,
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "No valid target".to_string(),
            };
        };

        self.cooldown_remaining = spell.cooldown_sec();

        if chosen.occluded {
            return CastResolution {
                outcome: "blocked".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Shot blocked by obstacle".to_string(),
            };
        }

        if !Self::is_legal_target(spell, chosen.kind) {
            return CastResolution {
                outcome: "no_effect".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Spell has no effect on fixed scenery".to_string(),
            };
        }

        let dir_len = (chosen.push_dir_x * chosen.push_dir_x + chosen.push_dir_z * chosen.push_dir_z).sqrt();
        let (dx, dz) = if dir_len > 1e-4 {
            (chosen.push_dir_x / dir_len, chosen.push_dir_z / dir_len)
        } else {
            (0.0, -1.0)
        };

        match (spell, chosen.kind) {
            (SpellId::Flipendo, TargetKind::PushableBlock) => CastResolution {
                outcome: "pushed".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: dx * self.config.flipendo_push_speed,
                impulse_y: self.config.flipendo_lift_speed,
                impulse_z: dz * self.config.flipendo_push_speed,
                message: "Flipendo!".to_string(),
            },
            (SpellId::Flipendo, TargetKind::Switch) | (SpellId::Alohomora, TargetKind::Switch) => {
                CastResolution {
                    outcome: "triggered".to_string(),
                    target_id: Some(chosen.id.clone()),
                    impulse_x: 0.0,
                    impulse_y: 0.0,
                    impulse_z: 0.0,
                    message: format!("{} activated switch", spell.display_name()),
                }
            }
            (SpellId::Alohomora, TargetKind::Lock) => CastResolution {
                outcome: "unlocked".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Alohomora unlocked target!".to_string(),
            },
            (SpellId::Lumos, TargetKind::Gargoyle) => CastResolution {
                outcome: "illuminated".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Lumos illuminated gargoyle!".to_string(),
            },
            (SpellId::Skurge, TargetKind::Ectoplasm) => CastResolution {
                outcome: "cleared".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Skurge cleared ectoplasm!".to_string(),
            },
            (SpellId::Diffindo, TargetKind::VineRope) => CastResolution {
                outcome: "severed".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 0.0,
                impulse_z: 0.0,
                message: "Diffindo severed barrier!".to_string(),
            },
            (SpellId::Spongify, TargetKind::SpongifyPad) => CastResolution {
                outcome: "energized".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: 0.0,
                impulse_y: 14.5,
                impulse_z: 0.0,
                message: "Spongify pad energized!".to_string(),
            },
            _ => CastResolution {
                outcome: "hit".to_string(),
                target_id: Some(chosen.id.clone()),
                impulse_x: dx * self.config.flipendo_push_speed * 0.5,
                impulse_y: 0.0,
                impulse_z: dz * self.config.flipendo_push_speed * 0.5,
                message: format!("{} hit", spell.display_name()),
            },
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn block(id: &str, aim_dot: f32, occluded: bool) -> TargetCandidate {
        TargetCandidate {
            id: id.to_string(),
            kind: TargetKind::PushableBlock,
            distance: 5.0,
            aim_dot,
            occluded,
            push_dir_x: 0.0,
            push_dir_z: -1.0,
        }
    }

    fn fixed(id: &str, aim_dot: f32) -> TargetCandidate {
        TargetCandidate {
            id: id.to_string(),
            kind: TargetKind::FixedObstacle,
            distance: 4.5,
            aim_dot,
            occluded: false,
            push_dir_x: 0.0,
            push_dir_z: -1.0,
        }
    }

    #[test]
    fn legal_block_outranks_adjacent_fixed_object() {
        let mut sel = TargetSelector::default();
        let candidates = vec![fixed("pillar", 0.99), block("tr_block_01", 0.92, false)];
        let prev = sel.preview(SpellId::Flipendo, &candidates);
        assert_eq!(prev.target_id.as_deref(), Some("tr_block_01"));
        assert_eq!(prev.state, TargetPreviewState::Ready);
    }

    #[test]
    fn occluded_target_is_never_castable() {
        let mut sel = TargetSelector::default();
        let candidates = vec![block("tr_block_01", 0.99, true)];
        let prev = sel.preview(SpellId::Flipendo, &candidates);
        assert_eq!(prev.state, TargetPreviewState::Blocked);

        let res = sel.cast(SpellId::Flipendo, &candidates);
        assert_eq!(res.outcome, "blocked");
        assert_eq!(res.impulse_x, 0.0);
        assert_eq!(res.impulse_z, 0.0);
    }

    #[test]
    fn rapid_second_cast_is_rejected_during_cooldown() {
        let mut sel = TargetSelector::default();
        let candidates = vec![block("tr_block_01", 0.98, false)];
        let first = sel.cast(SpellId::Flipendo, &candidates);
        assert_eq!(first.outcome, "pushed");
        assert!(first.impulse_z < -5.0);

        let second = sel.cast(SpellId::Flipendo, &candidates);
        assert_eq!(second.outcome, "cooldown");
        assert_eq!(second.impulse_z, 0.0);

        sel.tick_cooldown(0.5);
        let third = sel.cast(SpellId::Flipendo, &candidates);
        assert_eq!(third.outcome, "pushed");
    }

    #[test]
    fn hysteresis_stabilizes_selection_between_close_blocks() {
        let mut sel = TargetSelector::default();
        let first_pass = vec![block("b1", 0.95, false), block("b2", 0.93, false)];
        assert_eq!(sel.preview(SpellId::Flipendo, &first_pass).target_id.as_deref(), Some("b1"));

        // Slight jitter favoring b2 within hysteresis band keeps b1 stable.
        let jitter = vec![block("b1", 0.94, false), block("b2", 0.95, false)];
        assert_eq!(sel.preview(SpellId::Flipendo, &jitter).target_id.as_deref(), Some("b1"));

        // Deliberate aim swing switches to b2.
        let deliberate = vec![block("b1", 0.80, false), block("b2", 0.99, false)];
        assert_eq!(sel.preview(SpellId::Flipendo, &deliberate).target_id.as_deref(), Some("b2"));
    }

    #[test]
    fn alohomora_unlocks_locks_and_lumos_illuminates_gargoyles() {
        let mut sel = TargetSelector::default();
        let lock = vec![TargetCandidate {
            id: "chest_01".to_string(),
            kind: TargetKind::Lock,
            distance: 4.0,
            aim_dot: 0.98,
            occluded: false,
            push_dir_x: 0.0,
            push_dir_z: -1.0,
        }];
        let res_alo = sel.cast(SpellId::Alohomora, &lock);
        assert_eq!(res_alo.outcome, "unlocked");
        assert_eq!(res_alo.target_id.as_deref(), Some("chest_01"));

        sel.tick_cooldown(1.0);
        let garg = vec![TargetCandidate {
            id: "gargoyle_01".to_string(),
            kind: TargetKind::Gargoyle,
            distance: 4.5,
            aim_dot: 0.97,
            occluded: false,
            push_dir_x: 0.0,
            push_dir_z: -1.0,
        }];
        let res_lumos = sel.cast(SpellId::Lumos, &garg);
        assert_eq!(res_lumos.outcome, "illuminated");
        assert_eq!(res_lumos.target_id.as_deref(), Some("gargoyle_01"));
    }
}
