class_name Entrenamiento
extends Control
## Minijuegos de entrenamiento del cuartel (6 dic). Pablo: «minijuegos de entrenamiento en el
## cuartel. Cuestan botones. Suben la potencia de los soldados (un poco, sin sacrificar la
## dificultad)». Aprobado así: cinco minijuegos de unos 25 s; cada uno sube una sola cualidad
## según las estrellas (+1 % por nivel, 10 niveles como mucho); el primer intento del día de
## cada uno es gratis y los siguientes cuestan botones o un anuncio con premio.
##
## Todo se dibuja aquí (texturas del juego, hojas de sprites del pelotón y peluches de trapo de
## tools/gen_trapo.py); los sonidos nuevos son de tools/gen_audio_entreno.py. Lo que gana el
## jugador lo lee main con train_k(): daño (tiro), velocidad de lado (obstáculos), bajas
## (esquivar), cadencia (marcha) y alcance (limpiar).

signal changed   # niveles o botones nuevos: el cuartel repinta

const MAX_LV := 10
const PER_LV := 0.01
const SAVE_PATH := "user://entrenamiento.cfg"
const DUR := 25.0
const GAMES := [
	{"key": "tiro", "name": "GALERÍA DE TIRO", "qual": "Puntería", "what": "de daño",
		"how": "Toca las dianas antes de que se escondan.\n¡A los soldaditos amigos no!", "col": Color("#E8344E")},
	{"key": "obstaculos", "name": "PISTA DE OBSTÁCULOS", "qual": "Agilidad", "what": "de velocidad de lado",
		"how": "Desliza el dedo y pasa por los huecos\nde los sacos, el alambre y las ruedas.", "col": Color("#F2A93B")},
	{"key": "esquivar", "name": "ESQUIVA PELUCHES", "qual": "Reflejos", "what": "de bajas por golpes y mordiscos",
		"how": "Mueve al soldado y esquiva los peluches\nde trapo y los sacos que caen.", "col": Color("#B04BE0")},
	{"key": "marcha", "name": "MARCHA AL COMPÁS", "qual": "Ritmo", "what": "de cadencia de tiro",
		"how": "Toca a la izquierda o a la derecha\njusto cuando la bota llega a la raya.", "col": Color("#2FA8FF")},
	{"key": "limpiar", "name": "LIMPIEZA DEL CUARTEL", "qual": "Armas relucientes", "what": "de alcance de tiro",
		"how": "Frota las manchas y el relleno de peluche\nhasta que el suelo brille.", "col": Color("#3FBF3F")},
]
# marcha (tools/gen_audio_entreno.py): 112 ppm, 4 golpes de baqueta y 44 tiempos
const BPM := 112.0
const COUNT_IN := 4
const BEATS := 44
const NOTE_FALL := 1.5        # segundos que tarda una bota en bajar hasta la raya
const WIN_PERFECT := 0.075
const WIN_GOOD := 0.16
const ESQ_LIVES := 4          # cascos de «esquiva peluches»: 0-1 golpes = 3 estrellas

var main: Node
var sfx: Node
var skip_save: bool = false
var lv: Dictionary = {}
var xp: Dictionary = {}
var free_day: Dictionary = {}
var best: Dictionary = {}

# interfaz
var menu: Control
var menu_list: VBoxContainer
var coins_lbl: Label
var field: Control
var top_box: Control
var title_lbl: Label
var score_lbl: Label
var time_bar: ProgressBar
var big_lbl: Label
var how_box: PanelContainer
var how_lbl: Label
var end_box: PanelContainer
var end_title: Label
var end_stars: Array = []
var end_info: Label
var end_lv: Label
var end_again: Button
var end_ad: Button
var lives_box: HBoxContainer

# partida
var game: String = ""
var phase: int = 0         # 0 cuenta atrás, 1 jugando, 2 terminada
var gt: float = 0.0        # segundos de juego
var cd: float = 0.0        # cuenta atrás
var L: int = 0             # nivel del minijuego al empezar (lo hace más difícil)
var g: Dictionary = {}     # estado propio de cada minijuego
var rng := RandomNumberGenerator.new()
var parts: Array = []      # partículas: {p, v, life, max, col, r, grav, kind}
var floats: Array = []     # textos que suben: {text, p, life, col, size}
var shake: float = 0.0
var touching: bool = false
var touch_pos: Vector2 = Vector2.ZERO
var _tex: Dictionary = {}
var _sheets: Dictionary = {}
var _font: Font
var _music: AudioStreamPlayer
var _snd: Dictionary = {}
var _players: Array = []
var _last_snd: Dictionary = {}
var _stars_won: int = 0
var _pending_ad: String = ""


func setup(m: Node) -> void:
	main = m
	sfx = m.get("sfx")
	skip_save = bool(m.get("skip_save"))
	_load()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	var th: Font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	if th:
		_font = th
	for k in ["entreno_pisada", "entreno_diana", "entreno_frotar", "entreno_silbato"]:
		var p: String = "res://assets/audio/%s.ogg" % k
		if ResourceLoader.exists(p):
			_snd[k] = load(p)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		pl.bus = "Efectos"
		add_child(pl)
		_players.append(pl)
	_music = AudioStreamPlayer.new()
	_music.bus = "Musica"
	if ResourceLoader.exists("res://assets/audio/entreno_marcha.ogg"):
		_music.stream = load("res://assets/audio/entreno_marcha.ogg")
	add_child(_music)
	_build_menu()
	_build_game()


## Anuncios con premio (scripts/monetizacion.gd, si está): se engancha al abrir
func _hook_ads() -> void:
	var monet: Variant = main.get("monet") if main else null
	if monet is Object and (monet as Object).has_signal("ad_rewarded") and not (monet as Object).is_connected("ad_rewarded", _on_ad_rewarded):
		(monet as Object).connect("ad_rewarded", _on_ad_rewarded)


# ------------------------------------------------------------ niveles y guardado

## Bonificación de una cualidad (0..0,10)
func bonus(k: String) -> float:
	return PER_LV * float(lv.get(k, 0))


## «+3 % de daño», «-3 % de bajas por golpes y mordiscos»
func bonus_text(k: String, l: int) -> String:
	return "%s%d %% %s" % ["" if l == 0 else ("-" if k == "esquivar" else "+"), l, tr(String(_gdef(k).get("what", "")))]


## Estrellas que hacen falta para pasar del nivel l al siguiente (35 en total hasta el 10)
static func need(l: int) -> int:
	return 1 + int(ceil(l / 2.0))


func _today() -> String:
	return Time.get_date_string_from_system()


func free_today(k: String) -> bool:
	return String(free_day.get(k, "")) != _today()


func cost(k: String) -> int:
	return 80 + 20 * int(lv.get(k, 0))


func _load() -> void:
	for gd in GAMES:
		var k: String = gd["key"]
		lv[k] = 0
		xp[k] = 0
		best[k] = 0
		free_day[k] = ""
	if skip_save:
		_push()
		return
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		for gd in GAMES:
			var k: String = gd["key"]
			lv[k] = clampi(int(cf.get_value("ent", "lv_" + k, 0)), 0, MAX_LV)
			xp[k] = int(cf.get_value("ent", "xp_" + k, 0))
			best[k] = int(cf.get_value("ent", "best_" + k, 0))
			free_day[k] = String(cf.get_value("ent", "free_" + k, ""))
	_push()


func _save() -> void:
	_push()
	if skip_save:
		return
	var cf := ConfigFile.new()
	for gd in GAMES:
		var k: String = gd["key"]
		cf.set_value("ent", "lv_" + k, lv[k])
		cf.set_value("ent", "xp_" + k, xp[k])
		cf.set_value("ent", "best_" + k, best[k])
		cf.set_value("ent", "free_" + k, free_day[k])
	cf.save(SAVE_PATH)


## Pasa los niveles a main, que es quien los aplica en la partida
func _push() -> void:
	if main:
		main.set("train_lv", lv.duplicate())


# ------------------------------------------------------------ menú

func _build_menu() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#16203D")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	# suelo de hormigón del patio de armas, tenue detrás de las tarjetas
	var floor_tex := TextureRect.new()
	floor_tex.texture = _t("hormigon")
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	floor_tex.modulate = Color(0.32, 0.36, 0.5, 1.0)
	floor_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(floor_tex)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = Hud.S3
	v.offset_right = -Hud.S3
	v.offset_top = Hud.S3 + _safe_top()
	v.offset_bottom = -Hud.S3 - _safe_bottom()
	v.add_theme_constant_override("separation", Hud.S2)
	menu.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Hud.S1)
	v.add_child(head)
	var t := Hud.lbl("ENTRENAMIENTO", Hud.F_H1, Hud.C_YELLOW, 14)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var hud: Node = main.get("hud") if main else null
	if hud and hud.has_method("_coin_icon"):
		head.add_child(hud.call("_coin_icon", 48))
	coins_lbl = Hud.lbl("0", Hud.F_H2 + 6, Hud.C_YELLOW)
	head.add_child(coins_lbl)
	var sub := Hud.lbl("Cada minijuego sube una cualidad de todo el pelotón: +1 % por nivel, hasta +10 %. Cuantas más estrellas, antes se sube. El primer intento del día de cada uno es gratis.", Hud.F_SMALL - 2, Color("#C9D6F2"), 6)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(1, 0)
	v.add_child(sub)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	v.add_child(sc)
	menu_list = VBoxContainer.new()
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_list.add_theme_constant_override("separation", Hud.S2)
	sc.add_child(menu_list)
	var back := Hud.btn("VOLVER AL CUARTEL", Hud.C_ORANGE, Hud.F_BODY)
	back.custom_minimum_size = Vector2(0, 104)
	back.pressed.connect(func() -> void:
		_click()
		close())
	v.add_child(back)


func _safe_top() -> float:
	var hud: Node = main.get("hud") if main else null
	return float(hud.get("_safe_top")) if hud else 0.0


func _safe_bottom() -> float:
	var hud: Node = main.get("hud") if main else null
	return float(hud.get("_safe_bottom")) if hud else 0.0


func open() -> void:
	_hook_ads()
	visible = true
	_show_menu()
	var hud: Node = main.get("hud") if main else null
	if hud and hud.get("cuartel"):
		(hud.get("cuartel") as Node).call("set_active", false)


func close() -> void:
	_stop_game()
	visible = false
	var hud: Node = main.get("hud") if main else null
	if hud and hud.get("cuartel") and (hud.get("shop") as Control).visible:
		(hud.get("cuartel") as Node).call("set_active", true)
	if sfx and hud and (hud.get("shop") as Control).visible:
		sfx.call("cuartel_chants", true)
	changed.emit()


func _show_menu() -> void:
	menu.visible = true
	field.visible = false
	top_box.visible = false
	end_box.visible = false
	how_box.visible = false
	big_lbl.visible = false
	lives_box.visible = false
	_refresh_menu()


func _coins() -> int:
	return int(main.get("coins")) if main else 0


func _refresh_menu() -> void:
	coins_lbl.text = str(_coins())
	for c in menu_list.get_children():
		menu_list.remove_child(c)
		c.queue_free()
	for gd in GAMES:
		menu_list.add_child(_card(gd))


func _card(gd: Dictionary) -> Control:
	var k: String = gd["key"]
	var l: int = int(lv[k])
	var row := PanelContainer.new()
	var rs := Hud.flat(Color("#2E4170"), 26, Hud.NAVY, 5)
	rs.content_margin_left = Hud.S2
	rs.content_margin_right = Hud.S2
	rs.content_margin_top = Hud.S1 + 4
	rs.content_margin_bottom = Hud.S1 + 4
	row.add_theme_stylebox_override("panel", rs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Hud.S2)
	row.add_child(h)
	var ic := _Icon.new()
	ic.kind = k
	ic.owner_t = self
	ic.custom_minimum_size = Vector2(118, 118)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 2)
	h.add_child(mid)
	var t := Hud.lbl(String(gd["name"]), Hud.F_BODY - 4, Color.WHITE, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(1, 0)
	mid.add_child(t)
	var d := Hud.lbl("%s: %s" % [tr(String(gd["qual"])), bonus_text(k, l)], 22, Color("#C9D6F2"), 5)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(1, 0)
	mid.add_child(d)
	# barra de nivel: 10 rayas y las estrellas que faltan para el siguiente
	var bar := _LvBar.new()
	bar.level = l
	bar.frac = 1.0 if l >= MAX_LV else float(xp[k]) / float(need(l))
	bar.col = gd["col"]
	bar.custom_minimum_size = Vector2(0, 26)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(bar)
	var info := tr("NIVEL MÁXIMO") if l >= MAX_LV else tr("NIVEL %d · ★ %d/%d para el %d") % [l, int(xp[k]), need(l), l + 1]
	var bd := Hud.lbl(info, Hud.F_SMALL - 2, Hud.C_YELLOW, 7)
	bd.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mid.add_child(bd)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", Hud.S1)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bv)
	var free: bool = free_today(k)
	var c: int = cost(k)
	var b := Hud.btn(tr("ENTRENAR\nGRATIS") if free else tr("ENTRENAR\n%d") % c, Hud.C_GREEN if free else Hud.C_ORANGE, 24)
	b.custom_minimum_size = Vector2(170, 96)
	var can: bool = free or _coins() >= c
	b.modulate = Color.WHITE if can else Color(1, 1, 1, 0.5)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void:
		_click()
		_try_start(k))
	bv.add_child(b)
	if not free and _ads_ok():
		var ab := Hud.btn("▶ ANUNCIO", Color("#B04BE0"), 22)
		ab.custom_minimum_size = Vector2(170, 60)
		ab.mouse_filter = Control.MOUSE_FILTER_PASS
		ab.pressed.connect(func() -> void:
			_click()
			_ask_ad(k))
		bv.add_child(ab)
	return row


