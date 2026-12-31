//! Godot 4.8 GDExtension bridging independent `remake-core` rules into Godot scenes.

use std::path::PathBuf;

use godot::classes::{INode, InputEvent, Node};
use godot::prelude::*;

use remake_core::combat::{CombatConfig, CombatantHealth, DamageOutcome};
use remake_core::duel::{DuelMatchState, DuelSpell};
use remake_core::economy::{default_vendor_catalog, purchase_offer, BeanBonusRoomState, CardTier};
use remake_core::encounter::MultiPhaseBoss;
use remake_core::lesson::{ChallengeRunState, SpellLessonState};
use remake_core::movement::{MovementConfig, MovementInput, MovementState};
use remake_core::puzzle::PressurePlatePuzzle;
use remake_core::quidditch::QuidditchMatchState;
use remake_core::save::SaveService;
use remake_core::session::{SessionState, UserSettings};
use remake_core::spells::SpellId;
use remake_core::stealth::StealthSequenceState;
use remake_core::targeting::{TargetCandidate, TargetPreviewState, TargetSelector};

struct RemakeExtension;

#[gdextension]
unsafe impl ExtensionLibrary for RemakeExtension {}

/// Minimal M1 GDExtension trial probe proving:
/// - scene loading with a Rust node
/// - exported property editing
/// - calling a Rust method from GDScript
/// - receiving Godot input events
/// - clean unloading
#[derive(GodotClass)]
#[class(base=Node)]
pub struct RemakeProbe {
    base: Base<Node>,
    #[export]
    pub trial_counter: i32,
    #[export]
    pub label_text: GString,
    input_events_seen: i32,
}

#[godot_api]
impl INode for RemakeProbe {
    fn init(base: Base<Node>) -> Self {
        Self {
            base,
            trial_counter: 10,
            label_text: GString::from("remake_gdext_ready"),
            input_events_seen: 0,
        }
    }

    fn input(&mut self, _event: Gd<InputEvent>) {
        self.input_events_seen += 1;
    }
}

#[godot_api]
impl RemakeProbe {
    #[func]
    pub fn increment_trial(&mut self, delta: i32) -> i32 {
        self.trial_counter += delta;
        self.trial_counter
    }

    #[func]
    pub fn get_input_events_seen(&self) -> i32 {
        self.input_events_seen
    }

    #[func]
    pub fn ping(&self) -> GString {
        GString::from(&format!(
            "ok:{}:{}",
            self.label_text, self.trial_counter
        ))
    }
}

/// Authoritative gameplay rules, targeting, movement feel, puzzle validation,
/// and versioned atomic save bridge backed by `remake-core`.
#[derive(GodotClass)]
#[class(base=Node)]
pub struct RemakeCoreBridge {
    base: Base<Node>,
    #[export]
    pub move_max_speed: f32,
    #[export]
    pub coyote_time_sec: f32,
    #[export]
    pub jump_buffer_sec: f32,
    session: SessionState,
    save_service: SaveService,
    movement: MovementState,
    targeting: TargetSelector,
    settings: UserSettings,
    puzzles: std::collections::HashMap<String, PressurePlatePuzzle>,
    player_health: CombatantHealth,
    boss: Option<MultiPhaseBoss>,
    lesson: Option<SpellLessonState>,
    challenge: Option<ChallengeRunState>,
    duel: Option<DuelMatchState>,
    quidditch: QuidditchMatchState,
    bean_room: Option<BeanBonusRoomState>,
    stealth: StealthSequenceState,
}

#[godot_api]
impl INode for RemakeCoreBridge {
    fn init(base: Base<Node>) -> Self {
        let default_root = std::env::var("HP2_REMAKE_SAVE_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|_| std::env::temp_dir().join("hp2_remake_saves"));
        let save_service = SaveService::new(default_root);
        let settings = save_service.load_settings();
        let cfg = MovementConfig::default();
        Self {
            base,
            move_max_speed: cfg.max_run_speed,
            coyote_time_sec: cfg.coyote_time_sec,
            jump_buffer_sec: cfg.jump_buffer_sec,
            session: SessionState::default(),
            save_service,
            movement: MovementState::default(),
            targeting: TargetSelector::default(),
            settings,
            puzzles: std::collections::HashMap::new(),
            player_health: CombatantHealth::new(100),
            boss: None,
            lesson: None,
            challenge: None,
            duel: None,
            quidditch: QuidditchMatchState::default(),
            bean_room: None,
            stealth: StealthSequenceState::default(),
        }
    }
}

#[godot_api]
impl RemakeCoreBridge {
    #[func]
    pub fn configure_save_dir(&mut self, path: GString) {
        let raw = path.to_string();
        if !raw.is_empty() {
            self.save_service = SaveService::new(PathBuf::from(raw));
            self.settings = self.save_service.load_settings();
        }
    }

