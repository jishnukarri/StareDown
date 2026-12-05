extends GridMap

@export var corridor_threshold: float = 0.3
@export var noise_frequency: float = 0.1
@export var min_region_size: int = 3
@export var map_seed: int = 0
@export var angel_scene: PackedScene = preload("res://scenes/angel.tscn")
@export var battery_scene: PackedScene = preload("res://scenes/battery_pickup.tscn")
@export_range(0.0, 1.0) var battery_chance: float = 0.5
@export var item_height: float = 0.5
@export var battery_zone_size: int = 8
@export var min_angels: int = 3
@export var max_angels: int = 5
@export var exit_gate_scene: PackedScene = preload("res://scenes/exit_gate.tscn")
@export var diary_scene: PackedScene = preload("res://scenes/diary_pickup.tscn")

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const FLOOR_Y := 1.0

var noise_object: FastNoiseLite

var _regions := PackedInt32Array()
var _region_sizes: Array[int] = []


# CONSTANTS

# Object IDS
const ID_JUNCTION_3 := 1
const ID_JUNCTION_4 := 2
const ID_MOSSY_SHORT := 5
const ID_REG_SHORT := 8
const HALL_VARIANTS: Array[int] = [ID_MOSSY_SHORT, ID_REG_SHORT]

# Side flags
const NORTH := 1
const EAST := 2
const SOUTH := 4
const WEST := 8
const ALL_SIDES := NORTH | EAST | SOUTH | WEST
const SIDE_DIRS := {NORTH: Vector2i(0, -1), EAST: Vector2i(1, 0), SOUTH: Vector2i(0, 1), WEST: Vector2i(-1, 0)}

# GridMap rotations about +Y.
const TURN_0 := 0
const TURN_90 := 16
const TURN_180 := 10
const TURN_270 := 22
# The 3-way piece is solid on its east side at TURN_0.
const JUNCTION_3_TURNS := {EAST: TURN_0, NORTH: TURN_90, WEST: TURN_180, SOUTH: TURN_270}

const PIECE_SIZE := 6.0
const SEAL_SIZE := Vector3(6.0, 5.2, 0.4)
const SEAL_CENTER_Y := 2.5
const HALL_HALF_WIDTH := 1.5
const JAMB_SIZE := Vector3(PIECE_SIZE / 2.0 - HALL_HALF_WIDTH, 5.2, 0.4)
const JAMB_OFFSET := (HALL_HALF_WIDTH + PIECE_SIZE / 2.0) / 2.0
const JUNCTION_3_OFFSET := Vector3(-0.5, 0.0, 0.0)

var _generated: Node3D
var _library_fixed := false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	add_to_group("maze")
	# init noise
	noise_object = FastNoiseLite.new()
	noise_object.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_object.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise_object.frequency = noise_frequency
	noise_object.seed = map_seed if map_seed != 0 else randi()  # 0 = random every run
	print("Maze seed: ", noise_object.seed)
	
	generate_map()
	if not Globals.show_intro:
		Messages.show_message("Find the 5 pages. Find the gate. Keep the light on them.", 5.0)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.global_position = get_spawn_world_position()
		
func play_caught_sequence() -> void:
	print("Caught!")
	var screen := get_tree().get_first_node_in_group("death_screen")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var angel: Node3D = null
	for a in get_tree().get_nodes_in_group("angel"):
		if angel == null or (player and (a as Node3D).global_position.distance_to(player.global_position) < angel.global_position.distance_to(player.global_position)):
			angel = a as Node3D
	if screen and angel:
		screen.play(angel)
	else:
		get_tree().reload_current_scene()


func regenerate() -> void:
	noise_object.seed = randi()
	generate_map()

func generate_map() -> void:
	init_cells()
	fix_diagonals()
	find_regions()
	remove_tiny_regions()
	find_regions()  # label again, because some islands were just deleted
	connect_regions()
	place_spawn_and_exit()
	#print_map()
	build_3d()
	spawn_batteries()
	spawn_diary_pages()
	spawn_angel()
	spawn_exit_gate()
	PropPlacer.new().place(self, _generated, noise_object.seed ^ 0x5EED)
	Globals.map_ready = true
	Globals._map_generated.emit()

