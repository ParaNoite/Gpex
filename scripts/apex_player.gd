extends CharacterBody3D
class_name ApexPlayer

## Apex Legends / Modified Source Engine Movement Controller
## Supports: Source ground/air strafing, b-hopping, Apex sliding & slope physics,
## Lurch & scroll-wheel Tap-Strafing, Wall-Bouncing, C toggle crouch, Ctrl hold crouch,
## Space / WheelDown jump, W / WheelUp forward.

enum MoveState {
	IDLE,
	WALK,
	SPRINT,
	CROUCH,
	SLIDE,
	AIR,
	WALL_BOUNCE,
}

const UPS_SCALE: float = 39.3701 # 1 meter ≈ 39.37 Source Engine Units

@export_group("Camera & Mouse")
@export var mouse_sensitivity: float = 0.0022
@export var base_fov: float = 95.0
@export var max_fov: float = 110.0
@export var fov_speed_threshold: float = 7.6
@export var slide_camera_tilt_deg: float = 4.5
@export var strafe_camera_tilt_deg: float = 1.5

@export_group("Source Ground Movement")
@export var walk_speed: float = 4.4           # ~173 UPS
@export var sprint_speed: float = 7.6         # ~299 UPS (Apex holstered sprint)
@export var crouch_speed: float = 2.8         # ~110 UPS
@export var ground_accel: float = 12.0
@export var ground_friction: float = 6.5
@export var stop_speed: float = 2.5

@export_group("Source Air & Jump")
@export var gravity: float = 20.5             # Crisp Apex gravity (~750-800 ups/s^2)
@export var jump_velocity: float = 7.2        # ~1.26m apex height
@export var air_accel: float = 28.0
@export var air_speed_cap: float = 0.95       # Classic Source air-strafe cap (~37 UPS)
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.12

@export_group("Apex Slide")
@export var slide_min_entry_speed: float = 5.2   # ~205 UPS required to enter slide
@export var slide_exit_speed: float = 2.6        # ~102 UPS exits slide into crouch
@export var slide_boost_impulse: float = 3.2     # Initial forward slide burst
@export var max_slide_boost_speed: float = 11.4  # ~450 UPS flat-ground slide cap
@export var max_slide_slope_speed: float = 17.5  # ~690 UPS downhill slide cap
@export var slide_friction: float = 0.85
@export var slide_steer_accel: float = 4.5
@export var slide_slope_accel: float = 24.0
@export var slide_boost_cooldown_time: float = 1.4

@export_group("Apex Lurch & Tap-Strafe")
@export var lurch_window: float = 0.45           # Post-jump lurch window (seconds)
@export var lurch_scroll_strength: float = 0.24  # Velocity redirect per scroll-up pulse
@export var lurch_key_strength: float = 0.28     # Velocity redirect on fresh air WASD tap
@export var lurch_speed_retention: float = 0.985 # Slight speed tax per lurch tick

@export_group("Wall Bounce")
@export var wall_bounce_push: float = 6.8
@export var wall_bounce_up: float = 7.5
@export var wall_bounce_cooldown_time: float = 0.25
@export var wall_detect_distance: float = 0.72

@export_group("Collider & Posture")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_eye_height: float = 1.62
@export var crouch_eye_height: float = 0.88
@export var slide_eye_height: float = 0.68
@export var crouch_lerp_speed: float = 14.0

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

# State variables
var state: MoveState = MoveState.IDLE
var auto_sprint: bool = true
var is_third_person: bool = false

var crouch_toggled: bool = false
var crouch_held: bool = false
var is_crouching: bool = false
var is_sliding: bool = false

var current_height: float = 1.8
var spawn_transform: Transform3D

# Timers & Buffers
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var slide_boost_cooldown: float = 0.0
var lurch_timer: float = 0.0
var wall_bounce_cooldown: float = 0.0
var wall_bounce_state_timer: float = 0.0

