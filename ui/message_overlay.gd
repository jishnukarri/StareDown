extends CanvasLayer

@export var fade_in := 0.5
@export var fade_out := 0.8

@onready var label: Label = %MessageLabel

var _tween: Tween


func _ready() -> void:
	label.modulate.a = 0.0


func show_message(text: String, duration := 3.0) -> void:
	if _tween:
		_tween.kill()  # a new message replaces the current one
	label.text = text
	label.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(label, "modulate:a", 1.0, fade_in)
	_tween.tween_interval(duration)
	_tween.tween_property(label, "modulate:a", 0.0, fade_out)
