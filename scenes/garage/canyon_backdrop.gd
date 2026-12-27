extends Node3D
## Live 3D Sunspire Canyon & Arcane Turntable Showcase.
## Previews: Procedural noise sand/strata, crack normals, chrome/rust roughness split,
## crevice AO, soft directional shadows, backlit SSS flags, Fresnel rim light,
## Volumetric Fog, Emissive Bloom, and ACES Filmic tone mapping.

const CANYON_SHADER := preload("res://shaders/terrain/canyon_sand.gdshader")
const CAR_SHADER := preload("res://shaders/vehicle/arcane_car_body.gdshader")
const BANNER_SHADER := preload("res://shaders/vfx/banner_sss.gdshader")

const PAINT_PRESETS := {
	"obsidian_cyan": {
		"label": "Obsidian Cyan",
		"paint": Color("101B2D"),
		"wear": Color("243B55"),
		"rim": Color("00E5FF"),
		"metallic": 0.90,
		"rough_paint": 0.14,
		"wear_amt": 0.08,
		"swatch": Color("00E5FF"),
	},
	"canyon_rust": {
		"label": "Canyon Rust",
		"paint": Color("7D523A"),
		"wear": Color("472213"),
		"rim": Color("FF8C3B"),
		"metallic": 0.78,
		"rough_paint": 0.22,
		"wear_amt": 0.42,
		"swatch": Color("FF6B2B"),
	},
	"gilded_solar": {
		"label": "Gilded Solar",
		"paint": Color("C89128"),
		"wear": Color("3B2A14"),
		"rim": Color("FFD54F"),
		"metallic": 0.96,
		"rough_paint": 0.11,
		"wear_amt": 0.12,
		"swatch": Color("FFB300"),
	},
	"void_violet": {
		"label": "Void Violet",
		"paint": Color("2C144A"),
		"wear": Color("140A24"),
		"rim": Color("C57BFF"),
		"metallic": 0.88,
		"rough_paint": 0.15,
		"wear_amt": 0.10,
		"swatch": Color("B36BFF"),
	},
	"chrome_mirage": {
		"label": "Chrome Mirage",
		"paint": Color("D8E4F2"),
		"wear": Color("5E6C7F"),
		"rim": Color("6FF7FF"),
		"metallic": 1.0,
		"rough_paint": 0.06,
		"wear_amt": 0.05,
		"swatch": Color("DCE9FA"),
	},
}

const CAR_PRESETS := {
	"interceptor": {"scale": Vector3(1.0, 0.96, 1.05), "ride_h": 0.48, "wheel_r": 0.40, "wing_h": 1.02},
	"sandviper": {"scale": Vector3(1.08, 1.08, 0.92), "ride_h": 0.66, "wheel_r": 0.50, "wing_h": 0.88},
	"ironclad": {"scale": Vector3(1.18, 1.15, 1.08), "ride_h": 0.56, "wheel_r": 0.46, "wing_h": 0.94},
	"solar_apex": {"scale": Vector3(1.06, 0.84, 1.14), "ride_h": 0.40, "wheel_r": 0.38, "wing_h": 1.12},
}

const CAMERA_TARGETS := {
	0: {"pos": Vector3(-5.8, 2.75, 7.2), "look": Vector3(0.4, 0.95, 0.0)},   # PLAY
	1: {"pos": Vector3(-4.2, 1.75, 5.1), "look": Vector3(-0.35, 0.72, 0.0)}, # GARAGE
	2: {"pos": Vector3(4.3, 1.95, -5.0), "look": Vector3(0.0, 1.05, -1.6)},  # GRIMOIRE (rear spell orb!)
	3: {"pos": Vector3(-7.6, 5.2, 6.2), "look": Vector3(0.0, 0.65, 0.0)},    # CODEX
	4: {"pos": Vector3(-6.2, 2.4, 6.9), "look": Vector3(-1.45, 0.9, 0.0)},   # SETTINGS (car framed right!)
}

var _world_env: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _camera: Camera3D
var _turntable: Node3D
var _car_root: Node3D
var _body_mat: ShaderMaterial
var _glow_mat: StandardMaterial3D
var _orb_mat: StandardMaterial3D
var _orb_mesh: MeshInstance3D
var _banner_mats: Array[ShaderMaterial] = []
var _dust_particles: GPUParticles3D
var _canyon_detail_tex: ImageTexture
var _canyon_normal_tex: ImageTexture
var _wheels: Array[Node3D] = []
var _wing_pivot: Node3D
var _exhaust_flames: Array[MeshInstance3D] = []