# Scroll-wheel & input pulse tracking (for authentic b-hop + tap-strafe)
var scroll_forward_frames: int = 0
var scroll_forward_pulses: int = 0
var scroll_up_hud_timer: float = 0.0
var scroll_down_hud_timer: float = 0.0
var prev_air_input: Vector2 = Vector2.ZERO

# Camera smoothing
var camera_pitch: float = 0.0
var current_tilt: float = 0.0
var run_anim_time: float = 0.0


func _ready() -> void:
	_ensure_input_actions()
	spawn_transform = global_transform
	current_height = stand_height
	_apply_camera_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _ensure_input_actions() -> void:
	# Safeguard: ensure all required actions & alternate scroll bindings exist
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
	# Mouse capture toggle with ESC / click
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
			jump_buffer_timer = jump_buffer_time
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
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
		head.rotation.x = camera_pitch
		return

	# Discrete action presses
	if event.is_action_pressed("jump"):
		jump_buffer_timer = jump_buffer_time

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
	# Hide head mesh in 1st-person so it doesn't block view; show full body in 3rd-person
	if character_visual:
		character_visual.visible = is_third_person


func reset_to_spawn() -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	is_sliding = false
	crouch_toggled = false
	slide_boost_cooldown = 0.0
	lurch_timer = 0.0


func launch(launch_velocity: Vector3, bonus_lurch_window: float = 0.65) -> void:
	velocity = launch_velocity
	is_sliding = false
	crouch_toggled = false
	lurch_timer = bonus_lurch_window
	coyote_timer = 0.0


