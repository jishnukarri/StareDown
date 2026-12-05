extends Control

@export var view_radius: int = 6
@export var square_px: float = 10.0

@export var background_color := Color(0.0, 0.0, 0.0, 0.6)
@export var corridor_color := Color(0.75, 0.75, 0.75, 0.9)
@export var spawn_color := Color(0.3, 0.6, 1.0)
@export var exit_color := Color(1.0, 0.82, 0.3)  # the gate, shown only once every page is found
@export var player_color := Color(1.0, 0.15, 0.15)

var _maze: GridMap
var _redraw_timer := 0.0
var _player: CharacterBody3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var size_px := (view_radius * 2 + 1) * square_px
	custom_minimum_size = Vector2(size_px, size_px)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if not _maze:
		_maze = get_tree().get_first_node_in_group("maze")
	if not _player:
		_player = get_tree().get_first_node_in_group("player")
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = 1.0 / 15.0  # 15 redraws a second is plenty for a small map
		queue_redraw()

func _draw() -> void:
	if not Globals.map_ready or not _maze or not _player:
		return

	var size_px := (view_radius * 2 + 1) * square_px
	draw_rect(Rect2(Vector2.ZERO, Vector2(size_px, size_px)), background_color)

	# Squares around the player
	var centre: Vector2i = _maze.world_to_square(_player.global_position)
	for dz in range(-view_radius, view_radius + 1):
		for dx in range(-view_radius, view_radius + 1):
			var color: Color
			match _maze.get_cell(centre.x + dx, centre.y + dz):
				Globals.CellType.CORRIDOR: color = corridor_color
				Globals.CellType.SPAWN: color = spawn_color
				Globals.CellType.EXIT: color = exit_color if Globals.pages_found >= Globals.PAGES_TOTAL else corridor_color
				_: continue  # wall: leave the background showing
			var pos := Vector2(dx + view_radius, dz + view_radius) * square_px
			draw_rect(Rect2(pos, Vector2(square_px, square_px)), color)

	if Globals.pages_found >= Globals.PAGES_TOTAL:
		var exit_sq := _find_exit()
		var off := Vector2(exit_sq - centre)
		if exit_sq.x >= 0 and (absi(exit_sq.x - centre.x) > view_radius or absi(exit_sq.y - centre.y) > view_radius):
			var to_gate := off.normalized()
			var middle := Vector2.ONE * (view_radius + 0.5) * square_px
			var at := middle + to_gate * (view_radius + 0.2) * square_px * 0.95
			draw_colored_polygon(PackedVector2Array([
				at + to_gate * square_px * 0.6,
				at + to_gate.rotated(2.4) * square_px * 0.5,
				at + to_gate.rotated(-2.4) * square_px * 0.5]), exit_color)

	var forward := -_player.global_transform.basis.z
	var dir := Vector2(forward.x, forward.z).normalized()
	var mid := Vector2.ONE * (view_radius + 0.5) * square_px
	var tip := mid + dir * square_px * 0.8
	var left := mid + dir.rotated(2.5) * square_px * 0.5
	var right := mid + dir.rotated(-2.5) * square_px * 0.5
	draw_colored_polygon(PackedVector2Array([tip, left, right]), player_color)
	
	
	for bat in get_tree().get_nodes_in_group("battery"):
		var s: Vector2i = _maze.world_to_square(bat.global_position)
		if absi(s.x - centre.x) <= view_radius and absi(s.y - centre.y) <= view_radius:
			var p := Vector2(s.x - centre.x + view_radius + 0.5, s.y - centre.y + view_radius + 0.5) * square_px
			draw_circle(p, square_px * 0.25, Color(0.4, 1.0, 0.4))
			
	for angel in get_tree().get_nodes_in_group("angel"):
		var sq: Vector2i = _maze.world_to_square(angel.global_position)
		var offset := Vector2(sq.x - centre.x + view_radius, sq.y - centre.y + view_radius)
		if absi(sq.x - centre.x) <= view_radius and absi(sq.y - centre.y) <= view_radius:
			draw_circle((offset + Vector2(0.5, 0.5)) * square_px, square_px * 0.35, Color(0.6, 0.2, 1.0))


func _find_exit() -> Vector2i:
	for i in Globals.map_data.size():
		if Globals.map_data[i] == Globals.CellType.EXIT:
			return Vector2i(i % Globals.MAP_SIZE, i / Globals.MAP_SIZE)
	return Vector2i(-1, -1)
