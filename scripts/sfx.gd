class_name Sfx
extends Node
## Sonidos sintetizados en tiempo de carga (provisionales, sin archivos).
## Juguete para los soldados y recompensas; caja de música desafinada para la plaga.

const RATE := 22050
const PAD := 256

static var _cache: Dictionary = {}
var _streams: Dictionary = {}
## Un reproductor fijo por sonido (con varias voces): nunca se cambia el stream de un
## reproductor que está sonando, que es lo que hacía antes el carrusel de 12 reproductores.
var _players: Dictionary = {}
var _last_play: Dictionary = {}
var music: AudioStreamPlayer
var boss_music: AudioStreamPlayer
var tension: AudioStreamPlayer
var muted: bool = false
var _boss_on: bool = false
## Rugidos y chillidos ensordecedores (ronda 10): todo lo demás va por el bus "Juego", que se
## apaga y se ahoga (filtro de graves) mientras ruge el jefe; los rugidos y los gritos de
## dolor van directos al principal y se oyen por encima de todo.
const LOUD := ["rugido", "roar", "grito_muneca", "v_dolor", "v_grito", "titan_paso", "titan_golpe", "titan_rugido", "titan_caida", "titan_rugido_corto", "titan_rugido_muere"]
var _bus: int = -1
var _lp: AudioEffectLowPassFilter
var _duck_tw: Tween
## Canto de marcha (ronda 10): en los tramos tranquilos el sargento canta un verso y el
## pelotón lo repite (tools/audio/cadencia.py, letra propia). La marcha baja mientras suena.
## Ronda 11: versos cortos (unos 6 s) que se encadenan; antes eran cadencias de 25 s que se
## cortaban al primer peluche y en el móvil casi no se oían.
## Ronda 13: Pablo no quiere palabras ni las voces de Pico (solo hay voces de mujer): ahora es
## un tarareo de coro de hombres («na-ra-ra, ta-ta-ta», tools/audio/tarareo.py), 8 versos.
## Ronda 13 (final): en los tramos tranquilos se alternan las arengas del sargento con el
## «¡hurra!» del pelotón (canto_NN, Kokoro, tools/audio/voces_kokoro.py) y el cántico de soldados
## marchando que trajo Pablo (marcha_N). Al empezar cada misión suenan los tambores del principio
## de «March Through Shadows» (StockTune) y luego entra la marcha.
const MUSIC_DB := -11.0
const CHANT_DB := 1.0   # cánticos por encima de todo (ronda 12: antes no se oían)
var chant: AudioStreamPlayer
var _chants: Array = []
## Arengas gritadas de ElevenLabs (5 dic: voces Leónidas y Juanjo, tools/audio/elevenlabs_voces.py):
## con los sonidos nuevos sustituyen a las de Kokoro (canto_NN). En _chants van como «arenga» y
## se eligen al sonar, por turno, para que el interruptor de la pausa valga a mitad de partida.
var _arengas_kokoro: Array = []
var _arengas_eleven: Array = []
var _arenga_i: int = 0
var _chant_i: int = 0
var _chant_tw: Tween
var _chant_fading: bool = false
var _music_tw: Tween
## Cánticos grabados del pelotón que trajo Pablo: suenan al empezar la misión justo después de
## los tambores, entre misiones y en los tramos tranquilos. Van por turno barajado (no se repite
## ninguno hasta que han sonado todos) y el turno se guarda de una misión a otra. Las cadencias
## (cadencia_N.ogg) le gustan más: salen dos veces por turno; los coros (coro_N.ogg), una.
var _coros: Array = []
const CAD_WEIGHT := 2
static var _coro_order: Array = []
static var _coro_last: int = -1
var _coro_weights: Array = []
var camp: AudioStreamPlayer
var _camp_tw: Tween
## Frases habladas por situación (ronda 13, Kokoro: tools/audio/voces_kokoro.py): el sargento en
## el pelotón y la radio del cuartel para los avisos. Una sola voz a la vez.
const SAY_EVENTS := ["gigante", "rodando", "oso_grande", "avion", "picado", "globo", "jefe", "misil",
	"tanque", "super", "victoria", "derrota"]
const TALK_DB := 2.0
var talk: AudioStreamPlayer
var _says: Dictionary = {}
var _say_last: Dictionary = {}
## Frases que grabó Pablo (voces/pablo_<situación>_N.ogg, ElevenLabs): van delante de las de
## Kokoro y la primera vez que pasa la situación en cada misión suena una de ellas, para que
## pueda juzgarlas. Si no le convencen, basta con borrar el archivo.
var _says_own: Dictionary = {}
var _say_fresh: Dictionary = {}
var _talk_prio: int = 0
var intro: AudioStreamPlayer

