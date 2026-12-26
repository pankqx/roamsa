class_name Interactable
extends Node3D
## Something the player can use. Create one, give it a prompt and an action, and the player finds it.

## Text for the prompt, or a Callable that returns it. An empty prompt hides it.
var prompt: Variant = ""
## Called with the Player.
var action: Callable
var radius := 1.8
## Usable without getting out, like a fuel pump.
var while_driving := false


static func make(parent: Node, at: Vector3, text: Variant, on_use: Callable, reach := 1.8) -> Interactable:
	var node := Interactable.new()
	node.prompt = text
	node.action = on_use
	node.radius = reach
	parent.add_child(node)
	node.position = at
	return node


func _enter_tree() -> void:
	add_to_group("interactable")


func text() -> String:
	return String((prompt as Callable).call()) if prompt is Callable else String(prompt)


func use(player: Player) -> void:
	if action.is_valid():
		action.call(player)
