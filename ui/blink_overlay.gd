extends CanvasLayer
## Optional "blink" (off by default): every few seconds the screen goes black for a moment and every angel
## gets a free step toward you even while lit. Stops players from staring at an angel forever.

@export var enabled := false
@export var min_interval := 20.0
@export var max_interval := 40.0
@export var black_time := 0.2
@export var free_step_distance := 1.5

@onready var black: ColorRect = %Black

var _timer := 0.0


func _ready() -> void:
	black.modulate.a = 0.0
	_timer = randf_range(min_interval, max_interval)


func _process(delta: float) -> void:
	if not enabled or Globals.dying:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(min_interval, max_interval)
		_blink()


func _blink() -> void:
	var t := create_tween()
	t.tween_property(black, "modulate:a", 1.0, 0.05)
	t.tween_callback(_free_steps)
	t.tween_interval(black_time)
	t.tween_property(black, "modulate:a", 0.0, 0.12)


func _free_steps() -> void:
	for a in get_tree().get_nodes_in_group("angel"):
		if a.has_method("free_step"):
			a.free_step(free_step_distance)