## Música, remates y voces grabadas a fichero por tools/gen_audio.py (sustituyen a la
## síntesis en tiempo real cuando existen). Las voces son de un grupo de soldados.
const FILES := {
	"music": "marcha", "boss_music": "jefe", "tension": "tension",
	"win": "fanfarria", "lose": "derrota", "boss": "impacto",
	"v_hurra": "voz_hurra", "v_yeah": "voz_yeah", "v_grito": "voz_grito",
	"v_huh": "voz_huh", "v_dolor": "voz_dolor", "v_victoria": "voz_victoria",
	"v_oh": "voz_oh",
	# explosión y salida de la bazuca grabadas (Freedoom, BSD; ver assets/audio/LICENCIAS.md)
	"boom": "explosion", "rocket": "bazuca",
	"flank_cannon": "cannon_flank", # misma muestra que en A Tank Story (CC BY 4.0)
	# llegada de cada tanda: caja de música de la muñeca, gemido en masa de los peluches
	# y chillidos de los conejos
	"muneca": "muneca", "horda": "horda", "conejos": "conejos",
	# cascanueces (ronda 11): redoble, castañeteo de dientes de madera y gritos de terror
	"cascanueces": "cascanueces",
	# 6 dic: enemigos propios de cada rincón (scripts/locales.gd): enfermeras y doctores locos
	"enfermeras": "enfermeras", "doctores": "doctores",
	"arenosos": "arenosos", "obreros": "obreros", "exploradores": "exploradores", "banistas": "banistas",
	"ovejas": "ovejas", "gnomos": "gnomos", "astronautas": "astronautas", "camareras": "camareras",
	"bibliotecarias": "bibliotecarias", "acomodadores": "acomodadores", "oficinistas": "oficinistas",
	# castillo, barco pirata, volcán y Polo Norte (tools/gen_audio_tanda7.py)
	"esqueletos": "esqueletos", "fantasmas": "fantasmas", "piratas": "piratas", "loros": "loros",
	"crias": "crias", "duendes": "duendes",
	"esquiadores": "esquiadores", "mineros": "mineros", "buzos": "buzos",
	# ronda 12: la pista se rompe bajo el manotazo de un gigante
	"derrumbe": "derrumbe",
	# osos: coro de gruñidos al llegar, gruñidos sueltos al acercarse y rugido del oso grande
	"osos": "osos", "gr1": "grunido1", "gr2": "grunido2", "gr3": "grunido3", "rugido": "rugido",
	# ronda 13 (Pablo: rugido y grito de la muñeca muy altos y desagradables, gruñidos artificiales
	# que hacen vibrar los altavoces): los sintetizados aquí (diente de sierra a 48 Hz saturado,
	# onda casi cuadrada) se cambian por los de tools/gen_audio.py osos, sin graves bajo 120 Hz
	"growl": "grunido1", "growl2": "grunido2", "roar": "rugido_corto", "grito_muneca": "grito_muneca",
	# ronda 13 (tarde): Pablo trajo sonidos de ElevenLabs (tools/audio/elevenlabs.py): rugido del
	# oso, grito de la muñeca, gruñido de oso pequeño, dolor de los soldados y las cuatro tomas
	# del conejo jefe (jc1..jc4)
	"jc1": "jefe_conejo_1", "jc2": "jefe_conejo_2", "jc3": "jefe_conejo_3", "jc4": "jefe_conejo_4",
	# ronda 15: zarpazo lateral de los jefes y del oso grande, y láser de los ojos del conejo jefe
	# (tools/gen_audio.py ataques)
	"zarpazo": "zarpazo", "laser_carga": "laser_carga", "laser": "laser",
	# 7 dic: muñeco de ventrílocuo (tools/audio/ventrilocuo.py): risa de madera al entrar,
	# castañeteo de la dentellada y zumbido del ojo amarillo que enfoca
	"ventri_risa": "ventri_risa", "ventri_dentellada": "ventri_dentellada", "ventri_mirada": "ventri_mirada",
	# 9 dic: mono de platillos, pato descosido y cascanueces de cuerda (tools/audio/mono_pato_engranajes.py)
	"mono_chillido": "mono_chillido", "mono_platillazo": "mono_platillazo", "mono_disco": "mono_disco",
	"pato_graznido": "pato_graznido", "pato_patitos": "pato_patitos", "pato_aleteo": "pato_aleteo",
	"engr_cuerda": "engr_cuerda", "engr_ruedas": "engr_ruedas",
	# ronda 16: ficha rota que se arrastra hasta el pelotón y trueno de la tormenta del cielo
	"arrastre": "arrastre", "trueno": "trueno", "arranque": "arranque",
	# 6 dic: truenos nuevos (onda de choque): dos cercanos que se alternan y uno lejano
	"trueno_2": "trueno_2", "trueno_lejos": "trueno_lejos",
	# 6 dic: titán de las misiones múltiplos de 5 (tools/audio/titan.py, scripts/titan.gd)
	"titan_paso": "titan_paso", "titan_golpe": "titan_golpe", "titan_rugido": "titan_rugido",
	"titan_retumbo": "titan_retumbo", "titan_carga": "titan_carga", "titan_lanza": "titan_lanza",
	"titan_madera": "titan_madera", "titan_bloque": "titan_bloque", "titan_caida": "titan_caida",
	"titan_rugido_corto": "titan_rugido_corto", "titan_rugido_muere": "titan_rugido_muere",
}
const LOOPS := ["music", "boss_music", "tension"]
## Interruptor de la pausa (ronda 13): Pablo teme que los de ElevenLabs suenen demasiado
## realistas para un juego de dibujos animados. Con «anteriores» vuelven los sintetizados
## (assets/audio/antes/), el conejo jefe chilla como su manada y la radio solo usa Kokoro.
const OLD_FILES := {
	"rugido": "antes/rugido", "roar": "antes/rugido_corto", "grito_muneca": "antes/grito_muneca",
	"growl": "antes/grunido1", "growl2": "antes/grunido2", "gr1": "antes/grunido1",
	"gr2": "antes/grunido2", "gr3": "antes/grunido3", "osos": "antes/osos", "v_dolor": "antes/voz_dolor",
	# 6 dic: conejos rehechos con las tomas originales de Pablo (tools/audio/conejos.py)
	"conejos": "antes/conejos", "jc1": "antes/jefe_conejo_1", "jc2": "antes/jefe_conejo_2",
	"jc3": "antes/jefe_conejo_3", "jc4": "antes/jefe_conejo_4",
}
var eleven: bool = true
var _new_set: Dictionary = {}
var _old_set: Dictionary = {}


## Genera los sonidos sintetizados y carga los archivos en la caché, sin montar nada. La escena de arranque
## (scripts/arranque.gd, 7 dic) la llama en otro hilo mientras se ve el sello y la pantalla de carga, para que montar
## el juego no tenga que esperar este segundo largo.
static func prebuild() -> void:
	if not _cache.is_empty():
		return
	var tmp := Sfx.new()
	tmp._load_files()
	tmp._build_streams()
	_cache = tmp._streams
	tmp.free()


