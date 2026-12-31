//! Single session owner for slot binding, progression flags, inventory, settings, and travel guards.

use std::collections::BTreeSet;

use serde::{Deserialize, Serialize};

use crate::economy::InventoryState;
use crate::spells::{SpellBook, SpellId};

pub const SLOT_COUNT: usize = 6;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct UserSettings {
    /// Empty selects the locale detected by Godot.
    #[serde(default)]
    pub text_locale: String,
    pub cinematic_black_bars: bool,
    pub subtitles_enabled: bool,
    pub master_volume: f32,
    pub dialogue_volume: f32,
    pub effects_volume: f32,
    pub music_volume: f32,
    pub mouse_sensitivity: f32,
    pub invert_y: bool,
    pub auto_center_camera: bool,
}

impl Default for UserSettings {
    fn default() -> Self {
        Self {
            text_locale: String::new(),
            cinematic_black_bars: true,
            subtitles_enabled: true,
            master_volume: 0.85,
            dialogue_volume: 1.0,
            effects_volume: 0.9,
            music_volume: 0.75,
            mouse_sensitivity: 0.22,
            invert_y: false,
            auto_center_camera: false,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SessionState {
    pub active_slot: Option<u8>,
    pub current_visit: String,
    pub player_position: [f32; 3],
    pub player_yaw: f32,
    pub has_saved_transform: bool,
    pub health: i32,
    pub max_health: i32,
    pub beans: i32,
    #[serde(default)]
    pub house_points: i32,
    #[serde(default)]
    pub inventory: InventoryState,
    pub spell_book: SpellBook,
    pub collected_ids: BTreeSet<String>,
    pub flags: BTreeSet<String>,
    #[serde(skip)]
    pub transition_in_flight: Option<String>,
}

impl Default for SessionState {
    fn default() -> Self {
        Self {
            active_slot: None,
            current_visit: "Startup".to_string(),
            player_position: [0.0, 0.0, 0.0],
            player_yaw: 0.0,
            has_saved_transform: false,
            health: 100,
            max_health: 100,
            beans: 0,
            house_points: 0,
            inventory: InventoryState::default(),
            spell_book: SpellBook::default(),
            collected_ids: BTreeSet::new(),
            flags: BTreeSet::new(),
            transition_in_flight: None,
        }
    }
}

impl SessionState {
    pub fn start_new_game(&mut self, slot: u8) -> Result<(), String> {
        if usize::from(slot) >= SLOT_COUNT {
            return Err(format!("slot {slot} out of range (0..{})", SLOT_COUNT));
        }
        *self = Self {
            active_slot: Some(slot),
            current_visit: "Startup".to_string(),
            ..Self::default()
        };
        Ok(())
    }

    /// Single-fire transition guard: returns true only when no transition is already in flight.
    pub fn begin_transition(&mut self, target_visit: &str) -> bool {
        if self.transition_in_flight.is_some() {
            return false;
        }
        self.transition_in_flight = Some(target_visit.to_string());
        true
    }

    pub fn complete_transition(&mut self, visit: &str) {
        self.current_visit = visit.to_string();
        self.transition_in_flight = None;
    }

    /// Marks a progression flag; returns true only on the first transition from unset -> set.
    pub fn set_flag_once(&mut self, flag: &str) -> bool {
        self.flags.insert(flag.to_string())
    }

    pub fn has_flag(&self, flag: &str) -> bool {
        self.flags.contains(flag)
    }

    /// Collects a unique world item at most once across revisits and reloads.
    pub fn collect_unique(&mut self, item_id: &str, bean_delta: i32) -> bool {
        if self.collected_ids.insert(item_id.to_string()) {
            self.beans = self.beans.saturating_add(bean_delta.max(0));
            true
        } else {
            false
        }
    }

    pub fn update_player_transform(&mut self, pos: [f32; 3], yaw: f32) {
        self.player_position = pos;
        self.player_yaw = yaw;
        self.has_saved_transform = true;
    }

    pub fn unlock_spell(&mut self, spell: SpellId) -> bool {
        self.spell_book.unlock(spell)
    }

    pub fn add_house_points(&mut self, delta: i32) {
        self.house_points = self.house_points.saturating_add(delta.max(0));
    }

    /// Respawns player health while preserving all unlocked flags, spells, and unique collectibles.
    pub fn respawn_at_full_health(&mut self) {
        self.health = self.max_health.max(1);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transition_guard_blocks_double_skip() {
        let mut session = SessionState::default();
        assert!(session.begin_transition("FlyingFordCutScene"));
        assert!(!session.begin_transition("Adv1Willow"));
        session.complete_transition("FlyingFordCutScene");
        assert_eq!(session.current_visit, "FlyingFordCutScene");
        assert!(session.begin_transition("Adv1Willow"));
    }

    #[test]
    fn unique_items_and_flags_award_once() {
        let mut session = SessionState::default();
        assert!(session.set_flag_once("willow_gate_unlocked"));
        assert!(!session.set_flag_once("willow_gate_unlocked"));
        assert!(session.collect_unique("willow_bean_01", 5));
        assert!(!session.collect_unique("willow_bean_01", 5));
        assert_eq!(session.beans, 5);
    }
}
