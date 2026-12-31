//! Spell roster, unlock tracking, and cooldown management.

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SpellId {
    Alohomora,
    Lumos,
    Flipendo,
    Rictusempra,
    Skurge,
    Diffindo,
    Spongify,
}

impl SpellId {
    pub fn as_str(self) -> &'static str {
        match self {
            SpellId::Alohomora => "alohomora",
            SpellId::Lumos => "lumos",
            SpellId::Flipendo => "flipendo",
            SpellId::Rictusempra => "rictusempra",
            SpellId::Skurge => "skurge",
            SpellId::Diffindo => "diffindo",
            SpellId::Spongify => "spongify",
        }
    }

    pub fn display_name(self) -> &'static str {
        match self {
            SpellId::Alohomora => "Alohomora",
            SpellId::Lumos => "Lumos",
            SpellId::Flipendo => "Flipendo",
            SpellId::Rictusempra => "Rictusempra",
            SpellId::Skurge => "Skurge",
            SpellId::Diffindo => "Diffindo",
            SpellId::Spongify => "Spongify",
        }
    }

    pub fn from_str_id(value: &str) -> Option<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "alohomora" => Some(Self::Alohomora),
            "lumos" => Some(Self::Lumos),
            "flipendo" => Some(Self::Flipendo),
            "rictusempra" => Some(Self::Rictusempra),
            "skurge" => Some(Self::Skurge),
            "diffindo" => Some(Self::Diffindo),
            "spongify" => Some(Self::Spongify),
            _ => None,
        }
    }

    pub fn cooldown_sec(self) -> f32 {
        match self {
            SpellId::Flipendo => 0.45,
            SpellId::Alohomora => 0.50,
            SpellId::Lumos => 0.35,
            SpellId::Rictusempra => 0.45,
            SpellId::Skurge => 0.55,
            SpellId::Diffindo => 0.50,
            SpellId::Spongify => 0.50,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SpellBook {
    pub unlocked: Vec<SpellId>,
    pub equipped: SpellId,
}

impl Default for SpellBook {
    fn default() -> Self {
        Self {
            unlocked: vec![SpellId::Flipendo, SpellId::Alohomora, SpellId::Lumos],
            equipped: SpellId::Flipendo,
        }
    }
}

impl SpellBook {
    pub fn unlock(&mut self, spell: SpellId) -> bool {
        if self.unlocked.contains(&spell) {
            return false;
        }
        self.unlocked.push(spell);
        true
    }

    pub fn equip(&mut self, spell: SpellId) -> bool {
        if self.unlocked.contains(&spell) {
            self.equipped = spell;
            true
        } else {
            false
        }
    }

    pub fn cycle_next(&mut self) -> SpellId {
        if self.unlocked.is_empty() {
            return self.equipped;
        }
        let idx = self
            .unlocked
            .iter()
            .position(|&s| s == self.equipped)
            .unwrap_or(0);
        let next = (idx + 1) % self.unlocked.len();
        self.equipped = self.unlocked[next];
        self.equipped
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_book_contains_starting_spells_and_cycles() {
        let mut book = SpellBook::default();
        assert_eq!(book.equipped, SpellId::Flipendo);
        assert!(book.unlocked.contains(&SpellId::Alohomora));
        assert!(book.unlocked.contains(&SpellId::Lumos));
        assert!(!book.equip(SpellId::Rictusempra));
        assert!(book.unlock(SpellId::Rictusempra));
        assert!(!book.unlock(SpellId::Rictusempra));
        assert!(book.equip(SpellId::Rictusempra));
        assert_eq!(book.cycle_next(), SpellId::Flipendo);
    }
}