func _ready() -> void:
	if not _cache.is_empty():
		_streams = _cache
	else:
		_load_files()
		_build_streams()
		_cache = _streams
	_make_bus()
	for name in _streams:
		if name in LOOPS:
			continue
		var pl := AudioStreamPlayer.new()
		pl.stream = _streams[name]
		pl.bus = "Fuertes" if name in LOUD else "Efectos"
		pl.max_polyphony = 2 if String(name).begins_with("v_") else 4
		add_child(pl)
		_players[name] = pl
	for key in OLD_FILES:
		var old_path: String = "res://assets/audio/%s.ogg" % OLD_FILES[key]
		if _streams.has(key) and ResourceLoader.exists(old_path):
			_new_set[key] = _streams[key]
			_old_set[key] = load(old_path)
	music = AudioStreamPlayer.new()
	music.bus = "Musica"
	music.stream = _streams["music"]
	music.volume_db = MUSIC_DB
	add_child(music)
	boss_music = AudioStreamPlayer.new()
	boss_music.bus = "Musica"
	boss_music.stream = _streams.get("boss_music", _streams["music"])
	boss_music.volume_db = -10.0
	add_child(boss_music)
	tension = AudioStreamPlayer.new()
	tension.bus = "Musica"
	tension.stream = _streams["tension"]
	tension.volume_db = -80.0
	add_child(tension)
	chant = AudioStreamPlayer.new()
	chant.bus = "Efectos"
	add_child(chant)
	chant.finished.connect(func() -> void: _fade_music(MUSIC_DB, 1.2))
	# lo que suena en los tramos tranquilos, en orden: arenga del sargento, cántico del pelotón
	# (grabado o de marcha), arenga… «coro» es el siguiente cántico grabado del turno
	var arengas: Array = []
	var marchas: Array = []
	for k in range(1, 41):
		var path: String = "res://assets/audio/canto_%02d.ogg" % k
		if not ResourceLoader.exists(path):
			break
		_arengas_kokoro.append(load(path))
	for k in range(1, 41):
		var pe: String = "res://assets/audio/arenga_%02d.ogg" % k
		if not ResourceLoader.exists(pe):
			break
		_arengas_eleven.append(load(pe))
	for k in max(_arengas_kokoro.size(), _arengas_eleven.size()):
		arengas.append("arenga")
	for k in range(1, 10):
		var path2: String = "res://assets/audio/marcha_%d.ogg" % k
		if not ResourceLoader.exists(path2):
			break
		marchas.append(load(path2))
	var n_cad: int = 0
	for k in range(1, 20):
		var path5: String = "res://assets/audio/cadencia_%d.ogg" % k
		if not ResourceLoader.exists(path5):
			break
		_coros.append(load(path5))
		n_cad += 1
	for k in range(1, 20):
		var path4: String = "res://assets/audio/coro_%d.ogg" % k
		if not ResourceLoader.exists(path4):
			break
		_coros.append(load(path4))
	_n_cad = n_cad
	if ResourceLoader.exists("res://assets/audio/caidos.ogg"):
		caidos = load("res://assets/audio/caidos.ogg")
	_coro_weights.clear()
	for i in _coros.size():
		_coro_weights.append(CAD_WEIGHT if i < n_cad else 1)
	# tras cada arenga, un cántico grabado del turno; el de marcha de antes, de vez en cuando
	var group: Array = []
	for i in max(marchas.size(), 1):
		if not _coros.is_empty():
			group.append_array(["coro", "coro"])
		if i < marchas.size():
			group.append(marchas[i])
	for i in max(arengas.size(), group.size()):
		if not arengas.is_empty():
			_chants.append(arengas[i % arengas.size()])
		if not group.is_empty():
			_chants.append(group[i % group.size()])
	camp = AudioStreamPlayer.new()
	camp.bus = "Fuertes"
	camp.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(camp)
	camp.finished.connect(func() -> void:
		if _hq_on:
			get_tree().create_timer(1.3, true, false, true).timeout.connect(_hq_next))
	talk = AudioStreamPlayer.new()
	talk.bus = "Efectos"
	add_child(talk)
	talk.finished.connect(func() -> void:
		_talk_prio = 0
		if not chant_playing():
			_fade_music(MUSIC_DB, 0.8))
	for ev in SAY_EVENTS:
		var lines: Array = []
		for k in range(1, 10):
			var own: String = "res://assets/audio/voces/pablo_%s_%d.ogg" % [ev, k]
			if not ResourceLoader.exists(own):
				break
			lines.append(load(own))
		if not lines.is_empty():
			_says_own[ev] = lines.size()
		for k in range(1, 10):
			var path3: String = "res://assets/audio/voces/%s_%d.ogg" % [ev, k]
			if not ResourceLoader.exists(path3):
				break
			lines.append(load(path3))
		if not lines.is_empty():
			_says[ev] = lines
	intro = AudioStreamPlayer.new()
	intro.bus = "Musica"
	if ResourceLoader.exists("res://assets/audio/intro_tambores.ogg"):
		intro.stream = load("res://assets/audio/intro_tambores.ogg")
	intro.volume_db = 0.0
	add_child(intro)


func _load_files() -> void:
	for file in ResourceLoader.list_directory("res://assets/audio/juguetes"):
		if file.ends_with(".wav"):
			_streams["toy_" + file.get_basename()] = load("res://assets/audio/juguetes/" + file)
	for key in FILES:
		var path: String = "res://assets/audio/%s.ogg" % FILES[key]
		if not ResourceLoader.exists(path):
			continue
		var st: AudioStream = load(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = key in LOOPS
		_streams[key] = st


func _make_bus() -> void:
	_bus = AudioServer.get_bus_index("Juego")
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, "Juego")
		AudioServer.set_bus_send(_bus, "Master")
		_lp = AudioEffectLowPassFilter.new()
		_lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(_bus, _lp)
	else:
		_lp = AudioServer.get_bus_effect(_bus, 0) as AudioEffectLowPassFilter
	# ronda 15 (Pablo: volumen de música y de sonido por separado en las opciones): la música y los
	# efectos van a su propio bus. Los dos pasan por «Juego» (el rugido los ahoga a la vez); los
	# muy fuertes (rugidos, gritos, cánticos entre misiones) van por «Fuertes», directo al Master.
	for pair in [["Musica", "Juego"], ["Efectos", "Juego"], ["Fuertes", "Master"]]:
		if AudioServer.get_bus_index(pair[0]) < 0:
			AudioServer.add_bus()
			var bi: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bi, pair[0])
			AudioServer.set_bus_send(bi, pair[1])


## Volumen de la música y de los efectos y voces (0..1), de las opciones.
func set_volumes(music_v: float, fx_v: float) -> void:
	for pair in [["Musica", music_v], ["Efectos", fx_v], ["Fuertes", fx_v]]:
		var bi: int = AudioServer.get_bus_index(pair[0])
		if bi < 0:
			continue
		var v: float = clamp(float(pair[1]), 0.0, 1.0)
		AudioServer.set_bus_mute(bi, v <= 0.001)
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(v, 0.001)))


