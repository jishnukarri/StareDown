extends  Node

enum CellType {
	WALL=0,
	CORRIDOR=1,
	SPAWN=2,
	EXIT=3
}
signal _map_generated

const  MAP_SIZE: int = 30 # 40x40

var map_data: PackedByteArray = []
var map_ready := false

signal input_device_changed

signal pages_changed
signal page_collected(number: int)  
const PAGES_TOTAL := 5
var pages_found := 0
var loop := 1
var bonus_page_found := false
var time_played := 0.0
var playing := false
var won := false
var show_intro := false
var intro_open := false
var dying := false


func reset_progress() -> void:
	pages_found = 0
	loop = 1
	bonus_page_found = false
	time_played = 0.0
	playing = true
	won = false
	show_intro = true
	pages_changed.emit()


func collect_page() -> void:
	pages_found = mini(pages_found + 1, PAGES_TOTAL)
	pages_changed.emit()
	page_collected.emit(pages_found)

var using_controller := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep tracking while the game is paused
	using_controller = not Input.get_connected_joypads().is_empty()
	map_data.resize(MAP_SIZE * MAP_SIZE)


func _process(delta: float) -> void:
	if playing and not get_tree().paused and not dying:
		time_played += delta


func _input(event: InputEvent) -> void:
	var now := using_controller
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		now = false
	if now != using_controller:
		using_controller = now
		input_device_changed.emit()
