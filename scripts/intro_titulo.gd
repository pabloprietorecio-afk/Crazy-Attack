class_name IntroTitulo
extends Control
## Intro del título «TOY WAR Z» (Pablo, 6 dic): como la de A Tank Story, cada palabra sale con un cañonazo, pero en
## dibujos animados y saliendo de un túnel de anillos de colores (recuerdo de los títulos de los dibujos clásicos,
## sin copiar: colores, cañón y letras propios). En el centro de los anillos está la boca de un cañón de juguete visto
## de frente: dispara «TOY», luego «WAR» y, tras cargar, la Z de tela cosida del icono con un cañonazo grande que
## suelta relleno y manchas. Las tres piezas acaban donde están en el logo del menú (tools/gen_logo.py) y un iris se
## abre desde el centro para dejar ver el menú. Va después del sello de OsoStudio (main.gd, _show_title_intro).
## Todo por código: anillos con shader, cañón y efectos con _draw, palabras de tools/gen_intro_titulo.py.
## Sonido tenebroso para contrastar con el colorido (Pablo, 6 dic): una musiquita de miedo (intro_musica, empieza
## con play()) y una nota fuerte con cada palabra (intro_golpe_1, intro_golpe_2, intro_golpe_z), más el «¡hurra!».
## Ahora son provisionales (tools/gen_intro_titulo.py); los de ElevenLabs los pone tools/audio/intro_eleven.py con
## los mismos nombres. También vale UNA pista de ElevenLabs con los tres golpes dentro (intro_eleven.ogg): entonces
## las palabras salen cuando suenan sus golpes (scripts/intro_tiempos.gd, lo escribe ese mismo script).
## Un toque la salta. Pruebas: tests/test_intro_titulo.gd. Vídeo: main.tscn con --write-movie (ventana 1080x1920, Vulkan).

signal finished

## Momentos de cada disparo (s desde play()).
const SHOT_TOY := 0.5
const SHOT_WAR := 1.3
const CHARGE := 2.0
const SHOT_Z := 2.55
const HOLD_END := 4.15
const IRIS := 0.7

## Logo del menú (assets/ui/logo_toywarz.png, 1340x675): centro y giro de cada pieza, sacados de tools/gen_logo.py.
const LOGO_SIZE := Vector2(1340, 675)
const PIECES := {
	"toy": {"tex": "res://assets/ui/intro_toy.png", "center": Vector2(299, 104.5), "size": Vector2(454, 207), "rot": -4.0},
	"war": {"tex": "res://assets/ui/intro_war.png", "center": Vector2(357, 376.5), "size": Vector2(720, 275), "rot": 3.0},
	"z": {"tex": "res://assets/ui/z_cosida.png", "center": Vector2(974, 335), "size": Vector2(718.25, 640), "rot": 6.0},
}

const RINGS_SHADER := """
shader_type canvas_item;
uniform vec2 rect_size = vec2(720.0, 1280.0);
uniform vec2 center = vec2(360.0, 520.0);
uniform float phase = 0.0;
uniform float boil = 0.0;
uniform float flash = 0.0;
uniform float hole_r = 80.0;

vec3 pal(int i) {
	if (i == 0) return vec3(0.231, 0.067, 0.439);  // violeta oscuro
	if (i == 1) return vec3(0.851, 0.176, 0.482);  // magenta
	if (i == 2) return vec3(0.949, 0.541, 0.180);  // naranja
	if (i == 3) return vec3(0.482, 0.173, 0.749);  // morado
	return vec3(0.169, 0.690, 0.851);              // cian
}

void fragment() {
	vec2 p = UV * rect_size - center;
	float d = length(p);
	float a = atan(p.y, p.x);
	// trazo a mano que tiembla un poco, como dibujado fotograma a fotograma
	float r = d * (1.0 + 0.010 * sin(a * 7.0 + boil * 6.0) + 0.007 * sin(a * 3.0 - boil * 4.0));
	float k = 3.4;
	float x = log(max(r / hole_r, 0.001)) * k - phase;
	float band = floor(x);
	float f = fract(x);
	vec3 col = pal(int(mod(band, 5.0)));
	// cada anillo, más claro por dentro: parece un tubo de plástico
	col *= 0.78 + 0.32 * pow(1.0 - f, 1.5);
	// raya oscura entre anillos, de grosor fijo en pantalla
	float lw = 4.0 * k / max(r, 1.0);
	float aa = fwidth(x) * 1.2;
	float line = 1.0 - smoothstep(lw, lw + aa, f);
	col = mix(col, vec3(0.07, 0.02, 0.12), line);
	// centro: la oscuridad del túnel
	col = mix(col, vec3(0.06, 0.01, 0.10), smoothstep(hole_r * 1.05, hole_r * 0.9, d));
	// viñeta para que el logo destaque
	col *= mix(1.0, 0.5, smoothstep(0.30 * rect_size.y, 0.80 * rect_size.y, d));
	col = mix(col, vec3(1.0, 0.96, 0.82), flash);
	COLOR = vec4(col, 1.0);
}
"""

