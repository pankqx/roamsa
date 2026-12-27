class_name Atmosphere
extends Node3D
## Sun, moon, sky, fog, rain and grading. Reads GameClock and draws the result.

## hour, sky top, sky horizon, light colour, light energy, cloud light, cloud shade
const KEYS := [
	[0.0, "#1c1a5c", "#4a3f8f", "#a8b0ff", 0.46, "#5b4fa2", "#2c2870"],
	[4.8, "#241f66", "#7a559a", "#b4b0ff", 0.40, "#8a68b0", "#3a3180"],
	[6.0, "#5558b0", "#ffb79a", "#ffa870", 0.55, "#ffe0c8", "#a884be"],
	[7.4, "#4a86cf", "#ffd3a6", "#ffc98a", 0.80, "#fff0da", "#b9a6cc"],
	[10.0, "#2f7fd2", "#a9d6ee", "#fff0d2", 0.80, "#ffffff", "#b0b9de"],
	[14.0, "#2f7fd2", "#aed8ee", "#fff0d2", 0.80, "#ffffff", "#b0b9de"],
	[16.4, "#4a78c4", "#ffd2a0", "#ffcf8c", 0.84, "#fff0d2", "#b79cc4"],
	[17.8, "#54459a", "#ffab6c", "#ff9a52", 0.90, "#ffd09a", "#a0609c"],
	[18.7, "#43378e", "#ee8a8c", "#ff8658", 0.50, "#ffb49c", "#7a4a92"],
	[19.8, "#262069", "#8a4f98", "#b0a8ff", 0.38, "#9560ac", "#3e3280"],
	[24.0, "#1c1a5c", "#4a3f8f", "#a8b0ff", 0.46, "#5b4fa2", "#2c2870"],
]
const MOON := Vector3(-0.42, 0.72, 0.55)

## When set, the menu controls the sun instead of the clock.
var fixed_sun := Vector3.ZERO
var space := 0.0

var sun: DirectionalLight3D
var environment: Environment
var _dome: MeshInstance3D
var _sky: ShaderMaterial
var _rain: GPUParticles3D
var _flash := 0.0


static func sun_vector(hour: float) -> Vector3:
	var phi := (hour - 6.0) / 12.0 * PI
	return Vector3(cos(phi) * 0.95, sin(phi), 0.70).normalized()


