extends Resource
class_name ApexMovementConfig

## Modular Apex Legends (Modified Source / r5) Movement Configuration
## Designed as an extensible Resource so different presets, legends, or
## weapon/ability modifiers can cleanly override movement parameters.

@export_group("Camera & Mouse")
@export var mouse_sensitivity: float = 0.0022
@export var base_fov: float = 95.0
@export var max_fov: float = 110.0
@export var fov_speed_threshold: float = 7.6
@export var slide_camera_tilt_deg: float = 4.5
@export var strafe_camera_tilt_deg: float = 1.5

@export_group("Source Ground Movement")
@export var walk_speed: float = 4.4            # ~173 UPS
@export var sprint_speed: float = 7.6          # ~299 UPS (Apex holstered sprint)
@export var crouch_speed: float = 2.8          # ~110 UPS
@export var ground_accel: float = 11.5
@export var ground_friction: float = 7.0
@export var stop_speed: float = 2.5

@export_group("Apex Air & Jump")
@export var gravity: float = 21.0              # Crisp Apex gravity (~825 UPS/s^2)
@export var jump_velocity: float = 7.2         # ~1.23m apex height on fresh jump
@export var air_accel: float = 14.0            # Restricted vs TF|2 (28.0) so Lurch is king
@export var air_speed_cap: float = 0.78        # Subtle Apex air-strafe cap (~31 UPS)
@export var coyote_time: float = 0.09
@export var jump_buffer_time: float = 0.11

@export_group("Apex Jump Fatigue (Anti-MultiJump)")
@export var jump_fatigue_recovery_time: float = 1.15  # Grounded time to clear fatigue
## Velocity multipliers per consecutive jump (level 0 = fresh, 1 = 2nd jump, 2 = 3rd, 3+ = max fatigue)
## Height scales with velocity^2: 0.78^2 ≈ 61% height, 0.62^2 ≈ 38% height, 0.50^2 = 25% height
@export var jump_fatigue_vel_multipliers: PackedFloat32Array = PackedFloat32Array([1.0, 0.78, 0.62, 0.50])
@export var fatigued_bhop_speed_retention: float = 0.94  # Flat b-hop bleeds speed under fatigue

@export_group("Apex Slide & Dead Slide")
@export var slide_min_entry_speed: float = 6.3   # ~248 UPS (near-sprint required, else dead slide)
@export var slide_exit_speed: float = 3.2        # ~126 UPS exits slide into crouch
@export var slide_boost_impulse: float = 3.4     # Initial burst on valid slide
@export var max_slide_boost_speed: float = 11.2  # ~441 UPS flat-ground slide burst cap
@export var max_slide_slope_speed: float = 17.5  # ~690 UPS downhill slide cap
@export var slide_flat_friction: float = 1.65    # High Apex flat-ground slide friction
@export var slide_flat_drag: float = 1.35        # Extra constant flat drag (~0.85s flat slide duration)
@export var slide_downhill_friction: float = 0.42 # Lower effective friction when sliding downhill
@export var slide_uphill_friction_mult: float = 1.6
@export var slide_steer_accel: float = 3.8       # Lateral-only steering while sliding
@export var slide_slope_accel: float = 25.0
@export var slide_cooldown_time: float = 1.75    # Apex ~1.5-2.0s slide cooldown (triggers dead slide if violated)

@export_group("Apex Lurch & Tap-Strafe")
@export var lurch_window: float = 0.45           # Post-jump lurch window (seconds)
@export var lurch_scroll_strength: float = 0.25  # Velocity redirect per scroll-up pulse
@export var lurch_key_strength: float = 0.28     # Velocity redirect on fresh air WASD tap
@export var lurch_speed_retention: float = 0.985 # Slight speed tax per lurch tick

@export_group("Wall Bounce & Fatigue Bounce")
@export var wall_bounce_min_speed: float = 4.6   # Non-fatigued wall bounce needs momentum
@export var wall_bounce_push: float = 6.8
@export var wall_bounce_up: float = 7.4
@export var fatigue_bounce_push: float = 6.4     # Standstill fatigue wall bounce kick
@export var fatigue_bounce_up: float = 7.2       # Full height pop even from 0 horizontal speed!
@export var wall_bounce_cooldown_time: float = 0.25
@export var wall_detect_distance: float = 0.72

@export_group("Collider & Posture")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_eye_height: float = 1.62
@export var crouch_eye_height: float = 0.88
@export var slide_eye_height: float = 0.68
@export var crouch_lerp_speed: float = 14.0
