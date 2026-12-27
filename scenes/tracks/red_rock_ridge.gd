extends Node3D
## Arcane Racer — Step 3 Playable Canyon Track: Red Rock Ridge
## Closed hilly banked Path3D circuit built as ONE continuous ConcavePolygonShape3D
## road mesh (zero Jolt seam bumps), low-friction smooth guard walls, iGPU-friendly
## baked-texture canyon terrain & MultiMesh spires, sequential 3D checkpoint gates,
## boost pads, chase/wide/hood camera rig, countdown, lap timing, and finish screen.

const CANYON_SHADER_PATH: String = "res://shaders/terrain/canyon_sand.gdshader"
const ROAD_SHADER_PATH: String = "res://shaders/terrain/canyon_road.gdshader"
const BANNER_SHADER_PATH: String = "res://shaders/vfx/banner_sss.gdshader"
const CAR_SCENE_PATH: String = "res://scenes/vehicles/arcane_car.tscn"

const ROAD_HALF_WIDTH: float = 9.5
const WALL_HEIGHT: float = 2.6
const TRACK_SEGMENTS: int = 240
const TOTAL_LAPS: int = 3
const CHECKPOINT_COUNT: int = 12
const CAM_NAMES: Array[String] = ["CHASE", "WIDE CHASE", "HOOD CAM"]

# Control points for closed hilly clockwise canyon loop (~1,250 m, 26 m elevation span)
const CONTROL_POINTS: Array[Vector3] = [
	Vector3(   0.0,   0.0,    0.0),   # Start/Finish straight (heading -Z)
	Vector3(   0.0,   0.0, -105.0),   # Main straightaway
	Vector3(  52.0,   7.0, -205.0),   # Climbing right sweeper
	Vector3( 162.0,  17.0, -230.0),   # High mesa ascent
	Vector3( 272.0,  22.0, -165.0),   # Ridge overlook apex
	Vector3( 310.0,  10.0,  -45.0),   # Fast downhill chute
	Vector3( 265.0,  -3.5,   80.0),   # Canyon basin compression
	Vector3( 178.0,  -1.0,  172.0),   # Basin sweep south
	Vector3(  78.0,   7.5,  210.0),   # Crest hill (airtime zone!)
	Vector3( -12.0,   4.0,  172.0),   # Sweeping west->north return
	Vector3(  -6.0,   0.6,   96.0),   # Straightening cleanly onto start line
]

@onready var _hud := $RaceHUD

var _path: Path3D
var _curve: Curve3D
var _track_len: float = 1200.0
var _sample_frames: Array[Transform3D] = []
var _sample_pos: Array[Vector3] = []

var _env: Environment
var _sun: DirectionalLight3D
var _detail_tex: ImageTexture
var _normal_tex: ImageTexture
var _canyon_shader: Shader
var _road_shader: Shader
var _banner_shader: Shader
var _car_scene: PackedScene
var _banner_mats: Array[ShaderMaterial] = []
var _dust_particles: GPUParticles3D

var _car: RigidBody3D
var _cam: Camera3D
var _cam_mode: int = 0
var _cam_current_pos: Vector3 = Vector3.ZERO
var _cam_current_look: Vector3 = Vector3.ZERO

var _cp_frames: Array[Transform3D] = []
var _cp_beacon: Node3D
var _boost_pads: Array[Dictionary] = []

# Race state
enum State { COUNTDOWN, RACING, FINISHED }
var _state: int = State.COUNTDOWN
var _countdown_timer: float = 3.2
var _last_countdown_int: int = 4
var _race_time: float = 0.0
var _lap_start_time: float = 0.0
var _sector_start_time: float = 0.0
var _best_lap_time: float = 0.0
var _current_lap: int = 1
var _next_cp_idx: int = 1 # CP 0 is start/finish line; first gate ahead is CP 1
var _last_passed_cp_idx: int = 0
var _wrong_way_timer: float = 0.0
var _off_track_timer: float = 0.0
var _paused: bool = false
var _last_cam_switch_ms: int = 0
var _last_reset_ms: int = 0
var _last_pause_ms: int = 0
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	add_child(_sfx_player)

	_ensure_textures()
	_canyon_shader = _load_shader(CANYON_SHADER_PATH)
	_road_shader = _load_shader(ROAD_SHADER_PATH)
	_banner_shader = _load_shader(BANNER_SHADER_PATH)
	_car_scene = _load_car_scene(CAR_SCENE_PATH)

	_build_environment()
	if _env != null and _sun != null:
		var _we_step4 := WorldEnvironment.new()
		_we_step4.environment = _env
		Step4GraphicsRig.apply_environment_rig(_we_step4, _sun, GameSettings.volumetric_fog_enabled)
		_env = _we_step4.environment
	_build_spline()
	_build_road_and_walls()
	_build_canyon_terrain()
	_build_rock_spires_multimesh()
	_build_start_gantry()
	_build_banners()
	_build_boost_pads()
	_build_checkpoints()
	_build_dust_particles()
	_spawn_car_and_camera()
	_wire_hud()

	GameSettings.video_settings_applied.connect(_apply_video_settings)
	_apply_video_settings()
	if GameSettings.active_modifiers.has("SUNSTORM"):
		_apply_sunstorm(true)

	_start_race_state()


