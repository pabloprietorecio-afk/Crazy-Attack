class_name Sfx
extends Node
## Sonidos sintetizados en tiempo de carga (provisionales, sin archivos).
## Juguete para los soldados y recompensas; caja de música desafinada para la plaga.

const RATE := 22050

static var _cache: Dictionary = {}
var _streams: Dictionary = {}
var _players: Array = []
var _next: int = 0
var _last_play: Dictionary = {}
var music: AudioStreamPlayer
var tension: AudioStreamPlayer
var muted: bool = false


func _ready() -> void:
	for i in 12:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		_players.append(pl)
	if not _cache.is_empty():
		_streams = _cache
	else:
		_build_streams()
		_cache = _streams
	music = AudioStreamPlayer.new()
	music.stream = _streams["music"]
	music.volume_db = -9.0
	add_child(music)
	tension = AudioStreamPlayer.new()
	tension.stream = _streams["tension"]
	tension.volume_db = -80.0
	add_child(tension)


func _build_streams() -> void:
	_streams["pew"] = _make(0.07, _pew)
	_streams["fump"] = _make(0.14, _fump)
	_streams["pop"] = _make(0.16, _pop)
	_streams["gate_good"] = _make(0.42, _gate_good)
	_streams["gate_bad"] = _make(0.45, _gate_bad)
	_streams["clac"] = _make(0.05, _clac)
	_streams["boom"] = _make(0.6, _boom)
	_streams["boss"] = _make(1.6, _boss)
	_streams["win"] = _make(1.3, _win)
	_streams["lose"] = _make(1.8, _lose)
	_streams["click"] = _make(0.05, _click)
	_streams["music"] = _make_loop(_march_len(), _march)
	_streams["tension"] = _make_loop(4.0, _tension)


func play(name: String, vol_db: float = 0.0, pitch: float = 1.0, min_gap: float = 0.0) -> void:
	if muted or not _streams.has(name):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last_play.get(name, -10.0)) < min_gap:
		return
	_last_play[name] = now
	var pl: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	pl.stream = _streams[name]
	pl.volume_db = vol_db
	pl.pitch_scale = pitch
	pl.play()


func start_music() -> void:
	if not muted and not music.playing:
		music.play()
		tension.play()


func stop_music() -> void:
	music.stop()
	tension.stop()


## 0 = sin zombis cerca, 1 = plaga encima
func set_tension(t: float) -> void:
	tension.volume_db = lerp(-40.0, -6.0, clamp(t, 0.0, 1.0)) if t > 0.02 else -80.0


# ---------- síntesis ----------

