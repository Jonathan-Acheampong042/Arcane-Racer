extends RigidBody3D
## Arcane Racer — Step 3 Jolt Arcade Vehicle Controller
## 4-wheel raycast spring-damper suspension, analog R2/L2 + curve tuning,
## handbrake drift with Boost Mana charging, boost burst, grounded contact shadow,
## animated wheels/flames/relic orb, and lightweight looping procedural audio.

signal boost_pad_hit()

const CAR_SHADER := preload("res://shaders/vehicle/arcane_car_body.gdshader")

const PAINT_PRESETS := {
	"obsidian_cyan": {"paint": Color("101B2D"), "wear": Color("243B55"), "rim": Color("00E5FF"), "metallic": 0.90, "rough_paint": 0.14, "wear_amt": 0.08},
	"canyon_rust": {"paint": Color("7D523A"), "wear": Color("472213"), "rim": Color("FF8C3B"), "metallic": 0.78, "rough_paint": 0.22, "wear_amt": 0.42},
	"gilded_solar": {"paint": Color("C89128"), "wear": Color("3B2A14"), "rim": Color("FFD54F"), "metallic": 0.96, "rough_paint": 0.11, "wear_amt": 0.12},
	"void_violet": {"paint": Color("2C144A"), "wear": Color("140A24"), "rim": Color("C57BFF"), "metallic": 0.88, "rough_paint": 0.15, "wear_amt": 0.10},
	"chrome_mirage": {"paint": Color("D8E4F2"), "wear": Color("5E6C7F"), "rim": Color("6FF7FF"), "metallic": 1.0, "rough_paint": 0.06, "wear_amt": 0.05},
}

const RELIC_COLORS := {
	"aether_surge": Color("00E5FF"),
	"solar_flare": Color("FFB300"),
	"void_anchor": Color("B36BFF"),
	"iron_bastion": Color("22E58B"),
}

const CAR_TUNING := {
	"interceptor": {"scale": Vector3(1.0, 0.96, 1.05), "wheel_r": 0.40, "top_speed": 58.0, "boost_speed": 74.0, "accel": 42000.0, "steer_torque": 12200.0, "drift_grip": 2.9, "norm_grip": 11.2, "wing_h": 1.02},
	"sandviper": {"scale": Vector3(1.06, 1.06, 0.94), "wheel_r": 0.46, "top_speed": 54.0, "boost_speed": 70.0, "accel": 45000.0, "steer_torque": 13400.0, "drift_grip": 2.5, "norm_grip": 10.6, "wing_h": 0.90},
	"ironclad": {"scale": Vector3(1.12, 1.10, 1.06), "wheel_r": 0.44, "top_speed": 53.0, "boost_speed": 68.0, "accel": 39500.0, "steer_torque": 10800.0, "drift_grip": 3.2, "norm_grip": 10.2, "wing_h": 0.96},
	"solar_apex": {"scale": Vector3(1.04, 0.86, 1.10), "wheel_r": 0.38, "top_speed": 63.0, "boost_speed": 79.0, "accel": 46000.0, "steer_torque": 13200.0, "drift_grip": 2.7, "norm_grip": 12.2, "wing_h": 1.10},
}

const WHEEL_MOUNTS: Array[Vector3] = [
	Vector3(-1.00, 0.14, -1.28), # Front Left  (forward is -Z)
	Vector3( 1.00, 0.14, -1.28), # Front Right
	Vector3(-1.04, 0.14,  1.28), # Rear Left
	Vector3( 1.04, 0.14,  1.28), # Rear Right
]

const SUSPENSION_REST: float = 0.72
const SPRING_K: float = 43000.0
const SPRING_DAMP: float = 5400.0
const MAX_SUSP_FORCE: float = 28000.0

var controls_enabled: bool = false
var is_drifting: bool = false
var is_boosting: bool = false
var is_grounded: bool = false
var boost_mana: float = 65.0
var speed_kmh: float = 0.0
var max_speed_kmh: float = 0.0
var current_gear: String = "1"
var drift_score: float = 0.0
var active_drift_gain: float = 0.0
var wheels_grounded_count: int = 0
var _boost_pad_timer: float = 0.0

var _tune_top_speed: float = 58.0
var _tune_boost_speed: float = 74.0
var _tune_accel: float = 42000.0
var _tune_steer: float = 12200.0
var _tune_drift_grip: float = 2.9
var _tune_norm_grip: float = 11.2
var _wheel_radius: float = 0.40
var _base_gravity: float = 24.0

