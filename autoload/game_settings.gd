extends Node
## Persistent settings autoload for Arcane Racer (Godot 4.8).
## Covers all 5 roadmap categories: Controls, Assists, HUD/Accessibility, Video, Audio.

signal settings_changed(section: String, key: String, value: Variant)
signal glyph_mode_changed(resolved_mode: String)
signal video_settings_applied()
signal audio_settings_applied()
signal settings_saved()

const SAVE_PATH := "user://arcane_racer_settings.cfg"

# --- Controls (PS4 via DS4Windows tuned defaults) ---
var steer_deadzone_inside: float = 0.08
var steer_deadzone_outside: float = 0.98
var steer_linearity: float = 0.55 # 0.50 = linear; higher softens micro-adjustments around center
var trigger_deadzone: float = 0.05
var vibration_enabled: bool = true
var vibration_strength: float = 1.0
var glyph_mode: String = "playstation" # "playstation" | "xbox" | "keyboard" | "auto"
var invert_y_camera: bool = false
var ignore_unfocused_joypad: bool = false

# --- Assists & Difficulty ---
# 0: Tourist, 1: Rookie, 2: Pro, 3: Elite, 4: Arcane Master
var ai_difficulty: int = 1
var abs_enabled: bool = true
var traction_control: bool = true
var stability_control: bool = true
var steering_mode: String = "standard" # "standard" | "simulation"
var transmission: String = "auto" # "auto" | "manual"
var spells_enabled: bool = true # Toggle off for Pure Race

# --- HUD & Accessibility ---
var proximity_radar: bool = true
var ui_scale_mode: String = "standard" # "mini" | "standard" | "expanded"
var show_time_splits: bool = true
var moving_backgrounds: bool = true
var offline_game_speed: float = 1.0 # 0.50 - 1.00 slow-motion accessibility slider

# --- Video (Intel Core Ultra 5 friendly presets) ---
var graphics_preset: String = "balanced" # "performance" | "balanced" | "quality"
var fullscreen: bool = false
var vsync_mode: int = DisplayServer.VSYNC_DISABLED
var fov: float = 62.0
var motion_blur: String = "short" # "off" | "short" | "long"
var volumetric_fog_enabled: bool = false
var msaa_level: int = 0 # 0: Disabled, 1: 2x, 2: 4x
var render_scale: float = 1.0

# --- Audio (0.0 to 1.0 linear) ---
var master_volume: float = 0.85
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var ambience_volume: float = 0.75

# --- Session Loadout (shared between Garage, Grimoire, and upcoming Race scene) ---
var selected_car_id: String = "interceptor"
var selected_paint_id: String = "obsidian_cyan"
var selected_relic_id: String = "aether_surge"
var selected_runes: Array[String] = ["adaptive_ward", "apex_drifter", "overclock_core"]
var selected_deck: Array[String] = [
	"nitro_surge", "arcane_bolt", "shunt_blast", "shock_dome",
	"mirage_mine", "aegis_shield", "vortex_pull", "backfire_nova"
]
var active_modifiers: Array[String] = [] # e.g. "LOWGRAV", "SUNSTORM"

const AI_DIFFICULTY_NAMES := ["Tourist", "Rookie", "Pro", "Elite", "Arcane Master"]
const AI_DIFFICULTY_BONUS := [0, 10, 25, 45, 65] # % bonus Essence/XP


func _ready() -> void:
	load_settings()
	apply_all()


func set_setting(section: String, key: String, value: Variant, auto_apply: bool = true) -> void:
	if not (key in self):
		push_warning("GameSettings: Unknown setting key '%s'" % key)
		return
	set(key, value)
	settings_changed.emit(section, key, value)
	if auto_apply:
		match section:
			"audio":
				apply_audio()
			"video":
				apply_video()
			"controls":
				apply_controls()
				if key == "glyph_mode":
					glyph_mode_changed.emit(get_effective_glyph_mode())
			"hud":
				apply_gameplay_speed()
				if key == "moving_backgrounds":
					video_settings_applied.emit()


func apply_preset(preset_name: String) -> void:
	graphics_preset = preset_name
	match preset_name:
		"performance":
			# Fastest mode for integrated graphics: no fog/SSAO/glow, 2 shadow splits, 80% scale
			volumetric_fog_enabled = false
			render_scale = 0.80
			motion_blur = "off"
		"balanced":
			# Sweet spot: native 100% scale, ACES + subtle glow + exponential fog, no raymarched fog/SSAO
			volumetric_fog_enabled = false
			render_scale = 1.0
			motion_blur = "short"
		"quality":
			# Full showcase mode: volumetric fog + SSAO + 4 shadow splits (MSAA stays startup-only)
			volumetric_fog_enabled = true
			render_scale = 1.0
			motion_blur = "long"
	apply_video()
	settings_changed.emit("video", "graphics_preset", preset_name)


