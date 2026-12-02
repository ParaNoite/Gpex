extends CanvasLayer
class_name ApexMovementHUD

## Real-time Apex / Source Movement Telemetry HUD
## Displays: UPS & m/s speed, movement state (including Dead Slide & Fatigue Bounce),
## Lurch window, Slide CD, Jump Fatigue level/recovery, live key-press overlay, and controls guide.

@export var player_path: NodePath

var player: ApexPlayer

var speed_label: Label
var speed_sub_label: Label
var state_label: Label
var speed_bar: ProgressBar
var lurch_bar: ProgressBar
var slide_cd_bar: ProgressBar
var fatigue_bar: ProgressBar
var fatigue_lbl: Label
var status_label: Label
var help_panel: PanelContainer

var key_boxes: Dictionary = {}

const COLOR_ACTIVE := Color(0.18, 0.88, 0.56, 0.95)
const COLOR_SCROLL := Color(1.0, 0.68, 0.16, 0.95)
const COLOR_IDLE := Color(0.12, 0.14, 0.18, 0.78)
const COLOR_BORDER := Color(0.35, 0.40, 0.48, 0.85)


func _ready() -> void:
	if player_path != NodePath():
		player = get_node_or_null(player_path) as ApexPlayer
	if not player:
		player = get_parent() as ApexPlayer
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help") and help_panel:
		help_panel.visible = not help_panel.visible


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Center Crosshair
	var crosshair := ColorRect.new()
	crosshair.color = Color(1.0, 1.0, 1.0, 0.85)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2
	crosshair.offset_top = -2
	crosshair.offset_right = 2
	crosshair.offset_bottom = 2
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	# 2. Bottom-Center Speedometer & Telemetry Panel
	var speed_panel := _make_panel()
	speed_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_panel.offset_left = -195
	speed_panel.offset_right = 195
	speed_panel.offset_top = -165
	speed_panel.offset_bottom = -20
	root.add_child(speed_panel)

	var speed_vbox := VBoxContainer.new()
	speed_vbox.add_theme_constant_override("separation", 4)
	speed_panel.add_child(speed_vbox)

	state_label = Label.new()
	state_label.text = "IDLE"
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.add_theme_font_size_override("font_size", 16)
	state_label.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	speed_vbox.add_child(state_label)

	speed_label = Label.new()
	speed_label.text = "0 UPS"
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.add_theme_font_size_override("font_size", 32)
	speed_vbox.add_child(speed_label)

	speed_sub_label = Label.new()
	speed_sub_label.text = "0.00 m/s"
	speed_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_sub_label.add_theme_font_size_override("font_size", 13)
	speed_sub_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	speed_vbox.add_child(speed_sub_label)

	speed_bar = ProgressBar.new()
	speed_bar.min_value = 0.0
	speed_bar.max_value = 600.0
	speed_bar.show_percentage = false
	speed_bar.custom_minimum_size = Vector2(0, 8)
	speed_vbox.add_child(speed_bar)

	# Lurch window, Slide CD, and Jump Fatigue bars
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 8)
	speed_vbox.add_child(bars_row)

	var lurch_col := VBoxContainer.new()
	lurch_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lurch_lbl := Label.new()
	lurch_lbl.text = "LURCH 窗口"
	lurch_lbl.add_theme_font_size_override("font_size", 11)
	lurch_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.3))
	lurch_bar = ProgressBar.new()
	lurch_bar.min_value = 0.0
	lurch_bar.max_value = 1.0
	lurch_bar.show_percentage = false
	lurch_bar.custom_minimum_size = Vector2(0, 6)
	lurch_col.add_child(lurch_lbl)
	lurch_col.add_child(lurch_bar)
	bars_row.add_child(lurch_col)

	var slide_col := VBoxContainer.new()
	slide_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slide_lbl := Label.new()
	slide_lbl.text = "滑铲冷却就绪"
	slide_lbl.add_theme_font_size_override("font_size", 11)
	slide_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	slide_cd_bar = ProgressBar.new()
	slide_cd_bar.min_value = 0.0
	slide_cd_bar.max_value = 1.0
	slide_cd_bar.show_percentage = false
	slide_cd_bar.custom_minimum_size = Vector2(0, 6)
	slide_col.add_child(slide_lbl)
	slide_col.add_child(slide_cd_bar)
	bars_row.add_child(slide_col)

	var fatigue_col := VBoxContainer.new()
	fatigue_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fatigue_lbl = Label.new()
	fatigue_lbl.text = "跳跃疲劳 Lv.0"
	fatigue_lbl.add_theme_font_size_override("font_size", 11)
	fatigue_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
	fatigue_bar = ProgressBar.new()
	fatigue_bar.min_value = 0.0
	fatigue_bar.max_value = 1.0
	fatigue_bar.show_percentage = false
	fatigue_bar.custom_minimum_size = Vector2(0, 6)
	fatigue_col.add_child(fatigue_lbl)
	fatigue_col.add_child(fatigue_bar)
	bars_row.add_child(fatigue_col)

	# 3. Bottom-Right Input Visualizer (for observing Tap-Strafe / B-hop inputs)
	var keys_panel := _make_panel()
	keys_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	keys_panel.offset_left = -280
	keys_panel.offset_right = -20
	keys_panel.offset_top = -180
	keys_panel.offset_bottom = -20
	root.add_child(keys_panel)

	var keys_vbox := VBoxContainer.new()
	keys_vbox.add_theme_constant_override("separation", 6)
	keys_panel.add_child(keys_vbox)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 6)
	row1.add_child(_make_key_box("mwu", "MWU 前滚轮", 90))
	row1.add_child(_make_key_box("w", "W", 46))
	row1.add_child(_make_key_box("mwd", "MWD 后滚轮", 90))
	keys_vbox.add_child(row1)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 6)
	row2.add_child(_make_key_box("a", "A", 46))
	row2.add_child(_make_key_box("s", "S", 46))
	row2.add_child(_make_key_box("d", "D", 46))
	row2.add_child(_make_key_box("c", "C 切蹲", 76))
	keys_vbox.add_child(row2)

	var row3 := HBoxContainer.new()
	row3.alignment = BoxContainer.ALIGNMENT_CENTER
	row3.add_theme_constant_override("separation", 6)
	row3.add_child(_make_key_box("ctrl", "CTRL 蹲", 76))
	row3.add_child(_make_key_box("space", "SPACE 跳", 148))
	keys_vbox.add_child(row3)

	# 4. Top-Left Controls Guide & Status
	help_panel = _make_panel()
	help_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	help_panel.offset_left = 18
	help_panel.offset_top = 18
	help_panel.offset_right = 375
	help_panel.offset_bottom = 282
	root.add_child(help_panel)

	var help_vbox := VBoxContainer.new()
	help_vbox.add_theme_constant_override("separation", 4)
	help_panel.add_child(help_vbox)

	var title := Label.new()
	title.text = "Gpex — Apex 类起源引擎身法测试场"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	help_vbox.add_child(title)

	var controls_text := Label.new()
	controls_text.text = (
		"WASD: 移动  |  鼠标前滚轮: 前进 (Tap-Strafe)\n" +
		"Space / 鼠标后滚轮: 跳跃 (连跳 / 蹬墙跳)\n" +
		"C: 切换蹲/滑铲  |  Ctrl: 长按蹲/滑铲\n" +
		"Shift: 走/跑切换  |  F1: 开关自动冲刺\n" +
		"V: 切换第一/第三人称小人视角\n" +
		"R: 重置位置  |  H: 隐藏提示  |  ESC: 解锁鼠标\n\n" +
		"TS: 滑铲跳 → 空中松W按A/D+转视角+搓前滚轮\n" +
		"疲劳蹬墙跳: 原地先小跳触发疲劳 → 贴墙再跳(无需助跑)"
	)
	controls_text.add_theme_font_size_override("font_size", 12)
	controls_text.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94))
	help_vbox.add_child(controls_text)

	status_label = Label.new()
	status_label.text = "自动冲刺: ON | 视角: 第一人称"
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	help_vbox.add_child(status_label)


