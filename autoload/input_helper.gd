extends Node
## DS4Windows-aware input, curve tuning, glyph switching, and prioritized rumble engine.
## Registers all semantic Arcane Racer actions dynamically with device = -1.

signal active_device_changed(device_kind: String) # "joypad" | "keyboard"
signal joypads_changed()

var active_device_kind: String = "joypad"
var active_joy_id: int = 0

var _rumble_remaining: float = 0.0
var _rumble_priority: int = -1

const GLYPHS := {
	"playstation": {
		"accelerate": "R2",
		"brake": "L2",
		"steer_left": "LS ◀",
		"steer_right": "LS ▶",
		"handbrake": "✕",
		"boost_stunt": "○",
		"spell_fire": "□",
		"spell_fire_back": "R3 / ▼",
		"spell_cycle": "△",
		"spell_drop": "D-Pad ▼",
		"relic_activate": "L1",
		"camera_switch": "R1",
		"look_back": "L3",
		"rewind": "Share",
		"pause": "Options",
		"menu_tab_prev": "L1",
		"menu_tab_next": "R1",
		"ui_confirm": "✕",
		"ui_back": "○",
		"shift_up": "R1",
		"shift_down": "L1",
	},
	"xbox": {
		"accelerate": "RT",
		"brake": "LT",
		"steer_left": "LS ◀",
		"steer_right": "LS ▶",
		"handbrake": "A",
		"boost_stunt": "B",
		"spell_fire": "X",
		"spell_fire_back": "RS / ▼",
		"spell_cycle": "Y",
		"spell_drop": "D-Pad ▼",
		"relic_activate": "LB",
		"camera_switch": "RB",
		"look_back": "LS",
		"rewind": "View",
		"pause": "Menu",
		"menu_tab_prev": "LB",
		"menu_tab_next": "RB",
		"ui_confirm": "A",
		"ui_back": "B",
		"shift_up": "RB",
		"shift_down": "LB",
	},
	"keyboard": {
		"accelerate": "W / ↑",
		"brake": "S / ↓",
		"steer_left": "A / ◀",
		"steer_right": "D / ▶",
		"handbrake": "Space",
		"boost_stunt": "Shift",
		"spell_fire": "E",
		"spell_fire_back": "Q",
		"spell_cycle": "Tab",
		"spell_drop": "G",
		"relic_activate": "R",
		"camera_switch": "C",
		"look_back": "V",
		"rewind": "Z",
		"pause": "Esc",
		"menu_tab_prev": "Q",
		"menu_tab_next": "E",
		"ui_confirm": "Enter",
		"ui_back": "Esc",
		"shift_up": "X",
		"shift_down": "F",
	}
}


func _ready() -> void:
	_register_default_actions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		active_joy_id = pads[0]
		active_device_kind = "joypad"
	else:
		active_device_kind = "keyboard"


func _process(delta: float) -> void:
	if _rumble_remaining > 0.0:
		var real_dt := delta / maxf(Engine.time_scale, 0.05)
		_rumble_remaining -= real_dt
		if _rumble_remaining <= 0.0:
			_rumble_remaining = 0.0
			_rumble_priority = -1


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			active_joy_id = jb.device
			_set_device_kind("joypad")
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.28:
			active_joy_id = jm.device
			_set_device_kind("joypad")
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			_set_device_kind("keyboard")


func _set_device_kind(kind: String) -> void:
	if active_device_kind != kind:
		active_device_kind = kind
		active_device_changed.emit(kind)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		active_joy_id = device
		_set_device_kind("joypad")
	else:
		var pads := Input.get_connected_joypads()
		if pads.is_empty():
			_set_device_kind("keyboard")
		else:
			active_joy_id = pads[0]
	joypads_changed.emit()