func _load_shader(path: String) -> Shader:
	if ResourceLoader.exists(path, "Shader"):
		var res: Resource = ResourceLoader.load(path, "Shader")
		if res is Shader:
			return res as Shader
	if FileAccess.file_exists(path):
		var src: String = FileAccess.get_file_as_string(path)
		if src.begins_with("\ufeff"):
			src = src.substr(1)
		if not src.is_empty():
			var shader := Shader.new()
			shader.code = src
			return shader
	push_error("Could not load shader: %s" % path)
	return null


func _load_car_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path, "PackedScene"):
		var res: Resource = ResourceLoader.load(path, "PackedScene")
		if res is PackedScene:
			return res as PackedScene
		push_error("Expected PackedScene for %s, got %s" % [path, res.get_class() if res != null else "null"])
		return null
	if FileAccess.file_exists(path):
		var raw_res: Resource = ResourceLoader.load(path)
		var cls: String = raw_res.get_class() if raw_res != null else "null"
		var head: String = FileAccess.get_file_as_string(path).left(40)
		push_error("Godot did not recognize %s as PackedScene (loaded as: %s). Header: %s" % [path, cls, head])
	else:
		push_error("Car scene file not found: %s" % path)
	return null


func _process(delta: float) -> void:
	if _paused or _car == null:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)

	if _state == State.COUNTDOWN:
		_countdown_timer -= real_dt
		var step_i: int = int(ceilf(_countdown_timer))
		if step_i < _last_countdown_int and step_i >= 1:
			_last_countdown_int = step_i
			_hud.show_banner(str(step_i), ArcaneTheme.GOLD_RUNE, 0.92)
			_play_chime(440.0 + float(3 - step_i) * 65.0, 0.14, 0.25)
			InputHelper.rumble_ui_tick()
		elif _countdown_timer <= 0.0:
			_state = State.RACING
			_car.controls_enabled = true
			_hud.show_banner("GO!", ArcaneTheme.OK_GREEN, 0.9)
			_play_chime(880.0, 0.28, 0.32)
			InputHelper.rumble_boost()
	elif _state == State.RACING:
		_race_time += delta
		_check_checkpoints()
		_check_boost_pads()
		_check_wrong_way_and_bounds(delta)

	_update_camera(real_dt)
	_push_hud()


func _input(event: InputEvent) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if event.is_action_pressed("pause", false) and not event.is_echo():
		if (now_ms - _last_pause_ms) > 220 and _state != State.FINISHED:
			_last_pause_ms = now_ms
			_toggle_pause()
			get_viewport().set_input_as_handled()
	elif _paused:
		return
	elif event.is_action_pressed("camera_switch", false) and not event.is_echo():
		if (now_ms - _last_cam_switch_ms) > 220:
			_last_cam_switch_ms = now_ms
			_cam_mode = (_cam_mode + 1) % CAM_NAMES.size()
			UISound.play_tab()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("spell_cycle", false) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_R or (event as InputEventKey).keycode == KEY_BACKSPACE)):
		if _state == State.RACING and (now_ms - _last_reset_ms) > 350:
			_last_reset_ms = now_ms
			_respawn_at_checkpoint(_last_passed_cp_idx)
			get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	_hud.set_paused(_paused)


func _start_race_state() -> void:
	if _car == null:
		return
	_state = State.COUNTDOWN
	_countdown_timer = 3.2
	_last_countdown_int = 4
	_race_time = 0.0
	_lap_start_time = 0.0
	_sector_start_time = 0.0
	_best_lap_time = 0.0
	_current_lap = 1
	_next_cp_idx = 1 # CP 0 is start/finish line; first gate ahead is CP 1
	_last_passed_cp_idx = 0
	_wrong_way_timer = 0.0
	_off_track_timer = 0.0
	_car.controls_enabled = false
	_car.boost_mana = 65.0
	_car.drift_score = 0.0
	_car.max_speed_kmh = 0.0
	_respawn_at_checkpoint(0)
	_place_cp_beacon(_next_cp_idx)
	_hud.show_banner("3", ArcaneTheme.GOLD_RUNE, 0.92)
	_last_countdown_int = 3
	_play_chime(440.0, 0.14, 0.25)


func _restart_race() -> void:
	_paused = false
	get_tree().paused = false
	_hud.set_paused(false)
	get_tree().reload_current_scene()


func _respawn_at_checkpoint(cp_idx: int) -> void:
	if _car == null or _cp_frames.is_empty():
		return
	var safe_i: int = posmod(cp_idx, _cp_frames.size())
	var xf: Transform3D = _cp_frames[safe_i]
	xf.origin += xf.basis.y * 0.92
	_car.request_reset(xf)
	_wrong_way_timer = 0.0
	_off_track_timer = 0.0
	_cam_current_pos = xf.origin + xf.basis.z * 7.8 + Vector3.UP * 3.2
	_cam_current_look = xf.origin - xf.basis.z * 8.0 + Vector3.UP * 1.1
	if _cam != null:
		_cam.global_position = _cam_current_pos
		_cam.look_at(_cam_current_look, Vector3.UP)


