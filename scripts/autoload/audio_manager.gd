extends Node
## AudioManager : petits sons doux générés au lancement (aucun fichier audio nécessaire).
## AudioManager.play(&"plouf")

const RATE: int = 22050
const VOICES: int = 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()
## Proximité de l'eau (0 = loin, 1 = au bord), réglée par la scène principale : volume du clapotis.
var water_near: float = 1.0
## Part de nuit (0 à 1) : les oiseaux se taisent, les grillons chantent.
var night: float = 0.0
## Vent de la course ninja (0 à 1).
var rush: float = 0.0
## Force du vent (0 à 1), réglée par Atmosphere : le souffle enfle avec les rafales qu'on voit passer.
var gust: float = 0.2
## Présence de la silhouette du ciel (0 à 1), réglée par `SkyWatcher` : bourdon grave, souffle,
## et les grillons qui se taisent quand elle approche.
var dread: float = 0.0
var _wind: AudioStreamPlayer
var _water: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _bird: AudioStreamPlayer
var _critter: AudioStreamPlayer
var _drone: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _breath_wait: float = 12.0
var _songs: Array[AudioStreamWAV] = []
var _bird_wait: float = 3.0
## Sons lointains du folklore (glas), sur le volume « Ambiance ».
var _far: AudioStreamPlayer


