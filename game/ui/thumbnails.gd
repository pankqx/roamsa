class_name Thumbnails
extends Node
## Takes one picture of each shop item, a few per second, and keeps it.

const SIZE := 192
const FRAMES := {
	"hair": [Vector3(0, 1.54, 0), 1.75], "beard": [Vector3(0, 1.48, 0), 1.35], "top": [Vector3(0, 0.98, 0), 1.72], "bottom": [Vector3(0, 0.52, 0), 2.1],
	"shoes": [Vector3(0.0, 0.12, 0), 1.25], "accessory": [Vector3(0, 1.50, 0), 1.75],
}

static var _done := {}

var _queue: Array = []
var _stage: Stage
var _busy := false


## Calls back with a Texture2D now or in a moment.
func request(item: Dictionary, on_ready: Callable) -> void:
	if _done.has(item["id"]):
		on_ready.call(_done[item["id"]])
	else:
		_queue.append([item, on_ready])


func clear_queue() -> void:
	_queue.clear()


func _process(_delta: float) -> void:
	if not _busy and not _queue.is_empty() and DisplayServer.get_name() != "headless":
		_shoot(_queue.pop_front())


func _shoot(job: Array) -> void:
	_busy = true
	var item: Dictionary = job[0]
	if _stage == null:
		_stage = Stage.new(false)
		_stage.stretch = false
		_stage.view.size = Vector2i(SIZE, SIZE)
		_stage.position = Vector2(-4000, 0)
		add_child(_stage)
	var look := {"skin": "#d9c7b4", "eyes": "#6a628f", "hair_color": "#6b4a36", "face": "strong" if item["slot"] == "beard" else "soft", item["slot"]: {"mesh": item["mesh"], "colors": item["colors"], "print": item.get("print", "")}}
	if item["slot"] in ["top", "accessory"]:
		look["bottom"] = {"mesh": "bottom_jeans", "colors": ["#cfc3b4", "#cfc3b4", "#cfc3b4"]}
	if item["slot"] in ["bottom", "accessory", "beard"]:
		look["top"] = {"mesh": "top_tee", "colors": ["#e6dccf", "#e6dccf", "#e6dccf"]}
	_stage.avatar.dress(look)
	_stage.yaw = PI + 0.6 if item["mesh"] == "acc_backpack" else (0.9 if item["slot"] == "shoes" else 0.45)
	var setup: Array = FRAMES[item["slot"]]
	_stage.frame(setup[0] if item["mesh"] != "acc_backpack" else Vector3(0, 1.05, 0), setup[1] * 1.12, 26.0 if item["mesh"] != "acc_backpack" else 18.0)
	_stage.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := _stage.view.get_texture().get_image()
	_stage.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var texture := ImageTexture.create_from_image(image)
	_done[item["id"]] = texture
	if (job[1] as Callable).is_valid():
		(job[1] as Callable).call(texture)
	_busy = false
