extends Node

@export var area_radius_squares := 3.0
@export var hard_loop := 3 
@export var hard_area_radius_squares := 6.0
@export var gate_message_delay := 3.2 

var has_next := false
var area_center := Vector2.ZERO
var area_radius := 0.0

var _announced := false


func _ready() -> void:
	add_to_group("guide")
	Globals.pages_changed.connect(_on_pages_changed)
	Globals._map_generated.connect(recalculate)
	if Globals.map_ready:
		recalculate()
	if Globals.pages_found >= Globals.PAGES_TOTAL:
		_announce_gate(6.0)


func _on_pages_changed() -> void:
	call_deferred("recalculate")
	if Globals.pages_found >= Globals.PAGES_TOTAL:
		_announce_gate(gate_message_delay)
	else:
		_announced = false


func recalculate() -> void:
	has_next = false
	var pages := get_tree().get_nodes_in_group("diary")
	for p in pages:
		if p.has_method("set_beacon"):
			p.set_beacon(false)
	var maze := get_tree().get_first_node_in_group("maze")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if maze == null or player == null or Globals.pages_found >= Globals.PAGES_TOTAL:
		return
	var dist: PackedInt32Array = maze._distance_map(maze.world_to_square(player.global_position))
	var best: Node3D = null
	var best_dist := 1 << 30
	var best_sq := Vector2i.ZERO
	for p in pages:
		if p.is_queued_for_deletion():
			continue
		var sq: Vector2i = maze.world_to_square((p as Node3D).global_position)
		var d := dist[maze.idx(sq.x, sq.y)]
		if d >= 0 and d < best_dist:
			best = p
			best_dist = d
			best_sq = sq
	if best == null:
		return
	best.set_beacon(true)
	area_radius = hard_area_radius_squares if Globals.loop >= hard_loop else area_radius_squares
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(best_sq) + Globals.loop
	var shift := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, 0.6) * area_radius
	area_center = Vector2(best_sq) + shift
	has_next = true


func _announce_gate(delay: float) -> void:
	if _announced:
		return
	_announced = true
	await get_tree().create_timer(delay).timeout
	if is_inside_tree() and Globals.pages_found >= Globals.PAGES_TOTAL:
		Messages.show_message("The gate is open. Find it.", 4.0)


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F9:
		Globals.pages_found = Globals.PAGES_TOTAL
		Globals.pages_changed.emit()
		print("[debug] pages set to ", Globals.pages_found)
	elif event.keycode == KEY_F10:
		var gate := get_tree().get_first_node_in_group("exit_gate") as Node3D
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if gate and player:
			player.global_position = gate.global_position + gate.global_transform.basis.z * 3.5 + Vector3.UP * 1.2
			print("[debug] teleported to the gate")
