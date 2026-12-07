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
	{"key": "tiro", "name": "GALERÍA DE TIRO", "qual": "Tiro rápido", "what": "de daño",
		"how": "Apunta con el joystick y dispara con el botón.\nSolo a los peluches: ¡a los amigos no!", "col": Color("#E8344E")},
	{"key": "punteria", "name": "PUNTERÍA", "qual": "Pulso firme", "what": "de daño a jefes y gigantes",
		"how": "Lleva la mira a la diana. Mantén el botón para\ncontener la respiración y suéltalo para disparar.", "col": Color("#FFC233")},
	{"key": "obstaculos", "name": "PISTA DE OBSTÁCULOS", "qual": "Agilidad", "what": "de velocidad de lado",
		"how": "Desliza el dedo y pasa por los huecos\nde los sacos, el alambre y las ruedas.", "col": Color("#F2A93B")},
	{"key": "esquivar", "name": "ESQUIVA PELUCHES", "qual": "Reflejos", "what": "de bajas por golpes y mordiscos",
		"how": "Mueve al soldado y esquiva los peluches\nde trapo y los sacos que caen.", "col": Color("#B04BE0")},
	{"key": "marcha", "name": "MARCHA AL COMPÁS", "qual": "Ritmo", "what": "de cadencia de tiro",
		"how": "Toca izquierda, centro o derecha cuando la nota\nllegue a la raya. A la par: los dos lados a la vez.", "col": Color("#2FA8FF")},
	{"key": "limpiar", "name": "LIMPIEZA DEL CUARTEL", "qual": "Armas relucientes", "what": "de alcance de tiro",
		"how": "Frota las manchas y el relleno de peluche\nhasta que el suelo brille.", "col": Color("#3FBF3F")},
]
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
	for k in ["entreno_pisada", "entreno_diana", "entreno_frotar", "entreno_silbato", "entreno_pifia",
			"entreno_disparo", "entreno_casquillo", "entreno_astillas", "entreno_recarga"]:
		var p: String = "res://assets/audio/%s.ogg" % k
		if ResourceLoader.exists(p):
			_snd[k] = load(p)
	for i in 10:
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
	field.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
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
		"punteria":
			_pun_init()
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
	if _mel and _mel.playing:
		_mel.stop()
	_touches.clear()
	fire_down = false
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
		if game != "punteria" and game != "marcha":
			time_bar.value = clampf(1.0 - gt / _dur(), 0.0, 1.0)
	elif game == "punteria":
		gt += delta   # la mira sigue temblando en el resultado
	match game:
		"tiro":
			_tiro_step(delta)
		"punteria":
			_pun_step(delta)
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
	if game == "punteria":
		return 9999.0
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
		"punteria":
			score_lbl.text = tr("%d PUNTOS") % int(g.get("points", 0))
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
			# cada amigo tocado resta dos aciertos; los certeros suman un cuarto
			var n: float = maxf(float(g["n"]), 1.0)
			var r: float = (float(g["hits"]) + 0.25 * float(g["bulls"]) - 2.0 * float(g["friends"])) / n
			return 3 if r >= 0.85 else (2 if r >= 0.65 else (1 if r >= 0.45 else 0))
		"punteria":
			var pts: int = int(g["points"])
			return 3 if pts >= 50 else (2 if pts >= 40 else (1 if pts >= 28 else 0))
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
			return tr("Aciertos: %d de %d · Certeros: %d%s") % [g["hits"], g["n"], g["bulls"], (tr("\nAmigos tocados: %d") % g["friends"]) if int(g["friends"]) > 0 else ""]
		"punteria":
			return tr("Puntos: %d de %d") % [g["points"], PUN_TARGETS * 10]
		"obstaculos":
			return tr("Pasos limpios: %d de %d") % [g["ok"], g["rows"]]
		"esquivar":
			return tr("Golpes recibidos: %d · Esquivados: %d") % [ESQ_LIVES - int(g["lives"]), g["dodged"]]
		"marcha":
			return "\"" + tr(String(g["title"])) + "\"\n" + tr("Compás: %d %% · Perfectos: %d de %d") % [int(round(_mar_acc() * 100.0)), g["perfect"], (g["notes"] as Array).size()]
		"limpiar":
			return tr("Suelo limpio: %d %%") % int(round(_lim_clean() * 100.0))
	return ""


func _score_num() -> int:
	match game:
		"tiro":
			return int(g["hits"]) * 2 + int(g["bulls"])
		"punteria":
			return int(g["points"])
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
	_touches.clear()
	fire_down = false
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
		_xf_local(foot, rot, Vector2(-1.0 if flip else 1.0, 1.0))
		field.draw_texture_rect_region(sh["tex"], Rect2(-w * 0.5, -h, w, h), src, mod)
		_xf_reset()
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
	_xf_local(Vector2(r.position.x, r.position.y + off - tile), 0.0, Vector2(k, k))
	field.draw_texture_rect(tx, Rect2(0, 0, r.size.x / k, (r.size.y + tile * 2.0) / k), true, mod)
	_xf_reset()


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
				_xf_local(p, float(q["rot"]), Vector2.ONE)
				field.draw_rect(Rect2(-r, -r * 0.35, r * 2.0, r * 0.7), c)
				_xf_reset()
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


## Transformación de dibujo «de fondo» (cámara de la calle, zoom de la mira, temblor) y las
## locales (giros de figuras, sombras) que se componen encima
var _xf: Transform2D = Transform2D.IDENTITY


func _xf_reset() -> void:
	field.draw_set_transform_matrix(_xf)


func _xf_local(pos: Vector2, rot: float, scl: Vector2) -> void:
	field.draw_set_transform_matrix(_xf * Transform2D(rot, scl, 0.0, pos))


func _shadow(p: Vector2, rx: float, ry: float, a: float = 0.28) -> void:
	_xf_local(p, 0.0, Vector2(1.0, ry / rx))
	field.draw_circle(Vector2.ZERO, rx, Color(0, 0, 0, a))
	_xf_reset()


func _draw_field() -> void:
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake * 22.0
	_xf = Transform2D(0.0, sh)
	_xf_reset()
	match game:
		"tiro":
			_tiro_draw()
		"punteria":
			_pun_draw()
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


# ============================================================ mando: joystick y botón de disparo
# 7 dic (Pablo): «se apunta con una mira con joystick izquierdo y se dispara con botón derecho».
# Joystick flotante (nace donde se apoya el dedo en la mitad izquierda) y botón grande a la
# derecha. Varios dedos a la vez (también para tocar a la par en la marcha).

const JOY_R := 120.0
const FIRE_R := 104.0
var _touches: Dictionary = {}       # índice del dedo -> "joy" | "fire" | "pad"
var joy_v: Vector2 = Vector2.ZERO   # -1..1
var joy_c: Vector2 = Vector2.ZERO   # centro del joystick (donde se apoyó el dedo)
var joy_k: Vector2 = Vector2.ZERO   # bola del joystick
var fire_down: bool = false
var fire_hold: float = 0.0


func _uses_pad() -> bool:
	return game == "tiro" or game == "punteria" or game == "marcha"


func _pad_y() -> float:
	return field.size.y - 215.0 - _safe_bottom()


func _joy_home() -> Vector2:
	return Vector2(175.0, _pad_y())


func _fire_c() -> Vector2:
	return Vector2(field.size.x - 165.0, _pad_y())


func _input(ev: InputEvent) -> void:
	if not visible or not field.visible or not _uses_pad() or end_box.visible:
		return
	var idx: int = -1
	var pos := Vector2.ZERO
	var kind: int = 0   # 1 pulsa, 2 suelta, 3 arrastra
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev
		idx = st.index
		pos = st.position
		kind = 1 if st.pressed else 2
	elif ev is InputEventScreenDrag:
		var sd: InputEventScreenDrag = ev
		idx = sd.index
		pos = sd.position
		kind = 3
	elif not DisplayServer.is_touchscreen_available() and ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		idx = 100
		pos = mb.position
		kind = 1 if mb.pressed else 2
	elif not DisplayServer.is_touchscreen_available() and ev is InputEventMouseMotion:
		if not _touches.has(100):
			return
		idx = 100
		pos = (ev as InputEventMouseMotion).position
		kind = 3
	else:
		return
	pos = field.get_global_transform_with_canvas().affine_inverse() * pos
	get_viewport().set_input_as_handled()
	if kind == 1:
		if game == "marcha":
			_touches[idx] = "pad"
			if phase == 1:
				var lane: int = clampi(int(pos.x / (field.size.x / 3.0)), 0, 2)
				_mar_tap(lane)
			return
		if pos.x < field.size.x * 0.5:
			_touches[idx] = "joy"
			joy_c = Vector2(clampf(pos.x, JOY_R * 0.8, field.size.x * 0.5 - JOY_R * 0.5), clampf(pos.y, field.size.y * 0.45, field.size.y - JOY_R * 0.8))
			joy_k = joy_c
			joy_v = Vector2.ZERO
		else:
			_touches[idx] = "fire"
			fire_down = true
			fire_hold = 0.0
			if phase == 1:
				_fire_press()
	elif kind == 2:
		var who: String = String(_touches.get(idx, ""))
		_touches.erase(idx)
		if who == "joy":
			joy_v = Vector2.ZERO
			joy_k = joy_c
		elif who == "fire":
			fire_down = false
			if phase == 1:
				_fire_release()
	elif kind == 3 and String(_touches.get(idx, "")) == "joy":
		var d: Vector2 = pos - joy_c
		if d.length() > JOY_R:
			# si el dedo se va lejos, el joystick le sigue (no hay que volver al centro)
			joy_c += d.normalized() * (d.length() - JOY_R)
			d = pos - joy_c
		joy_k = joy_c + d
		joy_v = d / JOY_R


func _reset_pad() -> void:
	_touches.clear()
	joy_v = Vector2.ZERO
	joy_c = _joy_home()
	joy_k = joy_c
	fire_down = false
	fire_hold = 0.0


## Respuesta suave: el centro del joystick afina, el borde corre
func _joy_vel() -> Vector2:
	return joy_v * joy_v.length()


func _fire_press() -> void:
	if game == "tiro":
		_tiro_shoot()
	elif game == "punteria":
		# solo cuenta la pulsación hecha con la diana ya en juego (no la que venía de la anterior)
		g["armed"] = (g["bullet"] as Dictionary).is_empty() and float(g["wait"]) <= 0.0


func _fire_release() -> void:
	if game == "punteria":
		_pun_shoot()


