extends Node

var cracks: Array[AudioStreamWAV] = []
var chime: AudioStreamWAV
var crack_player := AudioStreamPlayer.new()
var chime_player := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(crack_player)
	add_child(chime_player)
	for variety in range(3):
		for take in range(3):
			cracks.append(_make_crack(variety, take))
	chime = _make_chime()


func crack(variety: int, strength: float, quiet: bool) -> void:
	crack_player.stream = cracks[variety * 3 + randi_range(0, 2)]
	crack_player.pitch_scale = lerpf(0.93, 1.08, strength)
	crack_player.volume_db = -14.0 if quiet else lerpf(-5.0, -1.0, strength)
	crack_player.play()


func gold() -> void:
	chime_player.stream = chime
	chime_player.pitch_scale = 1.0
	chime_player.volume_db = -7.0
	chime_player.play()


func knowledge() -> void:
	chime_player.stream = chime
	chime_player.pitch_scale = 1.15
	chime_player.volume_db = -12.0
	chime_player.play()


func _make_crack(variety: int, take: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1001 + variety * 11 + take
	var samples := PackedByteArray()
	samples.resize(12000 * 2)
	var low := 0.0
	var decay := [37.0, 49.0, 29.0][variety] as float
	for i in range(12000):
		var t := float(i) / 32000.0
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.28)
		var snap := (noise - low * 0.6) * exp(-t * decay) * 0.73
		var thud := sin(TAU * (135.0 - 18.0 * variety) * t) * exp(-t * 72.0) * 0.24
		var grit := low * exp(-absf(t - 0.045) * 77.0) * 0.55
		var tail := noise * exp(-absf(t - (0.110 + take * 0.012)) * 91.0) * 0.17
		_write_sample(samples, i, snap + thud + grit + tail)
	return _wave(samples)


func _make_chime() -> AudioStreamWAV:
	var samples := PackedByteArray()
	samples.resize(32000 * 2)
	for i in range(32000):
		var t := float(i) / 32000.0
		var value := 0.0
		for voice in range(3):
			var u := t - voice * 0.06
			if u >= 0.0:
				var hz := [659.25, 880.0, 1318.51][voice] as float
				var envelope := minf(u * 210.0, 1.0) * exp(-u * 6.5)
				value += envelope * (sin(TAU * hz * u) + 0.23 * sin(TAU * hz * 2.01 * u)) * 0.19
		_write_sample(samples, i, value)
	return _wave(samples)


func _write_sample(samples: PackedByteArray, i: int, value: float) -> void:
	samples.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 32767.0))


func _wave(samples: PackedByteArray) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 32000
	wave.data = samples
	return wave