func _ready() -> void:
	_rng.randomize()
	_open_cache()
	for bus: StringName in [&"Effets", &"Ambiance"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Effets"
		add_child(p)
		_players.append(p)
	_streams[&"pas_bois"] = _kept(&"pas_bois", func() -> AudioStreamWAV: return _step(0.16, 0.10, 135.0, 0.5, 0.16))
	_streams[&"pas_herbe"] = _kept(&"pas_herbe", func() -> AudioStreamWAV: return _step(0.15, 0.30, 70.0, 0.12, 0.34))
	_streams[&"pas_sable"] = _kept(&"pas_sable", func() -> AudioStreamWAV: return _step(0.17, 0.16, 60.0, 0.1, 0.5))
	_streams[&"ralenti"] = _kept(&"ralenti", func() -> AudioStreamWAV: return _whoosh(1.4, 0.6, 0.015, 0.09))
	_build_ambience()
	_streams[&"ruee"] = _kept(&"ruee", func() -> AudioStreamWAV: return _whoosh(0.8, 0.38, 0.03, 0.3))  # assez bas pour ne jamais saturer
	_streams[&"lancer"] = _kept(&"lancer", func() -> AudioStreamWAV: return _whoosh(0.3, 0.25, 0.05, 0.3))
	_streams[&"ferrage"] = _kept(&"ferrage", func() -> AudioStreamWAV: return _whoosh(0.2, 0.35, 0.12, 0.35))
	_streams[&"plouf"] = _kept(&"plouf", func() -> AudioStreamWAV: return _plouf())
	_streams[&"tic"] = _kept(&"tic", func() -> AudioStreamWAV: return _tic())
	_streams[&"touche"] = _kept(&"touche", func() -> AudioStreamWAV: return _nibble())
	_streams[&"bloup"] = _kept(&"bloup", func() -> AudioStreamWAV: return _bloup())
	_streams[&"clic"] = _kept(&"clic", func() -> AudioStreamWAV: return _click())
	_streams[&"eclabousse"] = _kept(&"eclabousse", func() -> AudioStreamWAV: return _splash())
	_streams[&"prise"] = _kept(&"prise", func() -> AudioStreamWAV: return _chime([523.25, 659.25, 783.99, 1046.5], 0.075, 1.0, 0.2))
	_streams[&"prise_rare"] = _kept(&"prise_rare", func() -> AudioStreamWAV:
		return _chime([523.25, 659.25, 783.99, 987.77, 1174.66, 1567.98], 0.07, 1.5, 0.2))
	_streams[&"prise_epique"] = _kept(&"prise_epique", func() -> AudioStreamWAV:
		return _chime([392.0, 493.88, 587.33, 783.99, 987.77, 1174.66, 1567.98, 1975.53], 0.075, 2.0, 0.22))
	_streams[&"prise_legendaire"] = _kept(&"prise_legendaire", func() -> AudioStreamWAV:
		return _chime([261.63, 329.63, 392.0, 523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.51,
		1567.98, 2093.0], 0.09, 2.8, 0.24))
	_streams[&"collection"] = _kept(&"collection", func() -> AudioStreamWAV: return _chime([783.99, 1046.5, 1318.51, 1567.98], 0.055, 0.9, 0.13))
	_streams[&"parfait"] = _kept(&"parfait", func() -> AudioStreamWAV: return _chime([1046.5, 1567.98], 0.06, 0.45, 0.18))
	_streams[&"record"] = _kept(&"record", func() -> AudioStreamWAV: return _chime([783.99, 1046.5, 1318.51], 0.09, 0.8, 0.16))
	_streams[&"rate"] = _kept(&"rate", func() -> AudioStreamWAV: return _chime([392.0, 329.63], 0.16, 0.6, 0.16))
	_streams[&"casse"] = _kept(&"casse", func() -> AudioStreamWAV: return _snap())
	_streams[&"battement"] = _kept(&"battement", func() -> AudioStreamWAV: return _heartbeat())
	_streams[&"grondement"] = _kept(&"grondement", func() -> AudioStreamWAV: return _growl())
	_streams[&"dechirure"] = _kept(&"dechirure", func() -> AudioStreamWAV: return _rip())
	_streams[&"souffle_proche"] = _kept(&"souffle_proche", func() -> AudioStreamWAV: return _near_breath())
	_streams[&"clac"] = _kept(&"clac", func() -> AudioStreamWAV: return _clack())
	_streams[&"caisse"] = _kept(&"caisse", func() -> AudioStreamWAV: return _chime([1567.98, 2093.0, 1760.0, 2349.32, 2637.02, 3135.96], 0.045, 0.7, 0.12))
	_streams[&"achat"] = _kept(&"achat", func() -> AudioStreamWAV: return _chime([659.25, 987.77, 1318.51], 0.05, 0.4, 0.15))
	_streams[&"objectif"] = _kept(&"objectif", func() -> AudioStreamWAV: return _chime([523.25, 659.25, 783.99, 1046.5, 1318.51], 0.06, 1.0, 0.15))
	# Cloche du grand ponton (départ d'une run) : trois coups graves qui résonnent.
	_streams[&"cloche"] = _kept(&"cloche", func() -> AudioStreamWAV: return _chime([392.0, 392.0, 392.0, 587.33], 0.42, 2.6, 0.2))
	_close_cache()


# --- Sons gardés d'un lancement à l'autre ---------------------------------------------

## Les sons sont calculés une seule fois, au premier lancement (3 à 4 s), puis relus dans ce fichier. Il est refait
## dès que ce script ou la version du jeu change ; l'effacer est sans risque.
const CACHE: String = "user://sons.cache"

var _cache: Dictionary = {}
var _cache_grew: bool = false


func _cache_key() -> String:
	return "%s %s %d" % [FileAccess.get_md5((get_script() as Script).resource_path),
		ProjectSettings.get_setting("application/config/version", ""), RATE]


func _open_cache() -> void:
	var file := FileAccess.open(CACHE, FileAccess.READ)
	if file == null:
		return
	var kept: Variant = file.get_var()
	if kept is Dictionary and (kept as Dictionary).get("cle", "") == _cache_key():
		_cache = kept


func _close_cache() -> void:
	if _cache_grew:
		_cache["cle"] = _cache_key()
		var file := FileAccess.open(CACHE, FileAccess.WRITE)
		if file != null:
			file.store_var(_cache)
	_cache.clear()


func _kept(sound: StringName, build: Callable) -> AudioStreamWAV:
	var id: String = sound
	var saved: Variant = _cache.get(id)
	if saved is Array and (saved as Array).size() == 2:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = saved[0]
		if int(saved[1]) > 0:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = int(saved[1])
		return wav
	var made: AudioStreamWAV = build.call()
	_cache[id] = [made.data, made.loop_end if made.loop_mode != AudioStreamWAV.LOOP_DISABLED else 0]
	_cache_grew = true
	return made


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


# --- Ambiance -----------------------------------------------------------------

## Vent dans les feuilles et clapotis en boucle, chants d'oiseaux de temps en temps.
func _build_ambience() -> void:
	_wind = _loop_player(_kept(&"vent", _wind_loop))
	_water = _loop_player(_kept(&"clapotis", _lap_loop))
	_crickets = _loop_player(_kept(&"grillons", _cricket_loop))
	_drone = _loop_player(_kept(&"bourdon", _drone_loop))
	_breath = AudioStreamPlayer.new()
	_breath.bus = &"Ambiance"
	_breath.stream = _kept(&"souffle", _breath_sound)
	add_child(_breath)
	_bird = AudioStreamPlayer.new()
	_bird.bus = &"Ambiance"
	add_child(_bird)
	_critter = AudioStreamPlayer.new()
	_critter.bus = &"Ambiance"
	add_child(_critter)
	_streams[&"coa"] = _kept(&"coa", func() -> AudioStreamWAV: return _croak())
	_far = AudioStreamPlayer.new()
	_far.bus = &"Ambiance"
	add_child(_far)
	# Folklore de l'étang (zone 1) : joués par FolkDecor, la plupart dans l'espace (AudioStreamPlayer3D).
	_streams[&"carillon_os"] = _kept(&"carillon_os", func() -> AudioStreamWAV: return _bone_chimes())
	_streams[&"chuchotement"] = _kept(&"chuchotement", func() -> AudioStreamWAV: return _whisper())
	_streams[&"craquement"] = _kept(&"craquement", func() -> AudioStreamWAV: return _twig_snap())
	_streams[&"glas"] = _kept(&"glas", func() -> AudioStreamWAV: return _toll())
	_streams[&"corbeau"] = _kept(&"corbeau", func() -> AudioStreamWAV: return _caw())
	_streams[&"fredonnement"] = _kept(&"fredonnement", func() -> AudioStreamWAV: return _hum())
	_streams[&"grincement"] = _kept(&"grincement", func() -> AudioStreamWAV: return _creak())
	_streams[&"hululement"] = _kept(&"hululement", func() -> AudioStreamWAV: return _hoot())
	_streams[&"chauve_souris"] = _kept(&"chauve_souris", func() -> AudioStreamWAV: return _bat_chirp())
	# Rivière (zone 2) : battoir des lavandières sur la pierre du lavoir, joué par RiverFolk.
	_streams[&"battoir"] = _kept(&"battoir", func() -> AudioStreamWAV: return _battoir())
	for k in 5:
		_songs.append(_kept(StringName("chant_%d" % k), _birdsong.bind(k)))


## Bruit d'animal, sur le volume « Ambiance ». Un seul à la fois : le suivant attend la fin du précédent.
func ambient(sound: StringName, volume_db: float) -> void:
	if _critter.playing or not _streams.has(sound):
		return
	_critter.stream = _streams[sound]
	_critter.volume_db = volume_db
	_critter.pitch_scale = _rng.randf_range(0.85, 1.2)
	_critter.play()


## Flux d'un son généré, pour un lecteur placé dans le monde (AudioStreamPlayer3D).
func stream(sound: StringName) -> AudioStreamWAV:
	return _streams.get(sound) as AudioStreamWAV


## Son lointain, sans direction (le glas) : un seul à la fois.
func far(sound: StringName, volume_db: float) -> void:
	if _far.playing or not _streams.has(sound):
		return
	_far.stream = _streams[sound]
	_far.volume_db = volume_db
	_far.pitch_scale = _rng.randf_range(0.94, 1.03)
	_far.play()


func _loop_player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Ambiance"
	p.volume_db = -60.0
	add_child(p)
	p.play()
	return p


func _process(delta: float) -> void:
	var real: float = delta / maxf(Engine.time_scale, 0.05)
	_wind.volume_db = move_toward(_wind.volume_db, lerpf(lerpf(-22.0, -9.5, gust), -6.0, rush), real * 25.0)
	_wind.pitch_scale = 0.86 + 0.34 * gust + 0.6 * rush
	_water.volume_db = move_toward(_water.volume_db, lerpf(-44.0, -13.0, clampf(water_near, 0.0, 1.0)), real * 25.0)
	var hush: float = 1.0 - smoothstep(0.35, 0.8, dread)  # la nature se tait quand elle approche
	_crickets.volume_db = move_toward(_crickets.volume_db,
		lerpf(-60.0, -21.0, smoothstep(0.4, 0.75, night) * hush), real * 25.0)
	_drone.volume_db = move_toward(_drone.volume_db, lerpf(-30.0, -7.0, dread), real * 8.0)
	_drone.pitch_scale = 1.0 - 0.06 * dread
	_breath_wait -= real
	if _breath_wait <= 0.0:
		_breath_wait = _rng.randf_range(14.0, 30.0) * lerpf(1.0, 0.5, dread)
		if dread > 0.25:
			_breath.volume_db = lerpf(-22.0, -6.0, dread)
			_breath.pitch_scale = _rng.randf_range(0.85, 1.05)
			_breath.play()
	_bird_wait -= real
	if _bird_wait <= 0.0 and night < 0.5:
		_bird_wait = _rng.randf_range(3.5, 10.0)
		_bird.stream = _songs[_rng.randi() % _songs.size()]
		_bird.volume_db = _rng.randf_range(-26.0, -17.0)  # plus ou moins loin
		_bird.pitch_scale = _rng.randf_range(0.88, 1.12)
		_bird.play()


## Recolle la fin sur le début pour une boucle sans claquement.
func _make_loop(buf: PackedFloat32Array, fade: float = 0.5) -> AudioStreamWAV:
	var n: int = int(fade * RATE)
	var size: int = buf.size() - n
	for i in n:
		var u: float = float(i) / float(n)
		buf[i] = buf[i] * sqrt(u) + buf[size + i] * sqrt(1.0 - u)
	buf.resize(size)
	var wav := _to_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = size
	return wav


func _wind_loop() -> AudioStreamWAV:
	var buf := _buffer(9.5)
	var a: float = 0.0
	var b: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var gust: float = 0.55 + 0.3 * sin(TAU * t / 9.0) + 0.15 * sin(TAU * t / 3.0 + 1.0)
		a += (_rng.randf_range(-1.0, 1.0) - a) * lerpf(0.03, 0.1, gust)
		b += (a - b) * 0.12
		# Limiteur doux : le bruit est tiré au hasard, une rafale ne doit jamais saturer.
		buf[i] = 0.9 * tanh(b * gust * 2.6 / 0.9)
	return _make_loop(buf)


## Clapotis : petites vagues espacées irrégulièrement, avec quelques bulles.
func _lap_loop() -> AudioStreamWAV:
	var buf := _buffer(8.5)
	var lp: float = 0.0
	var hp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var swell: float = pow(0.5 + 0.5 * sin(TAU * t / 2.0), 3.0) + 0.6 * pow(0.5 + 0.5 * sin(TAU * t / 1.6 + 2.0), 5.0)
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.14
		hp += (lp - hp) * 0.02
		buf[i] = (lp - hp) * (0.12 + swell * 0.5)
	for k in 16:
		var at: int = _rng.randi_range(0, buf.size() - int(0.1 * RATE))
		var f: float = _rng.randf_range(420.0, 900.0)
		var amp: float = _rng.randf_range(0.04, 0.12)
		var phase: float = 0.0
		for i in int(0.09 * RATE):
			var t: float = float(i) / RATE
			phase += TAU * f * (1.0 + t * 6.0) / RATE
			buf[at + i] += sin(phase) * amp * exp(-t * 45.0) * (1.0 - exp(-t * 500.0))
	return _make_loop(buf)


## Bourdon grave : deux notes très basses qui battent l'une contre l'autre, leurs harmoniques
## (audibles sur de petits haut-parleurs) et un grondement de bruit filtré qui enfle lentement.
func _drone_loop() -> AudioStreamWAV:
	var buf := _buffer(12.5)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var swell: float = 0.6 + 0.4 * sin(TAU * t / 12.0 - 1.2)
		var tone: float = sin(TAU * 41.2 * t) + 0.8 * sin(TAU * 43.65 * t) \
			+ 0.45 * sin(TAU * 82.4 * t + 0.3) + 0.3 * sin(TAU * 123.5 * t) * (0.5 + 0.5 * sin(TAU * t / 4.0))
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.02
		lp2 += (lp - lp2) * 0.05
		buf[i] = tone * 0.11 * swell + lp2 * 3.2 * (0.4 + 0.6 * swell)
	return _make_loop(buf, 1.5)


## Souffle immense, au loin : une longue inspiration puis une expiration, grave et feutrée.
func _breath_sound() -> AudioStreamWAV:
	var buf := _buffer(5.5)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 2.0, t) * (1.0 - smoothstep(2.0, 2.4, t)) * 0.7 \
			+ smoothstep(2.3, 2.8, t) * (1.0 - smoothstep(3.0, 5.5, t))
		var cut: float = lerpf(0.012, 0.03, env)
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
		lp2 += (lp - lp2) * 0.08
		buf[i] = (lp2 * 9.0 + sin(TAU * 55.0 * t) * 0.08) * env
	return _to_wav(buf)