func _draw_pad(fire_label: String, hold_k: float = -1.0) -> void:
	var c: Vector2 = joy_c if _touches.values().has("joy") else _joy_home()
	var k: Vector2 = joy_k if _touches.values().has("joy") else c
	# base del joystick: disco oscuro con aro y flechas
	field.draw_circle(c + Vector2(0, 6), JOY_R + 6.0, Color(0, 0, 0, 0.25))
	field.draw_circle(c, JOY_R, Color(0.08, 0.11, 0.22, 0.62))
	field.draw_arc(c, JOY_R, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 5.0, true)
	field.draw_arc(c, JOY_R * 0.55, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 3.0, true)
	for i in 4:
		var a: float = i * PI / 2.0
		var tip: Vector2 = c + Vector2.from_angle(a) * (JOY_R - 16.0)
		var tri := PackedVector2Array([tip, tip - Vector2.from_angle(a) * 20.0 + Vector2.from_angle(a + PI / 2.0) * 13.0,
			tip - Vector2.from_angle(a) * 20.0 - Vector2.from_angle(a + PI / 2.0) * 13.0])
		field.draw_colored_polygon(tri, Color(1, 1, 1, 0.5))
	field.draw_circle(k + Vector2(0, 8), 56.0, Color(0, 0, 0, 0.3))
	field.draw_circle(k, 56.0, Color("#E9EEF8"))
	field.draw_circle(k, 46.0, Color("#C9D3E6"))
	field.draw_arc(k, 56.0, 0.0, TAU, 40, Color("#1B2A4A"), 5.0, true)
	field.draw_circle(k + Vector2(-16, -18), 12.0, Color(1, 1, 1, 0.8))
	# botón de disparo: rojo de juguete con canto, se hunde al pulsar
	var f: Vector2 = _fire_c()
	var down: float = 8.0 if fire_down else 0.0
	field.draw_circle(f + Vector2(0, 14), FIRE_R, Color("#7A1222"))
	field.draw_circle(f + Vector2(0, down), FIRE_R, Color("#E8344E") if not fire_down else Color("#C92A42"))
	field.draw_arc(f + Vector2(0, down), FIRE_R, 0.0, TAU, 56, Color("#1B2A4A"), 6.0, true)
	field.draw_arc(f + Vector2(-8, -8 + down), FIRE_R * 0.78, PI * 1.05, PI * 1.55, 16, Color(1, 1, 1, 0.45), 8.0, true)
	var cc: Vector2 = f + Vector2(0, down - 14)
	field.draw_arc(cc, 30.0, 0.0, TAU, 32, Color.WHITE, 6.0, true)
	for i in 4:
		var a2: float = i * PI / 2.0
		field.draw_line(cc + Vector2.from_angle(a2) * 18.0, cc + Vector2.from_angle(a2) * 44.0, Color.WHITE, 6.0)
	var lw: float = _font.get_string_size(fire_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	field.draw_string_outline(_font, cc + Vector2(-lw * 0.5, 72), fire_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Hud.NAVY)
	field.draw_string(_font, cc + Vector2(-lw * 0.5, 72), fire_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	# aliento de la puntería: arco que se vacía alrededor del botón
	if hold_k >= 0.0:
		field.draw_arc(f + Vector2(0, down), FIRE_R + 16.0, -PI / 2.0, -PI / 2.0 + TAU * hold_k, 48,
			Color("#7DF9FF") if hold_k > 0.25 else Color("#FF6B6B"), 10.0, true)


# ============================================================ 1. GALERÍA DE TIRO
# 7 dic (Pablo): «como los entrenamientos de las pelis del FBI: en un escenario saldrán figuras de
# enemigo a los que habrá que disparar rápidamente porque desaparecen, y entre los enemigos
# aparecen amigos a los que no hay que disparar». Calle de decorado de contrachapado con tres
# tramos (casa de ladrillo, tienda de madera y almacén de chapa) que la cámara recorre; las
# figuras asoman por ventanas, puertas y detrás de bidones, coches y cajas. Sube el daño.

const TIRO_MAG := 8
const TIRO_ENEMIES := [["res://assets/toon/oso_walk", 0], ["res://assets/toon/conejo_walk", 0],
	["res://assets/toon/muneca_walk", 0], ["res://assets/toon/cascanueces_walk", 0]]
## Los amigos van pintados en la misma diana y con la misma pintura que los peluches: hay que mirar bien
const TIRO_FRIENDS := [["res://assets/toon/soldado_run", 1], ["res://assets/toon/soldado_run", 0], ["res://assets/toon/sargento_run", 0],
	["res://assets/toon/capitan_run", 0], ["res://assets/toon/elite_legion_run", 0], ["res://assets/toon/elite_gurkhas_run", 0],
	["res://assets/toon/elite_marina_run", 0], ["res://assets/toon/elite_rangers_run", 0]]


func _tiro_init() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	field.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var fy0: float = 205.0 + _safe_top()
	var cy: float = _pad_y() - 165.0          # canto de la barra del puesto de tiro
	var fy1: float = fy0 + (cy - fy0) * 0.66   # pie de las fachadas
	var slots: Array = []
	var covers: Array = []
	var floor_h: float = (fy1 - fy0 - 40.0) * 0.5
	for sec in 3:
		var ox: float = sec * W
		match sec:
			0:   # casa de ladrillo: dos pisos de tres ventanas
				for fl in 2:
					for i in 3:
						var wx: float = ox + W * (0.2 + 0.3 * i)
						var wy: float = fy0 + 40.0 + fl * floor_h + floor_h * 0.12
						if fl == 1 and i == 1:
							slots.append(_tiro_slot("door", Rect2(wx - 80.0, fy1 - floor_h * 0.92, 160.0, floor_h * 0.92), sec, fl))
						else:
							slots.append(_tiro_slot("win", Rect2(wx - 72.0, wy, 144.0, floor_h * 0.62), sec, fl))
			1:   # tienda de madera: escaparate abajo, dos ventanas arriba
				for i in 2:
					slots.append(_tiro_slot("win", Rect2(ox + W * (0.28 + 0.44 * i) - 72.0, fy0 + 52.0, 144.0, floor_h * 0.6), sec, 0))
				slots.append(_tiro_slot("win", Rect2(ox + W * 0.12, fy1 - floor_h * 0.78, W * 0.4, floor_h * 0.55), sec, 1))
				slots.append(_tiro_slot("door", Rect2(ox + W * 0.62, fy1 - floor_h * 0.92, 160.0, floor_h * 0.92), sec, 1))
			2:   # almacén de chapa: portón grande y ventanucos
				for i in 3:
					slots.append(_tiro_slot("win", Rect2(ox + W * (0.18 + 0.32 * i) - 60.0, fy0 + 60.0, 120.0, floor_h * 0.5), sec, 0))
				slots.append(_tiro_slot("door", Rect2(ox + W * 0.3, fy1 - floor_h * 1.0, W * 0.4, floor_h * 1.0), sec, 1))
		# parapetos en la calle (dos por tramo)
		var kinds: Array = [["bidones", "coche"], ["cajas", "sacos"], ["coche", "bidones"]][sec]
		for j in 2:
			var cx: float = ox + W * (0.27 + 0.48 * j) + rng.randf_range(-30.0, 30.0)
			var base_y: float = fy1 + (cy - fy1) * (0.55 + 0.25 * j)
			var cw: float = 210.0 if kinds[j] == "coche" else 170.0
			var ch: float = 120.0 if kinds[j] == "coche" else 110.0
			var cv := {"kind": kinds[j], "r": Rect2(cx - cw * 0.5, base_y - ch, cw, ch)}
			covers.append(cv)
			var s := _tiro_slot("cover", Rect2(cx - 72.0, base_y - ch - 150.0, 144.0, 190.0), sec, 2)
			s["cover"] = covers.size() - 1
			slots.append(s)
	g = {"slots": slots, "covers": covers, "fy0": fy0, "fy1": fy1, "cy": cy, "cam": 0.0, "sec": 0,
		"spawn": 0.8, "n": 0, "hits": 0, "bulls": 0, "friends": 0, "escaped": 0, "aim": Vector2(W * 0.5, (fy0 + fy1) * 0.5),
		"mag": TIRO_MAG, "reload": 0.0, "cool": 0.0, "recoil": 0.0, "shots": [], "holes": [], "hurt": 0.0,
		"debris": [], "smoke": [], "shells": [], "flash": 0.0}
	_reset_pad()


func _tiro_slot(kind: String, r: Rect2, sec: int, layer: int) -> Dictionary:
	return {"kind": kind, "r": r, "sec": sec, "layer": layer, "fig": {}, "open": 0.0}


func _tiro_step(delta: float) -> void:
	var W: float = field.size.x
	g["cool"] = maxf(float(g["cool"]) - delta, 0.0)
	g["recoil"] = maxf(float(g["recoil"]) - delta * 6.0, 0.0)
	g["hurt"] = maxf(float(g["hurt"]) - delta * 2.0, 0.0)
	for i in range(g["shots"].size() - 1, -1, -1):
		var sh: Dictionary = g["shots"][i]
		sh["life"] = float(sh["life"]) - delta
		if float(sh["life"]) <= 0.0:
			g["shots"].remove_at(i)
	_tiro_fx_step(delta)
	if float(g["reload"]) > 0.0:
		g["reload"] = float(g["reload"]) - delta
		if float(g["reload"]) <= 0.0:
			g["mag"] = TIRO_MAG
			_snd_play("clac", -4.0, 0.7)
	# la mira se mueve con el joystick
	var aim: Vector2 = g["aim"]
	aim += _joy_vel() * (1150.0 + 25.0 * L) * delta
	aim.x = clampf(aim.x, 40.0, W - 40.0)
	aim.y = clampf(aim.y, float(g["fy0"]) - 20.0, float(g["cy"]) - 10.0)
	g["aim"] = aim
	# tramo actual: ocho segundos en cada uno y un paseo de cámara de un segundo
	var seg: float = DUR / 3.0
	var sec: int = clampi(int(gt / seg), 0, 2) if phase >= 1 else 0
	var into: float = gt - sec * seg
	var pan: bool = sec > 0 and into < 1.0
	var cam_t: float = float(sec) * W - (1.0 - smoothstep(0.0, 1.0, into)) * W if pan else float(sec) * W
	g["cam"] = cam_t
	g["sec"] = sec
	for s in g["slots"]:
		var f: Dictionary = s["fig"]
		var want_open: bool = not f.is_empty()
		s["open"] = move_toward(float(s["open"]), 1.0 if want_open else 0.0, delta * 7.0)
		if f.is_empty():
			continue
		f["t"] = float(f["t"]) + delta
		if bool(f["hit"]):
			f["fall"] = float(f["fall"]) + delta
			if float(f["fall"]) > 0.45:
				s["fig"] = {}
			continue
		var life: float = float(f["life"])
		if float(f["t"]) > life + 0.18:
			if not bool(f["friend"]):
				# el enemigo se ha escondido sin recibir: «te ha dado»
				g["escaped"] = int(g["escaped"]) + 1
				g["hurt"] = 1.0
				shake = maxf(shake, 0.35)
				_snd_play("pew", -6.0, 0.6)
				_float("¡TE HA DADO!", (s["r"] as Rect2).get_center() - Vector2(cam_t, 40.0), Hud.C_LOSS, 40)
			s["fig"] = {}
	if phase != 1:
		return
	# nuevas figuras en el tramo que se ve (no durante el paseo ni al final)
	g["spawn"] = float(g["spawn"]) - delta
	if not pan and into < seg - 0.9 and float(g["spawn"]) <= 0.0:
		g["spawn"] = (0.72 - 0.025 * L) * rng.randf_range(0.7, 1.2)
		var free: Array = []
		for s in g["slots"]:
			if int(s["sec"]) == sec and (s["fig"] as Dictionary).is_empty() and float(s["open"]) <= 0.01:
				free.append(s)
		# a veces salen dos a la vez (desde el nivel 2, más a menudo según se sube)
		var count: int = 2 if L >= 2 and rng.randf() < 0.15 + 0.03 * L else 1
		for c in mini(count, free.size()):
			var s2: Dictionary = free.pop_at(rng.randi() % free.size())
			var friend: bool = rng.randf() < 0.28 + 0.015 * L and int(g["n"]) > 1
			var art: Variant = TIRO_FRIENDS[rng.randi() % TIRO_FRIENDS.size()] if friend else TIRO_ENEMIES[rng.randi() % TIRO_ENEMIES.size()]
			# mucho más rápidas: poco más de medio segundo a la vista
			s2["fig"] = {"t": -0.08 - 0.12 * c, "life": maxf(0.95 - 0.035 * L, 0.6), "friend": friend, "art": art,
				"hit": false, "fall": 0.0, "tilt": rng.randf_range(-0.04, 0.04)}
			if not friend:
				g["n"] = int(g["n"]) + 1
			_snd_play("clac", -12.0, 1.4)
		_update_score()


## Cuánto asoma la figura (0 escondida, 1 entera)
func _tiro_up(f: Dictionary) -> float:
	if f.is_empty():
		return 0.0
	var t: float = float(f["t"])
	if bool(f["hit"]):
		return clampf(1.0 - float(f["fall"]) / 0.3, 0.0, 1.0)
	if t < 0.0:
		return 0.0
	if t < 0.1:
		return smoothstep(0.0, 1.0, t / 0.1)
	if t > float(f["life"]):
		return clampf(1.0 - (t - float(f["life"])) / 0.18, 0.0, 1.0)
	return 1.0


## Rectángulo de la tabla de la figura en coordenadas del mundo
func _tiro_board(s: Dictionary) -> Rect2:
	var r: Rect2 = s["r"]
	var up: float = _tiro_up(s["fig"])
	match String(s["kind"]):
		"win":
			var h: float = minf(r.size.y * 0.95, 190.0)
			var w: float = minf(h * 0.78, r.size.x * 0.9)
			var bottom: float = r.end.y + h * (1.0 - up)
			return Rect2(r.get_center().x - w * 0.5, bottom - h + 6.0, w, h)
		"door":
			var h2: float = r.size.y * 0.86
			var w2: float = minf(h2 * 0.62, r.size.x * 0.8)
			return Rect2(r.get_center().x - w2 * 0.5, r.end.y - h2, w2, h2)
		_:
			var cv: Dictionary = g["covers"][int(s["cover"])]
			var cr: Rect2 = cv["r"]
			var h3: float = 190.0
			var w3: float = 145.0
			var top: float = cr.position.y + 40.0 - (h3 - 10.0) * up
			return Rect2(r.get_center().x - w3 * 0.5, top, w3, h3)


func _tiro_shoot() -> void:
	if float(g["cool"]) > 0.0 or float(g["reload"]) > 0.0:
		return
	if int(g["mag"]) <= 0:
		g["reload"] = 1.0
		_snd_play("entreno_recarga", -4.0, 1.15)
		return
	g["cool"] = 0.17
	g["mag"] = int(g["mag"]) - 1
	g["recoil"] = 1.0
	var aim: Vector2 = g["aim"]
	var cam: float = float(g["cam"])
	var wp: Vector2 = aim + Vector2(cam, 0)
	g["shots"].append({"b": aim, "life": 0.08})
	g["flash"] = 1.0
	shake = maxf(shake, 0.12)
	_snd_play("entreno_disparo", -2.0, rng.randf_range(0.94, 1.06))
	# casquillo que sale despedido a la derecha y suena al caer en la barra
	var H: float = field.size.y
	var W: float = field.size.x
	var root := Vector2(W * 0.56, H + 60.0)
	var dir: Vector2 = (aim - root).normalized()
	var ej: Vector2 = root + dir * 300.0
	g["shells"].append({"p": ej, "v": Vector2(rng.randf_range(380.0, 520.0), rng.randf_range(-720.0, -560.0)), "rot": 0.0,
		"rv": rng.randf_range(14.0, 22.0), "life": 0.9, "floor": float(g["cy"]) + 40.0, "bounced": false})
	var tip: Vector2 = root + dir * 520.0
	for k in 4:
		g["smoke"].append({"p": tip + dir * k * 14.0, "v": dir * rng.randf_range(40.0, 120.0) + Vector2(rng.randf_range(-30, 30), -40.0),
			"r": rng.randf_range(14.0, 24.0), "life": 0.7, "max": 0.7})
	if int(g["mag"]) == 0:
		g["reload"] = 1.05
		_float("¡RECARGA!", _fire_c() + Vector2(0, -150), Hud.C_YELLOW, 36)
		_snd_play("entreno_recarga", -4.0, 1.15)
	# la figura de delante que esté bajo la mira (parapetos de la calle primero)
	var best: Dictionary = {}
	var best_layer: int = -1
	for s in g["slots"]:
		var f: Dictionary = s["fig"]
		if f.is_empty() or bool(f["hit"]) or _tiro_up(f) < 0.55:
			continue
		var br: Rect2 = _tiro_board(s)
		if br.grow(6.0).has_point(wp) and int(s["layer"]) > best_layer:
			best = s
			best_layer = int(s["layer"])
	if best.is_empty():
		var holes: Array = g["holes"]
		holes.append(wp)
		if holes.size() > 40:
			holes.pop_front()
		_burst(aim, Color(0.75, 0.62, 0.48, 0.8), 8, 220.0, 7.0, 700.0, 0.45, 1)
		_burst(aim, Color(1.0, 0.9, 0.5), 5, 300.0, 4.0, 900.0, 0.18, 1)
		g["smoke"].append({"p": aim, "v": Vector2(0, -30), "r": 16.0, "life": 0.5, "max": 0.5, "world": false, "dust": true})
		_snd_play("clac", -10.0, 0.8)
		return
	var f2: Dictionary = best["fig"]
	var br2: Rect2 = _tiro_board(best)
	_tiro_shatter(best, wp)
	f2["hit"] = true
	f2["fall"] = 0.3        # la tabla ya no está: la sustituyen sus trozos
	_snd_play("entreno_astillas", -3.0, rng.randf_range(0.92, 1.08))
	var c: Vector2 = Vector2(aim.x, aim.y)
	if bool(f2["friend"]):
		g["friends"] = int(g["friends"]) + 1
		_float("¡ES UN AMIGO!", c + Vector2(0, -60), Hud.C_LOSS, 44)
		_voice("oh")
		shake = 0.4
		_burst(c, Color("#3FA8FF"), 10, 380.0, 9.0, 900.0, 0.7, 1)
	else:
		g["hits"] = int(g["hits"]) + 1
		# en la cabeza (tercio de arriba de la tabla): certero
		var head: bool = wp.y < br2.position.y + br2.size.y * 0.36
		if head:
			g["bulls"] = int(g["bulls"]) + 1
			_float("¡CERTERO!", c + Vector2(0, -60), Hud.C_YELLOW, 46)
			_burst(c, Color("#FFE23B"), 6, 280.0, 16.0, 0.0, 0.5, 3)
		else:
			_float("+1", c + Vector2(0, -50), Hud.C_GAIN, 44)
		_burst(c, Color("#C98B4E"), 10, 520.0, 6.0, 1300.0, 0.7, 1)
		_burst(c, Color("#FFF2C0"), 1, 0.0, 70.0, 0.0, 0.16, 3)
		_snd_play("entreno_diana", -8.0, rng.randf_range(0.9, 1.05))
	_update_score()


## La diana revienta: la tabla se parte en triángulos que llevan su trozo de pintura (diana,
## figura y canto) y salen despedidos desde el impacto, girando, y caen.
func _tiro_shatter(s: Dictionary, hit: Vector2) -> void:
	var f: Dictionary = s["fig"]
	var b: Rect2 = _tiro_board(s)
	var inner: Rect2 = b.grow(-12.0)
	var dc := Vector2(inner.get_center().x, inner.position.y + inner.size.y * 0.42)
	var dr: float = minf(inner.size.x, inner.size.y) * 0.46
	var art: Array = f["art"]
	var sh: Dictionary = _sheet(String(art[0]))
	var spr := Rect2()
	var src := Rect2()
	var ts := Vector2.ONE
	if not sh.is_empty():
		var hh: float = inner.size.y * 1.02
		var ww: float = hh * float(sh["w"]) / float(sh["h"])
		if ww > inner.size.x * 1.15:
			ww = inner.size.x * 1.15
			hh = ww * float(sh["h"]) / float(sh["w"])
		spr = Rect2(inner.get_center().x - ww * 0.5, inner.end.y - hh, ww, hh)
		var per_row: int = int(sh["frames"]) / maxi(int(sh["rows"]), 1)
		var idx: int = int(art[1]) * per_row + int(float(f["t"]) * 10.0) % maxi(per_row, 1)
		var cols: int = int(sh["cols"])
		src = Rect2((idx % cols) * float(sh["w"]), (idx / cols) * float(sh["h"]), float(sh["w"]), float(sh["h"]))
		ts = (sh["tex"] as Texture2D).get_size()
	# rejilla de puntos movidos al azar (los bordes se quedan en el borde)
	var nx: int = 3
	var ny: int = 4
	var grid: Array = []
	for j in ny + 1:
		var row: Array = []
		for i in nx + 1:
			var p := Vector2(b.position.x + b.size.x * i / nx, b.position.y + b.size.y * j / ny)
			if i > 0 and i < nx:
				p.x += rng.randf_range(-0.3, 0.3) * b.size.x / nx
			if j > 0 and j < ny:
				p.y += rng.randf_range(-0.3, 0.3) * b.size.y / ny
			row.append(p)
		grid.append(row)
	for j in ny:
		for i in nx:
			var a: Vector2 = grid[j][i]
			var bb: Vector2 = grid[j][i + 1]
			var c: Vector2 = grid[j + 1][i + 1]
			var d: Vector2 = grid[j + 1][i]
			var tris: Array = [[a, bb, c], [a, c, d]] if rng.randf() < 0.5 else [[a, bb, d], [bb, c, d]]
			for tri in tris:
				var cen: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
				var pts := PackedVector2Array()
				var uvs := PackedVector2Array()
				for q in tri:
					pts.append((q as Vector2) - cen)
					if spr.size.x > 0.0:
						var k: Vector2 = (((q as Vector2) - spr.position) / spr.size).clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99))
						uvs.append((src.position + k * src.size) / ts)
				# color del contrachapado en ese trozo: anillos de la diana o madera
				var dd: float = cen.distance_to(dc)
				var base := Color("#E7D3B0")
				if dd < dr:
					base = Color("#C8402E") if int(dd / (dr * 0.24)) % 2 == 0 else Color("#F2E6CC")
				var away: Vector2 = (cen - hit)
				var dist: float = away.length()
				var pw: float = clampf(1.0 - dist / 260.0, 0.25, 1.0)
				var v: Vector2 = away.normalized() * rng.randf_range(260.0, 620.0) * pw + Vector2(rng.randf_range(-60, 60), -rng.randf_range(160.0, 380.0))
				g["debris"].append({"p": cen, "v": v, "rot": float(f["tilt"]), "rv": rng.randf_range(-9.0, 9.0), "pts": pts, "uvs": uvs,
					"col": base, "tex": sh.get("tex"), "life": rng.randf_range(0.8, 1.1)})
	# astillas finas y polvo de serrín
	for k in 14:
		var a2: float = rng.randf() * TAU
		g["debris"].append({"p": hit, "v": Vector2(cos(a2), sin(a2)) * rng.randf_range(300.0, 800.0) - Vector2(0, 200.0), "rot": a2,
			"rv": rng.randf_range(-20.0, 20.0), "pts": PackedVector2Array([Vector2(-14, -2), Vector2(14, -1), Vector2(12, 2), Vector2(-14, 2)]),
			"uvs": PackedVector2Array(), "col": Color("#D9B98A"), "tex": null, "life": rng.randf_range(0.4, 0.8)})
	g["smoke"].append({"p": hit, "v": Vector2(0, -60), "r": 50.0, "life": 0.6, "max": 0.6, "world": true, "dust": true})


