class_name BeaconSound
extends RefCounted

static var _cached: AudioStreamWAV


static func make() -> AudioStreamWAV:
	if _cached:
		return _cached
	var rate := 16000
	var length := 6.4
	var n := int(rate * length)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var notes := [1046.5, 1318.5, 1568.0, 1318.5, 1760.0, 1568.0, 1318.5, 1046.5]
	for k in notes.size():
		var start := int(k * 0.8 * rate)
		var f: float = notes[k]
		for i in int(rate * 0.8):
			if start + i >= n:
				break
			var t := float(i) / rate
			var env := exp(-t * 4.0) * minf(t * 200.0, 1.0)  # quick attack, slow decay
			samples[start + i] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * env * 0.35
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	_cached = w
	return w
