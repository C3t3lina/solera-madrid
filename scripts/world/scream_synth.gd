class_name ScreamSynth
extends RefCounted
## Genera un grito corto: fuente con armónicos y vibrato, más aire. Provisional y propio.

const RATE := 22050
const SECONDS := 1.15


static func build(pitch: float) -> AudioStreamWAV:
	var count := int(SECONDS * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 7945
	var phase := 0.0
	var air := 0.0
	for i in count:
		var t := float(i) / RATE
		var life := t / SECONDS
		var tone := pitch * (780.0 + 420.0 * sin(minf(life * 2.2, 1.0) * PI * 0.5) - 260.0 * maxf(0.0, life - 0.7) / 0.3)
		tone *= 1.0 + 0.025 * sin(TAU * 7.5 * t) + noise.randf_range(-0.012, 0.012)
		phase = fposmod(phase + tone / RATE, 1.0)
		var voice := sin(TAU * phase) + 0.7 * sin(TAU * phase * 2.0) + 0.5 * sin(TAU * phase * 3.0) + 0.22 * sin(TAU * phase * 4.0)
		air = lerpf(air, noise.randf_range(-1.0, 1.0), 0.6)
		var envelope := minf(t / 0.05, 1.0) * minf((SECONDS - t) / 0.28, 1.0)
		var sample := tanh((voice * 0.55 + air * 0.35) * 1.3) * envelope * 0.7
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
