extends Control
## Arcane Racer — Step 2 Main Menu Shell
## Horizontal L1/R1 tab navigation, garage showroom, rune/spell loadout,
## counterplay codex, and optional modifier codes over a live 3D canyon turntable.

const TAB_NAMES := ["PLAY", "GARAGE", "GRIMOIRE", "CODEX", "SETTINGS"]

const CARS := [
	{"id": "interceptor", "name": "Aether Interceptor", "cls": "Street Aero", "speed": 88, "accel": 84, "handling": 90, "stunt": 78, "armor": 64},
	{"id": "sandviper", "name": "Sandviper Buggy", "cls": "Canyon Runner", "speed": 76, "accel": 92, "handling": 86, "stunt": 96, "armor": 72},
	{"id": "ironclad", "name": "Ironclad Brawler", "cls": "Combat Heavy", "speed": 80, "accel": 74, "handling": 70, "stunt": 68, "armor": 98},
	{"id": "solar_apex", "name": "Solar Apex", "cls": "Elite Hyper", "speed": 98, "accel": 90, "handling": 94, "stunt": 84, "armor": 58},
]

const PAINTS := [
	{"id": "obsidian_cyan", "label": "Obsidian Cyan", "swatch": Color("00E5FF"), "desc": "High-gloss clearcoat + mana rim"},
	{"id": "canyon_rust", "label": "Canyon Rust", "swatch": Color("FF6B2B"), "desc": "Heavy matte rust / chrome split"},
	{"id": "gilded_solar", "label": "Gilded Solar", "swatch": Color("FFB300"), "desc": "Championship gold metallic flake"},
	{"id": "void_violet", "label": "Void Violet", "swatch": Color("B36BFF"), "desc": "Satin obsidian + aether Fresnel"},
	{"id": "chrome_mirage", "label": "Chrome Mirage", "swatch": Color("DCE9FA"), "desc": "Mirror alloy reflection coat"},
]

const RUNES := [
	{"id": "adaptive_ward", "name": "Adaptive Ward", "desc": "Reduces incoming spell stagger by 35%."},
	{"id": "apex_drifter", "name": "Apex Drifter", "desc": "Handbrake drifts fill Nitro Mana 40% faster."},
	{"id": "overclock_core", "name": "Overclock Core", "desc": "Relic recharges 20% faster on stunts."},
	{"id": "battering_sigil", "name": "Battering Sigil", "desc": "Shunt/slam damage +30% in Combat Mash."},
	{"id": "iron_chassis", "name": "Iron Chassis", "desc": "Survive one extra mine or bolt impact."},
	{"id": "essence_magnet", "name": "Essence Magnet", "desc": "Wider spell pickup radius + bonus Essence."},
]

const RELICS := [
	{"id": "aether_surge", "name": "Aether Surge", "color": Color("00E5FF"), "desc": "Phase-dash forward & shatter traps (10s CD)."},
	{"id": "solar_flare", "name": "Solar Flare", "color": Color("FFB300"), "desc": "Blinding shockwave knocking nearby rivals wide."},
	{"id": "void_anchor", "name": "Void Anchor", "color": Color("B36BFF"), "desc": "Pull closest leader back & steal 20% boost."},
	{"id": "iron_bastion", "name": "Iron Bastion", "color": Color("22E58B"), "desc": "Reflect projectiles for 4 seconds."},
]

const SPELLS := [
	{"id": "nitro_surge", "name": "Nitro Surge", "counter": "None (Speed)"},
	{"id": "arcane_bolt", "name": "Arcane Bolt", "counter": "Aegis / Bastion"},
	{"id": "shunt_blast", "name": "Shunt Blast", "counter": "Phase Veil"},
	{"id": "shock_dome", "name": "Shock Dome", "counter": "Purge Ward"},
	{"id": "mirage_mine", "name": "Mirage Mine", "counter": "Vortex / Shunt"},
	{"id": "aegis_shield", "name": "Aegis Shield", "counter": "EMP Strip"},
	{"id": "vortex_pull", "name": "Vortex Pull", "counter": "Anchor Boost"},
	{"id": "backfire_nova", "name": "Backfire Nova", "counter": "Spacing"},
]

@onready var _backdrop := $CanyonBackdrop

var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _current_tab: int = 0

var _bonus_pill: Label
var _fps_label: Label
var _pad_dot: ColorRect
var _pad_status: Label
var _glyph_l1: Label
var _glyph_r1: Label
var _prompt_bar: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _stat_bars: Dictionary = {}
var _car_name_lbl: Label
var _paint_desc_lbl: Label
var _pure_toggle_btn: Button
var _settings_bonus_lbl: Label
var _mini_stick_canvas: Control
var _raw_stick := Vector2.ZERO
var _curved_stick := Vector2.ZERO
var _mod_badge_lbl: Label
var _codex_input: LineEdit
var _sunstorm_on := false
var _last_tab_switch_ms: int = 0
const TAB_SWITCH_DEBOUNCE_MS: int = 180


