extends CharacterBody3D


@export var move_speed: float = 5.0
@export var light_range_bonus: float = 0.0
@export var ping_min: float = 10.0
@export var ping_max: float = 18.0
@export var torch_on_limit: float = 12.0
@export var min_explore_distance: int = 5
@export var notice_distance: float = 14.0
@export var repath_interval: float = 1.0
@export_group("Hunting range")
@export var hunt_range: float = 60.0
@export var sense_distance: float = 10.0
@export var chase_distance: float = 25.0
@export var catch_distance: float = 1.4
@export_group("Page guarding")
@export var guard_radius_squares: int = 6
@export_group("Guard post (keeps angels spread out)")
@export var patrol_radius_squares: int = 12
@export var min_spacing_squares: int = 8
@export_group("Catch-up speed")
@export var catchup_distance: float = 20.0
@export var catchup_multiplier: float = 1.8 
@export_group("Sprint alert")
@export var sprint_alert_squares: int = 15
@export_group("Hard mode (off by default)")
@export var limit_light_through_walls := false
@export var through_wall_range: float = 10.0
@export_group("")
@export var sting_distance: float = 6.0  # sting if it got this much closer since last seen

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var _maze: Node
var _player: Node3D
var _path: Array[Vector2i] = []
var _hunting := false
var _caught := false
var _ping_timer: float = 0.0
var _torch_on_time: float = 0.0
var _grind: AudioStreamPlayer3D
var _repath_timer := 0.0
var _was_lit := false
var _seen_dist := -1.0
var _keep_clear: Array[Vector2i] = []  # squares holding pages, batteries or the gate: never a wander destination
var is_guard := false              # set by the maze: this angel patrols around a diary page
var guard_page: Node3D
var home_square := Vector2i(-1, -1)  # this angel's guard post; set by the maze, or where it starts

@onready var touch_area: Area3D = $Area3D


func _ready() -> void:
	add_to_group("angel")
	_maze = get_tree().get_first_node_in_group("maze")
	_player = get_tree().get_first_node_in_group("player")
	touch_area.body_entered.connect(_on_body_entered)
	if home_square == Vector2i(-1, -1):
		home_square = _current_square()
	_ping_timer = randf_range(ping_min, ping_max)
	_grind = AudioStreamPlayer3D.new()
	_grind.name = "Grind"
	_grind.bus = &"SFX"
	_grind.unit_size = 6.0
	_grind.max_distance = 35.0
	_grind.stream = Audio.pick("statue_grind")
	add_child(_grind)


func _physics_process(delta: float) -> void:
	if _caught or not _player:
		return

	_update_ping(delta)
	_update_notice(delta)

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y += get_gravity().y * delta

	var lit := is_lit()
	if lit:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_follow_path()
		_face_player()
		_check_catch()

	move_and_slide()
	_update_audio(lit)


## Grind only while actually moving; sting if it crept closer while unseen.
func _update_audio(lit: bool) -> void:
	var moving := not lit and Vector2(velocity.x, velocity.z).length() > 0.1
	if _grind.stream:
		if moving and not _grind.playing:
			_grind.play()
		elif not moving and _grind.playing:
			_grind.stop()
	if lit:
		var d := global_position.distance_to(_player.global_position)
		if not _was_lit and _seen_dist >= 0.0 and _seen_dist - d > sting_distance:
			Audio.play_sting()  # has its own cooldown
		_seen_dist = d
	_was_lit = lit

func _update_notice(delta: float) -> void:
	var dist := global_position.distance_to(_player.global_position)
	var sensed := dist <= sense_distance            
	var tracking := _hunting and dist <= chase_distance
	var torch_alert: bool = _player.flashlight_on and dist <= notice_distance
	if not (sensed or tracking or torch_alert or _player.sprinting):
		return
	_repath_timer -= delta
	if _repath_timer > 0.0:
		return
	_repath_timer = repath_interval * (0.4 if sensed else 1.0)
	var path := _find_path(_current_square(), _player_square())
	if path.is_empty():
		return
	if sensed or tracking or torch_alert or path.size() < sprint_alert_squares:
		_path = path
		_hunting = true