func apply_all() -> void:
	apply_controls()
	apply_audio()
	apply_video()
	apply_gameplay_speed()


func apply_controls() -> void:
	ProjectSettings.set_setting(
		"input_devices/joypads/ignore_joypad_on_unfocused_application",
		ignore_unfocused_joypad
	)
	if Input.has_method("set_ignore_joypad_on_unfocused_application"):
		Input.call("set_ignore_joypad_on_unfocused_application", ignore_unfocused_joypad)


func apply_audio() -> void:
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("SFX", sfx_volume)
	_set_bus_linear("Ambience", ambience_volume)
	audio_settings_applied.emit()


func _set_bus_linear(bus_name: String, linear_vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(linear_vol, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.0001)))


func apply_video() -> void:
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
	DisplayServer.window_set_vsync_mode(vsync_mode as DisplayServer.VSyncMode)

	var vp := get_viewport()
	if vp != null:
		var target_msaa: Viewport.MSAA = clampi(msaa_level, 0, 2) as Viewport.MSAA
		if vp.msaa_3d != target_msaa:
			vp.msaa_3d = target_msaa
		vp.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)
	video_settings_applied.emit()


func apply_gameplay_speed() -> void:
	Engine.time_scale = clampf(offline_game_speed, 0.5, 1.0)


func get_essence_bonus_percent() -> int:
	var bonus := 0
	if ai_difficulty >= 0 and ai_difficulty < AI_DIFFICULTY_BONUS.size():
		bonus += AI_DIFFICULTY_BONUS[ai_difficulty]
	if not abs_enabled:
		bonus += 10
	if not traction_control:
		bonus += 15
	if not stability_control:
		bonus += 10
	if steering_mode == "simulation":
		bonus += 10
	if transmission == "manual":
		bonus += 15
	return bonus # Max +125%


func get_essence_bonus_multiplier() -> float:
	return 1.0 + (float(get_essence_bonus_percent()) / 100.0)


func get_difficulty_name() -> String:
	if ai_difficulty >= 0 and ai_difficulty < AI_DIFFICULTY_NAMES.size():
		return AI_DIFFICULTY_NAMES[ai_difficulty]
	return "Rookie"


func get_effective_glyph_mode() -> String:
	if glyph_mode != "auto":
		return glyph_mode
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "keyboard"
	var pad_name := Input.get_joy_name(pads[0]).to_lower()
	if "ps4" in pad_name or "ps5" in pad_name or "dualshock" in pad_name or "dualsense" in pad_name or "sony" in pad_name or "wireless controller" in pad_name:
		return "playstation"
	return "xbox"


