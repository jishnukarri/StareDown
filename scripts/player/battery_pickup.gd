extends Area3D

@export var amount: float = 40.0
var _time := 0.0


@export var glow_energy: float = 0.6  # faint emission so batteries can be spotted in the dark

@export var prompt_text: String = "pick up the battery"

func _ready() -> void:
	add_to_group("interactable")
	PerfUtil.optimize(self, true)
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(s)
			if base is StandardMaterial3D:
				var c: StandardMaterial3D = base.duplicate()
				c.emission_enabled = true
				c.emission = Color(0.2, 1.0, 0.35)
				c.emission_energy_multiplier = glow_energy
				m.set_surface_override_material(s, c)
	var light := get_node_or_null("OmniLight3D") as Light3D
	if light:
		light.shadow_enabled = false


func _process(delta: float) -> void:
	# Slow spin + bob so it catches the eye
	_time += delta
	rotate_y(delta * 1.2)
	position.y += sin(_time * 2.0) * 0.002


func interact(player: Node) -> void:
	if player.has_method("add_battery"):
		player.add_battery(amount)
		Messages.show_message("Battery collected")
		Audio.play_at("pickup_battery", global_position, -6.0)
		queue_free()