## Rugido ensordecedor: el resto del juego baja y se ahoga durante `hold` segundos.
## Ronda 16: ya no se usa (a Pablo no le gustó que bajara todo con el rugido y el grito).
func duck(hold: float = 1.4, depth_db: float = -22.0) -> void:
	if _bus < 0:
		return
	if _duck_tw:
		_duck_tw.kill()
	_duck_tw = create_tween()
	_duck_tw.set_parallel(true)
	_duck_tw.tween_method(_set_duck, _duck_k, 1.0, 0.08)
	_duck_tw.chain().tween_interval(hold)
	_duck_tw.chain().tween_method(_set_duck, 1.0, 0.0, 0.9)
	_duck_db = depth_db


var _duck_k: float = 0.0
var _duck_db: float = -22.0


func _set_duck(k: float) -> void:
	_duck_k = k
	AudioServer.set_bus_volume_db(_bus, _duck_db * k)
	if _lp:
		_lp.cutoff_hz = lerp(20000.0, 700.0, k)


## Grito del pelotón (si hay voces): con hueco mínimo para que no se pisen.
func voice(name: String, vol_db: float = -2.0, min_gap: float = 1.2) -> void:
	play("v_" + name, vol_db, randf_range(0.96, 1.04), min_gap)


func _build_streams() -> void:
	_streams["pew"] = _make(0.07, _pew)
	_streams["fump"] = _make(0.14, _fump)
	_streams["pop"] = _make(0.16, _pop)
	_streams["gate_good"] = _make(0.42, _gate_good)
	_streams["gate_bad"] = _make(0.45, _gate_bad)
	_streams["clac"] = _make(0.05, _clac)
	if not _streams.has("boom"):
		_streams["boom"] = _make(0.6, _boom)
	if not _streams.has("boss"):
		_streams["boss"] = _make(1.6, _boss)
	if not _streams.has("win"):
		_streams["win"] = _make(1.3, _win)
	if not _streams.has("lose"):
		_streams["lose"] = _make(1.8, _lose)
	_streams["click"] = _make(0.05, _click)
	if not _streams.has("growl"):
		_streams["growl"] = _buf_to_wav(_growl_buf(0.9, 78.0, 1.0))
	if not _streams.has("growl2"):
		_streams["growl2"] = _buf_to_wav(_growl_buf(0.6, 95.0, 0.8))
	if not _streams.has("roar"):
		_streams["roar"] = _buf_to_wav(_growl_buf(1.6, 48.0, 1.6))
	_streams["rip"] = _buf_to_wav(_rip_buf(0.32))
	_streams["whisper"] = _buf_to_wav(_whisper_buf(1.1))
	if not _streams.has("rocket"):
		_streams["rocket"] = _make(0.35, _rocket)
	_streams["flame"] = _make(0.3, _flame)
	_streams["agua"] = _make(0.32, _water)
	_streams["bola"] = _make(1.3, _bowl_roll)
	_pins_t = []
	var pr := RandomNumberGenerator.new()
	pr.seed = 77
	for k in 14:
		_pins_t.append([0.02 + pow(pr.randf(), 1.6) * 0.75, pr.randf_range(620.0, 1500.0), pr.randf_range(0.5, 1.0)])
	_streams["pleno"] = _make(1.0, _pins)
	_streams["fw_pop"] = _make(0.8, _fw_pop)
	_streams["mortero"] = _make(0.55, _mortar)
	_streams["chof"] = _make(0.28, _splash)
	if not _streams.has("grito_muneca"):
		_streams["grito_muneca"] = _make(1.7, _scream)
	_streams["pickup"] = _make(0.6, _pickup)
	_streams["squelch"] = _make(0.18, _squelch)
	_streams["thud"] = _make(0.3, _thud)
	_streams["avion"] = _make(2.6, _plane)
	_streams["silbido"] = _make(0.7, _whistle)
	# 5 dic: los especiales que acompañan al pelotón
	_streams["motor"] = _make(1.3, _motor)
	_streams["helice"] = _make(1.0, _rotor)
	_streams["guau"] = _make(0.42, _bark)
	_streams["mordisco"] = _make(0.16, _chomp)
	_streams["dron"] = _make(1.0, _drone_buzz)
	_streams["sirena"] = _make(1.6, _siren)
	_streams["cura"] = _make(0.55, _heal)
	if not _streams.has("music"):
		_streams["music"] = _make_loop(_march_len(), _march)
	if not _streams.has("tension"):
		_streams["tension"] = _make_loop(4.0, _tension)


## Sonidos nuevos (ElevenLabs, retocados en plan dibujos) o los anteriores (sintetizados).
func set_eleven(on: bool) -> void:
	eleven = on
	var src: Dictionary = _new_set if on else _old_set
	for key in src:
		var pl: AudioStreamPlayer = _players.get(key)
		if pl:
			pl.stop()
			pl.stream = src[key]


func has(name: String) -> bool:
	return _streams.has(name)


func play(name: String, vol_db: float = 0.0, pitch: float = 1.0, min_gap: float = 0.0) -> void:
	if muted or not _streams.has(name):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last_play.get(name, -10.0)) < min_gap:
		return
	_last_play[name] = now
	var pl: AudioStreamPlayer = _players.get(name)
	if pl == null:
		return
	pl.volume_db = vol_db
	pl.pitch_scale = pitch
	pl.play()


## Sonidos de la interfaz que deben oírse con el juego en pausa.
func keep_when_paused(names: Array) -> void:
	for n in names:
		if _players.has(n):
			var pl: AudioStreamPlayer = _players[n]
			pl.process_mode = Node.PROCESS_MODE_ALWAYS


func start_music() -> void:
	_say_fresh.clear()
	_boss_on = false
	boss_music.stop()
	if not muted and not music.playing:
		music.play()
		tension.play()
		_camp_stop()
		# ronda 13: la misión empieza con los tambores solos, sigue con un cántico del pelotón
		# y luego entra la marcha (si el cántico no está, la marcha entra al acabar los tambores)
		if intro.stream:
			intro.play()
			if _music_tw:
				_music_tw.kill()
			music.volume_db = -40.0
			_music_tw = create_tween()
			_music_tw.tween_interval(maxf(intro.stream.get_length() - 0.4, 0.0))
			_music_tw.tween_callback(_after_intro)


