class_name Planet
## The curved world, on the CPU side. The picture is bent in planet.gdshaderinc, physics stays flat.

const PLAY_RADIUS := 820.0
const TINY_RADIUS := 78.0

static var origin := Vector3.ZERO
static var radius := PLAY_RADIUS


static func set_origin(value: Vector3) -> void:
	origin = Vector3(value.x, 0.0, value.z)
	RenderingServer.global_shader_parameter_set("planet_origin", origin)


static func set_radius(value: float) -> void:
	radius = value
	RenderingServer.global_shader_parameter_set("planet_radius", value)


## True when the planet itself stands between the camera and something `height` metres tall and `reach` metres wide.
static func hides(point: Vector3, height: float, reach: float, camera: Vector3) -> bool:
	var core := Vector3(origin.x, -radius, origin.z)
	var to_camera := camera - core
	var angle: float = (Planet.wrap(Vector3(point.x, 0, point.z)) - core).angle_to(to_camera) - reach / radius
	return angle > acos(minf(radius / to_camera.length(), 1.0)) + acos(radius / (radius + maxf(height, 0.0)))


## Where a point of the flat world is drawn. Use it to pin UI to things in the distance.
static func wrap(point: Vector3) -> Vector3:
	var offset := Vector2(point.x - origin.x, point.z - origin.z)
	var distance := offset.length()
	if distance < 0.001:
		return point
	var direction := offset / distance
	var angle := minf(distance / radius, PI)
	var up := Vector3(direction.x * sin(angle), cos(angle), direction.y * sin(angle))
	return Vector3(origin.x, -radius, origin.z) + up * (radius + point.y)
