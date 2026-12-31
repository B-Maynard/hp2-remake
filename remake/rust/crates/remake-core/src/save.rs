//! Versioned, checksum-validated, atomic save service with backup recovery.

use std::fs::{self, File};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use serde::{Deserialize, Serialize};

use crate::session::{SessionState, UserSettings, SLOT_COUNT};

pub const SAVE_SCHEMA_VERSION: u32 = 1;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SaveEnvelope {
    pub schema_version: u32,
    pub saved_unix_secs: u64,
    pub checksum_hex: String,
    pub state: SessionState,
}

/// Stable identifiers for the UI. Diagnostic details may contain local paths.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LoadErrorCode {
    InvalidSlot,
    Missing,
    Unreadable,
    Incompatible,
    Corrupt,
}

#[derive(Debug)]
pub struct LoadError {
    pub code: LoadErrorCode,
    pub detail: String,
}

impl LoadError {
    fn new(code: LoadErrorCode, detail: String) -> Self {
        Self { code, detail }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SlotSummary {
    pub slot: u8,
    pub occupied: bool,
    pub valid: bool,
    pub recovered_from_backup: bool,
    pub visit: Option<String>,
    pub beans: i32,
    pub saved_unix_secs: u64,
    pub error_code: Option<LoadErrorCode>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct LoadOutcome {
    pub saved_unix_secs: u64,
    pub state: SessionState,
    pub recovered_from_backup: bool,
}

#[derive(Clone, Debug)]
pub struct SaveService {
    root: PathBuf,
}

impl SaveService {
    pub fn new(root: impl Into<PathBuf>) -> Self {
        Self { root: root.into() }
    }

    pub fn root(&self) -> &Path {
        &self.root
    }

    fn slot_dir(&self, slot: u8) -> Result<PathBuf, String> {
        if usize::from(slot) >= SLOT_COUNT {
            return Err(format!("save slot {slot} out of range"));
        }
        Ok(self.root.join(format!("slot_{slot}")))
    }

    fn primary_path(&self, slot: u8) -> Result<PathBuf, String> {
        Ok(self.slot_dir(slot)?.join("save.json"))
    }

    fn backup_path(&self, slot: u8) -> Result<PathBuf, String> {
        Ok(self.slot_dir(slot)?.join("save.json.bak"))
    }

    fn temp_path(&self, slot: u8) -> Result<PathBuf, String> {
        Ok(self.slot_dir(slot)?.join("save.json.tmp"))
    }

    fn settings_path(&self) -> PathBuf {
        self.root.join("settings.json")
    }

    /// Any existing user file in the slot directory (even corrupt) marks the slot occupied
    /// so New Game always asks for overwrite confirmation.
    pub fn is_slot_occupied(&self, slot: u8) -> Result<bool, String> {
        let dir = self.slot_dir(slot)?;
        let entries = match fs::read_dir(&dir) {
            Ok(it) => it,
            Err(err) if err.kind() == std::io::ErrorKind::NotFound => return Ok(false),
            Err(err) => return Err(format!("failed to inspect slot {slot}: {err}")),
        };
        for entry in entries {
            let entry = entry.map_err(|e| format!("failed to read slot entry: {e}"))?;
            if entry.file_name() != "save.json.tmp" {
                return Ok(true);
            }
        }
        Ok(false)
    }

    pub fn reset_slot(&self, slot: u8) -> Result<(), String> {
        let dir = self.slot_dir(slot)?;
        // Never clear a slot if checking it for user files failed.
        self.is_slot_occupied(slot)?;
        if dir.try_exists().map_err(|e| e.to_string())? {
            fs::remove_dir_all(&dir).map_err(|e| format!("failed to clear slot {slot}: {e}"))?;
        }
        Ok(())
    }

    pub fn save_slot(&self, slot: u8, state: &SessionState) -> Result<(), String> {
        let dir = self.slot_dir(slot)?;
        fs::create_dir_all(&dir).map_err(|e| format!("failed to create slot directory: {e}"))?;

        let mut normalized = state.clone();
        normalized.active_slot = Some(slot);

        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let checksum_hex = compute_state_checksum(&normalized)?;
        let envelope = SaveEnvelope {
            schema_version: SAVE_SCHEMA_VERSION,
            saved_unix_secs: now,
            checksum_hex,
            state: normalized,
        };

        let bytes = serde_json::to_vec_pretty(&envelope)
            .map_err(|e| format!("failed to serialize save snapshot: {e}"))?;

        let tmp = self.temp_path(slot)?;
        let primary = self.primary_path(slot)?;
        let backup = self.backup_path(slot)?;

        {
            let mut f = File::create(&tmp).map_err(|e| format!("failed to open temp save: {e}"))?;
            f.write_all(&bytes)
                .map_err(|e| format!("failed to write temp save: {e}"))?;
            f.sync_all()
                .map_err(|e| format!("failed to flush temp save: {e}"))?;
        }

        // Read back and validate temp file before touching primary or backup.
        let validated = read_and_validate(&tmp).map_err(|e| e.detail)?;
        if validated.state.active_slot != Some(slot) {
            return Err("validated save slot mismatch".to_string());
        }

        if primary.exists() && read_and_validate(&primary).is_ok() {
            fs::copy(&primary, &backup)
                .map_err(|e| format!("failed to preserve backup save: {e}"))?;
        }

        fs::rename(&tmp, &primary).map_err(|e| format!("failed to commit atomic save: {e}"))?;
        Ok(())
    }

    pub fn load_slot(&self, slot: u8) -> Result<LoadOutcome, LoadError> {
        use LoadErrorCode::*;
        let dir = self
            .slot_dir(slot)
            .map_err(|e| LoadError::new(InvalidSlot, e))?;
        let (env, recovered_from_backup) = match read_and_validate(&dir.join("save.json")) {
            Ok(env) => (env, false),
            Err(primary) => match read_and_validate(&dir.join("save.json.bak")) {
                Ok(env) => (env, true),
                Err(backup) if backup.code == Missing => return Err(primary),
                Err(backup) if primary.code == Missing => return Err(backup),
                Err(backup) => {
                    // Keep the primary diagnosis when both copies failed.
                    return Err(LoadError::new(
                        primary.code,
                        format!(
                            "primary save invalid ({}); backup invalid ({})",
                            primary.detail, backup.detail
                        ),
                    ));
                }
            },
        };
        Ok(LoadOutcome {
            state: env.state,
            saved_unix_secs: env.saved_unix_secs,
            recovered_from_backup,
        })
    }

    pub fn list_slots(&self) -> Vec<SlotSummary> {
        (0..SLOT_COUNT as u8)
            .map(|slot| {
                let mut summary = SlotSummary {
                    slot,
                    occupied: true,
                    valid: false,
                    recovered_from_backup: false,
                    visit: None,
                    beans: 0,
                    saved_unix_secs: 0,
                    error_code: None,
                };
                match self.is_slot_occupied(slot) {
                    Ok(false) => summary.occupied = false,
                    Err(_) => summary.error_code = Some(LoadErrorCode::Unreadable),
                    Ok(true) => match self.load_slot(slot) {
                        Ok(loaded) => {
                            summary.valid = true;
                            summary.recovered_from_backup = loaded.recovered_from_backup;
                            summary.visit = Some(loaded.state.current_visit);
                            summary.beans = loaded.state.beans;
                            summary.saved_unix_secs = loaded.saved_unix_secs;
                        }
                        Err(err) => summary.error_code = Some(err.code),
                    },
                }
                summary
            })
            .collect()
    }

    pub fn load_settings(&self) -> UserSettings {
        let path = self.settings_path();
        fs::read(&path)
            .ok()
            .and_then(|bytes| serde_json::from_slice::<UserSettings>(&bytes).ok())
            .unwrap_or_default()
    }

    pub fn save_settings(&self, settings: &UserSettings) -> Result<(), String> {
        fs::create_dir_all(&self.root)
            .map_err(|e| format!("failed to create save root for settings: {e}"))?;
        let path = self.settings_path();
        let tmp = self.root.join("settings.json.tmp");
        let bytes = serde_json::to_vec_pretty(settings)
            .map_err(|e| format!("failed to serialize settings: {e}"))?;
        {
            let mut f = File::create(&tmp).map_err(|e| format!("failed to write settings: {e}"))?;
            f.write_all(&bytes)
                .map_err(|e| format!("failed to write settings bytes: {e}"))?;
            f.sync_all()
                .map_err(|e| format!("failed to flush settings: {e}"))?;
        }
        fs::rename(&tmp, &path).map_err(|e| format!("failed to commit settings: {e}"))?;
        Ok(())
    }
}

fn read_and_validate(path: &Path) -> Result<SaveEnvelope, LoadError> {
    use LoadErrorCode::*;
    let bytes = fs::read(path).map_err(|e| {
        let code = if e.kind() == std::io::ErrorKind::NotFound {
            Missing
        } else {
            Unreadable
        };
        LoadError::new(code, format!("unable to read {}: {e}", path.display()))
    })?;
    // A future schema may change required fields. Check its version even
    // when deserializing the rest of the envelope fails.
    #[derive(Deserialize)]
    struct Header {
        schema_version: u32,
    }
    let parsed = serde_json::from_slice::<SaveEnvelope>(&bytes);
    let version = match &parsed {
        Ok(env) => Some(env.schema_version),
        Err(_) => serde_json::from_slice::<Header>(&bytes)
            .ok()
            .map(|h| h.schema_version),
    };
    if let Some(version) = version.filter(|v| *v != SAVE_SCHEMA_VERSION) {
        return Err(LoadError::new(
            Incompatible,
            format!("unsupported save schema version {version}"),
        ));
    }
    let envelope = parsed.map_err(|e| {
        LoadError::new(
            Corrupt,
            format!("invalid save JSON in {}: {e}", path.display()),
        )
    })?;
    let expected =
        compute_state_checksum(&envelope.state).map_err(|e| LoadError::new(Corrupt, e))?;
    if envelope.checksum_hex != expected {
        return Err(LoadError::new(
            Corrupt,
            "save checksum mismatch".to_string(),
        ));
    }
    Ok(envelope)
}

fn compute_state_checksum(state: &SessionState) -> Result<String, String> {
    let canonical = serde_json::to_vec(state)
        .map_err(|e| format!("failed to canonicalize save payload: {e}"))?;
    // FNV-1a 64-bit checksum for corruption detection.
    let mut hash: u64 = 0xcbf29ce484222325;
    for byte in canonical {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x100000001b3);
    }
    Ok(format!("{hash:016x}"))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU64, Ordering};

    static TEST_COUNTER: AtomicU64 = AtomicU64::new(0);

    fn temp_save_dir() -> PathBuf {
        let id = TEST_COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!(
            "hp2_remake_save_test_{}_{}",
            std::process::id(),
            id
        ));
        let _ = fs::remove_dir_all(&dir);
        dir
    }

