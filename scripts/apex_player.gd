extends CharacterBody3D
class_name ApexPlayer

## Apex Legends (Modified Source / r5) Modular FPS Movement Controller
## Supports:
## - Strict Apex flat-ground slide friction, downhill slope acceleration, and Dead Slide penalty
## - Apex Jump Fatigue (Anti-MultiJump) height scaling, grounded recovery, and Fatigue Wall-Bounce
## - Calibrated Apex air acceleration, fatigued b-hop speed bleed, and 0.45s Lurch / Tap-Strafing
## - Controls: WASD + WheelUp forward, Space + WheelDown jump, C toggle crouch, Ctrl hold crouch
## - Modular config (ApexMovementConfig) + runtime modifiers & signals for future combat/abilities

signal jumped(fatigue_level: int, jump_multiplier: float)
signal landed(impact_speed: float)
signal slide_started(boosted: bool)
signal dead_slide_triggered
signal wall_bounced(is_fatigue_bounce: bool)

enum MoveState {
	IDLE,
	WALK,
	SPRINT,
	CROUCH,
	SLIDE,
	DEAD_SLIDE,
	AIR,
	WALL_BOUNCE,
	FATIGUE_BOUNCE,
}

const UPS_SCALE: float = 39.3701 # 1 meter ≈ 39.37 Source Engine Units

@export var config: ApexMovementConfig

## Runtime combat / ability modifiers (e.g. weapon holstered/drawn, ADS, stim)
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

# Procedural limb references for character visual
@onready var visual_body: Node3D = $CharacterVisual/BodyPivot
@onready var visual_head: MeshInstance3D = $CharacterVisual/BodyPivot/HeadMesh
@onready var visual_left_leg: Node3D = $CharacterVisual/BodyPivot/LeftLegPivot
@onready var visual_right_leg: Node3D = $CharacterVisual/BodyPivot/RightLegPivot
@onready var visual_left_arm: Node3D = $CharacterVisual/BodyPivot/LeftArmPivot
@onready var visual_right_arm: Node3D = $CharacterVisual/BodyPivot/RightArmPivot

# Core state
var state: MoveState = MoveState.IDLE
var auto_sprint: bool = true
var is_third_person: bool = false

var crouch_toggled: bool = false
var crouch_held: bool = false
var is_crouching: bool = false
var is_sliding: bool = false
var was_crouch_requested: bool = false
var was_on_floor: bool = false

var current_height: float = 1.8
var spawn_transform: Transform3D

# Timers & Buffers
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var slide_cooldown: float = 0.0
var dead_slide_feedback_timer: float = 0.0
var lurch_timer: float = 0.0
var wall_bounce_cooldown: float = 0.0
var wall_bounce_state_timer: float = 0.0
var last_wall_bounce_was_fatigue: bool = false

# Apex Jump Fatigue (Anti-MultiJump)
var jump_fatigue_level: int = 0
var jump_fatigue_timer: float = 0.0