func _physics_process(delta: float) -> void:
	# Update timers
	if coyote_timer > 0.0:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	if slide_boost_cooldown > 0.0:
		slide_boost_cooldown = maxf(0.0, slide_boost_cooldown - delta)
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

	# Read movement inputs (WASD + Mouse Wheel Up pulse)
	var input_vec := _get_move_input()
	var wish_dir := (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	crouch_held = Input.is_action_pressed("crouch_hold")
	var wants_crouch := crouch_held or crouch_toggled
	var ceiling_blocked := _is_ceiling_blocked()

	# Floor / coyote tracking
	var on_floor := is_on_floor()
	if on_floor:
		coyote_timer = coyote_time

	# Check jump / wall-bounce BEFORE ground friction so b-hopping preserves 100% speed!
	var jumped_this_frame := false
	if jump_buffer_timer > 0.0:
		if on_floor or coyote_timer > 0.0:
			_perform_jump(ceiling_blocked)
			jumped_this_frame = true
			on_floor = false
		elif wall_bounce_cooldown <= 0.0:
			var wall_normal := _detect_wall_normal()
			if wall_normal != Vector3.ZERO:
				_perform_wall_bounce(wall_normal)
				jumped_this_frame = true

	# Update crouch & slide states
	var horiz_speed := get_horizontal_speed()
	if on_floor:
		if wants_crouch:
			if not is_sliding and horiz_speed >= slide_min_entry_speed:
				_start_slide(wish_dir)
			elif is_sliding:
				if horiz_speed < slide_exit_speed and not _is_on_downhill_slope():
					is_sliding = false
			is_crouching = true
		else:
			if ceiling_blocked:
				is_crouching = true
				if is_sliding and horiz_speed < slide_exit_speed:
					is_sliding = false
			else:
				is_sliding = false
				is_crouching = false
	else:
		# Airborne: exit slide state, allow air-crouch
		is_sliding = false
		is_crouching = wants_crouch or ceiling_blocked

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

	# Respawn automatically if fallen far below the map
	if global_position.y < -30.0:
		reset_to_spawn()

	# Update collider height, camera effects, state badge, and character visual
	_update_collider_and_camera(input_vec, delta)
	_update_move_state(on_floor)
	_update_character_visual(delta)


func _get_move_input() -> Vector2:
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_forward", "move_backward")
	# Inject forward pulse from Mouse Wheel Up (鼠标前滚轮前进)
	if scroll_forward_frames > 0 or scroll_forward_pulses > 0:
		y = -1.0
	return Vector2(x, y)


func _is_sprinting(input_vec: Vector2) -> bool:
	# Can only sprint when moving forward (or forward-diagonal) and not crouching
	if is_crouching or is_sliding:
		return false
	if input_vec.y >= -0.1:
		return false
	var shift_held := Input.is_action_pressed("sprint")
	if auto_sprint:
		# When auto-sprint is ON, holding Shift acts as Walk!
		return not shift_held
	return shift_held


func _process_ground_movement(wish_dir: Vector3, input_vec: Vector2, delta: float) -> void:
	_apply_friction(ground_friction, delta)

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed
	elif _is_sprinting(input_vec):
		target_speed = sprint_speed

	_accelerate(wish_dir, target_speed, ground_accel, delta)


func _start_slide(wish_dir: Vector3) -> void:
	is_sliding = true
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var slide_dir := horiz_vel.normalized() if horiz_vel.length() > 0.1 else wish_dir
	if slide_dir == Vector3.ZERO:
		slide_dir = -global_transform.basis.z

	# Apply Apex slide boost if off cooldown (prevents infinite dead-slide spam)
	if slide_boost_cooldown <= 0.0:
		var current_speed := horiz_vel.length()
		var boosted_speed := minf(current_speed + slide_boost_impulse, maxf(current_speed, max_slide_boost_speed))
		velocity.x = slide_dir.x * boosted_speed
		velocity.z = slide_dir.z * boosted_speed
		slide_boost_cooldown = slide_boost_cooldown_time


func _process_slide_movement(wish_dir: Vector3, delta: float) -> void:
	# Low slide friction
	_apply_friction(slide_friction, delta)

	# Slope acceleration (sliding downhill speeds you up!)
	var floor_normal := get_floor_normal()
	if floor_normal != Vector3.ZERO and floor_normal.y < 0.995:
		var slope_gravity := Vector3(0.0, -slide_slope_accel, 0.0)
		# Project gravity vector onto the slope plane
		var slope_dir := slope_gravity - floor_normal * slope_gravity.dot(floor_normal)
		velocity.x += slope_dir.x * delta
		velocity.z += slope_dir.z * delta

	# Gentle directional steering while sliding
	if wish_dir != Vector3.ZERO:
		_accelerate(wish_dir, crouch_speed, slide_steer_accel, delta)

	# Clamp maximum downhill slide speed
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.length() > max_slide_slope_speed:
		horiz_vel = horiz_vel.normalized() * max_slide_slope_speed
		velocity.x = horiz_vel.x
		velocity.z = horiz_vel.z


func _process_air_movement(wish_dir: Vector3, input_vec: Vector2, delta: float) -> void:
	# Gravity
	velocity.y -= gravity * delta

	# Apex Lurch / Tap-Strafing within the post-jump lurch window!
	if lurch_timer > 0.0 and wish_dir != Vector3.ZERO:
		var lurch_decay := clampf(lurch_timer / lurch_window, 0.0, 1.0)
		# Scroll-wheel up ticks trigger repeated lurch impulses (Tap-Strafing!)
		if scroll_forward_pulses > 0:
			for _i in range(scroll_forward_pulses):
				_apply_lurch(wish_dir, lurch_scroll_strength * lurch_decay)
		# Fresh directional key press in air also triggers a single lurch
		elif _has_new_air_direction(input_vec):
			_apply_lurch(wish_dir, lurch_key_strength * lurch_decay)

	prev_air_input = input_vec

	# Classic Source Engine air strafing
	_air_accelerate(wish_dir, sprint_speed, air_accel, delta)


func _has_new_air_direction(input_vec: Vector2) -> bool:
	var new_x := absf(input_vec.x) > 0.5 and signf(input_vec.x) != signf(prev_air_input.x)
	var new_y := absf(input_vec.y) > 0.5 and signf(input_vec.y) != signf(prev_air_input.y)
	return new_x or new_y


func _apply_lurch(wish_dir: Vector3, strength: float) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz_vel.length()
	if speed < 0.5:
		velocity.x += wish_dir.x * 1.5
		velocity.z += wish_dir.z * 1.5
		return

	# Blend horizontal direction toward wish_dir while preserving momentum (Apex lurch!)
	var current_dir := horiz_vel / speed
	var new_dir := current_dir.lerp(wish_dir, clampf(strength, 0.0, 0.65)).normalized()
	var new_speed := speed * lurch_speed_retention
	velocity.x = new_dir.x * new_speed
	velocity.z = new_dir.z * new_speed


func _apply_friction(friction_value: float, delta: float) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz_vel.length()
	if speed < 0.001:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var control := maxf(speed, stop_speed)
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
	var capped_speed := minf(wish_speed, air_speed_cap)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var current_speed := horiz_vel.dot(wish_dir)
	var add_speed := capped_speed - current_speed
	if add_speed <= 0.0:
		return
	var accel_speed := minf(accel * delta * wish_speed, add_speed)
	velocity.x += accel_speed * wish_dir.x
	velocity.z += accel_speed * wish_dir.z


func _perform_jump(ceiling_blocked: bool) -> void:
	velocity.y = jump_velocity
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	lurch_timer = lurch_window
	is_sliding = false
	# Like Apex: jumping out of toggle-crouch stands you up unless ceiling blocked or Ctrl held
	if crouch_toggled and not crouch_held and not ceiling_blocked:
		crouch_toggled = false


func _detect_wall_normal() -> Vector3:
	if is_on_wall():
		var n := get_wall_normal()
		if absf(n.y) < 0.35:
			return Vector3(n.x, 0.0, n.z).normalized()

	# Fallback horizontal raycasts around torso for forgiving Apex wall-bounces
	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, current_height * 0.5, 0.0)
	var dirs := [
		-global_transform.basis.z,
		global_transform.basis.z,
		global_transform.basis.x,
		-global_transform.basis.x,
	]
	for dir in dirs:
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * wall_detect_distance)
		query.exclude = [get_rid()]
		var result := space_state.intersect_ray(query)
		if result and absf(result.normal.y) < 0.35:
			return Vector3(result.normal.x, 0.0, result.normal.z).normalized()
	return Vector3.ZERO