## Grillons : deux chanteurs, stridulations brèves et espacées.
func _cricket_loop() -> AudioStreamWAV:
	var buf := _buffer(6.5)
	for singer in 2:
		var pitch: float = [4150.0, 4620.0][singer]
		var loud: float = [0.14, 0.07][singer]
		var at: float = 0.15 + singer * 0.37
		while at < 6.2:
			for pulse in 3:
				var start: int = int((at + pulse * 0.045) * RATE)
				var count: int = int(0.028 * RATE)
				for i in count:
					if start + i < buf.size():
						buf[start + i] += sin(TAU * pitch * i / RATE) * sin(PI * i / count) * loud
			at += [0.62, 0.83][singer] + _rng.randf_range(-0.04, 0.04)
	return _make_loop(buf)


## Un chant court : quelques notes sifflées qui glissent, différentes pour chaque oiseau.
func _birdsong(kind: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 40 + kind
	var notes: int = r.randi_range(3, 7)
	var base: float = r.randf_range(2300.0, 3700.0)
	var gap: float = r.randf_range(0.11, 0.2)
	var slide: float = r.randf_range(-900.0, 1100.0)
	var buf := _buffer(gap * notes + 0.25)
	for k in notes:
		var f: float = base * (1.0 + 0.12 * float(r.randi_range(-1, 1)))
		var length: float = gap * r.randf_range(0.55, 0.85)
		var start: int = int(gap * k * RATE)
		var phase: float = 0.0
		for i in int(length * RATE):
			var u: float = float(i) / (length * RATE)
			phase += TAU * (f + slide * u + 60.0 * sin(u * TAU * 3.0)) / RATE
			buf[start + i] += sin(phase) * pow(sin(u * PI), 1.5) * 0.3
	return _to_wav(buf)


## Coassement : deux « coa » graves, hachés par la vibration de la gorge.
func _croak() -> AudioStreamWAV:
	var buf := _buffer(0.52)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var local: float = fmod(t, 0.27) / 0.2
		phase += TAU * lerpf(560.0, 400.0, minf(local, 1.0)) / RATE
		if local < 1.0:
			var pulse: float = pow(0.5 + 0.5 * sin(TAU * 46.0 * t), 2.0)
			buf[i] = (sin(phase) + 0.5 * sin(phase * 2.0) + 0.25 * sin(phase * 3.0)) * pulse * sin(local * PI) * 0.26
	return _to_wav(buf)


## Bruit de pas : choc sourd (`knock` Hz) et froissement filtré.
func _step(duration: float, cut: float, knock: float, knock_amp: float, noise_amp: float) -> AudioStreamWAV:
	var buf := _buffer(duration)
	var lp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
		buf[i] = lp * noise_amp * 2.0 * exp(-t * 26.0) * (1.0 - exp(-t * 220.0)) \
			+ (sin(TAU * knock * t) + 0.35 * sin(TAU * knock * 2.7 * t)) * knock_amp * exp(-t * 38.0)
	return _to_wav(buf)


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


# --- Folklore de l'étang ------------------------------------------------------------

## Ramène le son à un niveau donné (crête entre 0 et 1) : jamais de saturation.
func _normalized(buf: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top: float = 0.0
	for v: float in buf:
		top = maxf(top, absf(v))
	if top > 0.0:
		var k: float = peak / top
		for i in buf.size():
			buf[i] *= k
	return _to_wav(buf)


## Carillon d'os : des osselets creux qui s'entrechoquent au vent, à intervalles irréguliers.
func _bone_chimes() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 71
	var buf := _buffer(1.9)
	var at: float = 0.02
	while at < 1.5:
		var f: float = r.randf_range(900.0, 1500.0)
		var start: int = int(at * RATE)
		var amp: float = r.randf_range(0.4, 1.0)
		for i in int(0.35 * RATE):
			if start + i >= buf.size():
				break
			var t: float = float(i) / RATE
			# Partiels inharmoniques, très amortis : un son sec et creux, ni métal ni bois.
			buf[start + i] += (sin(TAU * f * t) + 0.6 * sin(TAU * f * 2.76 * t) + 0.35 * sin(TAU * f * 5.4 * t)) \
				* exp(-t * 32.0) * (1.0 - exp(-t * 3000.0)) * amp
		at += r.randf_range(0.05, 0.28)
	return _normalized(buf, 0.55)


## Chuchotement : syllabes de souffle filtré, sifflantes par moments, sans un mot qu'on comprenne.
func _whisper() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 13
	var buf := _buffer(2.6)
	var lo: float = 0.0
	var lo2: float = 0.0
	var syl_t: float = 0.0
	var syl_len: float = 0.18
	var hiss: bool = false
	var gap: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		if t >= syl_t + syl_len + gap:
			syl_t = t
			syl_len = r.randf_range(0.09, 0.24)
			gap = r.randf_range(0.01, 0.12) if r.randf() < 0.8 else r.randf_range(0.2, 0.35)
			hiss = r.randf() < 0.3
		var u: float = (t - syl_t) / syl_len
		var env: float = sin(clampf(u, 0.0, 1.0) * PI) if u <= 1.0 else 0.0
		var n: float = r.randf_range(-1.0, 1.0)
		# Bande « voix » (souffle formé) ou sifflante (« s », « ch »).
		lo += (n - lo) * (0.55 if hiss else 0.22)
		lo2 += (lo - lo2) * (0.3 if hiss else 0.05)
		var band: float = lo - lo2
		buf[i] = band * env * (0.7 if hiss else 1.0) * (0.6 + 0.4 * sin(TAU * t / 2.6 * 1.3))
	return _normalized(buf, 0.5)


## Brindille qui casse sous un pas : deux ou trois claquements secs et un froissement.
func _twig_snap() -> AudioStreamWAV:
	var buf := _buffer(0.5)
	var lp: float = 0.0
	for k: float in [0.0, 0.045, 0.11]:
		var start: int = int(k * RATE)
		for i in int(0.06 * RATE):
			if start + i < buf.size():
				var t: float = float(i) / RATE
				buf[start + i] += _rng.randf_range(-1.0, 1.0) * exp(-t * 260.0) * (1.0 - k * 3.0) \
					+ sin(TAU * 210.0 * t) * exp(-t * 90.0) * 0.4
	for i in buf.size():
		var t: float = float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.25
		buf[i] += lp * 0.25 * smoothstep(0.08, 0.14, t) * exp(-maxf(t - 0.14, 0.0) * 9.0)
	return _normalized(buf, 0.6)


## Glas lointain : une cloche grave et fêlée (partiels inharmoniques qui battent), étouffée par la distance.
func _toll() -> AudioStreamWAV:
	var buf := _buffer(5.0)
	var f: float = 98.0
	var lp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var s: float = sin(TAU * f * t) + 0.7 * sin(TAU * f * 2.0 * t + 0.4) * exp(-t * 0.4) \
			+ 0.55 * sin(TAU * f * 2.41 * t) * exp(-t * 0.7) + 0.4 * sin(TAU * f * 3.02 * t) * exp(-t * 1.1) \
			+ 0.3 * sin(TAU * (f * 2.0 + 1.3) * t)  # légère fêlure : deux partiels proches qui battent
		var raw: float = s * exp(-t * 0.75) * (1.0 - exp(-t * 400.0))
		lp += (raw - lp) * 0.35
		buf[i] = lp
	return _normalized(buf, 0.45)


## Corbeau : trois croassements rauques, qui retombent.
func _caw() -> AudioStreamWAV:
	var buf := _buffer(1.25)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var local: float = fmod(t, 0.4)
		var k: int = int(t / 0.4)
		if local > 0.28 or k > 2:
			continue
		var u: float = local / 0.28
		var f: float = lerpf(560.0, 430.0, u) * (1.0 - 0.06 * k)
		phase += TAU * f / RATE
		var tone: float = 0.0
		for h in range(1, 9):
			tone += sin(phase * h) / float(h)
		var rasp: float = _rng.randf_range(-1.0, 1.0) * 0.5
		buf[i] = (tone * 0.6 + rasp) * (0.5 + 0.5 * sin(TAU * 70.0 * t)) * sin(u * PI) * (1.0 - 0.2 * k)
	return _normalized(buf, 0.5)


## Fredonnement lointain : une berceuse en mineur, bouche fermée, un peu trop lente.
func _hum() -> AudioStreamWAV:
	var notes: Array[float] = [220.0, 261.63, 246.94, 220.0, 196.0, 207.65, 220.0]
	var lens: Array[float] = [0.7, 0.7, 0.9, 0.7, 0.9, 0.6, 1.6]
	var total: float = 0.0
	for l: float in lens:
		total += l
	var buf := _buffer(total + 0.4)
	var phase: float = 0.0
	var at: float = 0.0
	var lp: float = 0.0
	for k in notes.size():
		var start: int = int(at * RATE)
		var count: int = int(lens[k] * RATE)
		for i in count:
			var t: float = float(i) / RATE
			var u: float = float(i) / count
			var vib: float = 1.0 + 0.012 * sin(TAU * 5.0 * (at + t)) * smoothstep(0.1, 0.4, u)
			var bend: float = 1.0 - 0.02 * smoothstep(0.75, 1.0, u)  # la note retombe un peu, comme fatiguée
			phase += TAU * notes[k] * vib * bend / RATE
			var voice: float = sin(phase) + 0.35 * sin(phase * 2.0) + 0.12 * sin(phase * 3.0)
			var env: float = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.85, 1.0, u) * 0.6)
			lp += (voice * env - lp) * 0.2  # étouffé par la distance
			if start + i < buf.size():
				buf[start + i] = lp
		at += lens[k]
	return _normalized(buf, 0.42)


