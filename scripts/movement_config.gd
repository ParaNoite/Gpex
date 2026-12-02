extends Resource
class_name ApexMovementConfig

## First-Principles r5 / Apex Legends (Modified Source Engine) Physics Configuration
## Contains ONLY genuine underlying engine parameters — advanced techs (Tap-Strafe,
## Ras-Strafe, Dead Slide, Wall-Bounce, Fatigue Wall-Bounce, Superglide, Zipline
## Superjump, Mantle Jump) emerge naturally from these primitives rather than
## being hardcoded as special-case triggers.

@export_group("Camera & Mouse")
@export var mouse_sensitivity: float = 0.0022
@export var base_fov: float = 95.0
@export var max_fov: float = 110.0
@export var fov_speed_threshold: float = 7.6
@export var slide_camera_tilt_deg: float = 4.5
@export var strafe_camera_tilt_deg: float = 1.5

@export_group("Source Ground Movement")
@export var walk_speed: float = 4.4            # ~173 UPS
@export var sprint_speed: float = 7.6          # ~299 UPS (unarmed sprint)
@export var crouch_speed: float = 2.8          # ~110 UPS
@export var ground_accel: float = 11.5
@export var ground_friction: float = 7.0
@export var stop_speed: float = 2.5

@export_group("Source Air, Gravity & Anti-MultiJump")
@export var gravity: float = 21.0              # ~825 UPS/s^2
@export var jump_velocity: float = 7.2         # Fresh ground jump (~1.23m apex)
@export var crouch_jump_velocity_scale: float = 0.78 # Jumping out of crouch/slide slightly lowers arc
@export var air_accel: float = 13.5            # Restricted r5 air accel (vs TF|2 28.0)
@export var air_speed_cap: float = 0.76        # ~30 UPS Source air-strafe cap
@export var coyote_time: float = 0.09
@export var jump_buffer_time: float = 0.10
@export var jump_fatigue_recovery_time: float = 0.75 # ~750ms grounded recovery (Apex single-tier fatigue)
## Single-tier Anti-MultiJump velocity multiplier (activates immediately after 1st jump).
## 7.2 * 0.58 = 4.18 m/s (~34% height), immediately below climb_attach_max_vy (5.4 m/s) -> Fatigue Wall-Bounce!
@export var jump_fatigue_vel_mult: float = 0.58

@export_group("r5 Additive Vector Lurch")
## Unified rising-edge directional impulse within post-jump window:
## - 0.0s .. lurch_plateau_time (0.2s): 100% full strength
## - lurch_plateau_time .. lurch_window (0.4s): linear decay to 0%
## Rapid scroll-up W impulses add perpendicular vectors & clamp length -> lossless ~90° turn!
@export var lurch_window: float = 0.40         # Post-jump lurch duration (400ms)
@export var lurch_plateau_time: float = 0.20   # First 200ms at 100% peak lurch strength
@export var lurch_impulse: float = 1.85        # Peak additive impulse (~9°/notch at 400 UPS; lossless <=90°, bleeds >90°)
@export var lurch_min_speed_cap: float = 2.4   # Low floor so 180° reversals cannot re-accelerate to sprint speed

@export_group("r5 Slide & Slope Physics")
@export var slide_min_entry_speed: float = 6.3 # ~248 UPS (below this -> normal crouch friction = Dead Slide)
@export var slide_exit_speed: float = 3.2      # ~126 UPS
@export var slide_boost_impulse: float = 3.5   # Forward burst when entering valid slide
@export var max_slide_boost_speed: float = 11.2 # ~441 UPS flat-ground cap (uncapped if entry speed is higher)
@export var max_slide_slope_speed: float = 17.5 # ~690 UPS downhill cap
@export var slide_flat_friction: float = 1.65
@export var slide_flat_drag: float = 1.35
@export var slide_downhill_friction: float = 0.42
@export var slide_uphill_friction_mult: float = 1.6
@export var slide_steer_accel: float = 3.8
@export var slide_slope_accel: float = 25.0
@export var slide_cooldown_time: float = 1.75

@export_group("r5 Wall Climb & Wall Jump")
## Wall-Bounce and Fatigue Wall-Bounce are BOTH simply jumping while in WALL_CLIMB!
## Attachment requires vertical velocity <= climb_attach_max_vy.
@export var climb_attach_max_vy: float = 5.4   # Fresh jump starts at 7.2; fatigued jump starts at 5.18!
@export var climb_speed: float = 4.9
@export var climb_min_speed: float = 1.4
@export var climb_strafe_speed: float = 2.2
@export var climb_max_duration: float = 1.15
@export var climb_detect_distance: float = 0.62
@export var climb_facing_dot: float = 0.35
@export var climb_cooldown_time: float = 0.18
@export var wall_jump_normal_impulse: float = 6.6
@export var wall_jump_up_velocity: float = 7.3

@export_group("r5 Mantle Transition")
## At the exact end of Mantle, the engine briefly carries mantle_exit_speed for
## mantle_exit_transition_ticks (~4 ticks at 120Hz = ~33ms) before ground
## friction clamps it. Pressing Crouch + Jump during those ticks naturally triggers
## Slide Boost + Jump = emergent Superglide!
@export var mantle_duration: float = 0.24
@export var mantle_end_hop_up: float = 2.2     # Oblique forward-upward hop onto ledge at mantle end
@export var mantle_end_hop_forward: float = 4.2
@export var mantle_max_ledge_height: float = 1.85
@export var mantle_min_ledge_height: float = 0.55
@export var mantle_exit_speed: float = 10.2
@export var mantle_exit_transition_ticks: int = 4 # ~33ms at 120Hz (~2 frames at 60fps)

@export_group("r5 Zipline")
## Attaching to a zipline while grounded preserves coyote_timer briefly;
## jumping while coyote_timer > 0 naturally stacks ground jump + detach lift = Superjump!
@export var zipline_speed: float = 11.5
@export var zipline_detach_up_min: float = 7.2     # Normal midair detach jump
@export var zipline_ground_detach_lift: float = 4.2 # Extra lift when ground-jump + detach overlap
@export var zipline_max_air_grabs: int = 3
@export var zipline_regrab_cooldown: float = 0.20

@export_group("Air Jump Charges (Jump Pad)")
@export var air_jump_up_velocity: float = 8.4
@export var air_jump_min_horiz_speed: float = 10.5

@export_group("Collider & Posture")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_eye_height: float = 1.62
@export var crouch_eye_height: float = 0.88
@export var slide_eye_height: float = 0.68
@export var crouch_lerp_speed: float = 14.0
