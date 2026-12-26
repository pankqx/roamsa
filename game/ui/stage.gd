class_name Stage
extends SubViewportContainer
## A little lit stage with a person on it, for the wardrobe and for item pictures.

var avatar: Avatar
var view: SubViewport
var yaw := 0.35

var _root: Node3D
var _camera: Camera3D
var _dragging := false
var _spin := 0.0


func _init(interactive := true) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	_root = Node3D.new()
	view.add_child(_root)
	avatar = Avatar.new()
	_root.add_child(avatar)
	_camera = Camera3D.new()
	_root.add_child(_camera)
	Ink.on(_camera, 1.1)
	frame(Vector3(0, 0.98, 0), 5.0)
	for light_info: Array in [[Vector3(-35, 35, 0), 0.75, "#fff2dc"], [Vector3(-10, -140, 0), 0.5, "#8fd8ff"]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = light_info[0]
		light.light_energy = light_info[1]
		light.light_color = Color(String(light_info[2]))
		_root.add_child(light)
	if interactive:
		var disc := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.78
		mesh.bottom_radius = 0.86
		mesh.height = 0.14
		mesh.radial_segments = 48
		disc.mesh = mesh
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Ui.GOLD
		paint.roughness = 0.9
		disc.material_override = paint
		disc.position.y = -0.075
		_root.add_child(disc)


func frame(focus: Vector3, distance: float, lens := 26.0) -> void:
	_camera.fov = lens
	_camera.position = focus + Vector3(0, 0.12, distance)
	_camera.rotation = Vector3(-atan2(0.12, distance), 0, 0)


func _process(delta: float) -> void:
	# The planet shader bends everything away from its origin, so the stage stands exactly there.
	_root.position = Planet.origin
	if not _dragging:
		yaw += _spin * delta
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-3.0 * delta))
	avatar.rotation.y = PI + yaw
	avatar.set_speed(0.0, delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.is_pressed()
	elif event is InputEventMouseMotion and _dragging:
		var move := (event as InputEventMouseMotion).relative.x * 0.012
		yaw += move
		_spin = move * 40.0