var _cam_target_pos := Vector3(-5.8, 2.75, 7.2)
var _cam_target_look := Vector3(0.4, 0.95, 0.0)
var _cam_current_look := Vector3(0.4, 0.95, 0.0)
var _active_tab: int = 0
var _manual_yaw: float = 0.0
var _time: float = 0.0
var _dragging := false
var _last_mouse_x: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_canyon_terrain()
	_build_boulders()
	_build_turntable()
	_build_banners()
	_build_hero_car()
	_build_dust_particles()
	_build_camera()

	apply_paint_preset(GameSettings.selected_paint_id)
	apply_car_preset(GameSettings.selected_car_id)
	GameSettings.video_settings_applied.connect(_apply_video_settings)
	_apply_video_settings()


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	var moving := GameSettings.moving_backgrounds
	if moving:
		_time += delta

	# Right-stick manual car orbit inside GARAGE tab
	if _active_tab == 1:
		var rs := InputHelper.get_right_stick_raw()
		if absf(rs.x) > 0.14:
			_manual_yaw += rs.x * real_dt * 1.9
		elif moving and not _dragging:
			_manual_yaw += delta * 0.24
	elif moving:
		_manual_yaw += delta * 0.12

	if _turntable:
		_turntable.rotation.y = lerp_angle(_turntable.rotation.y, _manual_yaw, clampf(real_dt * 7.0, 0.0, 1.0))

	# Spin wheels subtly while moving
	if moving:
		for w in _wheels:
			w.rotation.x += delta * 0.6

	# Hovering diegetic spell orb
	if _orb_mesh:
		var bob := sin(_time * 2.6) * 0.09
		_orb_mesh.position = Vector3(0.0, 1.38 + bob, -2.55)
		_orb_mesh.rotation.y = _time * 1.8
		_orb_mesh.rotation.z = sin(_time * 1.4) * 0.2

	# Exhaust mana flame pulse
	var flicker := 0.88 + sin(_time * 22.0) * 0.12
	for fl in _exhaust_flames:
		fl.scale = Vector3(1.0, flicker, 1.0)

	# Smooth camera choreography
	var sway := Vector3.ZERO
	if moving:
		sway = Vector3(sin(_time * 0.45) * 0.18, cos(_time * 0.35) * 0.08, 0.0)
	_camera.position = _camera.position.lerp(_cam_target_pos + sway, clampf(real_dt * 3.8, 0.0, 1.0))
	_cam_current_look = _cam_current_look.lerp(_cam_target_look, clampf(real_dt * 4.2, 0.0, 1.0))
	_camera.look_at(_cam_current_look, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if _active_tab != 1:
		_dragging = false
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_mouse_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_mouse_x
		_last_mouse_x = mm.position.x
		_manual_yaw += dx * 0.01


func focus_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	var preset: Dictionary = CAMERA_TARGETS.get(tab_idx, CAMERA_TARGETS[0])
	_cam_target_pos = preset["pos"]
	_cam_target_look = preset["look"]
	if tab_idx == 2:
		_manual_yaw = 0.0 # Face rear spell orb cleanly!


func apply_paint_preset(paint_id: String) -> void:
	var p: Dictionary = PAINT_PRESETS.get(paint_id, PAINT_PRESETS["obsidian_cyan"])
	if _body_mat:
		_body_mat.set_shader_parameter("paint_color", p["paint"])
		_body_mat.set_shader_parameter("wear_color", p["wear"])
		_body_mat.set_shader_parameter("rim_color", p["rim"])
		_body_mat.set_shader_parameter("metallic_base", p["metallic"])
		_body_mat.set_shader_parameter("roughness_paint", p["rough_paint"])
		_body_mat.set_shader_parameter("wear_amount", p["wear_amt"])
	if _glow_mat:
		_glow_mat.albedo_color = p["rim"]
		_glow_mat.emission = p["rim"]


func apply_car_preset(car_id: String) -> void:
	var spec: Dictionary = CAR_PRESETS.get(car_id, CAR_PRESETS["interceptor"])
	if _car_root:
		_car_root.scale = spec["scale"]
		_car_root.position.y = spec["ride_h"]
	if _wing_pivot:
		_wing_pivot.position.y = spec["wing_h"]


func set_relic_orb_color(c: Color) -> void:
	if _orb_mat:
		_orb_mat.albedo_color = c
		_orb_mat.emission = c


func set_sunstorm_mode(enabled: bool) -> void:
	if _env == null or _sun == null:
		return
	if enabled:
		_sun.light_color = Color("FF7E38")
		_sun.light_energy = 2.65
		_env.volumetric_fog_density = 0.024
		_env.fog_light_color = Color("C86228")
	else:
		_sun.light_color = Color("FFD09B")
		_sun.light_energy = 2.35
		_env.volumetric_fog_density = 0.012
		_env.fog_light_color = Color("D8915C")


func _apply_video_settings() -> void:
	if _env == null or _camera == null:
		return
	_camera.fov = GameSettings.fov
	var preset: String = GameSettings.graphics_preset
	var is_perf: bool = preset == "performance"
	var is_qual: bool = preset == "quality"
	_env.volumetric_fog_enabled = GameSettings.volumetric_fog_enabled
	_env.ssao_enabled = is_qual
	_env.glow_enabled = not is_perf
	_env.glow_bloom = 0.20 if is_qual else 0.10
	if _sun:
		_sun.shadow_enabled = true
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if is_qual else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_max_distance = 110.0 if is_qual else (75.0 if not is_perf else 55.0)
		_sun.shadow_blur = 1.8 if is_qual else (1.35 if not is_perf else 1.0)
	var wind: float = 2.6 if GameSettings.moving_backgrounds else 0.0
	for bm in _banner_mats:
		bm.set_shader_parameter("wind_speed", wind)
	if _dust_particles:
		_dust_particles.emitting = GameSettings.moving_backgrounds


func _build_environment() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("1A2438")
	sky_mat.sky_horizon_color = Color("D97B43")
	sky_mat.ground_horizon_color = Color("B8602E")
	sky_mat.ground_bottom_color = Color("3B1E11")
	sky_mat.sun_angle_max = 28.0
	sky_mat.sun_curve = 0.18
	sky.sky_material = sky_mat

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.65

	# ACES Filmic Tone Mapping + Emissive Bloom + Volumetric Fog + SSAO
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.6
	_env.glow_strength = 0.95
	_env.glow_bloom = 0.16
	_env.glow_hdr_threshold = 0.92
	_env.ssao_enabled = false
	_env.ssao_radius = 1.2
	_env.ssao_intensity = 1.65
	_env.fog_enabled = true
	_env.fog_light_color = Color("D8915C")
	_env.fog_density = 0.0055
	_env.fog_aerial_perspective = 0.65
	_env.volumetric_fog_enabled = GameSettings.volumetric_fog_enabled
	_env.volumetric_fog_density = 0.012
	_env.volumetric_fog_albedo = Color("F2A86C")
	_env.volumetric_fog_anisotropy = 0.58
	_env.volumetric_fog_length = 90.0

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)

	# Warm low desert sun (casts soft shadows & backlights the banners!)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("FFD09B")
	_sun.light_energy = 2.35
	_sun.rotation_degrees = Vector3(-19.0, 142.0, 0.0)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.7
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 75.0
	add_child(_sun)
	if _world_env != null:
		Step4GraphicsRig.apply_environment_rig(_world_env, _sun, GameSettings.volumetric_fog_enabled)

	# Subtle cool arcane rim fill opposite the sun
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4.0, 3.2, 4.0)
	fill.light_color = Color("00C8FF")
	fill.light_energy = 1.4
	fill.omni_range = 16.0
	add_child(fill)