func _check_checkpoints() -> void:
	if _car == null or _cp_frames.is_empty():
		return
	var cp_xf: Transform3D = _cp_frames[_next_cp_idx]
	var local_pos: Vector3 = cp_xf.affine_inverse() * _car.global_position
	# Wide 3D box check honors hills, banking, and airborne jumps cleanly!
	if absf(local_pos.x) <= (ROAD_HALF_WIDTH + 4.5) and absf(local_pos.y) <= 10.0 and absf(local_pos.z) <= 12.0:
		_last_passed_cp_idx = _next_cp_idx
		# Sector split popup every 4 checkpoints
		if _next_cp_idx == 4 or _next_cp_idx == 8:
			var sector_num: int = 1 if _next_cp_idx == 4 else 2
			_hud.show_sector_split(sector_num, _race_time - _sector_start_time)
			_sector_start_time = _race_time

		if _next_cp_idx == 0:
			# Completed a full lap!
			var lap_time: float = _race_time - _lap_start_time
			if _best_lap_time <= 0.0 or lap_time < _best_lap_time:
				_best_lap_time = lap_time
			_hud.show_sector_split(3, _race_time - _sector_start_time)
			_lap_start_time = _race_time
			_sector_start_time = _race_time

			if _current_lap >= TOTAL_LAPS:
				_state = State.FINISHED
				_car.controls_enabled = false
				_play_chime(1046.5, 0.45, 0.35)
				_hud.show_finish(_race_time, _best_lap_time, _car.max_speed_kmh, _car.drift_score)
				return
			else:
				_current_lap += 1
				var label_txt: String = "FINAL LAP!" if _current_lap == TOTAL_LAPS else ("LAP %d / %d" % [_current_lap, TOTAL_LAPS])
				_hud.show_banner(label_txt, ArcaneTheme.CYAN_MANA, 1.5)
				_play_chime(784.0, 0.25, 0.30)
		else:
			_play_chime(620.0, 0.09, 0.16)

		_next_cp_idx = (_next_cp_idx + 1) % CHECKPOINT_COUNT
		_place_cp_beacon(_next_cp_idx)


func _check_boost_pads() -> void:
	if _car == null:
		return
	var pos: Vector3 = _car.global_position
	for pad in _boost_pads:
		var pad_pos: Vector3 = pad["pos"] as Vector3
		if pos.distance_squared_to(pad_pos) <= 28.0:
			var pad_dir: Vector3 = pad["dir"] as Vector3
			_car.trigger_boost_pad(pad_dir)


func _check_wrong_way_and_bounds(delta: float) -> void:
	if _car == null:
		return
	var nearest_offset: float = _curve.get_closest_offset(_car.global_position)
	var road_pt: Vector3 = _curve.sample_baked(nearest_offset)
	var next_pt: Vector3 = _curve.sample_baked(fposmod(nearest_offset + 4.0, _track_len))
	var track_fwd: Vector3 = (next_pt - road_pt).normalized()
	var car_fwd: Vector3 = -_car.global_transform.basis.z
	if car_fwd.dot(track_fwd) < -0.35 and _car.speed_kmh > 8.0:
		_wrong_way_timer += delta
	else:
		_wrong_way_timer = maxf(_wrong_way_timer - delta * 2.0, 0.0)

	if _car.global_position.y < road_pt.y - 16.0:
		_off_track_timer += delta
		if _off_track_timer > 0.35:
			_respawn_at_checkpoint(_last_passed_cp_idx)
	else:
		_off_track_timer = 0.0


func _update_camera(dt: float) -> void:
	if _car == null or _cam == null:
		return
	var car_xf: Transform3D = _car.global_transform
	var car_fwd: Vector3 = -car_xf.basis.z
	var flat_fwd := Vector3(car_fwd.x, car_fwd.y * 0.45, car_fwd.z).normalized()
	var look_back: bool = Input.is_action_pressed("look_back") and _car.controls_enabled
	var dir: Vector3 = -flat_fwd if look_back else flat_fwd

	var r_stick: Vector2 = InputHelper.get_right_stick_raw()
	var peek_yaw: float = -r_stick.x * 0.85
	dir = dir.rotated(Vector3.UP, peek_yaw)

	var desired_pos: Vector3
	var desired_look: Vector3
	var lerp_rate: float = 9.5

	match _cam_mode:
		0: # Tight arcade chase cam
			desired_pos = car_xf.origin - dir * 7.6 + Vector3.UP * 3.1
			desired_look = car_xf.origin + dir * 7.5 + Vector3.UP * 1.15
		1: # Wide scenic canyon cam
			desired_pos = car_xf.origin - dir * 10.6 + Vector3.UP * 4.4
			desired_look = car_xf.origin + dir * 9.0 + Vector3.UP * 1.25
			lerp_rate = 7.5
		_: # Hood cam
			desired_pos = car_xf.origin + car_xf.basis.y * 1.28 - car_xf.basis.z * 0.72
			desired_look = desired_pos + (-car_xf.basis.z if not look_back else car_xf.basis.z) * 18.0
			lerp_rate = 28.0

	if _cam_mode == 2:
		_cam_current_pos = desired_pos
		_cam_current_look = desired_look
	else:
		var t: float = clampf(dt * lerp_rate, 0.0, 1.0)
		_cam_current_pos = _cam_current_pos.lerp(desired_pos, t)
		_cam_current_look = _cam_current_look.lerp(desired_look, clampf(dt * 14.0, 0.0, 1.0))

	_cam.global_position = _cam_current_pos
	_cam.look_at(_cam_current_look, Vector3.UP)

	# Speed + Boost FOV kick
	var speed_ratio: float = clampf(_car.speed_kmh / 220.0, 0.0, 1.0)
	var boost_extra: float = 11.0 if _car.is_boosting else 0.0
	var target_fov: float = GameSettings.fov + speed_ratio * 10.5 + boost_extra
	_cam.fov = lerpf(_cam.fov, target_fov, clampf(dt * 7.0, 0.0, 1.0))