var _visual_root: Node3D
var _wheel_pivots: Array[Node3D] = []
var _wheel_spin_meshes: Array[Node3D] = []
var _exhaust_flames: Array[MeshInstance3D] = []
var _flame_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _orb_node: MeshInstance3D
var _orb_mat: StandardMaterial3D
var _shadow_quad: MeshInstance3D
var _drift_particles_l: GPUParticles3D
var _drift_particles_r: GPUParticles3D
var _body_mat: ShaderMaterial

var _wheel_compression: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _wheel_spin_angle: float = 0.0
var _visual_steer_angle: float = 0.0
var _time_acc: float = 0.0
var _drift_rumble_cd: float = 0.0
var _air_time: float = 0.0
var _pad_hit_cooldown: float = 0.0

var _pending_reset: bool = false
var _reset_transform: Transform3D = Transform3D.IDENTITY

var _audio_engine: AudioStreamPlayer
var _audio_drift: AudioStreamPlayer
var _audio_boost: AudioStreamPlayer


func _ready() -> void:
	var mat_phys := PhysicsMaterial.new()
	mat_phys.friction = 0.06
	mat_phys.bounce = 0.08
	physics_material_override = mat_phys
	contact_monitor = true
	max_contacts_reported = 6

	_apply_tuning_from_settings()
	_build_visuals()
	_build_contact_shadow()
	_build_drift_particles()
	_build_audio()


func _apply_tuning_from_settings() -> void:
	var car_id: String = GameSettings.selected_car_id
	var spec: Dictionary = CAR_TUNING.get(car_id, CAR_TUNING["interceptor"]) as Dictionary
	_tune_top_speed = float(spec["top_speed"])
	_tune_boost_speed = float(spec["boost_speed"])
	_tune_accel = float(spec["accel"])
	_tune_steer = float(spec["steer_torque"])
	_tune_drift_grip = float(spec["drift_grip"])
	_tune_norm_grip = float(spec["norm_grip"])
	_wheel_radius = float(spec["wheel_r"])
	_base_gravity = 14.5 if GameSettings.active_modifiers.has("LOWGRAV") else 24.0


func request_reset(xf: Transform3D) -> void:
	_reset_transform = xf
	_pending_reset = true
	is_drifting = false
	is_boosting = false
	active_drift_gain = 0.0
	_air_time = 0.0


func trigger_boost_pad(boost_dir: Vector3) -> void:
	if _pad_hit_cooldown > 0.0:
		return
	_pad_hit_cooldown = 1.6
	boost_mana = minf(boost_mana + 30.0, 100.0)
	_boost_pad_timer = 1.15
	var flat_dir: Vector3 = boost_dir.normalized()
	apply_central_impulse(flat_dir * mass * 11.5)
	InputHelper.rumble_boost()
	boost_pad_hit.emit()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_reset:
		_pending_reset = false
		state.transform = _reset_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		return

	# Push car cleanly off Layer 2 guard walls so sharp BoxShape3D corners never rail-lock at speed
	var car_right: Vector3 = state.transform.basis.x
	for i in state.get_contact_count():
		var col_obj: Object = state.get_contact_collider_object(i)
		if not (col_obj is CollisionObject3D) or ((col_obj as CollisionObject3D).collision_layer & 2) == 0:
			continue
		var n: Vector3 = state.get_contact_local_normal(i)
		if absf(n.y) > 0.55:
			continue
		var push_dir := Vector3(n.x, 0.0, n.z)
		if push_dir.length_squared() < 0.001:
			continue
		push_dir = push_dir.normalized()

		# Subtract body origin because get_contact_local_position() is in global space
		var rel: Vector3 = state.get_contact_local_position(i) - state.transform.origin
		if push_dir.dot(Vector3(-rel.x, 0.0, -rel.z)) < 0.0:
			push_dir = -push_dir

		var v_into: float = state.linear_velocity.dot(push_dir)
		if v_into < 0.0:
			state.linear_velocity -= push_dir * v_into
			var kick: float = clampf(-v_into * 0.25, 1.0, 5.5) if v_into < -1.0 else 0.35
			state.linear_velocity += push_dir * kick

		# Gentle yaw peel away from the barrier (left wall -> negative Y yaw = turn right)
		var side: float = push_dir.dot(car_right)
		if absf(side) > 0.15:
			var target_yaw: float = -signf(side) * 0.45
			if (side > 0.0 and state.angular_velocity.y > target_yaw) or (side < 0.0 and state.angular_velocity.y < target_yaw):
				state.angular_velocity.y = lerpf(state.angular_velocity.y, target_yaw, 0.35)
		break


