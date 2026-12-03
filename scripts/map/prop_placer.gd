class_name PropPlacer
extends RefCounted

const PAGE := preload("res://scenes/props/torn_page.tscn")
const COBWEB := preload("res://scenes/props/cobweb.tscn")
const IVY := preload("res://scenes/props/ivy.tscn")
const SKULL := preload("res://scenes/props/skull.tscn")
const DIARY := preload("res://scenes/diary_pickup.tscn")
const EXIT := preload("res://scenes/exit.tscn")
const DRIP := preload("res://scripts/audio/drip_emitter.gd")
const DRIP_COUNT := 12

const HALF := 3.0 # half of a 6 m square
const HALL_HALF := 1.8 # measured: hall wall faces sit at +-1.8 m (the jambs in map_gen_v2 use 1.5 for collision)
const MAX_IVY := 70

var _maze: Object
var _parent: Node3D
var _rng := RandomNumberGenerator.new()
var _reserved := {}  # Vector2i -> true
var _path := {}      # Vector2i -> true


func place(maze: GridMap, parent: Node3D, seed_value: int) -> void:
	_maze = maze
	_parent = parent
	_rng.seed = seed_value
	var spawn := _find(Globals.CellType.SPAWN)
	var exit := _find(Globals.CellType.EXIT)
	_compute_path(spawn, exit)
	_reserved[spawn] = true
	_reserved[exit] = true
	for g in ["battery", "angel"]:
		for n in maze.get_tree().get_nodes_in_group(g):
			_reserved[_maze.world_to_square((n as Node3D).global_position)] = true

	var dead_ends: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			var sq := Vector2i(x, z)
			if not _maze.is_walkable(x, z) or _reserved.has(sq):
				continue
			if _maze.count_sides(_maze.open_mask(x, z)) == 1:
				dead_ends.append(sq)
			else:
				others.append(sq)

	_place_exit(exit)
	_place_remains_and_diaries(dead_ends)
	_place_pages(dead_ends)
	_place_cobwebs(dead_ends + others)
	_place_ivy(dead_ends + others)
	_place_drips(dead_ends + others)
	print("Props seed ", seed_value, " dead ends: ", dead_ends.size())



func _place_exit(exit: Vector2i) -> void:
	var open: int = _maze.open_mask(exit.x, exit.y)
	var side := _closed_sides(open)
	if side.is_empty():
		return
	var s: int = side[0]
	var d := _dir(s)
	var e: Node3D = EXIT.instantiate()
	e.position = _center(exit) + d * (HALF - 0.4)
	e.rotation.y = _yaw(-d)
	_parent.add_child(e)


func _place_remains_and_diaries(dead_ends: Array[Vector2i]) -> void:
	var spots := dead_ends.duplicate()
	_shuffle(spots)
	var skulls := mini(_rng.randi_range(2, 3), spots.size())
	for i in skulls:
		var sq: Vector2i = spots[i]
		var open: int = _maze.open_mask(sq.x, sq.y)
		var sides := _closed_sides(open)
		var d := _dir(sides[_rng.randi() % sides.size()])
		var side_vec := Vector3(absf(d.z), 0, absf(d.x))
		var p: Vector3 = _center(sq) + d * (HALF - 0.5) + side_vec * _rng.randf_range(-1.5, 1.5)
		_add(SKULL, p, _rng.randf() * TAU)
		# victim's diary lies a metre or so away
		_add(DIARY, p - d * 1.2 + side_vec * 0.8, _rng.randf() * TAU)
	# a few more diaries on other dead ends
	var extra := mini(_rng.randi_range(1, 2), maxi(spots.size() - skulls, 0))
	for i in extra:
		var sq: Vector2i = spots[skulls + i]
		_add(DIARY, _center(sq) + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)), _rng.randf() * TAU)


func _place_pages(dead_ends: Array[Vector2i]) -> void:
	for sq in dead_ends:
		if _rng.randf() > 0.6:
			continue
		for i in _rng.randi_range(2, 4):
			var p: Vector3 = _center(sq) + Vector3(_rng.randf_range(-2.2, 2.2), 0.01, _rng.randf_range(-2.2, 2.2))
			_add(PAGE, p, _rng.randf() * TAU)


