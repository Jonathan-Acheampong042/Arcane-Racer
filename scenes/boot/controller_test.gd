extends Control
## Step 1 Interactive Diagnostic & Settings Harness (preserved + linked to Main Menu).

const COL_BG := Color("090D16")
const COL_PANEL := Color("111827")
const COL_BORDER := Color("1F2C44")
const COL_CYAN := Color("00E5FF")
const COL_GOLD := Color("FFB300")
const COL_TEXT := Color("E5EEFF")
const COL_MUTED := Color("8EA2C4")
const COL_WARN := Color("FF6B2B")
const COL_OK := Color("22E58B")

var _device_label: Label
var _warning_panel: PanelContainer
var _warning_label: Label
var _stick_canvas: Control
var _stick_readout: Label
var _l2_bar: ProgressBar
var _r2_bar: ProgressBar
var _l2_label: Label
var _r2_label: Label
var _action_feed: Label
var _bonus_label: Label
var _status_label: Label
var _glyph_badges: Dictionary = {}

var _recent_actions: Array[String] = []
var _raw_stick := Vector2.ZERO
var _curved_stick := Vector2.ZERO


func _ready() -> void:
	theme = ArcaneTheme.create_theme()
	_build_ui()
	InputHelper.joypads_changed.connect(_refresh_devices)
	GameSettings.glyph_mode_changed.connect(func(_m): _refresh_glyphs())
	GameSettings.settings_saved.connect(_on_settings_saved)
	_refresh_devices()
	_refresh_glyphs()
	_refresh_bonus()


func _process(_delta: float) -> void:
	_raw_stick = InputHelper.get_left_stick_raw()
	_curved_stick = InputHelper.get_left_stick_curved()
	if _stick_canvas:
		_stick_canvas.queue_redraw()
	if _stick_readout:
		_stick_readout.text = "RAW  X: %+.2f  Y: %+.2f   |   CURVED  X: %+.2f  Y: %+.2f" % [
			_raw_stick.x, _raw_stick.y, _curved_stick.x, _curved_stick.y
		]

	var l2 := InputHelper.get_brake()
	var r2 := InputHelper.get_throttle()
	_l2_bar.value = l2 * 100.0
	_r2_bar.value = r2 * 100.0
	_l2_label.text = "%s Brake: %d%%" % [InputHelper.get_glyph("brake"), int(round(l2 * 100.0))]
	_r2_label.text = "%s Throttle: %d%%" % [InputHelper.get_glyph("accelerate"), int(round(r2 * 100.0))]

	for action in _glyph_badges.keys():
		var badge: PanelContainer = _glyph_badges[action]
		var active := Input.is_action_pressed(action)
		var sb: StyleBoxFlat = badge.get_theme_stylebox("panel") as StyleBoxFlat
		if sb:
			sb.border_color = COL_CYAN if active else COL_BORDER
			sb.bg_color = Color("0D2F3F") if active else Color("0C1220")


func _input(event: InputEvent) -> void:
	var tracked := [
		"handbrake", "boost_stunt", "spell_fire", "spell_cycle",
		"spell_fire_back", "spell_drop", "relic_activate",
		"camera_switch", "look_back", "rewind", "pause"
	]
	for act in tracked:
		if event.is_action_pressed(act, false):
			var stamp := "[%s]  %s" % [InputHelper.get_glyph(act), act.to_upper()]
			_recent_actions.push_front(stamp)
			if _recent_actions.size() > 6:
				_recent_actions.pop_back()
			_action_feed.text = "\n".join(_recent_actions)
			break


func _refresh_devices() -> void:
	var pads := InputHelper.get_connected_joypads_info()
	if pads.is_empty():
		_device_label.text = "No joypad detected — check DS4Windows or press keyboard keys"
		_device_label.add_theme_color_override("font_color", COL_GOLD)
		_warning_panel.visible = false
		return

	var lines: Array[String] = []
	for p in pads:
		var tag := "XInput/DS4W" if p["is_xinput"] else ("PlayStation" if p["is_playstation"] else "Gamepad")
		lines.append("ID %d: %s  [%s]" % [p["id"], p["name"], tag])
	_device_label.text = "  •  ".join(lines)
	_device_label.add_theme_color_override("font_color", COL_OK)

	if InputHelper.has_potential_double_input():
		_warning_panel.visible = true
		_warning_label.text = "DOUBLE-INPUT WARNING: Both a raw PlayStation pad AND virtual Xbox/XInput pad are visible. Enable HidHide in DS4Windows!"
	else:
		_warning_panel.visible = false


