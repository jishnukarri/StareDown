extends Node

const SOUNDS := {
	"wind": "res://assets/audio/compressed/wind_drone.ogg",
	"drip": ["res://assets/audio/compressed/drip.ogg"],
	"statue_sting": "res://assets/audio/compressed/sting.ogg",
	"torch_click": "res://assets/audio/compressed/flashlight_click.wav",
	"torch_sputter": "res://assets/audio/compressed/sputter.ogg",
	"death_laugh": "res://assets/audio/compressed/end.ogg",  # Creepy Girl Laugh by IENBA (CC0), plays while the player dies
}
const LOOPS := ["wind", "statue_grind"]

@export var sting_cooldown := 20.0

var _cache := {}
var _warned := {}
var _last_sting := -999.0
var _active_oneshots := 0
var _background: AudioStreamPlayer
const MAX_ONESHOTS := 6


func _ready() -> void:
	var wind := AudioStreamPlayer.new()
	wind.name = "Wind"
	wind.bus = &"Ambience"
	wind.volume_db = -10.0
	wind.stream = pick("wind")
	add_child(wind)
	if wind.stream:
		wind.play()


func load_stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	elif not _warned.has(path):
		_warned[path] = true
		push_warning("Audio: missing sound file %s" % path)
	_cache[path] = s
	return s


func pick(key: String) -> AudioStream:
	var entry: Variant = SOUNDS.get(key)
	if entry == null:
		return null 
	var path: String
	if entry is Array:
		var ok: Array = []
		for p in entry:
			if load_stream(p) != null:
				ok.append(p)
		if ok.is_empty():
			return null
		path = ok[randi() % ok.size()]
	else:
		path = entry
	var s := load_stream(path)
	if s != null and key in LOOPS:
		if s is AudioStreamOggVorbis:
			s.loop = true
		elif s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			var bytes := 1 if s.format == AudioStreamWAV.FORMAT_8_BITS else 2
			var frames: int = s.data.size() / (bytes * (2 if s.stereo else 1))
			s.loop_begin = 0
			s.loop_end = frames
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return s


func play_at(key: String, pos: Vector3, db := 0.0, pitch_var := 0.05, bus := &"SFX") -> void:
	var s := pick(key)
	var root := get_tree().current_scene
	if s == null or root == null or _active_oneshots >= MAX_ONESHOTS:
		return
	_active_oneshots += 1
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = bus
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	root.add_child(p)
	p.global_position = pos
	p.finished.connect(func() -> void:
		_active_oneshots -= 1
		p.queue_free())
	p.play()


func play_background(key: String, db := 0.0) -> void:
	var s := pick(key)
	if s == null:
		return
	stop_background(0.0)
	_background = AudioStreamPlayer.new()
	_background.stream = s
	_background.bus = &"SFX"
	_background.volume_db = db
	add_child(_background)
	_background.play()


func stop_background(fade := 0.4) -> void:
	if _background == null or not is_instance_valid(_background):
		return
	var p := _background
	_background = null
	if fade <= 0.0:
		p.queue_free()
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", -60.0, fade)
	t.tween_callback(p.queue_free)


func play_sting() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sting < sting_cooldown:
		return
	var s := pick("statue_sting")
	if s == null:
		return
	_last_sting = now
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = &"SFX"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func near_group(pos: Vector3, group: StringName, radius: float) -> bool:
	for n in get_tree().get_nodes_in_group(group):
		if n is Node3D and (n as Node3D).global_position.distance_to(pos) <= radius:
			return true
	return false