func _push_hud() -> void:
	if _hud == null or _car == null:
		return
	var cp_xf: Transform3D = _cp_frames[_next_cp_idx]
	_hud.update_telemetry(
		_current_lap, TOTAL_LAPS, _last_passed_cp_idx, CHECKPOINT_COUNT,
		_race_time, _best_lap_time,
		_car.speed_kmh, _car.current_gear, _car.boost_mana,
		_car.is_boosting, _car.is_drifting, _car.active_drift_gain,
		CAM_NAMES[_cam_mode], _wrong_way_timer > 0.75,
		_car.global_position, -_car.global_transform.basis.z, cp_xf.origin
	)


func _wire_hud() -> void:
	_hud.resume_requested.connect(_toggle_pause)
	_hud.restart_requested.connect(_restart_race)
	_hud.respawn_requested.connect(_on_respawn_requested)
	_hud.menu_requested.connect(_on_menu_requested)

	var map_pts: Array[Vector3] = []
	for i in range(0, _sample_pos.size(), 2):
		map_pts.append(_sample_pos[i])
	var bp_pts: Array[Vector3] = []
	for pad in _boost_pads:
		bp_pts.append(pad["pos"] as Vector3)
	_hud.setup_minimap(map_pts, bp_pts)


func _on_respawn_requested() -> void:
	_toggle_pause()
	_respawn_at_checkpoint(_last_passed_cp_idx)


func _on_menu_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")


func _build_spline() -> void:
	_path = Path3D.new()
	_curve = Curve3D.new()
	var n: int = CONTROL_POINTS.size()
	for i in n:
		var p_prev: Vector3 = CONTROL_POINTS[(i - 1 + n) % n]
		var p_curr: Vector3 = CONTROL_POINTS[i]
		var p_next: Vector3 = CONTROL_POINTS[(i + 1) % n]
		# Smooth Catmull-Rom cubic Bezier handles (1/3 of chord tangent)
		var tangent: Vector3 = (p_next - p_prev) * 0.45 / 3.0
		_curve.add_point(p_curr, -tangent, tangent)
	_curve.closed = true
	_curve.bake_interval = 2.0
	_path.curve = _curve
	add_child(_path)

	_track_len = _curve.get_baked_length()
	_sample_frames.clear()
	_sample_pos.clear()

	# Precompute smoothed banked frames along entire closed loop
	var raw_pos: Array[Vector3] = []
	var raw_fwd: Array[Vector3] = []
	for i in TRACK_SEGMENTS:
		var d: float = (float(i) / float(TRACK_SEGMENTS)) * _track_len
		var p: Vector3 = _curve.sample_baked(d)
		var p_ahead: Vector3 = _curve.sample_baked(fposmod(d + 2.5, _track_len))
		raw_pos.append(p)
		raw_fwd.append((p_ahead - p).normalized())

	var raw_bank: Array[float] = []
	for i in TRACK_SEGMENTS:
		var f_prev: Vector3 = raw_fwd[(i - 3 + TRACK_SEGMENTS) % TRACK_SEGMENTS]
		var f_next: Vector3 = raw_fwd[(i + 3) % TRACK_SEGMENTS]
		var turn_vec: Vector3 = f_prev.cross(f_next)
		# Negative sign: right turn (turn_vec.y < 0) -> positive roll tilts inward
		raw_bank.append(clampf(-turn_vec.y * 0.90, -0.14, 0.14))

	# Smooth banking transitions across neighboring segments
	var banks: Array[float] = []
	banks.assign(raw_bank)
	for _pass in 3:
		var next_banks: Array[float] = []
		next_banks.resize(TRACK_SEGMENTS)
		for i in TRACK_SEGMENTS:
			next_banks[i] = 0.25 * banks[(i - 1 + TRACK_SEGMENTS) % TRACK_SEGMENTS] + 0.50 * banks[i] + 0.25 * banks[(i + 1) % TRACK_SEGMENTS]
		banks = next_banks

	for i in TRACK_SEGMENTS:
		var f_curr: Vector3 = raw_fwd[i]
		var right_flat: Vector3 = f_curr.cross(Vector3.UP).normalized()
		var up_vec: Vector3 = right_flat.cross(f_curr).normalized().rotated(f_curr, banks[i])
		var right_vec: Vector3 = f_curr.cross(up_vec).normalized()
		var frame_basis := Basis(right_vec, up_vec, -f_curr)
		_sample_pos.append(raw_pos[i])
		_sample_frames.append(Transform3D(frame_basis, raw_pos[i]))