func _physics_process(delta: float) -> void:
	_time_acc += delta
	if _pad_hit_cooldown > 0.0:
		_pad_hit_cooldown = maxf(_pad_hit_cooldown - delta, 0.0)
	if _boost_pad_timer > 0.0:
		_boost_pad_timer = maxf(_boost_pad_timer - delta, 0.0)
	if _drift_rumble_cd > 0.0:
		_drift_rumble_cd = maxf(_drift_rumble_cd - delta, 0.0)

	# Custom arcade gravity (snappier hills & jumps than default 9.8)
	apply_central_force(Vector3.DOWN * _base_gravity * mass)

	var space := get_world_3d().direct_space_state
	var exclude_rids: Array[RID] = [get_rid()]

	var car_up: Vector3 = global_transform.basis.y
	var car_fwd: Vector3 = -global_transform.basis.z
	var car_right: Vector3 = global_transform.basis.x

	var avg_normal := Vector3.ZERO
	wheels_grounded_count = 0

	# 4-wheel raycast spring-damper suspension (Layer 1 = drivable road & canyon terrain)
	for i in 4:
		var mount_local: Vector3 = WHEEL_MOUNTS[i]
		var mount_world: Vector3 = global_transform * mount_local
		var ray_end: Vector3 = mount_world - car_up * (SUSPENSION_REST + _wheel_radius)
		var query := PhysicsRayQueryParameters3D.create(mount_world, ray_end, 1, exclude_rids)
		var hit: Dictionary = space.intersect_ray(query)

		if not hit.is_empty():
			wheels_grounded_count += 1
			var hit_pos: Vector3 = hit["position"] as Vector3
			var hit_nrm: Vector3 = (hit["normal"] as Vector3).normalized()
			avg_normal += hit_nrm

			var dist: float = (mount_world - hit_pos).length() - _wheel_radius
			var compression: float = clampf(SUSPENSION_REST - dist, 0.0, SUSPENSION_REST)
			_wheel_compression[i] = compression

			# Point velocity at suspension mount for accurate damping
			var rel_pos: Vector3 = mount_world - global_transform.origin
			var vel_at_mount: Vector3 = linear_velocity + angular_velocity.cross(rel_pos)
			var spring_vel: float = vel_at_mount.dot(car_up)

			var force_mag: float = compression * SPRING_K - spring_vel * SPRING_DAMP
			force_mag = clampf(force_mag, 0.0, MAX_SUSP_FORCE)
			var susp_force: Vector3 = car_up * force_mag
			apply_force(susp_force, rel_pos)
		else:
			_wheel_compression[i] = lerpf(_wheel_compression[i], 0.0, clampf(delta * 10.0, 0.0, 1.0))

	is_grounded = wheels_grounded_count > 0
	if is_grounded:
		avg_normal = avg_normal.normalized()
		_air_time = 0.0
	else:
		_air_time += delta

	var throttle: float = InputHelper.get_throttle() if controls_enabled else 0.0
	var brake_in: float = InputHelper.get_brake() if controls_enabled else 0.0
	var steer_in: float = InputHelper.get_steer_curved() if controls_enabled else 0.0
	var handbrake: bool = Input.is_action_pressed("handbrake") if controls_enabled else false
	var boost_held: bool = Input.is_action_pressed("boost_stunt") if controls_enabled else false

	_visual_steer_angle = lerpf(_visual_steer_angle, -steer_in * 0.42, clampf(delta * 12.0, 0.0, 1.0))

	# Speed decomposition
	var fwd_speed: float = linear_velocity.dot(car_fwd)
	var lat_speed: float = linear_velocity.dot(car_right)
	speed_kmh = absf(fwd_speed) * 3.6
	if speed_kmh > max_speed_kmh:
		max_speed_kmh = speed_kmh

	# Boost activation & mana drain
	var manual_boost: bool = controls_enabled and boost_held and boost_mana > 1.5 and (throttle > 0.05 or fwd_speed > 8.0)
	is_boosting = manual_boost or (_boost_pad_timer > 0.0)
	if manual_boost:
		boost_mana = maxf(boost_mana - delta * 26.0, 0.0)
		InputHelper.rumble(0.22, 0.14, 0.08, 1)
	elif not is_drifting:
		# Tiny passive trickle recharge so player is never permanently dry
		boost_mana = minf(boost_mana + delta * 2.2, 100.0)

	# Drive, braking, lateral tire grip, steering yaw
	if is_grounded:
		var drive_fwd: Vector3 = (car_fwd - avg_normal * car_fwd.dot(avg_normal)).normalized()
		var drive_right: Vector3 = drive_fwd.cross(avg_normal).normalized()
		var ground_ratio: float = clampf(float(wheels_grounded_count) / 3.0, 0.45, 1.0)

		var max_spd: float = _tune_boost_speed if is_boosting else _tune_top_speed
		var accel_scale: float = 1.62 if is_boosting else 1.0
		if not GameSettings.traction_control and absf(lat_speed) > 6.5 and throttle > 0.7:
			accel_scale *= 0.88

		if throttle > 0.01 or is_boosting:
			var effective_throttle: float = maxf(throttle, 0.92 if is_boosting else 0.0)
			if fwd_speed < max_spd:
				# Gentle torque taper near top speed
				var headroom: float = clampf(1.0 - maxf(fwd_speed, 0.0) / (max_spd * 1.15), 0.25, 1.0)
				apply_central_force(drive_fwd * _tune_accel * effective_throttle * accel_scale * headroom * ground_ratio)

		if brake_in > 0.01:
			if fwd_speed > 2.2:
				var brake_power: float = 46000.0 if GameSettings.abs_enabled else 52000.0
				apply_central_force(-drive_fwd * brake_power * brake_in * ground_ratio)
			elif fwd_speed > -20.0:
				apply_central_force(-drive_fwd * 24000.0 * brake_in * ground_ratio)
		elif not controls_enabled:
			# Hold car firmly on grid during 3-2-1 countdown
			apply_central_force(-linear_velocity * 9500.0)

		# Handbrake slowdown & drift initiation
		if handbrake and absf(fwd_speed) > 3.0:
			apply_central_force(-drive_fwd * signf(fwd_speed) * 11000.0)

		var drift_active: bool = (handbrake and absf(fwd_speed) > 10.0 and absf(steer_in) > 0.12) or (absf(lat_speed) > 6.5 and absf(fwd_speed) > 12.0)
		is_drifting = drift_active and controls_enabled

		if is_drifting:
			var charge_rate: float = clampf(absf(lat_speed) * 1.9, 6.0, 26.0)
			boost_mana = minf(boost_mana + charge_rate * delta, 100.0)
			var gain: float = charge_rate * 12.0 * delta
			active_drift_gain += gain
			drift_score += gain
			if _drift_rumble_cd <= 0.0:
				InputHelper.rumble_drift()
				_drift_rumble_cd = 0.09
		else:
			active_drift_gain = maxf(active_drift_gain - delta * 600.0, 0.0)

		# Lateral grip force (stops sideways ice-skating while enabling buttery drifts!)
		var sim_mult: float = 0.88 if GameSettings.steering_mode == "simulation" else 1.0
		var grip: float = (_tune_drift_grip if (handbrake or is_drifting) else _tune_norm_grip) * sim_mult
		if not GameSettings.stability_control and not handbrake:
			grip *= 0.82
		var lat_force: float = clampf(-lat_speed * mass * grip, -62000.0, 62000.0)
		apply_central_force(drive_right * lat_force * ground_ratio)

		# Subtle aerodynamic rolling drag when coasting
		if throttle <= 0.01 and not is_boosting and brake_in <= 0.01:
			apply_central_force(-drive_fwd * fwd_speed * 260.0)

		# Speed-sensitive steering yaw torque
		var speed_factor: float = clampf(absf(fwd_speed) / 9.5, 0.0, 1.0)
		var high_speed_taper: float = lerpf(1.0, 0.82, clampf((absf(fwd_speed) - 24.0) / 38.0, 0.0, 1.0))
		var drift_yaw_boost: float = 1.48 if (handbrake or is_drifting) else 1.0
		var reverse_sign: float = -1.0 if fwd_speed < -0.8 else 1.0
		var steer_torque_y: float = -steer_in * _tune_steer * speed_factor * high_speed_taper * drift_yaw_boost * reverse_sign
		apply_torque(avg_normal * steer_torque_y)

		# Keep chassis aligned cleanly to road slope (anti-roll / anti-flip)
		var tilt_axis: Vector3 = car_up.cross(avg_normal)
		apply_torque(tilt_axis * 19500.0 - angular_velocity * Vector3(2600.0, 1400.0, 2600.0))

		# Mild downforce at speed so hills stay planted without killing jumps
		apply_central_force(-avg_normal * minf(fwd_speed * fwd_speed * 3.8, 12000.0))
	else:
		is_drifting = false
		active_drift_gain = maxf(active_drift_gain - delta * 600.0, 0.0)
		# Gentle mid-air pitch control + upright stabilization so landings feel clean
		if controls_enabled:
			var pitch_in: float = Input.get_axis("stunt_pitch_up", "stunt_pitch_down")
			apply_torque(car_right * pitch_in * 3800.0)
			apply_torque(Vector3.UP * (-steer_in * 2400.0))
		var up_corr: Vector3 = car_up.cross(Vector3.UP)
		apply_torque(up_corr * 9000.0 - angular_velocity * 1100.0)

	_update_gear(fwd_speed)
	_update_visuals(delta, fwd_speed)
	_update_contact_shadow(space, exclude_rids)
	_update_audio(delta, fwd_speed)


