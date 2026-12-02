extends CanvasLayer
class_name ApexMovementHUD

## Real-time Apex / Source Movement Telemetry HUD
## Displays: UPS & m/s speed, movement state, Lurch window, Slide CD, Jump Fatigue,
## Climb Stamina, dynamic action prompts (Zipline / Superglide window / Double Jump),
## live key-press overlay, and controls guide.

@export var player_path: NodePath

var player: ApexPlayer

var speed_label: Label
var speed_sub_label: Label
var state_label: Label
var prompt_label: Label
var speed_bar: ProgressBar
var lurch_bar: ProgressBar
var slide_cd_bar: ProgressBar
var fatigue_bar: ProgressBar
var fatigue_lbl: Label
var climb_bar: ProgressBar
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

	# 1b. Center-Below Action Prompt (Zipline / Superglide Window / Double Jump)
	prompt_label = Label.new()
	prompt_label.text = ""
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -220
	prompt_label.offset_right = 220
	prompt_label.offset_top = 28
	prompt_label.offset_bottom = 58
	prompt_label.add_theme_font_size_override("font_size", 15)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_label)

	# 2. Bottom-Center Speedometer & Telemetry Panel
	var speed_panel := _make_panel()
	speed_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_panel.offset_left = -235
	speed_panel.offset_right = 235
	speed_panel.offset_top = -168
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

	# Telemetry bars row: Lurch, Slide CD, Jump Fatigue, Climb Stamina
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 8)
	speed_vbox.add_child(bars_row)

	var lurch_col := VBoxContainer.new()
	lurch_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lurch_lbl := Label.new()
	lurch_lbl.text = "LURCH"
	lurch_lbl.add_theme_font_size_override("font_size", 11)
	lurch_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.3))
	lurch_bar = _make_small_bar()
	lurch_col.add_child(lurch_lbl)
	lurch_col.add_child(lurch_bar)
	bars_row.add_child(lurch_col)

	var slide_col := VBoxContainer.new()
	slide_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slide_lbl := Label.new()
	slide_lbl.text = "滑铲就绪"
	slide_lbl.add_theme_font_size_override("font_size", 11)
	slide_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	slide_cd_bar = _make_small_bar()
	slide_col.add_child(slide_lbl)
	slide_col.add_child(slide_cd_bar)
	bars_row.add_child(slide_col)

	var fatigue_col := VBoxContainer.new()
	fatigue_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fatigue_lbl = Label.new()
	fatigue_lbl.text = "疲劳 Lv.0"
	fatigue_lbl.add_theme_font_size_override("font_size", 11)
	fatigue_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.48))
	fatigue_bar = _make_small_bar()
	fatigue_col.add_child(fatigue_lbl)
	fatigue_col.add_child(fatigue_bar)
	bars_row.add_child(fatigue_col)

	var climb_col := VBoxContainer.new()
	climb_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var climb_lbl := Label.new()
	climb_lbl.text = "爬墙耐力"
	climb_lbl.add_theme_font_size_override("font_size", 11)
	climb_lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	climb_bar = _make_small_bar()
	climb_col.add_child(climb_lbl)
	climb_col.add_child(climb_bar)
	bars_row.add_child(climb_col)

	# 3. Bottom-Right Input Visualizer
	var keys_panel := _make_panel()
	keys_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	keys_panel.offset_left = -310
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
	row1.add_child(_make_key_box("mwu", "MWU 前滚轮", 88))
	row1.add_child(_make_key_box("w", "W", 44))
	row1.add_child(_make_key_box("e", "E", 40))
	row1.add_child(_make_key_box("mwd", "MWD 后滚轮", 88))
	keys_vbox.add_child(row1)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 6)
	row2.add_child(_make_key_box("a", "A", 44))
	row2.add_child(_make_key_box("s", "S", 44))
	row2.add_child(_make_key_box("d", "D", 44))
	row2.add_child(_make_key_box("c", "C 切蹲", 74))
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
	help_panel.offset_right = 415
	help_panel.offset_bottom = 335
	root.add_child(help_panel)

	var help_vbox := VBoxContainer.new()
	help_vbox.add_theme_constant_override("separation", 4)
	help_panel.add_child(help_vbox)

	var title := Label.new()
	title.text = "Gpex — Apex 魔改起源引擎全套身法测试场"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	help_vbox.add_child(title)

	var controls_text := Label.new()
	controls_text.text = (
		"WASD: 移动  |  鼠标前滚轮: 前进 (Tap-Strafe)\n" +
		"Space / 后滚轮: 跳跃  |  C: 切蹲  |  Ctrl: 长按蹲\n" +
		"E: 交互滑索  |  Shift: 走/跑  |  F1: 自动冲刺\n" +
		"V: 1P/3P小人  |  R: 重置  |  H: 隐藏提示  |  ESC: 鼠标\n\n" +
		"• 爬墙 / 翻越: 空中面墙按W爬墙(支持AD侧爬,跳=爬墙蹬墙跳)\n" +
		"• Superglide(SG): 翻越快结束瞬间同时按 跳+蹲 (支持WASD变向)\n" +
		"• 滑索超级跳/精英跳: E上索瞬间立刻按跳 (可空中180°+TS)\n" +
		"• 翻越取消/翻越跳: 翻越初期按S或蹲松手, 衔接滑索超级跳\n" +
		"• 疲劳蹬墙跳: 原地小跳触发疲劳 → 贴墙再跳(无需助跑)\n" +
		"• 跳板二段跳: 踩跳板后空中再按跳 (刷新Lurch可180° TS)"
	)
	controls_text.add_theme_font_size_override("font_size", 12)
	controls_text.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94))
	help_vbox.add_child(controls_text)

	status_label = Label.new()
	status_label.text = "自动冲刺: ON | 视角: 第一人称"
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	help_vbox.add_child(status_label)