func _build_road_and_walls() -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_walls := SurfaceTool.new()
	st_walls.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hw: float = ROAD_HALF_WIDTH
	var curb_out: float = hw + 0.65
	var wall_top: float = WALL_HEIGHT
	var wall_back: float = curb_out + 0.55

	for i in TRACK_SEGMENTS:
		var ni: int = (i + 1) % TRACK_SEGMENTS
		var xf0: Transform3D = _sample_frames[i]
		var xf1: Transform3D = _sample_frames[ni]
		var r0: Vector3 = xf0.basis.x
		var u0: Vector3 = xf0.basis.y
		var r1: Vector3 = xf1.basis.x
		var u1: Vector3 = xf1.basis.y
		var v0: float = float(i) * (_track_len / float(TRACK_SEGMENTS)) / 12.0
		var v1: float = float(i + 1) * (_track_len / float(TRACK_SEGMENTS)) / 12.0

		# --- Main Road Deck (CW front-face winding looking down from +Y!) ---
		var p_bl: Vector3 = xf0.origin - r0 * hw
		var p_br: Vector3 = xf0.origin + r0 * hw
		var p_fl: Vector3 = xf1.origin - r1 * hw
		var p_fr: Vector3 = xf1.origin + r1 * hw
		_add_quad_cw(st_road, p_bl, p_fl, p_fr, p_br, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), (u0 + u1).normalized())

		# --- Sloped outer curbs & low jersey walls (left & right) ---
		# Left side
		var l_in0: Vector3 = p_bl
		var l_in1: Vector3 = p_fl
		var l_top0: Vector3 = xf0.origin - r0 * curb_out + u0 * wall_top
		var l_top1: Vector3 = xf1.origin - r1 * curb_out + u1 * wall_top
		var l_out0: Vector3 = xf0.origin - r0 * wall_back - u0 * 1.4
		var l_out1: Vector3 = xf1.origin - r1 * wall_back - u1 * 1.4
		# Inner sloping wall faces inward (+right)
		_add_quad_cw(st_walls, l_top0, l_top1, l_in1, l_in0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), (r0 + r1).normalized())
		_add_quad_cw(st_walls, l_out0, l_out1, l_top1, l_top0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), (-r0 - r1).normalized())

		# Right side
		var r_in0: Vector3 = p_br
		var r_in1: Vector3 = p_fr
		var r_top0: Vector3 = xf0.origin + r0 * curb_out + u0 * wall_top
		var r_top1: Vector3 = xf1.origin + r1 * curb_out + u1 * wall_top
		var r_out0: Vector3 = xf0.origin + r0 * wall_back - u0 * 1.4
		var r_out1: Vector3 = xf1.origin + r1 * wall_back - u1 * 1.4
		# Inner sloping wall faces inward (-right)
		_add_quad_cw(st_walls, r_in0, r_in1, r_top1, r_top0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), (-r0 - r1).normalized())
		_add_quad_cw(st_walls, r_top0, r_top1, r_out1, r_out0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0), (r0 + r1).normalized())

	var road_mesh: ArrayMesh = st_road.commit()
	if road_mesh == null or road_mesh.get_surface_count() == 0:
		push_error("Road mesh generation produced no surfaces.")
		return

	var road_mat: Material
	if _road_shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = _road_shader
		if _detail_tex != null:
			smat.set_shader_parameter(&"detail_tex", _detail_tex)
		if _normal_tex != null:
			smat.set_shader_parameter(&"normal_tex", _normal_tex)
		road_mat = smat
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color("3B2E2A")
		fallback.roughness = 0.85
		road_mat = fallback

	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road_mesh
	road_mi.material_override = road_mat
	add_child(road_mi)

	var road_body := StaticBody3D.new()
	road_body.collision_layer = 1
	road_body.collision_mask = 0
	var road_pm := PhysicsMaterial.new()
	road_pm.friction = 0.85
	road_body.physics_material_override = road_pm
	var road_col := CollisionShape3D.new()
	road_col.shape = road_mesh.create_trimesh_shape()
	road_body.add_child(road_col)
	add_child(road_body)

	var wall_mesh: ArrayMesh = st_walls.commit()
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("6B3420")
	wall_mat.roughness = 0.82
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = wall_mesh
	wall_mi.material_override = wall_mat
	add_child(wall_mi)

	# Smooth low-friction barrier wall physics on Layer 2 so grazing walls slides smoothly
	var wall_body := StaticBody3D.new()
	wall_body.collision_layer = 2
	wall_body.collision_mask = 0
	var wall_pm := PhysicsMaterial.new()
	wall_pm.friction = 0.04
	wall_pm.bounce = 0.25
	wall_body.physics_material_override = wall_pm
	var wall_shape: ConcavePolygonShape3D = wall_mesh.create_trimesh_shape()
	wall_shape.backface_collision = false
	var wall_col := CollisionShape3D.new()
	wall_col.shape = wall_shape
	wall_body.add_child(wall_col)
	add_child(wall_body)


func _add_quad_cw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2, nrm: Vector3) -> void:
	# Godot 4 front-face winding is CLOCKWISE (a->b->c, a->c->d)
	st.set_normal(nrm); st.set_uv(uva); st.add_vertex(a)
	st.set_normal(nrm); st.set_uv(uvb); st.add_vertex(b)
	st.set_normal(nrm); st.set_uv(uvc); st.add_vertex(c)
	st.set_normal(nrm); st.set_uv(uva); st.add_vertex(a)
	st.set_normal(nrm); st.set_uv(uvc); st.add_vertex(c)
	st.set_normal(nrm); st.set_uv(uvd); st.add_vertex(d)


