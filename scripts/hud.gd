extends CanvasLayer
class_name ApexMovementHUD

## r5 / Source Engine Telemetry HUD (cl_showpos style)
## Displays pure underlying engine state rather than scripted tech badges:
## MoveType, UPS / m/s / Vy, Lurch decay, Slide CD, Anti-MultiJump multiplier,
## Climb Stamina, Coyote status, and live key/scroll input visualizer.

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

	# 1b. World Interaction Prompt (only genuine world interactables & air-jump charge)
	prompt_label = Label.new()
	prompt_label.text = ""
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -220
	prompt_label.offset_right = 220
	prompt_label.offset_top = 28
	prompt_label.offset_bottom = 58
	prompt_label.add_theme_font_size_override("font_size", 14)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_label)

	# 2. Bottom-Center Speedometer & Engine Telemetry Panel
	var speed_panel := _make_panel()
	speed_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_panel.offset_left = -245
	speed_panel.offset_right = 245
	speed_panel.offset_top = -170
	speed_panel.offset_bottom = -20
	root.add_child(speed_panel)

	var speed_vbox := VBoxContainer.new()
	speed_vbox.add_theme_constant_override("separation", 4)
	speed_panel.add_child(speed_vbox)

	state_label = Label.new()
	state_label.text = "GROUND"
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

	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 8)
	speed_vbox.add_child(bars_row)

	var lurch_col := VBoxContainer.new()
	lurch_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lurch_lbl := Label.new()
	lurch_lbl.text = "LURCH 衰减"
	lurch_lbl.add_theme_font_size_override("font_size", 11)
	lurch_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.3))
	lurch_bar = _make_small_bar()
	lurch_col.add_child(lurch_lbl)
	lurch_col.add_child(lurch_bar)
	bars_row.add_child(lurch_col)

	var slide_col := VBoxContainer.new()
	slide_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slide_lbl := Label.new()
	slide_lbl.text = "滑铲冷却"
	slide_lbl.add_theme_font_size_override("font_size", 11)
	slide_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.65))
	slide_cd_bar = _make_small_bar()
	slide_col.add_child(slide_lbl)
	slide_col.add_child(slide_cd_bar)
	bars_row.add_child(slide_col)

	var fatigue_col := VBoxContainer.new()
	fatigue_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fatigue_lbl = Label.new()
	fatigue_lbl.text = "跳高 1.00x"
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

	# 4. Top-Left Controls Guide
	help_panel = _make_panel()
	help_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	help_panel.offset_left = 18
	help_panel.offset_top = 18
	help_panel.offset_right = 420
	help_panel.offset_bottom = 320
	root.add_child(help_panel)

	var help_vbox := VBoxContainer.new()
	help_vbox.add_theme_constant_override("separation", 4)
	help_panel.add_child(help_vbox)

	var title := Label.new()
	title.text = "Gpex [r5 底层物理涌现分支]"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	help_vbox.add_child(title)

	var controls_text := Label.new()
	controls_text.text = (
		"WASD: 移动  |  前滚轮: W 脉冲  |  Space/后滚轮: 跳跃\n" +
		"C: 切蹲  |  Ctrl: 长按蹲  |  E: 滑索  |  Shift: 走/跑\n" +
		"F1: 自动冲刺  |  V: 1P/3P  |  R: 重置  |  H: 隐藏提示\n\n" +
		"纯底层物理涌现（无写死特技分支）：\n" +
		"• 矢量加法 Lurch → TS / Ras-Strafe / Neo-Strafe\n" +
		"• 爬墙 Vy<=5.4 阈值 + 跳跃疲劳 → 蹬墙跳 / 原地疲劳蹬墙跳\n" +
		"• 翻越结束瞬时过渡帧 + 正常滑铲 + 跳 → 定向 Superglide\n" +
		"• 地面/翻越土狼时间 + E滑索 + 跳 → 滑索超级跳 / 翻越跳"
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
	var coyote_str := " | COYOTE" if player.coyote_timer > 0.0 else ""

	speed_label.text = "%d UPS" % roundi(ups)
	speed_sub_label.text = "%.2f m/s   |   Vy: %.1f%s" % [mps, player.velocity.y, coyote_str]
	state_label.text = player.get_move_type_name()
	speed_bar.value = ups

	match player.move_type:
		ApexPlayer.MoveType.SLIDE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
		ApexPlayer.MoveType.WALL_CLIMB, ApexPlayer.MoveType.MANTLE:
			state_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
		ApexPlayer.MoveType.ZIPLINE:
			state_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
		ApexPlayer.MoveType.AIR:
			state_label.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
		_:
			state_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.55))

	if player.move_type != ApexPlayer.MoveType.ZIPLINE and player.nearby_zipline != null:
		var grabs_left := player.config.zipline_max_air_grabs - player.zipline_air_grabs
		prompt_label.text = "[E] 滑索 (空中剩余抓取: %d)" % grabs_left
	elif player.air_jump_charges > 0 and player.move_type == ApexPlayer.MoveType.AIR:
		prompt_label.text = "✦ 空中跳跃充能: %d" % player.air_jump_charges
	else:
		prompt_label.text = ""

	lurch_bar.value = clampf(player.lurch_timer / maxf(player.config.lurch_window, 0.01), 0.0, 1.0)
	slide_cd_bar.value = 1.0 - clampf(player.slide_cooldown / maxf(player.config.slide_cooldown_time, 0.01), 0.0, 1.0)
	fatigue_bar.value = player.get_jump_fatigue_ratio()
	fatigue_lbl.text = "跳高 %.2fx" % player.get_jump_fatigue_multiplier()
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
