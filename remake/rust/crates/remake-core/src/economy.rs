//! Inventory, Bertie Bott's Beans economy, Vendor purchases, Cauldron potion brewing,
//! Wizard Card collection & card-lock gates, and Bean Bonus Room timer.

use std::collections::BTreeSet;

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CardTier {
    Bronze,
    Silver,
    Gold,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct VendorOffer {
    pub item_id: String,
    pub display_name: String,
    pub bean_cost: i32,
    pub unique: bool,
    pub grant_kind: String, // "ingredient_mucus", "ingredient_bark", "broom_nimbus2001", "card_bronze", "health_upgrade"
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct InventoryState {
    pub flobberworm_mucus: i32,
    pub wiggenbark: i32,
    pub wiggenweld_potions: i32,
    pub bronze_cards: BTreeSet<String>,
    pub silver_cards: BTreeSet<String>,
    pub gold_cards: BTreeSet<String>,
    pub owned_equipment: BTreeSet<String>,
    pub purchased_unique_offers: BTreeSet<String>,
}

impl Default for InventoryState {
    fn default() -> Self {
        Self {
            flobberworm_mucus: 1,
            wiggenbark: 1,
            wiggenweld_potions: 1,
            bronze_cards: BTreeSet::new(),
            silver_cards: BTreeSet::new(),
            gold_cards: BTreeSet::new(),
            owned_equipment: BTreeSet::new(),
            purchased_unique_offers: BTreeSet::new(),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PurchaseOutcome {
    pub ok: bool,
    pub reason: String,
    pub remaining_beans: i32,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BrewOutcome {
    pub ok: bool,
    pub reason: String,
    pub potions: i32,
    pub mucus: i32,
    pub bark: i32,
}

impl InventoryState {
    pub fn collect_card(&mut self, tier: CardTier, card_id: &str) -> bool {
        match tier {
            CardTier::Bronze => self.bronze_cards.insert(card_id.to_string()),
            CardTier::Silver => self.silver_cards.insert(card_id.to_string()),
            CardTier::Gold => self.gold_cards.insert(card_id.to_string()),
        }
    }

    pub fn card_count(&self, tier: CardTier) -> usize {
        match tier {
            CardTier::Bronze => self.bronze_cards.len(),
            CardTier::Silver => self.silver_cards.len(),
            CardTier::Gold => self.gold_cards.len(),
        }
    }

    pub fn meets_card_lock(&self, req_bronze: usize, req_silver: usize, req_gold: usize) -> bool {
        self.bronze_cards.len() >= req_bronze
            && self.silver_cards.len() >= req_silver
            && self.gold_cards.len() >= req_gold
    }

    pub fn brew_wiggenweld(&mut self) -> BrewOutcome {
        if self.flobberworm_mucus < 1 || self.wiggenbark < 1 {
            return BrewOutcome {
                ok: false,
                reason: "missing_ingredients".to_string(),
                potions: self.wiggenweld_potions,
                mucus: self.flobberworm_mucus,
                bark: self.wiggenbark,
            };
        }
        self.flobberworm_mucus -= 1;
        self.wiggenbark -= 1;
        self.wiggenweld_potions += 1;
        BrewOutcome {
            ok: true,
            reason: "brewed".to_string(),
            potions: self.wiggenweld_potions,
            mucus: self.flobberworm_mucus,
            bark: self.wiggenbark,
        }
    }

    pub fn consume_potion(&mut self) -> bool {
        if self.wiggenweld_potions > 0 {
            self.wiggenweld_potions -= 1;
            true
        } else {
            false
        }
    }
}

pub fn default_vendor_catalog() -> Vec<VendorOffer> {
    vec![
        VendorOffer {
            item_id: "offer_mucus".to_string(),
            display_name: "Flobberworm Mucus".to_string(),
            bean_cost: 5,
            unique: false,
            grant_kind: "ingredient_mucus".to_string(),
        },
        VendorOffer {
            item_id: "offer_bark".to_string(),
            display_name: "Wiggenbark".to_string(),
            bean_cost: 5,
            unique: false,
            grant_kind: "ingredient_bark".to_string(),
        },
        VendorOffer {
            item_id: "offer_nimbus2001".to_string(),
            display_name: "Nimbus 2001".to_string(),
            bean_cost: 15,
            unique: true,
            grant_kind: "broom_nimbus2001".to_string(),
        },
        VendorOffer {
            item_id: "offer_card_bronze_vendor".to_string(),
            display_name: "Bronze Wizard Card (Gilderoy Lockhart)".to_string(),
            bean_cost: 10,
            unique: true,
            grant_kind: "card_bronze".to_string(),
        },
        VendorOffer {
            item_id: "offer_health_upgrade".to_string(),
            display_name: "Stamina Tonic (+20 Max HP)".to_string(),
            bean_cost: 20,
            unique: true,
            grant_kind: "health_upgrade".to_string(),
        },
    ]
}

pub fn purchase_offer(
    offer_id: &str,
    beans: &mut i32,
    max_health: &mut i32,
    health: &mut i32,
    inv: &mut InventoryState,
) -> PurchaseOutcome {
    let catalog = default_vendor_catalog();
    let Some(offer) = catalog.into_iter().find(|o| o.item_id == offer_id) else {
        return PurchaseOutcome {
            ok: false,
            reason: "unknown_offer".to_string(),
            remaining_beans: *beans,
        };
    };

    if offer.unique && inv.purchased_unique_offers.contains(&offer.item_id) {
        return PurchaseOutcome {
            ok: false,
            reason: "already_owned".to_string(),
            remaining_beans: *beans,
        };
    }

    if *beans < offer.bean_cost {
        return PurchaseOutcome {
            ok: false,
            reason: "insufficient_beans".to_string(),
            remaining_beans: *beans,
        };
    }

    *beans -= offer.bean_cost;
    if offer.unique {
        inv.purchased_unique_offers.insert(offer.item_id.clone());
    }

    match offer.grant_kind.as_str() {
        "ingredient_mucus" => inv.flobberworm_mucus += 1,
        "ingredient_bark" => inv.wiggenbark += 1,
        "broom_nimbus2001" => {
            inv.owned_equipment.insert("nimbus_2001".to_string());
        }
        "card_bronze" => {
            inv.collect_card(CardTier::Bronze, "card_bronze_vendor_01");
        }
        "health_upgrade" => {
            *max_health += 20;
            *health = *max_health;
        }
        _ => {}
    }

    PurchaseOutcome {
        ok: true,
        reason: "purchased".to_string(),
        remaining_beans: *beans,
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct BeanBonusRoomState {
    pub duration_sec: f32,
    pub remaining_sec: f32,
    pub beans_collected_this_run: i32,
    pub active: bool,
    pub expired: bool,
}

impl BeanBonusRoomState {
    pub fn new(duration_sec: f32) -> Self {
        let dur = duration_sec.max(5.0);
        Self {
            duration_sec: dur,
            remaining_sec: dur,
            beans_collected_this_run: 0,
            active: true,
            expired: false,
        }
    }

    pub fn tick(&mut self, dt: f32) -> bool {
        if !self.active || self.expired {
            return self.expired;
        }
        self.remaining_sec = (self.remaining_sec - dt.max(0.0)).max(0.0);
        if self.remaining_sec == 0.0 {
            self.active = false;
            self.expired = true;
        }
        self.expired
    }

    pub fn collect_bonus_bean(&mut self, value: i32) -> i32 {
        if !self.active || self.expired {
            return 0;
        }
        let v = value.max(1);
        self.beans_collected_this_run += v;
        v
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn vendor_handles_insufficient_exact_price_and_unique_guard() {
        let mut inv = InventoryState::default();
        let mut beans = 14;
        let mut max_hp = 100;
        let mut hp = 100;

        let fail = purchase_offer("offer_nimbus2001", &mut beans, &mut max_hp, &mut hp, &mut inv);
        assert!(!fail.ok);
        assert_eq!(fail.reason, "insufficient_beans");
        assert_eq!(beans, 14);

        // Exact price succeeds.
        beans = 15;
        let ok = purchase_offer("offer_nimbus2001", &mut beans, &mut max_hp, &mut hp, &mut inv);
        assert!(ok.ok);
        assert_eq!(beans, 0);
        assert!(inv.owned_equipment.contains("nimbus_2001"));

        // Duplicate unique purchase rejected.
        beans = 50;
        let dup = purchase_offer("offer_nimbus2001", &mut beans, &mut max_hp, &mut hp, &mut inv);
        assert!(!dup.ok);
        assert_eq!(dup.reason, "already_owned");
        assert_eq!(beans, 50);
    }

    #[test]
    fn cauldron_brewing_cards_and_bean_room_timer() {
        let mut inv = InventoryState::default();
        let b1 = inv.brew_wiggenweld();
        assert!(b1.ok);
        assert_eq!(inv.wiggenweld_potions, 2);
        let b2 = inv.brew_wiggenweld();
        assert!(!b2.ok);
        assert_eq!(b2.reason, "missing_ingredients");

        assert!(!inv.meets_card_lock(2, 0, 0));
        assert!(inv.collect_card(CardTier::Bronze, "b1"));
        assert!(!inv.collect_card(CardTier::Bronze, "b1"));
        assert!(inv.collect_card(CardTier::Bronze, "b2"));
        assert!(inv.meets_card_lock(2, 0, 0));

        let mut room = BeanBonusRoomState::new(30.0);
        assert_eq!(room.collect_bonus_bean(5), 5);
        assert!(room.tick(35.0));
        assert_eq!(room.collect_bonus_bean(5), 0);
    }
}
