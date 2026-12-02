extends CharacterBody3D
class_name ApexPlayer

## First-Principles r5 / Apex Legends (Modified Source Engine) Movement Controller
##
## Architecture: Pure emergent physics built from 6 genuine engine MoveTypes:
##   GROUND, SLIDE, AIR, WALL_CLIMB, MANTLE, ZIPLINE
##
## Emergent Apex Techs (ZERO hardcoded special-case tech functions):
## - Tap-Strafe / Ras-Strafe / Neo-Strafe <- rising-edge additive vector Lurch + speed clamp
## - Dead Slide                           <- failed slide entry falls through to normal crouch friction
## - Wall-Bounce & Fatigue Wall-Bounce    <- Jump out of WALL_CLIMB (attach requires vy <= climb_attach_max_vy;
##                                           Jump Fatigue drops vy below threshold from frame 1!)
## - Directional Superglide               <- Mantle exit transition speed + normal Slide Boost + Crouch Jump
## - Zipline Superjump / Elite / Mantle   <- Zipline detach overlapping active ground/ledge coyote_timer
## - Jump-Pad Double Jump                 <- Consumable air_jump_charges resetting Lurch window

signal move_type_changed(old_type: MoveType, new_type: MoveType)
signal jumped(fatigue_level: int, vertical_velocity: float)
signal landed(impact_speed: float)
signal slide_entered(boosted: bool)
signal wall_jumped(wall_normal: Vector3)

enum MoveType {
	GROUND,
	SLIDE,
	AIR,
	WALL_CLIMB,
	MANTLE,
	ZIPLINE,
}

const UPS_SCALE: float = 39.3701 # 1 meter ≈ 39.37 Source Engine Units

@export var config: ApexMovementConfig

## Runtime combat / ability modifiers (weapon state, ADS, tactical stim, etc.)
var speed_multiplier: float = 1.0
var jump_multiplier: float = 1.0

# Node references
@onready var head: Node3D = $Head
@onready var fp_camera: Camera3D = $Head/FirstPersonCamera
@onready var spring_arm: SpringArm3D = $Head/SpringArm3D
@onready var tp_camera: Camera3D = $Head/SpringArm3D/ThirdPersonCamera
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_check: ShapeCast3D = $CeilingCheck
@onready var character_visual: Node3D = $CharacterVisual

# Procedural limb references
@onready var visual_body: Node3D = $CharacterVisual/BodyPivot
@onready var visual_head: MeshInstance3D = $CharacterVisual/BodyPivot/HeadMesh
@onready var visual_left_leg: Node3D = $CharacterVisual/BodyPivot/LeftLegPivot
@onready var visual_right_leg: Node3D = $CharacterVisual/BodyPivot/RightLegPivot
@onready var visual_left_arm: Node3D = $CharacterVisual/BodyPivot/LeftArmPivot
@onready var visual_right_arm: Node3D = $CharacterVisual/BodyPivot/RightArmPivot

# Core engine state
var move_type: MoveType = MoveType.GROUND
var auto_sprint: bool = true
var is_third_person: bool = false

var crouch_toggled: bool = false
var crouch_held: bool = false
var is_crouching: bool = false
var was_crouch_requested: bool = false
var was_on_floor: bool = false

var current_height: float = 1.8
var spawn_transform: Transform3D

# Engine timers & buffers
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var slide_cooldown: float = 0.0
var lurch_timer: float = 0.0
var air_jump_charges: int = 0

# Anti-MultiJump (Single-tier Jump Fatigue: activates on 1st jump, recovers in ~0.75s grounded)
var jump_fatigue_active: bool = false
var jump_fatigue_timer: float = 0.0

# Wall Climb state
var climb_wall_normal: Vector3 = Vector3.ZERO
var climb_stamina: float = 1.0
var climb_cooldown: float = 0.0
var climb_detach_grace: float = 0.0

# Mantle state
var mantle_start_pos: Vector3 = Vector3.ZERO
var mantle_target_pos: Vector3 = Vector3.ZERO
var mantle_wall_normal: Vector3 = Vector3.ZERO
var mantle_elapsed: float = 0.0
var mantle_exit_ticks: int = 0

# Zipline state
var active_zipline: ApexZipline = null
var nearby_zipline: ApexZipline = null
var zipline_t: float = 0.0
var zipline_dir: float = 1.0
var zipline_air_grabs: int = 0
var zipline_regrab_cooldown: float = 0.0

# Discrete input edge tracking (for true r5 rising-edge Lurch)
var prev_keys: Vector4i = Vector4i.ZERO # (W, S, A, D) previous tick
var scroll_forward_frames: int = 0
var scroll_forward_pulses: int = 0
var scroll_up_hud_timer: float = 0.0
var scroll_down_hud_timer: float = 0.0

# Camera & procedural animation
var camera_pitch: float = 0.0
var current_tilt: float = 0.0
var run_anim_time: float = 0.0


func _ready() -> void:
	if not config:
		config = ApexMovementConfig.new()
	_ensure_input_actions()
	spawn_transform = global_transform
	current_height = config.stand_height
	_apply_camera_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _ensure_input_actions() -> void:
	_ensure_key_action("move_forward", KEY_W)
	_ensure_mouse_action("move_forward", MOUSE_BUTTON_WHEEL_UP)
	_ensure_key_action("move_backward", KEY_S)
	_ensure_key_action("move_left", KEY_A)
	_ensure_key_action("move_right", KEY_D)
	_ensure_key_action("jump", KEY_SPACE)
	_ensure_mouse_action("jump", MOUSE_BUTTON_WHEEL_DOWN)
	_ensure_key_action("crouch_toggle", KEY_C)
	_ensure_key_action("crouch_hold", KEY_CTRL)
	_ensure_key_action("sprint", KEY_SHIFT)
	_ensure_key_action("interact", KEY_E)
	_ensure_key_action("toggle_camera", KEY_V)
	_ensure_key_action("reset_position", KEY_R)
	_ensure_key_action("toggle_autosprint", KEY_F1)
	_ensure_key_action("toggle_help", KEY_H)


func _ensure_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey and (ev.physical_keycode == keycode or ev.keycode == keycode):
			return
	var new_ev := InputEventKey.new()
	new_ev.physical_keycode = keycode
	InputMap.action_add_event(action_name, new_ev)