## Hululement de chouette : un « hou » long, un silence, puis un trémolo qui retombe.
func _hoot() -> AudioStreamWAV:
	var buf := _buffer(2.6)
	var parts: Array[Vector3] = [Vector3(0.0, 0.55, 410.0), Vector3(1.35, 0.16, 395.0), Vector3(1.6, 0.16, 400.0),
		Vector3(1.85, 0.6, 385.0)]  # début (s), durée (s), fréquence (Hz)
	var phase: float = 0.0
	var lp: float = 0.0
	for part: Vector3 in parts:
		var start: int = int(part.x * RATE)
		var count: int = int(part.y * RATE)
		for i in count:
			var u: float = float(i) / count
			var f: float = part.z * (1.0 + 0.05 * sin(u * PI) - 0.08 * u) * (1.0 + 0.04 * sin(TAU * 11.0 * u * part.y))
			phase += TAU * f / RATE
			var env: float = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.6, 1.0, u))
			var voice: float = sin(phase) + 0.15 * sin(phase * 2.0) + _rng.randf_range(-0.08, 0.08)
			lp += (voice * env - lp) * 0.35
			if start + i < buf.size():
				buf[start + i] = lp
	return _normalized(buf, 0.45)


## Petits cris aigus de chauve-souris, à peine audibles.
func _bat_chirp() -> AudioStreamWAV:
	var buf := _buffer(0.6)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var local: float = fmod(t, 0.11)
		if local > 0.035 or t > 0.5:
			continue
		var u: float = local / 0.035
		var f: float = lerpf(5200.0, 3600.0, u)
		phase += TAU * f / RATE
		buf[i] = sin(phase) * sin(u * PI)
	return _normalized(buf, 0.3)