func _ads_ok() -> bool:
	var monet: Variant = main.get("monet") if main else null
	return monet is Object and (monet as Object).has_method("ads_available") and bool((monet as Object).call("ads_available"))


func _ask_ad(k: String) -> void:
	var monet: Variant = main.get("monet") if main else null
	if monet is Object:
		_pending_ad = k
		(monet as Object).call("show_ad", "entreno:" + k)


func _on_ad_rewarded(tag: String) -> void:
	if not tag.begins_with("entreno:"):
		return
	var k: String = tag.substr(8)
	if _pending_ad == k and visible:
		_pending_ad = ""
		_start(k)


## Gratis la primera vez del día; luego, con botones
func _try_start(k: String) -> void:
	if free_today(k):
		free_day[k] = _today()
		_save()
		_start(k)
		return
	var c: int = cost(k)
	if _coins() < c:
		_toast(tr("Te faltan botones. Gana más en las misiones%s.") % (tr(" o mira un anuncio") if _ads_ok() else ""))
		return
	main.set("coins", _coins() - c)
	if main.has_method("_save"):
		main.call("_save")
	_start(k)


func _toast(text: String) -> void:
	var hud: Node = main.get("hud") if main else null
	if hud and hud.has_method("toast"):
		hud.call("toast", text)
		return
	_float(text, size * Vector2(0.5, 0.5), Hud.C_LOSS, 40)


func _click() -> void:
	if sfx:
		sfx.call("play", "click", -2.0, 1.0)


# ------------------------------------------------------------ pantalla de juego

func _build_game() -> void:
	field = Control.new()
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.clip_contents = true
	field.draw.connect(_draw_field)
	field.gui_input.connect(_field_input)
	add_child(field)
	# barra de arriba: nombre, tiempo y marcador
	top_box = VBoxContainer.new()
	top_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_box.offset_left = Hud.S3
	top_box.offset_right = -Hud.S3
	top_box.offset_top = Hud.S2 + _safe_top()
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_theme_constant_override("separation", 4)
	add_child(top_box)
	var th := HBoxContainer.new()
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_child(th)
	title_lbl = Hud.lbl("", Hud.F_BODY, Color.WHITE, 10)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title_lbl)
	score_lbl = Hud.lbl("", Hud.F_H2, Hud.C_YELLOW, 10)
	th.add_child(score_lbl)
	time_bar = ProgressBar.new()
	time_bar.custom_minimum_size = Vector2(0, 22)
	time_bar.show_percentage = false
	time_bar.max_value = 1.0
	time_bar.step = 0.0
	time_bar.add_theme_stylebox_override("background", Hud.flat(Color("#33405F"), 11, Hud.NAVY, 4))
	var fill := Hud.flat(Hud.C_YELLOW, 11, Hud.NAVY, 4)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	time_bar.add_theme_stylebox_override("fill", fill)
	time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_child(time_bar)
	lives_box = HBoxContainer.new()
	lives_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lives_box.add_theme_constant_override("separation", 6)
	top_box.add_child(lives_box)
	# cuenta atrás e instrucciones
	big_lbl = Hud.lbl("3", 200, Color.WHITE, 24)
	big_lbl.set_anchors_preset(Control.PRESET_CENTER)
	big_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	big_lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	big_lbl.pivot_offset = Vector2(150, 120)
	big_lbl.custom_minimum_size = Vector2(300, 240)
	big_lbl.offset_left = -150
	big_lbl.offset_right = 150
	big_lbl.offset_top = -260
	big_lbl.offset_bottom = -20
	big_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(big_lbl)
	how_box = PanelContainer.new()
	how_box.add_theme_stylebox_override("panel", Hud.flat(Color(0.09, 0.13, 0.24, 0.9), 26, Hud.C_YELLOW, 5))
	how_box.set_anchors_preset(Control.PRESET_CENTER)
	how_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	how_box.offset_left = -320
	how_box.offset_right = 320
	how_box.offset_top = 20
	how_box.offset_bottom = 170
	how_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(how_box)
	how_lbl = Hud.lbl("", Hud.F_SMALL + 2, Color.WHITE, 8)
	how_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_box.add_child(how_lbl)
	# resultado
	end_box = PanelContainer.new()
	var es := Hud.flat(Color("#24345C"), 34, Hud.NAVY, 6)
	es.content_margin_left = Hud.S3
	es.content_margin_right = Hud.S3
	es.content_margin_top = Hud.S3
	es.content_margin_bottom = Hud.S3
	end_box.add_theme_stylebox_override("panel", es)
	end_box.set_anchors_preset(Control.PRESET_CENTER)
	end_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	end_box.offset_left = -310
	end_box.offset_right = 310
	end_box.offset_top = 0
	end_box.offset_bottom = 0
	add_child(end_box)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", Hud.S2)
	end_box.add_child(ev)
	end_title = Hud.lbl("¡BIEN HECHO!", Hud.F_H1, Hud.C_YELLOW, 14)
	ev.add_child(end_title)
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", Hud.S2)
	ev.add_child(sh)
	for i in 3:
		var st := _Star.new()
		st.custom_minimum_size = Vector2(120, 120)
		st.pivot_offset = Vector2(60, 60)
		sh.add_child(st)
		end_stars.append(st)
	end_info = Hud.lbl("", Hud.F_BODY, Color.WHITE, 8)
	end_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.add_child(end_info)
	end_lv = Hud.lbl("", Hud.F_BODY - 2, Hud.C_GAIN, 8)
	end_lv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.add_child(end_lv)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", Hud.S2)
	ev.add_child(bh)
	var back := Hud.btn("VOLVER", Hud.C_BLUE, Hud.F_BODY)
	back.custom_minimum_size = Vector2(0, 110)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func() -> void:
		_click()
		_stop_game()
		_show_menu())
	bh.add_child(back)
	end_again = Hud.btn("OTRA VEZ", Hud.C_GREEN, Hud.F_BODY - 4)
	end_again.custom_minimum_size = Vector2(0, 110)
	end_again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_again.pressed.connect(func() -> void:
		_click()
		_try_start(game))
	bh.add_child(end_again)
	end_ad = Hud.btn("▶ OTRA VEZ CON UN ANUNCIO", Color("#B04BE0"), Hud.F_SMALL)
	end_ad.custom_minimum_size = Vector2(0, 80)
	end_ad.pressed.connect(func() -> void:
		_click()
		_ask_ad(game))
	ev.add_child(end_ad)


func _gdef(k: String) -> Dictionary:
	for gd in GAMES:
		if gd["key"] == k:
			return gd
	return {}


func _start(k: String) -> void:
	_stop_game()
	game = k
	L = int(lv.get(k, 0))
	rng.seed = Time.get_ticks_usec()
	g = {}
	parts.clear()
	floats.clear()
	shake = 0.0
	touching = false
	gt = 0.0
	cd = 3.0
	phase = 0
	visible = true
	menu.visible = false
	field.visible = true
	top_box.visible = true
	end_box.visible = false
	big_lbl.visible = true
	how_box.visible = true
	var gd: Dictionary = _gdef(k)
	title_lbl.text = String(gd["name"])
	how_lbl.text = String(gd["how"])
	time_bar.value = 1.0
	lives_box.visible = k == "esquivar"
	if sfx:
		sfx.call("cuartel_chants", false)
	match k:
		"tiro":
			_tiro_init()
		"obstaculos":
			_obs_init()
		"esquivar":
			_esq_init()
		"marcha":
			_mar_init()
		"limpiar":
			_lim_init()
	_update_score()
	set_process(true)


func _stop_game() -> void:
	if _music and _music.playing:
		_music.stop()
	phase = 2 if game != "" else 0
	set_process(false)


func _process(delta: float) -> void:
	if not visible or not field.visible:
		return
	delta = minf(delta, 0.05)
	if phase == 0:
		if game == "marcha":
			_mar_countin()
		else:
			var before: int = int(ceil(cd))
			cd -= delta
			var now: int = int(ceil(cd))
			if now != before and now > 0:
				_pop_big(str(now))
				_snd_play("click", -2.0)
			if cd <= 0.0:
				phase = 1
				_pop_big("¡YA!")
				how_box.visible = false
				_snd_play("entreno_silbato", -4.0)
	elif phase == 1:
		gt += delta
		var dur: float = _dur()
		time_bar.value = clampf(1.0 - gt / dur, 0.0, 1.0)
	match game:
		"tiro":
			_tiro_step(delta)
		"obstaculos":
			_obs_step(delta)
		"esquivar":
			_esq_step(delta)
		"marcha":
			_mar_step(delta)
		"limpiar":
			_lim_step(delta)
	if phase == 1 and gt >= _dur():
		_finish()
	_step_parts(delta)
	shake = maxf(shake - delta * 2.5, 0.0)
	field.queue_redraw()


func _dur() -> float:
	if game == "marcha":
		return float(g.get("dur", DUR))
	return DUR