func _ready() -> void:
	theme = ArcaneTheme.create_theme()
	_build_ui()
	GameSettings.glyph_mode_changed.connect(func(_m): _refresh_glyphs())
	InputHelper.joypads_changed.connect(_refresh_pad_indicator)
	InputHelper.active_device_changed.connect(func(_d): _refresh_glyphs())
	GameSettings.settings_saved.connect(func(): _show_toast("Settings saved to user://arcane_racer_settings.cfg", ArcaneTheme.OK_GREEN))
	_refresh_pad_indicator()
	_refresh_glyphs()
	_refresh_bonus_readouts()
	_select_tab(0, false)
	print("Arcane Racer Renderer: method=%s driver=%s gpu=%s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name()
	])


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	if _fps_label:
		var fps_val: int = int(Engine.get_frames_per_second())
		var ms_val: float = (1000.0 / float(max(fps_val, 1))) if fps_val > 0 else 0.0
		var tag: String = "PERF" if GameSettings.graphics_preset == "performance" else ("QUAL" if GameSettings.graphics_preset == "quality" else "BAL")
		_fps_label.text = "%d FPS (%.1f ms) · %s" % [fps_val, ms_val, tag]
	if _toast_timer > 0.0:
		_toast_timer -= real_dt
		if _toast_timer <= 0.0 and _toast_panel:
			_toast_panel.visible = false
	if _current_tab == 4 and _mini_stick_canvas and _mini_stick_canvas.is_visible_in_tree():
		_raw_stick = InputHelper.get_left_stick_raw()
		_curved_stick = InputHelper.get_left_stick_curved()
		_mini_stick_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var typing_in_box := focus is LineEdit
	var is_joy := event is InputEventJoypadButton
	var now_ms := Time.get_ticks_msec()

	# L1 / R1 switch tabs strictly 1 step per press (debounced against DS4Windows double-input)
	if event.is_action_pressed("menu_tab_prev", false) and not event.is_echo():
		if typing_in_box and event is InputEventKey:
			return
		if is_joy and (now_ms - _last_tab_switch_ms) < TAB_SWITCH_DEBOUNCE_MS:
			get_viewport().set_input_as_handled()
			return
		_last_tab_switch_ms = now_ms
		_select_tab(posmod(_current_tab - 1, TAB_NAMES.size()), true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_tab_next", false) and not event.is_echo():
		if typing_in_box and event is InputEventKey:
			return
		if is_joy and (now_ms - _last_tab_switch_ms) < TAB_SWITCH_DEBOUNCE_MS:
			get_viewport().set_input_as_handled()
			return
		_last_tab_switch_ms = now_ms
		_select_tab(posmod(_current_tab + 1, TAB_NAMES.size()), true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("spell_cycle", false) and _current_tab == 1 and not event.is_echo():
		_cycle_paint()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause", false) and not typing_in_box and not event.is_echo():
		GameSettings.save_settings()
		UISound.play_save()
		get_viewport().set_input_as_handled()


func _select_tab(idx: int, with_sound: bool) -> void:
	_current_tab = clampi(idx, 0, TAB_NAMES.size() - 1)
	for i in _pages.size():
		_pages[i].visible = (i == _current_tab)
		_apply_tab_button_style(_tab_buttons[i], i == _current_tab)
	if _backdrop:
		_backdrop.focus_tab(_current_tab)
	if with_sound:
		UISound.play_tab()


func _apply_tab_button_style(btn: Button, active: bool) -> void:
	var sb := ArcaneTheme.make_tab_style(active)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", ArcaneTheme.make_tab_style(true))
	btn.add_theme_stylebox_override("pressed", ArcaneTheme.make_tab_style(true))
	btn.add_theme_color_override("font_color", ArcaneTheme.CYAN_MANA if active else ArcaneTheme.TEXT_MUTED)


func _refresh_pad_indicator() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_pad_dot.color = ArcaneTheme.GOLD_RUNE
		_pad_status.text = "KB"
	else:
		var double_in := InputHelper.has_potential_double_input()
		_pad_dot.color = ArcaneTheme.WARN_AMBER if double_in else ArcaneTheme.OK_GREEN
		var base_tag := "DS4" if GameSettings.get_effective_glyph_mode() == "playstation" else "PAD"
		_pad_status.text = base_tag + ("×2" if double_in else "")
		_pad_status.tooltip_text = "Two controllers detected (possible DS4Windows double input). Enable HidHide to hide the raw controller." if double_in else "Controller connected"


func _refresh_glyphs() -> void:
	_glyph_l1.text = InputHelper.get_glyph("menu_tab_prev")
	_glyph_r1.text = InputHelper.get_glyph("menu_tab_next")
	_prompt_bar.text = "[%s / %s] Switch Tab   •   [%s] Select   •   [%s] Cycle Finish (Garage)   •   [%s] Quick Save" % [
		InputHelper.get_glyph("menu_tab_prev"),
		InputHelper.get_glyph("menu_tab_next"),
		InputHelper.get_glyph("ui_confirm"),
		InputHelper.get_glyph("spell_cycle"),
		InputHelper.get_glyph("pause"),
	]
	_refresh_pad_indicator()


func _refresh_bonus_readouts() -> void:
	var pct := GameSettings.get_essence_bonus_percent()
	_bonus_pill.text = "+%d%% ESSENCE" % pct
	if _settings_bonus_lbl:
		_settings_bonus_lbl.text = "Live Assist Bonus: +%d%% (%.2fx)  •  AI: %s  •  Spells: %s" % [
			pct, GameSettings.get_essence_bonus_multiplier(), GameSettings.get_difficulty_name(),
			"ON" if GameSettings.spells_enabled else "OFF (Pure Race)"
		]
	if _pure_toggle_btn:
		_pure_toggle_btn.text = "SPELLS: ON  (Switch to Pure)" if GameSettings.spells_enabled else "PURE RACE: ON  (Spells OFF)"


func _show_toast(msg: String, color: Color = ArcaneTheme.CYAN_MANA) -> void:
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", color)
	var sb := ArcaneTheme.make_chamfer(Color(0.04, 0.08, 0.14, 0.94), color, 8, 2, 16, 10, -0.08)
	_toast_panel.add_theme_stylebox_override("panel", sb)
	_toast_panel.visible = true
	_toast_timer = 3.2


func _cycle_paint() -> void:
	var ids: Array[String] = []
	for p in PAINTS:
		ids.append(p["id"])
	var next_i := (ids.find(GameSettings.selected_paint_id) + 1) % ids.size()
	_apply_paint(PAINTS[next_i])
	UISound.play_select()


func _apply_paint(p: Dictionary) -> void:
	GameSettings.selected_paint_id = p["id"]
	_backdrop.apply_paint_preset(p["id"])
	if _paint_desc_lbl:
		_paint_desc_lbl.text = "%s — %s" % [p["label"], p["desc"]]


func _apply_car(c: Dictionary) -> void:
	GameSettings.selected_car_id = c["id"]
	_backdrop.apply_car_preset(c["id"])
	if _car_name_lbl:
		_car_name_lbl.text = "%s  •  %s" % [c["name"].to_upper(), c["cls"]]
	for stat_key in ["speed", "accel", "handling", "stunt", "armor"]:
		if _stat_bars.has(stat_key):
			var bar: ProgressBar = _stat_bars[stat_key]
			bar.value = float(c[stat_key])


func _label(txt: String, font_sz: int = 14, color: Color = ArcaneTheme.TEXT_BRIGHT) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", color)
	return l


func _build_ui() -> void:
	# Soft top & bottom gradient scrims so text stays ultra-legible over bright sky/sand
	var top_scrim := ColorRect.new()
	top_scrim.color = Color(0.03, 0.05, 0.09, 0.62)
	top_scrim.anchor_right = 1.0
	top_scrim.offset_bottom = 78.0
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_scrim)

	var bot_scrim := ColorRect.new()
	bot_scrim.color = Color(0.03, 0.05, 0.09, 0.66)
	bot_scrim.anchor_top = 1.0
	bot_scrim.anchor_right = 1.0
	bot_scrim.anchor_bottom = 1.0
	bot_scrim.offset_top = -44.0
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_scrim)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 28)
	root_margin.add_theme_constant_override("margin_right", 28)
	root_margin.add_theme_constant_override("margin_top", 16)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 12)
	root_margin.add_child(root_col)

	# --- TOP NAV BAR (horizontal tabs + L1/R1) ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	root_col.add_child(top_bar)

	var brand_box := VBoxContainer.new()
	brand_box.add_theme_constant_override("separation", -2)
	brand_box.add_child(_label("ARCANE RACER", 20, ArcaneTheme.CYAN_MANA))
	brand_box.add_child(_label("CANYON SHOWCASE  •  v0.2", 10, ArcaneTheme.GOLD_RUNE))
	top_bar.add_child(brand_box)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_l)

	_glyph_l1 = _make_glyph_chip("L1")
	top_bar.add_child(_glyph_l1)

	for i in TAB_NAMES.size():
		var btn := Button.new()
		btn.text = TAB_NAMES[i]
		btn.custom_minimum_size = Vector2(108, 38)
		btn.mouse_entered.connect(func(): UISound.play_hover())
		btn.pressed.connect(func(): _select_tab(i, true))
		_tab_buttons.append(btn)
		top_bar.add_child(btn)

	_glyph_r1 = _make_glyph_chip("R1")
	top_bar.add_child(_glyph_r1)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_r)

	var bonus_wrap := PanelContainer.new()
	bonus_wrap.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.06, 0.14, 0.22, 0.9), ArcaneTheme.GOLD_RUNE, 6, 1, 10, 6, -0.1))
	_bonus_pill = _label("+10% ESSENCE", 11, ArcaneTheme.GOLD_RUNE)
	bonus_wrap.add_child(_bonus_pill)
	top_bar.add_child(bonus_wrap)

	var stat_wrap := PanelContainer.new()
	stat_wrap.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.05, 0.08, 0.14, 0.85), ArcaneTheme.BORDER_DIM, 6, 1, 10, 6))
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 6)
	_pad_dot = ColorRect.new()
	_pad_dot.custom_minimum_size = Vector2(8, 8)
	_pad_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(_pad_dot)
	_pad_status = _label("DS4", 11, ArcaneTheme.TEXT_BRIGHT)
	sh.add_child(_pad_status)
	sh.add_child(_label("•", 11, ArcaneTheme.TEXT_MUTED))
	_fps_label = _label("60 FPS", 11, ArcaneTheme.CYAN_MANA)
	sh.add_child(_fps_label)
	stat_wrap.add_child(sh)
	top_bar.add_child(stat_wrap)

	# --- CONTENT STACK ---
	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_col.add_child(content)

	_pages.append(_build_play_page(content))
	_pages.append(_build_garage_page(content))
	_pages.append(_build_grimoire_page(content))
	_pages.append(_build_codex_page(content))
	_pages.append(_build_settings_page(content))

	# Toast overlay
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -260.0
	_toast_panel.offset_right = 260.0
	_toast_panel.offset_top = -94.0
	_toast_panel.offset_bottom = -50.0
	_toast_label = _label("", 13, ArcaneTheme.CYAN_MANA)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)
	add_child(_toast_panel)

	# --- BOTTOM GLYPH PROMPT BAR ---
	_prompt_bar = _label("", 12, ArcaneTheme.TEXT_MUTED)
	_prompt_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_col.add_child(_prompt_bar)