## Grincement : une corde qui frotte sur du bois sous le poids de ce qui y pend.
## Battoir : linge mouillé frappé sur la pierre (choc sourd et claquement humide), puis l'écho de la vallée.
func _battoir() -> AudioStreamWAV:
	var buf := _buffer(0.9)
	var lp: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.35
		var hit: float = sin(TAU * (95.0 + 160.0 * exp(-t * 40.0)) * t) * exp(-t * 22.0) * 0.55 + lp * exp(-t * 70.0) * 0.9
		buf[i] = hit
	var echo: int = int(0.21 * RATE)
	for i in range(buf.size() - 1, echo - 1, -1):
		buf[i] += buf[i - echo] * 0.32
	return _normalized(buf, 0.8)


## Un cœur énorme, sous l'eau : deux coups sourds.
func _heartbeat() -> AudioStreamWAV:
	var buf := _buffer(0.9)
	for i in buf.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		for hit: Array in [[0.0, 1.0], [0.24, 0.7]]:
			var u: float = t - float(hit[0])
			if u > 0.0:
				s += float(hit[1]) * sin(TAU * (52.0 * u - 34.0 * u * u)) * exp(-u * 11.0) * (1.0 - exp(-u * 220.0))
		buf[i] = s
	return _normalized(buf, 0.75)