func _ensure_mouse_action(action_name: String, button_idx: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and ev.button_index == button_idx:
			return
	var new_ev := InputEventMouseButton.new()
	new_ev.button_index = button_idx
	InputMap.action_add_event(action_name, new_ev)


func _input(event: InputEvent) -> void:
	# Capture scroll-wheel pulses in _input so high-speed scrolling is never dropped
	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			jump_buffer_timer = config.jump_buffer_time
			scroll_down_hud_timer = 0.14
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var notches := maxi(1, roundi(event.factor))
			scroll_forward_frames = 2
			scroll_forward_pulses += notches
			scroll_up_hud_timer = 0.14


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and event.button_index == MOUSE_BUTTON_LEFT:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * config.mouse_sensitivity)
		camera_pitch = clampf(camera_pitch - event.relative.y * config.mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
		head.rotation.x = camera_pitch
		return

	if event.is_action_pressed("jump"):
		jump_buffer_timer = config.jump_buffer_time

	if event.is_action_pressed("crouch_toggle"):
		crouch_toggled = not crouch_toggled

	if event.is_action_pressed("interact"):
		_try_interact_zipline()

	if event.is_action_pressed("toggle_camera"):
		is_third_person = not is_third_person
		_apply_camera_mode()

	if event.is_action_pressed("toggle_autosprint"):
		auto_sprint = not auto_sprint

	if event.is_action_pressed("reset_position"):
		reset_to_spawn()


func _apply_camera_mode() -> void:
	fp_camera.current = not is_third_person
	tp_camera.current = is_third_person
	if character_visual:
		character_visual.visible = is_third_person


func _set_move_type(new_type: MoveType) -> void:
	if move_type == new_type:
		return
	var old := move_type
	move_type = new_type
	move_type_changed.emit(old, new_type)


func reset_to_spawn() -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	_set_move_type(MoveType.GROUND)
	active_zipline = null
	crouch_toggled = false
	is_crouching = false
	was_crouch_requested = false
	slide_cooldown = 0.0
	lurch_timer = 0.0
	air_jump_charges = 0
	climb_stamina = 1.0
	climb_cooldown = 0.0
	mantle_exit_ticks = 0
	zipline_air_grabs = 0
	zipline_regrab_cooldown = 0.0
	reset_jump_fatigue()


func reset_jump_fatigue() -> void:
	jump_fatigue_active = false
	jump_fatigue_timer = 0.0


func launch(launch_velocity: Vector3, bonus_lurch_window: float = 0.65, grant_air_jump: bool = false) -> void:
	velocity = launch_velocity
	active_zipline = null
	_set_move_type(MoveType.AIR)
	crouch_toggled = false
	lurch_timer = bonus_lurch_window
	coyote_timer = 0.0
	mantle_exit_ticks = 0
	if grant_air_jump:
		air_jump_charges = 1
	reset_jump_fatigue()


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	nearby_zipline = _find_nearest_zipline()

	var input_vec := _get_move_input()
	var wish_dir := (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	crouch_held = Input.is_action_pressed("crouch_hold")
	var wants_crouch := crouch_held or crouch_toggled
	var crouch_just_requested := wants_crouch and not was_crouch_requested
	var ceiling_blocked := _is_ceiling_blocked()

	match move_type:
		MoveType.ZIPLINE:
			_tick_zipline(wish_dir, crouch_just_requested, delta)
			was_crouch_requested = wants_crouch
			_finish_tick_visuals(input_vec, delta)
			return
		MoveType.MANTLE:
			_tick_mantle(wish_dir, input_vec, crouch_just_requested, delta)
			was_crouch_requested = wants_crouch
			_finish_tick_visuals(input_vec, delta)
			return
		MoveType.WALL_CLIMB:
			_tick_wall_climb(input_vec, wants_crouch, delta)
			was_crouch_requested = wants_crouch
			floor_snap_length = 0.0
			move_and_slide()
			was_on_floor = is_on_floor()
			_finish_tick_visuals(input_vec, delta)
			return

	# GROUND / SLIDE / AIR
	var on_floor := is_on_floor()
	if on_floor and not was_on_floor:
		landed.emit(absf(velocity.y))

	if on_floor:
		coyote_timer = config.coyote_time
		climb_stamina = 1.0
		zipline_air_grabs = 0
		air_jump_charges = 0
		if jump_fatigue_timer > 0.0:
			jump_fatigue_timer = maxf(0.0, jump_fatigue_timer - delta)
			if jump_fatigue_timer <= 0.0:
				jump_fatigue_active = false
		if move_type == MoveType.AIR:
			_set_move_type(MoveType.GROUND)
	else:
		if move_type == MoveType.GROUND or move_type == MoveType.SLIDE:
			_set_move_type(MoveType.AIR)

	# Handle Mantle-Exit transition ticks (2-3 ticks at 120Hz):
	# Player has brief mantle_exit_speed on the ledge before normal ground clamp.
	# Pressing Crouch + Jump here naturally chains Slide Boost + Crouch Jump = Superglide!
	var in_mantle_exit := mantle_exit_ticks > 0
	if in_mantle_exit:
		mantle_exit_ticks -= 1
		if wants_crouch and move_type == MoveType.GROUND:
			# Allow slide entry before jump is processed on this exact tick
			_try_enter_slide(wish_dir, false)

	# Process Jump BEFORE ground friction so timed jumps preserve horizontal speed
	var jumped_this_frame := false
	if jump_buffer_timer > 0.0:
		if on_floor or coyote_timer > 0.0:
			# If player pressed crouch & jump on the same tick while sliding-eligible, let slide trigger first
			if wants_crouch and move_type == MoveType.GROUND and (crouch_just_requested or in_mantle_exit):
				_try_enter_slide(wish_dir, _get_slope_downhill_factor() > 0.08)
			_perform_ground_jump(ceiling_blocked)
			jumped_this_frame = true
			on_floor = false
		elif air_jump_charges > 0:
			_perform_air_jump(wish_dir)
			jumped_this_frame = true

	# If mantle-exit ticks expired without jumping or sliding, apply Apex's brief
	# oblique forward-upward hop onto/over the ledge instead of freezing dead
	if in_mantle_exit and mantle_exit_ticks == 0 and move_type == MoveType.GROUND and not jumped_this_frame:
		var hop_dir := -mantle_wall_normal
		hop_dir.y = 0.0
		hop_dir = hop_dir.normalized() if hop_dir.length() > 0.01 else -global_transform.basis.z
		velocity.x = hop_dir.x * config.mantle_end_hop_forward
		velocity.z = hop_dir.z * config.mantle_end_hop_forward
		velocity.y = config.mantle_end_hop_up
		_set_move_type(MoveType.AIR)
		on_floor = false
		jumped_this_frame = true

	# Pure state-based Apex Slide entry:
	# Whenever on floor + crouching + fast enough (including landing while already crouched!), enter SLIDE!
	if on_floor and not jumped_this_frame:
		var on_downhill := _get_slope_downhill_factor() > 0.08
		if wants_crouch:
			if move_type != MoveType.SLIDE:
				_try_enter_slide(wish_dir, on_downhill)
			else:
				if get_horizontal_speed() < config.slide_exit_speed and not on_downhill:
					_set_move_type(MoveType.GROUND)
			is_crouching = true
		else:
			if ceiling_blocked:
				is_crouching = true
				if move_type == MoveType.SLIDE and get_horizontal_speed() < config.slide_exit_speed:
					_set_move_type(MoveType.GROUND)
			else:
				if move_type == MoveType.SLIDE:
					_set_move_type(MoveType.GROUND)
				is_crouching = false
	else:
		is_crouching = wants_crouch or ceiling_blocked

	# Check airborne Wall-Climb / Ledge-Mantle attachment
	# Note: Attachment requires velocity.y <= climb_attach_max_vy (5.4 m/s).
	# Fresh jump (7.2) won't attach immediately; fatigued jump (5.18) attaches on frame 1!
	if move_type == MoveType.AIR and not jumped_this_frame and climb_cooldown <= 0.0:
		if _try_attach_wall_or_mantle(wish_dir, input_vec):
			was_crouch_requested = wants_crouch
			_finish_tick_visuals(input_vec, delta)
			return

	# Integrate movement physics
	match move_type:
		MoveType.SLIDE:
			_process_slide_movement(wish_dir, delta)
		MoveType.GROUND:
			_process_ground_movement(wish_dir, input_vec, delta)
		MoveType.AIR:
			_process_air_movement(wish_dir, input_vec, delta)

	was_crouch_requested = wants_crouch
	floor_snap_length = 0.0 if jumped_this_frame else 0.25
	move_and_slide()
	was_on_floor = is_on_floor()

	if global_position.y < -30.0:
		reset_to_spawn()

	_finish_tick_visuals(input_vec, delta)


func _finish_tick_visuals(input_vec: Vector2, delta: float) -> void:
	prev_keys = _sample_wasd_keys()
	if scroll_forward_frames > 0:
		scroll_forward_frames -= 1
	scroll_forward_pulses = 0
	_update_collider_and_camera(input_vec, delta)
	_update_character_visual(delta)


func _tick_timers(delta: float) -> void:
	if coyote_timer > 0.0:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	if slide_cooldown > 0.0:
		slide_cooldown = maxf(0.0, slide_cooldown - delta)
	if lurch_timer > 0.0:
		lurch_timer = maxf(0.0, lurch_timer - delta)
	if climb_cooldown > 0.0:
		climb_cooldown = maxf(0.0, climb_cooldown - delta)
	if climb_detach_grace > 0.0:
		climb_detach_grace = maxf(0.0, climb_detach_grace - delta)
	if zipline_regrab_cooldown > 0.0:
		zipline_regrab_cooldown = maxf(0.0, zipline_regrab_cooldown - delta)
	if scroll_up_hud_timer > 0.0:
		scroll_up_hud_timer = maxf(0.0, scroll_up_hud_timer - delta)
	if scroll_down_hud_timer > 0.0:
		scroll_down_hud_timer = maxf(0.0, scroll_down_hud_timer - delta)


# =============================================================================
# PRIMITIVE 1 & 2: GROUND, SLIDE & SOURCE FRICTION / ACCELERATION
# =============================================================================

func _try_enter_slide(wish_dir: Vector3, on_downhill: bool) -> void:
	var horiz_speed := get_horizontal_speed()
	var fast_enough := horiz_speed >= config.slide_min_entry_speed * speed_multiplier

	if fast_enough and slide_cooldown <= 0.0:
		_set_move_type(MoveType.SLIDE)
		var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
		var slide_dir := wish_dir if (mantle_exit_ticks > 0 and wish_dir != Vector3.ZERO) else (horiz_vel.normalized() if horiz_vel.length() > 0.1 else wish_dir)
		if slide_dir == Vector3.ZERO:
			slide_dir = -global_transform.basis.z
		var boosted_speed := minf(horiz_speed + config.slide_boost_impulse, config.max_slide_slope_speed)
		# On flat sprint (7.6 + 3.5 = 11.1), naturally stays within max_slide_boost_speed;
		# on mantle exit (10.2 + 3.5 = 13.7), naturally carries the burst!
		if horiz_speed <= config.sprint_speed * speed_multiplier + 0.5:
			boosted_speed = minf(boosted_speed, config.max_slide_boost_speed * speed_multiplier)
		velocity.x = slide_dir.x * boosted_speed
		velocity.z = slide_dir.z * boosted_speed
		slide_cooldown = config.slide_cooldown_time
		slide_entered.emit(true)
	elif on_downhill and horiz_speed >= config.slide_exit_speed * 1.15:
		_set_move_type(MoveType.SLIDE)
		slide_entered.emit(false)
	# Otherwise: stay in MoveType.GROUND with is_crouching = true -> normal crouch friction naturally creates "Dead Slide"!


func _process_ground_movement(wish_dir: Vector3, input_vec: Vector2, delta: float) -> void:
	_apply_friction(config.ground_friction, delta)

	var target_speed := config.walk_speed
	if is_crouching:
		target_speed = config.crouch_speed
	elif _is_sprinting(input_vec):
		target_speed = config.sprint_speed
	target_speed *= speed_multiplier

	_accelerate(wish_dir, target_speed, config.ground_accel, delta)


func _process_slide_movement(wish_dir: Vector3, delta: float) -> void:
	var downhill_factor := _get_slope_downhill_factor()
	var effective_friction := config.slide_flat_friction
	if downhill_factor > 0.05:
		var downhill_t := clampf(downhill_factor / 0.34, 0.0, 1.0)
		effective_friction = lerpf(config.slide_flat_friction, config.slide_downhill_friction, downhill_t)
	elif downhill_factor < -0.05:
		effective_friction = config.slide_flat_friction * config.slide_uphill_friction_mult

	_apply_friction(effective_friction, delta)

	if downhill_factor <= 0.05:
		var horiz_vel_drag := Vector3(velocity.x, 0.0, velocity.z)
		var spd := horiz_vel_drag.length()
		if spd > 0.01:
			var new_spd := maxf(spd - config.slide_flat_drag * delta, 0.0)
			velocity.x = horiz_vel_drag.x * (new_spd / spd)
			velocity.z = horiz_vel_drag.z * (new_spd / spd)

	var floor_normal := get_floor_normal()
	if floor_normal != Vector3.ZERO and floor_normal.y < 0.995:
		var slope_gravity := Vector3(0.0, -config.slide_slope_accel, 0.0)
		var slope_dir := slope_gravity - floor_normal * slope_gravity.dot(floor_normal)
		velocity.x += slope_dir.x * delta
		velocity.z += slope_dir.z * delta

	if wish_dir != Vector3.ZERO:
		var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
		var speed := horiz_vel.length()
		if speed > 0.5:
			var vel_dir := horiz_vel / speed
			var lateral_wish := wish_dir - vel_dir * wish_dir.dot(vel_dir)
			if lateral_wish.length() > 0.05:
				var lat_dir := lateral_wish.normalized()
				velocity.x += lat_dir.x * config.slide_steer_accel * delta
				velocity.z += lat_dir.z * config.slide_steer_accel * delta
				var steered := Vector3(velocity.x, 0.0, velocity.z)
				if steered.length() > speed:
					steered = steered.normalized() * speed
					velocity.x = steered.x
					velocity.z = steered.z

	var final_horiz := Vector3(velocity.x, 0.0, velocity.z)
	if final_horiz.length() > config.max_slide_slope_speed:
		final_horiz = final_horiz.normalized() * config.max_slide_slope_speed
		velocity.x = final_horiz.x
		velocity.z = final_horiz.z


# =============================================================================
# PRIMITIVE 3: AIR MOVEMENT, TRUE r5 ADDITIVE VECTOR LURCH & JUMP FATIGUE
# =============================================================================

func _get_lurch_strength() -> float:
	if lurch_timer <= 0.0 or not config or config.lurch_window <= 0.0:
		return 0.0
	var elapsed := config.lurch_window - lurch_timer
	if elapsed <= config.lurch_plateau_time:
		return 1.0
	var decay_duration := maxf(config.lurch_window - config.lurch_plateau_time, 0.01)
	return clampf(1.0 - (elapsed - config.lurch_plateau_time) / decay_duration, 0.0, 1.0)


func _process_air_movement(wish_dir: Vector3, _input_vec: Vector2, delta: float) -> void:
	velocity.y -= config.gravity * delta

	# Unified r5 rising-edge additive vector Lurch (0.0-0.2s at 100%, 0.2-0.4s linear decay)
	if lurch_timer > 0.0:
		var strength := _get_lurch_strength()
		var cur_keys := _sample_wasd_keys()

		# Each scroll-up notch is a discrete W press; rapid notches stack vectors losslessly up to ~90°
		if scroll_forward_pulses > 0:
			var strafe_x := float(cur_keys.w - cur_keys.z) # D - A
			var pulse_dir := (global_transform.basis * Vector3(strafe_x, 0.0, -1.0)).normalized()
			for _i in range(scroll_forward_pulses):
				_apply_r5_lurch(pulse_dir, strength)

		# Keyboard WASD rising edges (enables Ras-Strafe, Neo-Strafe, midair redirects)
		var w_rise := cur_keys.x == 1 and prev_keys.x == 0
		var s_rise := cur_keys.y == 1 and prev_keys.y == 0
		var a_rise := cur_keys.z == 1 and prev_keys.z == 0
		var d_rise := cur_keys.w == 1 and prev_keys.w == 0
		if (w_rise or s_rise or a_rise or d_rise) and wish_dir != Vector3.ZERO:
			_apply_r5_lurch(wish_dir, strength)

	_air_accelerate(wish_dir, config.sprint_speed * speed_multiplier, config.air_accel, delta)


func _apply_r5_lurch(lurch_dir: Vector3, strength: float) -> void:
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var old_speed := horiz.length()
	var new_vel := horiz + lurch_dir * (config.lurch_impulse * strength)
	# Never allow Lurch to accelerate above old_speed (only tiny floor for standing jumps)
	var max_speed := maxf(old_speed, config.lurch_min_speed_cap)
	if new_vel.length() > max_speed:
		new_vel = new_vel.normalized() * max_speed
	velocity.x = new_vel.x
	velocity.z = new_vel.z


func _perform_ground_jump(ceiling_blocked: bool) -> void:
	var is_fatigued := jump_fatigue_active and jump_fatigue_timer > 0.0
	var fatigue_mult := config.jump_fatigue_vel_mult if is_fatigued else 1.0
	var posture_scale := config.crouch_jump_velocity_scale if (move_type == MoveType.SLIDE or is_crouching) else 1.0

	var vy := config.jump_velocity * fatigue_mult * posture_scale * jump_multiplier
	velocity.y = vy
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	lurch_timer = config.lurch_window
	mantle_exit_ticks = 0
	_set_move_type(MoveType.AIR)

	# Single-tier fatigue arms immediately after 1st jump; recovers after ~0.75s grounded
	jump_fatigue_active = true
	jump_fatigue_timer = config.jump_fatigue_recovery_time

	if crouch_toggled and not crouch_held and not ceiling_blocked:
		crouch_toggled = false

	jumped.emit(1 if is_fatigued else 0, vy)


func _perform_air_jump(wish_dir: Vector3) -> void:
	air_jump_charges = maxi(air_jump_charges - 1, 0)
	jump_buffer_timer = 0.0
	lurch_timer = config.lurch_window

	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var speed := maxf(horiz.length(), config.air_jump_min_horiz_speed)
	var dir := wish_dir if wish_dir != Vector3.ZERO else (horiz.normalized() if horiz.length() > 0.2 else -global_transform.basis.z)
	dir.y = 0.0
	dir = dir.normalized()

	velocity = Vector3(dir.x * speed, config.air_jump_up_velocity * jump_multiplier, dir.z * speed)
	jumped.emit(0, velocity.y)


# =============================================================================
# PRIMITIVE 4: WALL CLIMB (EMERGENT WALL-BOUNCE & FATIGUE WALL-BOUNCE!)
# =============================================================================

func _try_attach_wall_or_mantle(wish_dir: Vector3, input_vec: Vector2) -> bool:
	var wall_normal := _detect_wall_normal()
	if wall_normal == Vector3.ZERO:
		return false

	# Direct ledge mantle when moving forward into a waist-high ledge
	if input_vec.y < -0.2:
		var ledge_pos := _detect_ledge_for_mantle(wall_normal)
		if ledge_pos != Vector3.INF:
			_start_mantle(ledge_pos, wall_normal)
			return true

	# Core r5 wall-climb attachment gate: vertical velocity must be <= climb_attach_max_vy!
	# - Fresh standstill jump (vy = 7.2) does NOT attach on frame 1.
	# - Slide-jump flying into a wall reaches vy <= 5.4 on impact -> attaches -> Wall-Bounce!
	# - Fatigued standstill jump (vy = 5.18 <= 5.4) attaches immediately -> Fatigue Wall-Bounce!
	if climb_stamina <= 0.05 or velocity.y > config.climb_attach_max_vy:
		return false

	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var moving_into_wall := wish_dir.dot(-wall_normal) > 0.1 or horiz.dot(-wall_normal) > 0.35
	var forward := -global_transform.basis.z
	forward.y = 0.0
	var facing_wall := forward.normalized().dot(-wall_normal) >= config.climb_facing_dot

	if not (moving_into_wall or (facing_wall and input_vec.y < -0.1)):
		return false

	climb_wall_normal = wall_normal
	climb_detach_grace = 0.10
	is_crouching = false
	crouch_toggled = false
	reset_jump_fatigue()
	slide_cooldown = 0.0
	_set_move_type(MoveType.WALL_CLIMB)
	return true


func _tick_wall_climb(input_vec: Vector2, wants_crouch: bool, delta: float) -> void:
	# THE ONLY WALL-JUMP PRIMITIVE: pressing Jump while attached in WALL_CLIMB!
	if jump_buffer_timer > 0.0:
		_perform_wall_jump(climb_wall_normal)
		return

	if wants_crouch or climb_stamina <= 0.0:
		_set_move_type(MoveType.AIR)
		climb_cooldown = config.climb_cooldown_time
		if climb_stamina <= 0.0:
			velocity = climb_wall_normal * 1.1 + Vector3(0.0, -0.4, 0.0)
		return

	var current_wall := _detect_wall_normal()
	if current_wall == Vector3.ZERO:
		var ledge := _detect_ledge_for_mantle(climb_wall_normal)
		if ledge != Vector3.INF:
			_start_mantle(ledge, climb_wall_normal)
			return
		_set_move_type(MoveType.AIR)
		climb_cooldown = config.climb_cooldown_time
		return

	climb_wall_normal = current_wall

	# Check for top ledge while climbing
	if input_vec.y < -0.15:
		var top_ledge := _detect_ledge_for_mantle(climb_wall_normal)
		if top_ledge != Vector3.INF:
			_start_mantle(top_ledge, climb_wall_normal)
			return

	# If player stops pressing W (e.g. releasing W during wall-bounce setup), give brief wall-surf grace then detach
	if input_vec.y >= -0.15:
		if climb_detach_grace <= 0.0:
			_set_move_type(MoveType.AIR)
			climb_cooldown = config.climb_cooldown_time
			return
		# Preserve tangential velocity during brief wall-surf contact
		var horiz := Vector3(velocity.x, 0.0, velocity.z)
		var into := horiz.dot(climb_wall_normal)
		if into < 0.0:
			horiz -= climb_wall_normal * into
		velocity.x = horiz.x
		velocity.z = horiz.z
		velocity.y = maxf(velocity.y - config.gravity * 0.35 * delta, -1.5)
		return

	climb_detach_grace = 0.10
	climb_stamina = maxf(0.0, climb_stamina - delta / maxf(config.climb_max_duration, 0.1))
	var up_speed := lerpf(config.climb_min_speed, config.climb_speed, climb_stamina)
	var wall_right := Vector3.UP.cross(climb_wall_normal).normalized()
	var strafe_vel := wall_right * (input_vec.x * config.climb_strafe_speed)
	var adhere := -climb_wall_normal * 1.6
	velocity = Vector3(strafe_vel.x + adhere.x, up_speed, strafe_vel.z + adhere.z)


func _perform_wall_jump(wall_normal: Vector3) -> void:
	jump_buffer_timer = 0.0
	climb_cooldown = config.climb_cooldown_time
	lurch_timer = config.lurch_window
	slide_cooldown = 0.0
	_set_move_type(MoveType.AIR)

	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var into_wall := horiz.dot(wall_normal)
	if into_wall < 0.0:
		horiz -= wall_normal * into_wall

	horiz += wall_normal * config.wall_jump_normal_impulse
	velocity.x = horiz.x
	velocity.z = horiz.z
	velocity.y = config.wall_jump_up_velocity * jump_multiplier
	wall_jumped.emit(wall_normal)


# =============================================================================
# PRIMITIVE 5: MANTLE (EMERGENT SUPERGLIDE ON EXIT TRANSITION!)
# =============================================================================

func _start_mantle(target_pos: Vector3, wall_normal: Vector3) -> void:
	mantle_start_pos = global_position
	mantle_target_pos = target_pos
	mantle_wall_normal = wall_normal
	mantle_elapsed = 0.0
	is_crouching = false
	crouch_toggled = false
	velocity = Vector3.ZERO
	reset_jump_fatigue()
	slide_cooldown = 0.0
	_set_move_type(MoveType.MANTLE)


func _tick_mantle(wish_dir: Vector3, input_vec: Vector2, crouch_just_requested: bool, delta: float) -> void:
	mantle_elapsed += delta
	var duration := maxf(config.mantle_duration, 0.05)
	var progress := clampf(mantle_elapsed / duration, 0.0, 1.0)

	# Mantle Cancel (press S or Crouch before reaching top) -> grants brief ledge coyote (enables Mantle Jump!)
	if progress < 0.85 and (input_vec.y > 0.5 or crouch_just_requested):
		_set_move_type(MoveType.AIR)
		climb_cooldown = config.climb_cooldown_time
		coyote_timer = config.coyote_time
		velocity = mantle_wall_normal * 2.0 + Vector3(0.0, -0.8, 0.0)
		return

	var y_t := 1.0 - pow(1.0 - progress, 3.0)
	var xz_t := smoothstep(0.18, 1.0, progress)
	global_position = Vector3(
		lerpf(mantle_start_pos.x, mantle_target_pos.x, xz_t),
		lerpf(mantle_start_pos.y, mantle_target_pos.y, y_t),
		lerpf(mantle_start_pos.z, mantle_target_pos.z, xz_t)
	)
	velocity = Vector3.ZERO

	if progress >= 1.0:
		global_position = mantle_target_pos
		_set_move_type(MoveType.GROUND)
		coyote_timer = config.coyote_time
		# r5 Mantle Exit Transition: briefly carry mantle_exit_speed for a few ticks.
		# If player inputs Crouch + Jump here, normal Slide Boost + Crouch Jump = Superglide!
		var exit_dir := wish_dir if wish_dir != Vector3.ZERO else -mantle_wall_normal
		exit_dir.y = 0.0
		exit_dir = exit_dir.normalized()
		velocity = exit_dir * (config.mantle_exit_speed * speed_multiplier)
		mantle_exit_ticks = config.mantle_exit_transition_ticks


# =============================================================================
# PRIMITIVE 6: ZIPLINE (EMERGENT SUPERJUMP / ELITE JUMP / MANTLE JUMP!)
# =============================================================================

func _find_nearest_zipline() -> ApexZipline:
	var best: ApexZipline = null
	var best_dist := INF
	var check_pos := global_position + Vector3(0.0, 1.0, 0.0)
	for node in get_tree().get_nodes_in_group("apex_ziplines"):
		var zip := node as ApexZipline
		if not zip:
			continue
		var d := zip.get_distance_to_point(check_pos)
		if d <= zip.interact_radius and d < best_dist:
			best_dist = d
			best = zip
	return best


func _try_interact_zipline() -> void:
	if move_type == MoveType.ZIPLINE:
		_detach_zipline(false, Vector3.ZERO)
		return
	if zipline_regrab_cooldown > 0.0:
		return
	if not is_on_floor() and zipline_air_grabs >= config.zipline_max_air_grabs:
		return

	var zip := _find_nearest_zipline()
	if not zip:
		return

	# Notice: we intentionally do NOT clear coyote_timer on attach!
	# If attached while grounded (or right after mantle cancel), jumping while
	# coyote_timer > 0 naturally stacks ground jump + detach lift = Zipline Superjump!
	if not is_on_floor():
		zipline_air_grabs += 1
	active_zipline = zip
	is_crouching = false
	crouch_toggled = false
	reset_jump_fatigue()
	slide_cooldown = 0.0
	_set_move_type(MoveType.ZIPLINE)

	var check_pos := global_position + Vector3(0.0, 1.0, 0.0)
	zipline_t = zip.get_closest_t(check_pos)
	var cam_fwd := -fp_camera.global_transform.basis.z
	var zip_dir := zip.get_direction()
	if zip.is_vertical():
		if zipline_t < 0.12:
			zipline_dir = 1.0
		elif zipline_t > 0.88:
			zipline_dir = -1.0
		else:
			zipline_dir = 1.0 if cam_fwd.dot(zip_dir) >= -0.15 else -1.0
	else:
		zipline_dir = 1.0 if cam_fwd.dot(zip_dir) >= 0.0 else -1.0


func _tick_zipline(wish_dir: Vector3, crouch_just_requested: bool, delta: float) -> void:
	if jump_buffer_timer > 0.0:
		_detach_zipline(true, wish_dir)
		return
	if crouch_just_requested:
		_detach_zipline(false, wish_dir)
		return

	var zip_len := active_zipline.get_length()
	zipline_t += (config.zipline_speed / zip_len) * delta * zipline_dir
	var cable_pos := active_zipline.get_point_at_t(zipline_t)
	var target_pos := cable_pos - Vector3(0.0, 1.35, 0.0)
	global_position = global_position.lerp(target_pos, clampf(22.0 * delta, 0.0, 1.0))
	velocity = active_zipline.get_direction() * (config.zipline_speed * zipline_dir)

	if zipline_t >= 1.0 or zipline_t <= 0.0:
		var exit_vel := velocity
		if active_zipline.is_vertical() and zipline_dir > 0.0:
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			exit_vel = fwd.normalized() * 4.5 + Vector3(0.0, 6.2, 0.0)
		active_zipline = null
		zipline_regrab_cooldown = config.zipline_regrab_cooldown
		velocity = exit_vel
		lurch_timer = config.lurch_window
		_set_move_type(MoveType.AIR)


func _detach_zipline(did_jump: bool, wish_dir: Vector3) -> void:
	var zip_vel := velocity
	active_zipline = null
	zipline_regrab_cooldown = config.zipline_regrab_cooldown
	jump_buffer_timer = 0.0
	_set_move_type(MoveType.AIR)

	if did_jump:
		var horiz := Vector3(zip_vel.x, 0.0, zip_vel.z)
		var launch_dir := wish_dir
		if launch_dir == Vector3.ZERO:
			launch_dir = horiz.normalized() if horiz.length() > 0.5 else (-global_transform.basis.z)
			launch_dir.y = 0.0
			launch_dir = launch_dir.normalized()

		var carry_speed := maxf(horiz.length(), config.sprint_speed * 0.95)
		var vy := config.zipline_detach_up_min
		# Ground/ledge coyote overlap naturally adds detach lift -> emergent Superjump / Mantle Jump!
		if coyote_timer > 0.0:
			vy += config.zipline_ground_detach_lift
			coyote_timer = 0.0

		velocity = Vector3(launch_dir.x * carry_speed, vy * jump_multiplier, launch_dir.z * carry_speed)
		lurch_timer = config.lurch_window
		jumped.emit(0, velocity.y)
	else:
		velocity = zip_vel * 0.65


# =============================================================================
# LOW-LEVEL SOURCE MATH & GEOMETRY QUERIES
# =============================================================================

func _apply_friction(friction_value: float, delta: float) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz_vel.length()
	if speed < 0.001:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var control := maxf(speed, config.stop_speed)
	var drop := control * friction_value * delta
	var new_speed := maxf(speed - drop, 0.0) / speed
	velocity.x *= new_speed
	velocity.z *= new_speed


func _accelerate(wish_dir: Vector3, wish_speed: float, accel: float, delta: float) -> void:
	if wish_dir == Vector3.ZERO:
		return
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var current_speed := horiz_vel.dot(wish_dir)
	var add_speed := wish_speed - current_speed
	if add_speed <= 0.0:
		return
	var accel_speed := minf(accel * delta * wish_speed, add_speed)
	velocity.x += accel_speed * wish_dir.x
	velocity.z += accel_speed * wish_dir.z


func _air_accelerate(wish_dir: Vector3, wish_speed: float, accel: float, delta: float) -> void:
	if wish_dir == Vector3.ZERO:
		return
	var capped_speed := minf(wish_speed, config.air_speed_cap)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var current_speed := horiz_vel.dot(wish_dir)
	var add_speed := capped_speed - current_speed
	if add_speed <= 0.0:
		return
	var accel_speed := minf(accel * delta * wish_speed, add_speed)
	velocity.x += accel_speed * wish_dir.x
	velocity.z += accel_speed * wish_dir.z


func _sample_wasd_keys() -> Vector4i:
	return Vector4i(
		1 if Input.is_physical_key_pressed(KEY_W) else 0,
		1 if Input.is_physical_key_pressed(KEY_S) else 0,
		1 if Input.is_physical_key_pressed(KEY_A) else 0,
		1 if Input.is_physical_key_pressed(KEY_D) else 0
	)


func _get_move_input() -> Vector2:
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_backward")
	if scroll_forward_frames > 0 or scroll_forward_pulses > 0:
		y = -1.0
	return Vector2(x, y)


func _is_sprinting(input_vec: Vector2) -> bool:
	if is_crouching or move_type == MoveType.SLIDE:
		return false
	if input_vec.y >= -0.1:
		return false
	var shift_held := Input.is_action_pressed("sprint")
	return (not shift_held) if auto_sprint else shift_held


func _detect_wall_normal() -> Vector3:
	if is_on_wall():
		var n := get_wall_normal()
		if absf(n.y) < 0.30:
			return Vector3(n.x, 0.0, n.z).normalized()

	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, current_height * 0.52, 0.0)
	var dirs := [
		-global_transform.basis.z,
		global_transform.basis.x,
		-global_transform.basis.x,
		global_transform.basis.z,
	]
	for dir in dirs:
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * config.climb_detect_distance)
		query.exclude = [get_rid()]
		var result := space_state.intersect_ray(query)
		if result and absf(result.normal.y) < 0.30:
			return Vector3(result.normal.x, 0.0, result.normal.z).normalized()
	return Vector3.ZERO


