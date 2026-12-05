extends Area3D
signal collected

@export var prompt_text: String = "take the page"
@export var pickup_sound: AudioStream
@export var beacon_stream: AudioStream
@export var bob_height := 0.05
@export var glow_energy := 0.3
@export var model_mesh: StringName = &"Object_4"

var _time := 0.0
var _base_y := 0.0


func _ready() -> void:
	add_to_group("diary")
	_show_only_model_mesh()
	PerfUtil.optimize(self, true)
	add_to_group("interactable")
	_base_y = position.y
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(s)
			if base is StandardMaterial3D:
				var c: StandardMaterial3D = base.duplicate()
				c.emission_enabled = true
				c.emission = Color(1.0, 0.6, 0.2)
				c.emission_energy_multiplier = glow_energy
				m.set_surface_override_material(s, c)
	var light := get_node_or_null("OmniLight3D") as Light3D
	if light:
		light.shadow_enabled = false


func _process(delta: float) -> void:
	_time += delta
	rotate_y(delta * 1.0)
	position.y = _base_y + sin(_time * 2.0) * bob_height


func _show_only_model_mesh() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	var keep: MeshInstance3D = null
	var all := model.find_children("*", "MeshInstance3D", true, false)
	for mi in all:
		if mi.name == model_mesh:
			keep = mi
	if keep == null:
		return  
	for mi in all:
		(mi as MeshInstance3D).visible = (mi == keep)
	var centre := to_local((keep.global_transform * keep.get_aabb()).get_center())
	model.position -= Vector3(centre.x, 0.0, centre.z)


func set_beacon(on: bool) -> void:
	var b := get_node_or_null("Beacon") as AudioStreamPlayer3D
	if b == null:
		return
	if on:
		if b.stream == null:
			b.stream = beacon_stream if beacon_stream else BeaconSound.make()
		if not b.playing:
			b.play()
	else:
		b.stop()


func interact(_player: Node) -> void:
	Globals.collect_page()
	Messages.show_message("Page found %d/%d" % [Globals.pages_found, Globals.PAGES_TOTAL])
	collected.emit()
	_play_sound()
	queue_free()


func _play_sound() -> void:
	if pickup_sound == null:
		Audio.play_at("pickup_diary", global_position, -6.0)
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = pickup_sound
	p.bus = &"SFX"
	get_tree().current_scene.add_child(p)
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	p.play()
