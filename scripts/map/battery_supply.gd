extends Node
# supplies batteries continously, away from player

@export var check_interval := 4.0
@export var cooldown := 15.0
@export var min_total := 4
@export var needy_charge := 0.6
@export var near_squares := 8
@export var spawn_min_squares := 3
@export var spawn_max_squares := 7
@export var min_straight_metres := 14.0
@export var angel_clearance_squares := 3

var _timer := 0.0
var _last_spawn := -999.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = check_interval
	if Globals.dying or Globals.won:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_spawn < cooldown:
		return
	var maze := get_tree().get_first_node_in_group("maze")
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if maze == null or player == null:
		return
	var dist: PackedInt32Array = maze._distance_map(maze.world_to_square(player.global_position))

	var batteries: Array[Node] = []
	for b in get_tree().get_nodes_in_group("battery"):
		if not b.is_queued_for_deletion():
			batteries.append(b)
	var needs_total := batteries.size() < min_total
	var charge: float = player.battery / player.max_battery
	var needs_nearby := false
	if charge < needy_charge:
		needs_nearby = true
		for b in batteries:
			var sq: Vector2i = maze.world_to_square((b as Node3D).global_position)
			var d := dist[maze.idx(sq.x, sq.y)] if maze.in_bounds(sq.x, sq.y) else -1
			if d >= 0 and d <= near_squares:
				needs_nearby = false
				break
	if not (needs_total or needs_nearby):
		return

	var square := _pick_square(maze, player, dist)
	if square.x < 0:
		return
	maze.spawn_battery_at(square)
	_last_spawn = now


func _pick_square(maze: Node, player: CharacterBody3D, dist: PackedInt32Array) -> Vector2i:
	var taken := {}
	for g in ["battery", "diary", "exit_gate"]:
		for n in get_tree().get_nodes_in_group(g):
			taken[maze.world_to_square((n as Node3D).global_position)] = true
	var angels: Array[Vector2i] = []
	for a in get_tree().get_nodes_in_group("angel"):
		angels.append(maze.world_to_square((a as Node3D).global_position))

	var facing: Vector3 = -player.camera.global_transform.basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var ahead: Array[Vector2i] = []
	var anywhere: Array[Vector2i] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			var d := dist[maze.idx(x, z)]
			if d < spawn_min_squares or d > spawn_max_squares:
				continue
			var sq := Vector2i(x, z)
			if maze.get_cell(x, z) != Globals.CellType.CORRIDOR or taken.has(sq):
				continue
			var too_close_to_angel := false
			for a in angels:
				if absi(a.x - x) + absi(a.y - z) < angel_clearance_squares:
					too_close_to_angel = true
					break
			if too_close_to_angel:
				continue
			var centre: Vector3 = maze.to_global(maze.map_to_local(maze.square_to_cell(x, z)))
			var to := (centre - player.global_position) * Vector3(1, 0, 1)
			if to.length() < min_straight_metres:
				continue
			anywhere.append(sq)
			if facing.dot(to.normalized()) > 0.3:
				ahead.append(sq)
	var pool := ahead if not ahead.is_empty() else anywhere
	return pool.pick_random() if not pool.is_empty() else Vector2i(-1, -1)