func _detect_ledge_for_mantle(wall_normal: Vector3) -> Vector3:
	var probe_dir := -wall_normal
	var space_state := get_world_3d().direct_space_state

	var waist_origin := global_position + Vector3(0.0, 0.72, 0.0)
	var waist_query := PhysicsRayQueryParameters3D.create(waist_origin, waist_origin + probe_dir * 0.85)
	waist_query.exclude = [get_rid()]
	var wall_hit := space_state.intersect_ray(waist_query)
	if not wall_hit:
		return Vector3.INF

	var head_origin := global_position + Vector3(0.0, 1.75, 0.0)
	var head_query := PhysicsRayQueryParameters3D.create(head_origin, head_origin + probe_dir * 0.90)
	head_query.exclude = [get_rid()]
	if space_state.intersect_ray(head_query):
		return Vector3.INF

	var top_probe_xz: Vector3 = wall_hit.position + probe_dir * 0.36
	var down_start := Vector3(top_probe_xz.x, global_position.y + config.mantle_max_ledge_height + 0.15, top_probe_xz.z)
	var down_end := Vector3(top_probe_xz.x, global_position.y + config.mantle_min_ledge_height - 0.1, top_probe_xz.z)
	var down_query := PhysicsRayQueryParameters3D.create(down_start, down_end)
	down_query.exclude = [get_rid()]
	var top_hit := space_state.intersect_ray(down_query)
	if not top_hit or top_hit.normal.y < 0.75:
		return Vector3.INF

	var dy: float = top_hit.position.y - global_position.y
	if dy < config.mantle_min_ledge_height or dy > config.mantle_max_ledge_height:
		return Vector3.INF

	var stand_query := PhysicsRayQueryParameters3D.create(
		top_hit.position + Vector3(0.0, 0.15, 0.0),
		top_hit.position + Vector3(0.0, 1.45, 0.0)
	)
	stand_query.exclude = [get_rid()]
	if space_state.intersect_ray(stand_query):
		return Vector3.INF

	return top_hit.position + Vector3(0.0, 0.04, 0.0)


