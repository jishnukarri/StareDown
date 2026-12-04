extends CanvasLayer

@export var max_distance := 20.0   # beyond this: silence
@export var min_bpm := 55.0
@export var max_bpm := 150.0
@export_range(-30.0, 6.0) var max_volume_db := -2.0
@export_range(0.0, 1.0) var max_pulse_alpha := 0.55

@onready var vignette: TextureRect = %Vignette
@onready var beat_player: AudioStreamPlayer = %BeatPlayer

var _lub: AudioStreamWAV
var _dub: AudioStreamWAV
var _intensity := 0.0       # smoothed 0..1
var _beat_timer := 0.0
var _dub_timer := -1.0
var _pulse := 0.0
var _scan_timer := 0.0
var _target := 0.0
var _player: Node3D


func _ready() -> void:
	_lub = _make_thump(62.0, 0.16, 14.0)
	_dub = _make_thump(80.0, 0.13, 18.0)
	vignette.modulate.a = 0.0


func _process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.2
		_target = _closeness()
	_intensity = move_toward(_intensity, _target, delta * 0.6)

	_pulse = maxf(0.0, _pulse - delta * 5.0)
	vignette.modulate.a = _pulse * _intensity * max_pulse_alpha
	if _intensity < 0.05:
		_beat_timer = 0.0
		return

	_beat_timer -= delta
	if _beat_timer <= 0.0:
		var bpm := lerpf(min_bpm, max_bpm, _intensity)
		_beat_timer = 60.0 / bpm
		_dub_timer = _beat_timer * 0.28  # "lub ... dub"
		_thump(_lub, 1.0)
	if _dub_timer >= 0.0:
		_dub_timer -= delta
		if _dub_timer < 0.0:
			_thump(_dub, 0.7)


## 0 (far / none) .. 1 (right next to a statue).
func _closeness() -> float:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return 0.0
	var nearest := INF
	for a in get_tree().get_nodes_in_group("angel"):
		nearest = minf(nearest, (a as Node3D).global_position.distance_to(_player.global_position))
	return clampf(1.0 - nearest / max_distance, 0.0, 1.0)


func _thump(stream: AudioStreamWAV, strength: float) -> void:
	beat_player.stream = stream
	beat_player.volume_db = lerpf(max_volume_db - 18.0, max_volume_db, _intensity) + linear_to_db(strength)
	beat_player.play()
	_pulse = strength


## A short decaying low sine = one heart "thump".
func _make_thump(freq: float, length: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := sin(TAU * freq * t) * exp(-t * decay) * 0.9
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