func _update_gear(fwd_speed: float) -> void:
	if fwd_speed < -1.5:
		current_gear = "R"
		return
	var kmh: float = absf(fwd_speed) * 3.6
	if kmh < 5.0:
		current_gear = "N"
	elif kmh < 42.0:
		current_gear = "1"
	elif kmh < 82.0:
		current_gear = "2"
	elif kmh < 122.0:
		current_gear = "3"
	elif kmh < 164.0:
		current_gear = "4"
	elif kmh < 210.0:
		current_gear = "5"
	else:
		current_gear = "6"


func _update_visuals(delta: float, fwd_speed: float) -> void:
	_wheel_spin_angle -= (fwd_speed / maxf(_wheel_radius, 0.1)) * delta
	for i in 4:
		var mount: Vector3 = WHEEL_MOUNTS[i]
		var drop: float = SUSPENSION_REST - _wheel_compression[i]
		_wheel_pivots[i].position = Vector3(mount.x, mount.y - drop, mount.z)
		if i < 2:
			_wheel_pivots[i].rotation.y = _visual_steer_angle
		_wheel_spin_meshes[i].rotation.x = _wheel_spin_angle

	# Exhaust nitro flames react to throttle & boost
	var base_flame: float = 0.25 if controls_enabled else 0.12
	if is_boosting:
		base_flame = 1.9 + sin(_time_acc * 48.0) * 0.35
	elif InputHelper.get_throttle() > 0.2 and controls_enabled:
		base_flame = 0.65 + sin(_time_acc * 30.0) * 0.12
	for fl in _exhaust_flames:
		fl.scale = Vector3(1.25 if is_boosting else 0.85, base_flame, 1.25 if is_boosting else 0.85)
	if _flame_mat:
		_flame_mat.albedo_color = Color("FFB300") if is_boosting else Color("00E5FF")
		_flame_mat.emission = Color("FF9F1C") if is_boosting else Color("00E5FF")
		_flame_mat.emission_energy_multiplier = 6.2 if is_boosting else 3.2

	if _orb_node:
		_orb_node.position.y = 1.44 + sin(_time_acc * 3.1) * 0.08
		_orb_node.rotation.y += delta * 2.1

	if _drift_particles_l and _drift_particles_r:
		_drift_particles_l.emitting = is_drifting and GameSettings.moving_backgrounds
		_drift_particles_r.emitting = is_drifting and GameSettings.moving_backgrounds


