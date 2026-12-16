class_name AudioGen
extends RefCounted
## Procedurally generated sounds (no audio asset files needed).

const RATE := 22050


static func engine_loop() -> AudioStreamWAV:
	var period := 256
	var periods := 8
	var n := period * periods
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in n:
		var ph := TAU * float(i % period) / period
		var s := sin(ph) * 0.5 + sin(ph * 2.0) * 0.35 + sin(ph * 3.0) * 0.22 + sin(ph * 4.0) * 0.12 + sin(ph * 6.0) * 0.08
		s += (rng.randf() - 0.5) * 0.12
		data.encode_s16(i * 2, int(clampf(s * 0.55, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	w.data = data
	return w


static func crash() -> AudioStreamWAV:
	var n := int(RATE * 0.7)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 7.0)
		var s := (rng.randf() * 2.0 - 1.0) * env * 0.8 + sin(TAU * 70.0 * t) * exp(-t * 9.0) * 0.8
		if t < 0.12:
			s += (rng.randf() * 2.0 - 1.0) * 0.5 * exp(-t * 30.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