var muted := false
## Para el «¡hurra!» (opcional).
var sfx: Node

var _stage: Control
var _rings: ColorRect
var _rings_mat: ShaderMaterial
var _fx: Control
var _front: Control
var _words: Dictionary = {}
## Las tres piezas van dentro: al final el logo entero se encoge hasta donde está en el menú.
var _logo: Control
## Sitio del logo en el menú (coordenadas de pantalla); vacío = se queda donde aterriza.
var target_rect := Rect2()
var _players: Dictionary = {}
var _center := Vector2.ZERO
var _logo_scale := 1.0
var _barrel_r := 60.0
var _barrel_scale := 1.0
var _barrel_kick := 0.0
var _charge := 0.0
var _speed := 0.6
var _phase := 0.0
var _boil := 0.0
var _flash := 0.0
var _shake := 0.0
var _t := -1.0
var _shots_done := 0
## Momentos de las tres palabras. Con la pista única de ElevenLabs (intro_eleven.ogg) son los de sus tres golpes,
## que tools/audio/intro_eleven.py mide y deja en scripts/intro_tiempos.gd.
var _hits: Array = [SHOT_TOY, SHOT_WAR, SHOT_Z]
var _single := false
var _parts: Array = []
var _bursts: Array = []
var _iris := -1.0
var _iris_dur := IRIS
var _done := false
var _moved := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_rng.seed = 7
	var vp := get_viewport_rect().size
	_center = Vector2(vp.x * 0.5, vp.y * 0.40)
	_logo_scale = vp.x * 0.94 / LOGO_SIZE.x
	_barrel_r = vp.x * 0.115
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = vp
	add_child(_stage)
	_rings = ColorRect.new()
	_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# un poco más grande que la pantalla: con el temblor no se ven los bordes
	_rings.position = Vector2(-40, -40)
	_rings.size = vp + Vector2(80, 80)
	var sh := Shader.new()
	sh.code = RINGS_SHADER
	_rings_mat = ShaderMaterial.new()
	_rings_mat.shader = sh
	_rings_mat.set_shader_parameter("rect_size", _rings.size)
	_rings_mat.set_shader_parameter("center", _center + Vector2(40, 40))
	_rings_mat.set_shader_parameter("hole_r", _barrel_r * 1.25)
	_rings.material = _rings_mat
	_stage.add_child(_rings)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.size = vp
	_fx.draw.connect(_draw_back)
	_stage.add_child(_fx)
	_logo = Control.new()
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.size = vp
	_logo.pivot_offset = _center
	_stage.add_child(_logo)
	for key in ["toy", "war", "z"]:
		var w := _make_word(key)
		_logo.add_child(w)
		_words[key] = w
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.size = vp
	_front.draw.connect(_draw_front)
	_stage.add_child(_front)
	for n in ["intro_eleven", "intro_musica", "intro_golpe_1", "intro_golpe_2", "intro_golpe_z"]:
		var path := "res://assets/audio/%s.ogg" % n
		if ResourceLoader.exists(path):
			var pl := AudioStreamPlayer.new()
			pl.stream = load(path)
			if AudioServer.get_bus_index("Efectos") >= 0:
				pl.bus = "Efectos"
			add_child(pl)
			_players[n] = pl
	if _players.has("intro_eleven") and IntroTiempos.HITS.size() == 3:
		_single = true
		_hits = IntroTiempos.HITS.duplicate()
	_apply_shader()


## Las palabras: textura con mipmaps (se ven reducidas sin dientes de sierra) y sombra debajo.
func _make_word(key: String) -> Control:
	var info: Dictionary = PIECES[key]
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz: Vector2 = info["size"] * _logo_scale
	holder.size = sz
	holder.pivot_offset = sz * 0.5
	holder.set_meta("home", _center + (Vector2(info["center"]) - LOGO_SIZE * 0.5) * _logo_scale - sz * 0.5)
	holder.set_meta("rot", deg_to_rad(float(info["rot"])))
	var tex: Texture2D = null
	if ResourceLoader.exists(info["tex"]):
		var src: Texture2D = load(info["tex"])
		var img := src.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
		else:
			tex = src
	for shadow in [true, false]:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.size = sz
		if shadow:
			tr.position = Vector2(10, 16) * _logo_scale * 1.4
			tr.modulate = Color(0.05, 0.0, 0.1, 0.55)
		holder.add_child(tr)
	holder.visible = false
	return holder