## Un grondement qui monte du fond : voix trop grave, hachée, noyée dans le bruit.
func _growl() -> AudioStreamWAV:
	var buf := _buffer(3.6)
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 0.9, t) * (1.0 - smoothstep(2.2, 3.6, t))
		phase += TAU * (41.0 + 9.0 * sin(TAU * 0.35 * t) + 3.0 * sin(TAU * 6.3 * t)) / RATE
		var throat: float = pow(0.5 + 0.5 * sin(phase), 6.0) * 2.0 - 0.6
		var rasp: float = _rng.randf_range(-1.0, 1.0) * pow(0.5 + 0.5 * sin(phase * 0.5), 2.0)
		lp += (throat + rasp * 0.9 - lp) * 0.10
		lp2 += (lp - lp2) * 0.22
		buf[i] = lp2 * env
	return _normalized(buf, 0.8)


## Ce qui cède : fibres qui claquent, puis l'arrachement.
func _rip() -> AudioStreamWAV:
	var buf := _buffer(0.75)
	var lp: float = 0.0
	var snap: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		if _rng.randf() < 0.0035 * (1.0 + 4.0 * t):
			snap = _rng.randf_range(0.5, 1.0)
		snap *= 0.992
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.55, 0.12, t / 0.75)
		buf[i] = lp * (0.25 + snap) * (1.0 - exp(-t * 60.0)) * exp(-t * 3.4) + 0.6 * sin(TAU * 74.0 * t) * exp(-t * 9.0)
	return _normalized(buf, 0.6)


