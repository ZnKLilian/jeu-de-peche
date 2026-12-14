extends Node
## AudioManager : petits sons doux générés au lancement (aucun fichier audio nécessaire).
## AudioManager.play(&"plouf")

const RATE: int = 22050
const VOICES: int = 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams[&"lancer"] = _whoosh(0.3, 0.25, 0.05, 0.3)
	_streams[&"ferrage"] = _whoosh(0.2, 0.35, 0.12, 0.35)
	_streams[&"plouf"] = _plouf()
	_streams[&"tic"] = _tic()
	_streams[&"touche"] = _nibble()
	_streams[&"bloup"] = _bloup()
	_streams[&"clic"] = _click()
	_streams[&"eclabousse"] = _splash()
	_streams[&"prise"] = _chime([523.25, 659.25, 783.99, 1046.5], 0.075, 1.0, 0.2)
	_streams[&"prise_rare"] = _chime([523.25, 659.25, 783.99, 987.77, 1174.66, 1567.98], 0.07, 1.5, 0.2)
	_streams[&"prise_epique"] = _chime([392.0, 493.88, 587.33, 783.99, 987.77, 1174.66, 1567.98, 1975.53], 0.075, 2.0, 0.22)
	_streams[&"prise_legendaire"] = _chime([261.63, 329.63, 392.0, 523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.51,
		1567.98, 2093.0], 0.09, 2.8, 0.24)
	_streams[&"collection"] = _chime([783.99, 1046.5, 1318.51, 1567.98], 0.055, 0.9, 0.13)
	_streams[&"parfait"] = _chime([1046.5, 1567.98], 0.06, 0.45, 0.18)
	_streams[&"record"] = _chime([783.99, 1046.5, 1318.51], 0.09, 0.8, 0.16)
	_streams[&"rate"] = _chime([392.0, 329.63], 0.16, 0.6, 0.16)
	_streams[&"casse"] = _snap()
	_streams[&"clac"] = _clack()
	_streams[&"caisse"] = _chime([1567.98, 2093.0, 1760.0, 2349.32, 2637.02, 3135.96], 0.045, 0.7, 0.12)
	_streams[&"achat"] = _chime([659.25, 987.77, 1318.51], 0.05, 0.4, 0.15)
	_streams[&"objectif"] = _chime([523.25, 659.25, 783.99, 1046.5, 1318.51], 0.06, 1.0, 0.15)


## Joue un son ; `pitch_jitter` varie légèrement la hauteur pour éviter la répétition mécanique.
func play(sound: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.04, pitch: float = 1.0) -> void:
	if not _streams.has(sound):
		return
	var p: AudioStreamPlayer = _players[_next]
	for i in VOICES:
		var candidate: AudioStreamPlayer = _players[(_next + i) % VOICES]
		if not candidate.playing:
			p = candidate
			break
	_next = (_players.find(p) + 1) % VOICES
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter))
	p.play()


# --- Synthèse ---------------------------------------------------------------

func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


func _buffer(duration: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(duration * RATE))
	return buf


## Souffle : bruit filtré dont la brillance monte puis redescend.
func _whoosh(duration: float, amp: float, cut_lo: float, cut_hi: float) -> AudioStreamWAV:
	var buf := _buffer(duration)
	var lp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / float(buf.size())
		var cut: float = lerpf(cut_lo, cut_hi, sin(t * PI))
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
		buf[i] = lp * amp * sin(t * PI) * 2.5
	return _to_wav(buf)


func _plouf() -> AudioStreamWAV:
	var buf := _buffer(0.45)
	var lp: float = 0.0
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.18
		phase += TAU * (90.0 + 520.0 * exp(-t * 9.0)) / RATE
		buf[i] = lp * exp(-t * 13.0) * 0.9 + sin(phase) * exp(-t * 11.0) * 0.35 * (1.0 - exp(-t * 300.0))
	return _to_wav(buf)


func _tic() -> AudioStreamWAV:
	var buf := _buffer(0.12)
	for i in buf.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		for t0: float in [0.0, 0.05]:
			if t >= t0:
				s += sin(TAU * 1650.0 * (t - t0)) * exp(-(t - t0) * 70.0)
		buf[i] = s * 0.22
	return _to_wav(buf)


func _nibble() -> AudioStreamWAV:
	var buf := _buffer(0.12)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		phase += TAU * (520.0 - 1800.0 * t) / RATE
		buf[i] = sin(phase) * exp(-t * 30.0) * 0.16 * (1.0 - exp(-t * 400.0))
	return _to_wav(buf)


func _bloup() -> AudioStreamWAV:
	var buf := _buffer(0.3)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		phase += TAU * (70.0 + 260.0 * exp(-t * 14.0)) / RATE
		buf[i] = sin(phase) * exp(-t * 9.0) * (1.0 - exp(-t * 250.0)) * 0.5
	return _to_wav(buf)


func _click() -> AudioStreamWAV:
	var buf := _buffer(0.03)
	var prev: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var n: float = _rng.randf_range(-1.0, 1.0)
		buf[i] = (n - prev) * exp(-t * 260.0) * 0.12
		prev = n
	return _to_wav(buf)


func _splash() -> AudioStreamWAV:
	var buf := _buffer(0.3)
	var lp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.35
		buf[i] = lp * exp(-t * 15.0) * 0.45 * (1.0 - exp(-t * 500.0))
	return _to_wav(buf)


func _snap() -> AudioStreamWAV:
	var buf := _buffer(0.35)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		phase += TAU * (180.0 + 900.0 * exp(-t * 18.0)) / RATE
		buf[i] = _rng.randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.5 + sin(phase) * exp(-t * 12.0) * 0.25
	return _to_wav(buf)


## Clac métallique : un brin de canne télescopique qui se verrouille.
func _clack() -> AudioStreamWAV:
	var buf := _buffer(0.09)
	for i in buf.size():
		var t: float = float(i) / RATE
		buf[i] = sin(TAU * 2600.0 * t) * exp(-t * 110.0) * 0.22 + sin(TAU * 4150.0 * t) * exp(-t * 170.0) * 0.12 \
			+ _rng.randf_range(-1.0, 1.0) * exp(-t * 420.0) * 0.25
	return _to_wav(buf)


## Petit carillon : notes égrenées (sinus + harmonique douce), chacune avec sa décroissance.
func _chime(notes: Array, spacing: float, duration: float, amp: float) -> AudioStreamWAV:
	var buf := _buffer(duration)
	for i in buf.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		for k in notes.size():
			var t0: float = k * spacing
			if t < t0:
				continue
			var dt: float = t - t0
			var f: float = notes[k]
			s += (sin(TAU * f * dt) + 0.25 * sin(TAU * f * 2.0 * dt)) * exp(-dt * 5.5) * (1.0 - exp(-dt * 600.0))
		buf[i] = s * amp
	return _to_wav(buf)