func _tiro_fx_step(delta: float) -> void:
	g["flash"] = maxf(float(g["flash"]) - delta * 12.0, 0.0)
	for i in range(g["debris"].size() - 1, -1, -1):
		var d: Dictionary = g["debris"][i]
		d["v"] = (d["v"] as Vector2) + Vector2(0, 1700.0) * delta
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * delta
		d["rot"] = float(d["rot"]) + float(d["rv"]) * delta
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			g["debris"].remove_at(i)
	for i in range(g["smoke"].size() - 1, -1, -1):
		var sm: Dictionary = g["smoke"][i]
		sm["p"] = (sm["p"] as Vector2) + (sm["v"] as Vector2) * delta
		sm["v"] = (sm["v"] as Vector2) * (1.0 - 2.0 * delta)
		sm["r"] = float(sm["r"]) + 50.0 * delta
		sm["life"] = float(sm["life"]) - delta
		if float(sm["life"]) <= 0.0:
			g["smoke"].remove_at(i)
	for i in range(g["shells"].size() - 1, -1, -1):
		var e: Dictionary = g["shells"][i]
		e["v"] = (e["v"] as Vector2) + Vector2(0, 2400.0) * delta
		e["p"] = (e["p"] as Vector2) + (e["v"] as Vector2) * delta
		e["rot"] = float(e["rot"]) + float(e["rv"]) * delta
		if float((e["p"] as Vector2).y) > float(e["floor"]) and float((e["v"] as Vector2).y) > 0.0:
			if not bool(e["bounced"]):
				_snd_play("entreno_casquillo", -12.0, rng.randf_range(0.9, 1.15), 0.05)
			e["bounced"] = true
			e["v"] = Vector2(float((e["v"] as Vector2).x) * 0.5, -float((e["v"] as Vector2).y) * 0.35)
		e["life"] = float(e["life"]) - delta
		if float(e["life"]) <= 0.0:
			g["shells"].remove_at(i)


func _tiro_debris_draw() -> void:
	for d in g["debris"]:
		var k: float = clampf(float(d["life"]) / 0.25, 0.0, 1.0)
		_xf_local(d["p"], float(d["rot"]), Vector2.ONE)
		var pts: PackedVector2Array = d["pts"]
		var col: Color = d["col"]
		col.a = k
		field.draw_colored_polygon(_offset(pts, Vector2(6, 8)), Color(0, 0, 0, 0.25 * k))
		field.draw_colored_polygon(pts, col)
		var uvs: PackedVector2Array = d["uvs"]
		if uvs.size() == pts.size() and d["tex"] != null:
			field.draw_colored_polygon(pts, Color(0.93, 0.86, 0.76, k), uvs, d["tex"])
		var outl := PackedVector2Array(pts)
		outl.append(pts[0])
		field.draw_polyline(outl, Color(0.42, 0.29, 0.17, 0.9 * k), 3.0, true)
	_xf_reset()


func _tiro_smoke_draw(world: bool) -> void:
	for sm in g["smoke"]:
		if bool(sm.get("world", false)) != world:
			continue
		var k: float = float(sm["life"]) / float(sm["max"])
		var col: Color = Color(0.85, 0.75, 0.6, 0.45 * k) if bool(sm.get("dust", false)) else Color(0.9, 0.9, 0.92, 0.35 * k)
		field.draw_circle(sm["p"], sm["r"], col)
		field.draw_circle((sm["p"] as Vector2) + Vector2(-float(sm["r"]) * 0.3, -float(sm["r"]) * 0.3), float(sm["r"]) * 0.6, Color(1, 1, 1, col.a * 0.5))


func _tiro_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var cam: float = float(g["cam"])
	var fy0: float = g["fy0"]
	var fy1: float = g["fy1"]
	var cy: float = g["cy"]
	# fondo del hangar donde está montada la calle de entrenamiento
	field.draw_rect(Rect2(0, 0, W, fy0 + 30.0), Color("#2B3348"))
	_tex_poly(Rect2(-cam * 0.3, 0, W * 3.0, fy0 + 30.0), "chapa", 220.0, Color(0.42, 0.46, 0.56))
	for k in 4:
		var lx: float = fposmod(k * 300.0 - cam * 0.3, W + 300.0) - 150.0
		field.draw_circle(Vector2(lx, fy0 - 40.0), 26.0, Color(1.0, 0.95, 0.75, 0.9))
		field.draw_circle(Vector2(lx, fy0 - 40.0), 50.0, Color(1.0, 0.95, 0.7, 0.12))
	_xf = Transform2D(0.0, Vector2(-cam, 0))
	_xf_reset()
	# acera y calle
	_tex_poly(Rect2(cam - 10.0, fy1 - 6.0, W + 20.0, 60.0), "hormigon", 160.0, Color(0.92, 0.9, 0.86))
	_tex_poly(Rect2(cam - 10.0, fy1 + 54.0, W + 20.0, cy - fy1), "asfalto", 300.0, Color(0.85, 0.86, 0.9))
	field.draw_rect(Rect2(cam - 10.0, fy1 + 50.0, W + 20.0, 10.0), Color(0.55, 0.55, 0.52))
	for k in 6:
		var dx: float = floor(cam / 260.0) * 260.0 + k * 260.0
		field.draw_rect(Rect2(dx, (fy1 + cy) * 0.5 + 30.0, 130.0, 12.0), Color(1, 1, 1, 0.65))
	# tres fachadas
	for sec in 3:
		if absf(sec * W - cam) < W + 10.0:
			_tiro_facade(sec)
	for s in g["slots"]:
		if String(s["kind"]) != "cover" and absf(int(s["sec"]) * W - cam) < W + 10.0:
			_tiro_slot_draw(s)
	# agujeros de bala en las paredes
	for hp in g["holes"]:
		field.draw_circle(hp, 6.0, Color(0.1, 0.08, 0.07, 0.85))
		field.draw_arc(hp, 7.0, 0.0, TAU, 12, Color(1, 1, 1, 0.25), 2.0, true)
	# figuras de la calle y sus parapetos, de atrás adelante
	for s in g["slots"]:
		if String(s["kind"]) == "cover" and absf(int(s["sec"]) * W - cam) < W + 10.0:
			_tiro_fig(s)
			_tiro_cover(g["covers"][int(s["cover"])])
	_tiro_debris_draw()
	_tiro_smoke_draw(true)
	_xf = Transform2D.IDENTITY
	_xf_reset()
	# luz cálida de tarde desde arriba a la izquierda y viñeta suave
	field.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, cy), Vector2(0, cy)]),
		PackedColorArray([Color(1.0, 0.85, 0.55, 0.16), Color(1.0, 0.85, 0.55, 0.02), Color(0.1, 0.1, 0.25, 0.14), Color(0.3, 0.2, 0.1, 0.05)]))
	for i in 5:
		field.draw_rect(Rect2(i * 9.0, 0, W - i * 18.0, cy), Color(0, 0, 0, 0.05), false, 18.0)
	# barra del puesto de tiro
	_tex_poly(Rect2(0, cy, W, H - cy), "madera", 260.0, Color(0.78, 0.6, 0.45))
	field.draw_rect(Rect2(0, cy, W, 22.0), Color("#8B5A2B"))
	field.draw_rect(Rect2(0, cy, W, 6.0), Color(1, 1, 1, 0.25))
	field.draw_rect(Rect2(0, cy + 22.0, W, 14.0), Color(0, 0, 0, 0.3))
	# disparos y fusil apuntando a la mira
	var aim: Vector2 = g["aim"]
	var root := Vector2(W * 0.56, H + 60.0)
	var dir: Vector2 = (aim - root).normalized()
	var rec: float = float(g["recoil"])
	var tip: Vector2 = root - dir * rec * 30.0 + dir * 520.0
	for sh in g["shots"]:
		field.draw_line(tip, sh["b"], Color(1.0, 0.95, 0.6, 0.85), 6.0, true)
		field.draw_line(tip, sh["b"], Color(1, 1, 1, 0.9), 2.0, true)
	_rifle(root - dir * rec * 30.0, dir)
	# fogonazo en estrella delante de la boca del cañón
	var fl: float = float(g["flash"])
	if fl > 0.0:
		var side: Vector2 = dir.orthogonal()
		var star := PackedVector2Array()
		for k in 12:
			var a: float = k * TAU / 12.0 + gt * 7.0
			var rr: float = (70.0 if k % 2 == 0 else 26.0) * (0.6 + 0.4 * fl)
			star.append(tip + dir * 30.0 + (dir * cos(a) * 1.5 + side * sin(a)) * rr)
		field.draw_colored_polygon(star, Color(1.0, 0.75, 0.25, 0.85 * fl))
		field.draw_circle(tip + dir * 26.0, 30.0 * fl, Color(1.0, 0.95, 0.7, fl))
		field.draw_circle(tip + dir * 20.0, 120.0 * fl, Color(1.0, 0.8, 0.4, 0.15 * fl))
	_tiro_smoke_draw(false)
	# casquillos de latón
	for e in g["shells"]:
		_xf_local(e["p"], float(e["rot"]), Vector2.ONE)
		field.draw_rect(Rect2(-6, -14, 12, 28), Color("#D8A93B"))
		field.draw_rect(Rect2(-6, -14, 4, 28), Color(1, 1, 0.8, 0.5))
		field.draw_rect(Rect2(-7, 10, 14, 5), Color("#9C7322"))
		_xf_reset()
	# mira
	var hot: bool = false
	for s in g["slots"]:
		var f: Dictionary = s["fig"]
		if not f.is_empty() and not bool(f["hit"]) and _tiro_up(f) > 0.55 and _tiro_board(s).has_point(aim + Vector2(cam, 0)):
			hot = true
	var mc: Color = Color("#FF3B4E") if hot else Color.WHITE
	field.draw_arc(aim, 38.0, 0.0, TAU, 40, Color(0, 0, 0, 0.5), 9.0, true)
	field.draw_arc(aim, 38.0, 0.0, TAU, 40, mc, 4.0, true)
	for i in 4:
		var a: float = i * PI / 2.0
		field.draw_line(aim + Vector2.from_angle(a) * 16.0, aim + Vector2.from_angle(a) * 54.0, Color(0, 0, 0, 0.5), 8.0)
		field.draw_line(aim + Vector2.from_angle(a) * 16.0, aim + Vector2.from_angle(a) * 54.0, mc, 4.0)
	field.draw_circle(aim, 4.0, mc)
	# golpe recibido: borde rojo
	if float(g["hurt"]) > 0.0:
		var hc := Color(0.9, 0.05, 0.1, 0.45 * float(g["hurt"]))
		field.draw_rect(Rect2(0, 0, W, H), hc, false, 40.0)
	# balas del cargador junto al botón
	var f2: Vector2 = _fire_c()
	for i in TIRO_MAG:
		var bx: float = f2.x - 120.0 + i * 30.0
		var by: float = f2.y - FIRE_R - 62.0
		var full: bool = i < int(g["mag"])
		field.draw_rect(Rect2(bx, by, 14, 34), Color("#C9A13B") if full else Color(0.2, 0.22, 0.3, 0.7))
		field.draw_circle(Vector2(bx + 7, by), 7.0, Color("#B87333") if full else Color(0.2, 0.22, 0.3, 0.7))
	if float(g["reload"]) > 0.0:
		field.draw_arc(f2, FIRE_R + 16.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - float(g["reload"]) / 1.05), 40, Hud.C_YELLOW, 10.0, true)
	_draw_pad(tr("FUEGO"))


