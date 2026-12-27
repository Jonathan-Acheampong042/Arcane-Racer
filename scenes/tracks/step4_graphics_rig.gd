extends Node
class_name Step4GraphicsRig

## Phase 4 (Mad Max Road - Grand Canyon) helper:
## Applies ACES Filmic glow/fog, directional shadow tuning, contact shadow quad,
## and backlit SSS material hooks for race flags/banners.

static func apply_environment_rig(world_env: WorldEnvironment, sun: DirectionalLight3D, use_forward_plus: bool = true) -> void:
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.glow_enabled = true
		env.glow_intensity = 0.65
		env.glow_bloom = 0.22
		if use_forward_plus:
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.012
		else:
			env.fog_enabled = true
			env.fog_density = 0.0045
	if sun != null:
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 150.0

static func create_contact_shadow_quad(size: Vector2 = Vector2(2.6, 4.8)) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.03, 0.02, 0.02, 0.55)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(0.0, 0.04, 0.0)
	return mi

static func create_sss_banner_material(tint: Color = Color(1.0, 0.48, 0.14, 1.0)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.backlight_enabled = true
	mat.backlight = Color(1.0, 0.65, 0.25, 1.0)
	mat.roughness = 0.72
	return mat
