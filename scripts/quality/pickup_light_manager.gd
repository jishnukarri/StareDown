extends Node
## Real OmniLights are expensive on weak GPUs, so pickups only have a cheap glow sprite.
## This turns on the real light for just the few nearest pickups (how many depends on Quality).

@export var update_interval := 0.5
@export var max_distance := 12.0

var _timer := 0.0


func _ready() -> void:
	Quality.changed.connect(_update)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = update_interval
		_update()


func _update() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var allowed: int = Quality.preset().pickup_lights
	var lights: Array = []
	for g in ["battery", "diary"]:
		for p in get_tree().get_nodes_in_group(g):
			var l := p.get_node_or_null("OmniLight3D") as Light3D
			if l:
				lights.append(l)
	lights.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return player != null and a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	for i in lights.size():
		var l: Light3D = lights[i]
		l.visible = player != null and i < allowed and l.global_position.distance_to(player.global_position) <= max_distance