## Empieza la animación (la llama main.gd cuando el sello de OsoStudio empieza a irse).
func play() -> void:
	if _t < 0.0:
		_t = 0.0
		_play("intro_eleven" if _single else "intro_musica", 0.0 if _single else -3.0)


func _process(delta: float) -> void:
	if _done:
		return
	var dt := minf(delta, 1.0 / 20.0)
	_boil += dt
	_phase += dt * _speed
	_speed = lerpf(_speed, 0.6, 1.0 - exp(-dt * 2.5))
	_flash = maxf(_flash - dt * 4.5, 0.0)
	_shake = maxf(_shake - dt * 55.0, 0.0)
	_barrel_kick = maxf(_barrel_kick - dt * 3.2, 0.0)
	if _t >= 0.0:
		_t += dt
		_timeline()
	_update_parts(dt)
	if _shake > 0.0:
		_stage.position = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake
	else:
		_stage.position = Vector2.ZERO
	if _iris >= 0.0:
		_iris += dt
		if _iris >= _iris_dur:
			_end()
			return
	_apply_shader()
	queue_redraw()
	_fx.queue_redraw()
	_front.queue_redraw()


func _timeline() -> void:
	# el cañón asoma al empezar
	_barrel_scale = lerpf(0.55, 1.0, ease(clampf(_t / 0.4, 0.0, 1.0), 0.4))
	if _shots_done == 0 and _t >= _hits[0]:
		_shots_done = 1
		_fire("toy", false)
	elif _shots_done == 1 and _t >= _hits[1]:
		_shots_done = 2
		_fire("war", false)
	elif _shots_done == 2 and _t >= _hits[2]:
		_shots_done = 3
		_charge = 0.0
		_fire("z", true)
	var charge_at: float = _hits[2] - (SHOT_Z - CHARGE)
	if _shots_done == 2 and _t >= charge_at:
		# carga: el cañón se hincha y tiembla antes del cañonazo grande
		_charge = clampf((_t - charge_at) / (SHOT_Z - CHARGE), 0.0, 1.0)
		_shake = maxf(_shake, 3.0 * _charge)
		_speed = lerpf(0.6, 2.4, _charge)
	var hold_end: float = _hits[2] + (HOLD_END - SHOT_Z)
	if _shots_done == 3 and _t >= hold_end - 0.5:
		_move_logo(0.5)
	if _shots_done == 3 and _iris < 0.0 and _t >= hold_end:
		_start_iris(IRIS)


func _fire(key: String, big: bool) -> void:
	if not _single:
		_play(["intro_golpe_1", "intro_golpe_2", "intro_golpe_z"][_shots_done - 1], -1.0 if big else -2.0)
	_flash = 0.85 if big else 0.55
	_shake = 26.0 if big else 13.0
	_speed = 9.0 if big else 5.0
	_barrel_kick = 1.0
	_bursts.append({"t": 0.0, "big": big})
	var n := 16 if big else 9
	for i in n:
		var ang := _rng.randf() * TAU
		var sp := _rng.randf_range(160, 420) * (1.5 if big else 1.0)
		_parts.append({"kind": "smoke", "pos": _center + Vector2.from_angle(ang) * _barrel_r * 0.6,
			"vel": Vector2.from_angle(ang) * sp, "r": _rng.randf_range(22, 38) * (1.3 if big else 1.0),
			"grow": _rng.randf_range(50, 90), "life": 0.0, "max": _rng.randf_range(0.55, 0.9), "seed": _rng.randf() * TAU})
	if big:
		# la Z sale arrancando relleno de peluche y manchas
		for i in 26:
			var ang := _rng.randf() * TAU
			_parts.append({"kind": "fluff", "pos": _center, "vel": Vector2.from_angle(ang) * _rng.randf_range(380, 900),
				"r": _rng.randf_range(9, 17), "grow": 0.0, "life": 0.0, "max": _rng.randf_range(0.9, 1.5),
				"rot": _rng.randf() * TAU})
		for i in 14:
			var ang := _rng.randf() * TAU
			_parts.append({"kind": "splat", "pos": _center, "vel": Vector2.from_angle(ang) * _rng.randf_range(500, 1000),
				"r": _rng.randf_range(7, 15), "grow": 0.0, "life": 0.0, "max": _rng.randf_range(0.7, 1.1)})
		if sfx and sfx.has_method("play"):
			get_tree().create_timer(0.55).timeout.connect(func() -> void:
				if is_instance_valid(sfx) and not muted:
					sfx.play("v_hurra", -3.0))
	_launch_word(key, big)