func _after_intro() -> void:
	if muted or _boss_on or _coros.is_empty() or chant.playing:
		_fade_music(MUSIC_DB, 1.2)
		return
	_chant_play(next_coro())


## El siguiente cántico grabado del turno barajado
func next_coro() -> AudioStream:
	if _coros.is_empty():
		return null
	if _coro_order.is_empty():
		for i in _coros.size():
			for w in int(_coro_weights[i]) if i < _coro_weights.size() else 1:
				_coro_order.append(i)
		# barajado sin el mismo dos veces seguidas (ni con el último del turno anterior)
		for attempt in 20:
			_coro_order.shuffle()
			var ok: bool = _coros.size() < 2 or int(_coro_order[0]) != _coro_last
			for j in range(1, _coro_order.size()):
				if _coro_order[j] == _coro_order[j - 1]:
					ok = false
					break
			if ok:
				break
	_coro_last = int(_coro_order.pop_front()) % _coros.size()
	return _coros[_coro_last]


## Entre misiones (pantalla del resultado y menú): un cántico entero que no corta nada del juego.
## 6 dic, Pablo: «cuando se pierde se siguen cantando las cadencias; es mejor una música de
## soldados caídos, y cadencias militares si se ha ganado». Al ganar suena una de sus cadencias
## (cadencia_N, sin coros); al perder, caidos.ogg (redoble apagado y toque de silencio,
## tools/audio/caidos.py) y ningún cántico.
var _n_cad: int = 0
var _cad_last: int = -1
var caidos: AudioStream = null


func coro_between(won: bool = true) -> void:
	if muted or camp.playing:
		return
	var st: AudioStream = null
	var vol: float = CHANT_DB - 2.0
	if not won:
		st = caidos
		vol = CHANT_DB - 3.0
	elif _n_cad > 0:
		var k: int = randi() % _n_cad
		if _n_cad > 1 and k == _cad_last:
			k = (k + 1) % _n_cad
		_cad_last = k
		st = _coros[k]
	elif not _coros.is_empty():
		st = next_coro()
	if st == null:
		return
	if _camp_tw:
		_camp_tw.kill()
	camp.stream = st
	camp.volume_db = vol
	camp.play()


## Cuartel (5 dic, Pablo: «añadimos los cantos de marcha que ya tenemos»): mientras se ve el
## cuartel, con la columna marchando por el patio, suenan seguidos los cánticos grabados del
## pelotón (cadencias y coros, con el mismo turno barajado) y una pausa corta entre uno y otro.
## Al salir del cuartel se apagan. Si ya sonaba el de entre misiones, se deja acabar.
var _hq_on: bool = false


func cuartel_chants(on: bool) -> void:
	_hq_on = on
	if not on:
		_camp_stop()
		return
	if camp and not camp.playing:
		get_tree().create_timer(0.5, true, false, true).timeout.connect(_hq_next)


func _hq_next() -> void:
	if not _hq_on or muted or _coros.is_empty() or camp.playing:
		return
	if _camp_tw:
		_camp_tw.kill()
	camp.stream = next_coro()
	camp.volume_db = CHANT_DB - 2.0
	camp.play()


func _camp_stop() -> void:
	if camp == null or not camp.playing:
		return
	if _camp_tw:
		_camp_tw.kill()
	_camp_tw = create_tween()
	_camp_tw.tween_property(camp, "volume_db", -40.0, 0.6)
	_camp_tw.tween_callback(camp.stop)


func intro_playing() -> bool:
	return intro != null and intro.playing


## Dice una frase de la situación (variante al azar, sin repetir la última). Una sola voz a la
## vez: si ya habla alguien, solo la pisa un aviso más importante. El canto se calla.
func say(ev: String, prio: int = 1, vol_db: float = 0.0) -> bool:
	if muted or not _says.has(ev):
		return false
	if talk.playing and prio <= _talk_prio:
		return false
	if chant_playing():
		chant_stop()
	var lines: Array = _says[ev]
	var i: int = randi() % lines.size()
	if lines.size() > 1 and i == int(_say_last.get(ev, -1)):
		i = (i + 1) % lines.size()
	var own: int = int(_says_own.get(ev, 0))
	if own > 0 and not eleven and lines.size() > own:
		# sonidos anteriores: solo las frases de Kokoro
		i = own + randi() % (lines.size() - own)
		if lines.size() - own > 1 and i == int(_say_last.get(ev, -1)):
			i = own + (i - own + 1) % (lines.size() - own)
	elif own > 0 and ((eleven and own > 1) or not _say_fresh.has(ev)):
		# 5 dic: con varias voces de ElevenLabs (Leónidas y Juanjo, como si hablasen soldados
		# distintos) solo suenan esas; Kokoro queda para «anteriores» y para lo que no tiene
		i = randi() % own
		if own > 1 and i == int(_say_last.get(ev, -1)):
			i = (i + 1) % own
	_say_fresh[ev] = true
	_say_last[ev] = i
	talk.stream = lines[i]
	talk.volume_db = TALK_DB + vol_db
	talk.play()
	_talk_prio = prio
	if not intro_playing():
		_fade_music(MUSIC_DB - 7.0, 0.25)
	return true


func talk_playing() -> bool:
	return talk != null and talk.playing


## Llega el jefe: cambia la marcha por la música de la pelea.
func start_boss_music() -> void:
	if muted or _boss_on:
		return
	_boss_on = true
	music.stop()
	boss_music.play()


func stop_music() -> void:
	_boss_on = false
	music.stop()
	boss_music.stop()
	if intro:
		intro.stop()
	tension.stop()
	if chant and chant.playing:
		chant.stop()
		music.volume_db = MUSIC_DB


## Empieza el siguiente verso del canto (en orden). Devuelve false si no hay o ya suena.
func chant_start() -> bool:
	if muted or _chants.is_empty() or chant.playing or _boss_on or talk_playing() or intro_playing():
		return false
	var st = _chants[_chant_i % _chants.size()]
	_chant_i += 1
	if st is String and st == "arenga":
		st = _next_arenga()
		if st == null:
			return false
	_chant_play(next_coro() if st is String else st)
	return true