## Une inspiration, tout près, par une gorge immense.
func _near_breath() -> AudioStreamWAV:
	var buf := _buffer(3.2)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 1.3, t) * (1.0 - smoothstep(1.4, 1.7, t)) + 1.2 * smoothstep(1.75, 1.95, t) * (1.0 - smoothstep(2.1, 3.2, t))
		var cut: float = 0.03 + 0.10 * smoothstep(0.0, 1.4, t) * (1.0 - smoothstep(1.4, 2.0, t))
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
		lp2 += (lp - lp2) * 0.3
		buf[i] = (lp2 * (1.0 + 0.5 * sin(TAU * 23.0 * t)) + 0.10 * sin(TAU * 47.0 * t)) * env
	return _normalized(buf, 0.7)


func _creak() -> AudioStreamWAV:
	var buf := _buffer(1.1)
	var phase: float = 0.0
	for i in buf.size():
		var t: float = float(i) / RATE
		var u: float = t / 1.1
		var f: float = lerpf(170.0, 240.0, sin(u * PI)) + 25.0 * sin(TAU * 7.0 * t)
		phase += TAU * f / RATE
		# Frottement par à-coups (adhérence puis glissement) : une dent de scie hachée.
		var saw: float = 2.0 * fmod(phase / TAU, 1.0) - 1.0
		var grip: float = pow(0.5 + 0.5 * sin(TAU * 31.0 * t), 3.0)
		buf[i] = saw * grip * sin(u * PI)
	return _normalized(buf, 0.35)