func _pop_big(text: String) -> void:
	big_lbl.visible = true
	big_lbl.text = text
	big_lbl.scale = Vector2(1.6, 1.6)
	big_lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(big_lbl, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if text.ends_with("!"):
		tw.tween_interval(0.35)
		tw.tween_property(big_lbl, "modulate:a", 0.0, 0.3)


## Puntuación de 0 a 3 estrellas y texto del marcador
func _update_score() -> void:
	match game:
		"tiro":
			score_lbl.text = "%d/%d" % [int(g.get("hits", 0)), int(g.get("n", 0))]
		"obstaculos":
			score_lbl.text = "%d/%d" % [int(g.get("ok", 0)), int(g.get("rows", 0))]
		"esquivar":
			score_lbl.text = "%d" % int(g.get("dodged", 0))
			for c in lives_box.get_children():
				lives_box.remove_child(c)
				c.queue_free()
			for i in ESQ_LIVES:
				var hm := _Helmet.new()
				hm.on = i < int(g.get("lives", ESQ_LIVES))
				hm.custom_minimum_size = Vector2(52, 40)
				lives_box.add_child(hm)
		"marcha":
			score_lbl.text = "%d %%" % int(round(_mar_acc() * 100.0))
		"limpiar":
			score_lbl.text = "%d %%" % int(round(_lim_clean() * 100.0))


func _stars() -> int:
	match game:
		"tiro":
			var n: float = maxf(float(g["n"]), 1.0)
			var r: float = (float(g["hits"]) + 0.25 * float(g["bulls"])) / n
			return 3 if r >= 0.9 else (2 if r >= 0.7 else (1 if r >= 0.5 else 0))
		"obstaculos":
			var r2: float = float(g["ok"]) / maxf(float(g["rows"]), 1.0)
			return 3 if r2 >= 0.95 else (2 if r2 >= 0.8 else (1 if r2 >= 0.6 else 0))
		"esquivar":
			var hits: int = ESQ_LIVES - int(g["lives"])
			return 0 if int(g["lives"]) <= 0 else clampi(4 - maxi(hits, 1), 0, 3)
		"marcha":
			var a: float = _mar_acc()
			return 3 if a >= 0.9 else (2 if a >= 0.78 else (1 if a >= 0.6 else 0))
		"limpiar":
			var c: float = _lim_clean()
			return 3 if c >= 0.999 else (2 if c >= 0.85 else (1 if c >= 0.6 else 0))
	return 0


func _result_text() -> String:
	match game:
		"tiro":
			return tr("Aciertos: %d de %d · Dianas: %d%s") % [g["hits"], g["n"], g["bulls"], (tr("\nAmigos tocados: %d") % g["friends"]) if int(g["friends"]) > 0 else ""]
		"obstaculos":
			return tr("Pasos limpios: %d de %d") % [g["ok"], g["rows"]]
		"esquivar":
			return tr("Golpes recibidos: %d · Esquivados: %d") % [ESQ_LIVES - int(g["lives"]), g["dodged"]]
		"marcha":
			return tr("Compás: %d %% · Perfectos: %d de %d") % [int(round(_mar_acc() * 100.0)), g["perfect"], (g["notes"] as Array).size()]
		"limpiar":
			return tr("Suelo limpio: %d %%") % int(round(_lim_clean() * 100.0))
	return ""


func _score_num() -> int:
	match game:
		"tiro":
			return int(g["hits"]) * 2 + int(g["bulls"])
		"obstaculos":
			return int(g["ok"])
		"esquivar":
			return int(g["dodged"]) + int(g["lives"]) * 10
		"marcha":
			return int(round(_mar_acc() * 100.0))
		"limpiar":
			return int(round(_lim_clean() * 100.0))
	return 0


func _finish() -> void:
	if phase == 2:
		return
	phase = 2
	if _music.playing and game != "marcha":
		_music.stop()
	var s: int = _stars()
	_stars_won = s
	var k: String = game
	var before: int = int(lv[k])
	if before < MAX_LV:
		xp[k] = int(xp[k]) + s
		while int(lv[k]) < MAX_LV and int(xp[k]) >= need(int(lv[k])):
			xp[k] = int(xp[k]) - need(int(lv[k]))
			lv[k] = int(lv[k]) + 1
		if int(lv[k]) >= MAX_LV:
			xp[k] = 0
	best[k] = maxi(int(best[k]), _score_num())
	_save()
	if main and main.has_method("_save"):
		main.call("_save")
	changed.emit()
	_snd_play("entreno_silbato", -6.0)
	get_tree().create_timer(0.8, true, false, true).timeout.connect(func() -> void: _show_end(s, before))


func _show_end(s: int, before: int) -> void:
	if game == "" or not field.visible:
		return
	var k: String = game
	var gd: Dictionary = _gdef(k)
	end_box.visible = true
	how_box.visible = false
	big_lbl.visible = false
	end_title.text = ["¡OTRA VEZ, RECLUTA!", "¡NO ESTÁ MAL!", "¡BIEN HECHO!", "¡DE MATRÍCULA!"][s]
	end_title.add_theme_color_override("font_color", Hud.C_LOSS if s == 0 else Hud.C_YELLOW)
	end_info.text = _result_text()
	var now: int = int(lv[k])
	var what: String = bonus_text(k, now)
	if now > before:
		end_lv.text = tr("¡SUBE A NIVEL %d!\n%s: %s") % [now, tr(String(gd["qual"])), what]
		end_lv.add_theme_color_override("font_color", Hud.C_GAIN)
	elif now >= MAX_LV:
		end_lv.text = tr("Nivel máximo: %s") % what
		end_lv.add_theme_color_override("font_color", Hud.C_YELLOW)
	else:
		end_lv.text = tr("Nivel %d · ★ %d/%d para el %d") % [now, int(xp[k]), need(now), now + 1]
		end_lv.add_theme_color_override("font_color", Color("#C9D6F2"))
	var free: bool = free_today(k)
	end_again.text = tr("OTRA VEZ\nGRATIS") if free else tr("OTRA VEZ\n%d") % cost(k)
	end_again.modulate = Color.WHITE if (free or _coins() >= cost(k)) else Color(1, 1, 1, 0.5)
	end_ad.visible = not free and _ads_ok()
	for i in 3:
		var st: _Star = end_stars[i]
		st.on = false
		st.queue_redraw()
		st.scale = Vector2.ONE
	for i in s:
		get_tree().create_timer(0.35 + i * 0.35, true, false, true).timeout.connect(func() -> void:
			if not end_box.visible:
				return
			var st2: _Star = end_stars[i]
			st2.on = true
			st2.queue_redraw()
			st2.scale = Vector2(1.7, 1.7)
			create_tween().tween_property(st2, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if sfx:
				sfx.call("play", "pickup", -4.0, 1.0 + i * 0.12))
	get_tree().create_timer(0.4 + s * 0.35, true, false, true).timeout.connect(func() -> void:
		if not end_box.visible or sfx == null:
			return
		if s >= 3:
			sfx.call("play", "win", -4.0, 1.0)
			sfx.call("voice", "hurra")
		elif s == 0:
			sfx.call("voice", "oh"))


# ------------------------------------------------------------ entrada

func _field_input(ev: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed: int = -1   # 1 pulsa, 0 suelta, -1 arrastra
	var rel := Vector2.ZERO
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev
		if st.index != 0:
			return
		pos = st.position
		pressed = 1 if st.pressed else 0
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pos = mb.position
		pressed = 1 if mb.pressed else 0
	elif ev is InputEventScreenDrag:
		var sd: InputEventScreenDrag = ev
		if sd.index != 0:
			return
		pos = sd.position
		rel = sd.relative
	elif ev is InputEventMouseMotion:
		var mm: InputEventMouseMotion = ev
		if not touching:
			return
		pos = mm.position
		rel = mm.relative
	else:
		return
	if pressed == 1:
		touching = true
		touch_pos = pos
		_on_press(pos)
	elif pressed == 0:
		touching = false
	else:
		touch_pos = pos
		_on_drag(pos, rel)
	field.accept_event()


func _on_press(p: Vector2) -> void:
	if phase != 1:
		# en la marcha se puede tocar ya durante la entrada (sin efecto)
		return
	match game:
		"tiro":
			_tiro_shoot(p)
		"marcha":
			_mar_tap(p)
		"limpiar":
			_lim_rub(p, Vector2.ZERO)


func _on_drag(p: Vector2, rel: Vector2) -> void:
	if phase != 1:
		return
	match game:
		"obstaculos":
			g["tx"] = clampf(float(g["tx"]) + rel.x * 1.25, float(g["x0"]) + 40.0, float(g["x1"]) - 40.0)
		"esquivar":
			var tp: Vector2 = g["tp"]
			tp += rel * 1.2
			g["tp"] = _esq_clamp(tp)
		"limpiar":
			_lim_rub(p, rel)


# ------------------------------------------------------------ texturas, sprites y sonido

func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		var p: String = "res://assets/tex/%s.png" % name
		if not ResourceLoader.exists(p):
			p = "res://assets/ui/%s.png" % name
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


func _sheet(base: String) -> Dictionary:
	if not _sheets.has(base):
		var d: Dictionary = {}
		if ResourceLoader.exists(base + ".png") and FileAccess.file_exists(base + ".json"):
			var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
			if typeof(meta) == TYPE_DICTIONARY:
				d = meta
				d["tex"] = load(base + ".png")
		_sheets[base] = d
	return _sheets[base]


## Dibuja el fotograma f de la fila row con los pies en foot y alto h (en píxeles del lienzo)
func _draw_sprite(base: String, row: int, f: int, foot: Vector2, h: float, mod: Color = Color.WHITE, rot: float = 0.0, flip: bool = false) -> void:
	var sh: Dictionary = _sheet(base)
	if sh.is_empty():
		return
	var cols: int = int(sh["cols"])
	var per_row: int = int(sh["frames"]) / maxi(int(sh["rows"]), 1)
	var fi: int = posmod(f, maxi(per_row, 1))
	var idx: int = row * per_row + fi
	var src := Rect2((idx % cols) * float(sh["w"]), (idx / cols) * float(sh["h"]), float(sh["w"]), float(sh["h"]))
	var w: float = h * float(sh["w"]) / float(sh["h"])
	if rot != 0.0 or flip:
		field.draw_set_transform(foot, rot, Vector2(-1.0 if flip else 1.0, 1.0))
		field.draw_texture_rect_region(sh["tex"], Rect2(-w * 0.5, -h, w, h), src, mod)
		field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		field.draw_texture_rect_region(sh["tex"], Rect2(foot.x - w * 0.5, foot.y - h, w, h), src, mod)


## Suelo de textura en mosaico (tile = lado de cada baldosa en el lienzo), desplazado oy
func _draw_floor(name: String, tile: float, oy: float = 0.0, mod: Color = Color.WHITE, rect: Rect2 = Rect2()) -> void:
	var tx: Texture2D = _t(name)
	if tx == null:
		return
	var r: Rect2 = rect if rect.size.x > 0.0 else Rect2(Vector2.ZERO, field.size)
	var k: float = tile / float(tx.get_width())
	var off: float = fposmod(oy, tile)
	field.draw_set_transform(Vector2(r.position.x, r.position.y + off - tile), 0.0, Vector2(k, k))
	field.draw_texture_rect(tx, Rect2(0, 0, r.size.x / k, (r.size.y + tile * 2.0) / k), true, mod)
	field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _snd_play(name: String, db: float = 0.0, pitch: float = 1.0, gap: float = 0.0) -> void:
	if _snd.has(name):
		var now: float = Time.get_ticks_msec() / 1000.0
		if gap > 0.0 and now - float(_last_snd.get(name, -9.0)) < gap:
			return
		_last_snd[name] = now
		for pl in _players:
			var p: AudioStreamPlayer = pl
			if not p.playing:
				p.stream = _snd[name]
				p.volume_db = db
				p.pitch_scale = pitch
				p.play()
				return
		return
	if sfx:
		sfx.call("play", name, db, pitch, gap)


func _voice(name: String) -> void:
	if sfx:
		sfx.call("voice", name)


# ------------------------------------------------------------ partículas y textos

func _burst(p: Vector2, col: Color, n: int, speed: float = 380.0, r: float = 7.0, grav: float = 900.0, life: float = 0.7, kind: int = 0) -> void:
	for i in n:
		var a: float = rng.randf() * TAU
		var sp: float = speed * rng.randf_range(0.35, 1.0)
		parts.append({"p": p, "v": Vector2(cos(a), sin(a)) * sp - Vector2(0, speed * 0.3), "life": life * rng.randf_range(0.6, 1.0),
			"max": life, "col": col, "r": r * rng.randf_range(0.6, 1.3), "grav": grav, "kind": kind, "rot": rng.randf() * TAU})


func _float(text: String, p: Vector2, col: Color, size_px: int = 44) -> void:
	floats.append({"text": tr(text), "p": p, "life": 0.9, "col": col, "size": size_px})


func _step_parts(delta: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q["life"] = float(q["life"]) - delta
		if float(q["life"]) <= 0.0:
			parts.remove_at(i)
			continue
		var v: Vector2 = q["v"]
		v.y += float(q["grav"]) * delta
		v *= 1.0 - minf(delta * 1.5, 0.5)
		q["v"] = v
		q["p"] = (q["p"] as Vector2) + v * delta
		q["rot"] = float(q["rot"]) + delta * 6.0
	for i in range(floats.size() - 1, -1, -1):
		var f: Dictionary = floats[i]
		f["life"] = float(f["life"]) - delta
		f["p"] = (f["p"] as Vector2) + Vector2(0, -90.0 * delta)
		if float(f["life"]) <= 0.0:
			floats.remove_at(i)


func _draw_parts() -> void:
	for q in parts:
		var a: float = clampf(float(q["life"]) / float(q["max"]), 0.0, 1.0)
		var c: Color = q["col"]
		c.a *= a
		var p: Vector2 = q["p"]
		var r: float = float(q["r"])
		match int(q["kind"]):
			0:
				field.draw_circle(p, r, c)
			1:   # astilla de madera / trozo de saco: rectángulo que gira
				field.draw_set_transform(p, float(q["rot"]), Vector2.ONE)
				field.draw_rect(Rect2(-r, -r * 0.35, r * 2.0, r * 0.7), c)
				field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			2:   # burbuja de jabón
				field.draw_arc(p, r, 0.0, TAU, 16, c, 2.0, true)
				field.draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, c.a))
			3:   # destello en estrella
				_star_shape(p, r * (0.6 + 0.6 * a), c)
			4:   # polvo que crece
				field.draw_circle(p, r * (2.0 - a), c)
	for f in floats:
		var a2: float = clampf(float(f["life"]) / 0.4, 0.0, 1.0)
		var sz: int = int(f["size"])
		var txt: String = f["text"]
		var w: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var pos: Vector2 = (f["p"] as Vector2) - Vector2(w * 0.5, 0)
		var col: Color = f["col"]
		col.a = a2
		field.draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 12, Color(Hud.NAVY, a2))
		field.draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _star_shape(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var rr: float = r if i % 2 == 0 else r * 0.28
		var a: float = -PI / 2.0 + i * TAU / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	field.draw_colored_polygon(pts, col)


func _shadow(p: Vector2, rx: float, ry: float, a: float = 0.28) -> void:
	field.draw_set_transform(p, 0.0, Vector2(1.0, ry / rx))
	field.draw_circle(Vector2.ZERO, rx, Color(0, 0, 0, a))
	field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_field() -> void:
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 22.0
	field.draw_set_transform(sh, 0.0, Vector2.ONE)
	match game:
		"tiro":
			_tiro_draw()
		"obstaculos":
			_obs_draw()
		"esquivar":
			_esq_draw()
		"marcha":
			_mar_draw()
		"limpiar":
			_lim_draw()
	_draw_parts()
	# viñeta suave para que el marcador de arriba se lea
	var top_h: float = 170.0 + _safe_top()
	field.draw_rect(Rect2(0, 0, field.size.x, top_h), Color(0.06, 0.09, 0.18, 0.55))
	field.draw_rect(Rect2(0, top_h, field.size.x, 30), Color(0.06, 0.09, 0.18, 0.25))


# ============================================================ 1. GALERÍA DE TIRO
# Dianas de madera que se levantan y se esconden; cartones con un soldadito amigo que no hay
# que tocar. Sube la puntería (daño).

func _tiro_init() -> void:
	g = {"targets": [], "spawn": 0.3, "n": 0, "hits": 0, "bulls": 0, "friends": 0, "shots": [], "sx": field.size.x * 0.5,
		"cool": 0.0, "aim": Vector2(field.size.x * 0.5, field.size.y * 0.4), "recoil": 0.0}


func _tiro_step(delta: float) -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var interval: float = 1.0 - 0.035 * L
	var life: float = 1.75 - 0.07 * L
	g["cool"] = maxf(float(g["cool"]) - delta, 0.0)
	g["recoil"] = maxf(float(g["recoil"]) - delta * 5.0, 0.0)
	if phase == 1 and gt < DUR - 0.6:
		g["spawn"] = float(g["spawn"]) - delta
		if float(g["spawn"]) <= 0.0:
			g["spawn"] = interval * rng.randf_range(0.75, 1.25)
			var friend: bool = rng.randf() < 0.12 + 0.015 * L and int(g["n"]) > 2
			var r: float = 66.0 - 2.2 * L
			# no encima de otra diana
			var pos := Vector2.ZERO
			for tries in 12:
				pos = Vector2(rng.randf_range(90.0, W - 90.0), rng.randf_range(H * 0.24, H * 0.6))
				var ok: bool = true
				for tg in g["targets"]:
					if (tg["p"] as Vector2).distance_to(pos) < 190.0:
						ok = false
				if ok:
					break
			g["targets"].append({"p": pos, "r": r, "t": 0.0, "life": life * (1.2 if friend else 1.0), "friend": friend,
				"hit": false, "fall": 0.0, "slide": rng.randf_range(-1, 1) * (12.0 * maxf(L - 3, 0)) })
			if not friend:
				g["n"] = int(g["n"]) + 1
			_update_score()
	for i in range(g["targets"].size() - 1, -1, -1):
		var tg: Dictionary = g["targets"][i]
		tg["t"] = float(tg["t"]) + delta
		var p: Vector2 = tg["p"]
		p.x = clampf(p.x + float(tg["slide"]) * delta, 80.0, W - 80.0)
		tg["p"] = p
		if bool(tg["hit"]):
			tg["fall"] = float(tg["fall"]) + delta
			if float(tg["fall"]) > 0.6:
				g["targets"].remove_at(i)
		elif float(tg["t"]) > float(tg["life"]) + 0.2:
			g["targets"].remove_at(i)
	for i in range(g["shots"].size() - 1, -1, -1):
		var s: Dictionary = g["shots"][i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			g["shots"].remove_at(i)
	# el tirador se arrima poco a poco hacia donde se dispara
	g["sx"] = lerpf(float(g["sx"]), clampf((g["aim"] as Vector2).x, W * 0.25, W * 0.75), minf(delta * 4.0, 1.0))


## Cuánto asoma la diana (0 escondida, 1 de pie)
func _tiro_up(tg: Dictionary) -> float:
	var t: float = float(tg["t"])
	var life: float = float(tg["life"])
	if bool(tg["hit"]):
		return clampf(1.0 - float(tg["fall"]) / 0.3, 0.0, 1.0)
	if t < 0.15:
		return t / 0.15
	if t > life:
		return clampf(1.0 - (t - life) / 0.2, 0.0, 1.0)
	return 1.0


func _tiro_shoot(p: Vector2) -> void:
	if float(g["cool"]) > 0.0:
		return
	g["cool"] = 0.14
	g["aim"] = p
	g["recoil"] = 1.0
	var H: float = field.size.y
	var from := Vector2(float(g["sx"]) + 14.0, H - 250.0)
	g["shots"].append({"a": from, "b": p, "life": 0.09})
	_snd_play("pew", -8.0, rng.randf_range(0.9, 1.1))
	# la diana más cercana (de delante a atrás) que esté de pie bajo el dedo
	var best_i: int = -1
	var best_d: float = INF
	for i in g["targets"].size():
		var tg: Dictionary = g["targets"][i]
		if bool(tg["hit"]) or _tiro_up(tg) < 0.6:
			continue
		var c: Vector2 = (tg["p"] as Vector2) + Vector2(0, -float(tg["r"]) - 40.0)
		var d: float = c.distance_to(p)
		if d < float(tg["r"]) * 1.12 and d < best_d:
			best_d = d
			best_i = i
	if best_i < 0:
		_burst(p, Color(0.78, 0.68, 0.5, 0.8), 6, 140.0, 8.0, 300.0, 0.45, 4)
		_snd_play("clac", -10.0, 0.8)
		return
	var hit: Dictionary = g["targets"][best_i]
	hit["hit"] = true
	var c2: Vector2 = (hit["p"] as Vector2) + Vector2(0, -float(hit["r"]) - 40.0)
	if bool(hit["friend"]):
		g["friends"] = int(g["friends"]) + 1
		g["hits"] = maxi(int(g["hits"]) - 1, 0)
		_float("¡ES UN AMIGO! -1", c2 + Vector2(0, -40), Hud.C_LOSS, 42)
		_voice("oh")
		shake = 0.35
		_burst(c2, Color("#3FBF3F"), 14, 380.0, 9.0, 900.0, 0.7, 1)
	else:
		var bull: bool = best_d < float(hit["r"]) * 0.3
		g["hits"] = int(g["hits"]) + 1
		if bull:
			g["bulls"] = int(g["bulls"]) + 1
			_float("¡DIANA!", c2 + Vector2(0, -50), Hud.C_YELLOW, 52)
			_burst(c2, Color("#FFE23B"), 8, 300.0, 16.0, 0.0, 0.5, 3)
		else:
			_float("+1", c2 + Vector2(0, -40), Hud.C_GAIN, 44)
		_burst(c2, Color("#C98B4E"), 16, 460.0, 10.0, 1100.0, 0.8, 1)
		_burst(c2, Color("#F4EFE6"), 8, 360.0, 7.0, 1100.0, 0.6, 1)
		_snd_play("entreno_diana", -4.0, rng.randf_range(0.95, 1.08))
	_update_score()


func _tiro_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	# campo de tiro: césped al fondo, talud de tierra con tablones y grava delante
	_draw_floor("cesped", 300.0, 0.0, Color(0.85, 0.95, 0.8))
	var bank := Rect2(0, H * 0.12, W, H * 0.09)
	_draw_floor("arena", 260.0, 0.0, Color(0.78, 0.62, 0.45), bank)
	_draw_floor("madera_refugio", 160.0, 0.0, Color(0.95, 0.9, 0.85), Rect2(0, H * 0.12, W, H * 0.04))
	field.draw_rect(Rect2(0, H * 0.21, W, 14), Color(0, 0, 0, 0.18))
	# carriles marcados con cal
	for i in 5:
		var x: float = W * (0.1 + 0.2 * i)
		field.draw_line(Vector2(x, H * 0.22), Vector2(W * 0.5 + (x - W * 0.5) * 1.6, H * 0.8), Color(1, 1, 1, 0.22), 5.0, true)
	# dianas de atrás adelante
	var ts: Array = (g["targets"] as Array).duplicate()
	ts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["p"] as Vector2).y < (b["p"] as Vector2).y)
	for tg in ts:
		_tiro_target(tg)
	# parapeto de sacos terreros y el tirador
	var py: float = H - 200.0
	_draw_floor("grava", 220.0, 0.0, Color(0.9, 0.9, 0.88), Rect2(0, py, W, H - py))
	_sandbags(Rect2(0, py - 46.0, W, 70.0), 9)
	for s in g["shots"]:
		var a: Vector2 = s["a"]
		var b: Vector2 = s["b"]
		field.draw_line(a, b, Color(1.0, 0.95, 0.6, 0.9), 6.0, true)
		field.draw_line(a, b, Color(1, 1, 1, 0.9), 2.0, true)
		field.draw_circle(a, 22.0, Color(1.0, 0.85, 0.3, 0.85))
	var sx: float = float(g["sx"])
	_shadow(Vector2(sx, H - 70.0), 70.0, 22.0)
	_draw_sprite("res://assets/toon/soldado_run", 1, int(gt * 12.0) % 2 if float(g["recoil"]) > 0.3 else 0, Vector2(sx, H - 60.0 + float(g["recoil"]) * 8.0), 250.0)
	# punto de mira donde se tocó
	var aim: Vector2 = g["aim"]
	field.draw_arc(aim, 34.0, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 4.0, true)
	field.draw_line(aim - Vector2(48, 0), aim - Vector2(20, 0), Color(1, 1, 1, 0.55), 4.0)
	field.draw_line(aim + Vector2(48, 0), aim + Vector2(20, 0), Color(1, 1, 1, 0.55), 4.0)


func _tiro_target(tg: Dictionary) -> void:
	var up: float = _tiro_up(tg)
	if up <= 0.01:
		return
	var p: Vector2 = tg["p"]
	var r: float = float(tg["r"])
	# palo, sombra y la diana, que se levanta abatiéndose (escala vertical)
	_shadow(p + Vector2(0, 6), r * 0.8, r * 0.22, 0.25)
	field.draw_rect(Rect2(p.x - 7, p.y - 46.0 * up, 14, 46.0 * up), Color("#7A4E2A"))
	field.draw_rect(Rect2(p.x - 7, p.y - 46.0 * up, 5, 46.0 * up), Color("#9C6A3C"))
	var c := Vector2(p.x, p.y - 40.0 - r * up)
	var rot: float = 0.0
	if bool(tg["hit"]):
		rot = float(tg["fall"]) * 3.0
	field.draw_set_transform(c, rot, Vector2(1.0, up))
	if bool(tg["friend"]):
		# cartón con un soldadito amigo pintado y marco azul
		var rr := Rect2(-r * 0.85, -r * 1.05, r * 1.7, r * 2.1)
		field.draw_rect(rr.grow(6), Color("#1B2A4A"))
		field.draw_rect(rr, Color("#DCE8F5"))
		field.draw_rect(rr.grow(-6), Color("#2FA8FF"), false, 6.0)
		var ic: Texture2D = _t("icon_soldado")
		if ic:
			field.draw_texture_rect(ic, Rect2(-r * 0.8, -r * 0.95, r * 1.6, r * 1.6), false)
		field.draw_string(_font, Vector2(-r * 0.8, r * 0.95), tr("AMIGO"), HORIZONTAL_ALIGNMENT_CENTER, r * 1.6, int(r * 0.42), Color("#1B2A4A"))
	else:
		field.draw_circle(Vector2(4, 6), r, Color(0, 0, 0, 0.25))
		var cols: Array = [Color("#F6F1E4"), Color("#E8344E"), Color("#F6F1E4"), Color("#E8344E"), Color("#1B2A4A")]
		for i in 5:
			field.draw_circle(Vector2.ZERO, r * (1.0 - i * 0.19), cols[i])
		field.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color("#1B2A4A"), 5.0, true)
		field.draw_circle(Vector2(-r * 0.35, -r * 0.4), r * 0.16, Color(1, 1, 1, 0.35))
		# aviso de que se va a esconder: anillo que se acaba
		if not bool(tg["hit"]):
			var left: float = clampf(1.0 - float(tg["t"]) / float(tg["life"]), 0.0, 1.0)
			field.draw_arc(Vector2.ZERO, r + 10.0, -PI / 2.0, -PI / 2.0 + TAU * left, 40, Color(1, 0.9, 0.3, 0.9), 6.0, true)
	field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Fila de sacos terreros de arpillera
