extends Control

@export var background_color := Color(0.0, 0.0, 0.0, 0.85)
@export var corridor_color := Color(0.75, 0.75, 0.75)
@export var spawn_color := Color(0.3, 0.6, 1.0)
@export var angel_color := Color(0.6, 0.2, 1.0)
@export var player_color := Color(1.0, 0.15, 0.15)
@export var angel_reveal_interval: float = 1.0
@export var gate_color := Color(1.0, 0.82, 0.3)
@export var next_page_color := Color(1.0, 0.85, 0.4)


var _angel_snapshot: Array[Vector2i] = []
var _snapshot_timer: float = 0.0
@export var screen_fill: float = 0.85

var _maze: Node
var _player: Node3D
var _guide: Node


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		visible = not visible


func _process(_delta: float) -> void:
	_snapshot_timer -= _delta
	if _snapshot_timer <= 0.0 and _maze:
		_snapshot_timer = angel_reveal_interval
		_angel_snapshot.clear()
		for angel in get_tree().get_nodes_in_group("angel"):
			_angel_snapshot.append(_maze.world_to_square(angel.global_position))
	if not visible:
		return
	if not _maze:
		_maze = get_tree().get_first_node_in_group("maze")
	if not _player:
		_player = get_tree().get_first_node_in_group("player")
	if not _guide:
		_guide = get_tree().get_first_node_in_group("guide")
	queue_redraw()


func _draw() -> void:
	if not Globals.map_ready or not _maze or not _player:
		return
	draw_rect(Rect2(Vector2.ZERO, size), background_color)

	# fit in center of screen
	var n := Globals.MAP_SIZE
	var cell := minf(size.x, size.y) * screen_fill / n
	var origin := (size - Vector2(n, n) * cell) / 2.0

	var all_pages := Globals.pages_found >= Globals.PAGES_TOTAL
	for z in n:
		for x in n:
			var color: Color
			match _maze.get_cell(x, z):
				Globals.CellType.CORRIDOR: color = corridor_color
				Globals.CellType.EXIT: color = gate_color if all_pages else corridor_color
				Globals.CellType.SPAWN: color = spawn_color
				_: continue
			draw_rect(Rect2(origin + Vector2(x, z) * cell, Vector2(cell, cell)), color)

	if _guide and _guide.has_next and not all_pages:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		var centre: Vector2 = origin + (_guide.area_center + Vector2(0.5, 0.5)) * cell
		var radius: float = _guide.area_radius * cell
		var c := next_page_color
		c.a = 0.08 + 0.14 * pulse
		draw_circle(centre, radius, c)
		c.a = 0.35 + 0.35 * pulse
		draw_arc(centre, radius, 0.0, TAU, 48, c, 2.0)

	# Angels
	# fades the colour based on time
	var age := 1.0 - _snapshot_timer / angel_reveal_interval
	var faded := angel_color
	faded.a = lerpf(1.0, 0.3, age)
	
	for a in _angel_snapshot:
		draw_circle(origin + (Vector2(a) + Vector2(0.5, 0.5)) * cell, cell * 0.4, angel_color)
	
	# Player arrow
	var p: Vector2i = _maze.world_to_square(_player.global_position)
	var mid := origin + (Vector2(p) + Vector2(0.5, 0.5)) * cell
	var forward := -_player.global_transform.basis.z
	var dir := Vector2(forward.x, forward.z).normalized()
	var tip := mid + dir * cell * 0.9
	var left := mid + dir.rotated(2.5) * cell * 0.55
	var right := mid + dir.rotated(-2.5) * cell * 0.55
	draw_colored_polygon(PackedVector2Array([tip, left, right]), player_color)