## Siguiente arenga del sargento: las gritadas de ElevenLabs si están puestos los sonidos nuevos.
func _next_arenga() -> AudioStream:
	var src: Array = _arengas_eleven if eleven and not _arengas_eleven.is_empty() else _arengas_kokoro
	if src.is_empty():
		src = _arengas_eleven
	if src.is_empty():
		return null
	_arenga_i += 1
	return src[(_arenga_i - 1) % src.size()]


func _chant_play(st: AudioStream) -> void:
	if _chant_tw:
		_chant_tw.kill()
	_chant_fading = false
	chant.stream = st
	chant.volume_db = CHANT_DB
	chant.play()
	_fade_music(-24.0, 0.5)


## Horda acercándose (0 = lejos, 1 = casi encima): el verso sigue, pero más bajo
func chant_duck(k: float) -> void:
	if chant_playing():
		chant.volume_db = CHANT_DB - 9.0 * k


## Llegan enemigos: el canto se corta con un fundido y vuelve la marcha
func chant_stop() -> void:
	if not chant.playing or _chant_fading:
		return
	_chant_fading = true
	if _chant_tw:
		_chant_tw.kill()
	_chant_tw = create_tween()
	_chant_tw.tween_property(chant, "volume_db", -40.0, 0.5)
	_chant_tw.tween_callback(func() -> void:
		chant.stop()
		_chant_fading = false)
	_fade_music(MUSIC_DB, 0.8)


func chant_playing() -> bool:
	return chant != null and chant.playing and not _chant_fading


func _fade_music(db: float, secs: float) -> void:
	if _music_tw:
		_music_tw.kill()
	_music_tw = create_tween()
	_music_tw.tween_property(music, "volume_db", db, secs)


## 0 = sin zombis cerca, 1 = plaga encima
func set_tension(t: float) -> void:
	tension.volume_db = lerp(-40.0, -9.0, clamp(t, 0.0, 1.0)) if t > 0.02 else -80.0


# ---------- síntesis ----------

func _make(dur: float, gen: Callable, pad: bool = true) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var data := PackedByteArray()
	# cola de silencio para que el remuestreo nunca lea fuera del sonido
	data.resize((n + (PAD if pad else 0)) * 2)
	data.fill(0)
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


## Bucle con cola: Godot 4.7 lee más allá de loop_end al dar la vuelta (issue
## godotengine/godot#124849) y en Android eso cierra el juego en el hilo de audio.
## Se añade detrás una copia del principio del bucle (la vuelta suena igual) y
## loop_end se queda en la longitud real.
func _make_loop(dur: float, gen: Callable) -> AudioStreamWAV:
	var n: int = int(dur * RATE)
	var w := _make(dur, gen, true)
	var data: PackedByteArray = w.data
	for i in PAD:
		data.encode_s16((n + i) * 2, data.decode_s16(i * 2))
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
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


# ---------- sonidos de la plaga (con filtros de formantes) ----------