func _sandbags(r: Rect2, n: int, mod: Color = Color.WHITE) -> void:
	var tx: Texture2D = _t("arpillera")
	var w: float = r.size.x / float(n)
	for row in 2:
		for i in n + 1:
			var x: float = r.position.x + i * w - (w * 0.5 if row == 1 else 0.0)
			var y: float = r.position.y + (r.size.y * 0.45 if row == 1 else 0.0)
			var rr := Rect2(x + 3, y, w - 6, r.size.y * 0.55)
			_round_tex(rr, tx, Color(0.95, 0.85, 0.65) * mod if row == 0 else Color(0.85, 0.75, 0.56) * mod)


## Rectángulo redondeado relleno de textura (saco, rueda...) con borde de tinta
func _round_tex(r: Rect2, tx: Texture2D, mod: Color) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var rad: float = minf(r.size.x, r.size.y) * 0.45
	var c: Vector2 = r.get_center()
	var hx: float = r.size.x * 0.5 - rad
	var hy: float = r.size.y * 0.5 - rad
	for q in 4:
		var cc: Vector2 = c + Vector2(hx if q == 0 or q == 3 else -hx, hy if q < 2 else -hy)
		for s in 7:
			var a: float = q * PI / 2.0 + s * (PI / 2.0) / 6.0
			var p: Vector2 = cc + Vector2(cos(a), sin(a)) * rad
			pts.append(p)
			uvs.append((p - r.position) / 256.0)
	var outl := PackedVector2Array(pts)
	outl.append(pts[0])
	field.draw_colored_polygon(_offset(pts, Vector2(0, 5)), Color(0, 0, 0, 0.25))
	if tx:
		field.draw_colored_polygon(pts, mod, uvs, tx)
	else:
		field.draw_colored_polygon(pts, mod)
	field.draw_polyline(outl, Color(0.15, 0.12, 0.1, 0.8), 3.0, true)
	# brillo arriba
	field.draw_line(r.position + Vector2(rad, 6), Vector2(r.end.x - rad, r.position.y + 6), Color(1, 1, 1, 0.22), 4.0, true)