func _register_default_actions() -> void:
	# Driving (analog triggers + stick + keyboard fallbacks)
	_ensure_action("accelerate")
	_add_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_key("accelerate", KEY_W)
	_add_key("accelerate", KEY_UP)

	_ensure_action("brake")
	_add_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_key("brake", KEY_S)
	_add_key("brake", KEY_DOWN)

	_ensure_action("steer_left")
	_add_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_add_key("steer_left", KEY_A)
	_add_key("steer_left", KEY_LEFT)

	_ensure_action("steer_right")
	_add_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_add_key("steer_right", KEY_D)
	_add_key("steer_right", KEY_RIGHT)

	_ensure_action("stunt_pitch_up")
	_add_axis("stunt_pitch_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_key("stunt_pitch_up", KEY_W)

	_ensure_action("stunt_pitch_down")
	_add_axis("stunt_pitch_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_key("stunt_pitch_down", KEY_S)

	# Face buttons (SDL layout: A=Cross, B=Circle, X=Square, Y=Triangle)
	_ensure_action("handbrake")
	_add_btn("handbrake", JOY_BUTTON_A)
	_add_key("handbrake", KEY_SPACE)

	_ensure_action("boost_stunt")
	_add_btn("boost_stunt", JOY_BUTTON_B)
	_add_key("boost_stunt", KEY_SHIFT)

	_ensure_action("spell_fire")
	_add_btn("spell_fire", JOY_BUTTON_X)
	_add_key("spell_fire", KEY_E)

	_ensure_action("spell_cycle")
	_add_btn("spell_cycle", JOY_BUTTON_Y)
	_add_key("spell_cycle", KEY_TAB)

	_ensure_action("spell_fire_back")
	_add_btn("spell_fire_back", JOY_BUTTON_RIGHT_STICK)
	_add_key("spell_fire_back", KEY_Q)

	_ensure_action("spell_drop")
	_add_btn("spell_drop", JOY_BUTTON_DPAD_DOWN)
	_add_key("spell_drop", KEY_G)

	# Shoulders, sticks, utility
	_ensure_action("relic_activate")
	_add_btn("relic_activate", JOY_BUTTON_LEFT_SHOULDER)
	_add_key("relic_activate", KEY_R)

	_ensure_action("camera_switch")
	_add_btn("camera_switch", JOY_BUTTON_RIGHT_SHOULDER)
	_add_key("camera_switch", KEY_C)

	_ensure_action("look_back")
	_add_btn("look_back", JOY_BUTTON_LEFT_STICK)
	_add_key("look_back", KEY_V)

	_ensure_action("rewind")
	_add_btn("rewind", JOY_BUTTON_BACK)
	_add_key("rewind", KEY_Z)

	_ensure_action("pause")
	_add_btn("pause", JOY_BUTTON_START)
	_add_key("pause", KEY_ESCAPE)

	# Menu tab switching (L1/R1)
	_ensure_action("menu_tab_prev")
	_add_btn("menu_tab_prev", JOY_BUTTON_LEFT_SHOULDER)
	_add_key("menu_tab_prev", KEY_Q)

	_ensure_action("menu_tab_next")
	_add_btn("menu_tab_next", JOY_BUTTON_RIGHT_SHOULDER)
	_add_key("menu_tab_next", KEY_E)

	# Ensure Cross (A) & Circle (B) work with built-in UI focus navigation
	_ensure_joy_btn_on_existing("ui_accept", JOY_BUTTON_A)
	_ensure_joy_btn_on_existing("ui_cancel", JOY_BUTTON_B)
	_ensure_joy_btn_on_existing("ui_up", JOY_BUTTON_DPAD_UP)
	_ensure_joy_btn_on_existing("ui_down", JOY_BUTTON_DPAD_DOWN)
	_ensure_joy_btn_on_existing("ui_left", JOY_BUTTON_DPAD_LEFT)
	_ensure_joy_btn_on_existing("ui_right", JOY_BUTTON_DPAD_RIGHT)


func _ensure_action(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.05)


func _ensure_joy_btn_on_existing(action_name: String, button_idx: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		return
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton and ev.button_index == button_idx:
			return
	_add_btn(action_name, button_idx)


func _add_btn(action_name: String, button_idx: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button_idx
	InputMap.action_add_event(action_name, ev)


func _add_axis(action_name: String, axis_idx: JoyAxis, axis_value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis_idx
	ev.axis_value = axis_value
	InputMap.action_add_event(action_name, ev)


func _add_key(action_name: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	InputMap.action_add_event(action_name, ev)


# --- Analog Reading with Deadzone & Linearity ---

func get_left_stick_raw() -> Vector2:
	return _get_stick_raw(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)


func get_right_stick_raw() -> Vector2:
	return _get_stick_raw(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)


func _get_stick_raw(axis_x: JoyAxis, axis_y: JoyAxis) -> Vector2:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return Vector2.ZERO
	var dev := active_joy_id if active_joy_id in pads else pads[0]
	return Vector2(Input.get_joy_axis(dev, axis_x), Input.get_joy_axis(dev, axis_y))


func apply_radial_deadzone_and_curve(raw_val: float, dz_in: float, dz_out: float, linearity: float) -> float:
	var mag := absf(raw_val)
	if mag <= dz_in:
		return 0.0
	var span := maxf(dz_out - dz_in, 0.05)
	var norm := clampf((mag - dz_in) / span, 0.0, 1.0)
	var exponent := pow(2.0, (linearity - 0.5) * 3.5)
	return signf(raw_val) * pow(norm, exponent)


func get_steer_curved() -> float:
	var key_steer := Input.get_axis("steer_left", "steer_right")
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return key_steer
	var raw_x := get_left_stick_raw().x
	var curved_x := apply_radial_deadzone_and_curve(
		raw_x,
		GameSettings.steer_deadzone_inside,
		GameSettings.steer_deadzone_outside,
		GameSettings.steer_linearity
	)
	if absf(curved_x) >= absf(key_steer):
		return curved_x
	return key_steer


func get_left_stick_curved() -> Vector2:
	var raw := get_left_stick_raw()
	return Vector2(
		apply_radial_deadzone_and_curve(raw.x, GameSettings.steer_deadzone_inside, GameSettings.steer_deadzone_outside, GameSettings.steer_linearity),
		apply_radial_deadzone_and_curve(raw.y, GameSettings.steer_deadzone_inside, GameSettings.steer_deadzone_outside, GameSettings.steer_linearity)
	)


func get_throttle() -> float:
	var trigger := _read_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var kb := 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	return maxf(trigger, kb)


func get_brake() -> float:
	var trigger := _read_trigger(JOY_AXIS_TRIGGER_LEFT)
	var kb := 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	return maxf(trigger, kb)


func _read_trigger(axis: JoyAxis) -> float:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return 0.0
	var dev := active_joy_id if active_joy_id in pads else pads[0]
	var val := clampf(Input.get_joy_axis(dev, axis), 0.0, 1.0)
	var dz := GameSettings.trigger_deadzone
	if val <= dz:
		return 0.0
	return clampf((val - dz) / maxf(1.0 - dz, 0.05), 0.0, 1.0)


# --- DS4Windows Diagnostics ---

func get_connected_joypads_info() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for dev_id in Input.get_connected_joypads():
		var jname := Input.get_joy_name(dev_id)
		var lower := jname.to_lower()
		var is_xinput := ("xbox" in lower) or ("xinput" in lower)
		var is_ds := ("ps4" in lower) or ("ps5" in lower) or ("dualshock" in lower) or ("dualsense" in lower) or ("wireless controller" in lower)
		list.append({
			"id": dev_id,
			"name": jname,
			"guid": Input.get_joy_guid(dev_id),
			"is_xinput": is_xinput,
			"is_playstation": is_ds,
		})
	return list


func has_potential_double_input() -> bool:
	var info := get_connected_joypads_info()
	if info.size() < 2:
		return false
	var found_x := false
	var found_ps := false
	for entry in info:
		if entry["is_xinput"]:
			found_x = true
		if entry["is_playstation"]:
			found_ps = true
	return found_x and found_ps


func get_glyph(action_name: String) -> String:
	var mode := GameSettings.get_effective_glyph_mode()
	var table: Dictionary = GLYPHS.get(mode, GLYPHS["playstation"])
	return str(table.get(action_name, action_name.to_upper()))


# --- Prioritized Controller Rumble ---

func rumble(weak: float, strong: float, duration: float, priority: int = 1) -> void:
	if not GameSettings.vibration_enabled or GameSettings.vibration_strength <= 0.001:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	if _rumble_remaining > 0.0 and priority < _rumble_priority:
		return

	var dev := active_joy_id if active_joy_id in pads else pads[0]
	var mult := GameSettings.vibration_strength
	Input.start_joy_vibration(dev, clampf(weak * mult, 0.0, 1.0), clampf(strong * mult, 0.0, 1.0), maxf(duration, 0.02))
	_rumble_remaining = maxf(duration, 0.02)
	_rumble_priority = priority


func stop_rumble() -> void:
	for dev_id in Input.get_connected_joypads():
		Input.stop_joy_vibration(dev_id)
	_rumble_remaining = 0.0
	_rumble_priority = -1


func rumble_ui_tick() -> void:
	rumble(0.14, 0.0, 0.04, 0)

func rumble_curb() -> void:
	rumble(0.28, 0.08, 0.08, 0)

func rumble_drift() -> void:
	rumble(0.35, 0.25, 0.14, 1)

func rumble_spell() -> void:
	rumble(0.60, 0.45, 0.18, 2)

func rumble_boost() -> void:
	rumble(0.45, 0.75, 0.28, 3)

func rumble_crash() -> void:
	rumble(0.95, 1.00, 0.42, 4)
