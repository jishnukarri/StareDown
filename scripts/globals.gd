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
var using_controller := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep tracking while the game is paused
	using_controller = not Input.get_connected_joypads().is_empty()
	map_data.resize(MAP_SIZE * MAP_SIZE)


func _input(event: InputEvent) -> void:
	var now := using_controller
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		now = false
	if now != using_controller:
		using_controller = now
		input_device_changed.emit()