    #[func]
    pub fn get_save_dir(&self) -> GString {
        GString::from(self.save_service.root().to_string_lossy().as_ref())
    }

    #[func]
    pub fn get_slot_summaries_json(&self) -> GString {
        let slots = self.save_service.list_slots();
        let json = serde_json::to_string(&slots).unwrap_or_else(|_| "[]".to_string());
        GString::from(&json)
    }

    #[func]
    pub fn is_slot_occupied(&self, slot: i32) -> bool {
        if !(0..6).contains(&slot) {
            return false;
        }
        self.save_service.is_slot_occupied(slot as u8).unwrap_or(true)
    }

    #[func]
    pub fn start_new_game(&mut self, slot: i32) -> bool {
        if !(0..6).contains(&slot) {
            return false;
        }
        let s = slot as u8;
        if self.save_service.reset_slot(s).is_err() {
            return false;
        }
        if self.session.start_new_game(s).is_err() {
            return false;
        }
        self.movement.reset();
        self.targeting = TargetSelector::default();
        self.puzzles.clear();
        self.player_health = CombatantHealth::new(self.session.max_health);
        self.boss = None;
        self.lesson = None;
        self.challenge = None;
        self.duel = None;
        self.quidditch.reset();
        self.bean_room = None;
        self.stealth.reset();
        true
    }