# Helpers

func idx(x: int, z: int) -> int:
	return z * Globals.MAP_SIZE + x


func in_bounds(x: int, z: int) -> bool:
	return x >= 0 and x < Globals.MAP_SIZE and z >= 0 and z < Globals.MAP_SIZE


func get_cell(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return Globals.CellType.WALL
	return Globals.map_data[idx(x, z)]


func set_cell(x: int, z: int, value: int) -> void:
	if in_bounds(x, z):
		Globals.map_data[idx(x, z)] = value

func is_walkable(x: int, z: int) -> bool:
	return get_cell(x, z) != Globals.CellType.WALL

func world_to_square(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	var origin := map_to_local(square_to_cell(0, 0))
	return Vector2i(
		roundi((local.x - origin.x) / PIECE_SIZE),
		roundi((local.z - origin.z) / PIECE_SIZE))

# makes the corridors from noise_object

func init_cells() -> void:
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			var noise_value := noise_object.get_noise_2d(x, z)
			if noise_value >= corridor_threshold:
				set_cell(x, z, Globals.CellType.CORRIDOR)
			else:
				set_cell(x, z, Globals.CellType.WALL)

# joins corridors at corners

func fix_diagonals() -> void:
	var c := Globals.CellType.CORRIDOR
	var w := Globals.CellType.WALL
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if get_cell(x, z) != c:
				continue
			# Down-right diagonal
			if get_cell(x + 1, z + 1) == c and get_cell(x + 1, z) == w and get_cell(x, z + 1) == w:
				set_cell(x + 1, z, c)
			# Down-left diagonal
			if get_cell(x - 1, z + 1) == c and get_cell(x - 1, z) == w and get_cell(x, z + 1) == w:
				set_cell(x - 1, z, c)

# fill areas

func find_regions() -> void:
	var total := Globals.MAP_SIZE * Globals.MAP_SIZE
	_regions.resize(total)
	_regions.fill(-1)
	_region_sizes.clear()

	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if not is_walkable(x, z) or _regions[idx(x, z)] != -1:
				continue
			# New island found: spread out from here.
			var region_id := _region_sizes.size()
			var count := 0
			var queue: Array[Vector2i] = [Vector2i(x, z)]
			_regions[idx(x, z)] = region_id
			while not queue.is_empty():
				var cell: Vector2i = queue.pop_front()
				count += 1
				for dir in DIRS:
					var next := cell + dir
					if is_walkable(next.x, next.y) and _regions[idx(next.x, next.y)] == -1:
						_regions[idx(next.x, next.y)] = region_id
						queue.push_back(next)
			_region_sizes.append(count)

# delete isolated areas

func remove_tiny_regions() -> void:
	for i in _regions.size():
		var region_id := _regions[i]
		if region_id != -1 and _region_sizes[region_id] < min_region_size:
			Globals.map_data[i] = Globals.CellType.WALL


# tunnel every island into the biggest one

func connect_regions() -> void:
	if _region_sizes.size() <= 1:
		return  # already one connected maze (or nothing at all)

	# The biggest island is the "main" maze.
	var biggest := 0
	for i in _region_sizes.size():
		if _region_sizes[i] > _region_sizes[biggest]:
			biggest = i

	# One starting square per island, plus every square of the main maze.
	var first_cell: Array[Vector2i] = []
	first_cell.resize(_region_sizes.size())
	first_cell.fill(Vector2i(-1, -1))
	var main_cells: Array[Vector2i] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			var region_id := _regions[idx(x, z)]
			if region_id == -1:
				continue
			if region_id == biggest:
				main_cells.append(Vector2i(x, z))
			elif first_cell[region_id] == Vector2i(-1, -1):
				first_cell[region_id] = Vector2i(x, z)

	# Dig from each island to the closest square already in the main maze.
	for region_id in _region_sizes.size():
		if region_id == biggest:
			continue
		var start := first_cell[region_id]
		var target := _closest(start, main_cells)
		main_cells.append_array(_dig_tunnel(start, target))

func _closest(from: Vector2i, cells: Array[Vector2i]) -> Vector2i:
	var best := cells[0]
	var best_dist := absi(best.x - from.x) + absi(best.y - from.y)
	for cell in cells:
		var dist := absi(cell.x - from.x) + absi(cell.y - from.y)
		if dist < best_dist:
			best = cell
			best_dist = dist
	return best

# L-shape tunnels

func _dig_tunnel(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var dug: Array[Vector2i] = []
	var pos := from
	while pos.x != to.x:
		pos.x += signi(to.x - pos.x)
		if get_cell(pos.x, pos.y) == Globals.CellType.WALL:
			set_cell(pos.x, pos.y, Globals.CellType.CORRIDOR)
		dug.append(pos)
	while pos.y != to.y:
		pos.y += signi(to.y - pos.y)
		if get_cell(pos.x, pos.y) == Globals.CellType.WALL:
			set_cell(pos.x, pos.y, Globals.CellType.CORRIDOR)
		dug.append(pos)
	return dug

# sets spawn and exit areas
func place_spawn_and_exit() -> void:
	# Spawn = first walkable square found.
	var spawn := Vector2i(-1, -1)
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if is_walkable(x, z):
				spawn = Vector2i(x, z)
				break
		if spawn != Vector2i(-1, -1):
			break
	if spawn == Vector2i(-1, -1):
		push_warning("Map has no corridors. Try a lower corridor_threshold.")
		return

	# BFS again, this time measuring walking distance. The last square reached is the furthest.
	var visited := PackedByteArray()
	visited.resize(Globals.MAP_SIZE * Globals.MAP_SIZE)
	var queue: Array[Vector2i] = [spawn]
	visited[idx(spawn.x, spawn.y)] = 1
	var furthest := spawn
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		furthest = cell
		for dir in DIRS:
			var next := cell + dir
			if is_walkable(next.x, next.y) and visited[idx(next.x, next.y)] == 0:
				visited[idx(next.x, next.y)] = 1
				queue.push_back(next)

	set_cell(spawn.x, spawn.y, Globals.CellType.SPAWN)
	set_cell(furthest.x, furthest.y, Globals.CellType.EXIT)

func print_map() -> void:
	var text := ""
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			match get_cell(x, z):
				Globals.CellType.CORRIDOR: text += "."
				Globals.CellType.SPAWN: text += "S"
				Globals.CellType.EXIT: text += "E"
				_: text += "#"
		text += "\n"
	print(text)

# 3D builder
## Helpers
## Which sides of a square lead to another walkable square.
func open_mask(x: int, z: int) -> int:
	var mask := 0
	for side: int in SIDE_DIRS:
		var d: Vector2i = SIDE_DIRS[side]
		if is_walkable(x + d.x, z + d.y):
			mask |= side
	return mask


static func count_sides(mask: int) -> int:
	var count := 0
	for side: int in SIDE_DIRS:
		if mask & side:
			count += 1
	return count


static func is_hall(open: int) -> bool:
	return open == NORTH | SOUTH or open == EAST | WEST


## Which sides the chosen mesh actually leaves open.
static func mesh_open_sides(open: int) -> int:
	if count_sides(open) == 3 or is_hall(open):
		return open
	return ALL_SIDES  # 4-way piece is used for everything else


func _choose_piece(open: int, rng: RandomNumberGenerator) -> Vector2i:
	if count_sides(open) == 3:
		return Vector2i(ID_JUNCTION_3, JUNCTION_3_TURNS[ALL_SIDES & ~open])
	if is_hall(open):
		var hall: int = HALL_VARIANTS[rng.randi_range(0, HALL_VARIANTS.size() - 1)]
		return Vector2i(hall, TURN_0 if open & NORTH else TURN_90)
	# Corners, dead ends, crossings: 4-way piece, walls close the unused sides.
	return Vector2i(ID_JUNCTION_4, TURN_0)

func _seal_transforms() -> Array[Transform3D]:
	var seals: Array[Transform3D] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if not is_walkable(x, z):
				continue
			var open := open_mask(x, z)
			var unused := mesh_open_sides(open) & ~open
			for side: int in SIDE_DIRS:
				if unused & side:
					seals.append(_edge_transform(x, z, side, 0.0))
	return seals


## Hall pieces have hollow pockets behind their walls; close them where a hall ends.
func _jamb_transforms() -> Array[Transform3D]:
	var jambs: Array[Transform3D] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if not is_walkable(x, z):
				continue
			var open := open_mask(x, z)
			if not is_hall(open):
				continue
			for side: int in SIDE_DIRS:
				if not open & side:
					continue
				var d: Vector2i = SIDE_DIRS[side]
				var nx := x + d.x
				var nz := z + d.y
				var hall_continues := is_walkable(nx, nz) and open_mask(nx, nz) == open
				if not hall_continues:
					jambs.append(_edge_transform(x, z, side, -JAMB_OFFSET))
					jambs.append(_edge_transform(x, z, side, JAMB_OFFSET))
	return jambs


func _edge_transform(x: int, z: int, side: int, along: float) -> Transform3D:
	var d: Vector2i = SIDE_DIRS[side]
	var outward := Vector3(d.x, 0.0, d.y)
	var sideways := Vector3(absf(d.y), 0.0, absf(d.x))
	var pos := map_to_local(square_to_cell(x, z)) + outward * (PIECE_SIZE / 2.0) + sideways * along
	pos.y = SEAL_CENTER_Y
	var turned := side == EAST or side == WEST
	return Transform3D(Basis(Vector3.UP, PI / 2.0) if turned else Basis(), pos)

## All walls of one size = one MultiMesh draw call + one static body.
func _build_wall_batch(batch_name: String, transforms: Array[Transform3D], box_size: Vector3, mat: Material) -> void:
	if transforms.is_empty():
		return
	var box := BoxMesh.new()
	box.size = box_size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var visual := MultiMeshInstance3D.new()
	visual.name = batch_name
	visual.multimesh = mm
	visual.material_override = mat
	_generated.add_child(visual)

	var shape := BoxShape3D.new()
	shape.size = box_size
	var body := StaticBody3D.new()
	body.name = batch_name + "Collision"
	for t in transforms:
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = t
		body.add_child(col)
	_generated.add_child(body)


func _make_wall_material() -> StandardMaterial3D:
	var base := mesh_library.get_item_mesh(ID_JUNCTION_4).surface_get_material(0)
	var mat: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_color = Color(0.65, 0.65, 0.65)
	return mat


## The 3-way mesh is 0.5 m off-centre. Fix it on a copy of the library, once.
func _fix_library_offsets() -> void:
	if _library_fixed:
		return
	_library_fixed = true
	mesh_library = mesh_library.duplicate()
	var shift := Transform3D(Basis(), JUNCTION_3_OFFSET)
	mesh_library.set_item_mesh_transform(ID_JUNCTION_3, shift * mesh_library.get_item_mesh_transform(ID_JUNCTION_3))
	var shapes := mesh_library.get_item_shapes(ID_JUNCTION_3)
	for i in range(1, shapes.size(), 2):
		shapes[i] = shift * shapes[i]
	mesh_library.set_item_shapes(ID_JUNCTION_3, shapes)

## Main Function
func build_3d() -> void:
	_fix_library_offsets()
	clear()
	if _generated:
		_generated.free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)

	# Same seed as the noise, so the same map always gets the same hall textures.
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_object.seed

	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if not is_walkable(x, z):
				continue
			var piece := _choose_piece(open_mask(x, z), rng)  # x = item, y = turn
			set_cell_item(square_to_cell(x, z), piece.x, piece.y)

	var mat := _make_wall_material()
	_build_wall_batch("SealWalls", _seal_transforms(), SEAL_SIZE, mat)
	_build_wall_batch("HallJambs", _jamb_transforms(), JAMB_SIZE, mat)


## One map square = 2 x 2 GridMap cells.
func square_to_cell(x: int, z: int) -> Vector3i:
	return Vector3i(x * 2, 0, z * 2)
	

func get_spawn_world_position() -> Vector3:
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if get_cell(x, z) == Globals.CellType.SPAWN:
				return to_global(map_to_local(square_to_cell(x, z))) + (Vector3.UP * 3)
	return global_position
	
	
func spawn_angel() -> void:
	if angel_scene == null:
		return
	var spawn := _find_cell(Globals.CellType.SPAWN)
	var dist := _distance_map(spawn)
	var max_dist := 0
	for d in dist:
		max_dist = maxi(max_dist, d)

	var far: Array[Vector2i] = []
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if dist[idx(x, z)] >= max_dist / 2 and get_cell(x, z) == Globals.CellType.CORRIDOR:
				far.append(Vector2i(x, z))
	
	if far.is_empty():
		return

	var count := mini(min_angels + Globals.loop - 1, max_angels)

	var pages: Array = get_tree().get_nodes_in_group("diary")
	pages.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var sa := world_to_square(a.global_position)
		var sb := world_to_square(b.global_position)
		return dist[idx(sa.x, sa.y)] < dist[idx(sb.x, sb.y)])
	var guarded: Array = []
	if pages.size() > 1:
		guarded = pages.slice(maxi(1, pages.size() - count), pages.size())
	var spawn_sq := _find_cell(Globals.CellType.SPAWN)
	for page: Node3D in guarded:
		var psq := world_to_square(page.global_position)
		var angel: Node3D = angel_scene.instantiate()
		angel.is_guard = true
		angel.guard_page = page
		angel.home_square = psq
		var start := _guard_start_square(psq, spawn_sq)
		angel.position = map_to_local(square_to_cell(start.x, start.y)) + Vector3.UP * 3.0
		angel.add_to_group("angel")
		_generated.add_child(angel)

	var roamers := count - guarded.size()
	var posts: Array[Vector2i] = []
	if roamers > 0:
		posts.append(far.pick_random())
	while posts.size() < mini(roamers, far.size()):
		var best: Vector2i = far[0]
		var best_gap := -1
		for c in far:
			var gap := 1 << 30
			for p in posts:
				gap = mini(gap, absi(c.x - p.x) + absi(c.y - p.y))
			if gap > best_gap:
				best_gap = gap
				best = c
		posts.append(best)
	for sq in posts:
		var angel: Node3D = angel_scene.instantiate()
		angel.home_square = sq
		angel.position = map_to_local(square_to_cell(sq.x, sq.y)) + Vector3.UP * 3.0
		angel.add_to_group("angel")
		_generated.add_child(angel)
	print("Angels spawned: ", guarded.size() + posts.size(), " (", guarded.size(), " guarding pages, ", posts.size(), " roaming; loop ", Globals.loop, ")")


func _guard_start_square(page_sq: Vector2i, spawn_sq: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var sq := Vector2i(page_sq.x + dx, page_sq.y + dz)
			if sq == page_sq or not is_walkable(sq.x, sq.y):
				continue
			if absi(sq.x - spawn_sq.x) + absi(sq.y - spawn_sq.y) < 8:
				continue
			options.append(sq)
	return options.pick_random() if not options.is_empty() else page_sq


func _distance_map(start: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(Globals.MAP_SIZE * Globals.MAP_SIZE)
	dist.fill(-1)
	if not in_bounds(start.x, start.y):
		return dist
	dist[idx(start.x, start.y)] = 0
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for dir in DIRS:
			var next := cell + dir
			if is_walkable(next.x, next.y) and dist[idx(next.x, next.y)] == -1:
				dist[idx(next.x, next.y)] = dist[idx(cell.x, cell.y)] + 1
				queue.push_back(next)
	return dist


func _find_cell(type: int) -> Vector2i:
	for z in Globals.MAP_SIZE:
		for x in Globals.MAP_SIZE:
			if get_cell(x, z) == type:
				return Vector2i(x, z)
	return Vector2i.ZERO

func spawn_batteries() -> void:
	if battery_scene == null:
		return
	var placed := 0
	for zone_z in range(0, Globals.MAP_SIZE, battery_zone_size):
		for zone_x in range(0, Globals.MAP_SIZE, battery_zone_size):
			var dead_ends: Array[Vector2i] = []
			var corridors: Array[Vector2i] = []
			for z in range(zone_z, mini(zone_z + battery_zone_size, Globals.MAP_SIZE)):
				for x in range(zone_x, mini(zone_x + battery_zone_size, Globals.MAP_SIZE)):
					if get_cell(x, z) != Globals.CellType.CORRIDOR:
						continue
					if count_sides(open_mask(x, z)) == 1:
						dead_ends.append(Vector2i(x, z))
					else:
						corridors.append(Vector2i(x, z))
			var options := dead_ends if not dead_ends.is_empty() else corridors
			if options.is_empty():
				continue
			var sq: Vector2i = options.pick_random()
			var b: Node3D = battery_scene.instantiate()
			b.position = map_to_local(square_to_cell(sq.x, sq.y))
			b.position.y = item_height
			b.add_to_group("battery")
			_generated.add_child(b)
			placed += 1
	print("Batteries placed: ", placed)

func spawn_battery_at(sq: Vector2i) -> void:
	if battery_scene == null:
		return
	var b: Node3D = battery_scene.instantiate()
	b.position = map_to_local(square_to_cell(sq.x, sq.y))
	b.position.y = item_height
	b.add_to_group("battery")
	_generated.add_child(b)


func spawn_diary_pages() -> void:
	if diary_scene == null:
		return
	var remaining := Globals.PAGES_TOTAL - Globals.pages_found
	if remaining <= 0:
		return
	var dist := _distance_map(_find_cell(Globals.CellType.SPAWN))
	var max_dist := 0
	for d in dist:
		max_dist = maxi(max_dist, d)
	if max_dist <= 0:
		return

	var taken := {}
	for b in get_tree().get_nodes_in_group("battery"):
		taken[world_to_square((b as Node3D).global_position)] = true

	var placed := 0
	for band in remaining:
		var lo := 1 + max_dist * band / remaining
		var hi := max_dist * (band + 1) / remaining
		var options: Array[Vector2i] = []
		for z in Globals.MAP_SIZE:
			for x in Globals.MAP_SIZE:
				var d := dist[idx(x, z)]
				if d >= lo and d <= hi and get_cell(x, z) == Globals.CellType.CORRIDOR and not taken.has(Vector2i(x, z)):
					options.append(Vector2i(x, z))
		if options.is_empty():
			continue 
		var sq: Vector2i = options.pick_random()
		taken[sq] = true
		var page: Node3D = diary_scene.instantiate()
		page.position = map_to_local(square_to_cell(sq.x, sq.y))
		page.position.y = FLOOR_Y + item_height
		_generated.add_child(page)
		placed += 1
	print("Diary pages placed: ", placed, " (found so far: ", Globals.pages_found, ")")

func spawn_exit_gate() -> void:
	if exit_gate_scene == null:
		return
	var exit := _find_cell(Globals.CellType.EXIT)
	var open := open_mask(exit.x, exit.y)
	var side := NORTH
	for s: int in SIDE_DIRS:
		if not open & s:
			side = s
			break
	var d: Vector2i = SIDE_DIRS[side]
	var outward := Vector3(d.x, 0.0, d.y)
	var wall_distance := 1.7 if is_hall(open) else 2.7
	var gate: Node3D = exit_gate_scene.instantiate()
	gate.position = map_to_local(square_to_cell(exit.x, exit.y)) + outward * wall_distance
	gate.position.y = FLOOR_Y
	gate.rotation.y = atan2(-outward.x, -outward.z)
	_generated.add_child(gate)