func _update_contact_shadow(space: PhysicsDirectSpaceState3D, exclude_rids: Array[RID]) -> void:
	if _shadow_quad == null:
		return
	var origin: Vector3 = global_transform.origin + Vector3.UP * 0.3
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 8.0, 1, exclude_rids)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		_shadow_quad.visible = false
		return
	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_nrm: Vector3 = (hit["normal"] as Vector3).normalized()
	var h: float = maxf(origin.y - hit_pos.y - 0.3, 0.0)
	_shadow_quad.visible = true
	_shadow_quad.global_position = hit_pos + hit_nrm * 0.04
	var up_dir: Vector3 = hit_nrm
	var fwd_proj: Vector3 = (-global_transform.basis.z - up_dir * (-global_transform.basis.z).dot(up_dir))
	if fwd_proj.length_squared() < 0.001:
		fwd_proj = Vector3.FORWARD
	else:
		fwd_proj = fwd_proj.normalized()
	var right_dir: Vector3 = fwd_proj.cross(up_dir).normalized()
	_shadow_quad.global_basis = Basis(right_dir, up_dir, -fwd_proj)
	var s: float = 1.0 + clampf(h * 0.14, 0.0, 0.9)
	_shadow_quad.scale = Vector3(s, 1.0, s)


func _update_audio(delta: float, fwd_speed: float) -> void:
	if _audio_engine:
		var ratio: float = clampf(absf(fwd_speed) / maxf(_tune_top_speed, 1.0), 0.0, 1.35)
		var target_pitch: float = 0.62 + ratio * 1.65 + (0.28 if is_boosting else 0.0)
		_audio_engine.pitch_scale = lerpf(_audio_engine.pitch_scale, target_pitch, clampf(delta * 9.0, 0.0, 1.0))
		var target_db: float = -16.0 if not controls_enabled else (-13.0 + ratio * 6.5)
		_audio_engine.volume_db = lerpf(_audio_engine.volume_db, target_db, clampf(delta * 8.0, 0.0, 1.0))
	if _audio_drift:
		var target_d_db: float = -8.5 if is_drifting else -50.0
		_audio_drift.volume_db = lerpf(_audio_drift.volume_db, target_d_db, clampf(delta * 10.0, 0.0, 1.0))
	if _audio_boost:
		var target_b_db: float = -6.0 if is_boosting else -50.0
		_audio_boost.volume_db = lerpf(_audio_boost.volume_db, target_b_db, clampf(delta * 10.0, 0.0, 1.0))


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var car_id: String = GameSettings.selected_car_id
	var spec: Dictionary = CAR_TUNING.get(car_id, CAR_TUNING["interceptor"]) as Dictionary
	var car_scale: Vector3 = spec["scale"] as Vector3
	var body_holder := Node3D.new()
	body_holder.scale = car_scale
	_visual_root.add_child(body_holder)

	var p: Dictionary = PAINT_PRESETS.get(GameSettings.selected_paint_id, PAINT_PRESETS["obsidian_cyan"]) as Dictionary
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = CAR_SHADER
	_body_mat.set_shader_parameter("paint_color", p["paint"])
	_body_mat.set_shader_parameter("wear_color", p["wear"])
	_body_mat.set_shader_parameter("rim_color", p["rim"])
	_body_mat.set_shader_parameter("metallic_base", float(p["metallic"]))
	_body_mat.set_shader_parameter("roughness_paint", float(p["rough_paint"]))
	_body_mat.set_shader_parameter("wear_amount", float(p["wear_amt"]))

	_glow_mat = StandardMaterial3D.new()
	var rim_col: Color = p["rim"] as Color
	_glow_mat.albedo_color = rim_col
	_glow_mat.emission_enabled = true
	_glow_mat.emission = rim_col
	_glow_mat.emission_energy_multiplier = 3.2
	_glow_mat.roughness = 0.15

	var dark_trim := StandardMaterial3D.new()
	dark_trim.albedo_color = Color("0B0F17")
	dark_trim.metallic = 0.5
	dark_trim.roughness = 0.65

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color("0A1C2C")
	glass_mat.metallic = 0.92
	glass_mat.roughness = 0.06

	# Nose points along -Z!
	var body := _add_box(body_holder, Vector3(1.92, 0.52, 4.25), Vector3(0.0, 0.36, 0.0), _body_mat)
	body.rotation_degrees.x = -1.5
	var hood := _add_box(body_holder, Vector3(1.66, 0.28, 1.55), Vector3(0.0, 0.56, -1.15), _body_mat)
	hood.rotation_degrees.x = -9.0
	_add_box(body_holder, Vector3(1.88, 0.34, 1.35), Vector3(0.0, 0.64, 1.25), _body_mat)
	var canopy := _add_box(body_holder, Vector3(1.32, 0.44, 1.75), Vector3(0.0, 0.80, 0.05), glass_mat)
	canopy.rotation_degrees.x = 6.0
	_add_box(body_holder, Vector3(2.04, 0.08, 0.55), Vector3(0.0, 0.12, -2.02), dark_trim)
	_add_box(body_holder, Vector3(0.14, 0.14, 3.0), Vector3(0.98, 0.18, 0.0), _glow_mat)
	_add_box(body_holder, Vector3(0.14, 0.14, 3.0), Vector3(-0.98, 0.18, 0.0), _glow_mat)
	# Headlight LED bar (-Z front) & tail brake strip (+Z rear)
	_add_box(body_holder, Vector3(1.56, 0.07, 0.10), Vector3(0.0, 0.42, -2.13), _glow_mat)
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color("FF3B2F")
	tail_mat.emission_enabled = true
	tail_mat.emission = Color("FF3B2F")
	tail_mat.emission_energy_multiplier = 2.6
	_add_box(body_holder, Vector3(1.56, 0.09, 0.08), Vector3(0.0, 0.66, 2.13), tail_mat)

	# Rear spoiler wing
	var wing := Node3D.new()
	wing.position = Vector3(0.0, float(spec["wing_h"]), 1.85)
	body_holder.add_child(wing)
	_add_box(wing, Vector3(2.14, 0.08, 0.48), Vector3.ZERO, _body_mat)
	_add_box(wing, Vector3(0.08, 0.42, 0.24), Vector3(0.68, -0.22, -0.05), dark_trim)
	_add_box(wing, Vector3(0.08, 0.42, 0.24), Vector3(-0.68, -0.22, -0.05), dark_trim)
	_add_box(wing, Vector3(0.06, 0.22, 0.56), Vector3(1.08, 0.05, 0.0), _glow_mat)
	_add_box(wing, Vector3(0.06, 0.22, 0.56), Vector3(-1.08, 0.05, 0.0), _glow_mat)

	# Twin rear nitro turbine exhaust cones (+Z rear)
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.albedo_color = Color("00E5FF")
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color("00E5FF")
	_flame_mat.emission_energy_multiplier = 3.5
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for x_off in [-0.46, 0.46]:
		var pipe := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.16
		pc.bottom_radius = 0.21
		pc.height = 0.36
		pipe.mesh = pc
		pipe.rotation_degrees.x = -90.0
		pipe.position = Vector3(x_off, 0.36, 2.18)
		pipe.material_override = dark_trim
		body_holder.add_child(pipe)

		var flame := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.02
		fc.bottom_radius = 0.13
		fc.height = 0.72
		flame.mesh = fc
		flame.rotation_degrees.x = 90.0
		flame.position = Vector3(x_off, 0.36, 2.58)
		flame.material_override = _flame_mat
		body_holder.add_child(flame)
		_exhaust_flames.append(flame)

	# Floating rear relic orb
	var orb_col: Color = RELIC_COLORS.get(GameSettings.selected_relic_id, Color("00E5FF")) as Color
	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = orb_col
	_orb_mat.emission_enabled = true
	_orb_mat.emission = orb_col
	_orb_mat.emission_energy_multiplier = 3.2
	_orb_node = MeshInstance3D.new()
	var osm := SphereMesh.new()
	osm.radius = 0.16
	osm.height = 0.32
	osm.radial_segments = 16
	osm.rings = 8
	_orb_node.mesh = osm
	_orb_node.material_override = _orb_mat
	_orb_node.position = Vector3(0.0, 1.44, 1.85)
	_visual_root.add_child(_orb_node)

	# 4 animated suspension wheels
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color("16191F")
	tire_mat.roughness = 0.88
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("C9D6E8")
	rim_mat.metallic = 0.95
	rim_mat.roughness = 0.14

	for i in 4:
		var pivot := Node3D.new()
		pivot.position = WHEEL_MOUNTS[i]
		_visual_root.add_child(pivot)
		_wheel_pivots.append(pivot)

		var spin := Node3D.new()
		pivot.add_child(spin)
		_wheel_spin_meshes.append(spin)

		var tire := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = _wheel_radius
		tm.bottom_radius = _wheel_radius
		tm.height = 0.34
		tm.radial_segments = 20
		tire.mesh = tm
		tire.rotation_degrees.z = 90.0
		tire.material_override = tire_mat
		spin.add_child(tire)

		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = _wheel_radius * 0.62
		hm.bottom_radius = _wheel_radius * 0.62
		hm.height = 0.36
		hm.radial_segments = 12
		hub.mesh = hm
		hub.rotation_degrees.z = 90.0
		hub.material_override = rim_mat
		spin.add_child(hub)

		# Spoke indicator bar so wheel rotation reads clearly!
		var spoke := _add_box(spin, Vector3(0.38, _wheel_radius * 1.15, 0.08), Vector3.ZERO, _glow_mat)
		spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_contact_shadow() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx: float = (float(x) / 63.0 - 0.5) * 2.0
			var dy: float = (float(y) / 63.0 - 0.5) * 2.0
			var d: float = sqrt(dx * dx * 1.35 + dy * dy * 0.85)
			var a: float = clampf((1.0 - smoothstep(0.32, 0.98, d)) * 0.58, 0.0, 0.58)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	var tex := ImageTexture.create_from_image(img)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = tex
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.1, 5.4)
	_shadow_quad = MeshInstance3D.new()
	_shadow_quad.mesh = pm
	_shadow_quad.material_override = qmat
	_shadow_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_quad.top_level = true
	add_child(_shadow_quad)


