//! Responsive character movement model with jump input buffering and coyote time.

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct MovementConfig {
    pub max_run_speed: f32,
    pub ground_accel: f32,
    pub ground_decel: f32,
    pub air_accel: f32,
    pub gravity: f32,
    pub jump_speed: f32,
    pub coyote_time_sec: f32,
    pub jump_buffer_sec: f32,
    pub max_fall_speed: f32,
}

impl Default for MovementConfig {
    fn default() -> Self {
        Self {
            max_run_speed: 6.2,
            ground_accel: 34.0,
            ground_decel: 38.0,
            air_accel: 14.0,
            gravity: 22.0,
            jump_speed: 8.6,
            coyote_time_sec: 0.12,
            jump_buffer_sec: 0.12,
            max_fall_speed: 28.0,
        }
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct MovementState {
    pub coyote_remaining: f32,
    pub jump_buffer_remaining: f32,
    pub jump_consumed_in_air: bool,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct MovementInput {
    pub dt: f32,
    pub wish_x: f32,
    pub wish_z: f32,
    pub on_floor: bool,
    pub jump_just_pressed: bool,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct MovementStepResult {
    pub vx: f32,
    pub vy: f32,
    pub vz: f32,
    pub jumped: bool,
    pub used_coyote: bool,
    pub used_buffer: bool,
}

impl MovementState {
    pub fn reset(&mut self) {
        *self = Self::default();
    }

    pub fn step(
        &mut self,
        cfg: &MovementConfig,
        input: MovementInput,
        current_vel: [f32; 3],
    ) -> MovementStepResult {
        let dt = input.dt.clamp(0.0, 0.1);

        if input.on_floor {
            self.coyote_remaining = cfg.coyote_time_sec;
            self.jump_consumed_in_air = false;
        } else {
            self.coyote_remaining = (self.coyote_remaining - dt).max(0.0);
        }

        if input.jump_just_pressed {
            self.jump_buffer_remaining = cfg.jump_buffer_sec;
        } else {
            self.jump_buffer_remaining = (self.jump_buffer_remaining - dt).max(0.0);
        }

        // Normalize horizontal wish vector if its magnitude exceeds 1.0.
        let wish_len = (input.wish_x * input.wish_x + input.wish_z * input.wish_z).sqrt();
        let (wx, wz) = if wish_len > 1.0 {
            (input.wish_x / wish_len, input.wish_z / wish_len)
        } else {
            (input.wish_x, input.wish_z)
        };

        let target_vx = wx * cfg.max_run_speed;
        let target_vz = wz * cfg.max_run_speed;
        let accel = if input.on_floor {
            if wish_len > 0.01 {
                cfg.ground_accel
            } else {
                cfg.ground_decel
            }
        } else {
            cfg.air_accel
        };

        let vx = move_toward(current_vel[0], target_vx, accel * dt);
        let vz = move_toward(current_vel[2], target_vz, accel * dt);

        let mut vy = current_vel[1];
        if input.on_floor && vy < 0.0 {
            vy = 0.0;
        } else if !input.on_floor {
            vy = (vy - cfg.gravity * dt).max(-cfg.max_fall_speed);
        }

        let can_jump = !self.jump_consumed_in_air && (input.on_floor || self.coyote_remaining > 0.0);
        let mut jumped = false;
        let mut used_coyote = false;
        let mut used_buffer = false;

        if self.jump_buffer_remaining > 0.0 && can_jump {
            jumped = true;
            used_coyote = !input.on_floor && self.coyote_remaining > 0.0;
            used_buffer = !input.jump_just_pressed;
            vy = cfg.jump_speed;
            self.jump_buffer_remaining = 0.0;
            self.coyote_remaining = 0.0;
            self.jump_consumed_in_air = true;
        }

        MovementStepResult {
            vx,
            vy,
            vz,
            jumped,
            used_coyote,
            used_buffer,
        }
    }
}

fn move_toward(current: f32, target: f32, max_delta: f32) -> f32 {
    let diff = target - current;
    if diff.abs() <= max_delta {
        target
    } else {
        current + diff.signum() * max_delta
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn coyote_time_allows_brief_ledge_jump_but_only_once() {
        let cfg = MovementConfig::default();
        let mut state = MovementState::default();

        // Establish grounded state.
        let r0 = state.step(
            &cfg,
            MovementInput {
                dt: 1.0 / 60.0,
                wish_x: 1.0,
                wish_z: 0.0,
                on_floor: true,
                jump_just_pressed: false,
            },
            [0.0, 0.0, 0.0],
        );
        assert!(!r0.jumped);

        // Step off ledge for 0.06s (< 0.12s coyote window), then jump.
        let _ = state.step(
            &cfg,
            MovementInput {
                dt: 0.06,
                wish_x: 1.0,
                wish_z: 0.0,
                on_floor: false,
                jump_just_pressed: false,
            },
            [r0.vx, 0.0, r0.vz],
        );

        let r_jump = state.step(
            &cfg,
            MovementInput {
                dt: 1.0 / 60.0,
                wish_x: 1.0,
                wish_z: 0.0,
                on_floor: false,
                jump_just_pressed: true,
            },
            [r0.vx, -1.0, r0.vz],
        );
        assert!(r_jump.jumped);
        assert!(r_jump.used_coyote);
        assert!((r_jump.vy - cfg.jump_speed).abs() < 1e-4);

        // Second jump press mid-air must NOT succeed.
        let r_double = state.step(
            &cfg,
            MovementInput {
                dt: 1.0 / 60.0,
                wish_x: 1.0,
                wish_z: 0.0,
                on_floor: false,
                jump_just_pressed: true,
            },
            [r_jump.vx, r_jump.vy, r_jump.vz],
        );
        assert!(!r_double.jumped);
    }

    #[test]
    fn jump_buffer_triggers_immediately_on_landing() {
        let cfg = MovementConfig::default();
        let mut state = MovementState {
            coyote_remaining: 0.0,
            jump_buffer_remaining: 0.0,
            jump_consumed_in_air: true,
        };

        // Press jump 0.05s before landing.
        let mid_air = state.step(
            &cfg,
            MovementInput {
                dt: 0.05,
                wish_x: 0.0,
                wish_z: 0.0,
                on_floor: false,
                jump_just_pressed: true,
            },
            [0.0, -5.0, 0.0],
        );
        assert!(!mid_air.jumped);

        // Touch ground next tick without pressing jump again.
        let landed = state.step(
            &cfg,
            MovementInput {
                dt: 1.0 / 60.0,
                wish_x: 0.0,
                wish_z: 0.0,
                on_floor: true,
                jump_just_pressed: false,
            },
            [0.0, -5.0, 0.0],
        );
        assert!(landed.jumped);
        assert!(landed.used_buffer);
        assert!((landed.vy - cfg.jump_speed).abs() < 1e-4);
    }

    #[test]
    fn coyote_expires_after_window() {
        let cfg = MovementConfig::default();
        let mut state = MovementState::default();
        state.step(
            &cfg,
            MovementInput {
                dt: 0.016,
                wish_x: 0.0,
                wish_z: 0.0,
                on_floor: true,
                jump_just_pressed: false,
            },
            [0.0; 3],
        );
        // Fall for 0.20s (> 0.12s window) in two steps.
        for _ in 0..2 {
            state.step(
                &cfg,
                MovementInput {
                    dt: 0.10,
                    wish_x: 0.0,
                    wish_z: 0.0,
                    on_floor: false,
                    jump_just_pressed: false,
                },
                [0.0; 3],
            );
        }
        let late = state.step(
            &cfg,
            MovementInput {
                dt: 0.016,
                wish_x: 0.0,
                wish_z: 0.0,
                on_floor: false,
                jump_just_pressed: true,
            },
            [0.0; 3],
        );
        assert!(!late.jumped);
    }
}
