extends Area3D
## Diary page. The player collects it with the interact button when in range.
signal collected

@export var prompt_text: String = "read the page"

func _ready() -> void:
	add_to_group("diary")
	add_to_group("interactable")


func interact(_player: Node) -> void:
	collected.emit()
	Audio.play_at("pickup_diary", global_position, -6.0)
	print("Diary page collected")
	queue_free()
