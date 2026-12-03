extends AudioStreamPlayer3D

@export var min_interval := 6.0
@export var max_interval := 25.0

var _timer := Timer.new()

func _ready() -> void:
	bus = &"Ambience"
	unit_size = 6.0
	max_distance = 30.0
	volume_db = -8.0
	_timer.one_shot = true
	_timer.timeout.connect(_drip)
	add_child(_timer)
	_timer.start(randf_range(0.0, max_interval))

func _drip() -> void:
	var s := Audio.pick("drip")
	if s:
		stream = s
		pitch_scale = randf_range(0.9, 1.1)
		play()
	_timer.start(randf_range(min_interval, max_interval))