func _make_glyph_chip(txt: String) -> Label:
	var l := _label(txt, 11, ArcaneTheme.BG_OBSIDIAN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(30, 24)
	l.add_theme_stylebox_override("normal", ArcaneTheme.make_chamfer(ArcaneTheme.CYAN_MANA, ArcaneTheme.CYAN_MANA, 5, 0, 6, 2))
	return l


func _make_page_holder(parent: Control) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _make_mode_tile(title: String, subtitle: String, tag: String, accent: Color, on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(220, 112)
	b.add_theme_stylebox_override("normal", ArcaneTheme.make_card_style(accent, 0.84, -0.05))
	b.add_theme_stylebox_override("hover", ArcaneTheme.make_chamfer(ArcaneTheme.PANEL_HOVER, accent, 10, 2, 16, 14, -0.05))
	b.add_theme_stylebox_override("focus", ArcaneTheme.make_chamfer(ArcaneTheme.PANEL_HOVER, ArcaneTheme.GOLD_RUNE, 10, 2, 16, 14, -0.05))
	b.add_theme_stylebox_override("pressed", ArcaneTheme.make_chamfer(ArcaneTheme.PANEL_ACTIVE, accent, 10, 2, 16, 14, -0.05))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	var vm := MarginContainer.new()
	vm.set_anchors_preset(Control.PRESET_FULL_RECT)
	vm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vm.add_theme_constant_override("margin_left", 16)
	vm.add_theme_constant_override("margin_right", 14)
	vm.add_theme_constant_override("margin_top", 12)
	vm.add_theme_constant_override("margin_bottom", 12)
	vm.add_child(v)
	v.add_child(_label(tag, 10, accent))
	v.add_child(_label(title, 18, ArcaneTheme.TEXT_BRIGHT))
	var sub := _label(subtitle, 12, ArcaneTheme.TEXT_MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	b.add_child(vm)
	b.mouse_entered.connect(func(): UISound.play_hover())
	b.pressed.connect(on_press)
	return b


# --- PAGE 1: PLAY ---
func _build_play_page(parent: Control) -> Control:
	var page := _make_page_holder(parent)

	# Left-bottom hero stack keeps right side wide open for the Grand Canyon & car
	var col := VBoxContainer.new()
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_top = -318.0
	col.offset_right = 700.0
	col.add_theme_constant_override("separation", 12)
	page.add_child(col)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	head.add_child(_label("GRAND CANYON  •  SECTOR 01", 12, ArcaneTheme.GOLD_RUNE))
	head.add_child(_label("READY TO LAUNCH", 28, ArcaneTheme.TEXT_BRIGHT))
	col.add_child(head)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)

	grid.add_child(_make_mode_tile("QUICK RACE", "Red Rock Ridge • 3 Laps (Time Trial)", "DRIVE NOW", ArcaneTheme.CYAN_MANA, func():
		UISound.play_select()
		get_tree().change_scene_to_file("res://scenes/tracks/red_rock_ridge.tscn")
	))
	grid.add_child(_make_mode_tile("CUP SERIES", "Rookie → Pro → Elite Cups", "CHAMPIONSHIP", ArcaneTheme.GOLD_RUNE, func():
		UISound.play_select()
		_show_toast("Cup Series & AI rivals unlock in Step 4!", ArcaneTheme.GOLD_RUNE)
	))
	grid.add_child(_make_mode_tile("COMBAT MASH", "Spell eliminations & combo score", "ARENA COMBAT", ArcaneTheme.RUST_EMBER, func():
		UISound.play_select()
		_show_toast("Combat Mash unlocks once Spell Combat is wired in!", ArcaneTheme.RUST_EMBER)
	))

	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 14)
	col.add_child(lower)

	_pure_toggle_btn = Button.new()
	_pure_toggle_btn.custom_minimum_size = Vector2(260, 42)
	_pure_toggle_btn.pressed.connect(func():
		GameSettings.set_setting("assists", "spells_enabled", not GameSettings.spells_enabled)
		_refresh_bonus_readouts()
		UISound.play_select()
		_show_toast("Pure Race toggled — Spells %s" % ("ON" if GameSettings.spells_enabled else "OFF"), ArcaneTheme.OK_GREEN)
	)
	lower.add_child(_pure_toggle_btn)

	var diag_btn := Button.new()
	diag_btn.text = "DS4Windows Diagnostic"
	diag_btn.custom_minimum_size = Vector2(210, 42)
	diag_btn.pressed.connect(func():
		UISound.play_select()
		get_tree().change_scene_to_file("res://scenes/boot/controller_test.tscn")
	)
	lower.add_child(diag_btn)

	return page


# --- PAGE 2: GARAGE ---
func _build_garage_page(parent: Control) -> Control:
	var page := _make_page_holder(parent)

	# Compact left rail leaving the rotating 3D car unobstructed
	var left_card := PanelContainer.new()
	left_card.anchor_top = 0.0
	left_card.anchor_bottom = 1.0
	left_card.offset_top = 8.0
	left_card.offset_bottom = -8.0
	left_card.offset_right = 330.0
	left_card.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.CYAN_MANA, 0.84))
	page.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left_card.add_child(lv)

	lv.add_child(_label("VEHICLE BAY  •  TAB 2", 11, ArcaneTheme.GOLD_RUNE))
	_car_name_lbl = _label("AETHER INTERCEPTOR", 17, ArcaneTheme.TEXT_BRIGHT)
	lv.add_child(_car_name_lbl)

	for c in CARS:
		var b := Button.new()
		b.text = "%s   (%s)" % [c["name"], c["cls"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			_apply_car(c)
			UISound.play_select()
		)
		lv.add_child(b)

	lv.add_child(_label("BASE PERFORMANCE", 11, ArcaneTheme.GOLD_RUNE))
	for sk in [["speed", "Top Speed"], ["accel", "Acceleration"], ["handling", "Handling"], ["stunt", "Stunt Air"], ["armor", "Armor"]]:
		var row := HBoxContainer.new()
		var rl := _label(sk[1], 12, ArcaneTheme.TEXT_MUTED)
		rl.custom_minimum_size = Vector2(96, 0)
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 14)
		bar.show_percentage = false
		_stat_bars[sk[0]] = bar
		row.add_child(rl)
		row.add_child(bar)
		lv.add_child(row)

	lv.add_child(_label("MATERIAL & CHROME / RUST FINISH", 11, ArcaneTheme.GOLD_RUNE))
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 8)
	for p in PAINTS:
		var sb_btn := Button.new()
		sb_btn.custom_minimum_size = Vector2(46, 32)
		sb_btn.tooltip_text = p["label"]
		sb_btn.add_theme_stylebox_override("normal", ArcaneTheme.make_chamfer(p["swatch"], Color.WHITE, 6, 1, 2, 2))
		sb_btn.add_theme_stylebox_override("hover", ArcaneTheme.make_chamfer(p["swatch"], ArcaneTheme.GOLD_RUNE, 6, 2, 2, 2))
		sb_btn.pressed.connect(func():
			_apply_paint(p)
			UISound.play_select()
		)
		swatches.add_child(sb_btn)
	lv.add_child(swatches)

	_paint_desc_lbl = _label("", 12, ArcaneTheme.CYAN_MANA)
	_paint_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(_paint_desc_lbl)

	lv.add_child(_label("Tip: Drag mouse or tilt Right Stick to orbit car!", 11, ArcaneTheme.TEXT_MUTED))

	# Sync initial car & paint readout
	for c in CARS:
		if c["id"] == GameSettings.selected_car_id:
			_apply_car(c)
	for p in PAINTS:
		if p["id"] == GameSettings.selected_paint_id:
			_paint_desc_lbl.text = "%s — %s" % [p["label"], p["desc"]]

	return page


