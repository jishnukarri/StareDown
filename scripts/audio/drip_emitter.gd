extends AudioStreamPlayer3D
## A water drip somewhere in the dark. The drip recording is long, so each "drip" plays a short random
## slice of it, and only when the player is close enough to hear it (saves mixing 12 voices for nothing).

@export var min_interval := 6.0
@export var max_interval := 25.0
@export var slice_length := 3.0

var _timer := Timer.new()
var _stop := Timer.new()
var _player: Node3D


func _ready() -> void:
	bus = &"Ambience"
	unit_size = 6.0
	max_distance = 30.0
	volume_db = -8.0
	_timer.one_shot = true
	_timer.timeout.connect(_drip)
	add_child(_timer)
	_stop.one_shot = true
	_stop.timeout.connect(stop)
	add_child(_stop)
	_timer.start(randf_range(0.0, max_interval))


func _drip() -> void:
	_timer.start(randf_range(min_interval, max_interval))
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null or global_position.distance_to(_player.global_position) > max_distance:
		return  # too far to hear: skip
	var s := Audio.pick("drip")
	if s == null:
		return
	stream = s
	pitch_scale = randf_range(0.9, 1.1)
	var start := randf() * maxf(s.get_length() - slice_length, 0.0)
	play(start)
	_stop.start(slice_length)
