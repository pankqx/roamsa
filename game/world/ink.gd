class_name Ink
extends MeshInstance3D
## Put one on a camera to give its picture drawn outlines.

var _material := ShaderMaterial.new()


static func on(camera: Camera3D, weight := 1.0) -> Ink:
	var ink := Ink.new()
	ink._material.set_shader_parameter("weight", weight)
	camera.add_child(ink)
	return ink


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	_material.shader = preload("res://world/shaders/ink.gdshader")
	_material.render_priority = 100
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0
	position.z = -1.0
	add_to_group("ink")


## The quad covers the whole picture of whichever camera draws it, so only the camera in use may show its ink.
func _process(_delta: float) -> void:
	visible = (get_parent() as Camera3D).current


## 0 is indigo ink, 1 is gold thread.
func set_night(amount: float) -> void:
	_material.set_shader_parameter("night", amount)


func set_reach(metres: float) -> void:
	_material.set_shader_parameter("reach", metres)
