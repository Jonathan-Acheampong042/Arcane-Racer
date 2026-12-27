extends Node
class_name ArcaneAIController

## Spline-following AI driver for Arcane Racer rivals on Red Rock Ridge / Sunspire Canyon.
## Supports per-racer pace scaling, rubber-banding, lane offset variation, and boost triggers.

@export var pace_multiplier: float = 0.94
@export var lookahead_nodes: int = 2
@export var lane_offset: float = 0.0
@export var racer_name: String = "Rival"

var car: RigidBody3D
var waypoints: PackedVector3Array = PackedVector3Array()
var waypoint_index: int = 0
var laps_completed: int = 0
var total_progress: float = 0.0

func configure(target_car: RigidBody3D, track_points: PackedVector3Array, start_idx: int = 0, offset: float = 0.0, pace: float = 0.94, label: String = "Rival") -> void:
	car = target_car
	waypoints = track_points
	waypoint_index = posmod(start_idx, maxi(waypoints.size(), 1))
	lane_offset = offset
	pace_multiplier = pace
	racer_name = label

func _physics_process(_delta: float) -> void:
	if car == null or waypoints.size() < 2:
		return

	var pos: Vector3 = car.global_transform.origin
	var current_wp: Vector3 = waypoints[waypoint_index]
	if pos.distance_to(current_wp) < 22.0:
		var next_idx: int = (waypoint_index + 1) % waypoints.size()
		if next_idx == 0:
			laps_completed += 1
		waypoint_index = next_idx

	var target_idx: int = (waypoint_index + lookahead_nodes) % waypoints.size()
	var prev_idx: int = (target_idx - 1 + waypoints.size()) % waypoints.size()
	var target: Vector3 = waypoints[target_idx]
	var tangent: Vector3 = (target - waypoints[prev_idx]).normalized()
	var right: Vector3 = tangent.cross(Vector3.UP).normalized()
	var aim_point: Vector3 = target + right * lane_offset

	var to_aim: Vector3 = aim_point - pos
	to_aim.y = 0.0
	var fwd: Vector3 = -car.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()

	var cross_y: float = fwd.cross(to_aim.normalized()).y
	var dot_f: float = fwd.dot(to_aim.normalized())
	var steer_cmd: float = clampf(cross_y * 2.2, -1.0, 1.0)

	var speed: float = car.linear_velocity.length()
	var desired_speed: float = 54.0 * pace_multiplier
	var throttle_cmd: float = 1.0 if speed < desired_speed else 0.35
	var brake_cmd: float = 0.45 if (dot_f < 0.25 and speed > 28.0) else 0.0
	var want_boost: bool = dot_f > 0.92 and speed > 25.0 and absf(steer_cmd) < 0.25

	if car.has_method("set"):
		car.ai_enabled = true
		car.ai_throttle = throttle_cmd
		car.ai_steer = steer_cmd
		car.ai_brake = brake_cmd
		car.ai_boost = want_boost

	total_progress = float(laps_completed) * float(waypoints.size()) + float(waypoint_index)