## Polígono con textura en coordenadas del mundo (las piezas casan entre sí)
func _tex_poly(r: Rect2, tex: String, tile: float, mod: Color = Color.WHITE) -> void:
	var tx: Texture2D = _t(tex)
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if tx == null:
		field.draw_colored_polygon(pts, mod)
		return
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(p / tile)
	field.draw_colored_polygon(pts, mod, uvs, tx)


func _tiro_facade(sec: int) -> void:
	var W: float = field.size.x
	var ox: float = sec * W
	var fy0: float = g["fy0"]
	var fy1: float = g["fy1"]
	var r := Rect2(ox, fy0, W, fy1 - fy0)
	match sec:
		0:
			_tex_poly(r, "ladrillo", 200.0, Color(1.0, 0.92, 0.88))
			field.draw_rect(Rect2(ox, fy0, W, 26.0), Color("#5B3A2E"))
			field.draw_rect(Rect2(ox, (fy0 + fy1) * 0.5 + 4.0, W, 16.0), Color("#D9CDB8"))
		1:
			_tex_poly(r, "madera_refugio", 150.0, Color(1.0, 0.9, 0.78))
			field.draw_rect(Rect2(ox, fy0, W, 30.0), Color("#3E5C3A"))
			# toldo a rayas sobre el escaparate
			var ay: float = fy1 - (fy1 - fy0) * 0.5 + 6.0
			for k in 8:
				var col: Color = Color("#E8344E") if k % 2 == 0 else Color("#F6F1E4")
				var x0: float = ox + 40.0 + k * (W - 80.0) / 8.0
				var pts := PackedVector2Array([Vector2(x0, ay), Vector2(x0 + (W - 80.0) / 8.0, ay), Vector2(x0 + (W - 80.0) / 8.0 + 8.0, ay + 54.0), Vector2(x0 + 8.0, ay + 54.0)])
				field.draw_colored_polygon(pts, col)
			field.draw_rect(Rect2(ox + 40.0, ay + 50.0, W - 72.0, 8.0), Color(0, 0, 0, 0.25))
			var sign := tr("TIENDA")
			var sw: float = _font.get_string_size(sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
			field.draw_rect(Rect2(ox + W * 0.5 - sw * 0.5 - 20.0, ay - 64.0, sw + 40.0, 54.0), Color("#1B2A4A"))
			field.draw_string(_font, Vector2(ox + W * 0.5 - sw * 0.5, ay - 22.0), sign, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Hud.C_YELLOW)
		2:
			_tex_poly(r, "chapa", 180.0, Color(0.8, 0.88, 0.92))
			field.draw_rect(Rect2(ox, fy0, W, 24.0), Color("#56603A"))
			field.draw_rect(Rect2(ox + 30.0, fy0 + 30.0, 16.0, fy1 - fy0 - 30.0), Color(0.3, 0.33, 0.36))
			field.draw_rect(Rect2(ox + W - 46.0, fy0 + 30.0, 16.0, fy1 - fy0 - 30.0), Color(0.3, 0.33, 0.36))
	# separación entre decorados: puntal de madera
	field.draw_rect(Rect2(ox - 8.0, fy0 - 10.0, 16.0, fy1 - fy0 + 20.0), Color("#6B4A2B"))
	field.draw_rect(Rect2(ox - 8.0, fy0 - 10.0, 5.0, fy1 - fy0 + 20.0), Color(1, 1, 1, 0.15))


func _tiro_slot_draw(s: Dictionary) -> void:
	var r: Rect2 = s["r"]
	var op: float = float(s["open"])
	var sec: int = int(s["sec"])
	var wall: String = ["ladrillo", "madera_refugio", "chapa"][sec]
	var wall_tile: float = [200.0, 150.0, 180.0][sec]
	var wall_mod: Color = [Color(1.0, 0.92, 0.88), Color(1.0, 0.9, 0.78), Color(0.8, 0.88, 0.92)][sec]
	# hueco oscuro con un poco de luz de dentro
	field.draw_rect(r, Color("#151A26"))
	field.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.35)), Color(0.25, 0.22, 0.2, 0.6))
	if String(s["kind"]) == "win":
		_tiro_fig(s)
		# la pared tapa la parte de la figura que aún no ha subido
		var band: float = minf(200.0, float(g["fy1"]) - r.end.y - 6.0)
		if band > 0.0:
			_tex_poly(Rect2(r.position.x - 4.0, r.end.y, r.size.x + 8.0, band), wall, wall_tile, wall_mod)
		# marco, alféizar y contraventanas (se abren antes de que asome la figura)
		field.draw_rect(r.grow(4.0), Color("#F2EEE4"), false, 9.0)
		field.draw_rect(Rect2(r.position.x - 14.0, r.end.y, r.size.x + 28.0, 14.0), Color("#E2DACB"))
		field.draw_rect(Rect2(r.position.x - 14.0, r.end.y + 14.0, r.size.x + 28.0, 6.0), Color(0, 0, 0, 0.25))
		var sh_w: float = r.size.x * 0.5
		for side in 2:
			var hx: float = r.position.x if side == 0 else r.end.x
			var w: float = sh_w * (1.0 - op * 1.75)
			var d: float = -1.0 if side == 0 else 1.0
			var col: Color = [Color("#2F7D4A"), Color("#2A6FB0"), Color("#9C3B2E")][sec]
			if w > 0.0:
				var x0: float = hx if side == 0 else hx - w
				field.draw_rect(Rect2(x0, r.position.y, w, r.size.y), col)
				for k in 5:
					field.draw_line(Vector2(x0 + 4.0, r.position.y + 12.0 + k * r.size.y / 5.0), Vector2(x0 + w - 4.0, r.position.y + 12.0 + k * r.size.y / 5.0), col.darkened(0.3), 3.0)
			else:
				# abierta: pegada a la pared, vista de canto
				var w2: float = minf(-w, sh_w * 0.7)
				var x1: float = hx + d * 6.0 if side == 1 else hx - 6.0 - w2
				field.draw_rect(Rect2(x1, r.position.y, w2, r.size.y), col.darkened(0.15))
	else:
		_tiro_fig(s)
		# puerta: hoja de madera que se abre hacia dentro (se estrecha)
		var dw: float = r.size.x * (1.0 - op * 0.85)
		_tex_poly(Rect2(r.position.x, r.position.y, dw, r.size.y), "madera", 160.0, Color(0.62, 0.42, 0.28))
		if dw > 30.0:
			field.draw_rect(Rect2(r.position.x + dw * 0.15, r.position.y + r.size.y * 0.1, dw * 0.7, r.size.y * 0.35), Color(0, 0, 0, 0.18), false, 4.0)
			field.draw_rect(Rect2(r.position.x + dw * 0.15, r.position.y + r.size.y * 0.55, dw * 0.7, r.size.y * 0.35), Color(0, 0, 0, 0.18), false, 4.0)
			field.draw_circle(Vector2(r.position.x + dw - 18.0, r.get_center().y), 7.0, Color("#E6C34A"))
		field.draw_rect(r.grow(5.0), Color("#F2EEE4"), false, 10.0)


## Figura de contrachapado: peluche zombi (enemigo) o soldadito amigo pintados
func _tiro_fig(s: Dictionary) -> void:
	var f: Dictionary = s["fig"]
	if f.is_empty() or _tiro_up(f) <= 0.01:
		return
	var b: Rect2 = _tiro_board(s)
	var rot: float = float(f["tilt"])
	if bool(f["hit"]):
		rot += float(f["fall"]) * 2.4 * (1.0 if int(s["sec"]) % 2 == 0 else -1.0)
	var pivot := Vector2(b.get_center().x, b.end.y)
	_xf_local(pivot, rot, Vector2.ONE)
	var lb := Rect2(b.position - pivot, b.size)
	# sombra, tabla con canto y la pintura encima
	field.draw_rect(Rect2(lb.position + Vector2(8, 8), lb.size), Color(0, 0, 0, 0.3))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#E7D3B0")
	sb.set_corner_radius_all(22)
	sb.border_color = Color("#6B4A2B")
	sb.set_border_width_all(6)
	sb.anti_aliasing = true
	field.draw_style_box(sb, lb)
	var inner: Rect2 = lb.grow(-12.0)
	# diana pintada en todas las tablas, amigas o enemigas
	var dc := Vector2(inner.get_center().x, inner.position.y + inner.size.y * 0.42)
	var dr: float = minf(inner.size.x, inner.size.y) * 0.46
	for j in 4:
		field.draw_circle(dc, dr * (1.0 - j * 0.24), Color("#C8402E") if j % 2 == 0 else Color("#F2E6CC"))
	field.draw_circle(dc, dr * 0.12, Color("#1B2A4A"))
	# figura con la misma pintura apagada para todos (no basta el color para distinguirlos)
	var art: Array = f["art"]
	var sh: Dictionary = _sheet(String(art[0]))
	if not sh.is_empty():
		var hh: float = inner.size.y * 1.02
		var ww: float = hh * float(sh["w"]) / float(sh["h"])
		if ww > inner.size.x * 1.15:
			ww = inner.size.x * 1.15
			hh = ww * float(sh["h"]) / float(sh["w"])
		var per_row: int = int(sh["frames"]) / maxi(int(sh["rows"]), 1)
		var fi: int = int(float(f["t"]) * 10.0) % maxi(per_row, 1) if not bool(f["hit"]) else 0
		var idx: int = int(art[1]) * per_row + fi
		var cols: int = int(sh["cols"])
		var src := Rect2((idx % cols) * float(sh["w"]), (idx / cols) * float(sh["h"]), float(sh["w"]), float(sh["h"]))
		field.draw_texture_rect_region(sh["tex"], Rect2(inner.get_center().x - ww * 0.5, inner.end.y - hh, ww, hh), src, Color(0.93, 0.86, 0.76))
	# vetas y clavos de la tabla
	field.draw_circle(lb.position + Vector2(16, 16), 4.0, Color("#8A8F96"))
	field.draw_circle(Vector2(lb.end.x - 16, lb.position.y + 16), 4.0, Color("#8A8F96"))
	_xf_reset()


func _tiro_cover(cv: Dictionary) -> void:
	var r: Rect2 = cv["r"]
	_shadow(Vector2(r.get_center().x, r.end.y), r.size.x * 0.55, 18.0, 0.35)
	match String(cv["kind"]):
		"bidones":
			for i in 2:
				var br := Rect2(r.position.x + i * r.size.x * 0.5 + 4.0, r.position.y, r.size.x * 0.5 - 8.0, r.size.y)
				var col: Color = Color("#2A6FB0") if i == 0 else Color("#C8402E")
				_cylinder(br, col)
				# aros, tapa elíptica con tapón y churretes de óxido
				for k in 2:
					var ry: float = br.position.y + br.size.y * (0.3 + 0.4 * k)
					field.draw_rect(Rect2(br.position.x, ry - 4.0, br.size.x, 9.0), col.darkened(0.35))
					field.draw_rect(Rect2(br.position.x, ry - 4.0, br.size.x, 3.0), Color(1, 1, 1, 0.18))
				_ellipse(Vector2(br.get_center().x, br.position.y + 2.0), br.size.x * 0.5, 9.0, col.lightened(0.15))
				_ellipse(Vector2(br.get_center().x, br.position.y + 2.0), br.size.x * 0.38, 6.0, col.darkened(0.25))
				field.draw_circle(Vector2(br.position.x + br.size.x * 0.68, br.position.y + 1.0), 5.0, Color("#B8BEC6"))
				field.draw_rect(Rect2(br.position.x + br.size.x * 0.3, br.position.y + 14.0, 4.0, 22.0), Color(0.45, 0.25, 0.1, 0.45))
				field.draw_rect(br, Color("#1B2A4A"), false, 3.0)
		"coche":
			var body := PackedVector2Array([Vector2(r.position.x, r.end.y - 20.0), Vector2(r.position.x, r.position.y + 50.0),
				Vector2(r.position.x + 40.0, r.position.y + 40.0), Vector2(r.position.x + 60.0, r.position.y),
				Vector2(r.end.x - 60.0, r.position.y), Vector2(r.end.x - 30.0, r.position.y + 40.0), Vector2(r.end.x, r.position.y + 50.0), Vector2(r.end.x, r.end.y - 20.0)])
			var top_c := Color("#FF7A70")
			var bot_c := Color("#B8322E")
			var cols := PackedColorArray()
			for q in body:
				cols.append(top_c.lerp(bot_c, clampf((q.y - r.position.y) / r.size.y, 0.0, 1.0)))
			field.draw_polygon(body, cols)
			# lunas con reflejo diagonal
			var glass := PackedVector2Array([Vector2(r.position.x + 66.0, r.position.y + 40.0), Vector2(r.position.x + 70.0, r.position.y + 8.0),
				Vector2(r.end.x - 70.0, r.position.y + 8.0), Vector2(r.end.x - 40.0, r.position.y + 40.0)])
			field.draw_polygon(glass, PackedColorArray([Color("#5E9CC8"), Color("#BFE6FA"), Color("#BFE6FA"), Color("#5E9CC8")]))
			field.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + 92.0, r.position.y + 40.0), Vector2(r.position.x + 110.0, r.position.y + 8.0),
				Vector2(r.position.x + 124.0, r.position.y + 8.0), Vector2(r.position.x + 106.0, r.position.y + 40.0)]), Color(1, 1, 1, 0.45))
			field.draw_line(Vector2(r.get_center().x, r.position.y + 6.0), Vector2(r.get_center().x, r.position.y + 42.0), Color("#8E2622"), 6.0)
			# brillo de la chapa, puertas, tirador, faros y parachoques
			field.draw_line(Vector2(r.position.x + 8.0, r.position.y + 56.0), Vector2(r.end.x - 8.0, r.position.y + 56.0), Color(1, 1, 1, 0.45), 4.0)
			field.draw_line(Vector2(r.get_center().x, r.position.y + 44.0), Vector2(r.get_center().x, r.end.y - 26.0), Color(0.45, 0.1, 0.1, 0.6), 3.0)
			field.draw_rect(Rect2(r.get_center().x - 30.0, r.position.y + 64.0, 18.0, 5.0), Color(0.3, 0.06, 0.06, 0.7))
			field.draw_rect(Rect2(r.get_center().x + 14.0, r.position.y + 64.0, 18.0, 5.0), Color(0.3, 0.06, 0.06, 0.7))
			field.draw_rect(Rect2(r.position.x - 4.0, r.end.y - 30.0, r.size.x + 8.0, 12.0), Color("#C9D0D8"))
			field.draw_rect(Rect2(r.position.x - 4.0, r.end.y - 30.0, r.size.x + 8.0, 4.0), Color(1, 1, 1, 0.6))
			var outl := PackedVector2Array(body)
			outl.append(body[0])
			field.draw_polyline(outl, Color("#1B2A4A"), 4.0, true)
			for wx in [r.position.x + 44.0, r.end.x - 44.0]:
				field.draw_circle(Vector2(wx, r.end.y - 16.0), 28.0, Color("#141418"))
				field.draw_circle(Vector2(wx, r.end.y - 16.0), 14.0, Color("#C9D0D8"))
				field.draw_circle(Vector2(wx - 3.0, r.end.y - 19.0), 6.0, Color(1, 1, 1, 0.7))
				for k in 5:
					var a: float = k * TAU / 5.0
					field.draw_line(Vector2(wx, r.end.y - 16.0), Vector2(wx, r.end.y - 16.0) + Vector2.from_angle(a) * 12.0, Color("#7A828C"), 2.0)
			field.draw_circle(Vector2(r.end.x - 8.0, r.position.y + 64.0), 8.0, Color("#FFE23B"))
			field.draw_circle(Vector2(r.end.x - 8.0, r.position.y + 64.0), 18.0, Color(1.0, 0.95, 0.5, 0.18))
			field.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 58.0, 8.0, 12.0), Color("#E8344E"))
		"cajas":
			for i in 3:
				var cr := Rect2(r.position.x + (i % 2) * r.size.x * 0.5 + (16.0 if i == 2 else 0.0), r.position.y + (r.size.y * 0.5 if i < 2 else 0.0) - (0.0 if i < 2 else 4.0), r.size.x * 0.5 - 4.0, r.size.y * 0.5)
				if i == 2:
					cr.position.x = r.get_center().x - cr.size.x * 0.5
				_tex_poly(cr, "madera", 120.0, Color(0.85, 0.66, 0.45))
				field.draw_line(cr.position, cr.end, Color(0.4, 0.26, 0.14), 5.0)
				field.draw_line(Vector2(cr.end.x, cr.position.y), Vector2(cr.position.x, cr.end.y), Color(0.4, 0.26, 0.14), 5.0)
				field.draw_rect(cr, Color("#4A2E12"), false, 5.0)
		"sacos":
			_sandbags(Rect2(r.position.x, r.position.y + 10.0, r.size.x, r.size.y - 10.0), 3)