func save_settings() -> void:
	var cfg := ConfigFile.new()
	# Controls
	cfg.set_value("controls", "steer_deadzone_inside", steer_deadzone_inside)
	cfg.set_value("controls", "steer_deadzone_outside", steer_deadzone_outside)
	cfg.set_value("controls", "steer_linearity", steer_linearity)
	cfg.set_value("controls", "trigger_deadzone", trigger_deadzone)
	cfg.set_value("controls", "vibration_enabled", vibration_enabled)
	cfg.set_value("controls", "vibration_strength", vibration_strength)
	cfg.set_value("controls", "glyph_mode", glyph_mode)
	cfg.set_value("controls", "invert_y_camera", invert_y_camera)
	cfg.set_value("controls", "ignore_unfocused_joypad", ignore_unfocused_joypad)
	# Assists
	cfg.set_value("assists", "ai_difficulty", ai_difficulty)
	cfg.set_value("assists", "abs_enabled", abs_enabled)
	cfg.set_value("assists", "traction_control", traction_control)
	cfg.set_value("assists", "stability_control", stability_control)
	cfg.set_value("assists", "steering_mode", steering_mode)
	cfg.set_value("assists", "transmission", transmission)
	cfg.set_value("assists", "spells_enabled", spells_enabled)
	# HUD
	cfg.set_value("hud", "proximity_radar", proximity_radar)
	cfg.set_value("hud", "ui_scale_mode", ui_scale_mode)
	cfg.set_value("hud", "show_time_splits", show_time_splits)
	cfg.set_value("hud", "moving_backgrounds", moving_backgrounds)
	cfg.set_value("hud", "offline_game_speed", offline_game_speed)
	# Video
	cfg.set_value("video", "graphics_preset", graphics_preset)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync_mode", vsync_mode)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "motion_blur", motion_blur)
	cfg.set_value("video", "volumetric_fog_enabled", volumetric_fog_enabled)
	cfg.set_value("video", "msaa_level", msaa_level)
	cfg.set_value("video", "render_scale", render_scale)
	# Audio
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	# Loadout
	cfg.set_value("loadout", "selected_car_id", selected_car_id)
	cfg.set_value("loadout", "selected_paint_id", selected_paint_id)
	cfg.set_value("loadout", "selected_relic_id", selected_relic_id)

	var err := cfg.save(SAVE_PATH)
	if err == OK:
		settings_saved.emit()
	else:
		push_error("GameSettings: Failed to save settings (%s)" % error_string(err))


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	# Controls
	steer_deadzone_inside = clampf(float(cfg.get_value("controls", "steer_deadzone_inside", steer_deadzone_inside)), 0.0, 0.35)
	steer_deadzone_outside = clampf(float(cfg.get_value("controls", "steer_deadzone_outside", steer_deadzone_outside)), 0.65, 1.0)
	steer_linearity = clampf(float(cfg.get_value("controls", "steer_linearity", steer_linearity)), 0.1, 0.9)
	trigger_deadzone = clampf(float(cfg.get_value("controls", "trigger_deadzone", trigger_deadzone)), 0.0, 0.25)
	vibration_enabled = bool(cfg.get_value("controls", "vibration_enabled", vibration_enabled))
	vibration_strength = clampf(float(cfg.get_value("controls", "vibration_strength", vibration_strength)), 0.0, 1.0)
	glyph_mode = str(cfg.get_value("controls", "glyph_mode", glyph_mode))
	invert_y_camera = bool(cfg.get_value("controls", "invert_y_camera", invert_y_camera))
	ignore_unfocused_joypad = bool(cfg.get_value("controls", "ignore_unfocused_joypad", ignore_unfocused_joypad))
	# Assists
	ai_difficulty = clampi(int(cfg.get_value("assists", "ai_difficulty", ai_difficulty)), 0, 4)
	abs_enabled = bool(cfg.get_value("assists", "abs_enabled", abs_enabled))
	traction_control = bool(cfg.get_value("assists", "traction_control", traction_control))
	stability_control = bool(cfg.get_value("assists", "stability_control", stability_control))
	steering_mode = str(cfg.get_value("assists", "steering_mode", steering_mode))
	transmission = str(cfg.get_value("assists", "transmission", transmission))
	spells_enabled = bool(cfg.get_value("assists", "spells_enabled", spells_enabled))
	# HUD
	proximity_radar = bool(cfg.get_value("hud", "proximity_radar", proximity_radar))
	ui_scale_mode = str(cfg.get_value("hud", "ui_scale_mode", ui_scale_mode))
	show_time_splits = bool(cfg.get_value("hud", "show_time_splits", show_time_splits))
	moving_backgrounds = bool(cfg.get_value("hud", "moving_backgrounds", moving_backgrounds))
	offline_game_speed = clampf(float(cfg.get_value("hud", "offline_game_speed", offline_game_speed)), 0.5, 1.0)
	# Video
	graphics_preset = str(cfg.get_value("video", "graphics_preset", graphics_preset))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync_mode = int(cfg.get_value("video", "vsync_mode", vsync_mode))
	fov = clampf(float(cfg.get_value("video", "fov", fov)), 50.0, 95.0)
	motion_blur = str(cfg.get_value("video", "motion_blur", motion_blur))
	volumetric_fog_enabled = bool(cfg.get_value("video", "volumetric_fog_enabled", volumetric_fog_enabled))
	msaa_level = clampi(int(cfg.get_value("video", "msaa_level", msaa_level)), 0, 2)
	render_scale = clampf(float(cfg.get_value("video", "render_scale", render_scale)), 0.5, 1.0)
	# Audio
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", ambience_volume)), 0.0, 1.0)
	# Loadout
	selected_car_id = str(cfg.get_value("loadout", "selected_car_id", selected_car_id))
	selected_paint_id = str(cfg.get_value("loadout", "selected_paint_id", selected_paint_id))
	selected_relic_id = str(cfg.get_value("loadout", "selected_relic_id", selected_relic_id))


func reset_defaults() -> void:
	steer_deadzone_inside = 0.08
	steer_deadzone_outside = 0.98
	steer_linearity = 0.55
	trigger_deadzone = 0.05
	vibration_enabled = true
	vibration_strength = 1.0
	glyph_mode = "playstation"
	invert_y_camera = false
	ignore_unfocused_joypad = false

	ai_difficulty = 1
	abs_enabled = true
	traction_control = true
	stability_control = true
	steering_mode = "standard"
	transmission = "auto"
	spells_enabled = true

	proximity_radar = true
	ui_scale_mode = "standard"
	show_time_splits = true
	moving_backgrounds = true
	offline_game_speed = 1.0

	graphics_preset = "balanced"
	fullscreen = false
	vsync_mode = DisplayServer.VSYNC_DISABLED
	fov = 62.0
	motion_blur = "short"
	volumetric_fog_enabled = false
	msaa_level = 0
	render_scale = 1.0

	master_volume = 0.85
	music_volume = 0.70
	sfx_volume = 0.85
	ambience_volume = 0.75

	apply_all()
	save_settings()