# --- PAGE 3: GRIMOIRE ---
func _build_grimoire_page(parent: Control) -> Control:
	var page := _make_page_holder(parent)

	var card := PanelContainer.new()
	card.offset_top = 8.0
	card.offset_right = 640.0
	card.offset_bottom = 520.0
	card.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.VIOLET_AETHER, 0.86))
	page.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	v.add_child(_label("GRIMOIRE LOADOUT  •  WATCH THE REAR SPELL ORB!", 12, ArcaneTheme.GOLD_RUNE))
	v.add_child(_label("PILOT SIGNATURE RELIC (1× CHARGE • L1)", 12, ArcaneTheme.CYAN_MANA))

	var rel_grid := GridContainer.new()
	rel_grid.columns = 2
	rel_grid.add_theme_constant_override("h_separation", 10)
	rel_grid.add_theme_constant_override("v_separation", 8)
	for r in RELICS:
		var rb := Button.new()
		rb.text = "%s\n%s" % [r["name"], r["desc"]]
		rb.custom_minimum_size = Vector2(0, 56)
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.add_theme_stylebox_override("normal", ArcaneTheme.make_chamfer(Color(0.07, 0.10, 0.18, 0.9), r["color"], 6, 1, 10, 6))
		rb.pressed.connect(func():
			GameSettings.selected_relic_id = r["id"]
			_backdrop.set_relic_orb_color(r["color"])
			UISound.play_select()
			_show_toast("Relic equipped: %s" % r["name"], r["color"])
		)
		rel_grid.add_child(rb)
	v.add_child(rel_grid)

	v.add_child(_label("PASSIVE RUNE MODS (PICK UP TO 3)", 12, ArcaneTheme.CYAN_MANA))
	var rune_grid := GridContainer.new()
	rune_grid.columns = 2
	rune_grid.add_theme_constant_override("h_separation", 10)
	rune_grid.add_theme_constant_override("v_separation", 6)
	for rn in RUNES:
		var chk := CheckButton.new()
		chk.text = "%s — %s" % [rn["name"], rn["desc"]]
		chk.button_pressed = rn["id"] in GameSettings.selected_runes
		chk.toggled.connect(func(on: bool):
			if on:
				if GameSettings.selected_runes.size() >= 3 and not (rn["id"] in GameSettings.selected_runes):
					chk.set_pressed_no_signal(false)
					UISound.play_error()
					_show_toast("Max 3 Rune Mods equipped! Uncheck one first.", ArcaneTheme.RUST_EMBER)
					return
				if not (rn["id"] in GameSettings.selected_runes):
					GameSettings.selected_runes.append(rn["id"])
			else:
				GameSettings.selected_runes.erase(rn["id"])
			UISound.play_select()
		)
		rune_grid.add_child(chk)
	v.add_child(rune_grid)

	v.add_child(_label("ACTIVE SPELL DECK (8 SLOTS)", 12, ArcaneTheme.CYAN_MANA))
	var deck_row := HFlowContainer.new()
	deck_row.add_theme_constant_override("h_separation", 8)
	deck_row.add_theme_constant_override("v_separation", 6)
	for sp in SPELLS:
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.08, 0.14, 0.24, 0.9), ArcaneTheme.BORDER_DIM, 6, 1, 10, 5))
		tag.add_child(_label(sp["name"], 11, ArcaneTheme.TEXT_BRIGHT))
		deck_row.add_child(tag)
	v.add_child(deck_row)

	return page