func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 85.0
	environment.fog_depth_end = 620.0
	environment.fog_depth_curve = 1.4
	environment.fog_density = 0.55
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 0.92
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.10
	environment.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.16
	sun.shadow_normal_bias = 4.0
	sun.shadow_blur = 1.2
	add_child(sun)

	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://world/shaders/sky.gdshader")
	_sky.render_priority = -100
	var sphere := SphereMesh.new()
	sphere.radius = 1700.0
	sphere.height = 3400.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_dome = MeshInstance3D.new()
	_dome.mesh = sphere
	_dome.material_override = _sky
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.extra_cull_margin = 16000.0
	_dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dome)
	_make_rain()
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		_dome.global_position = camera.global_position
		_rain.global_position = camera.global_position + Vector3(0, 9, 0) - camera.global_basis.z * 5.0
	var hour := GameClock.hour
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i][0] and hour <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t := smoothstep(0.0, 1.0, inverse_lerp(a[0], b[0], hour))
	var gloom := clampf((GameClock.cloud_cover - 0.45) / 0.55, 0.0, 1.0)
	var top := _blend(a[1], b[1], t).lerp(Color("#5f7390") * _daylight(hour), gloom * 0.75)
	var horizon := _blend(a[2], b[2], t).lerp(Color("#a9b8c8") * _daylight(hour), gloom * 0.70)
	var light := _blend(a[3], b[3], t)
	var energy := lerpf(a[4], b[4], t) * lerpf(1.0, 0.42, gloom)

	var direction := sun_vector(hour) if fixed_sun == Vector3.ZERO else fixed_sun.normalized()
	var by_moon := direction.y < -0.09 and fixed_sun == Vector3.ZERO
	var light_from := MOON.normalized() if by_moon else Vector3(direction.x, maxf(direction.y, 0.20), direction.z).normalized()
	# Fade through zero while the sun and moon swap places, so shadows never jump.
	if fixed_sun == Vector3.ZERO:
		energy *= smoothstep(0.0, 0.10, absf(direction.y + 0.09))
	sun.look_at_from_position(light_from * 100.0, Vector3.ZERO, Vector3.UP if absf(light_from.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = light
	sun.light_energy = energy

	RenderingServer.global_shader_parameter_set("sun_direction", direction)
	RenderingServer.global_shader_parameter_set("sky_top", _linear(top))
	RenderingServer.global_shader_parameter_set("sky_horizon", _linear(horizon))
	environment.background_color = horizon
	environment.fog_light_color = horizon
	environment.fog_density = lerpf(0.38, 0.80, GameClock.rain)
	environment.ambient_light_color = horizon
	_sky.set_shader_parameter("sun_tint", _linear(light))
	_sky.set_shader_parameter("cloud_cover", GameClock.cloud_cover)
	_sky.set_shader_parameter("cloud_light", _linear(_blend(a[5], b[5], t).lerp(horizon, gloom * 0.5)))
	_sky.set_shader_parameter("cloud_shade", _linear(_blend(a[6], b[6], t).lerp(top, gloom * 0.5)))
	_sky.set_shader_parameter("stars", (1.0 - smoothstep(-0.22, 0.0, direction.y)) * (1.0 - gloom))
	_sky.set_shader_parameter("space", space)
	_sky.set_shader_parameter("moon_direction", MOON if by_moon else Vector3(0.5, 0.45, -0.7))
	var after_dark := 0.0 if fixed_sun != Vector3.ZERO else 1.0 - smoothstep(-0.10, 0.10, direction.y)
	get_tree().call_group("ink", "set_night", after_dark)
	get_tree().call_group("ink", "set_reach", 900.0 if space > 0.5 else 260.0)
	_rain.emitting = GameClock.rain > 0.05 and space < 0.5
	_rain.amount_ratio = clampf(GameClock.rain, 0.05, 1.0)


func set_quality(profile: String) -> void:
	var sizes := {"low": 1024, "medium": 2048, "high": 4096, "ultra": 8192}
	var distances := {"low": 70.0, "medium": 130.0, "high": 170.0, "ultra": 240.0}
	RenderingServer.directional_shadow_atlas_set_size(sizes[profile], true)
	sun.directional_shadow_max_distance = distances[profile]
	var simple := profile in ["low", "medium"]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if simple else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.20 if simple else 0.07
	# Coarser shadow maps need more room between a surface and its own shadow.
	sun.shadow_bias = 0.22 if simple else 0.10
	sun.shadow_normal_bias = 5.0 if simple else 3.0
	environment.glow_enabled = profile != "low"


func _make_rain() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(16, 1, 16)
	process.direction = Vector3(0.10, -1, 0.05)
	process.spread = 2.0
	process.initial_velocity_min = 20.0
	process.initial_velocity_max = 25.0
	process.gravity = Vector3.ZERO
	var streak := QuadMesh.new()
	streak.size = Vector2(0.018, 0.62)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.86, 0.92, 1.0, 0.34)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.disable_fog = true
	streak.material = material
	_rain = GPUParticles3D.new()
	_rain.process_material = process
	_rain.draw_pass_1 = streak
	_rain.amount = 900
	_rain.lifetime = 0.75
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rain)


func _daylight(hour: float) -> float:
	return lerpf(0.22, 1.0, smoothstep(-0.10, 0.25, sun_vector(hour).y))


static func _blend(from: String, to: String, t: float) -> Color:
	return Color(from).lerp(Color(to), t)


static func _linear(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	return Vector3(c.r, c.g, c.b)