func _buf_to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize((buf.size() + PAD) * 2)
	data.fill(0)
	for i in buf.size():
		data.encode_s16(i * 2, int(clamp(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Filtro paso banda (biquad RBJ) sobre un búfer
static func _bandpass(x: PackedFloat32Array, f0: float, q: float) -> PackedFloat32Array:
	var w0: float = TAU * f0 / RATE
	var alpha: float = sin(w0) / (2.0 * q)
	var b0: float = alpha
	var a0: float = 1.0 + alpha
	var a1: float = -2.0 * cos(w0)
	var a2: float = 1.0 - alpha
	var y := PackedFloat32Array()
	y.resize(x.size())
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i in x.size():
		var xi: float = x[i]
		var yi: float = (b0 * xi - b0 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = yi
		y[i] = yi
	return y


## Gruñido ahogado por el relleno: voz áspera (diente de sierra con temblor) por formantes graves
func _growl_buf(dur: float, f0: float, rough: float) -> PackedFloat32Array:
	var n: int = int(dur * RATE)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph: float = 0.0
	for i in n:
		var t: float = float(i) / RATE
		var f: float = f0 * (1.0 + 0.18 * sin(TAU * 2.3 * t) + 0.06 * randf_range(-1, 1)) * lerp(1.15, 0.8, t / dur)
		ph += f / RATE
		var saw: float = 2.0 * (ph - floor(ph + 0.5))
		var rasp: float = 0.6 + 0.4 * sin(TAU * 27.0 * t) * rough
		src[i] = (saw * 0.8 + randf_range(-1, 1) * 0.35 * rough) * rasp
	var f1 := _bandpass(src, 420.0, 3.0)
	var f2 := _bandpass(src, 950.0, 5.0)
	var f3 := _bandpass(src, 180.0, 1.5)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t: float = float(i) / RATE
		var env: float = min(t / 0.08, 1.0) * min((dur - t) / 0.25, 1.0)
		var v: float = (f1[i] * 1.4 + f2[i] * 0.8 + f3[i] * 1.2) * env * 2.2
		out[i] = tanh(v * 1.6) * 0.75
	return out


## Costura que se rasga: chasquidos de hilo cada vez más seguidos
func _rip_buf(dur: float) -> PackedFloat32Array:
	var n: int = int(dur * RATE)
	var x := PackedFloat32Array()
	x.resize(n)
	var next_click: int = 0
	for i in n:
		var t: float = float(i) / RATE
		if i >= next_click:
			next_click = i + int(RATE * randf_range(0.004, 0.02) * (1.0 - t / dur * 0.7))
			for k in 40:
				if i + k < n:
					x[i + k] += randf_range(-1, 1) * exp(-k / 8.0)
		x[i] += randf_range(-1, 1) * 0.15 * (1.0 - t / dur)
	var y := _bandpass(x, 2600.0, 0.8)
	for i in n:
		y[i] = y[i] * 1.8
	return y


## Susurro grave de contagio
func _whisper_buf(dur: float) -> PackedFloat32Array:
	var n: int = int(dur * RATE)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = randf_range(-1, 1)
	var a := _bandpass(x, 1800.0, 6.0)
	var b := _bandpass(x, 3200.0, 8.0)
	for i in n:
		var t: float = float(i) / RATE
		var env: float = sin(PI * t / dur) * (0.6 + 0.4 * sin(TAU * 3.0 * t))
		a[i] = (a[i] + b[i] * 0.7) * env * 2.5 + 0.12 * _bell(fmod(t, dur), 1244.5, 0.6)
	return a


func _rocket(t: float, d: float) -> float:
	var pop: float = 0.7 * randf_range(-1, 1) * exp(-t * 60.0)
	var whistle: float = 0.18 * sin(TAU * lerp(1800.0, 900.0, t / d) * t) * min(t / 0.03, 1.0) * (1.0 - t / d)
	return pop + whistle + 0.15 * randf_range(-1, 1) * (1.0 - t / d)


## Chillido terrible de la muñeca: voz aguda que se quiebra, con vibrato rápido, armónicos
## rotos por saturación y un soplido de garganta por debajo
func _scream(t: float, d: float) -> float:
	var u: float = t / d
	var f0: float = lerp(780.0, 1180.0, sin(u * PI * 0.8)) * (1.0 + 0.035 * sin(TAU * 9.5 * t)) * (1.0 + 0.02 * sin(TAU * 31.0 * t))
	var ph: float = TAU * f0 * t
	var v: float = sin(ph) + 0.55 * sin(2.0 * ph + 0.4) + 0.35 * sin(3.0 * ph + 1.1) + 0.2 * sin(5.0 * ph)
	v += 0.25 * randf_range(-1, 1) * (0.6 + 0.4 * sin(TAU * 4.0 * t))
	var env: float = min(t / 0.05, 1.0) * pow(1.0 - u, 0.6)
	return tanh(v * 2.2) * 0.75 * env


var _fl_lp: float = 0.0


## Rugido del lanzallamas: ruido grave filtrado con un chasquido al principio
func _flame(t: float, d: float) -> float:
	_fl_lp = lerp(_fl_lp, randf_range(-1, 1), 0.18)
	var env: float = min(t / 0.04, 1.0) * (1.0 - t / d)
	return 0.9 * _fl_lp * env + 0.08 * randf_range(-1, 1) * env


## Chorro de la pistola de agua: siseo de agua a presión (ruido sin graves) con borboteo, y un
## rumor grave por debajo. Se encadena cada 0,12 s como la llama.
var _wa_lp: float = 0.0
var _wa_lp2: float = 0.0
func _water(t: float, d: float) -> float:
	var n: float = randf_range(-1, 1)
	_wa_lp = lerp(_wa_lp, n, 0.45)
	_wa_lp2 = lerp(_wa_lp2, n, 0.05)
	var gurgle: float = 0.7 + 0.3 * sin(TAU * 19.0 * t + 2.0 * sin(TAU * 6.0 * t))
	var env: float = min(t / 0.03, 1.0) * (1.0 - t / d)
	return (0.6 * (n - _wa_lp) * gurgle + 0.7 * _wa_lp2) * env


## Bola de bolos rodando: rumor grave que late con cada vuelta
var _bo_lp: float = 0.0
func _bowl_roll(t: float, d: float) -> float:
	_bo_lp = lerp(_bo_lp, randf_range(-1, 1), 0.04)
	var beat: float = 0.65 + 0.35 * sin(TAU * 6.5 * t)
	var env: float = min(t / 0.08, 1.0) * min((d - t) / 0.3, 1.0)
	return (1.6 * _bo_lp * beat + 0.3 * sin(TAU * 52.0 * t) * beat) * env


## Pleno: los bolos de madera chocando y cayendo (golpes cortos de madera en desorden)
var _pins_t: Array = []
func _pins(t: float, _d: float) -> float:
	var s: float = 0.0
	for c in _pins_t:
		var dt: float = t - float(c[0])
		if dt < 0.0 or dt > 0.12:
			continue
		var e: float = exp(-dt * 45.0) * float(c[2])
		s += 0.32 * e * (sin(TAU * float(c[1]) * dt) + 0.5 * sin(TAU * float(c[1]) * 2.7 * dt)) + 0.25 * e * randf_range(-1, 1)
	return s


## Fuegos artificiales: el estallido y el chisporroteo que le sigue
func _fw_pop(t: float, d: float) -> float:
	var pop: float = 0.85 * randf_range(-1, 1) * exp(-t * 28.0) + 0.4 * sin(TAU * 70.0 * t) * exp(-t * 18.0)
	var crackle: float = 0.0
	if t > 0.08 and randf() < 0.012 * (1.0 - t / d):
		crackle = randf_range(0.4, 0.9) * (1.0 if randf() < 0.5 else -1.0)
	return pop + crackle


## Mortero: «tonc» hueco del tubo al salir la bomba (tono que cae de 165 a 55 Hz), un golpe
## metálico corto y el soplido de los gases
var _mo_lp: float = 0.0
func _mortar(t: float, _d: float) -> float:
	var ph: float = TAU * (55.0 * t + 110.0 * (1.0 - exp(-t * 12.0)) / 12.0)
	var s: float = 0.95 * sin(ph) * exp(-t * 8.0) * min(t / 0.004, 1.0)
	s += 0.3 * sin(TAU * 430.0 * t) * exp(-t * 32.0)
	_mo_lp = lerp(_mo_lp, randf_range(-1, 1), 0.12)
	s += 0.9 * _mo_lp * exp(-t * 12.0)
	return s


## Salpicón del agua al dar en un peluche: chapoteo de ruido y un «bloop» de gota
var _sp_lp: float = 0.0
func _splash(t: float, _d: float) -> float:
	_sp_lp = lerp(_sp_lp, randf_range(-1, 1), 0.3)
	var s: float = 0.75 * _sp_lp * exp(-t * 16.0)
	var f: float = 320.0 + 900.0 * min(t / 0.06, 1.0)
	s += 0.35 * sin(TAU * f * t) * _env(t, 0.004, 0.05)
	s += 0.2 * sin(TAU * (500.0 + 1300.0 * min((t - 0.09) / 0.05, 1.0)) * t) * (_env(t - 0.09, 0.004, 0.04) if t > 0.09 else 0.0)
	return s


func _pickup(t: float, _d: float) -> float:
	var notes := [783.99, 987.77, 1174.66, 1567.98]
	var s: float = 0.0
	for k in notes.size():
		var st: float = k * 0.05
		if t >= st:
			s += 0.25 * _bell(t - st, notes[k], 0.25)
	return s


func _squelch(t: float, d: float) -> float:
	var f: float = lerp(260.0, 90.0, t / d)
	return 0.5 * sin(TAU * f * t + 3.0 * sin(TAU * 31.0 * t)) * _env(t, 0.01, 0.06)


func _thud(t: float, _d: float) -> float:
	return 0.8 * sin(TAU * lerp(90.0, 40.0, min(t / 0.2, 1.0)) * t) * _env(t, 0.003, 0.09) + 0.3 * randf_range(-1, 1) * exp(-t * 50.0)


## Avioneta de juguete: motor de hélice que zumba (diente de sierra con el batir de las
## palas) y se acerca y se aleja (sube y baja el tono y el volumen)
func _plane(t: float, d: float) -> float:
	var u: float = t / d
	var f: float = lerp(150.0, 105.0, smoothstep(0.35, 0.65, u))
	var saw: float = 2.0 * fmod(t * f, 1.0) - 1.0
	var blades: float = 0.55 + 0.45 * sin(TAU * 31.0 * t)
	var env: float = sin(PI * u) * min(t / 0.1, 1.0)
	return (0.5 * saw * blades + 0.12 * randf_range(-1, 1)) * env * 0.8


## Jeep de juguete: motor de dos tiempos que petardea (diente de sierra grave a golpes, con la
## fase acumulada para que el tono pueda subir sin chasquidos) y acelera
var _mt_ph: float = 0.0
var _mt_lp: float = 0.0
func _motor(t: float, d: float) -> float:
	if t == 0.0:
		_mt_ph = 0.0
	var u: float = t / d
	var f: float = lerp(46.0, 86.0, smoothstep(0.0, 0.6, u))
	_mt_ph += f / RATE
	var saw: float = 2.0 * fmod(_mt_ph, 1.0) - 1.0
	var putt: float = 0.45 + 0.55 * absf(sin(PI * _mt_ph * 0.5))
	_mt_lp = lerp(_mt_lp, randf_range(-1, 1), 0.1)
	var env: float = min(t / 0.04, 1.0) * min((d - t) / 0.3, 1.0)
	return (0.6 * saw * putt + 0.4 * _mt_lp * putt) * env


## Helicóptero: el «chop-chop» de las palas (golpes de ruido grave 11 veces por segundo) sobre
## el zumbido de la turbina
var _he_lp: float = 0.0
func _rotor(t: float, d: float) -> float:
	var ph: float = fmod(t * 11.0, 1.0)
	var thump: float = exp(-ph * 9.0)
	_he_lp = lerp(_he_lp, randf_range(-1, 1), 0.16)
	var env: float = min(t / 0.04, 1.0) * min((d - t) / 0.06, 1.0)
	return (1.1 * _he_lp * thump + 0.4 * sin(TAU * 52.0 * t) * thump + 0.08 * sin(TAU * 310.0 * t)) * env


## Ladrido de perro de juguete: dos «guau» (sube y baja el tono, con armónicos y algo de ronquera)
func _bark(t: float, _d: float) -> float:
	var s: float = 0.0
	for st in [0.0, 0.21]:
		var tt: float = t - st
		if tt < 0.0 or tt > 0.17:
			continue
		var f: float = (330.0 + 330.0 * sin(PI * clamp(tt / 0.15, 0.0, 1.0))) * (1.0 if st == 0.0 else 0.9)
		var e: float = min(tt / 0.008, 1.0) * exp(-tt * 13.0)
		s += e * (0.5 * sin(TAU * f * tt) + 0.3 * sin(TAU * f * 2.0 * tt) + 0.18 * sin(TAU * f * 3.0 * tt) + 0.2 * randf_range(-1, 1))
	return s


## Mordisco: chasquido de dientes, golpe sordo y otro chasquido
func _chomp(t: float, _d: float) -> float:
	var s: float = 0.7 * randf_range(-1, 1) * exp(-t * 90.0)
	s += 0.6 * sin(TAU * lerp(180.0, 70.0, min(t / 0.1, 1.0)) * t) * exp(-t * 25.0)
	if t > 0.05:
		s += 0.5 * randf_range(-1, 1) * exp(-(t - 0.05) * 110.0)
	return s


## Dron: zumbido agudo de cuatro motores un poco desafinados entre sí
func _drone_buzz(t: float, d: float) -> float:
	var u: float = t / d
	var f: float = lerp(190.0, 235.0, smoothstep(0.0, 0.4, u))
	var s: float = 0.0
	for k in 3:
		s += (2.0 * fmod(t * f * (1.0 + k * 0.013), 1.0) - 1.0) * 0.22
	var env: float = min(t / 0.12, 1.0) * min((d - t) / 0.15, 1.0)
	return s * (0.8 + 0.2 * sin(TAU * 7.0 * t)) * env


## Sirena de ambulancia de juguete: dos tonos que se alternan (fase acumulada, sin chasquidos)
var _si_ph: float = 0.0
func _siren(t: float, d: float) -> float:
	if t == 0.0:
		_si_ph = 0.0
	var f: float = 880.0 if fmod(t, 0.8) < 0.4 else 660.0
	_si_ph += f / RATE
	var s: float = sin(TAU * _si_ph) + 0.3 * sin(TAU * _si_ph * 2.0) + 0.12 * sin(TAU * _si_ph * 3.0)
	var env: float = min(t / 0.05, 1.0) * min((d - t) / 0.2, 1.0)
	return 0.33 * s * env


## Cura del médico: arpegio de campanitas hacia arriba
func _heal(t: float, _d: float) -> float:
	var notes := [1046.5, 1318.5, 1568.0, 2093.0]
	var s: float = 0.0
	for k in notes.size():
		var st: float = k * 0.06
		if t >= st:
			s += 0.18 * _bell(t - st, notes[k], 0.3)
	return s + 0.06 * sin(TAU * 2637.0 * t) * _env(t, 0.05, 0.2)


## Silbido de algo que cae del cielo (agudo a grave)
func _whistle(t: float, d: float) -> float:
	var u: float = t / d
	var f: float = lerp(1500.0, 620.0, u)
	return 0.35 * sin(TAU * f * t) * min(t / 0.05, 1.0) * (1.0 - u * 0.5)