func _build_drift_particles() -> void:
	for i in 2:
		var gp := GPUParticles3D.new()
		gp.amount = 28
		gp.lifetime = 0.55
		gp.emitting = false
		gp.position = Vector3(-0.98 if i == 0 else 0.98, 0.05, 1.35)
		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0.0, 0.35, 1.0)
		pmat.spread = 28.0
		pmat.initial_velocity_min = 3.0
		pmat.initial_velocity_max = 7.0
		pmat.gravity = Vector3(0.0, -3.5, 0.0)
		pmat.scale_min = 0.35
		pmat.scale_max = 0.9
		gp.process_material = pmat
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 6
		sm.rings = 4
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color("00E5FF") if i == 0 else Color("FF9F1C")
		dmat.emission_enabled = true
		dmat.emission = Color("00E5FF") if i == 0 else Color("FF9F1C")
		dmat.emission_energy_multiplier = 2.0
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = dmat
		gp.draw_pass_1 = sm
		add_child(gp)
		if i == 0:
			_drift_particles_l = gp
		else:
			_drift_particles_r = gp


func _build_audio() -> void:
	_audio_engine = AudioStreamPlayer.new()
	_audio_engine.bus = "SFX"
	_audio_engine.stream = _make_engine_loop(22050, 96.0)
	_audio_engine.volume_db = -18.0
	add_child(_audio_engine)
	_audio_engine.play()

	_audio_drift = AudioStreamPlayer.new()
	_audio_drift.bus = "SFX"
	_audio_drift.stream = _make_noise_loop(22050, 0.45, 0.32)
	_audio_drift.volume_db = -50.0
	add_child(_audio_drift)
	_audio_drift.play()

	_audio_boost = AudioStreamPlayer.new()
	_audio_boost.bus = "SFX"
	_audio_boost.stream = _make_boost_loop(22050, 145.0)
	_audio_boost.volume_db = -50.0
	add_child(_audio_boost)
	_audio_boost.play()


func _make_engine_loop(rate: int, base_hz: float) -> AudioStreamWAV:
	var cycles: int = 8
	var count: int = int(float(rate) * float(cycles) / base_hz)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(rate)
		var s: float = sin(TAU * base_hz * t) * 0.45 + sin(TAU * base_hz * 2.0 * t) * 0.25 + sin(TAU * base_hz * 3.0 * t) * 0.14
		data.encode_s16(i * 2, int(clampf(s * 0.55, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _make_noise_loop(rate: int, dur: float, amp: float) -> AudioStreamWAV:
	var count: int = int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in count:
		var n: float = rng.randf_range(-1.0, 1.0)
		prev = prev * 0.72 + n * 0.28
		data.encode_s16(i * 2, int(clampf(prev * amp, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _make_boost_loop(rate: int, base_hz: float) -> AudioStreamWAV:
	var cycles: int = 12
	var count: int = int(float(rate) * float(cycles) / base_hz)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in count:
		var t: float = float(i) / float(rate)
		var tone: float = sin(TAU * base_hz * t) * 0.35 + sin(TAU * base_hz * 1.5 * t) * 0.22
		var hiss: float = rng.randf_range(-0.18, 0.18)
		data.encode_s16(i * 2, int(clampf(tone + hiss, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