func _is_ceiling_blocked() -> bool:
	if not ceiling_check:
		return false
	ceiling_check.force_shapecast_update()
	return ceiling_check.is_colliding()


func _get_slope_downhill_factor() -> float:
	var n := get_floor_normal()
	if n == Vector3.ZERO or n.y >= 0.995:
		return 0.0
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.length() < 0.2:
		return 0.0
	return horiz_vel.normalized().dot(Vector3(n.x, 0.0, n.z))


# =============================================================================
# COLLIDER, CAMERA & PROCEDURAL 3P VISUALS
# =============================================================================

func _update_collider_and_camera(input_vec: Vector2, delta: float) -> void:
	var target_height := config.crouch_height if is_crouching else config.stand_height
	current_height = lerpf(current_height, target_height, clampf(config.crouch_lerp_speed * delta, 0.0, 1.0))

	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		capsule.height = current_height
	collision_shape.position.y = current_height * 0.5

	var target_eye := config.stand_eye_height
	if move_type == MoveType.SLIDE:
		target_eye = config.slide_eye_height
	elif is_crouching:
		target_eye = config.crouch_eye_height
	head.position.y = lerpf(head.position.y, target_eye, clampf(config.crouch_lerp_speed * delta, 0.0, 1.0))

	var speed := get_horizontal_speed()
	var fov_t := clampf((speed - config.fov_speed_threshold) / 8.0, 0.0, 1.0)
	var target_fov := lerpf(config.base_fov, config.max_fov, fov_t)
	fp_camera.fov = lerpf(fp_camera.fov, target_fov, clampf(10.0 * delta, 0.0, 1.0))
	tp_camera.fov = lerpf(tp_camera.fov, target_fov - 5.0, clampf(10.0 * delta, 0.0, 1.0))

	var target_tilt := 0.0
	if move_type == MoveType.SLIDE:
		var side_sign := -1.0 if input_vec.x >= 0.0 else 1.0
		target_tilt = deg_to_rad(config.slide_camera_tilt_deg * side_sign)
	elif move_type == MoveType.WALL_CLIMB:
		target_tilt = deg_to_rad(-input_vec.x * 2.5)
	else:
		target_tilt = deg_to_rad(-input_vec.x * config.strafe_camera_tilt_deg)
	current_tilt = lerpf(current_tilt, target_tilt, clampf(10.0 * delta, 0.0, 1.0))
	fp_camera.rotation.z = current_tilt


