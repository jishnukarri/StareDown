extends Area3D
signal reached

func _ready() -> void:
	add_to_group("exit")
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body is CharacterBody3D and body.has_method("add_battery"):
		reached.emit()
		print("Exit reached")