## Cilindro (bidón) con sombreado de izquierda a derecha
func _cylinder(r: Rect2, col: Color) -> void:
	var n: int = 8
	for i in n:
		var x0: float = r.position.x + r.size.x * i / n
		var t: float = (i + 0.5) / n
		var k: float = 0.75 + 0.45 * sin(t * PI * 0.9 + 0.25) - 0.25 * t
		field.draw_rect(Rect2(x0, r.position.y, r.size.x / n + 0.6, r.size.y), Color(col.r * k, col.g * k, col.b * k))
	field.draw_rect(Rect2(r.position.x + r.size.x * 0.22, r.position.y + 8.0, r.size.x * 0.08, r.size.y - 16.0), Color(1, 1, 1, 0.3))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = i * TAU / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	field.draw_colored_polygon(pts, col)


## Fusil del puesto de tiro en primera persona: ancho abajo (cerca) y estrecho en la boca
func _rifle(root: Vector2, dir: Vector2) -> void:
	var side: Vector2 = dir.orthogonal()
	var L0: float = 0.0
	var L1: float = 520.0
	var w0: float = 74.0
	var w1: float = 16.0
	var at := func(t: float, off: float) -> Vector2:
		var w: float = lerpf(w0, w1, t)
		return root + dir * lerpf(L0, L1, t) + side * off * w
	# culata y guardamanos de madera con veta
	var wood := PackedVector2Array([at.call(0.0, -1.0), at.call(0.58, -1.0), at.call(0.58, 1.0), at.call(0.0, 1.0)])
	field.draw_colored_polygon(_offset(wood, Vector2(12, 14)), Color(0, 0, 0, 0.32))
	var wt: Texture2D = _t("madera")
	if wt:
		var uvs := PackedVector2Array()
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			uvs.append(Vector2(q.x * 1.6, q.y * 0.5))
		field.draw_colored_polygon(wood, Color("#5A2A12"))
		field.draw_colored_polygon(wood, Color(0.9, 0.45, 0.22, 0.35), uvs, wt)
	else:
		field.draw_colored_polygon(wood, Color("#6E3A1A"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.0, -0.85), at.call(0.58, -0.85), at.call(0.58, -0.6), at.call(0.0, -0.6)]), Color(1, 0.8, 0.55, 0.35))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.0, 0.6), at.call(0.58, 0.6), at.call(0.58, 1.0), at.call(0.0, 1.0)]), Color(0, 0, 0, 0.22))
	for k in 4:
		var off: float = -0.7 + k * 0.45
		field.draw_line(at.call(0.02, off), at.call(0.55, off + 0.08), Color(0.3, 0.16, 0.06, 0.35), 2.0, true)
	# cajón de mecanismos y cañón pavonado con brillo
	var body := PackedVector2Array([at.call(0.38, -0.75), at.call(0.62, -0.62), at.call(0.62, 0.62), at.call(0.38, 0.75)])
	field.draw_colored_polygon(body, Color("#2E3238"))
	var metal := PackedVector2Array([at.call(0.6, -0.5), at.call(1.0, -0.55), at.call(1.0, 0.55), at.call(0.6, 0.5)])
	field.draw_colored_polygon(metal, Color("#24272C"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.6, -0.5), at.call(1.0, -0.55), at.call(1.0, -0.2), at.call(0.6, -0.18)]), Color("#59606A"))
	field.draw_line(at.call(0.62, -0.38), at.call(0.99, -0.42), Color(1, 1, 1, 0.35), 2.0, true)
	# cerrojo con la bola a la derecha
	field.draw_line(at.call(0.45, 0.7), at.call(0.42, 1.25), Color("#3A3F46"), 7.0, true)
	field.draw_circle(at.call(0.42, 1.3), 11.0, Color("#4A4F57"))
	field.draw_circle(at.call(0.42, 1.3) + Vector2(-3, -3), 4.0, Color(1, 1, 1, 0.4))
	# mira telescópica encima
	var sc0: Vector2 = at.call(0.33, 0.0)
	var sc1: Vector2 = at.call(0.66, 0.0)
	field.draw_line(sc0, sc1, Color("#16181C"), 30.0, true)
	field.draw_line(sc0, sc1, Color("#3D434C"), 18.0, true)
	field.draw_line(sc0 - side * 6.0, sc1 - side * 5.0, Color(1, 1, 1, 0.25), 4.0, true)
	field.draw_circle(sc0, 18.0, Color("#16181C"))
	field.draw_circle(sc0, 12.0, Color("#2F6FA8"))
	field.draw_circle(sc0 + Vector2(-4, -4), 4.0, Color(1, 1, 1, 0.6))
	field.draw_circle(at.call(1.0, 0.0), w1 * 0.55, Color("#0D0E11"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.94, -0.12), at.call(0.98, -0.12), at.call(0.98, 0.12), at.call(0.94, 0.12)]), Color("#E8344E"))
	field.draw_polyline(PackedVector2Array([at.call(0.0, -1.0), at.call(0.58, -1.0), at.call(1.0, -0.55), at.call(1.0, 0.55), at.call(0.58, 1.0), at.call(0.0, 1.0)]), Color(0.07, 0.08, 0.12, 0.9), 4.0, true)


# ============================================================ 2. PUNTERÍA
# 7 dic (Pablo): «se apunta a una diana a lo lejos. La mirilla cuesta mantenerla fija. Hay tiempo
# para disparar a cada diana». Vista por la mira telescópica de un campo de tiro largo: la mira
# se mueve con el joystick y tiembla; manteniendo el botón se contiene la respiración (tiembla
# mucho menos un par de segundos) y al soltarlo sale el disparo. Seis dianas, cada una con su
# tiempo; desde el nivel 3 hay viento y desde el 5 algunas se mueven. Sube el daño a jefes y
# gigantes.

const PUN_TARGETS := 6
const PUN_ZOOM := 2.7
const PUN_WW := 2000.0
const PUN_WH := 1400.0


func _pun_init() -> void:
	var targets: Array = []
	var used: Array = []
	for i in PUN_TARGETS:
		var p := Vector2.ZERO
		for tries in 20:
			p = Vector2(rng.randf_range(220.0, PUN_WW - 220.0), rng.randf_range(705.0, 900.0))
			var ok: bool = true
			for q in used:
				if (q as Vector2).distance_to(p) < 240.0:
					ok = false
			if ok:
				break
		used.append(p)
		var depth: float = clampf((p.y - 700.0) / 200.0, 0.0, 1.0)
		var r: float = lerpf(15.0, 26.0, depth) * (1.0 - 0.02 * L)
		var moving: bool = L >= 5 and rng.randf() < 0.25 + 0.08 * (L - 5)
		targets.append({"p": p, "p0": p, "r": r, "moving": moving, "ph": rng.randf() * TAU, "holes": [], "score": -1, "dist": int(lerpf(300.0, 100.0, depth) / 10.0) * 10})
	var wind: float = 0.0
	if L >= 3:
		wind = rng.randf_range(0.6, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0) * (0.6 + 0.15 * (L - 3))
	g = {"targets": targets, "cur": 0, "aim": Vector2(PUN_WW * 0.5, 780.0), "tt": 0.0, "tlim": 7.0 - 0.22 * L,
		"wait": 0.0, "points": 0, "hold": 0.0, "kick": 0.0, "bullet": {}, "wind": wind, "seed": rng.randf() * 100.0,
		"clouds": [], "last": ""}
	for k in 7:
		g["clouds"].append(Vector3(rng.randf_range(0, PUN_WW), rng.randf_range(80, 380), rng.randf_range(0.6, 1.4)))
	_reset_pad()


func _pun_sway() -> Vector2:
	var a: float = 9.0 + 2.6 * L
	var h: float = float(g["hold"])
	if fire_down and phase == 1 and bool(g.get("armed", false)):
		# contener la respiración: dos segundos firmes; después tiembla más que nunca
		a *= 0.22 if h < 2.0 else 1.0 + (h - 2.0) * 2.2
	var t: float = gt + float(g["seed"])
	var s := Vector2(sin(t * 1.3) * 0.65 + sin(t * 3.1 + 1.0) * 0.25 + sin(t * 7.3) * 0.1,
		sin(t * 1.7 + 0.5) * 0.6 + sin(t * 2.7) * 0.3 + sin(t * 8.1 + 2.0) * 0.1)
	return s * a + Vector2(0, -float(g["kick"]))


func _pun_view() -> Vector2:
	return (g["aim"] as Vector2) + _pun_sway()


func _pun_scope() -> Dictionary:
	var W: float = field.size.x
	var top: float = 330.0 + _safe_top()
	var bottom: float = _pad_y() - JOY_R - 30.0
	var c := Vector2(W * 0.5, (top + bottom) * 0.5)
	return {"c": c, "r": minf(W * 0.47, (bottom - top) * 0.5)}


func _pun_step(delta: float) -> void:
	g["kick"] = maxf(float(g["kick"]) - delta * 90.0, 0.0)
	var aim: Vector2 = g["aim"]
	aim += _joy_vel() * 640.0 * delta
	aim.x = clampf(aim.x, 60.0, PUN_WW - 60.0)
	aim.y = clampf(aim.y, 560.0, 1020.0)
	g["aim"] = aim
	if fire_down and phase == 1 and bool(g.get("armed", false)):
		g["hold"] = float(g["hold"]) + delta
	else:
		g["hold"] = 0.0
	for tg in g["targets"]:
		if bool(tg["moving"]):
			tg["ph"] = float(tg["ph"]) + delta * (0.8 + 0.08 * L)
			tg["p"] = (tg["p0"] as Vector2) + Vector2(sin(float(tg["ph"])) * 140.0, 0)
	# bala en vuelo
	var b: Dictionary = g["bullet"]
	if not b.is_empty():
		b["t"] = float(b["t"]) - delta
		if float(b["t"]) <= 0.0:
			_pun_impact(b)
			g["bullet"] = {}
	if phase != 1:
		return
	if float(g["wait"]) > 0.0:
		g["wait"] = float(g["wait"]) - delta
		if float(g["wait"]) <= 0.0:
			g["cur"] = int(g["cur"]) + 1
			g["tt"] = 0.0
			if int(g["cur"]) >= PUN_TARGETS:
				_finish()
		return
	g["tt"] = float(g["tt"]) + delta
	time_bar.value = clampf(1.0 - float(g["tt"]) / float(g["tlim"]), 0.0, 1.0)
	if float(g["tt"]) >= float(g["tlim"]) and b.is_empty():
		var tg2: Dictionary = g["targets"][int(g["cur"])]
		tg2["score"] = 0
		_float("¡TIEMPO!", _pun_scope()["c"] + Vector2(0, -120), Hud.C_LOSS, 56)
		_voice("oh")
		g["wait"] = 1.0
		_update_score()


func _pun_shoot() -> void:
	if not bool(g.get("armed", false)) or not (g["bullet"] as Dictionary).is_empty() or float(g["wait"]) > 0.0 or int(g["cur"]) >= PUN_TARGETS:
		return
	g["armed"] = false
	var at: Vector2 = _pun_view()
	var tg: Dictionary = g["targets"][int(g["cur"])]
	# el viento empuja más cuanto más lejos está la diana
	var depth: float = clampf((float((tg["p"] as Vector2).y) - 700.0) / 200.0, 0.0, 1.0)
	at.x += float(g["wind"]) * lerpf(26.0, 10.0, depth)
	g["bullet"] = {"at": at, "t": lerpf(0.32, 0.16, depth)}
	g["kick"] = 60.0
	shake = 0.25
	g["hold"] = 0.0
	_snd_play("boom", -12.0, 1.8)
	_snd_play("pew", -4.0, 0.55)


