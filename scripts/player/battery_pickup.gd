extends Area3D

@export var amount: float = 40.0
var _time := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	# Slow spin + bob so it catches the eye
	_time += delta
	rotate_y(delta * 1.2)
	position.y += sin(_time * 2.0) * 0.002


func _on_body_entered(body: Node) -> void:
	if body.has_method("add_battery"):
		body.add_battery(amount)
		queue_free()
