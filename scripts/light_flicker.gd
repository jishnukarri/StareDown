class_name LightFlicker
extends Node

@export_range(0.0, 1.0, 0.01) var amount := 0.06    # +-fraction of base energy
@export var speed := 7.0                            # noise speed (higher = busier)
@export var low_power_boost := 4.0                  # extra flicker at full stress
@export_range(0.0, 1.0, 0.01) var low_power_dim := 0.55  # energy lost at full stress
@export var base_energy := -1.0                     # <0 = read from the light on start

var stress := 0.0
var sputter := false

var _light: Light3D
var _noise := FastNoiseLite.new()
var _t := 0.0


## Slow, gentle warm flicker for candles and lanterns.
static func candle() -> LightFlicker:
	var f := LightFlicker.new()
	f.amount = 0.15
	f.speed = 1.6
	return f


func _ready() -> void:
	_light = get_parent() as Light3D
	if _light == null:
		push_warning("LightFlicker must be a child of a Light3D")
		set_process(false)
		return
	if base_energy < 0.0:
		base_energy = _light.light_energy
	_noise.seed = randi()
	_noise.frequency = 1.0
	_t = randf() * 100.0


func _process(delta: float) -> void:
	_t += delta * speed
	var e := base_energy * (1.0 + _noise.get_noise_1d(_t) * amount * (1.0 + stress * low_power_boost))
	e *= lerpf(1.0, 1.0 - low_power_dim, stress)
	if stress > 0.0 and _noise.get_noise_1d(_t * 6.0 + 500.0) > 0.35:
		e *= lerpf(1.0, 0.25, stress)
	if sputter and _noise.get_noise_1d(_t * 2.0 + 900.0) < -0.1:
		e *= 0.05
	_light.light_energy = maxf(e, 0.0)
