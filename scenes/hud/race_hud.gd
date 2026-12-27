extends CanvasLayer
## Arcane Racer — Step 3 Race HUD
## Displays lap/checkpoints, race timer, sector split deltas, live Path3D minimap,
## speedometer + boost mana bar, dynamic controller glyphs, countdown, wrong-way,
## pause menu, and finish summary card.

signal resume_requested()
signal restart_requested()
signal respawn_requested()
signal menu_requested()

var _root: Control
var _lap_lbl: Label
var _cp_lbl: Label
var _time_lbl: Label
var _best_lbl: Label
var _split_lbl: Label
var _split_timer: float = 0.0
var _fps_lbl: Label
var _glyph_lbl: Label
var _speed_lbl: Label
var _gear_lbl: Label
var _boost_bar: ProgressBar
var _drift_lbl: Label
var _cam_lbl: Label
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _wrong_way_panel: PanelContainer
var _minimap: Control

var _pause_overlay: ColorRect
var _finish_overlay: ColorRect
var _finish_stats_lbl: Label
var _resume_btn: Button
var _race_again_btn: Button

var _map_points: PackedVector2Array = PackedVector2Array()
var _map_elev: PackedFloat32Array = PackedFloat32Array()
var _map_bounds: Rect2 = Rect2(0, 0, 1, 1)
var _player_map_pos: Vector2 = Vector2.ZERO
var _player_map_heading: float = 0.0
var _next_cp_map_pos: Vector2 = Vector2.ZERO
var _boost_pad_map_pts: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	_build_ui()
	_refresh_glyph_bar()
	GameSettings.glyph_mode_changed.connect(func(_m): _refresh_glyph_bar())
	InputHelper.active_device_changed.connect(func(_d): _refresh_glyph_bar())


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	if _fps_lbl:
		var fps_val: int = int(Engine.get_frames_per_second())
		var ms_val: float = (1000.0 / float(max(fps_val, 1))) if fps_val > 0 else 0.0
		var tag: String = "PERF" if GameSettings.graphics_preset == "performance" else ("QUAL" if GameSettings.graphics_preset == "quality" else "BAL")
		_fps_lbl.text = "%d FPS (%.1f ms) · %s" % [fps_val, ms_val, tag]
	if _split_timer > 0.0:
		_split_timer -= real_dt
		if _split_timer <= 0.0 and _split_lbl:
			_split_lbl.visible = false
	if _banner_timer > 0.0:
		_banner_timer -= real_dt
		if _banner_timer <= 0.0 and _banner_lbl:
			_banner_lbl.visible = false


func setup_minimap(world_pts: Array[Vector3], boost_pts: Array[Vector3]) -> void:
	_map_points.clear()
	_map_elev.clear()
	_boost_pad_map_pts.clear()
	if world_pts.is_empty():
		return
	var min_x: float = world_pts[0].x
	var max_x: float = world_pts[0].x
	var min_z: float = world_pts[0].z
	var max_z: float = world_pts[0].z
	var min_y: float = world_pts[0].y
	var max_y: float = world_pts[0].y
	for p in world_pts:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	_map_bounds = Rect2(min_x, min_z, maxf(max_x - min_x, 1.0), maxf(max_z - min_z, 1.0))
	var span_y: float = maxf(max_y - min_y, 1.0)
	for p in world_pts:
		_map_points.append(Vector2(p.x, p.z))
		_map_elev.append((p.y - min_y) / span_y)
	for bp in boost_pts:
		_boost_pad_map_pts.append(Vector2(bp.x, bp.z))
	if _minimap:
		_minimap.queue_redraw()