func _make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.14, 0.72)
	style.border_color = COLOR_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


func _make_key_box(id: String, text: String, min_width: int) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(min_width, 36)
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_IDLE
	style.border_color = COLOR_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	box.add_child(lbl)

	key_boxes[id] = style
	return box


func _process(_delta: float) -> void:
	if not player or not player.config:
		return

	var ups := player.get_ups()
	var mps := player.get_horizontal_speed()

	speed_label.text = "%d UPS" % roundi(ups)
	speed_sub_label.text = "%.2f m/s   |   Vy: %.1f" % [mps, player.velocity.y]
	state_label.text = player.get_state_name()
	speed_bar.value = ups

	match player.state:
		ApexPlayer.MoveState.SLIDE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
		ApexPlayer.MoveState.DEAD_SLIDE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.26, 0.26))
		ApexPlayer.MoveState.WALL_BOUNCE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.65))
		ApexPlayer.MoveState.FATIGUE_BOUNCE:
			state_label.add_theme_color_override("font_color", Color(0.88, 0.45, 1.0))
		ApexPlayer.MoveState.AIR:
			state_label.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
		ApexPlayer.MoveState.SPRINT:
			state_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.55))
		_:
			state_label.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))

	lurch_bar.value = clampf(player.lurch_timer / maxf(player.config.lurch_window, 0.01), 0.0, 1.0)
	slide_cd_bar.value = 1.0 - clampf(player.slide_cooldown / maxf(player.config.slide_cooldown_time, 0.01), 0.0, 1.0)
	fatigue_bar.value = player.get_jump_fatigue_ratio()
	fatigue_lbl.text = "跳跃疲劳 Lv.%d" % player.jump_fatigue_level

	var cam_str := "第三人称 (3P)" if player.is_third_person else "第一人称 (1P)"
	var sprint_str := "ON" if player.auto_sprint else "OFF"
	status_label.text = "自动冲刺[F1]: %s  |  视角[V]: %s" % [sprint_str, cam_str]

	_set_key_active("w", Input.is_physical_key_pressed(KEY_W), COLOR_ACTIVE)
	_set_key_active("a", Input.is_physical_key_pressed(KEY_A), COLOR_ACTIVE)
	_set_key_active("s", Input.is_physical_key_pressed(KEY_S), COLOR_ACTIVE)
	_set_key_active("d", Input.is_physical_key_pressed(KEY_D), COLOR_ACTIVE)
	_set_key_active("space", Input.is_physical_key_pressed(KEY_SPACE), COLOR_ACTIVE)
	_set_key_active("ctrl", Input.is_physical_key_pressed(KEY_CTRL), COLOR_ACTIVE)
	_set_key_active("c", player.crouch_toggled or Input.is_physical_key_pressed(KEY_C), COLOR_ACTIVE)
	_set_key_active("mwu", player.scroll_up_hud_timer > 0.0, COLOR_SCROLL)
	_set_key_active("mwd", player.scroll_down_hud_timer > 0.0, COLOR_SCROLL)


func _set_key_active(id: String, active: bool, active_color: Color) -> void:
	var style: StyleBoxFlat = key_boxes.get(id)
	if style:
		style.bg_color = active_color if active else COLOR_IDLE