func _update_character_visual(delta: float) -> void:
	if not visual_body:
		return
	var speed := get_horizontal_speed()

	match move_type:
		MoveType.ZIPLINE:
			visual_body.position.y = lerpf(visual_body.position.y, -0.15, 14.0 * delta)
			visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(14.0), 12.0 * delta)
			visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-150.0), 14.0 * delta)
			visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(-155.0), 14.0 * delta)
			visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(18.0), 12.0 * delta)
			visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(-12.0), 12.0 * delta)
		MoveType.WALL_CLIMB, MoveType.MANTLE:
			run_anim_time += delta * 14.0
			var climb_swing := sin(run_anim_time) * 0.65
			visual_body.position.y = lerpf(visual_body.position.y, 0.05, 14.0 * delta)
			visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-18.0 if move_type == MoveType.MANTLE else -6.0), 14.0 * delta)
			visual_left_arm.rotation.x = deg_to_rad(-125.0) + climb_swing
			visual_right_arm.rotation.x = deg_to_rad(-125.0) - climb_swing
			visual_left_leg.rotation.x = -climb_swing * 0.6 - 0.25
			visual_right_leg.rotation.x = climb_swing * 0.6 - 0.25
		MoveType.SLIDE:
			visual_body.position.y = lerpf(visual_body.position.y, -0.45, 14.0 * delta)
			visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(42.0), 14.0 * delta)
			visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(-65.0), 14.0 * delta)
			visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(25.0), 14.0 * delta)
			visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-30.0), 14.0 * delta)
			visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(20.0), 14.0 * delta)
		MoveType.AIR:
			var tuck := 0.35 if is_crouching else 0.12
			visual_body.position.y = lerpf(visual_body.position.y, -tuck, 12.0 * delta)
			visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-8.0), 10.0 * delta)
			visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(-35.0 if is_crouching else -18.0), 12.0 * delta)
			visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(20.0 if is_crouching else 12.0), 12.0 * delta)
			visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
			visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
		MoveType.GROUND:
			if is_crouching:
				visual_body.position.y = lerpf(visual_body.position.y, -0.35, 14.0 * delta)
				visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-16.0), 12.0 * delta)
				run_anim_time += delta * speed * 2.4
				var swing := sin(run_anim_time) * clampf(speed / config.crouch_speed, 0.0, 1.0) * 0.45
				visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, swing - 0.35, 14.0 * delta)
				visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, -swing - 0.35, 14.0 * delta)
				visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, -swing * 0.6, 14.0 * delta)
				visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, swing * 0.6, 14.0 * delta)
			else:
				visual_body.position.y = lerpf(visual_body.position.y, 0.0, 14.0 * delta)
				var lean := clampf(speed / config.sprint_speed, 0.0, 1.0) * -10.0
				visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(lean), 12.0 * delta)
				if speed > 0.25:
					run_anim_time += delta * speed * 1.85
					var amp := clampf(speed / config.sprint_speed, 0.2, 1.0) * 0.75
					var swing := sin(run_anim_time) * amp
					visual_left_leg.rotation.x = swing
					visual_right_leg.rotation.x = -swing
					visual_left_arm.rotation.x = -swing * 0.85
					visual_right_arm.rotation.x = swing * 0.85
				else:
					visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, 0.0, 12.0 * delta)
					visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, 0.0, 12.0 * delta)
					visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, 0.0, 12.0 * delta)
					visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, 0.0, 12.0 * delta)


# =============================================================================
# ENGINE TELEMETRY GETTERS (for cl_showpos-style HUD)
# =============================================================================

func get_jump_fatigue_multiplier() -> float:
	if not config:
		return 1.0
	return config.jump_fatigue_vel_mult if (jump_fatigue_active and jump_fatigue_timer > 0.0) else 1.0


func get_jump_fatigue_ratio() -> float:
	if not config or config.jump_fatigue_recovery_time <= 0.0:
		return 0.0
	return clampf(jump_fatigue_timer / config.jump_fatigue_recovery_time, 0.0, 1.0)


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func get_ups() -> float:
	return get_horizontal_speed() * UPS_SCALE


func get_move_type_name() -> String:
	match move_type:
		MoveType.GROUND: return "GROUND (CROUCH)" if is_crouching else "GROUND"
		MoveType.SLIDE: return "SLIDE"
		MoveType.AIR: return "AIR"
		MoveType.WALL_CLIMB: return "WALL_CLIMB"
		MoveType.MANTLE: return "MANTLE"
		MoveType.ZIPLINE: return "ZIPLINE"
	return "UNKNOWN"