func _offset(pts: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + o)
	return out


# ============================================================ 2. PISTA DE OBSTÁCULOS
# El soldado corre hacia arriba; filas de sacos, alambre de espino y ruedas con un hueco.
# Sube la agilidad (velocidad de lado).

func _obs_init() -> void:
	var W: float = field.size.x
	g = {"x0": 70.0, "x1": W - 70.0, "x": W * 0.5, "tx": W * 0.5, "scroll": 0.0, "rowsl": [], "next": 700.0,
		"rows": 0, "ok": 0, "stumble": 0.0, "last_gap": W * 0.5, "streak": 0}


func _obs_speed() -> float:
	return 470.0 + 26.0 * L


func _obs_step(delta: float) -> void:
	var H: float = field.size.y
	var sy: float = H * 0.74
	var moving: bool = phase == 1
	var sp: float = _obs_speed() * (0.35 if float(g["stumble"]) > 0.0 else 1.0)
	g["stumble"] = maxf(float(g["stumble"]) - delta, 0.0)
	# el soldado va hacia el dedo con velocidad de lado limitada
	var x: float = float(g["x"])
	var maxv: float = 1150.0
	x = move_toward(x, float(g["tx"]), maxv * delta)
	g["x"] = x
	if not moving:
		return
	g["scroll"] = float(g["scroll"]) + sp * delta
	var scroll: float = g["scroll"]
	# nuevas filas por arriba
	var gap_w: float = 235.0 - 8.5 * L
	var spacing: float = 560.0 - 6.0 * L
	while float(g["next"]) < scroll + H and gt < DUR - (H * 0.74) / _obs_speed() - 0.3:
		var wy: float = float(g["next"])
		var x0: float = float(g["x0"]) + gap_w * 0.5 + 10.0
		var x1: float = float(g["x1"]) - gap_w * 0.5 - 10.0
		var shift: float = 220.0 + 22.0 * L
		var gc: float = clampf(float(g["last_gap"]) + rng.randf_range(-shift, shift), x0, x1)
		if absf(gc - float(g["last_gap"])) < 90.0:
			gc = clampf(gc + (180.0 if gc < field.size.x * 0.5 else -180.0), x0, x1)
		g["last_gap"] = gc
		var kinds: Array = ["sacos", "alambre", "ruedas"]
		if L >= 4:
			kinds.append("troncos")
		g["rowsl"].append({"wy": wy, "gap": gc, "gw": gap_w, "kind": kinds[rng.randi() % kinds.size()], "done": false, "broken": -1.0})
		g["next"] = wy + spacing * rng.randf_range(0.85, 1.15)
	for i in range(g["rowsl"].size() - 1, -1, -1):
		var r: Dictionary = g["rowsl"][i]
		var y: float = sy - (float(r["wy"]) - scroll)   # posición en pantalla
		if not bool(r["done"]) and y >= sy - 10.0:
			r["done"] = true
			g["rows"] = int(g["rows"]) + 1
			var half: float = float(r["gw"]) * 0.5 - 30.0
			if absf(x - float(r["gap"])) <= half:
				g["ok"] = int(g["ok"]) + 1
				g["streak"] = int(g["streak"]) + 1
				_float("¡LIMPIO!" if int(g["streak"]) % 5 == 0 else "+1", Vector2(x, sy - 260.0), Hud.C_GAIN, 50 if int(g["streak"]) % 5 == 0 else 40)
				if int(g["streak"]) % 5 == 0:
					_voice("hurra")
				_snd_play("pop", -10.0, 1.3)
			else:
				g["streak"] = 0
				r["broken"] = x
				g["stumble"] = 0.55
				shake = 0.5
				_float("¡PLAF!", Vector2(x, sy - 260.0), Hud.C_LOSS, 52)
				_voice("oh")
				_snd_play("thud", -2.0)
				var col: Color = {"sacos": Color("#C9A877"), "alambre": Color("#8A8F96"), "ruedas": Color("#2B2B2B"), "troncos": Color("#8B5A2B")}[r["kind"]]
				_burst(Vector2(x, sy - 30.0), col, 18, 480.0, 10.0, 1000.0, 0.8, 1)
				_burst(Vector2(x, sy), Color(0.85, 0.75, 0.55, 0.6), 8, 200.0, 14.0, 0.0, 0.6, 4)
			_update_score()
		if y > field.size.y + 200.0:
			g["rowsl"].remove_at(i)


func _obs_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var scroll: float = float(g["scroll"])
	var sy: float = H * 0.74
	# hierba a los lados y camino de tierra que baja
	_draw_floor("cesped", 300.0, scroll, Color(0.9, 1.0, 0.85))
	var x0: float = float(g["x0"])
	var x1: float = float(g["x1"])
	_draw_floor("arena_camino", 340.0, scroll, Color(1.0, 0.92, 0.82), Rect2(x0, 0, x1 - x0, H))
	field.draw_rect(Rect2(x0 - 8, 0, 10, H), Color(0, 0, 0, 0.18))
	field.draw_rect(Rect2(x1 - 2, 0, 10, H), Color(0, 0, 0, 0.18))
	# banderines del borde cada 300 px
	var off: float = fposmod(scroll, 300.0)
	for k in int(H / 300.0) + 2:
		var y: float = -300.0 + off + k * 300.0
		for side in 2:
			var px: float = x0 - 30.0 if side == 0 else x1 + 30.0
			field.draw_line(Vector2(px, y), Vector2(px, y - 70.0), Color("#5A4632"), 5.0)
			var fl := PackedVector2Array([Vector2(px, y - 70.0), Vector2(px + (24.0 if side == 0 else -24.0), y - 60.0), Vector2(px, y - 50.0)])
			field.draw_colored_polygon(fl, Hud.C_RED if k % 2 == 0 else Hud.C_YELLOW)
	for r in g["rowsl"]:
		_obs_row(r, sy - (float(r["wy"]) - scroll))
	# soldado corriendo (tropieza dando vueltas si choca)
	var x: float = float(g["x"])
	var st: float = float(g["stumble"])
	_shadow(Vector2(x, sy + 8.0), 52.0, 18.0)
	var lean: float = clampf((float(g["tx"]) - x) / 300.0, -0.25, 0.25)
	_draw_sprite("res://assets/toon/soldado_run", 0, int(gt * 14.0), Vector2(x, sy + 12.0), 200.0, Color(1, 0.8, 0.8) if st > 0.0 else Color.WHITE, lean + (sin(st * 30.0) * 0.4 if st > 0.0 else 0.0))


func _obs_row(r: Dictionary, y: float) -> void:
	if y < -120.0 or y > field.size.y + 120.0:
		return
	var x0: float = float(g["x0"])
	var x1: float = float(g["x1"])
	var gc: float = float(r["gap"])
	var gw: float = float(r["gw"])
	var segs: Array = [[x0, gc - gw * 0.5], [gc + gw * 0.5, x1]]
	var br: float = float(r["broken"])
	# flechas pintadas en el suelo que señalan el hueco
	var arr := PackedVector2Array([Vector2(gc - 26, y + 60), Vector2(gc + 26, y + 60), Vector2(gc, y + 22)])
	field.draw_colored_polygon(arr, Color(1, 1, 1, 0.35))
	for s in segs:
		var a: float = s[0]
		var b: float = s[1]
		if b - a < 8.0:
			continue
		match String(r["kind"]):
			"sacos":
				var n: int = maxi(int((b - a) / 74.0), 1)
				var w: float = (b - a) / n
				for i in n:
					var cx: float = a + (i + 0.5) * w
					if br > -1.0 and absf(cx - br) < 70.0:
						continue
					_round_tex(Rect2(a + i * w + 2, y - 30.0, w - 4, 44.0), _t("arpillera"), Color(0.95, 0.85, 0.65))
					if i % 2 == 0:
						_round_tex(Rect2(a + i * w + w * 0.25, y - 62.0, w * 0.9, 40.0), _t("arpillera"), Color(0.88, 0.78, 0.58))
			"alambre":
				for px in [a + 8.0, b - 8.0]:
					field.draw_rect(Rect2(px - 6, y - 70.0, 12, 80.0), Color("#6B4A2B"))
				for k in 3:
					var yy: float = y - 18.0 - k * 22.0
					var pts := PackedVector2Array()
					var steps: int = maxi(int((b - a) / 14.0), 2)
					for i in steps + 1:
						var px2: float = lerpf(a, b, float(i) / steps)
						if br > -1.0 and absf(px2 - br) < 60.0:
							if pts.size() > 1:
								field.draw_polyline(pts, Color("#9AA3AD"), 3.0, true)
							pts = PackedVector2Array()
							continue
						pts.append(Vector2(px2, yy + sin(i * 1.7 + k) * 5.0))
						if i % 3 == 0:
							field.draw_line(Vector2(px2 - 6, yy - 6), Vector2(px2 + 6, yy + 6), Color("#C9D0D8"), 2.5)
							field.draw_line(Vector2(px2 + 6, yy - 6), Vector2(px2 - 6, yy + 6), Color("#C9D0D8"), 2.5)
					if pts.size() > 1:
						field.draw_polyline(pts, Color("#9AA3AD"), 3.0, true)
			"ruedas":
				var n2: int = maxi(int((b - a) / 66.0), 1)
				var w2: float = (b - a) / n2
				for i in n2:
					var c := Vector2(a + (i + 0.5) * w2, y - 16.0)
					if br > -1.0 and absf(c.x - br) < 60.0:
						continue
					_shadow(c + Vector2(0, 22), w2 * 0.45, 10.0, 0.3)
					field.draw_circle(c, w2 * 0.48, Color("#1E1E22"))
					field.draw_arc(c, w2 * 0.42, 0.0, TAU, 28, Color("#3A3A40"), 6.0, true)
					field.draw_circle(c, w2 * 0.22, Color("#6E5A44"))
					field.draw_arc(c, w2 * 0.48, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.25), 4.0, true)
			"troncos":
				if br > -1.0 and br > a and br < b:
					continue
				var rr := Rect2(a, y - 34.0, b - a, 46.0)
				_round_tex(rr, _t("madera"), Color(0.75, 0.55, 0.38))
				for k in int((b - a) / 90.0):
					field.draw_arc(Vector2(a + 45 + k * 90, y - 11), 10.0, 0.0, TAU, 12, Color(0.35, 0.22, 0.12, 0.6), 3.0, true)


