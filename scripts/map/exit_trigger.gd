extends Area3D
signal reached

@export var prompt_text: String = "open the door"

func _ready() -> void:
	add_to_group("exit")
	add_to_group("interactable")


func interact(_player: Node) -> void:
	reached.emit()
	print("Exit reached")