    #[test]
    fn atomic_save_roundtrip_and_backup_recovery() {
        let dir = temp_save_dir();
        let svc = SaveService::new(&dir);

        assert!(!svc.is_slot_occupied(0).unwrap());

        let mut state1 = SessionState::default();
        state1.start_new_game(0).unwrap();
        state1.complete_transition("Adv1Willow");
        state1.update_player_transform([2.5, 0.5, -4.0], 1.25);
        state1.set_flag_once("willow_arrival_done");
        state1.collect_unique("willow_bean_01", 3);

        svc.save_slot(0, &state1).unwrap();
        assert!(svc.is_slot_occupied(0).unwrap());

        let loaded = svc.load_slot(0).unwrap();
        assert!(!loaded.recovered_from_backup);
        assert_eq!(loaded.state.current_visit, "Adv1Willow");
        assert_eq!(loaded.state.beans, 3);
        assert!(loaded.state.has_flag("willow_arrival_done"));

        // Save a second snapshot so backup holds state1.
        let mut state2 = state1.clone();
        state2.set_flag_once("willow_gate_unlocked");
        svc.save_slot(0, &state2).unwrap();

        // Corrupt primary save and verify automatic recovery from backup.
        fs::write(dir.join("slot_0").join("save.json"), b"{corrupt!").unwrap();
        let recovered = svc.load_slot(0).unwrap();
        assert!(recovered.recovered_from_backup);
        assert!(svc.list_slots()[0].recovered_from_backup);
        assert_eq!(recovered.state.current_visit, "Adv1Willow");
        assert!(!recovered.state.has_flag("willow_gate_unlocked"));

        // Corrupt both -> still reported as occupied so New Game prompts overwrite confirmation.
        fs::write(dir.join("slot_0").join("save.json.bak"), b"broken").unwrap();
        assert!(svc.is_slot_occupied(0).unwrap());
        assert_eq!(svc.load_slot(0).unwrap_err().code, LoadErrorCode::Corrupt);
        assert_eq!(svc.list_slots()[0].error_code, Some(LoadErrorCode::Corrupt));

        // Reset clears only slot 0.
        svc.reset_slot(0).unwrap();
        assert!(!svc.is_slot_occupied(0).unwrap());

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn slot_diagnostics_distinguish_missing_incompatible_and_unreadable() {
        use LoadErrorCode::*;
        let dir = temp_save_dir();
        let svc = SaveService::new(&dir);
        assert_eq!(svc.load_slot(255).unwrap_err().code, InvalidSlot);
        assert_eq!(svc.load_slot(0).unwrap_err().code, Missing);
        fs::create_dir_all(dir.join("slot_0")).unwrap();
        fs::write(
            dir.join("slot_0/save.json.bak"),
            br#"{"schema_version":999}"#,
        )
        .unwrap();
        assert_eq!(svc.load_slot(0).unwrap_err().code, Incompatible);
        assert_eq!(svc.list_slots()[0].error_code, Some(Incompatible));

        fs::write(dir.join("slot_1"), b"unrelated file").unwrap();
        let summary = &svc.list_slots()[1];
        assert!(summary.occupied && !summary.valid);
        assert_eq!(summary.error_code, Some(Unreadable));
        assert!(svc.reset_slot(1).is_err());
        assert_eq!(fs::read(dir.join("slot_1")).unwrap(), b"unrelated file");
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn settings_without_text_locale_keep_existing_preferences() {
        let mut previous = serde_json::to_value(UserSettings::default()).unwrap();
        previous.as_object_mut().unwrap().remove("text_locale");
        previous["subtitles_enabled"] = false.into();
        let loaded: UserSettings = serde_json::from_value(previous).unwrap();
        assert!(loaded.text_locale.is_empty());
        assert!(!loaded.subtitles_enabled);
    }

    #[test]
    fn settings_roundtrip() {
        let dir = temp_save_dir();
        let svc = SaveService::new(&dir);
        let mut cfg = svc.load_settings();
        assert!(cfg.cinematic_black_bars);
        cfg.cinematic_black_bars = false;
        cfg.master_volume = 0.5;
        cfg.text_locale = "fr".into();
        svc.save_settings(&cfg).unwrap();

        let reloaded = svc.load_settings();
        assert_eq!(reloaded.text_locale, "fr");
        assert!(!reloaded.cinematic_black_bars);
        assert!((reloaded.master_volume - 0.5).abs() < 1e-4);
        let _ = fs::remove_dir_all(&dir);
    }
}