func _pun_impact(b: Dictionary) -> void:
	var tg: Dictionary = g["targets"][int(g["cur"])]
	var at: Vector2 = b["at"]
	var d: float = at.distance_to(tg["p"]) / float(tg["r"])
	var pts: int = 0 if d > 1.0 else clampi(10 - int(floor(d * 10.0)), 1, 10)
	tg["holes"].append(at - (tg["p"] as Vector2))
	tg["score"] = pts
	g["points"] = int(g["points"]) + pts
	var sc: Vector2 = _pun_scope()["c"]
	if pts == 10:
		_float("¡10! ¡EN EL CENTRO!", sc + Vector2(0, -140), Hud.C_YELLOW, 52)
		_snd_play("entreno_diana", -2.0, 1.2)
		_voice("hurra")
	elif pts >= 7:
		_float("%d" % pts, sc + Vector2(0, -140), Hud.C_GAIN, 64)
		_snd_play("entreno_diana", -4.0, 1.0)
	elif pts > 0:
		_float("%d" % pts, sc + Vector2(0, -140), Color.WHITE, 56)
		_snd_play("entreno_diana", -6.0, 0.9)
	else:
		_float("¡FUERA!", sc + Vector2(0, -140), Hud.C_LOSS, 56)
		_snd_play("clac", -6.0, 0.7)
	g["wait"] = 1.1
	_update_score()


func _pun_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var sc: Dictionary = _pun_scope()
	var c: Vector2 = sc["c"]
	var R: float = sc["r"]
	var view: Vector2 = _pun_view()
	var k: float = PUN_ZOOM
	field.draw_rect(Rect2(0, 0, W, H), Color("#0B0F18"))
	_xf = Transform2D(0.0, Vector2(k, k), 0.0, c - view * k)
	_xf_reset()
	_pun_world()
	_xf = Transform2D.IDENTITY
	_xf_reset()
	# máscara negra fuera de la lente y el tubo de la mira
	field.draw_arc(c, R + 1200.0, 0.0, TAU, 96, Color("#07090E"), 2400.0, false)
	for i in 6:
		field.draw_arc(c, R - i * 5.0, 0.0, TAU, 96, Color(0, 0, 0, 0.22 - i * 0.03), 6.0, true)
	field.draw_arc(c, R + 10.0, 0.0, TAU, 96, Color("#2B2F38"), 22.0, true)
	field.draw_arc(c, R + 22.0, PI * 1.1, PI * 1.6, 30, Color(1, 1, 1, 0.12), 6.0, true)
	# retícula: hilos finos con huecos, puntos de mil y punto rojo
	var col := Color(0.04, 0.05, 0.06, 0.9)
	field.draw_line(c + Vector2(-R, 0), c + Vector2(-18, 0), col, 3.0)
	field.draw_line(c + Vector2(18, 0), c + Vector2(R, 0), col, 3.0)
	field.draw_line(c + Vector2(0, -R), c + Vector2(0, -18), col, 3.0)
	field.draw_line(c + Vector2(0, 18), c + Vector2(0, R), col, 3.0)
	field.draw_line(c + Vector2(-R, 0), c + Vector2(-R * 0.62, 0), col, 9.0)
	field.draw_line(c + Vector2(R * 0.62, 0), c + Vector2(R, 0), col, 9.0)
	field.draw_line(c + Vector2(0, R * 0.62), c + Vector2(0, R), col, 9.0)
	for i in range(1, 5):
		for sgn in [-1.0, 1.0]:
			field.draw_circle(c + Vector2(sgn * i * R * 0.12, 0), 4.0, col)
			field.draw_circle(c + Vector2(0, sgn * i * R * 0.12), 4.0, col)
	field.draw_circle(c, 5.0, Color("#FF2A3A"))
	field.draw_arc(c + Vector2(-R * 0.35, -R * 0.35), R * 0.5, PI * 1.05, PI * 1.45, 24, Color(1, 1, 1, 0.07), 26.0, true)
	# flecha hacia la diana cuando no se ve
	if int(g["cur"]) < PUN_TARGETS:
		var tg: Dictionary = g["targets"][int(g["cur"])]
		var rel: Vector2 = ((tg["p"] as Vector2) - view) * k
		if rel.length() > R * 0.92:
			var dir: Vector2 = rel.normalized()
			var tip: Vector2 = c + dir * (R - 30.0)
			var tri := PackedVector2Array([tip + dir * 26.0, tip - dir * 14.0 + dir.orthogonal() * 22.0, tip - dir * 14.0 - dir.orthogonal() * 22.0])
			field.draw_colored_polygon(tri, Color(1.0, 0.85, 0.2, 0.75 + 0.25 * sin(gt * 8.0)))
	# marcador de dianas
	var y0: float = 175.0 + _safe_top()
	for i in PUN_TARGETS:
		var tg3: Dictionary = g["targets"][i]
		var p := Vector2(W * 0.5 + (i - (PUN_TARGETS - 1) * 0.5) * 70.0, y0 + 20.0)
		var sc3: int = int(tg3["score"])
		field.draw_circle(p, 26.0, Color("#1B2A4A"))
		field.draw_circle(p, 22.0, Color("#FFE23B") if sc3 == 10 else (Color("#3FBF3F") if sc3 >= 7 else (Color("#E9EEF8") if sc3 > 0 else (Color("#E8344E") if sc3 == 0 else Color("#33405F")))))
		if i == int(g["cur"]) and phase == 1:
			field.draw_arc(p, 30.0, 0.0, TAU, 32, Color.WHITE, 4.0, true)
		if sc3 >= 0:
			var tx := str(sc3)
			var tw: float = _font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			field.draw_string(_font, p + Vector2(-tw * 0.5, 9), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Hud.NAVY)
	# prismáticos: el campo entero en pequeño, con la diana de turno y lo que abarca la mira
	var mr := Rect2(40.0, y0 + 62.0, W - 80.0, 64.0)
	var ms: float = mr.size.x / PUN_WW
	var my := func(wy: float) -> float: return mr.position.y + clampf((wy - 560.0) / 470.0, 0.0, 1.0) * mr.size.y
	field.draw_rect(mr.grow(4.0), Color("#1B2A4A"))
	field.draw_rect(Rect2(mr.position, Vector2(mr.size.x, my.call(660.0) - mr.position.y)), Color("#8CC8F0"))
	field.draw_rect(Rect2(mr.position.x, my.call(660.0), mr.size.x, mr.end.y - my.call(660.0)), Color("#5E9A4A"))
	for i in PUN_TARGETS:
		var tg4: Dictionary = g["targets"][i]
		var tp := Vector2(mr.position.x + (tg4["p"] as Vector2).x * ms, my.call((tg4["p"] as Vector2).y))
		if i == int(g["cur"]) and phase == 1:
			field.draw_circle(tp, 9.0 + 2.0 * sin(gt * 9.0), Color(1.0, 0.85, 0.2, 0.45))
			field.draw_circle(tp, 5.0, Color("#FFE23B"))
		elif int(tg4["score"]) >= 0:
			field.draw_circle(tp, 3.5, Color(1, 1, 1, 0.55))
	var vr: float = R / k
	var vx0: float = mr.position.x + (view.x - vr) * ms
	var vx1: float = mr.position.x + (view.x + vr) * ms
	var vy0: float = my.call(view.y - vr)
	var vy1: float = my.call(view.y + vr)
	field.draw_rect(Rect2(vx0, vy0, vx1 - vx0, vy1 - vy0), Color(1, 1, 1, 0.95), false, 2.5)
	field.draw_rect(mr.grow(4.0), Color(1, 1, 1, 0.25), false, 2.0)
	# viento
	var wind: float = float(g["wind"])
	if wind != 0.0:
		var wp := Vector2(70.0, y0 + 168.0)
		var txt: String = tr("VIENTO")
		field.draw_string_outline(_font, wp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Hud.NAVY)
		field.draw_string(_font, wp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Hud.C_CYAN)
		var n: int = clampi(int(ceil(absf(wind) * 3.0)), 1, 4)
		for i in n:
			var ax: float = 180.0 + i * 34.0
			var s2: float = signf(wind)
			var tri2 := PackedVector2Array([Vector2(ax + 14.0 * s2, wp.y - 12.0), Vector2(ax - 10.0 * s2, wp.y - 26.0), Vector2(ax - 10.0 * s2, wp.y + 2.0)])
			field.draw_colored_polygon(tri2, Hud.C_CYAN)
	_draw_pad(tr("MANTÉN Y SUELTA"), clampf(1.0 - float(g["hold"]) / 2.0, 0.0, 1.0) if fire_down and bool(g.get("armed", false)) else -1.0)


## Campo de tiro lejano (coordenadas del mundo; se dibuja ampliado por la mira)
func _pun_world() -> void:
	# cielo con degradado, sol y nubes
	var sky := PackedVector2Array([Vector2(-400, -200), Vector2(PUN_WW + 400, -200), Vector2(PUN_WW + 400, 640), Vector2(-400, 640)])
	field.draw_polygon(sky, PackedColorArray([Color("#4DA6E8"), Color("#4DA6E8"), Color("#BFE6FA"), Color("#BFE6FA")]))
	field.draw_circle(Vector2(1900, 180), 60.0, Color(1.0, 0.97, 0.8))
	field.draw_circle(Vector2(1900, 180), 110.0, Color(1.0, 0.95, 0.7, 0.18))
	for cl in g["clouds"]:
		var cv: Vector3 = cl
		var x: float = fposmod(cv.x + gt * 12.0 * cv.z, PUN_WW + 400.0) - 200.0
		for j in 4:
			field.draw_circle(Vector2(x + j * 40.0 * cv.z, cv.y + sin(j * 1.7) * 10.0), 34.0 * cv.z, Color(1, 1, 1, 0.85))
	# montañas lejanas y colinas
	var mt := PackedVector2Array([Vector2(-400, 640)])
	for i in 13:
		mt.append(Vector2(-400 + i * 260.0, 430.0 + sin(i * 1.9) * 70.0 + (60.0 if i % 2 == 0 else 0.0)))
	mt.append(Vector2(PUN_WW + 400, 640))
	field.draw_colored_polygon(mt, Color("#7C93B8"))
	var hl := PackedVector2Array([Vector2(-400, 700)])
	for i in 30:
		hl.append(Vector2(-400 + i * 110.0, 590.0 + sin(i * 0.8) * 26.0))
	hl.append(Vector2(PUN_WW + 400, 700))
	field.draw_colored_polygon(hl, Color("#5E8F4E"))
	# arboleda
	for i in 60:
		var tx: float = -380.0 + i * 54.0
		var ty: float = 650.0 + sin(i * 2.3) * 8.0
		field.draw_circle(Vector2(tx, ty), 30.0 + sin(i * 1.3) * 6.0, Color("#2F5E33"))
		field.draw_circle(Vector2(tx - 8.0, ty - 8.0), 16.0, Color("#3F7A3F"))
	# campo de hierba (más claro al fondo por la bruma)
	_tex_poly(Rect2(-400, 660, PUN_WW + 800, PUN_WH), "cesped", 140.0, Color(0.85, 0.95, 0.8))
	# franjas de césped segado, más estrechas al fondo
	var yy: float = 664.0
	var band: int = 0
	while yy < 1200.0:
		var hgt: float = 10.0 + (yy - 660.0) * 0.09
		if band % 2 == 0:
			field.draw_rect(Rect2(-400, yy, PUN_WW + 800, hgt), Color(1.0, 1.0, 0.85, 0.07))
		yy += hgt
		band += 1
	# bruma del horizonte en degradado
	field.draw_polygon(PackedVector2Array([Vector2(-400, 655), Vector2(PUN_WW + 400, 655), Vector2(PUN_WW + 400, 700), Vector2(-400, 700)]),
		PackedColorArray([Color(0.85, 0.92, 0.98, 0.45), Color(0.85, 0.92, 0.98, 0.45), Color(0.85, 0.92, 0.98, 0.0), Color(0.85, 0.92, 0.98, 0.0)]))
	# matas de hierba, flores y piedras sembradas siempre igual
	for i in 420:
		var hx2: float = fposmod(i * 137.508 * 3.1, PUN_WW + 600.0) - 300.0
		var hy2: float = 672.0 + fposmod(i * 61.803 * 1.7, 420.0)
		var sz: float = 0.5 + (hy2 - 660.0) / 420.0
		var kind: int = i % 9
		if kind == 0:
			field.draw_circle(Vector2(hx2, hy2), 2.2 * sz, Color("#FFF4C9"))
			field.draw_circle(Vector2(hx2, hy2), 1.0 * sz, Color("#FFB81F"))
		elif kind == 1:
			field.draw_circle(Vector2(hx2, hy2), 2.0 * sz, Color("#FF6FA0"))
		elif kind == 2:
			field.draw_circle(Vector2(hx2, hy2 + 1.0 * sz), 4.0 * sz, Color("#8C8A80"))
			field.draw_circle(Vector2(hx2 - 1.0 * sz, hy2), 3.0 * sz, Color("#B5B2A6"))
		else:
			var gc := Color("#3E7A2E") if kind % 2 == 0 else Color("#6FAE45")
			for j in 3:
				field.draw_line(Vector2(hx2 + (j - 1) * 2.0 * sz, hy2), Vector2(hx2 + (j - 1) * 4.0 * sz, hy2 - 7.0 * sz), gc, 1.2 * sz, true)
	# hitos de distancia
	for i in 8:
		var hx: float = 150.0 + i * 320.0
		var hy: float = 985.0
		field.draw_rect(Rect2(hx - 4.0, hy - 50.0, 8.0, 50.0), Color("#F2EEE4"))
		field.draw_rect(Rect2(hx - 24.0, hy - 70.0, 48.0, 26.0), Color("#F2EEE4"))
		field.draw_string(_font, Vector2(hx - 20.0, hy - 50.0), "%dm" % (100 + (i % 3) * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Hud.NAVY)
	# manga de viento
	var wind: float = float(g["wind"])
	var wx: float = 1200.0
	field.draw_rect(Rect2(wx - 3.0, 600.0, 6.0, 120.0), Color("#D9D9D9"))
	var sock_len: float = 30.0 + absf(wind) * 40.0
	var sgn: float = 1.0 if wind >= 0.0 else -1.0
	var sock := PackedVector2Array([Vector2(wx, 600), Vector2(wx + sgn * sock_len, 606 + (1.0 - absf(wind)) * 14.0), Vector2(wx + sgn * sock_len, 616 + (1.0 - absf(wind)) * 14.0), Vector2(wx, 624)])
	field.draw_colored_polygon(sock, Color("#FF7A1F"))
	# dianas (la de turno, encendida; las ya tiradas con sus agujeros)
	for i in PUN_TARGETS:
		var tg: Dictionary = g["targets"][i]
		var p: Vector2 = tg["p"]
		var r: float = tg["r"]
		var cur: bool = i == int(g["cur"])
		var done: bool = int(tg["score"]) >= 0
		if not cur and not done:
			continue
		# caballete de madera con tablero de respaldo y parapeto de sacos delante
		_shadow(p + Vector2(0, r * 2.8), r * 1.6, r * 0.3, 0.25)
		field.draw_rect(Rect2(p.x - r * 0.9, p.y + r * 0.6, r * 0.16, r * 2.2), Color("#6B4A2B"))
		field.draw_rect(Rect2(p.x + r * 0.74, p.y + r * 0.6, r * 0.16, r * 2.2), Color("#6B4A2B"))
		_tex_poly(Rect2(p.x - r * 1.18, p.y - r * 1.18, r * 2.36, r * 2.36), "madera_refugio", 60.0, Color(0.95, 0.85, 0.7))
		field.draw_rect(Rect2(p.x - r * 1.18, p.y - r * 1.18, r * 2.36, r * 2.36), Color(0.25, 0.16, 0.08, 0.9), false, maxf(r * 0.06, 1.0))
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			field.draw_circle(p + corner * r * 1.04, r * 0.05, Color(0.75, 0.75, 0.7))
		var cols: Array = [Color("#F6F1E4"), Color("#F6F1E4"), Color("#202020"), Color("#202020"), Color("#2FA8FF"), Color("#2FA8FF"), Color("#E8344E"), Color("#E8344E"), Color("#FFE23B"), Color("#FFE23B")]
		field.draw_circle(p + Vector2(1.5, 2.0), r * 1.02, Color(0, 0, 0, 0.3))
		for j in 10:
			field.draw_circle(p, r * (1.0 - j * 0.1), cols[j])
		for j in 10:
			field.draw_arc(p, r * (1.0 - j * 0.1), 0.0, TAU, 32, Color(0, 0, 0, 0.35), 0.6, true)
		field.draw_line(p + Vector2(-r * 0.08, 0), p + Vector2(r * 0.08, 0), Color(0, 0, 0, 0.5), 0.6)
		for hole in tg["holes"]:
			field.draw_circle(p + (hole as Vector2), 2.4, Color(0.05, 0.05, 0.05))
			field.draw_arc(p + (hole as Vector2), 3.0, 0.0, TAU, 10, Color(1, 1, 1, 0.5), 0.8, true)
		if done and not cur:
			field.draw_rect(Rect2(p.x - r * 1.18, p.y - r * 1.18, r * 2.36, r * 2.36), Color(0, 0, 0, 0.22))
		elif cur:
			# banderín rojo de «diana activa» en el caballete
			var fp := Vector2(p.x + r * 1.18, p.y - r * 1.18)
			field.draw_line(fp, fp + Vector2(0, -r * 1.4), Color(0.9, 0.9, 0.9), maxf(r * 0.06, 1.0))
			var wv: float = sin(gt * 6.0) * r * 0.08
			field.draw_colored_polygon(PackedVector2Array([fp + Vector2(0, -r * 1.4), fp + Vector2(r * 0.8, -r * 1.2 + wv), fp + Vector2(0, -r * 1.0)]), Color("#E8344E"))
		_sandbag_wall(Vector2(p.x, p.y + r * 2.75), r)
	var b: Dictionary = g["bullet"]
	if not b.is_empty():
		field.draw_circle(b["at"], 3.0, Color(1, 1, 0.8, 0.8))


## Parapeto bajo de sacos delante de una diana lejana (en coordenadas del mundo)
func _sandbag_wall(c: Vector2, r: float) -> void:
	var tx: Texture2D = _t("arpillera")
	for row in 2:
		for i in 4 - row:
			var w: float = r * 0.8
			var x: float = c.x - r * 1.6 + i * w + row * w * 0.5
			var y: float = c.y - row * r * 0.34
			var rr := Rect2(x + r * 0.03, y - r * 0.2, w - r * 0.06, r * 0.4)
			var mod := Color(0.92, 0.82, 0.62) if row == 1 else Color(0.8, 0.7, 0.52)
			field.draw_rect(Rect2(rr.position + Vector2(0, r * 0.06), rr.size), Color(0, 0, 0, 0.2))
			if tx:
				var pts := PackedVector2Array([rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)])
				var uvs := PackedVector2Array()
				for q in pts:
					uvs.append(q / (r * 4.0))
				field.draw_colored_polygon(pts, mod, uvs, tx)
			else:
				field.draw_rect(rr, mod)
			field.draw_rect(rr, Color(0.3, 0.22, 0.12, 0.7), false, maxf(r * 0.04, 0.8))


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
# 7 dic (Pablo): «distintas marchas militares que suenan bien si se marcha correctamente. Hay que
# añadir pulsaciones seguidas, pulsaciones a la par y pulsaciones en el centro (saludo a la vez, o
# mirar al mismo lado a la vez)». Tres marchas (tools/gen_marchas_entreno.py) en dos pistas: la
# base suena siempre y la melodía solo cuando el pelotón lleva el paso; al fallar, trompetazo
# desafinado y la melodía se apaga hasta recuperar el paso. Tres carriles: izquierda, centro y
# derecha; a la par = izquierda y derecha a la vez; redoble = toques seguidos; centro = saludo o
# vista a la derecha. Sube el ritmo (cadencia).