# ============================================================ 3. ESQUIVA PELUCHES
# Peluches de trapo que cargan desde arriba, sacos que caen (con su sombra de aviso) y, desde
# el nivel 4, conejos de trapo que cruzan rodando. Sube los reflejos (menos bajas).

func _esq_init() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var p := Vector2(W * 0.5, H * 0.78)
	g = {"p": p, "tp": p, "lives": ESQ_LIVES, "inv": 0.0, "dodged": 0, "dummies": [], "sacks": [], "rolls": [],
		"sp_d": 0.6, "sp_s": 3.0, "sp_r": 6.0, "face": 1.0}


func _esq_clamp(p: Vector2) -> Vector2:
	var W: float = field.size.x
	var H: float = field.size.y
	return Vector2(clampf(p.x, 60.0, W - 60.0), clampf(p.y, H * 0.42, H - 110.0 - _safe_bottom()))


func _esq_step(delta: float) -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var p: Vector2 = g["p"]
	var np: Vector2 = p.move_toward(g["tp"], 1500.0 * delta)
	if absf(np.x - p.x) > 1.0:
		g["face"] = signf(np.x - p.x)
	g["moving"] = np.distance_to(p) > 0.5
	p = np
	g["p"] = p
	g["inv"] = maxf(float(g["inv"]) - delta, 0.0)
	if phase != 1:
		return
	var spawning: bool = gt < DUR - 1.2
	# peluches de trapo que cargan hacia abajo
	g["sp_d"] = float(g["sp_d"]) - delta
	if spawning and float(g["sp_d"]) <= 0.0:
		g["sp_d"] = (1.4 - 0.065 * L) * rng.randf_range(0.7, 1.2)
		var x: float = rng.randf_range(70.0, W - 70.0)
		if rng.randf() < 0.45:
			x = clampf(p.x + rng.randf_range(-120.0, 120.0), 70.0, W - 70.0)
		g["dummies"].append({"p": Vector2(x, -60.0), "v": 360.0 + 24.0 * L + rng.randf_range(-40.0, 60.0),
			"home": 0.12 + 0.05 * L, "kind": "oso" if rng.randf() < 0.65 else "conejo", "t": rng.randf() * 3.0})
	# sacos que caen: sombra que crece y golpe
	g["sp_s"] = float(g["sp_s"]) - delta
	if spawning and float(g["sp_s"]) <= 0.0:
		g["sp_s"] = (2.3 - 0.11 * L) * rng.randf_range(0.8, 1.2)
		var at: Vector2 = _esq_clamp(p + Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-120.0, 120.0)))
		g["sacks"].append({"p": at, "t": 0.0, "fall": 1.05 - 0.04 * L, "r": 78.0})
	# conejos que cruzan rodando de lado (nivel 4 en adelante)
	if L >= 4:
		g["sp_r"] = float(g["sp_r"]) - delta
		if spawning and float(g["sp_r"]) <= 0.0:
			g["sp_r"] = (4.5 - 0.2 * L) * rng.randf_range(0.8, 1.2)
			var left: bool = rng.randf() < 0.5
			g["rolls"].append({"p": Vector2(-80.0 if left else W + 80.0, clampf(p.y + rng.randf_range(-60.0, 60.0), H * 0.45, H - 140.0)),
				"vx": (520.0 + 20.0 * L) * (1.0 if left else -1.0), "rot": 0.0})
	var hit: bool = false
	for i in range(g["dummies"].size() - 1, -1, -1):
		var d: Dictionary = g["dummies"][i]
		var dp: Vector2 = d["p"]
		dp.y += float(d["v"]) * delta
		if dp.y < p.y - 120.0:
			dp.x = move_toward(dp.x, p.x, float(d["home"]) * 260.0 * delta)
		d["p"] = dp
		d["t"] = float(d["t"]) + delta
		if dp.distance_to(p + Vector2(0, -10)) < 72.0 and not bool(d.get("hit", false)):
			d["hit"] = true
			hit = true
		if dp.y > H + 120.0:
			if not bool(d.get("hit", false)):
				g["dodged"] = int(g["dodged"]) + 1
				_update_score()
			g["dummies"].remove_at(i)
	for i in range(g["sacks"].size() - 1, -1, -1):
		var s: Dictionary = g["sacks"][i]
		s["t"] = float(s["t"]) + delta
		if float(s["t"]) >= float(s["fall"]) and not bool(s.get("landed", false)):
			s["landed"] = true
			_snd_play("thud", -4.0, 0.9)
			_burst(s["p"], Color(0.85, 0.75, 0.55, 0.7), 12, 300.0, 16.0, 0.0, 0.7, 4)
			shake = maxf(shake, 0.2)
			if (s["p"] as Vector2).distance_to(p) < float(s["r"]) + 20.0:
				hit = true
			else:
				g["dodged"] = int(g["dodged"]) + 1
				_update_score()
		if float(s["t"]) > float(s["fall"]) + 0.8:
			g["sacks"].remove_at(i)
	for i in range(g["rolls"].size() - 1, -1, -1):
		var ro: Dictionary = g["rolls"][i]
		var rp: Vector2 = ro["p"]
		rp.x += float(ro["vx"]) * delta
		ro["p"] = rp
		ro["rot"] = float(ro["rot"]) + float(ro["vx"]) * delta * 0.02
		if rp.distance_to(p + Vector2(0, -10)) < 70.0 and not bool(ro.get("hit", false)):
			ro["hit"] = true
			hit = true
		if rp.x < -160.0 or rp.x > W + 160.0:
			if not bool(ro.get("hit", false)):
				g["dodged"] = int(g["dodged"]) + 1
				_update_score()
			g["rolls"].remove_at(i)
	if hit and float(g["inv"]) <= 0.0:
		g["lives"] = int(g["lives"]) - 1
		g["inv"] = 1.3
		shake = 0.6
		_voice("dolor" if int(g["lives"]) <= 1 else "oh")
		_snd_play("squelch", -2.0)
		_burst(p + Vector2(0, -60), Color("#FFE23B"), 6, 260.0, 14.0, 0.0, 0.5, 3)
		_float("¡AY!", p + Vector2(0, -200), Hud.C_LOSS, 52)
		_update_score()
		if int(g["lives"]) <= 0:
			_finish()


func _esq_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	# patio de hormigón con el círculo de entrenamiento pintado
	_draw_floor("hormigon", 260.0, 0.0, Color(0.95, 0.93, 0.88))
	field.draw_arc(Vector2(W * 0.5, H * 0.66), W * 0.4, 0.0, TAU, 64, Color(1.0, 0.85, 0.2, 0.55), 10.0, true)
	field.draw_line(Vector2(0, H * 0.42), Vector2(W, H * 0.42), Color(1, 1, 1, 0.5), 6.0)
	_sandbags(Rect2(-20, H * 0.2, 150, 50), 2)
	_sandbags(Rect2(W - 130, H * 0.26, 150, 50), 2)
	# sombras de aviso de los sacos que caen
	for s in g["sacks"]:
		var k: float = clampf(float(s["t"]) / float(s["fall"]), 0.0, 1.0)
		var sp: Vector2 = s["p"]
		if not bool(s.get("landed", false)):
			field.draw_arc(sp, float(s["r"]), 0.0, TAU, 40, Color(0.9, 0.1, 0.1, 0.5 + 0.4 * k), 5.0, true)
			_shadow(sp, float(s["r"]) * (0.3 + 0.7 * k), float(s["r"]) * 0.45 * (0.3 + 0.7 * k), 0.35)
			var y: float = lerpf(-120.0, sp.y, k * k)
			_round_tex(Rect2(sp.x - 46, y - 70, 92, 66), _t("arpillera"), Color(0.95, 0.85, 0.65))
		else:
			var a: float = clampf(1.0 - (float(s["t"]) - float(s["fall"])) / 0.8, 0.0, 1.0)
			_round_tex(Rect2(sp.x - 50, sp.y - 30, 100, 50), _t("arpillera"), Color(0.95, 0.85, 0.65, a))
	var p: Vector2 = g["p"]
	var blink: bool = float(g["inv"]) > 0.0 and int(gt * 14.0) % 2 == 0
	_shadow(p + Vector2(0, 4), 54.0, 18.0)
	if not blink:
		_draw_sprite("res://assets/toon/soldado_run", 0, int(gt * 14.0) if bool(g.get("moving", false)) else 0, p + Vector2(0, 14), 190.0)
	for ro in g["rolls"]:
		var rp: Vector2 = ro["p"]
		_shadow(rp + Vector2(0, 40), 58.0, 16.0)
		_draw_sprite("res://assets/ui/entreno_trapo_conejo", 0, 0, rp + Vector2(0, 70), 150.0, Color.WHITE, float(ro["rot"]))
	for d in g["dummies"]:
		var dp: Vector2 = d["p"]
		var h: float = 170.0 if String(d["kind"]) == "oso" else 160.0
		_shadow(dp + Vector2(0, 6), 60.0, 18.0)
		_draw_sprite("res://assets/ui/entreno_trapo_" + String(d["kind"]), 0, int(float(d["t"]) * 12.0), dp + Vector2(0, 20), h)


# ============================================================ 4. MARCHA AL COMPÁS
# El pelotón marcha con una marcha militar (tools/gen_audio_entreno.py); las botas bajan por
# dos carriles y hay que tocar izquierda o derecha al llegar a la raya. Sube el ritmo (cadencia).

func _mar_init() -> void:
	var beat: float = 60.0 / BPM
	var notes: Array = []
	var crng := RandomNumberGenerator.new()
	crng.seed = 1000 + L
	for b in BEATS:
		var t: float = (COUNT_IN + b) * beat
		var lane: int = b % 2   # izquierda en los tiempos impares... izquierda, derecha
		# descanso al final de cada frase en los niveles bajos
		if L < 3 and b % 8 == 7:
			continue
		if L >= 6 and crng.randf() < 0.12 + 0.02 * L:
			lane = 1 - lane
		notes.append({"t": t, "lane": lane, "res": -1})
		# corcheas: un toque más a contratiempo
		if L >= 2 and b < BEATS - 1 and crng.randf() < 0.05 * L and b % 8 != 7:
			notes.append({"t": t + beat * 0.5, "lane": 1 - lane, "res": -1})
	g = {"notes": notes, "perfect": 0, "good": 0, "miss": 0, "score": 0.0, "count": 0, "flash": [0.0, 0.0],
		"stumble": {}, "started": false, "dur": (COUNT_IN + BEATS) * beat + 1.2, "judge": "", "judge_t": 0.0, "combo": 0}
	how_lbl.text = String(_gdef("marcha")["how"])
	cd = 1.2   # un momento para leer, luego entra la baqueta


func _song_time() -> float:
	if not _music.playing:
		return float(g.get("song_end", -10.0))
	var t: float = _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return t


## Lee las instrucciones, arranca la música y cuenta 4-3-2-1 con la baqueta
func _mar_countin() -> void:
	if not bool(g["started"]):
		cd -= get_process_delta_time()
		if cd <= 0.0:
			g["started"] = true
			if _music.stream:
				_music.play()
			else:
				phase = 1
		return
	var beat: float = 60.0 / BPM
	var st: float = _song_time()
	var n: int = int(floor(st / beat))
	if n >= 0 and n < COUNT_IN and n >= int(g["count"]):
		g["count"] = n + 1
		_pop_big(["¡UN!", "¡DOS!", "¡UN!", "¡DOS!"][n] if n < 4 else "")
	if st >= COUNT_IN * beat - NOTE_FALL - 0.05 or not _music.playing:
		phase = 1
		how_box.visible = false
		gt = maxf(st, 0.0)


func _mar_step(delta: float) -> void:
	for i in 2:
		g["flash"][i] = maxf(float(g["flash"][i]) - delta * 4.0, 0.0)
	g["judge_t"] = maxf(float(g["judge_t"]) - delta, 0.0)
	var st_d: Dictionary = g["stumble"]
	for k in st_d.keys():
		st_d[k] = float(st_d[k]) - delta
		if float(st_d[k]) <= 0.0:
			st_d.erase(k)
	if phase == 0:
		return
	var st: float = _song_time()
	if _music.playing:
		gt = st
	elif phase == 1:
		gt += 0.0
	if phase == 1:
		# las botas que pasan de largo son fallos
		for n in g["notes"]:
			if int(n["res"]) < 0 and st > float(n["t"]) + WIN_GOOD:
				n["res"] = 0
				g["miss"] = int(g["miss"]) + 1
				g["combo"] = 0
				_mar_judge("FALLO", Hud.C_LOSS)
				g["stumble"][rng.randi() % 8] = 0.5
				_update_score()
		if not _music.playing and st > 0.0 and bool(g["started"]):
			_finish()
		elif _music.playing and st >= float(g["dur"]) - 0.2:
			g["song_end"] = st
			_finish()


