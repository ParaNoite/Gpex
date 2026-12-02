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

@export_group("Wall Climb & Mantle")
@export var climb_speed: float = 4.9             # Initial vertical climb speed (m/s)
@export var climb_min_speed: float = 1.4         # Slowdown near max climb stamina
@export var climb_strafe_speed: float = 2.2      # Sideways wall-crawl speed
@export var climb_max_duration: float = 1.15     # ~4.2m total vertical climb height
@export var climb_detect_distance: float = 0.68
@export var climb_facing_dot: float = 0.50       # Must face within ~60 deg of wall
@export var climb_cooldown_time: float = 0.20
@export var mantle_duration: float = 0.26        # Time to pull up onto ledge
@export var mantle_max_ledge_height: float = 1.85
@export var mantle_min_ledge_height: float = 0.55

@export_group("Superglide (SG)")
@export var superglide_mantle_progress_start: float = 0.70  # Window opens near end of mantle
@export var superglide_post_window: float = 0.11            # Grace window right after mantle completes
@export var superglide_sync_window: float = 0.085           # Max delta between Jump and Crouch inputs
@export var superglide_speed: float = 13.8                  # ~543 UPS directional SG burst!
@export var superglide_up_velocity: float = 5.1             # Signature low, fast Apex SG arc
@export var superglide_slide_cooldown: float = 2.2          # Longer post-SG slide cooldown (authentic Apex)

@export_group("Zipline & Superjump")
@export var zipline_speed: float = 11.5                     # ~453 UPS zip travel speed
@export var zipline_jump_up: float = 7.6                    # Standard zipline jump
@export var zipline_superjump_window: float = 0.16          # Jump shortly after E attach -> Superjump!
@export var zipline_superjump_up: float = 11.4              # High Apex Zipline Superjump vertical pop
@export var zipline_superjump_horiz_boost: float = 8.2      # Minimum horizontal carry on superjump
@export var zipline_max_air_grabs: int = 3                  # Apex 3-grab mid-air anti-dance limit
@export var zipline_regrab_cooldown: float = 0.22
@export var zipline_lurch_window: float = 0.55

@export_group("Jump Pad Double Jump")
@export var double_jump_up: float = 8.4
@export var double_jump_min_horiz_speed: float = 10.5
@export var double_jump_lurch_window: float = 0.55

@export_group("Collider & Posture")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_eye_height: float = 1.62
@export var crouch_eye_height: float = 0.88
@export var slide_eye_height: float = 0.68
@export var crouch_lerp_speed: float = 14.0