func _make(dur: float, gen: Callable) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / RATE
		var s: float = clamp(gen.call(t, dur), -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _make_loop(dur: float, gen: Callable) -> AudioStreamWAV:
	var w := _make(dur, gen)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = int(dur * RATE)
	return w


static func _env(t: float, a: float, d: float) -> float:
	if t < a:
		return t / a
	return exp(-(t - a) / d)


static func _sq(ph: float) -> float:
	return 1.0 if fmod(ph, 1.0) < 0.5 else -1.0


static func _bell(t: float, f: float, d: float) -> float:
	# xilófono / glockenspiel: seno con armónicos que se apagan rápido
	var e: float = _env(t, 0.002, d)
	return e * (sin(TAU * f * t) + 0.35 * sin(TAU * f * 3.0 * t) * exp(-t * 18.0) + 0.15 * sin(TAU * f * 4.2 * t) * exp(-t * 30.0))


func _pew(t: float, _d: float) -> float:
	var f: float = lerp(1400.0, 500.0, t / 0.07)
	return 0.25 * _sq(f * t) * _env(t, 0.003, 0.025)


func _fump(t: float, _d: float) -> float:
	return (0.6 * sin(TAU * lerp(160.0, 60.0, t / 0.14) * t) + 0.3 * randf_range(-1, 1) * exp(-t * 40.0)) * _env(t, 0.004, 0.05)


func _pop(t: float, _d: float) -> float:
	var f: float = lerp(350.0, 1100.0, min(t / 0.05, 1.0))
	var pop: float = 0.55 * sin(TAU * f * t) * _env(t, 0.002, 0.04)
	var bells: float = 0.25 * _bell(max(t - 0.03, 0.0), 2093.0, 0.08) * (1.0 if t > 0.03 else 0.0)
	var noise: float = 0.3 * randf_range(-1, 1) * exp(-t * 60.0)
	return pop + bells + noise


func _gate_good(t: float, _d: float) -> float:
	var notes := [523.25, 659.25, 783.99, 1046.5]
	var s: float = 0.0
	for k in notes.size():
		var st: float = k * 0.065
		if t >= st:
			s += 0.32 * _bell(t - st, notes[k], 0.18)
	return s


func _gate_bad(t: float, _d: float) -> float:
	var f: float = lerp(330.0, 110.0, t / 0.45)
	var ph: float = f * t
	var saw: float = 2.0 * (ph - floor(ph + 0.5))
	return 0.35 * (saw * 0.6 + _sq(ph * 1.01) * 0.4) * _env(t, 0.01, 0.25)


func _clac(t: float, _d: float) -> float:
	return 0.4 * randf_range(-1, 1) * exp(-t * 120.0) + 0.3 * sin(TAU * 1800.0 * t) * exp(-t * 90.0)


func _click(t: float, _d: float) -> float:
	return 0.5 * sin(TAU * 1200.0 * t) * exp(-t * 80.0)


func _boom(t: float, _d: float) -> float:
	var low: float = 0.7 * sin(TAU * lerp(120.0, 35.0, t / 0.6) * t) * _env(t, 0.005, 0.2)
	var n: float = 0.45 * randf_range(-1, 1) * exp(-t * 7.0)
	var sparkle: float = 0.15 * _bell(t, 2637.0, 0.12) + 0.12 * _bell(max(t - 0.08, 0.0), 3136.0, 0.12)
	return low + n + sparkle


func _boss(t: float, _d: float) -> float:
	# caja de música desafinada + golpe de tambor grave
	var notes := [659.25, 622.0, 587.33, 554.0, 466.0]
	var s: float = 0.0
	for k in notes.size():
		var st: float = k * 0.22
		if t >= st:
			var f: float = notes[k] * (1.0 + 0.012 * sin(TAU * 5.0 * t))
			s += 0.3 * _bell(t - st, f, 0.4)
	s += 0.8 * sin(TAU * lerp(90.0, 40.0, min(t / 0.5, 1.0)) * t) * _env(t, 0.005, 0.25)
	return s


func _win(t: float, _d: float) -> float:
	var notes := [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5]
	var times := [0.0, 0.12, 0.24, 0.36, 0.6, 0.72]
	var s: float = 0.0
	for k in notes.size():
		if t >= times[k]:
			var tt: float = t - times[k]
			var f: float = notes[k]
			s += 0.18 * (_sq(f * tt) * 0.5 + sin(TAU * f * tt)) * _env(tt, 0.01, 0.3 if k == 5 else 0.12)
	return s


func _lose(t: float, _d: float) -> float:
	# la caja de música se va parando
	var notes := [783.99, 698.46, 622.25, 587.33, 523.25]
	var s: float = 0.0
	var st: float = 0.0
	for k in notes.size():
		if t >= st:
			s += 0.3 * _bell(t - st, notes[k] * (1.0 - 0.01 * k), 0.35)
		st += 0.2 + k * 0.09
	return s


func _march_len() -> float:
	return 60.0 / 128.0 * 16.0


func _march(t: float, _d: float) -> float:
	var beat: float = 60.0 / 128.0
	var b: int = int(t / beat)
	var tb: float = t - b * beat
	var s: float = 0.0
	# bombo en 1 y 3, caja en 2 y 4
	if b % 2 == 0:
		s += 0.5 * sin(TAU * lerp(110.0, 45.0, min(tb / 0.12, 1.0)) * tb) * exp(-tb * 14.0)
	else:
		s += 0.25 * randf_range(-1, 1) * exp(-tb * 25.0)
	# redoble corto en contratiempo
	var half: float = beat * 0.5
	var th: float = fmod(t, half)
	s += 0.06 * randf_range(-1, 1) * exp(-th * 60.0)
	# melodía de glockenspiel
	var mel := [784.0, 0.0, 659.25, 784.0, 880.0, 0.0, 784.0, 659.25, 698.46, 0.0, 587.33, 698.46, 784.0, 659.25, 523.25, 0.0]
	var f: float = mel[b % mel.size()]
	if f > 0.0:
		s += 0.22 * _bell(tb, f, 0.14)
	# bajo de ukelele
	var bass := [130.81, 130.81, 196.0, 196.0, 174.61, 174.61, 196.0, 196.0]
	var fb: float = bass[(b / 2) % bass.size()]
	s += 0.18 * sin(TAU * fb * tb) * exp(-tb * 5.0)
	return s * 0.9


func _tension(t: float, _d: float) -> float:
	# cuerdas graves desafinadas y latido
	var s: float = 0.0
	s += 0.18 * sin(TAU * 55.0 * t + 0.6 * sin(TAU * 0.5 * t))
	s += 0.12 * sin(TAU * 58.3 * t)
	s += 0.08 * sin(TAU * 82.4 * t * (1.0 + 0.004 * sin(TAU * 3.0 * t)))
	var beat: float = fmod(t, 1.0)
	s += 0.35 * sin(TAU * 50.0 * beat) * exp(-beat * 18.0)
	var b2: float = fmod(t + 0.75, 1.0)
	s += 0.25 * sin(TAU * 48.0 * b2) * exp(-b2 * 18.0)
	# nota de caja de música que aparece de vez en cuando
	var mb: float = fmod(t, 2.0)
	s += 0.1 * _bell(mb, 1244.5 * (1.0 + 0.02 * sin(TAU * 4.0 * t)), 0.5)
	return s