# Scroll-wheel & input pulse tracking (for authentic b-hop + tap-strafe)
var scroll_forward_frames: int = 0
var scroll_forward_pulses: int = 0
var scroll_up_hud_timer: float = 0.0
var scroll_down_hud_timer: float = 0.0
var prev_air_input: Vector2 = Vector2.ZERO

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

		# Alternate Jump: Mouse Wheel Down (鼠标后滚轮跳)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			jump_buffer_timer = config.jump_buffer_time
			scroll_down_hud_timer = 0.14
			return

		# Alternate Forward: Mouse Wheel Up (鼠标前滚轮前进 - Tap-Strafe / Lurch)
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_forward_frames = 2
			scroll_forward_pulses += 1
			scroll_up_hud_timer = 0.14
			return

	# Mouse look
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * config.mouse_sensitivity)
		camera_pitch = clampf(camera_pitch - event.relative.y * config.mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
		head.rotation.x = camera_pitch
		return

	# Discrete action presses
	if event.is_action_pressed("jump"):
		jump_buffer_timer = config.jump_buffer_time

	if event.is_action_pressed("crouch_toggle"):
		crouch_toggled = not crouch_toggled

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


func reset_to_spawn() -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	is_sliding = false
	crouch_toggled = false
	was_crouch_requested = false
	slide_cooldown = 0.0
	dead_slide_feedback_timer = 0.0
	lurch_timer = 0.0
	wall_bounce_state_timer = 0.0
	reset_jump_fatigue()


func reset_jump_fatigue() -> void:
	jump_fatigue_level = 0
	jump_fatigue_timer = 0.0


func launch(launch_velocity: Vector3, bonus_lurch_window: float = 0.65) -> void:
	velocity = launch_velocity
	is_sliding = false
	crouch_toggled = false
	lurch_timer = bonus_lurch_window
	coyote_timer = 0.0
	reset_jump_fatigue()


func _physics_process(delta: float) -> void:
	_tick_timers(delta)

	var input_vec := _get_move_input()
	var wish_dir := (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	crouch_held = Input.is_action_pressed("crouch_hold")
	var wants_crouch := crouch_held or crouch_toggled
	var crouch_just_requested := wants_crouch and not was_crouch_requested
	var ceiling_blocked := _is_ceiling_blocked()

	var on_floor := is_on_floor()
	if on_floor and not was_on_floor:
		landed.emit(absf(velocity.y))
	if on_floor:
		coyote_timer = config.coyote_time
		# Apex Jump Fatigue recovers while grounded without jumping
		if jump_fatigue_timer > 0.0:
			jump_fatigue_timer = maxf(0.0, jump_fatigue_timer - delta)
			if jump_fatigue_timer <= 0.0:
				jump_fatigue_level = 0

	# Check jump / wall-bounce BEFORE ground friction so valid b-hops don't get stuck
	var jumped_this_frame := false
	if jump_buffer_timer > 0.0:
		if on_floor or coyote_timer > 0.0:
			_perform_jump(ceiling_blocked)
			jumped_this_frame = true
			on_floor = false
		elif wall_bounce_cooldown <= 0.0:
			var wall_normal := _detect_wall_normal()
			if wall_normal != Vector3.ZERO and _can_wall_bounce():
				_perform_wall_bounce(wall_normal)
				jumped_this_frame = true

	# Update crouch & Apex slide / dead-slide states
	_update_crouch_and_slide_state(on_floor, wants_crouch, crouch_just_requested, ceiling_blocked, wish_dir)
	was_crouch_requested = wants_crouch

	# Movement physics
	if on_floor and not jumped_this_frame:
		if is_sliding:
			_process_slide_movement(wish_dir, delta)
		else:
			_process_ground_movement(wish_dir, input_vec, delta)
		prev_air_input = Vector2.ZERO
	else:
		_process_air_movement(wish_dir, input_vec, delta)

	# Consume scroll-wheel forward pulse counters
	if scroll_forward_frames > 0:
		scroll_forward_frames -= 1
	scroll_forward_pulses = 0

	# Move character with Source-friendly floor snapping
	floor_snap_length = 0.0 if jumped_this_frame else 0.25
	move_and_slide()
	was_on_floor = is_on_floor()

	if global_position.y < -30.0:
		reset_to_spawn()

	_update_collider_and_camera(input_vec, delta)
	_update_move_state(on_floor)
	_update_character_visual(delta)


func _tick_timers(delta: float) -> void:
	if coyote_timer > 0.0:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	if slide_cooldown > 0.0:
		slide_cooldown = maxf(0.0, slide_cooldown - delta)
	if dead_slide_feedback_timer > 0.0:
		dead_slide_feedback_timer = maxf(0.0, dead_slide_feedback_timer - delta)
	if lurch_timer > 0.0:
		lurch_timer = maxf(0.0, lurch_timer - delta)
	if wall_bounce_cooldown > 0.0:
		wall_bounce_cooldown = maxf(0.0, wall_bounce_cooldown - delta)
	if wall_bounce_state_timer > 0.0:
		wall_bounce_state_timer = maxf(0.0, wall_bounce_state_timer - delta)
	if scroll_up_hud_timer > 0.0:
		scroll_up_hud_timer = maxf(0.0, scroll_up_hud_timer - delta)
	if scroll_down_hud_timer > 0.0:
		scroll_down_hud_timer = maxf(0.0, scroll_down_hud_timer - delta)


func _update_crouch_and_slide_state(
	on_floor: bool,
	wants_crouch: bool,
	crouch_just_requested: bool,
	ceiling_blocked: bool,
	wish_dir: Vector3
) -> void:
	var horiz_speed := get_horizontal_speed()
	var downhill_factor := _get_slope_downhill_factor()
	var on_downhill := downhill_factor > 0.08

	if on_floor:
		if wants_crouch:
			if not is_sliding:
				var just_landed_crouching := not was_on_floor
				var attempting_slide := crouch_just_requested or just_landed_crouching
				if attempting_slide:
					var fast_enough := horiz_speed >= config.slide_min_entry_speed * speed_multiplier
					if fast_enough and slide_cooldown <= 0.0:
						_start_slide(wish_dir, true)
					elif on_downhill and horiz_speed >= config.slide_exit_speed * 1.15:
						# Downhill slope lets you slide without flat boost even if on cooldown
						_start_slide(wish_dir, false)
					elif horiz_speed >= config.walk_speed * 0.95:
						# Dead Slide! Trying to slide on cooldown or below sprint threshold kills momentum
						dead_slide_feedback_timer = 0.55
						dead_slide_triggered.emit()
			else:
				if horiz_speed < config.slide_exit_speed and not on_downhill:
					is_sliding = false
			is_crouching = true
		else:
			if ceiling_blocked:
				is_crouching = true
				if is_sliding and horiz_speed < config.slide_exit_speed:
					is_sliding = false
			else:
				is_sliding = false
				is_crouching = false
	else:
		is_sliding = false
		is_crouching = wants_crouch or ceiling_blocked


func _get_move_input() -> Vector2:
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_backward")
	if scroll_forward_frames > 0 or scroll_forward_pulses > 0:
		y = -1.0
	return Vector2(x, y)


func _is_sprinting(input_vec: Vector2) -> bool:
	if is_crouching or is_sliding:
		return false
	if input_vec.y >= -0.1:
		return false
	var shift_held := Input.is_action_pressed("sprint")
	if auto_sprint:
		return not shift_held
	return shift_held


func _process_ground_movement(wish_dir: Vector3, input_vec: Vector2, delta: float) -> void:
	_apply_friction(config.ground_friction, delta)

	var target_speed := config.walk_speed
	if is_crouching:
		target_speed = config.crouch_speed
	elif _is_sprinting(input_vec):
		target_speed = config.sprint_speed
	target_speed *= speed_multiplier

	_accelerate(wish_dir, target_speed, config.ground_accel, delta)


func _start_slide(wish_dir: Vector3, grant_boost: bool) -> void:
	is_sliding = true
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var slide_dir := horiz_vel.normalized() if horiz_vel.length() > 0.1 else wish_dir
	if slide_dir == Vector3.ZERO:
		slide_dir = -global_transform.basis.z

	if grant_boost:
		var current_speed := horiz_vel.length()
		var max_boost := config.max_slide_boost_speed * speed_multiplier
		var boosted_speed := minf(current_speed + config.slide_boost_impulse, maxf(current_speed, max_boost))
		velocity.x = slide_dir.x * boosted_speed
		velocity.z = slide_dir.z * boosted_speed
		slide_cooldown = config.slide_cooldown_time

	slide_started.emit(grant_boost)


func _process_slide_movement(wish_dir: Vector3, delta: float) -> void:
	# Apex slide friction: high on flat ground (~0.85s decay), low when sliding downhill, harsh uphill
	var downhill_factor := _get_slope_downhill_factor()
	var effective_friction := config.slide_flat_friction
	if downhill_factor > 0.05:
		var downhill_t := clampf(downhill_factor / 0.34, 0.0, 1.0) # ~20 deg slope -> 1.0
		effective_friction = lerpf(config.slide_flat_friction, config.slide_downhill_friction, downhill_t)
	elif downhill_factor < -0.05:
		effective_friction = config.slide_flat_friction * config.slide_uphill_friction_mult

	_apply_friction(effective_friction, delta)

	# Extra flat-ground / uphill linear drag so flat slides don't skate like Titanfall 2
	if downhill_factor <= 0.05:
		var horiz_vel_drag := Vector3(velocity.x, 0.0, velocity.z)
		var spd := horiz_vel_drag.length()
		if spd > 0.01:
			var new_spd := maxf(spd - config.slide_flat_drag * delta, 0.0)
			velocity.x = horiz_vel_drag.x * (new_spd / spd)
			velocity.z = horiz_vel_drag.z * (new_spd / spd)

	# Slope gravity projection (downhill accelerates, uphill decelerates)
	var floor_normal := get_floor_normal()
	if floor_normal != Vector3.ZERO and floor_normal.y < 0.995:
		var slope_gravity := Vector3(0.0, -config.slide_slope_accel, 0.0)
		var slope_dir := slope_gravity - floor_normal * slope_gravity.dot(floor_normal)
		velocity.x += slope_dir.x * delta
		velocity.z += slope_dir.z * delta

	# Lateral-only steering while sliding (cannot gain forward speed on flat ground by holding W)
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
				# Preserve speed magnitude during lateral steering
				var steered := Vector3(velocity.x, 0.0, velocity.z)
				if steered.length() > speed:
					steered = steered.normalized() * speed
					velocity.x = steered.x
					velocity.z = steered.z

	# Clamp maximum downhill slide speed
	var final_horiz := Vector3(velocity.x, 0.0, velocity.z)
	if final_horiz.length() > config.max_slide_slope_speed:
		final_horiz = final_horiz.normalized() * config.max_slide_slope_speed
		velocity.x = final_horiz.x
		velocity.z = final_horiz.z


func _process_air_movement(wish_dir: Vector3, input_vec: Vector2, delta: float) -> void:
	velocity.y -= config.gravity * delta

	# Apex Lurch / Tap-Strafing within the post-jump lurch window
	if lurch_timer > 0.0 and wish_dir != Vector3.ZERO:
		var lurch_decay := clampf(lurch_timer / maxf(config.lurch_window, 0.01), 0.0, 1.0)
		if scroll_forward_pulses > 0:
			for _i in range(scroll_forward_pulses):
				_apply_lurch(wish_dir, config.lurch_scroll_strength * lurch_decay)
		elif _has_new_air_direction(input_vec):
			_apply_lurch(wish_dir, config.lurch_key_strength * lurch_decay)

	prev_air_input = input_vec

	# Calibrated Apex air strafing (weaker than TF|2 so Lurch drives sharp redirects)
	_air_accelerate(wish_dir, config.sprint_speed * speed_multiplier, config.air_accel, delta)


func _has_new_air_direction(input_vec: Vector2) -> bool:
	var new_x := absf(input_vec.x) > 0.5 and signf(input_vec.x) != signf(prev_air_input.x)
	var new_y := absf(input_vec.y) > 0.5 and signf(input_vec.y) != signf(prev_air_input.y)
	return new_x or new_y


func _apply_lurch(wish_dir: Vector3, strength: float) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz_vel.length()
	if speed < 0.5:
		velocity.x += wish_dir.x * 1.4
		velocity.z += wish_dir.z * 1.4
		return

	var current_dir := horiz_vel / speed
	var new_dir := current_dir.lerp(wish_dir, clampf(strength, 0.0, 0.65)).normalized()
	var new_speed := speed * config.lurch_speed_retention
	velocity.x = new_dir.x * new_speed
	velocity.z = new_dir.z * new_speed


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


func _perform_jump(ceiling_blocked: bool) -> void:
	var mult_idx := mini(jump_fatigue_level, config.jump_fatigue_vel_multipliers.size() - 1)
	var fatigue_vel_mult := config.jump_fatigue_vel_multipliers[mult_idx] if mult_idx >= 0 else 1.0

	# Slight horizontal speed bleed on fatigued b-hops (prevents infinite flat TF|2 b-hopping)
	if jump_fatigue_level > 0 and not is_sliding:
		velocity.x *= config.fatigued_bhop_speed_retention
		velocity.z *= config.fatigued_bhop_speed_retention

	velocity.y = config.jump_velocity * fatigue_vel_mult * jump_multiplier
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	lurch_timer = config.lurch_window
	is_sliding = false

	var used_fatigue_level := jump_fatigue_level
	# Advance jump fatigue for consecutive jumps within recovery window
	var max_fatigue := maxi(config.jump_fatigue_vel_multipliers.size() - 1, 1)
	jump_fatigue_level = mini(jump_fatigue_level + 1, max_fatigue)
	jump_fatigue_timer = config.jump_fatigue_recovery_time

	if crouch_toggled and not crouch_held and not ceiling_blocked:
		crouch_toggled = false

	jumped.emit(used_fatigue_level, fatigue_vel_mult)


func _can_wall_bounce() -> bool:
	# Fatigue Wall-Bounce works even from 0 horizontal speed!
	if is_jump_fatigued():
		return true
	# Standard wall-bounce requires momentum (e.g. from sprint/slide-jump)
	return get_horizontal_speed() >= config.wall_bounce_min_speed


func _detect_wall_normal() -> Vector3:
	if is_on_wall():
		var n := get_wall_normal()
		if absf(n.y) < 0.35:
			return Vector3(n.x, 0.0, n.z).normalized()

	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, current_height * 0.5, 0.0)
	var dirs := [
		-global_transform.basis.z,
		global_transform.basis.z,
		global_transform.basis.x,
		-global_transform.basis.x,
	]
	for dir in dirs:
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * config.wall_detect_distance)
		query.exclude = [get_rid()]
		var result := space_state.intersect_ray(query)
		if result and absf(result.normal.y) < 0.35:
			return Vector3(result.normal.x, 0.0, result.normal.z).normalized()
	return Vector3.ZERO