const MARCHAS := ["a", "b", "c"]
var _mel: AudioStreamPlayer
var _last_march: String = ""


func _mar_init() -> void:
	var opts: Array = []
	for m in MARCHAS:
		if m != _last_march:
			opts.append(m)
	var key: String = opts[rng.randi() % opts.size()]
	_last_march = key
	var meta: Dictionary = {}
	var jp: String = "res://assets/audio/entreno_marcha_%s.json" % key
	if FileAccess.file_exists(jp):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		if typeof(v) == TYPE_DICTIONARY:
			meta = v
	var bpm: float = float(meta.get("bpm", 112.0))
	var beat: float = 60.0 / bpm
	var cin: int = int(meta.get("count_in", 4))
	var notes: Array = []
	for e in meta.get("notes", []):
		var lvl: int = int(e.get("lvl", 0))
		var mx: int = int(e.get("max", 99))
		if lvl > L or mx < L:
			continue
		notes.append({"t": (cin + float(e["b"])) * beat, "lane": int(e["lane"]), "kind": String(e["kind"]), "res": -1})
	if _mel == null:
		_mel = AudioStreamPlayer.new()
		_mel.bus = "Musica"
		add_child(_mel)
	var bp: String = "res://assets/audio/entreno_marcha_%s_base.ogg" % key
	var mp: String = "res://assets/audio/entreno_marcha_%s_mel.ogg" % key
	_music.stream = load(bp) if ResourceLoader.exists(bp) else null
	_mel.stream = load(mp) if ResourceLoader.exists(mp) else null
	_mel.volume_db = 0.0
	g = {"notes": notes, "beat": beat, "cin": cin, "title": String(meta.get("title", "")), "perfect": 0, "good": 0, "miss": 0,
		"count": 0, "flash": [0.0, 0.0, 0.0], "stumble": {}, "started": false, "dur": (cin + int(meta.get("beats", 48))) * beat + 1.6,
		"judge": "", "judge_t": 0.0, "combo": 0, "health": 1.0, "salute": 0.0, "vista": 0.0, "stomp": 0.0, "roll": 0.0}
	title_lbl.text = tr("MARCHA: %s") % tr(String(g["title"])).to_upper()
	how_lbl.text = tr(String(_gdef("marcha")["how"]))
	cd = 1.6   # un momento para leer, luego entra la baqueta
	_reset_pad()


func _song_time() -> float:
	if not _music.playing:
		return float(g.get("song_end", -10.0))
	return _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


## Lee las instrucciones, arranca la música y cuenta con la baqueta
func _mar_countin() -> void:
	if not bool(g["started"]):
		cd -= get_process_delta_time()
		if cd <= 0.0:
			g["started"] = true
			if _music.stream:
				_music.play()
				if _mel.stream:
					_mel.play()
			else:
				phase = 1
		return
	var beat: float = g["beat"]
	var cin: int = g["cin"]
	var st: float = _song_time()
	var n: int = int(floor(st / beat))
	if n >= 0 and n < cin and n >= int(g["count"]):
		g["count"] = n + 1
		_pop_big(["¡UN!", "¡DOS!", "¡UN!", "¡DOS!"][n % 4])
	if st >= cin * beat - NOTE_FALL - 0.05 or not _music.playing:
		phase = 1
		how_box.visible = false
		gt = maxf(st, 0.0)


func _mar_step(delta: float) -> void:
	for i in 3:
		g["flash"][i] = maxf(float(g["flash"][i]) - delta * 4.0, 0.0)
	for k in ["judge_t", "salute", "vista", "stomp", "roll"]:
		g[k] = maxf(float(g[k]) - delta, 0.0)
	var st_d: Dictionary = g["stumble"]
	for k in st_d.keys():
		st_d[k] = float(st_d[k]) - delta
		if float(st_d[k]) <= 0.0:
			st_d.erase(k)
	# la melodía suena según lo bien que marcha el pelotón
	if _mel and _mel.playing:
		var want: float = linear_to_db(clampf(float(g["health"]), 0.03, 1.0))
		_mel.volume_db = move_toward(_mel.volume_db, want, delta * 40.0)
		# las dos pistas siempre juntas (por si una se retrasa)
		if absf(_mel.get_playback_position() - _music.get_playback_position()) > 0.06:
			_mel.seek(_music.get_playback_position())
	if phase == 0:
		return
	var st: float = _song_time()
	if _music.playing:
		gt = st
	if phase == 1:
		time_bar.value = clampf(1.0 - st / float(g["dur"]), 0.0, 1.0)
		for n in g["notes"]:
			if int(n["res"]) < 0 and st > float(n["t"]) + WIN_GOOD:
				n["res"] = 0
				_mar_miss()
		if not _music.playing and bool(g["started"]):
			_finish()
		elif _music.playing and st >= float(g["dur"]) - 0.3:
			g["song_end"] = st
			_finish()


func _mar_miss() -> void:
	g["miss"] = int(g["miss"]) + 1
	g["combo"] = 0
	g["health"] = maxf(float(g["health"]) - 0.45, 0.0)
	_mar_judge("FALLO", Hud.C_LOSS)
	g["stumble"][rng.randi() % 12] = 0.5
	_snd_play("entreno_pifia", -8.0, rng.randf_range(0.95, 1.05), 0.3)
	_update_score()


func _mar_tap(lane: int) -> void:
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
	var win: float = WIN_GOOD * (0.75 if not best_n.is_empty() and String(best_n["kind"]) == "redoble" else 1.0)
	if best_n.is_empty() or best_d > win:
		# toque sin nada que tocar: traspiés (no cuenta como fallo, pero desafina un poco)
		_snd_play("entreno_pisada", -14.0, 0.8)
		g["health"] = maxf(float(g["health"]) - 0.08, 0.0)
		return
	var kind: String = best_n["kind"]
	_snd_play("entreno_pisada", -3.0 if kind != "redoble" else -9.0, rng.randf_range(0.95, 1.05))
	g["combo"] = int(g["combo"]) + 1
	var perfect: bool = best_d <= WIN_PERFECT * (0.8 if kind == "redoble" else 1.0)
	if perfect:
		best_n["res"] = 2
		g["perfect"] = int(g["perfect"]) + 1
		g["health"] = minf(float(g["health"]) + 0.22, 1.0)
	else:
		best_n["res"] = 1
		g["good"] = int(g["good"]) + 1
		g["health"] = minf(float(g["health"]) + 0.12, 1.0)
	match kind:
		"saludo":
			g["salute"] = 0.9
			_mar_judge("¡SALUDO!", Hud.C_YELLOW)
			_voice("hurra")
		"vista":
			g["vista"] = 0.9
			_mar_judge("¡VISTA A LA DERECHA!", Hud.C_CYAN)
		"par":
			g["stomp"] = 0.35
			_mar_judge("¡A LA PAR!" if perfect else "BIEN", Hud.C_YELLOW if perfect else Hud.C_GAIN)
		"redoble":
			g["roll"] = 0.3
			_mar_judge("¡REDOBLE!" if perfect else "BIEN", Hud.C_YELLOW if perfect else Hud.C_GAIN)
		_:
			_mar_judge("¡PERFECTO!" if perfect else "BIEN", Hud.C_YELLOW if perfect else Hud.C_GAIN)
	if int(g["combo"]) > 0 and int(g["combo"]) % 20 == 0:
		_float(tr("¡%d SEGUIDOS!") % int(g["combo"]), Vector2(field.size.x * 0.5, field.size.y * 0.3), Hud.C_CYAN, 50)
	_burst(Vector2(_mar_lane_x(lane), _mar_line()), Color(1.0, 0.9, 0.4), 6, 260.0, 12.0, 0.0, 0.4, 3)
	_update_score()


func _mar_judge(text: String, col: Color) -> void:
	g["judge"] = tr(text)
	g["judge_col"] = col
	g["judge_t"] = 0.5


func _mar_line() -> float:
	return field.size.y - 230.0 - _safe_bottom()


func _mar_lane_x(lane: int) -> float:
	return field.size.x * [0.19, 0.5, 0.81][lane]


func _mar_acc() -> float:
	var notes: Array = g.get("notes", [])
	if notes.is_empty():
		return 0.0
	var s: float = float(g.get("perfect", 0)) + 0.6 * float(g.get("good", 0))
	return s / float(notes.size())