func update_telemetry(
	lap: int, total_laps: int, cp: int, total_cps: int,
	race_time: float, best_lap: float,
	speed_kmh: float, gear: String, boost_mana: float,
	is_boosting: bool, is_drifting: bool, active_drift: float,
	cam_name: String, wrong_way: bool,
	player_world: Vector3, player_fwd: Vector3, next_cp_world: Vector3
) -> void:
	_lap_lbl.text = "LAP %d / %d" % [clampi(lap, 1, total_laps), total_laps]
	_cp_lbl.text = "CHECKPOINT %d / %d" % [cp, total_cps]
	_time_lbl.text = _fmt_time(race_time)
	_best_lbl.text = "BEST %s" % (_fmt_time(best_lap) if best_lap > 0.0 else "--:--.--")
	_speed_lbl.text = "%03d" % int(roundf(speed_kmh))
	_gear_lbl.text = gear
	_boost_bar.value = boost_mana
	_cam_lbl.text = cam_name
	_wrong_way_panel.visible = wrong_way

	var fill_sb := _boost_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill_sb:
		fill_sb.bg_color = ArcaneTheme.GOLD_RUNE if is_boosting else ArcaneTheme.CYAN_MANA

	if is_drifting and active_drift > 5.0:
		_drift_lbl.visible = true
		_drift_lbl.text = "DRIFT +%.0f  (MANA CHARGING)" % active_drift
	else:
		_drift_lbl.visible = false

	_player_map_pos = Vector2(player_world.x, player_world.z)
	_player_map_heading = atan2(player_fwd.x, player_fwd.z)
	_next_cp_map_pos = Vector2(next_cp_world.x, next_cp_world.z)
	if _minimap:
		_minimap.queue_redraw()


func show_banner(text: String, color: Color, duration: float = 1.4) -> void:
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", color)
	_banner_lbl.visible = true
	_banner_timer = duration


func show_sector_split(sector_idx: int, sector_time: float) -> void:
	if not GameSettings.show_time_splits:
		return
	_split_lbl.text = "S%d  %s" % [sector_idx, _fmt_time(sector_time)]
	_split_lbl.visible = true
	_split_timer = 2.6


func set_paused(paused: bool) -> void:
	_pause_overlay.visible = paused
	if paused and _resume_btn:
		_resume_btn.grab_focus()


func show_finish(total_time: float, best_lap: float, max_kmh: float, drift_pts: float) -> void:
	var bonus_pct: int = GameSettings.get_essence_bonus_percent()
	_finish_stats_lbl.text = (
		"TOTAL TIME:   %s\n" +
		"BEST LAP:     %s\n" +
		"TOP SPEED:    %d KM/H\n" +
		"DRIFT SCORE:  %.0f\n" +
		"DIFFICULTY:   %s (+%d%% Essence)"
	) % [
		_fmt_time(total_time),
		_fmt_time(best_lap),
		int(roundf(max_kmh)),
		drift_pts,
		GameSettings.get_difficulty_name(),
		bonus_pct,
	]
	_finish_overlay.visible = true
	if _race_again_btn:
		_race_again_btn.grab_focus()


func _refresh_glyph_bar() -> void:
	if _glyph_lbl == null:
		return
	var g_gas: String = InputHelper.get_glyph("accelerate")
	var g_brk: String = InputHelper.get_glyph("brake")
	var g_drf: String = InputHelper.get_glyph("handbrake")
	var g_bst: String = InputHelper.get_glyph("boost_stunt")
	var g_cam: String = InputHelper.get_glyph("camera_switch")
	var g_pau: String = InputHelper.get_glyph("pause")
	_glyph_lbl.text = "[%s] Gas  [%s] Brake  [%s] Drift  [%s] Boost  [%s] Cam  [R/△] Reset  [%s] Pause" % [
		g_gas, g_brk, g_drf, g_bst, g_cam, g_pau
	]