func _build_canyon_terrain() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4208
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 3
	noise.frequency = 0.011

	var plane := PlaneMesh.new()
	plane.size = Vector2(760.0, 760.0)
	plane.center_offset = Vector3(135.0, 0.0, -10.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56

	var st := SurfaceTool.new()
	st.create_from(plane, 0)
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(st.commit(), 0)

	for i in mdt.get_vertex_count():
		var v: Vector3 = mdt.get_vertex(i)
		# Find nearest road centerline point so terrain NEVER clips through the track!
		var best_d2: float = 1e12
		var best_y: float = 0.0
		for j in range(0, _sample_pos.size(), 2):
			var sp: Vector3 = _sample_pos[j]
			var dx: float = v.x - sp.x
			var dz: float = v.z - sp.z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_y = sp.y
		var d_road: float = sqrt(best_d2)
		var n: float = noise.get_noise_2d(v.x, v.z)
		var mesa: float = clampf(pow(maxf(n + 0.30, 0.0), 1.45) * 42.0, 0.0, 38.0)
		var stepped: float = floorf(mesa * 0.25) / 0.25 * 0.55 + mesa * 0.45
		var outer_ring: float = smoothstep(230.0, 355.0, Vector2(v.x - 135.0, v.z + 10.0).length())
		var blend: float = smoothstep(14.0, 52.0, d_road)
		var raw_y: float = best_y - 1.15
		var canyon_y: float = raw_y + (stepped + outer_ring * 34.0) * blend
		v.y = canyon_y
		mdt.set_vertex(i, v)

	var out_mesh := ArrayMesh.new()
	mdt.commit_to_surface(out_mesh)
	var st2 := SurfaceTool.new()
	st2.create_from(out_mesh, 0)
	st2.generate_normals()
	var terrain_mesh: ArrayMesh = st2.commit()

	var tmat: Material
	if _canyon_shader != null:
		var tsmat := ShaderMaterial.new()
		tsmat.shader = _canyon_shader
		if _detail_tex != null:
			tsmat.set_shader_parameter(&"detail_tex", _detail_tex)
		if _normal_tex != null:
			tsmat.set_shader_parameter(&"normal_tex", _normal_tex)
		tsmat.set_shader_parameter(&"uv_scale", 0.024)
		tsmat.set_shader_parameter(&"strata_freq", 0.55)
		tmat = tsmat
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color("9C4E2C")
		fallback.roughness = 0.92
		tmat = fallback

	var terrain_mi := MeshInstance3D.new()
	terrain_mi.mesh = terrain_mesh
	terrain_mi.material_override = tmat
	add_child(terrain_mi)

	var terrain_body := StaticBody3D.new()
	terrain_body.collision_layer = 1
	terrain_body.collision_mask = 0
	var terrain_col := CollisionShape3D.new()
	terrain_col.shape = terrain_mesh.create_trimesh_shape()
	terrain_body.add_child(terrain_col)
	add_child(terrain_body)


func _build_rock_spires_multimesh() -> void:
	var spire_mesh := CylinderMesh.new()
	spire_mesh.top_radius = 4.2
	spire_mesh.bottom_radius = 11.5
	spire_mesh.height = 28.0
	spire_mesh.radial_segments = 7
	spire_mesh.rings = 2

	var smat: Material
	if _canyon_shader != null:
		var ssmat := ShaderMaterial.new()
		ssmat.shader = _canyon_shader
		if _detail_tex != null:
			ssmat.set_shader_parameter(&"detail_tex", _detail_tex)
		if _normal_tex != null:
			ssmat.set_shader_parameter(&"normal_tex", _normal_tex)
		ssmat.set_shader_parameter(&"uv_scale", 0.04)
		ssmat.set_shader_parameter(&"sand_light", Color("8B4426"))
		ssmat.set_shader_parameter(&"sand_dark", Color("451D10"))
		smat = ssmat
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color("6B3420")
		fallback.roughness = 0.9
		smat = fallback

	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	var transforms: Array[Transform3D] = []
	for attempt in 95:
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(40.0, 290.0)
		var px: float = 135.0 + cos(ang) * rad
		var pz: float = -10.0 + sin(ang) * rad
		var too_close: bool = false
		var base_y: float = -4.0
		for j in range(0, _sample_pos.size(), 3):
			var sp: Vector3 = _sample_pos[j]
			var d: float = Vector2(px - sp.x, pz - sp.z).length()
			if d < 28.0:
				too_close = true
				break
			if d < 65.0:
				base_y = sp.y - 3.5
		if too_close:
			continue
		var sx: float = rng.randf_range(0.85, 2.2)
		var sy: float = rng.randf_range(0.65, 2.3)
		var sz: float = rng.randf_range(0.85, 2.2)
		var b := Basis().rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz))
		transforms.append(Transform3D(b, Vector3(px, base_y + sy * 10.0, pz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = spire_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = smat
	add_child(mmi)


func _build_start_gantry() -> void:
	var xf: Transform3D = _sample_frames[0]
	var holder := Node3D.new()
	holder.global_transform = xf
	add_child(holder)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("1A2230")
	metal.metallic = 0.85
	metal.roughness = 0.35
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("00E5FF")
	glow.emission_enabled = true
	glow.emission = Color("00E5FF")
	glow.emission_energy_multiplier = 3.6
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("FFB300")
	gold.emission_enabled = true
	gold.emission = Color("FFB300")
	gold.emission_energy_multiplier = 2.4

	var span: float = ROAD_HALF_WIDTH + 1.4
	_add_local_box(holder, Vector3(1.1, 8.2, 1.1), Vector3(-span, 4.1, 0.0), metal)
	_add_local_box(holder, Vector3(1.1, 8.2, 1.1), Vector3(span, 4.1, 0.0), metal)
	_add_local_box(holder, Vector3(span * 2.0 + 1.8, 1.1, 1.4), Vector3(0.0, 8.2, 0.0), metal)
	_add_local_box(holder, Vector3(span * 2.0, 0.25, 1.5), Vector3(0.0, 7.6, 0.0), glow)
	# Start/finish line strip flush on road
	_add_local_box(holder, Vector3(ROAD_HALF_WIDTH * 1.92, 0.04, 1.6), Vector3(0.0, 0.03, 0.0), gold)


func _build_banners() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("2A3240")
	pole_mat.metallic = 0.8
	pole_mat.roughness = 0.38
	for k in 12:
		var idx: int = int(floorf(float(k) * float(TRACK_SEGMENTS) / 12.0))
		var xf: Transform3D = _sample_frames[idx]
		var side: float = -1.0 if (k % 2 == 0) else 1.0
		var holder := Node3D.new()
		holder.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * (side * (ROAD_HALF_WIDTH + 1.65)))
		add_child(holder)

		var pole := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.08
		pc.bottom_radius = 0.11
		pc.height = 5.4
		pole.mesh = pc
		pole.position.y = 2.7
		pole.material_override = pole_mat
		holder.add_child(pole)

		var flag_mesh := PlaneMesh.new()
		flag_mesh.size = Vector2(2.2, 0.95)
		flag_mesh.subdivide_width = 10
		flag_mesh.subdivide_depth = 2
		flag_mesh.orientation = PlaneMesh.FACE_Z

		var flag_mat: Material
		if _banner_shader != null:
			var bmat := ShaderMaterial.new()
			bmat.shader = _banner_shader
			bmat.set_shader_parameter(&"fabric_color", Color("D93E18") if (k % 2 == 0) else Color("173154"))
			bmat.set_shader_parameter(&"stripe_color", Color("00E5FF") if (k % 2 == 0) else Color("FFB300"))
			_banner_mats.append(bmat)
			flag_mat = bmat
		else:
			var fallback := StandardMaterial3D.new()
			fallback.albedo_color = Color("D93E18") if (k % 2 == 0) else Color("173154")
			flag_mat = fallback

		var flag := MeshInstance3D.new()
		flag.mesh = flag_mesh
		flag.position = Vector3(1.12, 4.75, 0.0)
		flag.material_override = flag_mat
		holder.add_child(flag)


func _build_boost_pads() -> void:
	var pad_indices: Array[int] = [30, 108, 178]
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color("00E5FF")
	pad_mat.emission_enabled = true
	pad_mat.emission = Color("00E5FF")
	pad_mat.emission_energy_multiplier = 4.2
	pad_mat.roughness = 0.1

	for idx in pad_indices:
		var xf: Transform3D = _sample_frames[idx]
		var holder := Node3D.new()
		holder.global_transform = xf
		add_child(holder)
		for k in 3:
			var z_off: float = float(k - 1) * 2.2
			_add_local_box(holder, Vector3(4.2, 0.06, 0.9), Vector3(0.0, 0.05, z_off), pad_mat)
		_boost_pads.append({"pos": xf.origin, "dir": -xf.basis.z})


func _build_checkpoints() -> void:
	_cp_frames.clear()
	for i in CHECKPOINT_COUNT:
		var d: float = (float(i) / float(CHECKPOINT_COUNT)) * _track_len
		var idx: int = int(floorf((d / _track_len) * float(TRACK_SEGMENTS))) % TRACK_SEGMENTS
		_cp_frames.append(_sample_frames[idx])

	# Single reusable glowing holo beacon marks the NEXT active checkpoint!
	_cp_beacon = Node3D.new()
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.72, 0.08, 0.55)
	bmat.emission_enabled = true
	bmat.emission = Color("FFB300")
	bmat.emission_energy_multiplier = 3.0
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var hw: float = ROAD_HALF_WIDTH + 0.4
	_add_local_box(_cp_beacon, Vector3(0.35, 6.2, 0.35), Vector3(-hw, 3.1, 0.0), bmat)
	_add_local_box(_cp_beacon, Vector3(0.35, 6.2, 0.35), Vector3(hw, 3.1, 0.0), bmat)
	_add_local_box(_cp_beacon, Vector3(hw * 2.0, 0.35, 0.35), Vector3(0.0, 6.2, 0.0), bmat)
	add_child(_cp_beacon)


func _place_cp_beacon(cp_idx: int) -> void:
	if _cp_beacon:
		_cp_beacon.global_transform = _cp_frames[posmod(cp_idx, _cp_frames.size())]


func _build_dust_particles() -> void:
	_dust_particles = GPUParticles3D.new()
	_dust_particles.amount = 48
	_dust_particles.lifetime = 3.5
	_dust_particles.position = Vector3(135.0, 12.0, -10.0)
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(240.0, 16.0, 220.0)
	pmat.direction = Vector3(1.0, 0.08, 0.35)
	pmat.spread = 20.0
	pmat.initial_velocity_min = 3.0
	pmat.initial_velocity_max = 7.0
	pmat.gravity = Vector3.ZERO
	_dust_particles.process_material = pmat
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 6
	sm.rings = 4
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.95, 0.66, 0.42, 0.28)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = dmat
	_dust_particles.draw_pass_1 = sm
	add_child(_dust_particles)