# --- PAGE 4: CODEX & MODIFIER CODES ---
func _build_codex_page(parent: Control) -> Control:
	var page := _make_page_holder(parent)

	var hbox := HBoxContainer.new()
	hbox.anchor_right = 1.0
	hbox.anchor_bottom = 1.0
	hbox.offset_top = 8.0
	hbox.offset_bottom = -8.0
	hbox.add_theme_constant_override("separation", 16)
	page.add_child(hbox)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.CYAN_MANA, 0.86))
	hbox.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(_label("SPELL COUNTERPLAY CODEX", 14, ArcaneTheme.GOLD_RUNE))
	lv.add_child(_label("Know what counters every spell and hazard at top speed.", 12, ArcaneTheme.TEXT_MUTED))

	for sp in SPELLS:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.06, 0.09, 0.16, 0.88), ArcaneTheme.BORDER_DIM, 5, 1, 10, 6))
		var rh := HBoxContainer.new()
		var n := _label(sp["name"], 13, ArcaneTheme.CYAN_MANA)
		n.custom_minimum_size = Vector2(180, 0)
		rh.add_child(n)
		rh.add_child(_label("Countered by:  %s" % sp["counter"], 12, ArcaneTheme.TEXT_BRIGHT))
		row.add_child(rh)
		lv.add_child(row)

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(360, 0)
	right.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.GOLD_RUNE, 0.86))
	hbox.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	rv.add_child(_label("MODIFIER & CHEAT CODES", 14, ArcaneTheme.GOLD_RUNE))
	rv.add_child(_label("Optional modifier codes. Try entering:\n• SUNSTORM  (Toggle dust-storm lighting)\n• GOLDCHROME  (Unlock gilded finish)\n• PURE  (Disable all spells)\n• LOWGRAV  (Flag low-gravity physics)", 12, ArcaneTheme.TEXT_MUTED))

	_codex_input = LineEdit.new()
	_codex_input.placeholder_text = "Type code (e.g. SUNSTORM)..."
	_codex_input.text_submitted.connect(func(_t): _submit_codex_code())
	rv.add_child(_codex_input)

	var apply_btn := Button.new()
	apply_btn.text = "Activate Code"
	apply_btn.pressed.connect(_submit_codex_code)
	rv.add_child(apply_btn)

	_mod_badge_lbl = _label("Active Modifiers: None", 12, ArcaneTheme.OK_GREEN)
	_mod_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_mod_badge_lbl)

	return page