func _perform_wall_bounce(wall_normal: Vector3) -> void:
	var is_fatigue := is_jump_fatigued()
	last_wall_bounce_was_fatigue = is_fatigue

	jump_buffer_timer = 0.0
	wall_bounce_cooldown = config.wall_bounce_cooldown_time
	wall_bounce_state_timer = 0.38
	lurch_timer = config.lurch_window
	# Wall-bouncing in Apex refreshes/preserves slide flow
	slide_cooldown = 0.0

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var into_wall := horiz_vel.dot(wall_normal)
	if into_wall < 0.0:
		horiz_vel -= wall_normal * into_wall

	var push := config.fatigue_bounce_push if is_fatigue else config.wall_bounce_push
	var up := config.fatigue_bounce_up if is_fatigue else config.wall_bounce_up

	horiz_vel += wall_normal * push
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	velocity.y = up * jump_multiplier

	wall_bounced.emit(is_fatigue)


func _is_ceiling_blocked() -> bool:
	if not ceiling_check:
		return false
	ceiling_check.force_shapecast_update()
	return ceiling_check.is_colliding()


func _get_slope_downhill_factor() -> float:
	## Positive when moving downhill, negative when moving uphill, 0 on flat ground
	var n := get_floor_normal()
	if n == Vector3.ZERO or n.y >= 0.995:
		return 0.0
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.length() < 0.2:
		return 0.0
	var vel_dir := horiz_vel.normalized()
	return vel_dir.dot(Vector3(n.x, 0.0, n.z))