func _build_environment() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("1A2438")
	sky_mat.sky_horizon_color = Color("D97B43")
	sky_mat.ground_horizon_color = Color("B8602E")
	sky_mat.ground_bottom_color = Color("3B1E11")
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.20
	sky.sky_material = sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.68
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 0.90
	_env.glow_bloom = 0.12
	_env.glow_hdr_threshold = 0.95
	_env.ssao_enabled = false
	_env.fog_enabled = true
	_env.fog_light_color = Color("D8915C")
	_env.fog_density = 0.0022
	_env.fog_aerial_perspective = 0.58
	_env.volumetric_fog_enabled = GameSettings.volumetric_fog_enabled
	_env.volumetric_fog_density = 0.009
	_env.volumetric_fog_albedo = Color("F2A86C")
	_env.volumetric_fog_length = 110.0

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("FFD09B")
	_sun.light_energy = 2.35
	_sun.rotation_degrees = Vector3(-24.0, 140.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 120.0
	_sun.shadow_blur = 1.35
	add_child(_sun)


func _apply_sunstorm(enabled: bool) -> void:
	if enabled:
		_sun.light_color = Color("FF7E38")
		_sun.light_energy = 2.55
		_env.fog_light_color = Color("C86228")
		_env.fog_density = 0.0055
	else:
		_sun.light_color = Color("FFD09B")
		_sun.light_energy = 2.35
		_env.fog_light_color = Color("D8915C")
		_env.fog_density = 0.0022


func _apply_video_settings() -> void:
	if _env == null or _sun == null:
		return
	var preset: String = GameSettings.graphics_preset
	var is_perf: bool = preset == "performance"
	var is_qual: bool = preset == "quality"
	_env.volumetric_fog_enabled = GameSettings.volumetric_fog_enabled
	_env.ssao_enabled = is_qual
	_env.glow_enabled = not is_perf
	_env.glow_bloom = 0.18 if is_qual else 0.10
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if is_qual else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 150.0 if is_qual else (120.0 if not is_perf else 85.0)
	_sun.shadow_blur = 1.75 if is_qual else (1.3 if not is_perf else 1.0)
	var wind: float = 2.6 if GameSettings.moving_backgrounds else 0.0
	for bm in _banner_mats:
		bm.set_shader_parameter(&"wind_speed", wind)
	if _dust_particles:
		_dust_particles.emitting = GameSettings.moving_backgrounds


func _ensure_textures() -> void:
	if _detail_tex != null and _normal_tex != null:
		return
	var tn := FastNoiseLite.new()
	tn.seed = 4209
	tn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	tn.fractal_type = FastNoiseLite.FRACTAL_FBM
	tn.fractal_octaves = 4
	tn.frequency = 0.045
	var dimg: Image = tn.get_seamless_image(256, 256, false, false, 0.1, false)
	dimg.generate_mipmaps()
	_detail_tex = ImageTexture.create_from_image(dimg)
	var nimg: Image = dimg.duplicate()
	nimg.bump_map_to_normal_map(3.5)
	nimg.generate_mipmaps()
	_normal_tex = ImageTexture.create_from_image(nimg)


func _spawn_car_and_camera() -> void:
	if _car_scene != null:
		var inst: Node = _car_scene.instantiate()
		if inst is RigidBody3D:
			_car = inst as RigidBody3D
			add_child(_car)
			if _car.has_signal(&"boost_pad_hit"):
				_car.connect(&"boost_pad_hit", _on_boost_pad_hit)
			else:
				push_error("arcane_car.tscn root script is missing signal 'boost_pad_hit'")
		else:
			if inst != null:
				push_error("arcane_car.tscn root must be RigidBody3D (got %s)" % inst.get_class())
				inst.queue_free()
			else:
				push_error("arcane_car.tscn failed to instantiate: %s" % CAR_SCENE_PATH)
	else:
		push_error("Car scene unavailable; camera spawned without vehicle.")

	_cam = Camera3D.new()
	_cam.current = true
	_cam.far = 900.0
	_cam.fov = GameSettings.fov
	add_child(_cam)


func _on_boost_pad_hit() -> void:
	if _hud != null:
		_hud.show_banner("BOOST PAD!", ArcaneTheme.CYAN_MANA, 0.65)
	_play_chime(980.0, 0.18, 0.25)


func _play_chime(freq: float, dur: float, amp: float) -> void:
	var rate: int = 22050
	var count: int = int(dur * float(rate))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(rate)
		var frac: float = float(i) / float(max(count - 1, 1))
		var env: float = minf(t / 0.006, 1.0) * pow(1.0 - frac, 1.8)
		var s: float = (sin(TAU * freq * t) + sin(TAU * freq * 1.5 * t) * 0.35) * env * amp
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_sfx_player.stream = wav
	_sfx_player.play()


func _add_local_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