func _perform_wall_bounce(wall_normal: Vector3) -> void:
	jump_buffer_timer = 0.0
	wall_bounce_cooldown = wall_bounce_cooldown_time
	wall_bounce_state_timer = 0.35
	lurch_timer = lurch_window

	# Keep tangential velocity along the wall and kick off along wall normal
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var into_wall := horiz_vel.dot(wall_normal)
	if into_wall < 0.0:
		horiz_vel -= wall_normal * into_wall

	horiz_vel += wall_normal * wall_bounce_push
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z
	velocity.y = wall_bounce_up


func _is_ceiling_blocked() -> bool:
	if not ceiling_check:
		return false
	ceiling_check.force_shapecast_update()
	return ceiling_check.is_colliding()


func _is_on_downhill_slope() -> bool:
	var n := get_floor_normal()
	if n == Vector3.ZERO or n.y >= 0.99:
		return false
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.length() < 0.2:
		return true
	return horiz_vel.dot(Vector3(n.x, 0.0, n.z)) > 0.05


func _update_collider_and_camera(input_vec: Vector2, delta: float) -> void:
	# Smoothly adjust capsule collider height
	var target_height := crouch_height if is_crouching else stand_height
	current_height = lerpf(current_height, target_height, clampf(crouch_lerp_speed * delta, 0.0, 1.0))

	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		capsule.height = current_height
	collision_shape.position.y = current_height * 0.5

	# Smoothly adjust head/eye height
	var target_eye := stand_eye_height
	if is_sliding:
		target_eye = slide_eye_height
	elif is_crouching:
		target_eye = crouch_eye_height
	head.position.y = lerpf(head.position.y, target_eye, clampf(crouch_lerp_speed * delta, 0.0, 1.0))

	# Dynamic FOV based on speed (Apex speed feel)
	var speed := get_horizontal_speed()
	var fov_t := clampf((speed - fov_speed_threshold) / 8.0, 0.0, 1.0)
	var target_fov := lerpf(base_fov, max_fov, fov_t)
	fp_camera.fov = lerpf(fp_camera.fov, target_fov, clampf(10.0 * delta, 0.0, 1.0))
	tp_camera.fov = lerpf(tp_camera.fov, target_fov - 5.0, clampf(10.0 * delta, 0.0, 1.0))

	# Subtle camera roll tilt on slide & strafe
	var target_tilt := 0.0
	if is_sliding:
		var side_sign := -1.0 if input_vec.x >= 0.0 else 1.0
		target_tilt = deg_to_rad(slide_camera_tilt_deg * side_sign)
	else:
		target_tilt = deg_to_rad(-input_vec.x * strafe_camera_tilt_deg)
	current_tilt = lerpf(current_tilt, target_tilt, clampf(10.0 * delta, 0.0, 1.0))
	fp_camera.rotation.z = current_tilt