func _update_ping(delta: float) -> void:
	if _player.flashlight_on:
		_torch_on_time += delta
	else:
		_torch_on_time = 0.0

	_ping_timer -= delta
	if _ping_timer > 0.0:
		return
	_ping_timer = randf_range(ping_min, ping_max)

	if _torch_on_time >= torch_on_limit and global_position.distance_to(_player.global_position) <= hunt_range:
		var player_square: Vector2i = _player_square()
		var path := _find_path(_current_square(), player_square)
		if not path.is_empty():
			_path = path
			_hunting = true



func _follow_path() -> void:
	var player_dist := global_position.distance_to(_player.global_position)
	if _hunting and player_dist > hunt_range:
		_path.clear()
		_hunting = false
	if _path.is_empty():
		if player_dist <= sense_distance:
			_hunting = true
			var to_player := (_player.global_position - global_position) * Vector3(1, 0, 1)
			var seek := to_player.normalized() * move_speed
			velocity.x = seek.x
			velocity.z = seek.z
			return
		_hunting = false
		_choose_explore_target()
		if _path.is_empty():
			velocity.x = 0.0
			velocity.z = 0.0
			return

	var next: Vector2i = _path[0]
	var goal: Vector3 = _maze.to_global(_maze.map_to_local(_maze.square_to_cell(next.x, next.y)))
	goal.y = global_position.y
	var to_goal := goal - global_position
	if to_goal.length() < 0.2:
		_path.pop_front()
		return
	var speed := move_speed
	if _hunting and player_dist > catchup_distance:
		speed *= catchup_multiplier
	var walk := to_goal.normalized() * speed
	velocity.x = walk.x
	velocity.z = walk.z


func _choose_explore_target() -> void:
	var here := _current_square()
	var others := _other_angel_squares()
	_keep_clear = _pickup_squares()
	_refresh_guard()
	var r := guard_radius_squares if guard_page else patrol_radius_squares
	# First choice: somewhere around its own guard post, not near another angel.
	for attempt in 60:
		var target := Vector2i(randi_range(home_square.x - r, home_square.x + r), randi_range(home_square.y - r, home_square.y + r))
		if _try_target(here, target, others, true):
			return
	# Nothing suitable in its area: anywhere in the maze, still away from the others.
	for attempt in 40:
		var target := Vector2i(randi_range(0, Globals.MAP_SIZE - 1), randi_range(0, Globals.MAP_SIZE - 1))
		if _try_target(here, target, others, true):
			return
	for attempt in 40:  # last resort: ignore spacing so it never just stands still
		var target := Vector2i(randi_range(0, Globals.MAP_SIZE - 1), randi_range(0, Globals.MAP_SIZE - 1))
		if _try_target(here, target, others, false):
			return


func _try_target(here: Vector2i, target: Vector2i, others: Array[Vector2i], keep_spacing: bool) -> bool:
	if not _maze.is_walkable(target.x, target.y):
		return false
	if absi(target.x - here.x) + absi(target.y - here.y) < min_explore_distance:
		return false
	if target in _keep_clear:
		return false  # do not park on a pickup or the gate and block the way to it
	if keep_spacing:
		for o in others:
			if absi(target.x - o.x) + absi(target.y - o.y) < min_spacing_squares:
				return false
	var path := _find_path(here, target)
	if path.is_empty():
		return false
	_path = path
	return true

func _refresh_guard() -> void:
	if not is_guard:
		return
	if guard_page and is_instance_valid(guard_page) and not guard_page.is_queued_for_deletion():
		return
	guard_page = null
	var taken: Array[Node] = []
	for a in get_tree().get_nodes_in_group("angel"):
		if a != self and is_instance_valid(a) and a.guard_page:
			taken.append(a.guard_page)
	var best: Node3D = null
	var best_gap := 1 << 30
	var here := _current_square()
	for p in get_tree().get_nodes_in_group("diary"):
		if p.is_queued_for_deletion() or p in taken:
			continue
		var sq: Vector2i = _maze.world_to_square((p as Node3D).global_position)
		var gap := absi(sq.x - here.x) + absi(sq.y - here.y)
		if gap < best_gap:
			best_gap = gap
			best = p
	if best:
		guard_page = best
		home_square = _maze.world_to_square(best.global_position)
	else:
		is_guard = false  # nothing left to guard: roams the whole maze