func _build_ui() -> void:
	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.theme = ArcaneTheme.create_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- Top-Left: Lap / Checkpoints / Timer ---
	var tl := PanelContainer.new()
	tl.position = Vector2(20, 18)
	tl.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.04, 0.06, 0.11, 0.84), ArcaneTheme.BORDER_DIM, 8, 1, 14, 10))
	_root.add_child(tl)
	var tlv := VBoxContainer.new()
	tlv.add_theme_constant_override("separation", 2)
	tl.add_child(tlv)
	_lap_lbl = _lbl("LAP 1 / 3", 20, ArcaneTheme.CYAN_MANA)
	tlv.add_child(_lap_lbl)
	_cp_lbl = _lbl("CHECKPOINT 0 / 12", 11, ArcaneTheme.TEXT_MUTED)
	tlv.add_child(_cp_lbl)
	_time_lbl = _lbl("00:00.00", 22, ArcaneTheme.TEXT_BRIGHT)
	tlv.add_child(_time_lbl)
	_best_lbl = _lbl("BEST --:--.--", 11, ArcaneTheme.GOLD_RUNE)
	tlv.add_child(_best_lbl)
	_split_lbl = _lbl("", 13, ArcaneTheme.OK_GREEN)
	_split_lbl.visible = false
	tlv.add_child(_split_lbl)

	# --- Top-Right: FPS & Controls ---
	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -220.0
	tr.offset_top = 18.0
	tr.offset_right = -20.0
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 6)
	_root.add_child(tr)

	var fps_box := PanelContainer.new()
	fps_box.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.04, 0.06, 0.11, 0.84), ArcaneTheme.BORDER_DIM, 6, 1, 10, 6))
	_fps_lbl = _lbl("60 FPS · BAL", 11, ArcaneTheme.CYAN_MANA)
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_box.add_child(_fps_lbl)
	tr.add_child(fps_box)

	var cam_box := PanelContainer.new()
	cam_box.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.04, 0.06, 0.11, 0.72), ArcaneTheme.BORDER_DIM, 6, 1, 10, 4))
	_cam_lbl = _lbl("CHASE", 11, ArcaneTheme.TEXT_MUTED)
	_cam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cam_box.add_child(_cam_lbl)
	tr.add_child(cam_box)

	# --- Bottom-Left: Live Path3D Track Minimap ---
	var mm_wrap := PanelContainer.new()
	mm_wrap.anchor_top = 1.0
	mm_wrap.anchor_bottom = 1.0
	mm_wrap.offset_left = 20.0
	mm_wrap.offset_top = -196.0
	mm_wrap.offset_right = 196.0
	mm_wrap.offset_bottom = -44.0
	mm_wrap.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.03, 0.05, 0.10, 0.78), ArcaneTheme.BORDER_DIM, 8, 1, 8, 8))
	_root.add_child(mm_wrap)
	_minimap = Control.new()
	_minimap.custom_minimum_size = Vector2(160, 136)
	_minimap.draw.connect(_draw_minimap)
	mm_wrap.add_child(_minimap)

	# --- Bottom-Right: Speed / Gear / Boost Mana ---
	var br := PanelContainer.new()
	br.anchor_left = 1.0
	br.anchor_top = 1.0
	br.anchor_right = 1.0
	br.anchor_bottom = 1.0
	br.offset_left = -260.0
	br.offset_top = -158.0
	br.offset_right = -20.0
	br.offset_bottom = -44.0
	br.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.04, 0.06, 0.11, 0.85), ArcaneTheme.CYAN_MANA, 10, 2, 16, 10))
	_root.add_child(br)
	var brv := VBoxContainer.new()
	brv.add_theme_constant_override("separation", 4)
	br.add_child(brv)

	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 8)
	_speed_lbl = _lbl("000", 42, ArcaneTheme.TEXT_BRIGHT)
	spd_row.add_child(_speed_lbl)
	var unit_col := VBoxContainer.new()
	unit_col.alignment = BoxContainer.ALIGNMENT_CENTER
	unit_col.add_child(_lbl("KM/H", 11, ArcaneTheme.TEXT_MUTED))
	_gear_lbl = _lbl("1", 18, ArcaneTheme.GOLD_RUNE)
	unit_col.add_child(_gear_lbl)
	spd_row.add_child(unit_col)
	brv.add_child(spd_row)

	brv.add_child(_lbl("BOOST MANA", 10, ArcaneTheme.CYAN_MANA))
	_boost_bar = ProgressBar.new()
	_boost_bar.min_value = 0.0
	_boost_bar.max_value = 100.0
	_boost_bar.value = 65.0
	_boost_bar.show_percentage = false
	_boost_bar.custom_minimum_size = Vector2(204, 14)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.06, 0.09, 0.16, 0.9)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = ArcaneTheme.CYAN_MANA
	_boost_bar.add_theme_stylebox_override("background", bg_sb)
	_boost_bar.add_theme_stylebox_override("fill", fill_sb)
	brv.add_child(_boost_bar)

	_drift_lbl = _lbl("", 12, ArcaneTheme.GOLD_RUNE)
	_drift_lbl.visible = false
	brv.add_child(_drift_lbl)

	# --- Bottom Prompt Strip ---
	var pstrip := PanelContainer.new()
	pstrip.anchor_top = 1.0
	pstrip.anchor_bottom = 1.0
	pstrip.anchor_right = 1.0
	pstrip.offset_top = -32.0
	pstrip.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.03, 0.05, 0.09, 0.86), ArcaneTheme.BORDER_DIM, 0, 1, 14, 4))
	_glyph_lbl = _lbl("", 11, ArcaneTheme.TEXT_MUTED)
	_glyph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pstrip.add_child(_glyph_lbl)
	_root.add_child(pstrip)

	# --- Center Banner (3-2-1-GO, Lap, Boost) ---
	_banner_lbl = _lbl("", 58, ArcaneTheme.GOLD_RUNE)
	_banner_lbl.anchor_left = 0.0
	_banner_lbl.anchor_right = 1.0
	_banner_lbl.anchor_top = 0.22
	_banner_lbl.anchor_bottom = 0.42
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.95))
	_banner_lbl.add_theme_constant_override("outline_size", 8)
	_banner_lbl.visible = false
	_root.add_child(_banner_lbl)

	# --- Wrong Way Warning ---
	_wrong_way_panel = PanelContainer.new()
	_wrong_way_panel.anchor_left = 0.5
	_wrong_way_panel.anchor_right = 0.5
	_wrong_way_panel.offset_left = -120.0
	_wrong_way_panel.offset_right = 120.0
	_wrong_way_panel.offset_top = 34.0
	_wrong_way_panel.add_theme_stylebox_override("panel", ArcaneTheme.make_chamfer(Color(0.45, 0.08, 0.04, 0.92), ArcaneTheme.RUST_EMBER, 8, 2, 16, 8))
	var ww_lbl := _lbl("WRONG WAY  •  TURN AROUND", 15, ArcaneTheme.TEXT_BRIGHT)
	ww_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_way_panel.add_child(ww_lbl)
	_wrong_way_panel.visible = false
	_root.add_child(_wrong_way_panel)

	# --- Pause Overlay ---
	_pause_overlay = ColorRect.new()
	_pause_overlay.anchor_right = 1.0
	_pause_overlay.anchor_bottom = 1.0
	_pause_overlay.color = Color(0.02, 0.03, 0.06, 0.72)
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)
	var pcard := PanelContainer.new()
	pcard.anchor_left = 0.5
	pcard.anchor_right = 0.5
	pcard.anchor_top = 0.5
	pcard.anchor_bottom = 0.5
	pcard.offset_left = -170.0
	pcard.offset_right = 170.0
	pcard.offset_top = -155.0
	pcard.offset_bottom = 155.0
	pcard.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.CYAN_MANA, 0.96))
	_pause_overlay.add_child(pcard)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pcard.add_child(pv)
	var pt := _lbl("PAUSED", 26, ArcaneTheme.CYAN_MANA)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	_resume_btn = _mk_btn("Resume Race", func(): resume_requested.emit())
	pv.add_child(_resume_btn)
	pv.add_child(_mk_btn("Reset Car to Checkpoint", func(): respawn_requested.emit()))
	pv.add_child(_mk_btn("Restart Race", func(): restart_requested.emit()))
	pv.add_child(_mk_btn("Main Menu", func(): menu_requested.emit()))

	# --- Finish Overlay ---
	_finish_overlay = ColorRect.new()
	_finish_overlay.anchor_right = 1.0
	_finish_overlay.anchor_bottom = 1.0
	_finish_overlay.color = Color(0.02, 0.03, 0.06, 0.78)
	_finish_overlay.visible = false
	_root.add_child(_finish_overlay)
	var fcard := PanelContainer.new()
	fcard.anchor_left = 0.5
	fcard.anchor_right = 0.5
	fcard.anchor_top = 0.5
	fcard.anchor_bottom = 0.5
	fcard.offset_left = -220.0
	fcard.offset_right = 220.0
	fcard.offset_top = -175.0
	fcard.offset_bottom = 175.0
	fcard.add_theme_stylebox_override("panel", ArcaneTheme.make_card_style(ArcaneTheme.GOLD_RUNE, 0.96))
	_finish_overlay.add_child(fcard)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 12)
	fcard.add_child(fv)
	var ft := _lbl("FINISH  •  RED ROCK RIDGE", 22, ArcaneTheme.GOLD_RUNE)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(ft)
	_finish_stats_lbl = _lbl("", 15, ArcaneTheme.TEXT_BRIGHT)
	fv.add_child(_finish_stats_lbl)
	_race_again_btn = _mk_btn("Race Again", func(): restart_requested.emit())
	fv.add_child(_race_again_btn)
	fv.add_child(_mk_btn("Back to Main Menu", func(): menu_requested.emit()))