func _update_move_state(on_floor: bool) -> void:
	if wall_bounce_state_timer > 0.0:
		state = MoveState.WALL_BOUNCE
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
		elif speed > walk_speed + 1.0:
			state = MoveState.SPRINT
		else:
			state = MoveState.WALK


func _update_character_visual(delta: float) -> void:
	if not visual_body:
		return
	var speed := get_horizontal_speed()

	if is_sliding:
		# Classic Apex slide pose: torso leaned back, right leg extended forward, left leg tucked
		visual_body.position.y = lerpf(visual_body.position.y, -0.45, 14.0 * delta)
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(42.0), 14.0 * delta)
		visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(-65.0), 14.0 * delta)
		visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(25.0), 14.0 * delta)
		visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-30.0), 14.0 * delta)
		visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(20.0), 14.0 * delta)
	elif not is_on_floor():
		# Air / Jump tuck pose
		var tuck := 0.35 if is_crouching else 0.12
		visual_body.position.y = lerpf(visual_body.position.y, -tuck, 12.0 * delta)
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-8.0), 10.0 * delta)
		visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, deg_to_rad(-35.0 if is_crouching else -18.0), 12.0 * delta)
		visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, deg_to_rad(20.0 if is_crouching else 12.0), 12.0 * delta)
		visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
		visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, deg_to_rad(-25.0), 10.0 * delta)
	elif is_crouching:
		# Crouch walk / idle pose
		visual_body.position.y = lerpf(visual_body.position.y, -0.35, 14.0 * delta)
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(-16.0), 12.0 * delta)
		run_anim_time += delta * speed * 2.4
		var swing := sin(run_anim_time) * clampf(speed / crouch_speed, 0.0, 1.0) * 0.45
		visual_left_leg.rotation.x = lerpf(visual_left_leg.rotation.x, swing - 0.35, 14.0 * delta)
		visual_right_leg.rotation.x = lerpf(visual_right_leg.rotation.x, -swing - 0.35, 14.0 * delta)
		visual_left_arm.rotation.x = lerpf(visual_left_arm.rotation.x, -swing * 0.6, 14.0 * delta)
		visual_right_arm.rotation.x = lerpf(visual_right_arm.rotation.x, swing * 0.6, 14.0 * delta)
	else:
		# Standing / Running / Sprinting
		visual_body.position.y = lerpf(visual_body.position.y, 0.0, 14.0 * delta)
		var lean := clampf(speed / sprint_speed, 0.0, 1.0) * -10.0
		visual_body.rotation.x = lerpf(visual_body.rotation.x, deg_to_rad(lean), 12.0 * delta)
		if speed > 0.25:
			run_anim_time += delta * speed * 1.85
			var amp := clampf(speed / sprint_speed, 0.2, 1.0) * 0.75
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
		MoveState.AIR: return "AIR"
		MoveState.WALL_BOUNCE: return "WALL BOUNCE"
	return "UNKNOWN"
