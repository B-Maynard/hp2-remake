//! Spell lesson prompt evaluation and timed challenge star/score rules.

use std::collections::BTreeSet;

use serde::{Deserialize, Serialize};

use crate::spells::SpellId;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SpellLessonState {
    pub lesson_id: String,
    pub reward_spell: SpellId,
    pub prompts_required: u32,
    pub prompts_hit: u32,
    pub mistakes: u32,
    pub score: i32,
    pub pass_threshold: i32,
    pub completed: bool,
    pub spell_awarded_count: u32,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct LessonStepResult {
    pub hit: bool,
    pub prompts_hit: u32,
    pub score: i32,
    pub completed: bool,
    pub passed: bool,
    pub newly_unlocked_spell: bool,
}

impl SpellLessonState {
    pub fn new(lesson_id: &str, reward_spell: SpellId, prompts_required: u32, pass_threshold: i32) -> Self {
        Self {
            lesson_id: lesson_id.to_string(),
            reward_spell,
            prompts_required: prompts_required.max(1),
            prompts_hit: 0,
            mistakes: 0,
            score: 0,
            pass_threshold,
            completed: false,
            spell_awarded_count: 0,
        }
    }

    /// Evaluates one timed prompt (`accuracy` in 0.0..=1.0; >= 0.5 counts as a clean hit).
    pub fn submit_prompt(&mut self, accuracy: f32) -> LessonStepResult {
        if self.completed {
            return LessonStepResult {
                hit: false,
                prompts_hit: self.prompts_hit,
                score: self.score,
                completed: true,
                passed: self.score >= self.pass_threshold,
                newly_unlocked_spell: false,
            };
        }
        let clamped = accuracy.clamp(0.0, 1.0);
        let hit = clamped >= 0.5;
        if hit {
            self.prompts_hit += 1;
            self.score += (clamped * 25.0).round() as i32;
        } else {
            self.mistakes += 1;
            self.score = (self.score - 5).max(0);
        }

        let mut newly_unlocked = false;
        if self.prompts_hit >= self.prompts_required {
            self.completed = true;
            if self.score >= self.pass_threshold && self.spell_awarded_count == 0 {
                self.spell_awarded_count = 1;
                newly_unlocked = true;
            }
        }

        LessonStepResult {
            hit,
            prompts_hit: self.prompts_hit,
            score: self.score,
            completed: self.completed,
            passed: self.score >= self.pass_threshold,
            newly_unlocked_spell: newly_unlocked,
        }
    }

    pub fn retry(&mut self) {
        self.prompts_hit = 0;
        self.mistakes = 0;
        self.score = 0;
        self.completed = false;
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ChallengeRunState {
    pub challenge_id: String,
    pub total_stars: u32,
    pub time_limit_sec: f32,
    pub time_remaining_sec: f32,
    pub collected_stars: BTreeSet<String>,
    pub completed: bool,
    pub failed_timeout: bool,
    pub house_points_awarded: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ChallengeGrade {
    Incomplete,
    Bronze,
    Silver,
    Gold,
}

impl ChallengeRunState {
    pub fn new(challenge_id: &str, total_stars: u32, time_limit_sec: f32) -> Self {
        Self {
            challenge_id: challenge_id.to_string(),
            total_stars: total_stars.max(1),
            time_limit_sec: time_limit_sec.max(10.0),
            time_remaining_sec: time_limit_sec.max(10.0),
            collected_stars: BTreeSet::new(),
            completed: false,
            failed_timeout: false,
            house_points_awarded: false,
        }
    }

    pub fn tick(&mut self, dt: f32) {
        if self.completed || self.failed_timeout {
            return;
        }
        self.time_remaining_sec = (self.time_remaining_sec - dt.max(0.0)).max(0.0);
        if self.time_remaining_sec == 0.0 {
            self.failed_timeout = true;
        }
    }

    pub fn collect_star(&mut self, star_id: &str) -> bool {
        if self.failed_timeout {
            return false;
        }
        self.collected_stars.insert(star_id.to_string())
    }

    pub fn star_count(&self) -> u32 {
        self.collected_stars.len() as u32
    }

    pub fn grade(&self) -> ChallengeGrade {
        let count = self.star_count();
        if count == 0 || self.failed_timeout {
            ChallengeGrade::Incomplete
        } else if count >= self.total_stars {
            ChallengeGrade::Gold
        } else if count * 2 >= self.total_stars {
            ChallengeGrade::Silver
        } else {
            ChallengeGrade::Bronze
        }
    }

    /// Completes the challenge at the exit gate; awards house points at most once.
    pub fn finish(&mut self) -> (ChallengeGrade, i32) {
        if self.failed_timeout {
            return (ChallengeGrade::Incomplete, 0);
        }
        self.completed = true;
        let grade = self.grade();
        if self.house_points_awarded {
            return (grade, 0);
        }
        let points = match grade {
            ChallengeGrade::Gold => 30,
            ChallengeGrade::Silver => 20,
            ChallengeGrade::Bronze => 10,
            ChallengeGrade::Incomplete => 0,
        };
        if points > 0 {
            self.house_points_awarded = true;
        }
        (grade, points)
    }

    pub fn retry(&mut self) {
        self.time_remaining_sec = self.time_limit_sec;
        self.collected_stars.clear();
        self.completed = false;
        self.failed_timeout = false;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lesson_thresholds_and_one_time_unlock() {
        let mut lesson = SpellLessonState::new("lesson_rictusempra", SpellId::Rictusempra, 4, 70);
        // Below threshold on first run (4 minimal hits = 52 < 70).
        for _ in 0..4 {
            lesson.submit_prompt(0.52);
        }
        assert!(lesson.completed);
        assert!(lesson.score < 70);
        assert_eq!(lesson.spell_awarded_count, 0);

        // Retry and pass cleanly (4 * 23 = 92 >= 70).
        lesson.retry();
        let mut unlocked = false;
        for _ in 0..4 {
            let r = lesson.submit_prompt(0.92);
            if r.newly_unlocked_spell {
                unlocked = true;
            }
        }
        assert!(unlocked);
        assert_eq!(lesson.spell_awarded_count, 1);

        // Second retry does NOT double-award.
        lesson.retry();
        for _ in 0..4 {
            assert!(!lesson.submit_prompt(1.0).newly_unlocked_spell);
        }
        assert_eq!(lesson.spell_awarded_count, 1);
    }

    #[test]
    fn challenge_star_thresholds_timer_and_no_repeat_points() {
        let mut ch = ChallengeRunState::new("ch_rictusempra", 4, 60.0);
        assert!(ch.collect_star("star_1"));
        assert!(!ch.collect_star("star_1"));
        assert_eq!(ch.grade(), ChallengeGrade::Bronze);
        assert!(ch.collect_star("star_2"));
        assert_eq!(ch.grade(), ChallengeGrade::Silver);
        assert!(ch.collect_star("star_3"));
        assert!(ch.collect_star("star_4"));
        assert_eq!(ch.grade(), ChallengeGrade::Gold);

        let (g1, pts1) = ch.finish();
        assert_eq!(g1, ChallengeGrade::Gold);
        assert_eq!(pts1, 30);

        // Replay awards 0 duplicate house points.
        ch.retry();
        for s in ["star_1", "star_2", "star_3", "star_4"] {
            ch.collect_star(s);
        }
        let (_, pts2) = ch.finish();
        assert_eq!(pts2, 0);

        // Timeout fails cleanly.
        ch.retry();
        ch.tick(65.0);
        assert!(ch.failed_timeout);
        assert_eq!(ch.finish(), (ChallengeGrade::Incomplete, 0));
    }
}
