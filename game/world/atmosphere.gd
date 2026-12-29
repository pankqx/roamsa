class_name Atmosphere
extends Node3D
## Sun, moon, sky, fog, rain and grading. Reads GameClock and draws the result.

## The daytime sky by the hour: top, horizon, light colour, light energy, cloud light, cloud shade.
## Morning all day long: teal that fades to cream. Please keep it that way: ROAMSA has no sunsets, and no orange, pink or violet skies.
const DAY := [
	[6.0, "#8fbcc4", "#f4e6c8", "#ffeed2", 0.50, "#fbeeda", "#b3c2c4"],
	[8.5, "#7fb2bd", "#f1e4c6", "#fff0d6", 0.54, "#fbeeda", "#aebfc3"],
	[12.0, "#74abb8", "#ece3c9", "#fff2dc", 0.56, "#fbefdd", "#abbdc3"],
	[16.0, "#7db0bb", "#f0e3c4", "#ffefd4", 0.54, "#fbeeda", "#aebfc3"],
]
const NIGHT := [0.0, "#16293f", "#3f5f78", "#a9c6dc", 0.46, "#4d6a84", "#22384f"]
const MOON := Vector3(-0.42, 0.72, 0.55)

## When set, the menu controls the sun instead of the clock.
var fixed_sun := Vector3.ZERO
var space := 0.0
## Always a clear day, whatever the clock and the weather say. The rally uses this.
var holiday := false

var sun: DirectionalLight3D
var environment: Environment
var _dome: MeshInstance3D
var _sky: ShaderMaterial
var _simple := false
var _rain: GPUParticles3D
var _flash := 0.0


## Where the sun stands. It is always well up in the sky by day.
static func sun_vector(hour: float) -> Vector3:
	var phi := lerpf(0.70, 2.30, clampf(inverse_lerp(GameClock.MORNING, GameClock.EVENING, hour), 0.0, 1.0))
	return Vector3(cos(phi) * 0.95, sin(phi), 0.70).normalized()


## The same, but under the horizon at night. The shaders read night from its height.
static func light_vector() -> Vector3:
	var up := sun_vector(GameClock.hour)
	return Vector3(up.x, lerpf(up.y, -0.65, GameClock.darkness), up.z).normalized()


func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 28.0
	environment.fog_depth_end = 520.0
	environment.fog_depth_curve = 0.9
	environment.fog_density = 0.60
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.42
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Lamps and the sun glow, but the glow stays close round them, so the sky is not washed out.
	for level in 7:
		environment.set_glow_level(level, [0.0, 0.6, 1.0, 0.8, 0.25, 0.0, 0.0][level])
	# A little more body in the colour, like fresh gouache.
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.10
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
	var hour := 11.0 if holiday else GameClock.hour
	var a: Array = DAY[0]
	var b: Array = DAY[0]
	for i in DAY.size() - 1:
		if hour >= DAY[i][0]:
			a = DAY[i]
			b = DAY[i + 1]
	var t := smoothstep(0.0, 1.0, clampf(inverse_lerp(a[0], b[0], hour), 0.0, 1.0)) if a != b else 0.0
	var dark := GameClock.darkness if fixed_sun == Vector3.ZERO else 0.0
	var paint := func(i: int) -> Color: return Color(a[i]).lerp(Color(b[i]), t).lerp(Color(NIGHT[i]), dark)
	var gloom := clampf((GameClock.cloud_cover - 0.45) / 0.55, 0.0, 1.0) * (0.0 if holiday else 1.0)
	var daylight := lerpf(1.0, 0.22, dark)
	var top: Color = (paint.call(1) as Color).lerp(Color("#5f7390") * daylight, gloom * 0.75)
	var horizon: Color = (paint.call(2) as Color).lerp(Color("#a9b8c8") * daylight, gloom * 0.70)
	var light: Color = paint.call(3)
	var energy := lerpf(lerpf(a[4], b[4], t), NIGHT[4], dark) * lerpf(1.0, 0.42, gloom)

	var direction := light_vector() if fixed_sun == Vector3.ZERO else fixed_sun.normalized()
	var by_moon := direction.y < -0.09 and fixed_sun == Vector3.ZERO
	var light_from := MOON.normalized() if by_moon else Vector3(direction.x, maxf(direction.y, 0.20), direction.z).normalized()
	# Fade through zero while the sun and moon swap places, so shadows never jump.
	if fixed_sun == Vector3.ZERO:
		energy *= smoothstep(0.0, 0.10, absf(direction.y + 0.09))
	sun.look_at_from_position(light_from * 100.0, Vector3.ZERO, Vector3.UP if absf(light_from.y) < 0.99 else Vector3.RIGHT)
	sun.light_color = light
	sun.light_energy = energy
	# Seen from space the shadows cost as much as the whole city, for a few dark pixels.
	sun.shadow_enabled = not (_simple and space > 0.5)

	RenderingServer.global_shader_parameter_set("sun_direction", direction)
	RenderingServer.global_shader_parameter_set("sky_top", _paint(top))
	RenderingServer.global_shader_parameter_set("sky_horizon", _paint(horizon))
	environment.background_color = horizon
	# Distance turns things paler and a little bluer, as on a painted poster.
	environment.fog_light_color = horizon.lerp(top, 0.22)
	environment.fog_density = lerpf(0.58, 0.84, GameClock.rain)
	environment.ambient_light_color = horizon
	_sky.set_shader_parameter("sun_tint", _paint(light))
	_sky.set_shader_parameter("cloud_cover", 0.34 if holiday else GameClock.cloud_cover)
	_sky.set_shader_parameter("cloud_light", _paint((paint.call(5) as Color).lerp(horizon, gloom * 0.5)))
	_sky.set_shader_parameter("cloud_shade", _paint((paint.call(6) as Color).lerp(top, gloom * 0.5)))
	_sky.set_shader_parameter("stars", (1.0 - smoothstep(-0.22, 0.0, direction.y)) * (1.0 - gloom))
	_sky.set_shader_parameter("space", space)
	# After the rain, while the streets still shine and the sun is out again.
	var bow := (1.0 - dark) * smoothstep(0.15, 0.6, GameClock.wetness) * (1.0 - smoothstep(0.05, 0.3, GameClock.rain)) * (0.0 if holiday else 1.0)
	_sky.set_shader_parameter("rainbow", bow * (1.0 - space))
	if camera:
		_sky.set_shader_parameter("sink", minf(sqrt(2.0 * maxf(camera.global_position.y + 6.0, 1.0) / Planet.radius), 0.4))
	_sky.set_shader_parameter("moon_direction", MOON if by_moon else Vector3(0.5, 0.45, -0.7))
	_rain.emitting = GameClock.rain > 0.05 and space < 0.5 and not holiday
	_rain.amount_ratio = clampf(GameClock.rain, 0.05, 1.0)


func set_quality(profile: String) -> void:
	_simple = profile == "low"
	var sizes := {"low": 1024, "medium": 2048, "high": 4096, "ultra": 8192}
	var distances := {"low": 48.0, "medium": 130.0, "high": 170.0, "ultra": 240.0}
	RenderingServer.directional_shadow_atlas_set_size(sizes[profile], true)
	sun.directional_shadow_max_distance = distances[profile]
	var simple := profile in ["low", "medium"]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if _simple else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if simple else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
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


## The Compatibility renderer shows shader colours as they are, so they are passed on untouched.
static func _paint(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)