func _update_collider_and_camera(input_vec: Vector2, delta: float) -> void:
	var target_height := config.crouch_height if is_crouching else config.stand_height
	current_height = lerpf(current_height, target_height, clampf(config.crouch_lerp_speed * delta, 0.0, 1.0))

	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		capsule.height = current_height
	collision_shape.position.y = current_height * 0.5

	var target_eye := config.stand_eye_height
	if is_sliding:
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
	if is_sliding:
		var side_sign := -1.0 if input_vec.x >= 0.0 else 1.0
		target_tilt = deg_to_rad(config.slide_camera_tilt_deg * side_sign)
	else:
		target_tilt = deg_to_rad(-input_vec.x * config.strafe_camera_tilt_deg)
	current_tilt = lerpf(current_tilt, target_tilt, clampf(10.0 * delta, 0.0, 1.0))
	fp_camera.rotation.z = current_tilt


func _update_move_state(on_floor: bool) -> void:
	if wall_bounce_state_timer > 0.0:
		state = MoveState.FATIGUE_BOUNCE if last_wall_bounce_was_fatigue else MoveState.WALL_BOUNCE
	elif dead_slide_feedback_timer > 0.0 and on_floor and is_crouching and not is_sliding:
		state = MoveState.DEAD_SLIDE
	elif not on_floor:
		state = MoveState.AIR
	elif is_sliding:
		state = MoveState.SLIDE
	elif is_crouching:
		state = MoveState.CROUCH
	else:
		var speed := get_horizontal_speed()
		if speed < 0.25:
			state = MoveState.IDLE
		elif speed > config.walk_speed * speed_multiplier + 1.0:
			state = MoveState.SPRINT
		else:
			state = MoveState.WALK