func _pickup_squares() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for g in ["battery", "diary", "exit_gate"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				out.append(_maze.world_to_square((n as Node3D).global_position))
	return out


func _other_angel_squares() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for a in get_tree().get_nodes_in_group("angel"):
		if a == self or not is_instance_valid(a):
			continue
		out.append(a._current_square())
		if not a._path.is_empty():
			out.append(a._path.back())
	return out

func _player_square() -> Vector2i:
	var sq: Vector2i = _maze.world_to_square(_player.global_position)
	if _maze.is_walkable(sq.x, sq.y):
		return sq
	var local: Vector3 = _maze.to_local(_player.global_position)
	var origin: Vector3 = _maze.map_to_local(_maze.square_to_cell(0, 0))
	var fx: float = (local.x - origin.x) / _maze.PIECE_SIZE
	var fz: float = (local.z - origin.z) / _maze.PIECE_SIZE
	var best := sq
	var best_d := INF
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(sq.x + dx, sq.y + dz)
			if not _maze.is_walkable(c.x, c.y):
				continue
			var d := Vector2(c.x - fx, c.y - fz).length_squared()
			if d < best_d:
				best_d = d
				best = c
	return best


func _current_square() -> Vector2i:
	return _maze.world_to_square(global_position)


## Shortest walkable path (BFS). Returns squares to visit, not including `from`.
func _find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if from == to or not _maze.is_walkable(to.x, to.y):
		return result
	var came_from := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0  # read index instead of pop_front(), which shifts the whole array every step
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if cell == to:
			break
		for dir in DIRS:
			var next := cell + dir
			if not came_from.has(next) and _maze.is_walkable(next.x, next.y):
				came_from[next] = cell
				queue.push_back(next)
	if not came_from.has(to):
		return result
	var step := to
	while step != from:
		result.append(step)
		step = came_from[step]
	result.reverse()
	return result


func _face_player() -> void:
	var look := _player.global_position
	look.y = global_position.y
	if global_position.distance_to(look) > 0.1:
		look_at(look, Vector3.UP)


func is_lit() -> bool:
	if not _player.flashlight_on or not _player.spotlight:
		return false
	var light: SpotLight3D = _player.spotlight
	var to_me := global_position + Vector3.UP - light.global_position
	if to_me.length() > light.spot_range + light_range_bonus:
		return false
	var beam_dir := -light.global_transform.basis.z
	var angle := rad_to_deg(beam_dir.angle_to(to_me.normalized()))
	if angle > light.spot_angle:
		return false
	if limit_light_through_walls and to_me.length() > through_wall_range:
		return _has_line_of_sight(light.global_position, global_position + Vector3.UP)
	return true


func _has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid(), _player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func free_step(distance: float) -> void:
	if _caught or not _player:
		return
	var path := _find_path(_current_square(), _player_square())
	var target := _player.global_position
	if not path.is_empty():
		target = _maze.to_global(_maze.map_to_local(_maze.square_to_cell(path[0].x, path[0].y)))
	var dir := (target - global_position) * Vector3(1, 0, 1)
	if dir.length() > 0.01:
		move_and_collide(dir.normalized() * distance)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_catch()


func _check_catch() -> void:
	var to_player := _player.global_position - global_position
	if absf(to_player.y) < 2.5 and Vector2(to_player.x, to_player.z).length() <= catch_distance:
		_catch()


func _catch() -> void:
	if _caught:
		return
	_caught = true
	if _grind:
		_grind.stop()
	_maze.call_deferred("play_caught_sequence")