func _place_cobwebs(cells: Array[Vector2i]) -> void:
	for sq in cells:
		if _maze.is_hall(_maze.open_mask(sq.x, sq.y)) or _rng.randf() > 0.3:
			continue
		var cx := -1.0 if _rng.randf() < 0.5 else 1.0
		var cz := -1.0 if _rng.randf() < 0.5 else 1.0
		var corner := Vector3(cx, 0, cz)
		var p: Vector3 = _center(sq) + corner * (HALF - 0.15)
		p.y = 4.7
		_add(COBWEB, p, _yaw(-corner))


func _place_drips(cells: Array[Vector2i]) -> void:
	var pool := cells.duplicate()
	_shuffle(pool)
	for i in mini(DRIP_COUNT, pool.size()):
		var e: AudioStreamPlayer3D = DRIP.new()
		e.position = _center(pool[i]) + Vector3(0, 3.5, 0)
		_parent.add_child(e)


func _place_ivy(cells: Array[Vector2i]) -> void:
	# Per 8x8 zone density: some zones bare, some thick.
	var density := {}
	var count := 0
	for sq in cells:
		var zone := Vector2i(sq.x / 8, sq.y / 8)
		if not density.has(zone):
			density[zone] = [0.0, 0.0, 0.2, 0.45][_rng.randi() % 4]
		if count >= MAX_IVY or _rng.randf() > density[zone]:
			continue
		var open: int = _maze.open_mask(sq.x, sq.y)
		var faces: Array[Vector3] = []  # outward dir, wall distance packed in length
		if _maze.is_hall(open):
			var along_ns: bool = open == (_maze.NORTH | _maze.SOUTH)
			faces.append(Vector3(1, 0, 0) * HALL_HALF if along_ns else Vector3(0, 0, 1) * HALL_HALF)
			faces.append(Vector3(-1, 0, 0) * HALL_HALF if along_ns else Vector3(0, 0, -1) * HALL_HALF)
		else:
			for s in _closed_sides(open):
				faces.append(_dir(s) * HALF)
		if faces.is_empty():
			continue
		var f: Vector3 = faces[_rng.randi() % faces.size()]
		var n := -f.normalized()
		var side_vec := Vector3(absf(n.z), 0, absf(n.x))
		var p: Vector3 = _center(sq)
		p = _center(sq) + f + n * 0.01 + side_vec * _rng.randf_range(-0.8, 0.8)
		p.y = _rng.randf_range(1.4, 2.4)
		_add(IVY, p, _yaw(n))
		count += 1



func _add(scene: PackedScene, pos: Vector3, yaw: float) -> Node3D:
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation.y = yaw
	_parent.add_child(n)
	return n


func _center(sq: Vector2i) -> Vector3:
	var p: Vector3 = _maze.map_to_local(_maze.square_to_cell(sq.x, sq.y))
	p.y = 0.0
	return p


func _dir(side: int) -> Vector3:
	var d: Vector2i = _maze.SIDE_DIRS[side]
	return Vector3(d.x, 0, d.y)


func _yaw(facing: Vector3) -> float:
	return atan2(facing.x, facing.z)


func _closed_sides(open: int) -> Array:
	var out := []
	for s: int in _maze.SIDE_DIRS:
		if not open & s:
			out.append(s)
	return out


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _find(type: int) -> Vector2i:
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if _maze.get_cell(x, z) == type:
				return Vector2i(x, z)
	return Vector2i.ZERO


func _compute_path(a: Vector2i, b: Vector2i) -> void:
	var prev := {a: a}
	var q: Array[Vector2i] = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			break
		for d in _maze.DIRS:
			var nx: Vector2i = c + d
			if _maze.is_walkable(nx.x, nx.y) and not prev.has(nx):
				prev[nx] = c
				q.push_back(nx)
	var cur := b
	while prev.has(cur):
		_path[cur] = true
		_reserved[cur] = true
		if cur == a:
			break
		cur = prev[cur]