func _update_character_visual(delta: float) -> void:
	if not visual_body:
		return
	var speed := get_horizontal_speed()

	if is_sliding:
		visual_body.position.y = lerpf(visual_body.position.y, -0.45, 14.0 * delta)
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(42.0), 14.0 * delta)
		visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(-65.0), 14.0 * delta)
		visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(25.0), 14.0 * delta)
		visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-30.0), 14.0 * delta)
		visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(20.0), 14.0 * delta)
	elif not is_on_floor():
		var tuck := 0.35 if is_crouching else 0.12
		visual_body.position.y = lerpf(visual_body.position.y, -tuck, 12.0 * delta)
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-8.0), 10.0 * delta)
		visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(-35.0 if is_crouching else -18.0), 12.0 * delta)
		visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(20.0 if is_crouching else 12.0), 12.0 * delta)
		visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
		visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
	elif is_crouching:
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


func is_jump_fatigued() -> bool:
	return jump_fatigue_level > 0 and jump_fatigue_timer > 0.0


func get_jump_fatigue_ratio() -> float:
	if not config or config.jump_fatigue_recovery_time <= 0.0:
		return 0.0
	return clampf(jump_fatigue_timer / config.jump_fatigue_recovery_time, 0.0, 1.0)


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func get_ups() -> float:
	return get_horizontal_speed() * UPS_SCALE


func get_state_name() -> String:
	match state:
		MoveState.IDLE: return "IDLE"
		MoveState.WALK: return "WALK"
		MoveState.SPRINT: return "SPRINT"
		MoveState.CROUCH: return "CROUCH"
		MoveState.SLIDE: return "SLIDE"
		MoveState.DEAD_SLIDE: return "DEAD SLIDE!"
		MoveState.AIR: return "AIR"
		MoveState.WALL_BOUNCE: return "WALL BOUNCE"
		MoveState.FATIGUE_BOUNCE: return "FATIGUE BOUNCE"
	return "UNKNOWN"