## La palabra sale de la boca del cañón, pequeña, viene hacia la cámara pasándose de tamaño y cae en su sitio
## con un rebote de dibujos animados (se aplasta y se estira).
func _launch_word(key: String, big: bool) -> void:
	var w: Control = _words[key]
	var home: Vector2 = w.get_meta("home")
	var rot: float = w.get_meta("rot")
	w.visible = true
	w.position = _center - w.size * 0.5
	w.scale = Vector2(0.08, 0.08)
	w.rotation = deg_to_rad(-38.0) if big else rot * -3.0
	var fly := 0.24 if big else 0.2
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(w, "position", home, fly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "scale", Vector2(1.45, 1.45) if big else Vector2(1.3, 1.3), fly).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "rotation", rot, fly + 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(w, "scale", Vector2(1.18, 0.8), 0.07).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(w, "scale", Vector2(0.92, 1.1), 0.08).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(w, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _play(n: String, db: float, pitch: float = 1.0) -> void:
	if muted or not _players.has(n):
		return
	var pl: AudioStreamPlayer = _players[n]
	pl.volume_db = db
	pl.pitch_scale = pitch
	pl.play()


func _update_parts(dt: float) -> void:
	for p in _parts:
		p["life"] += dt
		p["pos"] += p["vel"] * dt
		if p["kind"] == "smoke":
			p["vel"] *= exp(-dt * 4.0)
			p["r"] += p["grow"] * dt
		else:
			var v: Vector2 = p["vel"] * exp(-dt * 1.6)
			v.y += 900.0 * dt
			p["vel"] = v
			if p.has("rot"):
				p["rot"] += dt * 5.0
	_parts = _parts.filter(func(p) -> bool: return p["life"] < p["max"])
	for b in _bursts:
		b["t"] += dt
	_bursts = _bursts.filter(func(b) -> bool: return b["t"] < 0.35)


func _apply_shader() -> void:
	_rings_mat.set_shader_parameter("phase", _phase)
	_rings_mat.set_shader_parameter("boil", floorf(_boil * 12.0) / 12.0)
	_rings_mat.set_shader_parameter("flash", _flash * 0.35)


# ------------------------------------------------------------ dibujo

## Máscara del iris: lo que dibuja este nodo es lo único que se ve de sus hijos (clip_children). Al abrirse el iris
## queda un agujero redondo en el centro que crece hasta dejar ver el menú.
func _draw() -> void:
	if _iris < 0.0:
		draw_rect(Rect2(Vector2(-60, -60), size + Vector2(120, 120)), Color.WHITE)
		return
	var r := _iris_radius()
	var far := size.length() + 100.0
	draw_arc(_center, (r + far) * 0.5, 0.0, TAU, 160, Color.WHITE, far - r, true)


func _iris_radius() -> float:
	var k := clampf(_iris / _iris_dur, 0.0, 1.0)
	return size.length() * ease(k, 2.2)


func _draw_back() -> void:
	# boca del cañón vista de frente: aro de latón, hierro negro y el agujero
	var s := _barrel_scale * (1.0 - 0.18 * _barrel_kick * _barrel_kick) * (1.0 + 0.22 * _charge)
	var jit := Vector2.ZERO
	if _charge > 0.0:
		jit = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 4.0 * _charge
	var c := _center + jit
	var R := _barrel_r * s
	_fx.draw_circle(c, R * 1.18, Color("1a0a24"))
	_fx.draw_circle(c, R * 1.1, Color("c9902e"))
	_fx.draw_arc(c, R * 1.04, PI * 1.05, PI * 1.6, 24, Color("ffe08a"), R * 0.07, true)
	_fx.draw_circle(c, R * 0.92, Color("1a0a24"))
	_fx.draw_circle(c, R * 0.86, Color("3a3340"))
	_fx.draw_arc(c, R * 0.8, PI * 1.1, PI * 1.5, 20, Color("6e6678"), R * 0.06, true)
	_fx.draw_circle(c, R * 0.62, Color("0d0612"))
	if _charge > 0.0:
		# se pone al rojo antes del cañonazo grande
		_fx.draw_circle(c, R * 0.62 * _charge, Color(1.0, 0.45, 0.1, 0.25 + 0.55 * _charge))
	# fogonazo: estrella de dibujos animados
	for b in _bursts:
		var k: float = b["t"] / 0.35
		var big: bool = b["big"]
		var rr: float = _barrel_r * lerpf(1.2, 3.6 if big else 2.6, ease(k, 0.3))
		var a := 1.0 - k
		_star(c, rr * 1.08, rr * 0.55, 14 if big else 11, Color(0.1, 0.02, 0.12, a), b["t"])
		_star(c, rr, rr * 0.5, 14 if big else 11, Color(1.0, 0.78, 0.2, a), b["t"])
		_star(c, rr * 0.62, rr * 0.33, 14 if big else 11, Color(1.0, 0.98, 0.85, a), b["t"])
	for p in _parts:
		if p["kind"] != "smoke":
			continue
		var k: float = p["life"] / p["max"]
		var a := 1.0 - k * k
		var r: float = p["r"]
		var pos: Vector2 = p["pos"]
		var seed: float = p["seed"]
		# nube de dibujos animados: tres bolas con contorno, sombra abajo y brillo arriba
		for j in 3:
			_fx.draw_circle(pos + Vector2.from_angle(seed + j * 2.1) * r * 0.5, r * 0.72 + 3.0, Color(0.16, 0.08, 0.2, a * 0.85))
		for j in 3:
			_fx.draw_circle(pos + Vector2.from_angle(seed + j * 2.1) * r * 0.5, r * 0.72, Color(0.7, 0.66, 0.76, a))
		for j in 3:
			_fx.draw_circle(pos + Vector2.from_angle(seed + j * 2.1) * r * 0.5 + Vector2(-0.12, -0.16) * r, r * 0.58, Color(0.96, 0.94, 0.98, a))


func _star(c: Vector2, ro: float, ri: float, n: int, col: Color, t: float) -> void:
	var pts := PackedVector2Array()
	var off := t * 2.0
	for i in n * 2:
		var ang := off + TAU * float(i) / float(n * 2)
		var rr := ro if i % 2 == 0 else ri
		pts.append(c + Vector2.from_angle(ang) * rr)
	_fx.draw_colored_polygon(pts, col)


func _draw_front() -> void:
	for p in _parts:
		var kind: String = p["kind"]
		if kind == "smoke":
			continue
		var k: float = p["life"] / p["max"]
		var a := 1.0 - k * k * k
		var r: float = p["r"]
		var pos: Vector2 = p["pos"]
		if kind == "fluff":
			var rot: float = p["rot"]
			for j in 3:
				var o := Vector2.from_angle(rot + j * 2.1) * r * 0.55
				_front.draw_circle(pos + o, r * 0.75 + 2.5, Color(0.25, 0.2, 0.25, a))
			for j in 3:
				var o := Vector2.from_angle(rot + j * 2.1) * r * 0.55
				_front.draw_circle(pos + o, r * 0.75, Color(0.98, 0.96, 0.92, a))
		else:
			_front.draw_circle(pos, r + 2.0, Color(0.25, 0.0, 0.02, a))
			_front.draw_circle(pos, r, Color(0.84, 0.08, 0.1, a))
			_front.draw_circle(pos + Vector2(-r, -r) * 0.3, r * 0.3, Color(1, 0.5, 0.5, a))
	if _iris >= 0.0:
		# borde del iris, con trazo de dibujo animado
		_front.draw_arc(_center - _stage.position, _iris_radius() + 3.0, 0.0, TAU, 160, Color("1a0a24"), 8.0, true)


# ------------------------------------------------------------ salida

func _gui_input(event: InputEvent) -> void:
	if _done:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		play()
		if _iris < 0.0:
			_start_iris(0.35)


func _start_iris(dur: float) -> void:
	_iris = 0.0
	_iris_dur = dur
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shots_done == 3:
		_move_logo(dur * 0.6)


## El logo va a parar justo encima del logo del menú, y el iris descubre el menú sin salto.
func _move_logo(dur: float) -> void:
	if _moved or target_rect.size.x <= 1.0:
		return
	_moved = true
	var k := target_rect.size.x / (LOGO_SIZE.x * _logo_scale)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_logo, "scale", Vector2(k, k), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_logo, "position", target_rect.get_center() - _center, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Cierra al instante (la usan las pruebas).
func skip_now() -> void:
	_end()


func _end() -> void:
	if _done:
		return
	_done = true
	visible = false
	finished.emit()
	# la música no se corta en seco: se apaga mientras ya se ve el menú y luego se va el nodo
	var pl: AudioStreamPlayer = _players.get("intro_eleven" if _single else "intro_musica")
	if pl and pl.playing:
		var tw := create_tween()
		tw.tween_property(pl, "volume_db", -40.0, 0.9)
		tw.tween_callback(queue_free)
	else:
		queue_free()