func _submit_codex_code() -> void:
	var code := _codex_input.text.strip_edges().to_upper()
	_codex_input.text = ""
	match code:
		"SUNSTORM":
			_sunstorm_on = not _sunstorm_on
			_backdrop.set_sunstorm_mode(_sunstorm_on)
			UISound.play_save()
			_show_toast("SUNSTORM lighting %s!" % ("ENABLED" if _sunstorm_on else "OFF"), ArcaneTheme.GOLD_RUNE)
		"GOLDCHROME":
			_apply_paint(PAINTS[2])
			UISound.play_save()
			_show_toast("Gilded Solar finish equipped!", ArcaneTheme.GOLD_RUNE)
		"PURE":
			GameSettings.set_setting("assists", "spells_enabled", false)
			_refresh_bonus_readouts()
			UISound.play_save()
			_show_toast("PURE mode active — Spells OFF!", ArcaneTheme.OK_GREEN)
		"LOWGRAV":
			if not ("LOWGRAV" in GameSettings.active_modifiers):
				GameSettings.active_modifiers.append("LOWGRAV")
			UISound.play_save()
			_show_toast("LOWGRAV modifier queued for Step 3 racing!", ArcaneTheme.VIOLET_AETHER)
		_:
			UISound.play_error()
			_show_toast("Unknown code '%s'" % code, ArcaneTheme.RUST_EMBER)
	_mod_badge_lbl.text = "Active Modifiers: %s" % (", ".join(GameSettings.active_modifiers) if not GameSettings.active_modifiers.is_empty() else "None")