func _ensure_canyon_textures() -> void:
	if _canyon_detail_tex != null and _canyon_normal_tex != null:
		return
	var tex_noise := FastNoiseLite.new()
	tex_noise.seed = 4209
	tex_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	tex_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	tex_noise.fractal_octaves = 4
	tex_noise.frequency = 0.045
	var detail_img: Image = tex_noise.get_seamless_image(256, 256, false, false, 0.1, false)
	detail_img.generate_mipmaps()
	_canyon_detail_tex = ImageTexture.create_from_image(detail_img)
	var nrm_img: Image = detail_img.duplicate()
	nrm_img.bump_map_to_normal_map(3.5)
	nrm_img.generate_mipmaps()
	_canyon_normal_tex = ImageTexture.create_from_image(nrm_img)


func _build_canyon_terrain() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4208
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.frequency = 0.032

	var plane := PlaneMesh.new()
	plane.size = Vector2(180.0, 180.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48

	var st := SurfaceTool.new()
	st.create_from(plane, 0)
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(st.commit(), 0)

	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var dist := Vector2(v.x, v.z).length()
		# Flat turntable clearing in the center, rising into Grand Canyon hills & mesas
		var clearing := smoothstep(7.0, 26.0, dist)
		var outer_ridge := smoothstep(24.0, 68.0, dist)
		var n := noise.get_noise_2d(v.x, v.z)
		var mesa := clampf(pow(maxf(n + 0.32, 0.0), 1.4) * 18.0, 0.0, 14.0)
		# Slight stepped terrace quantization for Grand Canyon strata!
		var stepped: float = floorf(mesa * 0.45) / 0.45 * 0.55 + mesa * 0.45
		v.y = (stepped * 0.85 + maxf(n, 0.0) * 6.0) * clearing + outer_ridge * 9.0
		mdt.set_vertex(i, v)

	var out_mesh := ArrayMesh.new()
	mdt.commit_to_surface(out_mesh)
	# Recompute smooth normals via SurfaceTool
	var st2 := SurfaceTool.new()
	st2.create_from(out_mesh, 0)
	st2.generate_normals()
	var final_mesh := st2.commit()

	_ensure_canyon_textures()
	var mat := ShaderMaterial.new()
	mat.shader = CANYON_SHADER
	mat.set_shader_parameter("detail_tex", _canyon_detail_tex)
	mat.set_shader_parameter("normal_tex", _canyon_normal_tex)

	var terrain := MeshInstance3D.new()
	terrain.mesh = final_mesh
	terrain.material_override = mat
	terrain.position.y = -0.15
	add_child(terrain)


func _build_boulders() -> void:
	_ensure_canyon_textures()
	var mat := ShaderMaterial.new()
	mat.shader = CANYON_SHADER
	mat.set_shader_parameter("detail_tex", _canyon_detail_tex)
	mat.set_shader_parameter("normal_tex", _canyon_normal_tex)
	mat.set_shader_parameter("normal_strength", 1.35)
	mat.set_shader_parameter("sand_light", Color("7A3A20"))
	mat.set_shader_parameter("sand_dark", Color("3D1B0F"))

	var spots := [
		[Vector3(8.5, 0.6, -4.5), Vector3(2.8, 1.8, 2.2), 20.0],
		[Vector3(-9.5, 0.8, -6.5), Vector3(3.4, 2.6, 2.8), -35.0],
		[Vector3(6.2, 0.35, 7.0), Vector3(1.6, 1.0, 1.4), 52.0],
		[Vector3(12.0, 1.2, 1.5), Vector3(4.0, 3.2, 3.2), -14.0],
		[Vector3(-11.0, 0.6, 4.0), Vector3(2.5, 1.7, 2.1), 11.0],
	]
	for s in spots:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.material_override = mat
		mi.position = s[0]
		mi.scale = s[1]
		mi.rotation_degrees.y = s[2]
		add_child(mi)


func _build_turntable() -> void:
	_turntable = Node3D.new()
	add_child(_turntable)

	# Matte obsidian deck
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.2
	cyl.bottom_radius = 4.55
	cyl.height = 0.24
	cyl.radial_segments = 48
	pad.mesh = cyl
	pad.position.y = -0.02
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color("111722")
	deck_mat.metallic = 0.62
	deck_mat.roughness = 0.44
	pad.material_override = deck_mat
	_turntable.add_child(pad)

	# Emissive arcane rune ring framing the platform
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color("00E5FF")
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color("00E5FF")
	_glow_mat.emission_energy_multiplier = 3.2
	_glow_mat.roughness = 0.15

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.92
	torus.outer_radius = 4.06
	torus.rings = 64
	torus.ring_segments = 8
	ring.mesh = torus
	ring.position.y = 0.11
	ring.material_override = _glow_mat
	_turntable.add_child(ring)

	# Soft contact glow beneath chassis
	var under_light := OmniLight3D.new()
	under_light.position = Vector3(0.0, 0.28, 0.0)
	under_light.light_color = Color("00E5FF")
	under_light.light_energy = 1.65
	under_light.omni_range = 6.5
	_turntable.add_child(under_light)


func _build_banners() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("2A3240")
	pole_mat.metallic = 0.85
	pole_mat.roughness = 0.35

	var layouts := [
		[Vector3(6.8, 0.0, -3.5), -32.0, Color("E8481D"), Color("00E5FF")],
		[Vector3(9.0, 0.0, 1.5), -45.0, Color("FFB300"), Color("111827")],
		[Vector3(-7.4, 0.0, -5.2), 28.0, Color("E8481D"), Color("FFB300")],
		[Vector3(2.8, 0.0, -8.5), -18.0, Color("00B7D9"), Color("FFB300")],
	]
	for item in layouts:
		var holder := Node3D.new()
		holder.position = item[0]
		holder.rotation_degrees.y = item[1]
		add_child(holder)

		var pole := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.06
		pcyl.bottom_radius = 0.09
		pcyl.height = 5.4
		pole.mesh = pcyl
		pole.position.y = 2.7
		pole.material_override = pole_mat
		holder.add_child(pole)

		var flag_mesh := PlaneMesh.new()
		flag_mesh.size = Vector2(2.3, 1.05)
		flag_mesh.subdivide_width = 16
		flag_mesh.subdivide_depth = 4
		flag_mesh.orientation = PlaneMesh.FACE_Z

		var bmat := ShaderMaterial.new()
		bmat.shader = BANNER_SHADER
		bmat.set_shader_parameter("fabric_color", item[2])
		bmat.set_shader_parameter("stripe_color", item[3])
		_banner_mats.append(bmat)

		var flag := MeshInstance3D.new()
		flag.mesh = flag_mesh
		flag.position = Vector3(1.18, 4.75, 0.0)
		flag.material_override = bmat
		holder.add_child(flag)


func _build_hero_car() -> void:
	_car_root = Node3D.new()
	_car_root.position = Vector3(0.0, 0.48, 0.0)
	_turntable.add_child(_car_root)

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = CAR_SHADER

	var dark_trim := StandardMaterial3D.new()
	dark_trim.albedo_color = Color("0B0F17")
	dark_trim.metallic = 0.5
	dark_trim.roughness = 0.65

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color("0A1C2C")
	glass_mat.metallic = 0.92
	glass_mat.roughness = 0.05

	# Main chassis wedge
	var body := _add_box(_car_root, Vector3(1.92, 0.52, 4.25), Vector3(0.0, 0.25, 0.0), _body_mat)
	body.rotation_degrees.x = 1.5
	# Sculpted nose hood
	var hood := _add_box(_car_root, Vector3(1.66, 0.28, 1.55), Vector3(0.0, 0.48, 1.15), _body_mat)
	hood.rotation_degrees.x = 9.0
	# Rear deck haunches
	_add_box(_car_root, Vector3(1.88, 0.34, 1.35), Vector3(0.0, 0.56, -1.25), _body_mat)
	# Cockpit canopy
	var canopy := _add_box(_car_root, Vector3(1.32, 0.44, 1.75), Vector3(0.0, 0.72, -0.05), glass_mat)
	canopy.rotation_degrees.x = -6.0
	# Front splitter & side skirts
	_add_box(_car_root, Vector3(2.04, 0.08, 0.55), Vector3(0.0, -0.01, 2.02), dark_trim)
	_add_box(_car_root, Vector3(0.14, 0.14, 3.0), Vector3(0.98, 0.05, 0.0), _glow_mat)
	_add_box(_car_root, Vector3(0.14, 0.14, 3.0), Vector3(-0.98, 0.05, 0.0), _glow_mat)
	# Headlight LED bar
	_add_box(_car_root, Vector3(1.56, 0.07, 0.10), Vector3(0.0, 0.34, 2.13), _glow_mat)

	# Rear wing spoiler
	_wing_pivot = Node3D.new()
	_wing_pivot.position = Vector3(0.0, 1.02, -1.85)
	_car_root.add_child(_wing_pivot)
	_add_box(_wing_pivot, Vector3(2.14, 0.08, 0.48), Vector3(0.0, 0.0, 0.0), _body_mat)
	_add_box(_wing_pivot, Vector3(0.08, 0.42, 0.24), Vector3(0.68, -0.22, 0.05), dark_trim)
	_add_box(_wing_pivot, Vector3(0.08, 0.42, 0.24), Vector3(-0.68, -0.22, 0.05), dark_trim)
	_add_box(_wing_pivot, Vector3(0.06, 0.22, 0.56), Vector3(1.08, 0.05, 0.0), _glow_mat)
	_add_box(_wing_pivot, Vector3(0.06, 0.22, 0.56), Vector3(-1.08, 0.05, 0.0), _glow_mat)

	# Twin rear nitro turbine cones + emissive flame
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color("00E5FF")
	flame_mat.emission_enabled = true
	flame_mat.emission = Color("00E5FF")
	flame_mat.emission_energy_multiplier = 4.6
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for x_off in [-0.46, 0.46]:
		var pipe := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.16
		pc.bottom_radius = 0.21
		pc.height = 0.36
		pipe.mesh = pc
		pipe.rotation_degrees.x = 90.0
		pipe.position = Vector3(x_off, 0.28, -2.18)
		pipe.material_override = dark_trim
		_car_root.add_child(pipe)

		var flame := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.02
		fc.bottom_radius = 0.13
		fc.height = 0.65
		flame.mesh = fc
		flame.rotation_degrees.x = -90.0
		flame.position = Vector3(x_off, 0.28, -2.55)
		flame.material_override = flame_mat
		_car_root.add_child(flame)
		_exhaust_flames.append(flame)

	# 4 Wheels (rubber tire + metallic chrome rim + arcane glow ring)
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color("16191F")
	tire_mat.roughness = 0.88
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("C9D6E8")
	rim_mat.metallic = 0.96
	rim_mat.roughness = 0.12

	var wheel_pos := [
		Vector3(-1.02, 0.0, 1.28),
		Vector3(1.02, 0.0, 1.28),
		Vector3(-1.06, 0.0, -1.28),
		Vector3(1.06, 0.0, -1.28),
	]
	for wp in wheel_pos:
		var pivot := Node3D.new()
		pivot.position = wp
		_car_root.add_child(pivot)
		_wheels.append(pivot)

		var tire := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.40
		tm.bottom_radius = 0.40
		tm.height = 0.34
		tm.radial_segments = 24
		tire.mesh = tm
		tire.rotation_degrees.z = 90.0
		tire.material_override = tire_mat
		pivot.add_child(tire)

		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.25
		hm.bottom_radius = 0.25
		hm.height = 0.37
		hm.radial_segments = 16
		hub.mesh = hm
		hub.rotation_degrees.z = 90.0
		hub.material_override = rim_mat
		pivot.add_child(hub)

	# Diegetic floating Spell Orb behind rear spoiler
	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = Color("00E5FF")
	_orb_mat.emission_enabled = true
	_orb_mat.emission = Color("00E5FF")
	_orb_mat.emission_energy_multiplier = 3.8
	_orb_mat.roughness = 0.1

	_orb_mesh = MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.22
	om.height = 0.44
	om.radial_segments = 20
	om.rings = 10
	_orb_mesh.mesh = om
	_orb_mesh.position = Vector3(0.0, 1.38, -2.55)
	_orb_mesh.material_override = _orb_mat
	_car_root.add_child(_orb_mesh)


func _build_dust_particles() -> void:
	_dust_particles = GPUParticles3D.new()
	_dust_particles.amount = 96
	_dust_particles.lifetime = 5.5
	_dust_particles.preprocess = 2.0
	_dust_particles.position = Vector3(0.0, 2.2, 0.0)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(14.0, 3.0, 14.0)
	pmat.gravity = Vector3(0.55, 0.08, 0.12)
	pmat.initial_velocity_min = 0.3
	pmat.initial_velocity_max = 1.1
	pmat.scale_min = 0.6
	pmat.scale_max = 1.5
	_dust_particles.process_material = pmat

	var quad := BoxMesh.new()
	quad.size = Vector3(0.045, 0.045, 0.045)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("FFD2A1")
	dmat.emission_enabled = true
	dmat.emission = Color("FF9A47")
	dmat.emission_energy_multiplier = 1.3
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = dmat
	_dust_particles.draw_pass_1 = quad
	add_child(_dust_particles)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = GameSettings.fov
	_camera.position = _cam_target_pos
	add_child(_camera)
	_camera.look_at(_cam_target_look, Vector3.UP)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