func _refresh_glyphs() -> void:
	for action in _glyph_badges.keys():
		var badge: PanelContainer = _glyph_badges[action]
		var lbl := badge.find_child("GlyphText", true, false) as Label
		if lbl:
			lbl.text = "[%s]  %s" % [InputHelper.get_glyph(action), action.replace("_", " ").capitalize()]


func _refresh_bonus() -> void:
	var pct := GameSettings.get_essence_bonus_percent()
	_bonus_label.text = "Essence Bonus: +%d%%  (%.2fx)   •   AI: %s   •   Spells: %s" % [
		pct, GameSettings.get_essence_bonus_multiplier(), GameSettings.get_difficulty_name(),
		"ON" if GameSettings.spells_enabled else "OFF (Pure)"
	]


func _on_settings_saved() -> void:
	_status_label.text = "Saved to user://arcane_racer_settings.cfg"
	_status_label.add_theme_color_override("font_color", COL_OK)


func _make_box(bg: Color, border: Color, radius: int = 10, pad: int = 14) -> StyleBoxFlat:
	return ArcaneTheme.make_chamfer(bg, border, radius, 1, pad, pad)


func _label(txt: String, size: int = 14, color: Color = COL_TEXT) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(txt: String, accent: Color, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_stylebox_override("normal", _make_box(Color("162238"), accent, 8, 8))
	b.pressed.connect(on_press)
	return b


func _add_slider_row(parent: VBoxContainer, title: String, min_v: float, max_v: float, step_v: float, initial: float, fmt: String, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl := _label(title, 13, COL_MUTED)
	lbl.custom_minimum_size = Vector2(180, 0)
	var val_lbl := _label(fmt % initial, 13, COL_CYAN)
	val_lbl.custom_minimum_size = Vector2(58, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float):
		val_lbl.text = fmt % v
		on_change.call(v))
	row.add_child(lbl)
	row.add_child(slider)
	row.add_child(val_lbl)
	parent.add_child(row)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _make_box(COL_PANEL, COL_BORDER, 12, 14))
	root_vbox.add_child(header)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	header.add_child(hv)

	var title_row := HBoxContainer.new()
	hv.add_child(title_row)
	var back_btn := _button("← Back to Main Menu", COL_CYAN, func():
		UISound.play_back()
		get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")
	)
	title_row.add_child(back_btn)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(14, 0)
	title_row.add_child(sp)
	var title := _label("DS4WINDOWS & CONTROLLER DIAGNOSTIC", 18, COL_CYAN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	title_row.add_child(_label("Godot 4.8  •  Forward+  •  Jolt Physics", 12, COL_GOLD))

	_device_label = _label("Detecting controllers...", 13, COL_MUTED)
	hv.add_child(_device_label)

	_warning_panel = PanelContainer.new()
	_warning_panel.visible = false
	_warning_panel.add_theme_stylebox_override("panel", _make_box(Color("2B150E"), COL_WARN, 10, 10))
	_warning_label = _label("", 12, Color("FFC2A3"))
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning_panel.add_child(_warning_label)
	root_vbox.add_child(_warning_panel)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root_vbox.add_child(cols)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_box(COL_PANEL, COL_BORDER, 12, 14))
	cols.add_child(left_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left_panel.add_child(lv)

	lv.add_child(_label("LEFT STICK DEADZONE & LINEARITY MONITOR", 13, COL_GOLD))
	var stick_row := HBoxContainer.new()
	stick_row.add_theme_constant_override("separation", 16)
	lv.add_child(stick_row)

	_stick_canvas = Control.new()
	_stick_canvas.custom_minimum_size = Vector2(180, 180)
	_stick_canvas.draw.connect(_draw_stick_visualizer)
	stick_row.add_child(_stick_canvas)

	var right_of_stick := VBoxContainer.new()
	right_of_stick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_of_stick.add_theme_constant_override("separation", 8)
	stick_row.add_child(right_of_stick)

	_l2_label = _label("L2 Brake: 0%", 13, COL_TEXT)
	right_of_stick.add_child(_l2_label)
	_l2_bar = ProgressBar.new()
	_l2_bar.custom_minimum_size = Vector2(0, 18)
	_l2_bar.show_percentage = false
	right_of_stick.add_child(_l2_bar)

	_r2_label = _label("R2 Throttle: 0%", 13, COL_TEXT)
	right_of_stick.add_child(_r2_label)
	_r2_bar = ProgressBar.new()
	_r2_bar.custom_minimum_size = Vector2(0, 18)
	_r2_bar.show_percentage = false
	right_of_stick.add_child(_r2_bar)

	right_of_stick.add_child(_label("RECENT INPUT EVENTS", 12, COL_MUTED))
	_action_feed = _label("Press any button on your PS4 controller...", 12, COL_CYAN)
	_action_feed.custom_minimum_size = Vector2(0, 68)
	right_of_stick.add_child(_action_feed)

	_stick_readout = _label("RAW X: 0.00  Y: 0.00", 12, COL_MUTED)
	lv.add_child(_stick_readout)

	lv.add_child(_label("RUMBLE TEST (DS4Windows XInput Feedback)", 13, COL_GOLD))
	var rumble_grid := GridContainer.new()
	rumble_grid.columns = 5
	rumble_grid.add_theme_constant_override("h_separation", 8)
	lv.add_child(rumble_grid)
	rumble_grid.add_child(_button("Curb", COL_BORDER, func(): InputHelper.rumble_curb()))
	rumble_grid.add_child(_button("Drift", COL_BORDER, func(): InputHelper.rumble_drift()))
	rumble_grid.add_child(_button("Spell", COL_CYAN, func(): InputHelper.rumble_spell()))
	rumble_grid.add_child(_button("Boost", COL_GOLD, func(): InputHelper.rumble_boost()))
	rumble_grid.add_child(_button("Crash", COL_WARN, func(): InputHelper.rumble_crash()))

	lv.add_child(_label("ACTIVE ACTION MAPPING (HOLD TO LIGHT UP)", 13, COL_GOLD))
	var badge_grid := GridContainer.new()
	badge_grid.columns = 3
	badge_grid.add_theme_constant_override("h_separation", 8)
	badge_grid.add_theme_constant_override("v_separation", 6)
	lv.add_child(badge_grid)
	for act in ["handbrake", "boost_stunt", "spell_fire", "spell_cycle", "spell_fire_back", "spell_drop", "relic_activate", "camera_switch", "pause"]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", _make_box(Color("0C1220"), COL_BORDER, 6, 8))
		var t := _label(act, 12, COL_TEXT)
		t.name = "GlyphText"
		p.add_child(t)
		badge_grid.add_child(p)
		_glyph_badges[act] = p

	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(440, 0)
	right_panel.add_theme_stylebox_override("panel", _make_box(COL_PANEL, COL_BORDER, 12, 14))
	cols.add_child(right_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_panel.add_child(rv)
	rv.add_child(_label("QUICK SETTINGS", 13, COL_GOLD))

	_add_slider_row(rv, "Inner Deadzone", 0.0, 0.30, 0.01, GameSettings.steer_deadzone_inside, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_deadzone_inside", v))
	_add_slider_row(rv, "Outer Deadzone", 0.70, 1.0, 0.01, GameSettings.steer_deadzone_outside, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_deadzone_outside", v))
	_add_slider_row(rv, "Steering Linearity", 0.10, 0.90, 0.05, GameSettings.steer_linearity, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_linearity", v))
	_add_slider_row(rv, "Trigger Deadzone", 0.0, 0.20, 0.01, GameSettings.trigger_deadzone, "%.2f", func(v):
		GameSettings.set_setting("controls", "trigger_deadzone", v))
	_add_slider_row(rv, "Vibration Strength", 0.0, 1.0, 0.05, GameSettings.vibration_strength, "%.2f", func(v):
		GameSettings.set_setting("controls", "vibration_strength", v))

	_bonus_label = _label("", 13, COL_CYAN)
	_bonus_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_bonus_label)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	var save_btn := _button("Save Settings", COL_CYAN, func(): GameSettings.save_settings())
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(save_btn)
	rv.add_child(footer)
	_status_label = _label("Changes apply live.", 12, COL_MUTED)
	rv.add_child(_status_label)


func _draw_stick_visualizer() -> void:
	var sz := _stick_canvas.size
	var center := sz * 0.5
	var radius := minf(sz.x, sz.y) * 0.44
	_stick_canvas.draw_circle(center, radius, Color("0A101D"))
	_stick_canvas.draw_arc(center, radius * GameSettings.steer_deadzone_outside, 0.0, TAU, 48, Color("244060"), 1.5)
	_stick_canvas.draw_arc(center, radius * GameSettings.steer_deadzone_inside, 0.0, TAU, 36, COL_WARN, 1.5)
	_stick_canvas.draw_line(Vector2(center.x - radius, center.y), Vector2(center.x + radius, center.y), Color("1E2B42"), 1.0)
	_stick_canvas.draw_line(Vector2(center.x, center.y - radius), Vector2(center.x, center.y + radius), Color("1E2B42"), 1.0)
	_stick_canvas.draw_arc(center, radius, 0.0, TAU, 64, COL_BORDER, 2.0)
	_stick_canvas.draw_circle(center + _raw_stick * radius, 6.0, Color("6B7C99"))
	_stick_canvas.draw_circle(center + _curved_stick * radius, 8.0, COL_CYAN)