func _draw_minimap() -> void:
	if _map_points.size() < 2:
		return
	var sz: Vector2 = _minimap.size
	var pad: float = 12.0
	var avail_w: float = maxf(sz.x - pad * 2.0, 1.0)
	var avail_h: float = maxf(sz.y - pad * 2.0, 1.0)
	var scale_f: float = minf(avail_w / _map_bounds.size.x, avail_h / _map_bounds.size.y)
	var offset_x: float = pad + (avail_w - _map_bounds.size.x * scale_f) * 0.5
	var offset_y: float = pad + (avail_h - _map_bounds.size.y * scale_f) * 0.5

	var n: int = _map_points.size()
	for i in n:
		var a_w: Vector2 = _map_points[i]
		var b_w: Vector2 = _map_points[(i + 1) % n]
		var a := Vector2(offset_x + (a_w.x - _map_bounds.position.x) * scale_f, offset_y + (a_w.y - _map_bounds.position.y) * scale_f)
		var b := Vector2(offset_x + (b_w.x - _map_bounds.position.x) * scale_f, offset_y + (b_w.y - _map_bounds.position.y) * scale_f)
		var elev: float = _map_elev[i]
		var col: Color = Color(0.32, 0.44, 0.62, 0.9).lerp(Color("FF9F1C"), elev * 0.65)
		_minimap.draw_line(a, b, col, 4.0, true)

	# Boost pad cyan dots
	for bp in _boost_pad_map_pts:
		var p := Vector2(offset_x + (bp.x - _map_bounds.position.x) * scale_f, offset_y + (bp.y - _map_bounds.position.y) * scale_f)
		_minimap.draw_circle(p, 3.0, ArcaneTheme.CYAN_MANA)

	# Next active checkpoint pulsing gold ring
	var cp_p := Vector2(offset_x + (_next_cp_map_pos.x - _map_bounds.position.x) * scale_f, offset_y + (_next_cp_map_pos.y - _map_bounds.position.y) * scale_f)
	_minimap.draw_circle(cp_p, 5.2, ArcaneTheme.GOLD_RUNE)

	# Player arrow
	var pl := Vector2(offset_x + (_player_map_pos.x - _map_bounds.position.x) * scale_f, offset_y + (_player_map_pos.y - _map_bounds.position.y) * scale_f)
	var dir := Vector2(sin(_player_map_heading), cos(_player_map_heading))
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([pl + dir * 7.5, pl - dir * 5.0 + side * 4.5, pl - dir * 5.0 - side * 4.5])
	_minimap.draw_colored_polygon(tri, ArcaneTheme.TEXT_BRIGHT)


func _fmt_time(sec: float) -> String:
	var s: float = maxf(sec, 0.0)
	var mins: int = int(floorf(s / 60.0))
	var rem: float = s - float(mins) * 60.0
	var whole: int = int(floorf(rem))
	var cs: int = int(floorf((rem - float(whole)) * 100.0))
	return "%02d:%02d.%02d" % [mins, whole, cs]


func _lbl(txt: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _mk_btn(txt: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(func():
		UISound.play_select()
		on_press.call())
	return b