func _mar_draw() -> void:
	var W: float = field.size.x
	var H: float = field.size.y
	var beat: float = g["beat"]
	var cin: int = g["cin"]
	var st: float = _song_time() if bool(g.get("started", false)) else -1.0
	var march_on: bool = st >= cin * beat and st < float(g["dur"]) - 1.6
	# plaza de armas: asfalto que avanza al paso (90 px por tiempo), bordillos y gradas con banderines
	var walk: float = maxf(st - cin * beat, 0.0) / beat * 90.0 if march_on else 0.0
	_draw_floor("asfalto", 320.0, walk, Color(0.8, 0.82, 0.88))
	for k in int(H / 240.0) + 2:
		var y: float = fposmod(walk, 240.0) - 240.0 + k * 240.0
		field.draw_rect(Rect2(W * 0.5 - 5, y, 10, 110), Color(1, 1, 1, 0.45))
	for side in 2:
		var x0: float = 0.0 if side == 0 else W - 64.0
		_tex_poly(Rect2(x0, 0, 64.0, H), "hormigon", 120.0, Color(0.9, 0.88, 0.84))
		field.draw_rect(Rect2(x0 + (60.0 if side == 0 else 0.0), 0, 6.0, H), Color(0, 0, 0, 0.25))
		for k in int(H / 260.0) + 2:
			var y2: float = fposmod(walk, 260.0) - 260.0 + k * 260.0
			var px: float = 32.0 if side == 0 else W - 32.0
			field.draw_rect(Rect2(px - 4.0, y2, 8.0, 120.0), Color("#8A8F96"))
			var wv: float = sin(gt * 6.0 + k + side) * 6.0
			var flag := PackedVector2Array([Vector2(px, y2), Vector2(px + (40.0 if side == 0 else -40.0), y2 + 12.0 + wv), Vector2(px, y2 + 28.0)])
			field.draw_colored_polygon(flag, [Hud.C_RED, Hud.C_YELLOW, Hud.C_BLUE][(k + side) % 3])
	# el pelotón: 3 columnas de 4, cabo con tambor y sargento delante
	var beat_ph: float = fposmod(st / beat, 2.0) if march_on else 0.0
	var stomp: float = float(g["stomp"])
	var salute: float = float(g["salute"])
	var vista: float = float(g["vista"])
	for i in 12:
		var col: int = i % 3
		var row: int = i / 3
		var x: float = W * (0.32 + 0.18 * col)
		var y: float = H * 0.33 + row * 118.0
		var stum: float = float(g["stumble"].get(i, 0.0))
		var f: int = int(beat_ph * 6.0) if march_on else 0
		var bob: float = (absf(sin(beat_ph * PI)) * 8.0 if march_on else 0.0) + stomp * 26.0
		var rot: float = (sin(stum * 40.0) * 0.3 if stum > 0.0 else 0.0) + (0.32 * minf(vista * 3.0, 1.0) if vista > 0.0 else 0.0)
		_shadow(Vector2(x, y + 2), 40.0, 12.0)
		_draw_sprite("res://assets/toon/soldado_run", 0, f, Vector2(x, y + 8 - bob), 140.0, Color(1, 0.75, 0.75) if stum > 0.0 else Color.WHITE, rot)
		if salute > 0.0:
			# brazo derecho a la visera del casco
			var k2: float = minf(salute * 4.0, 1.0)
			var sh := Vector2(x + 26.0, y - 70.0 - bob)
			var hand := sh.lerp(Vector2(x + 14.0, y - 118.0 - bob), k2)
			field.draw_line(sh, hand, Color("#1B2A4A"), 17.0, true)
			field.draw_line(sh, hand, Color("#45A93C"), 11.0, true)
			field.draw_circle(hand, 9.0, Color("#45A93C"))
		if stomp > 0.2 and i >= 9:
			_burst(Vector2(x, y + 6), Color(0.85, 0.82, 0.75, 0.5), 1, 120.0, 10.0, 0.0, 0.4, 4)
	var sx: float = W * 0.5
	var sy: float = H * 0.33 - 120.0
	_draw_sprite("res://assets/toon/sargento_run", 0, int(beat_ph * 6.0) if march_on else 0, Vector2(sx, sy), 150.0, Color.WHITE, 0.3 * minf(vista * 3.0, 1.0) if vista > 0.0 else 0.0)
	# tambor del pelotón a la izquierda del sargento: baquetas que golpean a cada tiempo
	var dx: float = W * 0.32
	var dy: float = sy + 10.0
	_draw_sprite("res://assets/toon/soldado_run", 0, int(beat_ph * 6.0) if march_on else 0, Vector2(dx, dy), 140.0)
	field.draw_rect(Rect2(dx - 34.0, dy - 80.0, 68.0, 40.0), Color("#E8344E"))
	for k in 4:
		field.draw_line(Vector2(dx - 34.0 + k * 22.0, dy - 80.0), Vector2(dx - 23.0 + k * 22.0, dy - 40.0), Color("#FFE23B"), 3.0)
	_xf_local(Vector2(dx, dy - 80.0), 0.0, Vector2(1.0, 0.3))
	field.draw_circle(Vector2.ZERO, 34.0, Color("#F2EEE4"))
	_xf_reset()
	var hit: float = absf(sin(fposmod(st / beat, 1.0) * PI)) if march_on else 0.5
	if float(g["roll"]) > 0.0:
		hit = absf(sin(gt * 40.0))
	for s2 in [-1.0, 1.0]:
		field.draw_line(Vector2(dx + s2 * 18.0, dy - 86.0 - hit * 30.0), Vector2(dx + s2 * 40.0, dy - 126.0 - hit * 20.0), Color("#7A4E2A"), 6.0, true)
	# carriles: izquierda, centro y derecha
	var line_y: float = _mar_line()
	var top_y: float = 210.0 + _safe_top()
	for i in 3:
		var lx: float = _mar_lane_x(i)
		field.draw_rect(Rect2(lx - 92.0, top_y, 184.0, line_y - top_y + 120.0), Color(0.06, 0.08, 0.16, 0.3))
		var fl: float = float(g["flash"][i])
		var pc: Color = [Color("#FFE23B"), Color("#F2EEE4"), Color("#2FA8FF")][i]
		field.draw_circle(Vector2(lx, line_y), 78.0, Color(0.1, 0.14, 0.28, 0.88))
		field.draw_arc(Vector2(lx, line_y), 78.0, 0.0, TAU, 48, Color(pc, 0.8 + 0.2 * fl), 8.0 + 6.0 * fl, true)
		if fl > 0.0:
			field.draw_circle(Vector2(lx, line_y), 78.0 * (1.0 + 0.3 * (1.0 - fl)), Color(pc, 0.3 * fl))
		var lab: String = tr(["IZQ", "CENTRO", "DER"][i])
		var lw: float = _font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		field.draw_string_outline(_font, Vector2(lx - lw * 0.5, line_y + 130), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 10, Hud.NAVY)
		field.draw_string(_font, Vector2(lx - lw * 0.5, line_y + 130), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	field.draw_line(Vector2(0, line_y), Vector2(W, line_y), Color(1, 1, 1, 0.3), 4.0)
	# notas que bajan (los redobles unidos por una línea; a la par, unidos por una barra)
	var fall_px: float = line_y - top_y - 40.0
	var unhit := {}
	for n in g["notes"]:
		if String(n["kind"]) == "par" and int(n["res"]) < 0:
			var key: String = "%.3f" % float(n["t"])
			unhit[key] = int(unhit.get(key, 0)) + 1
	for key in unhit:
		if int(unhit[key]) < 2:
			continue
		var dt0: float = float(key) - st
		if dt0 > NOTE_FALL or dt0 < -0.3:
			continue
		var py: float = line_y - dt0 / NOTE_FALL * fall_px
		field.draw_line(Vector2(_mar_lane_x(0), py), Vector2(_mar_lane_x(2), py), Color(1.0, 0.89, 0.23, 0.85), 16.0, true)
		var tx: String = tr("A LA PAR")
		var tw: float = _font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		field.draw_string_outline(_font, Vector2(W * 0.5 - tw * 0.5, py - 22.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Hud.NAVY)
		field.draw_string(_font, Vector2(W * 0.5 - tw * 0.5, py - 22.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Hud.C_YELLOW)
	var prev_roll := Vector2.INF
	for n in g["notes"]:
		var dt: float = float(n["t"]) - st
		if dt > NOTE_FALL or dt < -0.3 or int(n["res"]) > 0:
			continue
		var y3: float = line_y - dt / NOTE_FALL * fall_px
		var p := Vector2(_mar_lane_x(int(n["lane"])), y3)
		var a: float = 0.4 if int(n["res"]) == 0 else 1.0
		match String(n["kind"]):
			"redoble":
				if prev_roll != Vector2.INF and absf(prev_roll.x - p.x) < 1.0 and absf(prev_roll.y - p.y) < 140.0:
					field.draw_line(prev_roll, p, Color(1, 0.6, 0.2, 0.8 * a), 10.0, true)
				prev_roll = p
				field.draw_circle(p, 36.0, Color(0, 0, 0, 0.3 * a))
				field.draw_circle(p, 32.0, Color(1.0, 0.55, 0.15, a))
				field.draw_arc(p, 32.0, 0.0, TAU, 24, Color(0.106, 0.165, 0.29, a), 5.0, true)
				field.draw_line(p + Vector2(-14, 10), p + Vector2(10, -14), Color(0.48, 0.3, 0.16, a), 6.0)
				field.draw_circle(p + Vector2(10, -14), 6.0, Color(0.95, 0.9, 0.8, a))
			"saludo", "vista":
				_mar_center_note(p, String(n["kind"]), a)
			_:
				_boot(p, int(n["lane"]) == 0, a)
	if float(g["judge_t"]) > 0.0:
		var jt: String = g["judge"]
		var sz: int = 60
		var jw: float = _font.get_string_size(jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var jc: Color = g.get("judge_col", Color.WHITE)
		var jy: float = line_y - 210.0 - (0.5 - float(g["judge_t"])) * 60.0
		field.draw_string_outline(_font, Vector2(W * 0.5 - jw * 0.5, jy), jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 14, Hud.NAVY)
		field.draw_string(_font, Vector2(W * 0.5 - jw * 0.5, jy), jt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, jc)
	# medidor de la banda: cuánto suena la melodía
	var hb := Rect2(W - 54.0, top_y + 20.0, 20.0, 260.0)
	field.draw_rect(hb, Color(0.06, 0.08, 0.16, 0.7))
	var hv: float = clampf(float(g["health"]), 0.0, 1.0)
	field.draw_rect(Rect2(hb.position.x, hb.end.y - hb.size.y * hv, hb.size.x, hb.size.y * hv), Hud.C_GAIN if hv > 0.5 else (Hud.C_YELLOW if hv > 0.25 else Hud.C_LOSS))
	field.draw_rect(hb, Hud.NAVY, false, 4.0)
	_bell_icon(Vector2(hb.get_center().x, hb.position.y - 22.0))


## Nota del centro: mano de saludo o mirada a la derecha
func _mar_center_note(c: Vector2, kind: String, a: float) -> void:
	field.draw_circle(c + Vector2(0, 6), 66.0, Color(0, 0, 0, 0.3 * a))
	field.draw_circle(c, 66.0, Color(0.95, 0.95, 0.98, a))
	field.draw_arc(c, 66.0, 0.0, TAU, 40, Color(0.106, 0.165, 0.29, a), 6.0, true)
	if kind == "saludo":
		# mano abierta en la sien
		var hand := PackedVector2Array([c + Vector2(-26, 18), c + Vector2(-26, -14), c + Vector2(-16, -34), c + Vector2(22, -34), c + Vector2(26, -24), c + Vector2(26, 18)])
		field.draw_colored_polygon(hand, Color(1.0, 0.85, 0.7, a))
		for k in 3:
			field.draw_line(c + Vector2(-14 + k * 12, -30), c + Vector2(-14 + k * 12, -10), Color(0.6, 0.4, 0.3, a), 2.0)
		field.draw_rect(Rect2(c.x - 30, c.y + 16, 60, 16), Color(0.27, 0.66, 0.24, a))
	else:
		# ojo con flecha a la derecha
		_xf_local(c + Vector2(-8, -6), 0.0, Vector2(1.0, 0.6))
		field.draw_circle(Vector2.ZERO, 26.0, Color(1, 1, 1, a))
		field.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(0.106, 0.165, 0.29, a), 4.0, true)
		_xf_reset()
		field.draw_circle(c + Vector2(6, -6), 10.0, Color(0.15, 0.35, 0.6, a))
		var tri := PackedVector2Array([c + Vector2(40, 22), c + Vector2(20, 10), c + Vector2(20, 34)])
		field.draw_line(c + Vector2(-26, 22), c + Vector2(24, 22), Color(0.91, 0.2, 0.3, a), 7.0)
		field.draw_colored_polygon(tri, Color(0.91, 0.2, 0.3, a))
	var tx: String = tr("SALUDO" if kind == "saludo" else "VISTA")
	var tw: float = _font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	field.draw_string_outline(_font, c + Vector2(-tw * 0.5, 96), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 9, Color(Hud.NAVY, a))
	field.draw_string(_font, c + Vector2(-tw * 0.5, 96), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, a))


func _bell_icon(c: Vector2) -> void:
	# trompeta pequeña sobre el medidor de la banda
	var pts := PackedVector2Array([c + Vector2(-20, -4), c + Vector2(6, -4), c + Vector2(18, -14), c + Vector2(18, 14), c + Vector2(6, 4), c + Vector2(-20, 4)])
	field.draw_colored_polygon(pts, Color("#FFC233"))
	field.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[0]]), Hud.NAVY, 2.0, true)


## Bota militar dibujada (suela, caña y cordones) dentro de un disco
func _boot(c: Vector2, left: bool, a: float) -> void:
	field.draw_circle(c + Vector2(0, 6), 62.0, Color(0, 0, 0, 0.3 * a))
	field.draw_circle(c, 62.0, Color(1.0, 0.89, 0.23, a) if left else Color(0.18, 0.66, 1.0, a))
	field.draw_arc(c, 62.0, 0.0, TAU, 40, Color(0.106, 0.165, 0.29, a), 6.0, true)
	var s: float = -1.0 if left else 1.0
	_xf_local(c, 0.0, Vector2(s, 1.0))
	var shaft := PackedVector2Array([Vector2(-22, -40), Vector2(10, -40), Vector2(12, 8), Vector2(-22, 8)])
	field.draw_colored_polygon(shaft, Color(0.2, 0.14, 0.1, a))
	var foot := PackedVector2Array([Vector2(-22, 4), Vector2(14, 4), Vector2(34, 14), Vector2(36, 26), Vector2(-22, 26)])
	field.draw_colored_polygon(foot, Color(0.24, 0.17, 0.12, a))
	field.draw_rect(Rect2(-24, 24, 62, 9), Color(0.08, 0.06, 0.05, a))
	for k in 4:
		field.draw_line(Vector2(-14, -32 + k * 10), Vector2(6, -28 + k * 10), Color(0.85, 0.8, 0.7, a), 3.0)
	_xf_reset()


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
	_xf_local(sp, wob, Vector2.ONE)
	field.draw_rect(Rect2(-58, -30, 116, 70), Color(0, 0, 0, 0.25))
	_round_rect(Rect2(-62, -40, 124, 66), Color("#FFD23B"))
	_round_rect(Rect2(-62, -48, 124, 22), Color("#3FA34D"))
	for k in 8:
		field.draw_circle(Vector2(-48 + k * 13, -10 + (k % 3) * 9), 3.0, Color(0.8, 0.6, 0.1))
	_xf_reset()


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
				_xf_local(fp, float(s["rot"]) + PI / 2.0, Vector2.ONE)
				field.draw_circle(Vector2(0, 6), 16.0, Color(0.32, 0.22, 0.12, 0.85 * a))
				for t2 in 3:
					field.draw_circle(Vector2(-12 + t2 * 12, -14), 6.0, Color(0.32, 0.22, 0.12, 0.85 * a))
				_xf_reset()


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
			"punteria":
				# mira telescópica: tubo, lente y retícula
				draw_rect(Rect2(c.x - 46, c.y - 12, 92, 24), Color("#2B2F38"))
				draw_circle(c, 32.0, Color("#2B2F38"))
				draw_circle(c, 25.0, Color("#8FD3F5"))
				draw_line(c + Vector2(-25, 0), c + Vector2(25, 0), Color("#1B2A4A"), 2.0)
				draw_line(c + Vector2(0, -25), c + Vector2(0, 25), Color("#1B2A4A"), 2.0)
				draw_circle(c, 3.0, Color("#E8344E"))
				draw_arc(c + Vector2(-8, -8), 14.0, PI, PI * 1.5, 10, Color(1, 1, 1, 0.6), 3.0)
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