# --- PAGE 5: SETTINGS (Full 5 Sub-Tabs Wired Live!) ---
func _build_settings_page(parent: Control) -> Control:
	var page := _make_page_holder(parent)

	# Left-docked panel keeps the Hero Car visible on the right for live FOV / Fog / Preset checks!
	var card := PanelContainer.new()
	card.offset_top = 8.0
	card.offset_bottom = 532.0
	card.offset_right = 560.0
	card.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.CYAN_MANA, 0.88))
	page.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	card.add_child(outer)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(tabs)

	# 1) Controls
	var t_ctrl := VBoxContainer.new()
	t_ctrl.name = "Controls"
	t_ctrl.add_theme_constant_override("separation", 8)
	tabs.add_child(t_ctrl)

	var g_row := HBoxContainer.new()
	g_row.add_child(_label("Button Glyphs:", 13, ArcaneTheme.TEXT_MUTED))
	var g_opt := OptionButton.new()
	g_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var g_modes := ["playstation", "xbox", "keyboard", "auto"]
	for i in g_modes.size():
		g_opt.add_item(g_modes[i].capitalize(), i)
		if g_modes[i] == GameSettings.glyph_mode:
			g_opt.select(i)
	g_opt.item_selected.connect(func(idx: int):
		GameSettings.set_setting("controls", "glyph_mode", g_modes[idx])
		UISound.play_select())
	g_row.add_child(g_opt)
	t_ctrl.add_child(g_row)

	_add_slider(t_ctrl, "Inner Deadzone", 0.0, 0.30, 0.01, GameSettings.steer_deadzone_inside, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_deadzone_inside", v))
	_add_slider(t_ctrl, "Outer Deadzone", 0.70, 1.0, 0.01, GameSettings.steer_deadzone_outside, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_deadzone_outside", v))
	_add_slider(t_ctrl, "Steering Linearity", 0.10, 0.90, 0.05, GameSettings.steer_linearity, "%.2f", func(v):
		GameSettings.set_setting("controls", "steer_linearity", v))
	_add_slider(t_ctrl, "Vibration Strength", 0.0, 1.0, 0.05, GameSettings.vibration_strength, "%.2f", func(v):
		GameSettings.set_setting("controls", "vibration_strength", v))

	var c_bot := HBoxContainer.new()
	c_bot.add_theme_constant_override("separation", 12)
	_mini_stick_canvas = Control.new()
	_mini_stick_canvas.custom_minimum_size = Vector2(96, 96)
	_mini_stick_canvas.draw.connect(_draw_mini_stick)
	c_bot.add_child(_mini_stick_canvas)

	var c_btns := VBoxContainer.new()
	c_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_btns.add_theme_constant_override("separation", 6)
	var vib_test := Button.new()
	vib_test.text = "Test PS4 Vibration (Boost)"
	vib_test.pressed.connect(func(): InputHelper.rumble_boost())
	c_btns.add_child(vib_test)
	var open_diag := Button.new()
	open_diag.text = "Open Full Step 1 Diagnostic"
	open_diag.pressed.connect(func():
		UISound.play_select()
		get_tree().change_scene_to_file("res://scenes/boot/controller_test.tscn")
	)
	c_btns.add_child(open_diag)
	c_bot.add_child(c_btns)
	t_ctrl.add_child(c_bot)

	# 2) Assists
	var t_as := VBoxContainer.new()
	t_as.name = "Assists"
	t_as.add_theme_constant_override("separation", 8)
	tabs.add_child(t_as)

	var d_row := HBoxContainer.new()
	d_row.add_child(_label("AI Difficulty:", 13, ArcaneTheme.TEXT_MUTED))
	var d_opt := OptionButton.new()
	d_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in GameSettings.AI_DIFFICULTY_NAMES.size():
		d_opt.add_item("%s (+%d%%)" % [GameSettings.AI_DIFFICULTY_NAMES[i], GameSettings.AI_DIFFICULTY_BONUS[i]], i)
	d_opt.select(GameSettings.ai_difficulty)
	d_opt.item_selected.connect(func(idx: int):
		GameSettings.set_setting("assists", "ai_difficulty", idx)
		_refresh_bonus_readouts())
	d_row.add_child(d_opt)
	t_as.add_child(d_row)

	_add_check(t_as, "ABS Braking (Off: +10%)", GameSettings.abs_enabled, func(on):
		GameSettings.set_setting("assists", "abs_enabled", on); _refresh_bonus_readouts())
	_add_check(t_as, "Traction Control (Off: +15%)", GameSettings.traction_control, func(on):
		GameSettings.set_setting("assists", "traction_control", on); _refresh_bonus_readouts())
	_add_check(t_as, "Stability Control (Off: +10%)", GameSettings.stability_control, func(on):
		GameSettings.set_setting("assists", "stability_control", on); _refresh_bonus_readouts())
	_add_check(t_as, "Simulation Steering (On: +10%)", GameSettings.steering_mode == "simulation", func(on):
		GameSettings.set_setting("assists", "steering_mode", "simulation" if on else "standard"); _refresh_bonus_readouts())
	_add_check(t_as, "Manual Transmission (On: +15%)", GameSettings.transmission == "manual", func(on):
		GameSettings.set_setting("assists", "transmission", "manual" if on else "auto"); _refresh_bonus_readouts())
	_add_check(t_as, "Spells / Power-Ups Enabled", GameSettings.spells_enabled, func(on):
		GameSettings.set_setting("assists", "spells_enabled", on); _refresh_bonus_readouts())

	_settings_bonus_lbl = _label("", 12, ArcaneTheme.GOLD_RUNE)
	_settings_bonus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_as.add_child(_settings_bonus_lbl)

	# 3) HUD & Accessibility
	var t_hud := VBoxContainer.new()
	t_hud.name = "HUD"
	t_hud.add_theme_constant_override("separation", 8)
	tabs.add_child(t_hud)
	_add_check(t_hud, "Moving 3D Backgrounds (Toggle live!)", GameSettings.moving_backgrounds, func(on):
		GameSettings.set_setting("hud", "moving_backgrounds", on))
	_add_check(t_hud, "Proximity Radar (Blind Spot Warnings)", GameSettings.proximity_radar, func(on):
		GameSettings.set_setting("hud", "proximity_radar", on))
	_add_check(t_hud, "Show Sector Time Splits", GameSettings.show_time_splits, func(on):
		GameSettings.set_setting("hud", "show_time_splits", on))
	_add_slider(t_hud, "Offline Game Speed", 0.50, 1.00, 0.05, GameSettings.offline_game_speed, "%.2fx", func(v):
		GameSettings.set_setting("hud", "offline_game_speed", v))

	# 4) Video (Live updates CanyonBackdrop!)
	var t_vid := VBoxContainer.new()
	t_vid.name = "Video"
	t_vid.add_theme_constant_override("separation", 8)
	tabs.add_child(t_vid)

	var p_row := HBoxContainer.new()
	p_row.add_child(_label("Preset (Core Ultra 5):", 13, ArcaneTheme.TEXT_MUTED))
	var p_opt := OptionButton.new()
	p_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var presets := ["performance", "balanced", "quality"]
	for i in presets.size():
		p_opt.add_item(presets[i].capitalize(), i)
		if presets[i] == GameSettings.graphics_preset:
			p_opt.select(i)
	p_opt.item_selected.connect(func(idx: int):
		GameSettings.apply_preset(presets[idx])
		UISound.play_select()
		_show_toast("Preset applied: %s" % presets[idx].capitalize(), ArcaneTheme.CYAN_MANA))
	p_row.add_child(p_opt)
	t_vid.add_child(p_row)

	var gpu_info := _label("GPU: %s  |  %s (%s)" % [
		RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name()
	], 11, ArcaneTheme.TEXT_MUTED)
	gpu_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_vid.add_child(gpu_info)

	_add_check(t_vid, "VSync (Off avoids 30/15/12 FPS step-down)", GameSettings.vsync_mode != DisplayServer.VSYNC_DISABLED, func(on):
		GameSettings.set_setting("video", "vsync_mode", DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED))
	_add_check(t_vid, "Volumetric Fog (Canyon Dust Beams)", GameSettings.volumetric_fog_enabled, func(on):
		GameSettings.set_setting("video", "volumetric_fog_enabled", on))
	_add_check(t_vid, "Fullscreen", GameSettings.fullscreen, func(on):
		GameSettings.set_setting("video", "fullscreen", on))
	_add_slider(t_vid, "Camera FOV", 50.0, 90.0, 1.0, GameSettings.fov, "%.0f°", func(v):
		GameSettings.set_setting("video", "fov", v))
	_add_slider(t_vid, "3D Render Scale", 0.55, 1.00, 0.05, GameSettings.render_scale, "%.2f", func(v):
		GameSettings.set_setting("video", "render_scale", v))

	# 5) Audio
	var t_aud := VBoxContainer.new()
	t_aud.name = "Audio"
	t_aud.add_theme_constant_override("separation", 10)
	tabs.add_child(t_aud)
	_add_slider(t_aud, "Master Volume", 0.0, 1.0, 0.05, GameSettings.master_volume, "%.2f", func(v):
		GameSettings.set_setting("audio", "master_volume", v))
	_add_slider(t_aud, "Music Volume", 0.0, 1.0, 0.05, GameSettings.music_volume, "%.2f", func(v):
		GameSettings.set_setting("audio", "music_volume", v))
	_add_slider(t_aud, "SFX Volume (UI Synth)", 0.0, 1.0, 0.05, GameSettings.sfx_volume, "%.2f", func(v):
		GameSettings.set_setting("audio", "sfx_volume", v))
	_add_slider(t_aud, "Ambience Volume", 0.0, 1.0, 0.05, GameSettings.ambience_volume, "%.2f", func(v):
		GameSettings.set_setting("audio", "ambience_volume", v))

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	var save_b := Button.new()
	save_b.text = "Save Settings"
	save_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_b.pressed.connect(func():
		GameSettings.save_settings()
		UISound.play_save())
	var reset_b := Button.new()
	reset_b.text = "Reset Defaults"
	reset_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_b.pressed.connect(func():
		GameSettings.reset_defaults()
		UISound.play_back()
		get_tree().reload_current_scene())
	footer.add_child(save_b)
	footer.add_child(reset_b)
	outer.add_child(footer)

	return page


func _add_check(parent: VBoxContainer, txt: String, init: bool, on_toggle: Callable) -> void:
	var chk := CheckButton.new()
	chk.text = txt
	chk.button_pressed = init
	chk.toggled.connect(func(on: bool):
		on_toggle.call(on)
		UISound.play_select())
	parent.add_child(chk)


func _add_slider(parent: VBoxContainer, title: String, min_v: float, max_v: float, step_v: float, init: float, fmt: String, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lbl := _label(title, 12, ArcaneTheme.TEXT_MUTED)
	lbl.custom_minimum_size = Vector2(150, 0)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = init
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := _label(fmt % init, 12, ArcaneTheme.CYAN_MANA)
	val.custom_minimum_size = Vector2(48, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float):
		val.text = fmt % v
		on_change.call(v))
	row.add_child(lbl)
	row.add_child(s)
	row.add_child(val)
	parent.add_child(row)


func _draw_mini_stick() -> void:
	var sz := _mini_stick_canvas.size
	var c := sz * 0.5
	var r := minf(sz.x, sz.y) * 0.44
	_mini_stick_canvas.draw_circle(c, r, Color("0A101D"))
	_mini_stick_canvas.draw_arc(c, r * GameSettings.steer_deadzone_inside, 0.0, TAU, 24, ArcaneTheme.RUST_EMBER, 1.5)
	_mini_stick_canvas.draw_arc(c, r, 0.0, TAU, 36, ArcaneTheme.BORDER_DIM, 1.5)
	_mini_stick_canvas.draw_circle(c + _raw_stick * r, 4.0, Color("6B7C99"))
	_mini_stick_canvas.draw_circle(c + _curved_stick * r, 5.5, ArcaneTheme.CYAN_MANA)