    #[func]
    pub fn load_slot_json(&mut self, slot: i32) -> GString {
        if !(0..6).contains(&slot) {
            return GString::from(r#"{"ok":false,"error":"slot out of range","error_code":"invalid_slot"}"#);
        }
        match self.save_service.load_slot(slot as u8) {
            Ok(loaded) => {
                let visit = loaded.state.current_visit.clone();
                self.session = loaded.state;
                self.session.transition_in_flight = None;
                self.player_health = CombatantHealth::new(self.session.max_health);
                self.player_health.current = self.session.health.clamp(1, self.session.max_health);
                self.movement.reset();
                self.targeting = TargetSelector::default();
                let payload = serde_json::json!({
                    "ok": true,
                    "visit": visit,
                    "recovered_from_backup": loaded.recovered_from_backup,
                    "beans": self.session.beans,
                    "health": self.session.health,
                });
                GString::from(&payload.to_string())
            }
            Err(err) => {
                let payload = serde_json::json!({
                    "ok": false,
                    "error": err.detail,
                    "error_code": err.code,
                });
                GString::from(&payload.to_string())
            }
        }
    }

    #[func]
    pub fn save_current_game_json(
        &mut self,
        visit: GString,
        position: Vector3,
        yaw: f32,
    ) -> GString {
        let Some(slot) = self.session.active_slot else {
            return GString::from(r#"{"ok":false,"error":"no active save slot","error_code":"no_slot"}"#);
        };
        let visit_str = visit.to_string();
        if !visit_str.is_empty() {
            self.session.current_visit = visit_str;
        }
        self.session
            .update_player_transform([position.x, position.y, position.z], yaw);

        match self.save_service.save_slot(slot, &self.session) {
            Ok(()) => GString::from(
                &serde_json::json!({
                    "ok": true,
                    "slot": slot,
                    "visit": self.session.current_visit,
                })
                .to_string(),
            ),
            Err(err) => GString::from(
                &serde_json::json!({
                    "ok": false,
                    "slot": slot,
                    "error": err,
                    "error_code": "write",
                })
                .to_string(),
            ),
        }
    }

    #[func]
    pub fn begin_transition(&mut self, target_visit: GString) -> bool {
        self.session.begin_transition(&target_visit.to_string())
    }

    #[func]
    pub fn complete_transition(&mut self, visit: GString) {
        self.session.complete_transition(&visit.to_string());
    }

    #[func]
    pub fn get_current_visit(&self) -> GString {
        GString::from(&self.session.current_visit)
    }

    #[func]
    pub fn get_active_slot(&self) -> i32 {
        self.session.active_slot.map(i32::from).unwrap_or(-1)
    }

    #[func]
    pub fn has_saved_transform(&self) -> bool {
        self.session.has_saved_transform
    }

    #[func]
    pub fn get_saved_position(&self) -> Vector3 {
        let p = self.session.player_position;
        Vector3::new(p[0], p[1], p[2])
    }

    #[func]
    pub fn get_saved_yaw(&self) -> f32 {
        self.session.player_yaw
    }

    #[func]
    pub fn set_flag_once(&mut self, flag: GString) -> bool {
        self.session.set_flag_once(&flag.to_string())
    }

    #[func]
    pub fn has_flag(&self, flag: GString) -> bool {
        self.session.has_flag(&flag.to_string())
    }

    #[func]
    pub fn collect_unique_item(&mut self, item_id: GString, bean_delta: i32) -> bool {
        self.session
            .collect_unique(&item_id.to_string(), bean_delta)
    }

    #[func]
    pub fn has_collected(&self, item_id: GString) -> bool {
        self.session.collected_ids.contains(&item_id.to_string())
    }

    #[func]
    pub fn get_beans(&self) -> i32 {
        self.session.beans
    }

    #[func]
    pub fn get_health(&self) -> i32 {
        self.session.health
    }

    #[func]
    pub fn get_max_health(&self) -> i32 {
        self.session.max_health
    }

    #[func]
    pub fn get_equipped_spell(&self) -> GString {
        GString::from(self.session.spell_book.equipped.display_name())
    }

    #[func]
    pub fn get_equipped_spell_id(&self) -> GString {
        GString::from(self.session.spell_book.equipped.as_str())
    }

    #[func]
    pub fn cycle_spell(&mut self) -> GString {
        let next = self.session.spell_book.cycle_next();
        GString::from(next.display_name())
    }

    #[func]
    pub fn equip_spell_by_id(&mut self, spell_id: GString) -> bool {
        if let Some(spell) = SpellId::from_str_id(&spell_id.to_string()) {
            self.session.spell_book.equip(spell)
        } else {
            false
        }
    }

    #[func]
    pub fn reset_movement_state(&mut self) {
        self.movement.reset();
    }

    #[func]
    pub fn step_movement_json(
        &mut self,
        dt: f32,
        wish_x: f32,
        wish_z: f32,
        on_floor: bool,
        jump_just_pressed: bool,
        current_vel: Vector3,
    ) -> GString {
        let cfg = MovementConfig {
            max_run_speed: self.move_max_speed,
            coyote_time_sec: self.coyote_time_sec,
            jump_buffer_sec: self.jump_buffer_sec,
            ..MovementConfig::default()
        };
        let res = self.movement.step(
            &cfg,
            MovementInput {
                dt,
                wish_x,
                wish_z,
                on_floor,
                jump_just_pressed,
            },
            [current_vel.x, current_vel.y, current_vel.z],
        );
        GString::from(
            &serde_json::json!({
                "vx": res.vx,
                "vy": res.vy,
                "vz": res.vz,
                "jumped": res.jumped,
                "used_coyote": res.used_coyote,
                "used_buffer": res.used_buffer,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn preview_target_json(&mut self, candidates_json: GString, dt: f32) -> GString {
        self.targeting.tick_cooldown(dt);
        let candidates: Vec<TargetCandidate> =
            serde_json::from_str(&candidates_json.to_string()).unwrap_or_default();
        let preview = self
            .targeting
            .preview(self.session.spell_book.equipped, &candidates);
        let state_str = match preview.state {
            TargetPreviewState::None => "none",
            TargetPreviewState::Ready => "ready",
            TargetPreviewState::Fixed => "fixed",
            TargetPreviewState::Blocked => "blocked",
            TargetPreviewState::Cooldown => "cooldown",
        };
        GString::from(
            &serde_json::json!({
                "target_id": preview.target_id,
                "state": state_str,
                "label": preview.label,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn cast_spell_json(&mut self, candidates_json: GString) -> GString {
        let candidates: Vec<TargetCandidate> =
            serde_json::from_str(&candidates_json.to_string()).unwrap_or_default();
        let res = self
            .targeting
            .cast(self.session.spell_book.equipped, &candidates);
        let json = serde_json::to_string(&res).unwrap_or_else(|_| "{}".to_string());
        GString::from(&json)
    }

    #[func]
    pub fn register_plate_puzzle(
        &mut self,
        puzzle_id: GString,
        block_id: GString,
        plate_id: GString,
        exit_id: GString,
        progress_flag: GString,
    ) {
        let pid = puzzle_id.to_string();
        let flag = progress_flag.to_string();
        let mut puzzle = PressurePlatePuzzle::new(
            &block_id.to_string(),
            &plate_id.to_string(),
            &exit_id.to_string(),
            &flag,
        );
        if self.session.has_flag(&flag) {
            puzzle.plate_activated = true;
            puzzle.exit_unlocked = true;
            puzzle.reward_grants = 1;
        }
        self.puzzles.insert(pid, puzzle);
    }

    #[func]
    pub fn trigger_plate_overlap_json(
        &mut self,
        puzzle_id: GString,
        incoming_block_id: GString,
    ) -> GString {
        let pid = puzzle_id.to_string();
        let Some(puzzle) = self.puzzles.get_mut(&pid) else {
            return GString::from(r#"{"exit_unlocked":false,"newly_awarded":false}"#);
        };
        let events = puzzle.on_block_entered_plate(&incoming_block_id.to_string());
        let mut newly_awarded = false;
        for ev in &events {
            if let remake_core::puzzle::PuzzleEvent::ProgressAwarded(flag) = ev {
                newly_awarded = self.session.set_flag_once(flag);
            }
        }
        GString::from(
            &serde_json::json!({
                "plate_activated": puzzle.plate_activated,
                "exit_unlocked": puzzle.exit_unlocked,
                "reward_grants": puzzle.reward_grants,
                "newly_awarded": newly_awarded,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn reset_plate_puzzle(&mut self, puzzle_id: GString) {
        if let Some(puzzle) = self.puzzles.get_mut(&puzzle_id.to_string()) {
            puzzle.reset_physical_state();
        }
    }

    #[func]
    pub fn get_settings_json(&self) -> GString {
        let json = serde_json::to_string(&self.settings).unwrap_or_else(|_| "{}".to_string());
        GString::from(&json)
    }

    #[func]
    pub fn save_settings_json(&mut self, settings_json: GString) -> bool {
        let Ok(parsed) = serde_json::from_str::<UserSettings>(&settings_json.to_string()) else {
            return false;
        };
        if self.save_service.save_settings(&parsed).is_err() {
            return false;
        }
        self.settings = parsed;
        true
    }

    // --- M3 Combat, Health & Respawn ---

    #[func]
    pub fn get_house_points(&self) -> i32 {
        self.session.house_points
    }

    #[func]
    pub fn has_spell(&self, spell_id: GString) -> bool {
        SpellId::from_str_id(&spell_id.to_string())
            .map(|s| self.session.spell_book.unlocked.contains(&s))
            .unwrap_or(false)
    }

    #[func]
    pub fn unlock_spell_by_id(&mut self, spell_id: GString) -> bool {
        if let Some(spell) = SpellId::from_str_id(&spell_id.to_string()) {
            self.session.unlock_spell(spell)
        } else {
            false
        }
    }

    #[func]
    pub fn tick_player_combat(&mut self, dt: f32) {
        self.player_health.tick(dt);
    }

    #[func]
    pub fn damage_player_json(&mut self, amount: i32) -> GString {
        let cfg = CombatConfig::default();
        let outcome = self.player_health.apply_damage(amount, &cfg);
        self.session.health = self.player_health.current;
        let outcome_str = match outcome {
            DamageOutcome::Damaged => "damaged",
            DamageOutcome::Invulnerable => "invulnerable",
            DamageOutcome::Defeated => "defeated",
            DamageOutcome::AlreadyDefeated => "already_defeated",
        };
        GString::from(
            &serde_json::json!({
                "outcome": outcome_str,
                "health": self.session.health,
                "max_health": self.session.max_health,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn respawn_player(&mut self) -> i32 {
        let cfg = CombatConfig::default();
        self.player_health.respawn(&cfg);
        self.session.respawn_at_full_health();
        self.session.health
    }

    // --- M3 Multi-Phase Boss Encounter ---

    #[func]
    pub fn start_boss_encounter(
        &mut self,
        encounter_id: GString,
        victory_flag: GString,
        max_phases: i32,
        hp_per_phase: i32,
    ) {
        let flag = victory_flag.to_string();
        let mut boss = MultiPhaseBoss::new(
            &encounter_id.to_string(),
            &flag,
            max_phases.max(1) as u32,
            hp_per_phase.max(1),
        );
        if self.session.has_flag(&flag) {
            boss.window = remake_core::encounter::BossPhaseWindow::Defeated;
            boss.phase = boss.max_phases;
            boss.phase_hp = 0;
            boss.victory_transitions_fired = 1;
        }
        self.boss = Some(boss);
    }

    #[func]
    pub fn tick_boss_json(&mut self, dt: f32) -> GString {
        let Some(boss) = self.boss.as_mut() else {
            return GString::from(r#"{"active":false}"#);
        };
        boss.tick(dt);
        GString::from(
            &serde_json::json!({
                "active": true,
                "phase": boss.phase,
                "max_phases": boss.max_phases,
                "phase_hp": boss.phase_hp,
                "phase_max_hp": boss.phase_max_hp,
                "window": boss.window,
                "victory_transitions_fired": boss.victory_transitions_fired,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn hit_boss_weakpoint_json(&mut self, damage: i32) -> GString {
        let Some(boss) = self.boss.as_mut() else {
            return GString::from(r#"{"accepted":false,"reason":"no_boss"}"#);
        };
        let res = boss.apply_weakpoint_hit(damage);
        let mut newly_set_victory = false;
        if res.victory_triggered {
            newly_set_victory = self.session.set_flag_once(&boss.victory_flag);
        }
        GString::from(
            &serde_json::json!({
                "accepted": res.accepted,
                "reason": res.reason,
                "phase": res.phase,
                "phase_hp": res.phase_hp,
                "phase_advanced": res.phase_advanced,
                "victory_triggered": res.victory_triggered && newly_set_victory,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn retry_boss_phase(&mut self) {
        if let Some(boss) = self.boss.as_mut() {
            boss.retry_current_phase();
        }
        self.respawn_player();
    }

    // --- M3 Spell Lesson & Timed Challenge ---

    #[func]
    pub fn start_spell_lesson(
        &mut self,
        lesson_id: GString,
        reward_spell_id: GString,
        prompts_required: i32,
        pass_threshold: i32,
    ) {
        let spell = SpellId::from_str_id(&reward_spell_id.to_string()).unwrap_or(SpellId::Rictusempra);
        let mut lesson = SpellLessonState::new(
            &lesson_id.to_string(),
            spell,
            prompts_required.max(1) as u32,
            pass_threshold,
        );
        if self.session.spell_book.unlocked.contains(&spell) {
            lesson.spell_awarded_count = 1;
        }
        self.lesson = Some(lesson);
    }

    #[func]
    pub fn submit_lesson_prompt_json(&mut self, accuracy: f32) -> GString {
        let Some(lesson) = self.lesson.as_mut() else {
            return GString::from(r#"{"completed":false,"passed":false}"#);
        };
        let res = lesson.submit_prompt(accuracy);
        if res.newly_unlocked_spell {
            self.session.unlock_spell(lesson.reward_spell);
            self.session.spell_book.equip(lesson.reward_spell);
            self.session
                .set_flag_once(&format!("lesson_passed_{}", lesson.lesson_id));
        }
        GString::from(&serde_json::to_string(&res).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn retry_spell_lesson(&mut self) {
        if let Some(lesson) = self.lesson.as_mut() {
            lesson.retry();
        }
    }

    #[func]
    pub fn start_challenge(&mut self, challenge_id: GString, total_stars: i32, time_limit_sec: f32) {
        let cid = challenge_id.to_string();
        let mut ch = ChallengeRunState::new(&cid, total_stars.max(1) as u32, time_limit_sec);
        if self.session.has_flag(&format!("challenge_cleared_{cid}")) {
            ch.house_points_awarded = true;
        }
        self.challenge = Some(ch);
    }

    #[func]
    pub fn tick_challenge_json(&mut self, dt: f32) -> GString {
        let Some(ch) = self.challenge.as_mut() else {
            return GString::from(r#"{"active":false}"#);
        };
        ch.tick(dt);
        GString::from(
            &serde_json::json!({
                "active": true,
                "stars": ch.star_count(),
                "total_stars": ch.total_stars,
                "time_remaining": ch.time_remaining_sec,
                "failed_timeout": ch.failed_timeout,
                "grade": ch.grade(),
            })
            .to_string(),
        )
    }

    #[func]
    pub fn collect_challenge_star(&mut self, star_id: GString) -> bool {
        self.challenge
            .as_mut()
            .map(|ch| ch.collect_star(&star_id.to_string()))
            .unwrap_or(false)
    }

    #[func]
    pub fn finish_challenge_json(&mut self) -> GString {
        let Some(ch) = self.challenge.as_mut() else {
            return GString::from(r#"{"grade":"incomplete","points":0}"#);
        };
        let (grade, points) = ch.finish();
        if points > 0 {
            self.session.add_house_points(points);
            self.session
                .set_flag_once(&format!("challenge_cleared_{}", ch.challenge_id));
        }
        GString::from(
            &serde_json::json!({
                "grade": grade,
                "points": points,
                "stars": ch.star_count(),
                "house_points_total": self.session.house_points,
            })
            .to_string(),
        )
    }

    // --- M3 Dueling Prototype ---

    #[func]
    pub fn start_duel(&mut self, opponent_name: GString, opponent_hp: i32) {
        self.duel = Some(DuelMatchState::new(&opponent_name.to_string(), opponent_hp));
    }

    #[func]
    pub fn duel_raise_shield(&mut self) {
        if let Some(d) = self.duel.as_mut() {
            d.raise_shield();
        }
    }

    #[func]
    pub fn duel_tick_json(&mut self, dt: f32) -> GString {
        let Some(d) = self.duel.as_mut() else {
            return GString::from(r#"{"active":false}"#);
        };
        let ev = d.tick(dt);
        if d.status == remake_core::duel::DuelStatus::PlayerWon
            && self.session.set_flag_once("duel_01_won")
        {
            self.session.add_house_points(15);
        }
        GString::from(
            &serde_json::json!({
                "active": true,
                "player_hp": d.player_hp,
                "opponent_hp": d.opponent_hp,
                "incoming": d.opponent_incoming_spell,
                "status": d.status,
                "wins": d.wins,
                "losses": d.losses,
                "event": ev,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn duel_cast_json(&mut self, spell_id: GString) -> GString {
        let Some(d) = self.duel.as_mut() else {
            return GString::from(r#"{"event":"no_duel"}"#);
        };
        let spell = DuelSpell::from_str_id(&spell_id.to_string()).unwrap_or(DuelSpell::Rictusempra);
        let res = d.player_cast(spell);
        if d.status == remake_core::duel::DuelStatus::PlayerWon
            && self.session.set_flag_once("duel_01_won")
        {
            self.session.add_house_points(15);
        }
        GString::from(&serde_json::to_string(&res).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn duel_rematch(&mut self) {
        if let Some(d) = self.duel.as_mut() {
            d.rematch();
        }
    }

    // --- M3 Quidditch Flight Prototype ---

    #[func]
    pub fn start_quidditch(&mut self) {
        self.quidditch.reset();
    }

    #[func]
    pub fn quidditch_pass_ring(&mut self) -> i32 {
        self.quidditch.pass_ring();
        self.quidditch.player_score
    }

    #[func]
    pub fn quidditch_tick_json(
        &mut self,
        dt: f32,
        distance_to_snitch: f32,
        boosting: bool,
        grab_pressed: bool,
    ) -> GString {
        let res = self
            .quidditch
            .tick(dt, distance_to_snitch, boosting, grab_pressed);
        if res.snitch_caught && self.session.set_flag_once("quidditch_practice_caught") {
            self.session.add_house_points(25);
        }
        GString::from(
            &serde_json::json!({
                "in_catch_window": res.in_catch_window,
                "snitch_progress": res.snitch_progress,
                "snitch_caught": res.snitch_caught,
                "player_score": res.player_score,
                "boost_energy": self.quidditch.boost_energy,
            })
            .to_string(),
        )
    }

    // --- M4 Economy, Vendor, Cauldron, Wizard Cards & Bean Bonus Room ---

    #[func]
    pub fn get_vendor_catalog_json(&self) -> GString {
        let json = serde_json::to_string(&default_vendor_catalog()).unwrap_or_else(|_| "[]".to_string());
        GString::from(&json)
    }

    #[func]
    pub fn purchase_vendor_offer_json(&mut self, offer_id: GString) -> GString {
        let out = purchase_offer(
            &offer_id.to_string(),
            &mut self.session.beans,
            &mut self.session.max_health,
            &mut self.session.health,
            &mut self.session.inventory,
        );
        self.player_health.max = self.session.max_health;
        self.player_health.current = self.session.health;
        GString::from(&serde_json::to_string(&out).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn brew_wiggenweld_json(&mut self) -> GString {
        let out = self.session.inventory.brew_wiggenweld();
        GString::from(&serde_json::to_string(&out).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn drink_wiggenweld_json(&mut self) -> GString {
        if !self.session.inventory.consume_potion() {
            return GString::from(r#"{"ok":false,"reason":"no_potions"}"#);
        }
        let healed = self.player_health.heal(50);
        self.session.health = self.player_health.current;
        GString::from(
            &serde_json::json!({
                "ok": true,
                "healed": healed,
                "health": self.session.health,
                "potions": self.session.inventory.wiggenweld_potions,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn collect_wizard_card(&mut self, tier: GString, card_id: GString) -> bool {
        let card_tier = match tier.to_string().to_ascii_lowercase().as_str() {
            "silver" => CardTier::Silver,
            "gold" => CardTier::Gold,
            _ => CardTier::Bronze,
        };
        self.session
            .inventory
            .collect_card(card_tier, &card_id.to_string())
    }

    #[func]
    pub fn meets_card_lock(&self, req_bronze: i32, req_silver: i32, req_gold: i32) -> bool {
        self.session.inventory.meets_card_lock(
            req_bronze.max(0) as usize,
            req_silver.max(0) as usize,
            req_gold.max(0) as usize,
        )
    }

    #[func]
    pub fn get_inventory_summary_json(&self) -> GString {
        GString::from(
            &serde_json::json!({
                "beans": self.session.beans,
                "mucus": self.session.inventory.flobberworm_mucus,
                "bark": self.session.inventory.wiggenbark,
                "potions": self.session.inventory.wiggenweld_potions,
                "bronze_cards": self.session.inventory.card_count(CardTier::Bronze),
                "silver_cards": self.session.inventory.card_count(CardTier::Silver),
                "gold_cards": self.session.inventory.card_count(CardTier::Gold),
                "equipment": self.session.inventory.owned_equipment,
            })
            .to_string(),
        )
    }

    #[func]
    pub fn start_bean_bonus_room(&mut self, duration_sec: f32) {
        self.bean_room = Some(BeanBonusRoomState::new(duration_sec));
    }

    #[func]
    pub fn tick_bean_bonus_room_json(&mut self, dt: f32) -> GString {
        let Some(room) = self.bean_room.as_mut() else {
            return GString::from(r#"{"active":false,"expired":true}"#);
        };
        room.tick(dt);
        GString::from(&serde_json::to_string(room).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn collect_bonus_room_bean(&mut self, value: i32) -> i32 {
        let Some(room) = self.bean_room.as_mut() else {
            return 0;
        };
        let added = room.collect_bonus_bean(value);
        self.session.beans = self.session.beans.saturating_add(added);
        added
    }

    // --- M4 Stealth Detection & Polyjuice Transformation ---

    #[func]
    pub fn start_stealth_sequence(&mut self) {
        self.stealth.reset();
    }

    #[func]
    pub fn stealth_knock_out_goyle(&mut self) {
        self.stealth.knock_out_goyle();
    }

    #[func]
    pub fn stealth_trigger_polyjuice(&mut self) -> bool {
        self.stealth.trigger_harry_to_goyle()
    }

    #[func]
    pub fn stealth_tick_json(&mut self, dt: f32, in_sight_cone: bool) -> GString {
        let res = self.stealth.tick(dt, in_sight_cone);
        GString::from(&serde_json::to_string(&res).unwrap_or_else(|_| "{}".to_string()))
    }

    #[func]
    pub fn stealth_complete_infiltration(&mut self) -> bool {
        let ok = self.stealth.complete_infiltration();
        if ok {
            self.session.set_flag_once("slytherin_infiltrated");
        }
        ok
    }
}