func _mar_tap(p: Vector2) -> void:
	var lane: int = 0 if p.x < field.size.x * 0.5 else 1
	g["flash"][lane] = 1.0
	var st: float = _song_time()
	var best_n: Dictionary = {}
	var best_d: float = INF
	for n in g["notes"]:
		if int(n["res"]) >= 0 or int(n["lane"]) != lane:
			continue
		var d: float = absf(st - float(n["t"]))
		if d < best_d:
			best_d = d
			best_n = n
	if best_n.is_empty() or best_d > WIN_GOOD:
		_snd_play("entreno_pisada", -14.0, 0.8)
		return
	_snd_play("entreno_pisada", -3.0, rng.randf_range(0.95, 1.05))
	g["combo"] = int(g["combo"]) + 1
	if best_d <= WIN_PERFECT:
		best_n["res"] = 2
		g["perfect"] = int(g["perfect"]) + 1
		_mar_judge("¡PERFECTO!", Hud.C_YELLOW)
	else:
		best_n["res"] = 1
		g["good"] = int(g["good"]) + 1
		_mar_judge("BIEN", Hud.C_GAIN)
	if int(g["combo"]) > 0 and int(g["combo"]) % 16 == 0:
		_voice("hurra")
		_float(tr("¡%d SEGUIDOS!") % int(g["combo"]), Vector2(field.size.x * 0.5, field.size.y * 0.32), Hud.C_CYAN, 50)
	var hx: float = field.size.x * (0.25 if lane == 0 else 0.75)
	_burst(Vector2(hx, _mar_line()), Color(1.0, 0.9, 0.4), 6, 260.0, 12.0, 0.0, 0.4, 3)
	_update_score()


func _mar_judge(text: String, col: Color) -> void:
	g["judge"] = tr(text)
	g["judge_col"] = col
	g["judge_t"] = 0.45


func _mar_line() -> float:
	return field.size.y - 230.0 - _safe_bottom()


func _mar_acc() -> float:
	var notes: Array = g.get("notes", [])
	if notes.is_empty():
		return 0.0
	var s: float = float(g.get("perfect", 0)) + 0.6 * float(g.get("good", 0))
	return s / float(notes.size())


func _mar_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var beat: float = 60.0 / BPM
	var st: float = _song_time() if bool(g.get("started", false)) else -1.0
	var march_on: bool = st >= COUNT_IN * beat and st < float(g["dur"]) - 1.0
	# patio de asfalto que avanza al paso del pelotón (un paso de 90 px por tiempo)
	var walk: float = maxf(st - COUNT_IN * beat, 0.0) / beat * 90.0 if march_on else 0.0
	_draw_floor("asfalto", 320.0, walk, Color(0.8, 0.82, 0.88))
	for k in int(H / 240.0) + 2:
		var y: float = fposmod(walk, 240.0) - 240.0 + k * 240.0
		field.draw_rect(Rect2(W * 0.5 - 6, y, 12, 120), Color(1, 1, 1, 0.55))
	field.draw_rect(Rect2(40, 0, 10, H), Color(1, 0.85, 0.2, 0.6))
	field.draw_rect(Rect2(W - 50, 0, 10, H), Color(1, 0.85, 0.2, 0.6))
	# el pelotón: 2 columnas de 4, cada uno con su paso; los que fallan dan un traspiés
	var beat_ph: float = fposmod(st / beat, 2.0) if march_on else 0.0
	for i in 8:
		var col: int = i % 2
		var row: int = i / 2
		var x: float = W * (0.36 if col == 0 else 0.64)
		var y: float = H * 0.30 + row * 120.0
		var stum: float = float(g["stumble"].get(i, 0.0))
		var f: int = int(beat_ph * 6.0) if march_on else 0
		var bob: float = absf(sin(beat_ph * PI)) * 8.0 if march_on else 0.0
		_shadow(Vector2(x, y + 2), 42.0, 13.0)
		_draw_sprite("res://assets/toon/soldado_run", 0, f, Vector2(x, y + 8 - bob), 150.0, Color(1, 0.75, 0.75) if stum > 0.0 else Color.WHITE, sin(stum * 40.0) * 0.3 if stum > 0.0 else 0.0)
	# sargento delante, de espaldas, marcando el paso
	_draw_sprite("res://assets/toon/sargento_run", 0, int(beat_ph * 6.0) if march_on else 0, Vector2(W * 0.5, H * 0.3 - 110.0), 160.0)
	# carriles de las botas
	var line_y: float = _mar_line()
	var lanes := [W * 0.25, W * 0.75]
	for i in 2:
		var lx: float = lanes[i]
		field.draw_rect(Rect2(lx - 120, line_y - 900, 240, 1000), Color(0.08, 0.1, 0.2, 0.28))
		var fl: float = float(g["flash"][i])
		field.draw_circle(Vector2(lx, line_y), 82.0, Color(0.1, 0.14, 0.28, 0.85))
		field.draw_arc(Vector2(lx, line_y), 82.0, 0.0, TAU, 48, Color(1, 1, 1, 0.8 + 0.2 * fl), 8.0 + 6.0 * fl, true)
		if fl > 0.0:
			field.draw_circle(Vector2(lx, line_y), 82.0 * (1.0 + 0.3 * (1.0 - fl)), Color(1, 0.95, 0.5, 0.35 * fl))
		var lab: String = tr("IZQ") if i == 0 else tr("DER")
		var lw: float = _font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		field.draw_string_outline(_font, Vector2(lx - lw * 0.5, line_y + 140), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 10, Hud.NAVY)
		field.draw_string(_font, Vector2(lx - lw * 0.5, line_y + 140), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
	field.draw_line(Vector2(0, line_y), Vector2(W, line_y), Color(1, 1, 1, 0.35), 4.0)
	# botas que bajan
	for n in g["notes"]:
		var dt: float = float(n["t"]) - st
		if dt > NOTE_FALL or dt < -0.3:
			continue
		var res: int = int(n["res"])
		if res > 0:
			continue
		var y2: float = line_y - dt / NOTE_FALL * (line_y - 220.0 - _safe_top())
		var lx2: float = lanes[int(n["lane"])]
		var a: float = 0.4 if res == 0 else 1.0
		_boot(Vector2(lx2, y2), int(n["lane"]) == 0, a)
	if float(g["judge_t"]) > 0.0:
		var jt: String = g["judge"]
		var sz: int = 64
		var jw: float = _font.get_string_size(jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var jc: Color = g.get("judge_col", Color.WHITE)
		var jy: float = line_y - 200.0 - (0.45 - float(g["judge_t"])) * 60.0
		field.draw_string_outline(_font, Vector2(W * 0.5 - jw * 0.5, jy), jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 14, Hud.NAVY)
		field.draw_string(_font, Vector2(W * 0.5 - jw * 0.5, jy), jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, jc)


## Bota militar dibujada (suela, caña y cordones) dentro de un disco
func _boot(c: Vector2, left: bool, a: float) -> void:
	field.draw_circle(c + Vector2(0, 6), 62.0, Color(0, 0, 0, 0.3 * a))
	field.draw_circle(c, 62.0, Color(1.0, 0.89, 0.23, a) if left else Color(0.18, 0.66, 1.0, a))
	field.draw_arc(c, 62.0, 0.0, TAU, 40, Color(0.106, 0.165, 0.29, a), 6.0, true)
	var s: float = -1.0 if left else 1.0
	field.draw_set_transform(c, 0.0, Vector2(s, 1.0))
	var shaft := PackedVector2Array([Vector2(-22, -40), Vector2(10, -40), Vector2(12, 8), Vector2(-22, 8)])
	field.draw_colored_polygon(shaft, Color(0.2, 0.14, 0.1, a))
	var foot := PackedVector2Array([Vector2(-22, 4), Vector2(14, 4), Vector2(34, 14), Vector2(36, 26), Vector2(-22, 26)])
	field.draw_colored_polygon(foot, Color(0.24, 0.17, 0.12, a))
	field.draw_rect(Rect2(-24, 24, 62, 9), Color(0.08, 0.06, 0.05, a))
	for k in 4:
		field.draw_line(Vector2(-14, -32 + k * 10), Vector2(6, -28 + k * 10), Color(0.85, 0.8, 0.7, a), 3.0)
	field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ============================================================ 5. LIMPIEZA DEL CUARTEL
# Barro, aceite, relleno de peluche y huellas de oso en el suelo del barracón: se frotan con el
# estropajo hasta que brillan. Sube «armas relucientes» (alcance).

func _lim_init() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var stains: Array = []
	var n: int = 6 + L / 2
	var kinds: Array = ["barro", "aceite", "relleno", "huellas", "barro", "relleno"]
	for i in n:
		var pos := Vector2.ZERO
		for tries in 16:
			pos = Vector2(rng.randf_range(110.0, W - 110.0), rng.randf_range(H * 0.24, H - 200.0 - _safe_bottom()))
			var ok: bool = true
			for s in stains:
				if (s["p"] as Vector2).distance_to(pos) < 170.0:
					ok = false
			if ok:
				break
		var k: String = kinds[i % kinds.size()]
		var r: float = rng.randf_range(70.0, 100.0)
		var shape := PackedVector2Array()
		var m: int = 18
		for j in m:
			var a: float = j * TAU / m
			shape.append(Vector2(cos(a), sin(a)) * r * rng.randf_range(0.7, 1.15))
		var drops: Array = []
		for j in 6:
			var a2: float = rng.randf() * TAU
			drops.append([Vector2(cos(a2), sin(a2)) * r * rng.randf_range(1.1, 1.5), rng.randf_range(8.0, 18.0)])
		stains.append({"p": pos, "r": r, "kind": k, "dirt": 1.0, "shape": shape, "drops": drops, "rot": rng.randf() * TAU})
	var fluff: Array = []
	if L >= 3:
		for i in 1 + (L - 3) / 3:
			fluff.append({"p": Vector2(rng.randf_range(100.0, W - 100.0), rng.randf_range(H * 0.3, H * 0.8)), "v": Vector2.from_angle(rng.randf() * TAU) * 120.0, "dirt": 1.0})
	g = {"stains": stains, "fluff": fluff, "sponge": Vector2(W * 0.5, H * 0.6), "rub": 0.0, "done": false}


func _lim_clean() -> float:
	var st: Array = g.get("stains", [])
	var fl: Array = g.get("fluff", [])
	var n: int = st.size() + fl.size()
	if n == 0:
		return 0.0
	var dirt: float = 0.0
	for s in st:
		dirt += maxf(float(s["dirt"]), 0.0)
	for f in fl:
		dirt += maxf(float(f["dirt"]), 0.0)
	return 1.0 - dirt / float(n)


func _lim_rub(p: Vector2, rel: Vector2) -> void:
	g["sponge"] = p
	var amount: float = rel.length()
	if amount <= 0.0:
		return
	g["rub"] = 0.25
	var eff: float = 0.0019 - 0.00006 * L
	var any: bool = false
	for s in g["stains"]:
		if float(s["dirt"]) <= 0.0:
			continue
		if (s["p"] as Vector2).distance_to(p) < float(s["r"]) + 46.0:
			# el aceite cuesta más de quitar
			var k: float = 0.7 if String(s["kind"]) == "aceite" else 1.0
			s["dirt"] = float(s["dirt"]) - amount * eff * k
			any = true
			if float(s["dirt"]) <= 0.0:
				s["dirt"] = 0.0
				_lim_sparkle(s["p"])
	for f in g["fluff"]:
		if float(f["dirt"]) > 0.0 and (f["p"] as Vector2).distance_to(p) < 80.0:
			f["dirt"] = float(f["dirt"]) - amount * 0.006
			any = true
			if float(f["dirt"]) <= 0.0:
				f["dirt"] = 0.0
				_lim_sparkle(f["p"])
	if any:
		_snd_play("entreno_frotar", -8.0, rng.randf_range(0.9, 1.15), 0.11)
		if rng.randf() < 0.5:
			_burst(p + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30)), Color(1, 1, 1, 0.85), 1, 80.0, rng.randf_range(6.0, 14.0), -60.0, 0.9, 2)
	_update_score()
	if _lim_clean() >= 0.999 and not bool(g["done"]):
		g["done"] = true
		_float("¡TODO RELUCIENTE!", Vector2(field.size.x * 0.5, field.size.y * 0.4), Hud.C_YELLOW, 56)
		_voice("hurra")
		get_tree().create_timer(0.6, true, false, true).timeout.connect(_finish)