func _make_small_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	return bar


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
		ApexPlayer.MoveState.SUPERGLIDE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.20))
		ApexPlayer.MoveState.SUPERJUMP:
			state_label.add_theme_color_override("font_color", Color(0.25, 1.0, 0.90))
		ApexPlayer.MoveState.DOUBLE_JUMP:
			state_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.55))
		ApexPlayer.MoveState.CLIMB, ApexPlayer.MoveState.MANTLE:
			state_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
		ApexPlayer.MoveState.ZIPLINE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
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

	# Dynamic action prompt
	if player.is_in_superglide_window():
		prompt_label.text = "★ SUPERGLIDE 窗口! (跳 + 蹲)"
		prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22))
	elif player.active_zipline == null and player.nearby_zipline != null:
		var grabs_left := player.config.zipline_max_air_grabs - player.zipline_air_grabs
		prompt_label.text = "[E] 搭乘滑索 (剩 %d 次空中抓取 | E+跳 = 超级跳)" % grabs_left
		prompt_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	elif player.has_pad_double_jump and not player.is_on_floor():
		prompt_label.text = "✦ 跳板二段跳就绪 (Space / 后滚轮)"
		prompt_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.65))
	else:
		prompt_label.text = ""

	lurch_bar.value = clampf(player.lurch_timer / maxf(player.config.lurch_window, 0.01), 0.0, 1.0)
	slide_cd_bar.value = 1.0 - clampf(player.slide_cooldown / maxf(player.config.slide_cooldown_time, 0.01), 0.0, 1.0)
	fatigue_bar.value = player.get_jump_fatigue_ratio()
	fatigue_lbl.text = "疲劳 Lv.%d" % player.jump_fatigue_level
	climb_bar.value = clampf(player.climb_stamina, 0.0, 1.0)

	var cam_str := "第三人称 (3P)" if player.is_third_person else "第一人称 (1P)"
	var sprint_str := "ON" if player.auto_sprint else "OFF"
	status_label.text = "自动冲刺[F1]: %s  |  视角[V]: %s" % [sprint_str, cam_str]

	_set_key_active("w", Input.is_physical_key_pressed(KEY_W), COLOR_ACTIVE)
	_set_key_active("a", Input.is_physical_key_pressed(KEY_A), COLOR_ACTIVE)
	_set_key_active("s", Input.is_physical_key_pressed(KEY_S), COLOR_ACTIVE)
	_set_key_active("d", Input.is_physical_key_pressed(KEY_D), COLOR_ACTIVE)
	_set_key_active("e", Input.is_physical_key_pressed(KEY_E), COLOR_ACTIVE)
	_set_key_active("space", Input.is_physical_key_pressed(KEY_SPACE), COLOR_ACTIVE)
	_set_key_active("ctrl", Input.is_physical_key_pressed(KEY_CTRL), COLOR_ACTIVE)
	_set_key_active("c", player.crouch_toggled or Input.is_physical_key_pressed(KEY_C), COLOR_ACTIVE)
	_set_key_active("mwu", player.scroll_up_hud_timer > 0.0, COLOR_SCROLL)
	_set_key_active("mwd", player.scroll_down_hud_timer > 0.0, COLOR_SCROLL)


func _set_key_active(id: String, active: bool, active_color: Color) -> void:
	var style: StyleBoxFlat = key_boxes.get(id)
	if style:
		style.bg_color = active_color if active else COLOR_IDLE
