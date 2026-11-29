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
func _ready() -> void:
	map_data.resize(MAP_SIZE * MAP_SIZE)