func _lim_sparkle(p: Vector2) -> void:
	_float("¡RELUCIENTE!", p + Vector2(0, -60), Hud.C_CYAN, 40)
	_burst(p, Color(1, 1, 0.8), 7, 260.0, 18.0, 0.0, 0.6, 3)
	_snd_play("pickup", -8.0, 1.3)


func _lim_step(delta: float) -> void:
	g["rub"] = maxf(float(g["rub"]) - delta, 0.0)
	if phase != 1:
		return
	var W: float = field.size.x
	var H: float = field.size.y
	for f in g["fluff"]:
		if float(f["dirt"]) <= 0.0:
			continue
		var p: Vector2 = f["p"]
		var v: Vector2 = f["v"]
		v = v.rotated(rng.randf_range(-2.0, 2.0) * delta)
		# huye un poco del estropajo
		var sp: Vector2 = g["sponge"]
		if p.distance_to(sp) < 200.0 and touching:
			v += (p - sp).normalized() * 300.0 * delta
		v = v.limit_length(150.0 + 10.0 * L)
		p += v * delta
		if p.x < 80.0 or p.x > W - 80.0:
			v.x = -v.x
		if p.y < H * 0.24 or p.y > H - 180.0:
			v.y = -v.y
		f["p"] = Vector2(clampf(p.x, 80.0, W - 80.0), clampf(p.y, H * 0.24, H - 180.0))
		f["v"] = v


func _lim_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	# suelo de tablones del barracón, literas a los lados y un baúl
	_draw_floor("madera", 420.0, 0.0, Color(1.0, 0.95, 0.9))
	for side in 2:
		var x: float = -40.0 if side == 0 else W - 70.0
		for k in 3:
			var y: float = H * 0.25 + k * 330.0
			field.draw_rect(Rect2(x + 6, y + 8, 110, 230), Color(0, 0, 0, 0.25))
			field.draw_rect(Rect2(x, y, 110, 230), Color("#56603A"))
			field.draw_rect(Rect2(x + 8, y + 10, 94, 60), Color("#F2EEE4"))
			field.draw_rect(Rect2(x + 8, y + 80, 94, 140), Color("#6E7B48"))
			field.draw_rect(Rect2(x, y, 110, 230), Color("#2B2E2A"), false, 4.0)
	for s in g["stains"]:
		_stain(s)
	for f in g["fluff"]:
		var a: float = clampf(float(f["dirt"]), 0.0, 1.0)
		if a <= 0.0:
			continue
		var p: Vector2 = f["p"]
		_shadow(p + Vector2(0, 16), 36.0, 10.0, 0.25 * a)
		for k in 7:
			var o := Vector2.from_angle(k * 0.9 + gt * 2.0) * 18.0
			field.draw_circle(p + o, 20.0, Color(0.78, 0.74, 0.7, a))
		field.draw_circle(p, 24.0, Color(0.88, 0.85, 0.8, a))
		field.draw_circle(p + Vector2(-8, -4), 4.0, Color(0.1, 0.1, 0.1, a))
		field.draw_circle(p + Vector2(8, -4), 4.0, Color(0.1, 0.1, 0.1, a))
	# estropajo: esponja amarilla con la cara verde
	var sp: Vector2 = g["sponge"]
	var wob: float = sin(gt * 30.0) * 0.12 if float(g["rub"]) > 0.0 else 0.0
	field.draw_set_transform(sp, wob, Vector2.ONE)
	field.draw_rect(Rect2(-58, -30, 116, 70), Color(0, 0, 0, 0.25))
	_round_rect(Rect2(-62, -40, 124, 66), Color("#FFD23B"))
	_round_rect(Rect2(-62, -48, 124, 22), Color("#3FA34D"))
	for k in 8:
		field.draw_circle(Vector2(-48 + k * 13, -10 + (k % 3) * 9), 3.0, Color(0.8, 0.6, 0.1))
	field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _round_rect(r: Rect2, c: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.35))
	sb.border_color = Color("#1B2A4A")
	sb.set_border_width_all(4)
	sb.anti_aliasing = true
	field.draw_style_box(sb, r)


func _stain(s: Dictionary) -> void:
	var a: float = clampf(float(s["dirt"]), 0.0, 1.0)
	var p: Vector2 = s["p"]
	if a <= 0.0:
		# lo limpio brilla un rato
		field.draw_arc(p, float(s["r"]) * 0.6, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 6.0, true)
		return
	var shape: PackedVector2Array = s["shape"]
	match String(s["kind"]):
		"barro":
			field.draw_colored_polygon(_offset(shape, p), Color(0.36, 0.24, 0.13, 0.85 * a))
			field.draw_colored_polygon(_offset(_scale_pts(shape, 0.6), p + Vector2(-8, -6)), Color(0.45, 0.31, 0.17, 0.85 * a))
			for d in s["drops"]:
				field.draw_circle(p + (d[0] as Vector2), float(d[1]), Color(0.36, 0.24, 0.13, 0.85 * a))
		"aceite":
			field.draw_colored_polygon(_offset(shape, p), Color(0.08, 0.08, 0.1, 0.85 * a))
			# reflejos de colores del aceite
			field.draw_arc(p, float(s["r"]) * 0.5, 0.3, 2.2, 20, Color(0.4, 0.2, 0.7, 0.6 * a), 8.0, true)
			field.draw_arc(p, float(s["r"]) * 0.62, 0.5, 2.0, 20, Color(0.1, 0.6, 0.6, 0.5 * a), 6.0, true)
			field.draw_arc(p, float(s["r"]) * 0.38, 3.6, 5.0, 16, Color(0.8, 0.6, 0.1, 0.45 * a), 6.0, true)
		"relleno":
			# relleno blanco que se le ha salido a un peluche
			for k in 9:
				var o := Vector2.from_angle(k * 0.7 + float(s["rot"])) * float(s["r"]) * (0.25 + 0.08 * (k % 4))
				field.draw_circle(p + o + Vector2(3, 5), 26.0, Color(0, 0, 0, 0.12 * a))
				field.draw_circle(p + o, 26.0, Color(0.97, 0.96, 0.93, a))
				field.draw_circle(p + o + Vector2(-6, -6), 10.0, Color(1, 1, 1, a))
		"huellas":
			# huellas de oso con barro que cruzan el suelo
			for k in 4:
				var fp: Vector2 = p + Vector2.from_angle(float(s["rot"])) * (k - 1.5) * 55.0 + Vector2.from_angle(float(s["rot"]) + PI / 2.0) * (18.0 if k % 2 == 0 else -18.0)
				field.draw_set_transform(fp, float(s["rot"]) + PI / 2.0, Vector2.ONE)
				field.draw_circle(Vector2(0, 6), 16.0, Color(0.32, 0.22, 0.12, 0.85 * a))
				for t2 in 3:
					field.draw_circle(Vector2(-12 + t2 * 12, -14), 6.0, Color(0.32, 0.22, 0.12, 0.85 * a))
				field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _scale_pts(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(q * k)
	return out


# ------------------------------------------------------------ piezas pequeñas de interfaz

## Dibujo de cada minijuego en su tarjeta
class _Icon extends Control:
	var kind: String = ""
	var owner_t: Entrenamiento

	func _draw() -> void:
		var s: Vector2 = size
		var c: Vector2 = s * 0.5
		draw_circle(c, s.x * 0.48, Color("#1B2A4A"))
		draw_circle(c, s.x * 0.44, Color("#34488A"))
		match kind:
			"tiro":
				var cols: Array = [Color("#F6F1E4"), Color("#E8344E"), Color("#F6F1E4"), Color("#E8344E"), Color("#1B2A4A")]
				for i in 5:
					draw_circle(c, s.x * 0.36 * (1.0 - i * 0.19), cols[i])
				draw_line(c + Vector2(-s.x * 0.42, 0), c + Vector2(s.x * 0.42, 0), Color(1, 1, 1, 0.6), 3.0)
				draw_line(c + Vector2(0, -s.x * 0.42), c + Vector2(0, s.x * 0.42), Color(1, 1, 1, 0.6), 3.0)
			"obstaculos":
				for i in 3:
					var r := Rect2(c.x - 40 + (i % 2) * 18, c.y - 6 + (i / 2) * -26 + 10, 44, 24)
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color("#D8BF8E")
					sb.set_corner_radius_all(10)
					sb.border_color = Color("#3A2A1A")
					sb.set_border_width_all(3)
					draw_style_box(sb, r)
				draw_line(c + Vector2(-44, 30), c + Vector2(44, 30), Color("#9AA3AD"), 4.0)
				for k in 5:
					var x: float = c.x - 40 + k * 20
					draw_line(Vector2(x - 5, c.y + 25), Vector2(x + 5, c.y + 35), Color("#C9D0D8"), 3.0)
			"esquivar", "limpiar", "marcha":
				if kind == "esquivar" and owner_t:
					var sh: Dictionary = owner_t._sheet("res://assets/ui/entreno_trapo_oso")
					if not sh.is_empty():
						var h: float = s.y * 0.82
						var w: float = h * float(sh["w"]) / float(sh["h"])
						draw_texture_rect_region(sh["tex"], Rect2(c.x - w * 0.5, c.y - h * 0.52, w, h), Rect2(0, 0, float(sh["w"]), float(sh["h"])))
				elif kind == "marcha":
					# tambor militar
					draw_rect(Rect2(c.x - 34, c.y - 18, 68, 46), Color("#E8344E"))
					for k in 4:
						draw_line(Vector2(c.x - 34 + k * 22, c.y - 18), Vector2(c.x - 23 + k * 22, c.y + 28), Color("#FFE23B"), 3.0)
					draw_set_transform(Vector2(c.x, c.y - 18), 0.0, Vector2(1.0, 0.3))
					draw_circle(Vector2.ZERO, 34.0, Color("#F2EEE4"))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					draw_line(c + Vector2(-30, -50), c + Vector2(0, -24), Color("#7A4E2A"), 6.0)
					draw_line(c + Vector2(30, -50), c + Vector2(4, -24), Color("#7A4E2A"), 6.0)
				else:
					# cubo con espuma y estropajo
					var pts := PackedVector2Array([c + Vector2(-30, -16), c + Vector2(30, -16), c + Vector2(22, 34), c + Vector2(-22, 34)])
					draw_colored_polygon(pts, Color("#2FA8FF"))
					draw_rect(Rect2(c.x - 32, c.y - 20, 64, 8), Color("#1B6FB0"))
					for k in 5:
						draw_circle(c + Vector2(-24 + k * 12, -22 - (k % 2) * 6), 9.0, Color(1, 1, 1, 0.95))
					draw_rect(Rect2(c.x + 4, c.y - 46, 34, 20), Color("#FFD23B"))
					draw_rect(Rect2(c.x + 4, c.y - 50, 34, 7), Color("#3FA34D"))


## Barra de 10 rayas del nivel y lo que falta para el siguiente
class _LvBar extends Control:
	var level: int = 0
	var frac: float = 0.0
	var col: Color = Color.WHITE

	func _draw() -> void:
		var n: int = 10
		var gap: float = 4.0
		var w: float = (size.x - gap * (n - 1)) / n
		for i in n:
			var r := Rect2(i * (w + gap), 4, w, size.y - 8)
			draw_rect(r, Color("#1B2A4A"))
			if i < level:
				draw_rect(r.grow(-2), col)
			elif i == level and frac > 0.0:
				draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((w - 4) * frac, r.size.y - 4)), Color(col, 0.55))


## Estrella del resultado
class _Star extends Control:
	var on: bool = false

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var pts := PackedVector2Array()
		for i in 10:
			var rr: float = size.x * (0.48 if i % 2 == 0 else 0.2)
			var a: float = -PI / 2.0 + i * TAU / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		var outl := PackedVector2Array(pts)
		outl.append(pts[0])
		draw_colored_polygon(pts, Color("#FFE23B") if on else Color("#3A4A70"))
		draw_polyline(outl, Color("#1B2A4A"), 6.0, true)
		if on:
			draw_circle(c + Vector2(-10, -10), 8.0, Color(1, 1, 1, 0.6))


## Casco de las vidas de «esquiva peluches»
class _Helmet extends Control:
	var on: bool = true

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.8)
		var col: Color = Color("#4E9A3A") if on else Color("#3A4A70")
		draw_circle(c, size.x * 0.42, Color("#1B2A4A"))
		draw_circle(c, size.x * 0.36, col)
		draw_rect(Rect2(0, c.y, size.x, size.y - c.y + 2), Color(0, 0, 0, 0))
		draw_rect(Rect2(c.x - size.x * 0.48, c.y - 3, size.x * 0.96, 8), Color("#1B2A4A"))
