class_name Entrenamiento
extends Control
## Cada prueba mejora una cualidad hasta el nivel 50. Primer intento diario gratis,
## luego botones o anuncio con premio. Desde el nivel 10 también se gana equipo.
## Todo se dibuja aquí (texturas del juego, hojas de sprites del pelotón y peluches de trapo de
## tools/gen_trapo.py); los sonidos nuevos son de tools/gen_audio_entreno.py. Lo que gana el
## jugador lo lee main con train_k(): daño (tiro), velocidad de lado (obstáculos), bajas
## (esquivar), cadencia (marcha) y alcance (limpiar).

signal changed   # niveles o botones nuevos: el cuartel repinta

const MAX_LV := 50
const GEAR_LEVEL := 10
const MAX_DIFFICULTY := 10
const SAVE_PATH := "user://entrenamiento.cfg"
const DUR := 25.0
const SAVE_KEYS := ["tiro", "punteria", "esquivar", "marcha", "obstaculos", "limpiar"]
const GAMES := [
	{"key": "tiro", "name": "IDENTIFICACIÓN 3D", "qual": "Tiro selectivo", "what": "de daño",
		"how": "Apunta con el joystick o desliza para mirar.\nMantén FUEGO para disparar en ráfaga. Evita a los aliados.", "col": Color("#E8344E")},
	{"key": "punteria", "name": "PUNTERÍA · SNIPER", "qual": "Pulso firme", "what": "de daño a jefes y gigantes",
		"how": "Alterna dianas y rescates. Sigue la flecha con el joystick. Mantén el botón para estabilizar la mira y suéltalo para disparar. Detén al peluche antes de que alcance al soldado verde.", "col": Color("#FFC233")},
	{"key": "esquivar", "name": "BOXEO CON PELUCHES", "qual": "Reflejos", "what": "de bajas por golpes y mordiscos",
		"how": "Completa la serie de izquierda a derecha. Solo el último golpe puntúa. Toca para un directo, desliza arriba para un gancho o al centro para un crochet. Esquiva hacia el centro desde el guante que parpadea. Gana a 10 puntos o por ventaja a los 2 minutos.", "col": Color("#B04BE0")},
	{"key": "marcha", "name": "MARCHA AL COMPÁS", "qual": "Ritmo", "what": "de cadencia de tiro",
		"how": "Toca los círculos en su carril. Para las flechas, desliza en la dirección indicada desde cualquier punto de la botonera inferior. Sigue el ritmo y toca las notas unidas a la vez.", "col": Color("#2FA8FF")},
]
const NOTE_FALL := 1.5        # segundos que tarda una bota en bajar hasta la raya
const WIN_PERFECT := 0.075
const WIN_TAP := 0.28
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
var _box_panels: Array[PanelContainer] = []
var _box_points: Array[Label] = []
var _box_flying: Label
var _box_flight: Tween
var time_bar: ProgressBar
var big_lbl: Label
var how_box: PanelContainer
var march_next: Button
var march_page := 0
var begin_btn: Button
var _mode_row: HBoxContainer
var _modes: Array[Button] = []
var _prefer_free := false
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
var _coach := AudioStreamPlayer.new()
var _coach_tts := false
var _music: AudioStreamPlayer
var _snd: Dictionary = {}
var _players: Array = []
var _last_snd: Dictionary = {}
var _stars_won: int = 0
var _attempt_id := 0
var _continued := false
var menu_rewards: VBoxContainer
var end_rewards: VBoxContainer
var _pending_ad: String = ""
var _tiro_3d: Entrenamiento3D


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
	for k in ["entreno_pisada", "entreno_diana", "entreno_frotar", "entreno_silbato", "entreno_pifia", "entreno_redoble",
			"entreno_disparo", "entreno_casquillo", "entreno_astillas", "entreno_recarga"]:
		var p: String = "res://assets/audio/%s.ogg" % k
		if ResourceLoader.exists(p):
			_snd[k] = load(p)
	for i in 10:
		var pl := AudioStreamPlayer.new()
		pl.bus = "Efectos"
		add_child(pl)
		_players.append(pl)
	_coach.bus = "Efectos"
	add_child(_coach)
	for punch in ["directo", "gancho", "crochet"]:
		_snd["impacto_" + punch] = load("res://assets/entreno/impacto-" + punch + ".wav")
	_music = AudioStreamPlayer.new()
	_music.bus = "Musica"
	if ResourceLoader.exists("res://assets/audio/entreno_marcha.ogg"):
		_music.stream = load("res://assets/audio/entreno_marcha.ogg")
	add_child(_music)
	_build_bells()
	_build_menu()
	_build_game()
	_tiro_3d = Entrenamiento3D.new()
	_tiro_3d.name = "Entrenamiento3D"
	add_child(_tiro_3d)


## Anuncios con premio (scripts/monetizacion.gd, si está): se engancha al abrir
func _hook_ads() -> void:
	var monet: Variant = main.get("monet") if main else null
	if monet is Object and (monet as Object).has_signal("ad_rewarded") and not (monet as Object).is_connected("ad_rewarded", _on_ad_rewarded):
		(monet as Object).connect("ad_rewarded", _on_ad_rewarded)


# ------------------------------------------------------------ niveles y guardado

## Unidades de 0,125 puntos porcentuales para conservar los decimales.
static func level_bonus(l: int) -> float:
	var units := 8 * clampi(l, 0, 10) + 4 * clampi(l - 10, 0, 10) + 2 * clampi(l - 20, 0, 10) + clampi(l - 30, 0, 20)
	return units / 800.0


func bonus(k: String) -> float:
	return level_bonus(int(lv.get(k, 0)))


func bonus_text(k: String, l: int) -> String:
	var pct := String.num(level_bonus(l) * 100.0, 3)
	if TranslationServer.get_locale().get_slice("_", 0) in ["es", "de", "fr", "it", "pt"]:
		pct = pct.replace(".", ",")
	return "%s%s %% %s" % ["" if l == 0 else ("-" if k == "esquivar" else "+"), pct, tr(String(_gdef(k).get("what", "")))]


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
	for k: String in SAVE_KEYS:
		lv[k] = 0
		xp[k] = 0
		best[k] = 0
		free_day[k] = ""
	if skip_save:
		_push()
		return
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		for k: String in SAVE_KEYS:
			lv[k] = clampi(int(cf.get_value("ent", "lv_" + k, 0)), 0, MAX_LV)
			xp[k] = int(cf.get_value("ent", "xp_" + k, 0))
			best[k] = int(cf.get_value("ent", ("best_boxeo" if k == "esquivar" else "best_" + k), 0))
			free_day[k] = String(cf.get_value("ent", "free_" + k, ""))
	_push()


func _save() -> void:
	_push()
	if skip_save:
		return
	var cf := ConfigFile.new()
	for k: String in SAVE_KEYS:
		cf.set_value("ent", "lv_" + k, lv[k])
		cf.set_value("ent", "xp_" + k, xp[k])
		cf.set_value("ent", ("best_boxeo" if k == "esquivar" else "best_" + k), best[k])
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
	var sub := Hud.lbl("Mejora cada habilidad hasta un 20 % en el nivel 50. Desde el nivel 10 también ganas equipo con ★. Primer intento diario gratis por prueba. Después usa botones o mira un anuncio.", Hud.F_SMALL - 2, Color("#C9D6F2"), 6)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(1, 0)
	v.add_child(sub)
	menu_rewards = VBoxContainer.new()
	v.add_child(menu_rewards)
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
	_refresh_reward_choices(menu_rewards)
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
	var t := Hud.lbl(tr(String(gd["name"])), Hud.F_BODY - 4, Color.WHITE, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(1, 0)
	mid.add_child(t)
	if k == "esquivar":
		var modes := Hud.lbl("SERIES  ·  BOXEO LIBRE", 21, Color("#80E7FF"), 5)
		modes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		mid.add_child(modes)
	var d := Hud.lbl("%s: %s" % [tr(String(gd["qual"])), bonus_text(k, l)], 22, Color("#C9D6F2"), 5)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(1, 0)
	mid.add_child(d)
	# barra de nivel: 10 segmentos de cinco niveles
	var bar := _LvBar.new()
	bar.level = l / 5
	bar.frac = (l % 5 + float(xp[k]) / float(need(l))) / 5.0
	bar.col = gd["col"]
	bar.custom_minimum_size = Vector2(0, 26)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(bar)
	var info := tr("MÁXIMO · Gana equipo con ★") if l >= MAX_LV else tr("NIVEL %d · ★ %d/%d para el %d") % [l, int(xp[k]), need(l), l + 1]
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
	if not free:
		var ab := Hud.btn("▶ ANUNCIO", Color("#B04BE0"), 22)
		ab.custom_minimum_size = Vector2(170, 60)
		ab.mouse_filter = Control.MOUSE_FILTER_PASS
		ab.pressed.connect(func() -> void:
			_click()
			_ask_ad(k))
		bv.add_child(ab)
	return row


func _refresh_reward_choices(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	box.visible = main != null and int(main.training_rewards) > 0
	if not box.visible:
		return
	box.add_child(Hud.lbl(tr("ELIGE TU PREMIO · %d") % main.training_rewards, Hud.F_SMALL, Hud.C_YELLOW))
	var row := HBoxContainer.new()
	box.add_child(row)
	for choice in main.training_choices():
		var key: String = choice.key
		var item := tr("ARMA · %s") if main.arms.has(key) else tr("UNIFORME · %s")
		var button := Hud.btn(item % tr(String(choice.name)), Hud.C_BLUE, Hud.F_SMALL - 3)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0, 80)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		button.pressed.connect(func() -> void:
			if main.claim_training_reward(key):
				_click()
				_toast(tr("Equipo guardado en el cuartel"))
				_refresh_reward_choices(box)
				changed.emit())


func _can_continue() -> bool:
	return game not in ["esquivar", "marcha"] and visible and field.visible and end_box.visible and phase == 2 and _stars_won == 0 and not _continued


func _resume_training() -> void:
	_continued = true
	phase = 1
	end_box.hide()
	big_lbl.hide()
	parts.clear()
	floats.clear()
	_reset_pad()
	match game:
		"tiro":
			var remaining: Array[Dictionary] = []
			for i in g.plan.size():
				var contact: Dictionary = g.plan[i]
				var passed_ally: bool = contact.friend and contact.hit_at < 0 and i < g.next
				var stopped_enemy: bool = not contact.friend and contact.hit_at >= 0
				if passed_ally or stopped_enemy:
					continue
				contact.hit_at = -1.0
				remaining.append(contact)
			g.plan = remaining
			g.next = 0
			g.target = {}
			g.active.clear()
			g.cool = 0.0
			g.friends = 0
			g.mag = TIRO_MAG
			g.reload = 0.0
			gt = maxf(0, float(remaining[0].start) - 1.0) if not remaining.is_empty() else _dur() - 1
			_tiro_3d.reset(TIRO_SECTION_TIME)
		"punteria":
			g.cur = 0
			g.wait = 0.0
			g.tt = 0.0
			g.bullet = {}
			g.armed = false
			for target in g.targets:
				target.previous = target.score
				if target.score < 10:
					target.score = -1
			while g.cur < PUN_TARGETS and g.targets[g.cur].score == 10:
				g.cur += 1
	time_bar.value = 1.0
	_update_score()
	field.queue_redraw()


func _ads_ok() -> bool:
	var monet: Variant = main.get("monet") if main else null
	return monet is Object and (monet as Object).has_method("ads_available") and bool((monet as Object).call("ads_available", "entreno:"))


func _ask_ad(k: String) -> void:
	if _gdef(k).is_empty():
		return
	if not _ads_ok():
		_toast(tr("Los anuncios no están disponibles."))
		return
	_pending_ad = k
	main.monet.show_ad("entreno:" + k)


func _on_ad_rewarded(tag: String) -> void:
	if tag.begins_with("continuar_entreno:"):
		if tag == _pending_ad and tag == "continuar_entreno:%d" % _attempt_id and _can_continue():
			_pending_ad = ""
			_resume_training()
		return
	if not tag.begins_with("entreno:"):
		return
	var k: String = tag.substr(8)
	if _pending_ad == k and visible:
		_pending_ad = ""
		# Repetir desde el resultado conserva la partitura sin consumir otra del repertorio.
		var replay := String(g.chart_id) if k == "marcha" and game == k and end_box.visible else ""
		_start(k, replay)


## Gratis la primera vez del día; luego, con botones
func _try_start(k: String) -> void:
	if _gdef(k).is_empty():
		return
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
	_box_panel(th, "TÚ", Color("#65E7FF"))
	score_lbl = Hud.lbl("", Hud.F_H2, Hud.C_YELLOW, 10)
	th.add_child(score_lbl)
	_box_panel(th, "OSO", Color("#FF956C"))
	_box_flying = Hud.lbl("", 156, Color.WHITE, 20)
	_box_flying.z_index = 5
	_box_flying.hide()
	add_child(_box_flying)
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
	var briefing := VBoxContainer.new()
	how_box.add_child(briefing)
	_mode_row = HBoxContainer.new()
	_mode_row.add_theme_constant_override("separation", 10)
	briefing.add_child(_mode_row)
	for i in 2:
		var option := Hud.btn("SERIES" if i == 0 else "BOXEO LIBRE", Hud.NAVY, 29)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size = Vector2(0, 80)
		option.pressed.connect(_select_box_mode.bind(i == 1))
		_modes.append(option)
		_mode_row.add_child(option)
	briefing.add_child(how_lbl)
	march_next = Hud.btn("SIGUIENTE", Hud.NAVY, 32)
	briefing.add_child(march_next)
	march_next.pressed.connect(func() -> void: _mar_show_page(march_page + 1))
	begin_btn = Hud.btn("COMENZAR", Hud.C_GAIN, 38)
	briefing.add_child(begin_btn)
	begin_btn.pressed.connect(func() -> void:
		begin_btn.hide()
		how_box.hide()
		if game == "marcha":
			cd = 0.0
		else:
			cd = 1.0
			_pop_big("1"))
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
	end_rewards = VBoxContainer.new()
	ev.add_child(end_rewards)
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
		if not _ads_ok():
			_toast(tr("Los anuncios no están disponibles."))
		elif _can_continue():
			var tag := "continuar_entreno:%d" % _attempt_id
			_pending_ad = tag
			main.monet.show_ad(tag)
		else:
			_ask_ad(game))
	ev.add_child(end_ad)


func _gdef(k: String) -> Dictionary:
	for gd in GAMES:
		if gd["key"] == k:
			return gd
	return {}


func _start(k: String, replay_chart := "") -> void:
	if _gdef(k).is_empty():
		return
	_stop_game()
	_attempt_id += 1
	_continued = false
	game = k
	L = mini(int(lv.get(k, 0)), MAX_DIFFICULTY)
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
	_mode_row.visible = k == "esquivar"
	how_box.offset_top = 20
	how_box.offset_bottom = 170
	march_next.hide()
	begin_btn.visible = k in ["punteria", "esquivar", "marcha"]
	big_lbl.text = ""
	big_lbl.visible = not begin_btn.visible
	how_box.visible = true
	var gd: Dictionary = _gdef(k)
	title_lbl.text = tr(String(gd["name"]))
	title_lbl.visible = k != "esquivar"
	score_lbl.custom_minimum_size.x = 170 if k == "esquivar" else 0
	for panel in _box_panels:
		panel.visible = k == "esquivar"
	how_lbl.text = tr(String(gd["how"]))
	time_bar.value = 1.0
	lives_box.visible = false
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
			_select_box_mode(_prefer_free)
		"marcha":
			_mar_init(replay_chart)
		"limpiar":
			_lim_init()
	_update_score()
	set_process(true)


func _stop_game() -> void:
	_box_clear_point()
	_quiet_coach()
	_pending_ad = ""
	if _bells:
		_bells.stop()
	if _music and _music.playing:
		_music.stop()
	_touches.clear()
	fire_down = false
	phase = 2 if game != "" else 0
	if _tiro_3d:
		_tiro_3d.set_active(false)
	set_process(false)


func _process(delta: float) -> void:
	if not visible or not field.visible:
		return
	delta = minf(delta, 0.05)
	if phase == 0:
		if begin_btn.visible:
			field.queue_redraw()
			return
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
		if game != "punteria" and game != "marcha" and not g.get("free_mode", false):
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
	if phase == 1 and (gt >= _dur() or (game == "esquivar" and maxi(g.hits, g.bear_hits) >= BOX_GOAL)):
		_finish()
	_step_parts(delta * _box_rate() if game == "esquivar" else delta)
	shake = maxf(shake - delta * 2.5, 0.0)
	field.queue_redraw()


func _dur() -> float:
	if game == "esquivar" and g.get("free_mode", false):
		return INF
	if game == "tiro":
		return TIRO_SECTION_TIME * Entrenamiento3D.SECTION_COUNT
	if game == "punteria":
		return 9999.0
	if game == "marcha":
		return float(g.get("dur", DUR))
	return BOX_LIMIT if game == "esquivar" else DUR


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
			if not _box_flying.visible:
				_box_points[0].text = str(g.hits)
				_box_points[1].text = str(g.bear_hits)
			_box_clock()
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
			if r >= 0.85 and int(g["friends"]) == 0:
				return 3
			return 2 if r >= 0.65 else (1 if r >= 0.45 else 0)
		"punteria":
			var pts: int = int(g["points"])
			return 3 if pts >= 50 else (2 if pts >= 40 else (1 if pts >= 28 else 0))
		"obstaculos":
			var r2: float = float(g["ok"]) / maxf(float(g["rows"]), 1.0)
			return 3 if r2 >= 0.95 else (2 if r2 >= 0.8 else (1 if r2 >= 0.6 else 0))
		"esquivar":
			if g.hits <= g.bear_hits:
				return 0
			if g.hits == BOX_GOAL and g.dodges * 2 >= g.counters:
				return 3
			return 2 if g.hits == BOX_GOAL else 1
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
			return tr("Puntos: %d de %d") % [g["points"], PUN_TARGETS * 10] + "\n" + tr("Rescates: %d/3") % g.rescued
		"obstaculos":
			return tr("Pasos limpios: %d de %d") % [g["ok"], g["rows"]]
		"esquivar":
			return _box_score() + "\n" + tr("Esquivas: %d/%d") % [g.dodges, g.counters]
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
			return int(g.hits)
		"marcha":
			return int(round(_mar_acc() * 100.0))
		"limpiar":
			return int(round(_lim_clean() * 100.0))
	return 0


func _finish() -> void:
	if phase == 2:
		return
	phase = 2
	_quiet_coach()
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
	if int(lv[k]) >= GEAR_LEVEL and s > 0:
		main.training_rewards += 1
	best[k] = maxi(int(best[k]), _score_num())
	if not _continued and main and main.has_method("_record_training"):
		main._record_training(k,g,L)
	_save()
	if main and main.has_method("_save"):
		main.call("_save")
	changed.emit()
	if k == "esquivar" and g.finish_time >= 0:
		# La puntuación y los premios ya están guardados. Solo queda la presentación.
		g.finish_level = before
		return
	_snd_play("entreno_silbato", -6.0)
	var attempt := _attempt_id
	get_tree().create_timer(0.8, true, false, true).timeout.connect(func() -> void:
		if visible and phase == 2 and _attempt_id == attempt:
			_show_end(s, before))


func _show_end(s: int, before: int) -> void:
	if game == "" or not field.visible:
		return
	var k: String = game
	var gd: Dictionary = _gdef(k)
	end_box.visible = true
	how_box.visible = false
	big_lbl.visible = false
	end_title.text = ["¡OTRA VEZ, RECLUTA!", "¡NO ESTÁ MAL!", "¡BIEN HECHO!", "¡DE MATRÍCULA!"][s]
	if k == "esquivar":
		end_title.text = _box_result()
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
	end_ad.visible = _can_continue() or not free
	end_ad.text = tr("▶ CONTINUAR CON UN ANUNCIO") if _can_continue() else tr("▶ OTRA VEZ CON UN ANUNCIO")
	_refresh_reward_choices(end_rewards)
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
	if game == "esquivar":
		if phase == 1:
			_box_input(ev)
		return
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
	if shake > 0.0 and game != "tiro":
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
	if not visible or not field.visible or begin_btn.visible or not _uses_pad() or end_box.visible:
		return
	if game == "tiro":
		if phase != 1:
			return
		if ev is InputEventKey and ev.physical_keycode == KEY_SPACE:
			fire_down = ev.pressed
			if ev.pressed and not ev.echo:
				_fire_press()
			get_viewport().set_input_as_handled()
			return
	var idx: int = -1
	var pos := Vector2.ZERO
	var kind: int = 0   # 1 pulsa, 2 suelta, 3 arrastra
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev
		idx = st.index
		if game == "tiro" and st.canceled:
			_reset_pad()
			return
		if game == "marcha" and st.canceled:
			_touches.erase(idx)
			get_viewport().set_input_as_handled()
			return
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
	if game == "marcha":
		if phase == 1:
			_mar_pointer(idx, kind, pos)
		return
	if kind == 1:
		if game == "tiro" and pos.y < _pad_y() - JOY_R - 18.0:
			if not _touches.values().has("look"):
				_touches[idx] = "look"
				g["drag_pos"] = pos
			return
		if game == "tiro" and pos.x < field.size.x * 0.5 and _touches.values().has("joy"):
			return
		if game == "tiro" and pos.x >= field.size.x * 0.5 and _touches.values().has("fire"):
			return
		if pos.x < field.size.x * 0.5:
			_touches[idx] = "joy"
			joy_c = Vector2(clampf(pos.x, JOY_R * 0.8, field.size.x * 0.5 - JOY_R * 0.5), clampf(pos.y, field.size.y * 0.45, field.size.y - JOY_R * 0.8))
			joy_k = joy_c
			joy_v = Vector2.ZERO
		else:
			_touches[idx] = "fire"
			if game == "tiro":
				g.fire_pos = pos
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
	elif game == "tiro" and kind == 3 and _touches.get(idx) == "fire":
		# El mismo pulgar puede seguir al peluche mientras mantiene pulsado.
		var drift := pos - (g.fire_pos as Vector2)
		g.fire_pos = pos
		_tiro_3d.rotate_view(drift * Vector2(0.74, 0.58) / maxf(field.size.x, 1.0))
	elif kind == 3 and String(_touches.get(idx, "")) == "look":
		var movement := pos - (g["drag_pos"] as Vector2)
		g["drag_pos"] = pos
		_tiro_3d.rotate_view(movement * Vector2(1.0, 0.8) / maxf(field.size.x, 1.0))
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


# ============================================================ 1. IDENTIFICACIÓN 3D

const TIRO_MAG := 16
const TIRO_INTERVAL := 0.105
const TIRO_SECTION_TIME := 14.0
const TIRO_INTRO := 0.67
const TIRO_RISE := 0.21
const TIRO_FALL := 0.22
const TIRO_ENEMIES := ["oso", "conejo", "muneca", "cascanueces"]
const TIRO_FRIENDS := ["soldado", "sargento", "capitan"]


func _tiro_init() -> void:
	var section_time := TIRO_SECTION_TIME
	_tiro_3d.set_active(true)
	_tiro_3d.set_quality(bool(main.get("gfx_high")) if main else false)
	_tiro_3d.resize_for(field.size)
	_tiro_3d.reset(section_time)
	var plan: Array[Dictionary] = []
	var enemies := TIRO_ENEMIES.duplicate()
	var allies := TIRO_FRIENDS.duplicate()
	_tiro_shuffle(enemies)
	_tiro_shuffle(allies)
	var total := 0
	# Cada sala combina apariciones aisladas y parejas escalonadas.
	var quotas := [0, 1, rng.randi_range(0, 2), 2, rng.randi_range(1, 3), 3]
	_tiro_shuffle(quotas)
	for section in Entrenamiento3D.SECTION_COUNT:
		var waves := 5 + int(section >= 3 or L >= 5)
		var pairs := rng.randi_range(1, 2) + int(L >= 7)
		var double_slots := []
		for i in range(1, waves):
			double_slots.append(i)
		_tiro_shuffle(double_slots)
		double_slots.resize(pairs)
		var roles := []
		for i in waves + pairs - 1:
			roles.append(i < quotas[section])
		_tiro_shuffle(roles)
		roles.insert(0 if section == 0 else rng.randi_range(0, roles.size()), false)
		total += waves + pairs - int(quotas[section])
		var previous := -1
		for wave in waves:
			var sockets := [0, 1, 2]
			_tiro_shuffle(sockets)
			if sockets[0] == previous or (section == 0 and wave == 0 and sockets[0] == 2):
				sockets.reverse()
			var start := section * section_time + TIRO_INTRO + wave * 9.88 / (waves - 1)
			if wave > 0 and wave < waves - 1:
				start += rng.randf_range(-0.12, 0.12)
			var paired := wave in double_slots
			for member in (2 if paired else 1):
				var friend: bool = roles.pop_front()
				var bag := allies if friend else enemies
				if bag.is_empty():
					bag.append_array(TIRO_FRIENDS if friend else TIRO_ENEMIES)
					_tiro_shuffle(bag)
				previous = sockets[member]
				var life := minf(1.86 if paired else 1.70, 9.88 / (waves - 1) - 0.25 - member * 0.29) - L * 0.026
				plan.append({"start": start + member * 0.29, "section": section,
					"socket": previous, "friend": friend, "art": bag.pop_back(),
					"cross": not paired and wave > 0 and previous != 2 and rng.randf() < 0.48,
					"speed": rng.randf_range(1.6, 3.2), "slide": rng.randf_range(-0.42, 0.42),
					"hold": life - TIRO_RISE - TIRO_FALL, "hit_at": -1.0})
	g = {"plan": plan, "next": 0, "active": [], "target": {}, "n": total,
		"hits": 0, "bulls": 0, "friends": 0, "mag": TIRO_MAG, "reload": 0.0,
		"cool": 0.0, "recoil": 0.0, "mark": 0.0, "mark_friend": false,
		"drag_pos": Vector2.ZERO}
	_reset_pad()


func _tiro_shuffle(values: Array) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var value: Variant = values[j]
		values[j] = values[i]
		values[i] = value


func _tiro_step(delta: float) -> void:
	_tiro_3d.resize_for(field.size)
	var control := Vector2.ZERO
	if phase == 1:
		var keyboard := Vector2(
			float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
		control = (_joy_vel() + keyboard).limit_length()
	# Compensa la fracción de fotograma entre disparos sin acumular ráfagas al volver.
	var carry := -delta if fire_down and g.reload <= 0 else 0.0
	g["cool"] = maxf(float(g["cool"]) - delta, carry)
	g["recoil"] = move_toward(float(g["recoil"]), 0.0, delta * 10.0)
	g["mark"] = maxf(float(g["mark"]) - delta, 0.0)
	if float(g["reload"]) > 0.0:
		g["reload"] = maxf(float(g["reload"]) - delta, 0.0)
		if g["reload"] == 0.0:
			g["mag"] = TIRO_MAG
			_snd_play("clac", -4.0, 0.7)
	_tiro_3d.move_camera(gt, TIRO_SECTION_TIME, control, delta, float(g["recoil"]))
	if phase != 1:
		return

	while g.next < g.plan.size() and gt >= g.plan[g.next].start:
		g.active.append(g.plan[g.next])
		g.next += 1
		_snd_play("clac", -10.0, 1.15)
	_tiro_3d.hide_card()
	g.target = {}
	for i in range(g.active.size() - 1, -1, -1):
		var target: Dictionary = g.active[i]
		var age := gt - float(target.start)
		var closing := TIRO_RISE + float(target.hold)
		var fold := (gt - float(target.hit_at)) / TIRO_FALL if target.hit_at >= 0 else 0.0
		if fold >= 1.0 or (target.hit_at < 0 and age >= closing + TIRO_FALL):
			if target.hit_at < 0 and not target.friend:
				_float("¡SE ESCAPÓ!", field.size * Entrenamiento3D.RETICLE + Vector2(0, -45), Color("#f9d79c"), 37)
			g.active.remove_at(i)
			continue
		var extension := smoothstep(0.0, TIRO_RISE, age) * (1.0 - smoothstep(closing, closing + TIRO_FALL, age))
		if target.hit_at >= 0:
			extension = target.hit_extension
			age = target.hit_at - target.start
		elif g.target.is_empty() or not target.friend:
			g.target = target
		target.extension = extension
		var shift: float = sin(age * target.speed) * extension * target.slide
		if target.cross:
			# Cruza al parapeto contrario en vez de volver por donde salió.
			var path := smoothstep(TIRO_RISE, closing, age)
			shift = (1.0 if target.socket == 0 else -1.0) * path * lerpf(4.84, 1.86, extension)
		_tiro_3d.show_card(target.section, target.socket, target.art, extension, fold, shift)
	if fire_down:
		_tiro_shoot()


func _tiro_shoot() -> void:
	if float(g["cool"]) > 0.0 or float(g["reload"]) > 0.0:
		return
	g["cool"] += TIRO_INTERVAL
	g["mag"] = int(g["mag"]) - 1
	g["recoil"] = 1.0
	_snd_play("entreno_disparo", -2.0, rng.randf_range(0.94, 1.06))
	if int(g["mag"]) == 0:
		g["reload"] = 0.82
		_float("¡RECARGA!", _fire_c() + Vector2(0, -145.0), Hud.C_YELLOW, 35)
		_snd_play("entreno_recarga", -4.0, 1.15)

	var aim := field.size * Entrenamiento3D.RETICLE
	var target: Dictionary = {}
	var impact := Vector2.INF
	var nearest := INF
	for candidate in g.active:
		if candidate.hit_at >= 0:
			continue
		var uv := _tiro_3d.card_hit(candidate.socket)
		var depth := _tiro_3d.distance_to_card(candidate.socket)
		if uv != Vector2.INF and depth < nearest:
			nearest = depth
			target = candidate
			impact = uv
	if impact == Vector2.INF:
		_burst(aim, Color("#e8c99c"), 5, 135.0, 4.0, 380.0, 0.29, 1)
		return

	target["hit_at"] = gt
	target["hit_extension"] = target["extension"]
	var friendly := bool(target["friend"])
	g["mark"] = 0.24
	g["mark_friend"] = friendly
	_snd_play("entreno_astillas", -4.0, rng.randf_range(0.92, 1.08))
	_burst(aim, Color("#d5a974"), 14, 340.0, 8.0, 950.0, 0.55, 1)
	if friendly:
		g["friends"] = int(g["friends"]) + 1
		_float("¡ES UN AMIGO!", aim + Vector2(0, -50), Hud.C_LOSS, 42)
		_voice("oh")
	else:
		g["hits"] = int(g["hits"]) + 1
		var centered := impact.distance_to(Vector2(0.5, 0.48)) < 0.19
		if centered:
			g["bulls"] = int(g["bulls"]) + 1
		_float("¡CERTERO!" if centered else "+1", aim + Vector2(0, -50), Hud.C_YELLOW, 42)
		_snd_play("entreno_diana", -8.0, rng.randf_range(0.9, 1.05))
	_update_score()


func _tiro_draw() -> void:
	var size_px := field.size
	field.draw_texture_rect(_tiro_3d.viewport.get_texture(), Rect2(Vector2.ZERO, size_px), false)
	var floor_hud := size_px.y - _pad_y() + 140.0
	field.draw_rect(Rect2(0.0, size_px.y - floor_hud, size_px.x, floor_hud), Color(0.08, 0.10, 0.14, 0.22))

	var aim := size_px * Entrenamiento3D.RETICLE
	var recoil := float(g["recoil"])
	var blaster := preload("res://assets/entreno/lanzador.webp")
	var muzzle := Vector2(size_px.x * 0.49, size_px.y * 0.70 + recoil * 20.0)
	var gun_size := Vector2(size_px.x * 0.53, size_px.x * 0.53 * blaster.get_height() / blaster.get_width())
	var lower := sin(PI * float(g.reload) / 0.82)
	muzzle += Vector2(sin(gt * 2.4) * 5 + lower * 56, cos(gt * 4.8) * 4 + lower * 95)
	_xf_local(muzzle, lower * 0.24 - recoil * 0.048, Vector2.ONE)
	field.draw_texture_rect(blaster, Rect2(Vector2.ZERO, gun_size), false)
	_xf_reset()
	if recoil > 0.66:
		_star_shape(muzzle + Vector2(gun_size.x * 0.12, gun_size.y * 0.05), (recoil - 0.66) * 100.0, Color("#ffe38b"))

	var marker := float(g["mark"])
	var marker_color := Color.WHITE
	if marker > 0.0:
		marker_color = Hud.C_LOSS if bool(g["mark_friend"]) else Hud.C_YELLOW
	for i in 4:
		var dir := Vector2.from_angle(PI * (float(i) / 2.0 + (0.25 if marker > 0.0 else 0.0)))
		field.draw_line(aim + dir * 12.0, aim + dir * 27.0, Color(0.055, 0.07, 0.10, 0.9), 8.0, true)
		field.draw_line(aim + dir * 12.0, aim + dir * 27.0, marker_color, 3.5, true)
	field.draw_circle(aim, 2.75, marker_color, true, -1.0, true)

	var section_time := TIRO_SECTION_TIME
	var section := mini(int(gt / section_time), Entrenamiento3D.SECTION_COUNT - 1)
	var tag := tr("TRAMO %d/%d") % [section + 1, Entrenamiento3D.SECTION_COUNT]
	var active: Dictionary = g.target
	if not active.is_empty():
		tag += "  ·  %.1f m" % _tiro_3d.distance_to_card(active.socket)
	var tag_at := Vector2(Hud.S3 + 14.0, 211.0 + _safe_top())
	var tag_w := _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	field.draw_rect(Rect2(tag_at - Vector2(11.0, 29.0), Vector2(tag_w + 22.0, 37.0)), Color(0.08, 0.10, 0.14, 0.82))
	field.draw_string(_font, tag_at, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#ffdb9c"))

	var fire := _fire_c()
	for i in TIRO_MAG:
		var at := fire + Vector2(-96.0 + i * 12.0, -FIRE_R - 32.0)
		var color := Color("#ffd184") if i < int(g["mag"]) else Color("#34404d")
		field.draw_rect(Rect2(at, Vector2(8.0, 16.0)), color)
	if float(g["reload"]) > 0.0:
		field.draw_arc(fire, FIRE_R + 14.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - float(g["reload"]) / 0.82), 40, Hud.C_YELLOW, 7.0, true)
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


## Lanzador de plástico del pelotón, sujeto debajo de la línea de visión.
func _rifle(root: Vector2, dir: Vector2) -> void:
	var side: Vector2 = dir.orthogonal()
	var length := 490.0
	var w0: float = 74.0
	var w1: float = 16.0
	var at := func(t: float, off: float) -> Vector2:
		var w: float = lerpf(w0, w1, t)
		return root + dir * length * t + side * off * w
	var shell := PackedVector2Array([at.call(0.0, -1.0), at.call(0.58, -1.0), at.call(0.58, 1.0), at.call(0.0, 1.0)])
	field.draw_colored_polygon(_offset(shell, Vector2(12, 14)), Color(0, 0, 0, 0.32))
	field.draw_colored_polygon(shell, Color("#477849"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.0, -0.85), at.call(0.58, -0.85), at.call(0.58, -0.58), at.call(0.0, -0.58)]), Color("#89b370"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.0, 0.55), at.call(0.58, 0.55), at.call(0.58, 1.0), at.call(0.0, 1.0)]), Color("#31543e"))
	# cajón de mecanismos y cañón pavonado con brillo
	var body := PackedVector2Array([at.call(0.38, -0.75), at.call(0.62, -0.62), at.call(0.62, 0.62), at.call(0.38, 0.75)])
	field.draw_colored_polygon(body, Color("#2E3238"))
	var metal := PackedVector2Array([at.call(0.6, -0.5), at.call(1.0, -0.55), at.call(1.0, 0.55), at.call(0.6, 0.5)])
	field.draw_colored_polygon(metal, Color("#394e43"))
	field.draw_colored_polygon(PackedVector2Array([at.call(0.6, -0.5), at.call(1.0, -0.55), at.call(1.0, -0.2), at.call(0.6, -0.18)]), Color("#657d63"))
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
	field.draw_colored_polygon(PackedVector2Array([at.call(0.94, -0.12), at.call(0.98, -0.12), at.call(0.98, 0.12), at.call(0.94, 0.12)]), Color("#feb648"))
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
		targets.append({"p": p, "p0": p, "r": r, "rescue": i % 2 == 1, "ally": p + Vector2(115, 0), "moving": moving, "ph": rng.randf() * TAU, "holes": [], "score": -1, "dist": int(lerpf(300.0, 100.0, depth) / 10.0) * 10})
	var wind: float = 0.0
	if L >= 3:
		wind = rng.randf_range(0.6, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0) * (0.6 + 0.15 * (L - 3))
	g = {"targets": targets, "rescued": 0, "cur": 0, "aim": Vector2(PUN_WW * 0.5, 780.0), "tt": 0.0, "tlim": 16.0 - 0.3 * L,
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
		if tg.rescue:
			if is_same(tg, g.targets[mini(g.cur, PUN_TARGETS - 1)]) and tg.score == -1:
				tg.p = (tg.p0 as Vector2).lerp(tg.ally, 0.80 * clampf(g.tt / g.tlim, 0, 1))
		elif bool(tg["moving"]):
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
			while _continued and g.cur < PUN_TARGETS and g.targets[g.cur].score == 10:
				g.cur += 1
			g["tt"] = 0.0
			if int(g["cur"]) >= PUN_TARGETS:
				_finish()
		return
	g["tt"] = float(g["tt"]) + delta
	time_bar.value = clampf(1.0 - float(g["tt"]) / float(g["tlim"]), 0.0, 1.0)
	if float(g["tt"]) >= float(g["tlim"]) and b.is_empty():
		var tg2: Dictionary = g["targets"][int(g["cur"])]
		tg2["score"] = int(tg2.get("previous", 0))
		_float("RESCATE FALLIDO" if tg2.rescue else "¡TIEMPO!", _pun_scope()["c"] + Vector2(0, -120), Hud.C_LOSS, 56)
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
	if tg.rescue:
		if at.distance_to(tg.ally) < float(tg.r):
			_float("¡ES UN ALIADO!", _pun_scope()["c"], Hud.C_LOSS, 42)
			pts = 0
		elif d <= 1.0:
			pts = 10
			tg.fall_at = gt
			g.rescued += 1
		else:
			_float("VUELVE A INTENTARLO", _pun_scope()["c"], Hud.C_YELLOW, 36)
			return
	tg["holes"].append(at - (tg["p"] as Vector2))
	var previous := maxi(0, int(tg.get("previous", 0)))
	tg["score"] = maxi(previous, pts)
	g["points"] += maxi(0, pts - previous)
	var sc: Vector2 = _pun_scope()["c"]
	if pts == 10:
		_float("¡A SALVO!" if tg.rescue else "¡10! ¡EN EL CENTRO!", sc + Vector2(0, -140), Hud.C_YELLOW, 52)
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
	# Vista periférica sin aumento, alrededor del cristal. El centro conserva el zoom óptico.
	var scene := preload("res://assets/entreno/valle.webp")
	for quadrant in 4:
		var outline := PackedVector2Array()
		var uv := PackedVector2Array()
		var start := quadrant * PI * 0.5
		for i in 17:
			outline.append(c + Vector2.from_angle(start + i * PI / 32.0) * (R + 1))
		for i in range(2, -1, -1):
			outline.append(c + Vector2.from_angle(start + i * PI / 4.0) * field.size.length() * 2)
		for point in outline:
			uv.append(Vector2(0.5 + (view.x / PUN_WW - 0.5) * 0.48 + (point.x / W - 0.5) * 0.42, 0.5 + (point.y / H - 0.5) * 0.9))
		field.draw_polygon(outline, PackedColorArray([Color(0.48, 0.54, 0.52)]), uv, scene)
	field.draw_arc(c, R + 17, 0, TAU, 80, Color("#161c1d"), 34, true)
	for notch in 48:
		var dir := Vector2.from_angle(notch * TAU / 48)
		field.draw_line(c + dir * (R + 18), c + dir * (R + 29), Color("#66716c"), 2, true)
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
		_mar_label("PROTEGE AL SOLDADO" if tg.rescue else "DIANA", Vector2(c.x, c.y - R + 66), 34, Hud.C_YELLOW)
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
	field.draw_texture_rect(preload("res://assets/entreno/valle.webp"), Rect2(-400, -160, PUN_WW + 800, 1450), false)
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
		if tg.rescue:
			if cur:
				_draw_sprite("res://assets/toon/soldado_run", 0, int(gt * 5), (tg.ally as Vector2) + Vector2(0, r * 1.4), r * 3.1)
			if cur or tg.has("fall_at"):
				var falling := clampf((gt - float(tg.fall_at)) / 0.65, 0, 1) if tg.has("fall_at") else 0.0
				var foot := p + Vector2(-falling * r * 0.45, r * 1.4)
				_shadow(foot, r * (0.9 + falling), r * 0.25)
				_draw_sprite("res://assets/ui/entreno_trapo_oso", 0, 4 if falling > 0 else int(gt * 8), foot, r * 3.1, Color.WHITE, -1.52 * smoothstep(0, 1, falling))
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


# ============================================================ 3. BOXEO CON PELUCHES
# Las fintas abren la guardia. Solo el contacto final tiene daño y puntuación.

const BOX_CONTACT := [0.14, 0.26, 0.24]
const BOX_RECOVERY := [0.21, 0.26, 0.27]
const BOX_PUNCHES := ["DIRECTO", "GANCHO", "CROCHET"]

enum BoxPhase { ORDER, CONTACT, SLIP, WARNING, STRIKE, RESET }
const BOX_LIMIT := 120.0
const BOX_GOAL := 10
const BOX_STRIKE := 0.18
const BOX_RESET := 0.38

func _box_panel(row: HBoxContainer, caption: String, tint: Color) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := Hud.flat(Color("#101D39"), 22, tint, 4)
	style.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 14)
	var points := Hud.lbl("0", 66, tint, 6)
	points.custom_minimum_size.x = 88
	line.add_child(Hud.lbl(caption, 36, Color.WHITE, 5))
	line.add_child(points)
	panel.add_child(line)
	panel.hide()
	row.add_child(panel)
	_box_panels.append(panel)
	_box_points.append(points)


func _box_clear_point() -> void:
	if _box_flight:
		_box_flight.kill()
		_box_flight = null
	if _box_flying:
		_box_flying.hide()
	for points in _box_points:
		points.scale = Vector2.ONE


## El resultado se contabiliza al contacto. Solo se retrasa el cambio visual.
func _box_point(index: int, total: int, contact: Vector2) -> void:
	_box_clear_point()
	# Al cruzarse dos golpes el vuelo nuevo sustituye al anterior.
	_box_points[1-index].text = str(g.bear_hits if index == 0 else g.hits)
	if index == 0 and total == BOX_GOAL:
		contact = field.size * Vector2(0.5, 0.28)
	var target := _box_points[index]
	_box_flying.text = str(total)
	_box_flying.label_settings.font_color = target.label_settings.font_color
	_box_flying.reset_size()
	_box_flying.pivot_offset = _box_flying.size * 0.5
	_box_flying.position = contact - _box_flying.pivot_offset
	_box_flying.scale = Vector2.ONE * 0.65
	_box_flying.show()
	_box_flight = create_tween()
	if index == 0 and total == BOX_GOAL:
		_box_flying.hide()
		_box_flight.tween_interval(1.05)
		_box_flight.tween_callback(_box_flying.show)
	_box_flight.tween_property(_box_flying, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_box_flight.tween_interval(0.06)
	_box_flight.tween_method(func(t: float) -> void:
		var end := target.global_position - global_position + target.size * 0.5
		var bend := Vector2(-1 if index == 0 else 1, 0) * field.size.x * 0.14
		_box_flying.position = contact.lerp(end, t) + bend * sin(PI * t) - _box_flying.pivot_offset
		_box_flying.scale = Vector2.ONE * lerpf(1.0, 66.0 / 156.0, t)
	, 0.0, 1.0, 0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_box_flight.tween_callback(func() -> void:
		_box_flying.hide()
		target.text = str(total)
		target.pivot_offset = target.size * 0.5
		target.scale = Vector2.ONE * 1.22)
	_box_flight.tween_property(target, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _box_score() -> String:
	return tr("TÚ %d  ·  OSO %d") % [g.hits, g.bear_hits]

func _box_result() -> String:
	if g.hits == g.bear_hits:
		return tr("¡EMPATE!")
	return tr("¡VICTORIA!") if g.hits > g.bear_hits else tr("¡GANA EL OSO!")

func _box_clock() -> void:
	if g.free_mode:
		score_lbl.text = tr("A 10")
		return
	var seconds := ceili(maxf(0, BOX_LIMIT - gt))
	if seconds != g.seconds:
		g.seconds = seconds
		score_lbl.text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60]

func _esq_init() -> void:
	g = {"hands": {}, "deck": [], "order": -1, "hits": 0, "combo": 0, "record": 0,
		"gloves": [{}, {}], "finish_time": -1.0, "recoil": 0.0, "impact_side": 0, "impact_kind": 0,
		"marks": [0, 0, 0], "bear_hits": 0, "attacker": 0, "seconds": -1,
		"exchanges": 0, "remaining": 0, "skill": clampi(int(lv.get("esquivar", 0)), 0, MAX_LV),
		"series": [], "step": 0, "voice": 0, "pending": -1,
		"dodged": false, "dodges": 0, "counters": 0, "hurt": 0.0, "failed": false}
	g.free_mode = _prefer_free
	if g.free_mode:
		_free_init()
	else:
		_box_next()

# Dos modalidades dentro de Reflejos. El intento ya adquirido sirve para cualquiera.
func _select_box_mode(free: bool) -> void:
	if game != "esquivar" or phase != 0:
		return
	_prefer_free = free
	for i in 2:
		var selected := i == int(free)
		Hud._style_btn(_modes[i], Color("#1482AF") if selected else Color("#26385B"),
			Hud.C_YELLOW if selected else Hud.NAVY, 4)
	time_bar.value = 1.0
	how_box.offset_bottom = 170
	how_lbl.text = tr(FREE_HOW) if free else tr(String(_gdef(game).how))
	_esq_init()
	_update_score()
	field.queue_redraw()


const FREE_HOW := "Gana quien conecte 10 golpes. Toca cada lado para un directo, desliza arriba para un gancho o hacia fuera para un crochet. Desliza desde el guante que parpadea hacia el centro para esquivar. La barra de energía se recarga al descansar."
const SLIP_TIME := 0.48

func _free_init() -> void:
	g.merge({"energy": 1.0, "last": -1, "repeat": 0, "ready": 0.0, "lean_side": -1,
		"dodge_time": -2.0, "center_at": INF, "tired_until": -1.0,
		"counter_until": -1.0, "rest_until": 0.0, "moving": false})
	g.order = 0
	_box_phase(BoxPhase.ORDER, rng.randf_range(0.6, 1.05))


func _free_difficulty() -> float:
	return 0.65 * g.skill / MAX_LV + 0.35 * maxi(g.hits, g.bear_hits) / BOX_GOAL


func _free_gesture(side: int, travel: Vector2, inward: float, threshold: float, drag: bool, id: int) -> void:
	if inward >= maxf(threshold, absf(travel.y)):
		g.hands.erase(id)
		if gt >= g.ready and gt - g.dodge_time >= SLIP_TIME:
			g.lean_side = side
			g.center_at = INF
			g.dodge_time = gt
			g.ready = gt + 0.26
		return
	if drag or gt < g.ready:
		return
	var punch := 0
	if travel.length() > threshold:
		if -travel.y > absf(travel.x):
			punch = 1
		elif -inward > absf(travel.y):
			punch = 2
		else:
			return
	var gesture := side * 3 + punch
	var cost_k := 0.28 if punch == 0 else 0.32
	if gesture == g.last:
		cost_k += 0.06 * mini(g.repeat + 1, 3)
	var counter: bool = gt < g.counter_until
	if not counter and g.energy < cost_k:
		g.tired_until = gt + 0.35
		return
	# Volver al centro al conectar, incluso en un directo tras esquivar.
	g.center_at = gt
	g.tired_until = -1.0
	g.counter_until = -1.0
	g.energy = maxf(0, g.energy - (0.10 if counter else cost_k))
	g.rest_until = gt + BOX_CONTACT[punch]
	g.ready = gt + BOX_CONTACT[punch] + BOX_RECOVERY[punch]
	g.repeat = mini(3, g.repeat + 1) if g.last == gesture else 0
	g.last = gesture
	# El oso lee las repeticiones, pero al comprometer un golpe queda expuesto.
	var evade: bool = g.state == BoxPhase.SLIP
	if g.state == BoxPhase.ORDER and not counter and g.recoil < 0.6:
		var chance: float = minf(0.92, 0.19 + 0.32 * _free_difficulty() + g.repeat * 0.23)
		if rng.randf() < chance:
			evade = true
			g.order = gesture
			g.moving = true
			_box_phase(BoxPhase.SLIP, float(BOX_CONTACT[punch]) + 0.25)
	g.gloves[side] = {"kind": punch, "time": 0.0, "landed": not evade}


func _free_warn(chain: bool) -> void:
	var skill := _free_difficulty()
	g.attacker = 1 - g.attacker if chain else rng.randi_range(0, 1)
	if not chain:
		g.remaining = int(rng.randf() < 0.16 + 0.52 * skill)
		if skill > 0.65 and rng.randf() < 0.28:
			g.remaining += 1
	else:
		g.remaining -= 1
	g.moving = false
	g.arc = rng.randf() < 0.35 + skill * 0.25
	g.dodged = false
	_box_phase(BoxPhase.WARNING, lerpf(0.59, 0.31, skill) + rng.randf_range(-0.035, 0.055))


func _free_step(delta: float) -> void:
	if gt >= g.rest_until:
		g.energy = minf(1.0, g.energy + delta * 0.215)
	time_bar.value = g.energy
	g.recoil = maxf(0.0, g.recoil - delta * 2.35)
	g.hurt = maxf(0.0, g.hurt - delta * 3.0)
	# Comparamos los instantes reales dentro del cuadro. Un décimo golpe cierra el intercambio.
	var due: bool = g.state == BoxPhase.STRIKE and gt >= g.deadline
	for side in 2:
		var action: Dictionary = g.gloves[side]
		if action.is_empty():
			continue
		var punch: int = action.kind
		var contact: float = BOX_CONTACT[punch]
		var before: float = action.time
		action.time += delta
		if before < contact and action.time >= contact and action.landed:
			if due and g.deadline < gt - (action.time - contact):
				_free_impact()
				due = false
				if g.bear_hits >= BOX_GOAL:
					return
			_box_land(side, punch, action)
			if g.hits >= BOX_GOAL:
				return
		if action.time >= contact + BOX_RECOVERY[punch]:
			action.clear()
	if due:
		_free_impact()
		return
	if gt < g.deadline:
		return
	match g.state:
		BoxPhase.ORDER, BoxPhase.SLIP:
			_free_warn(false)
		BoxPhase.WARNING:
			_box_phase(BoxPhase.STRIKE, BOX_STRIKE)
		BoxPhase.RESET:
			if g.remaining > 0:
				_free_warn(true)
			else:
				var wait := rng.randf_range(0.24, 0.79) * (1.0 - 0.42 * _free_difficulty())
				_box_phase(BoxPhase.ORDER, wait)


func _free_impact() -> void:
	var age: float = g.deadline - g.dodge_time
	g.dodged = g.lean_side == g.attacker and age >= 0.035 and age <= SLIP_TIME
	if g.dodged:
		g.counter_until = gt + 0.48
		g.ready = gt
		g.energy = minf(1.0, g.energy + 0.18)
	else:
		# Encajar un golpe resta aire. La esquiva siempre está disponible sin energía.
		g.energy = maxf(0.0, g.energy - 0.13)
	_box_receive()
	_box_phase(BoxPhase.RESET, 0.50 if g.dodged else 0.34)


func _free_hud(sz: Vector2, center: Vector2) -> void:
	if phase != 1:
		return
	if gt < g.counter_until:
		_mar_label("¡CONTRAATACA!", center, 48, Hud.C_GAIN)
	elif g.state == BoxPhase.SLIP:
		_mar_label("¡ESQUIVADO!", center, 40, Color("#FFB779"))
	elif gt < g.tired_until or (g.energy < 0.28 and g.state == BoxPhase.ORDER):
		_mar_label("RECUPERA AIRE", center, 38, Hud.C_YELLOW)
	if g.state == BoxPhase.WARNING and (g.lean_side != g.attacker or gt - g.dodge_time > SLIP_TIME):
		_box_defense(sz)
	var y := sz.y - _safe_bottom() - 24
	_mar_label("TOCA · DIRECTO    ↑ GANCHO    HACIA FUERA · CROCHET", Vector2(sz.x * 0.5, y - 36), 25, Color.WHITE)
	_mar_label("AL CENTRO · ESQUIVA", Vector2(sz.x * 0.5, y), 29, Hud.C_YELLOW)


func _box_phase(state: int, duration: float) -> void:
	g.state = state
	g.since = gt
	g.window = duration
	g.deadline = gt + duration
	if not g.free_mode:
		g.hands.clear()

func _box_difficulty() -> float:
	var pressure := maxf(gt / BOX_LIMIT, maxi(g.hits, g.bear_hits) / float(BOX_GOAL))
	return clampf(0.42 * pressure + 0.58 * g.skill / MAX_LV, 0.0, 1.0)


func _box_window() -> float:
	# La primera indicación necesita margen para leer la serie completa.
	var skill: int = g.skill
	var seconds := 1.8
	for tier in [[5, 10, 0.30], [10, 20, 0.20], [20, 30, 0.20], [30, 40, 0.15], [40, 50, 0.10]]:
		seconds -= float(tier[2]) * smoothstep(tier[0], tier[1], skill)
	return seconds + (0.10 * (g.series.size() - 1) if g.step == 0 else 0.0)


func _box_length() -> int:
	var points: int = g.hits
	if points < 3:
		return 1
	if points == 9:
		return 3
	if points in [5, 6]:
		return 2
	var chance: float = 0.32 + 0.44 * g.skill / MAX_LV + (0.18 if points in [4, 8] else 0.0)
	return (1 if points < 5 else 2) + int(rng.randf() < chance)


func _box_next() -> void:
	g.series.clear()
	g.step = 0
	g.voice = 0
	g.pending = -1
	var previous: int = g.order
	for i in _box_length():
		if g.deck.is_empty():
			g.deck = [0, 1, 2, 3, 4, 5]
			_tiro_shuffle(g.deck)
			if g.deck.back() == previous:
				g.deck.push_front(g.deck.pop_back())
		previous = g.deck.pop_back()
		g.series.append(previous)
	g.order = g.series[0]
	g.failed = false
	g.dodged = false
	_box_phase(BoxPhase.ORDER, _box_window())


func _box_counter(following: bool) -> void:
	if following:
		g.attacker = 1 - g.attacker
		g.remaining -= 1
	else:
		g.exchanges += 1
		g.remaining = 0
		if g.skill > 10 and g.exchanges % (2 if g.skill > 20 else 3) == 0:
			g.remaining = 1
		if g.skill > 30 and g.exchanges % (3 if g.skill > 40 else 4) == 0:
			g.remaining = 2
		g.attacker = rng.randi_range(0, 1)
	g.failed = false
	g.dodged = false
	_quiet_coach()
	var rhythm := rng.randf_range(-0.06, 0.10) if g.skill > 30 else 0.0
	_box_phase(BoxPhase.WARNING, maxf(0.60, lerpf(1.16, 0.68, _box_difficulty()) + rhythm))


func _box_miss(side: int) -> void:
	g.combo = 0
	g.failed = true
	g.slip = 1.0 if side == 0 else -1.0
	_quiet_coach()
	_snd_play("entreno_pifia", -5)
	_box_phase(BoxPhase.SLIP, 0.54)
	_update_score()

const BOX_FINALE := 2.08

func _box_rate() -> float:
	var t: float = g.finish_time
	if t < 0:
		return 1.0
	return smoothstep(0.035, 0.095, t) * (0.25 + 0.75 * smoothstep(0.68, 0.96, t))


func _box_land(side: int, punch: int, action: Dictionary) -> void:
	g.hits += 1
	g.combo += 1
	g.record = maxi(g.record, g.combo)
	var contact := _box_pose(side, punch, BOX_CONTACT[punch]).origin
	if g.hits == BOX_GOAL:
		g.finish_time = 0.0
		action.time = BOX_CONTACT[punch]
		_burst(contact, Color("#ffd497"), 32, 490, 4, 540, 0.65, 1)
	_box_point(0, g.hits, contact)
	g.recoil = 1.0
	g.impact_side = side
	g.impact_kind = punch
	g.marks[2 if punch == 1 else side] += 1
	_snd_play("impacto_" + BOX_PUNCHES[punch].to_lower(), -1.5, 0.64 if g.hits == BOX_GOAL else rng.randf_range(0.94, 1.06))
	_burst(contact, Hud.C_YELLOW, 12, 210, 8, 0, 0.35, 3)


func _box_receive() -> void:
	g.counters += 1
	if g.dodged:
		g.dodges += 1
		_snd_play("click", -4)
	else:
		g.bear_hits += 1
		g.combo = 0
		g.hurt = 1.0
		shake = 0.65
		_snd_play("impacto_directo", -1, 0.81)
		var contact := field.size * Vector2(0.5, 0.723) + Vector2(16 if g.attacker == 0 else -16, -335) * _box_scale()
		_box_point(1, g.bear_hits, contact)


func _esq_step(delta: float) -> void:
	if phase != 1:
		# Terminar el gesto decisivo durante la pausa anterior al resultado.
		if phase == 2 and not end_box.visible:
			if g.finish_time >= 0:
				var previous: float = g.finish_time
				g.finish_time += delta
				if previous < 1.16 and g.finish_time >= 1.16:
					_snd_play("impacto_directo", -6.0, 0.55)
				if g.finish_time >= BOX_FINALE:
					_snd_play("entreno_silbato", -6.0)
					_show_end(_stars_won, g.finish_level)
					return
				delta *= _box_rate()
			g.recoil = maxf(0.0, g.recoil - delta * 2.35)
			for action: Dictionary in g.gloves:
				if not action.is_empty():
					action.time += delta
					if action.time >= BOX_CONTACT[action.kind] + BOX_RECOVERY[action.kind]:
						action.clear()
		return
	if g.free_mode:
		_free_step(delta)
		return
	_box_clock()
	# Solo cuentan los contactos anteriores o simultáneos a la campana.
	if gt >= BOX_LIMIT:
		delta = maxf(0, delta - (gt - BOX_LIMIT))
		gt = BOX_LIMIT
	if g.state in [BoxPhase.ORDER, BoxPhase.CONTACT] and g.voice < g.series.size():
		if not _coach.playing and not (_coach_tts and DisplayServer.tts_is_speaking()):
			# No repetir una indicación ya ejecutada si el jugador se adelanta a la voz.
			g.voice = maxi(g.voice, g.step)
			_speak_punch(g.series[g.voice])
			g.voice += 1
	g.recoil = maxf(0.0, g.recoil - delta * 2.35)
	g.hurt = maxf(0.0, g.hurt - delta * 3.0)
	for side in 2:
		var action: Dictionary = g.gloves[side]
		if action.is_empty():
			continue
		var punch: int = action.kind
		var before: float = action.time
		action.time += delta
		if before < BOX_CONTACT[punch] and action.time >= BOX_CONTACT[punch] and action.landed and g.step == g.series.size() - 1:
			_box_land(side, punch, action)
			if g.hits == BOX_GOAL:
				return
		if action.time >= BOX_CONTACT[punch] + BOX_RECOVERY[punch]:
			action.clear()
	if gt < g.deadline or (gt >= BOX_LIMIT and g.state != BoxPhase.STRIKE):
		return
	match g.state:
		BoxPhase.ORDER:
			_box_miss(int(g.order >= 3))
		BoxPhase.CONTACT:
			if g.step + 1 == g.series.size():
				_box_counter(false)
			else:
				g.step += 1
				g.order = g.series[g.step]
				# Una pulsación anticipada se ejecuta al recuperar la guardia.
				var pending: int = g.pending
				g.pending = -1
				var hands: Dictionary = g.hands.duplicate()
				_box_phase(BoxPhase.ORDER, _box_window())
				if pending >= 0:
					_box_attempt(pending)
				else:
					g.hands = hands
		BoxPhase.SLIP:
			_box_counter(false)
		BoxPhase.WARNING:
			_box_phase(BoxPhase.STRIKE, BOX_STRIKE)
		BoxPhase.STRIKE:
			_box_receive()
			_box_phase(BoxPhase.RESET, BOX_RESET)
		BoxPhase.RESET:
			if g.remaining > 0:
				_box_counter(true)
			else:
				_box_next()


func _speak_punch(order: int) -> void:
	if main and not main.sound_on:
		return
	var locale := TranslationServer.get_locale().get_slice("_", 0)
	var label: String = BOX_PUNCHES[order % 3] + (" IZQUIERDO" if order < 3 else " DERECHO")
	if main and locale != "es" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language(locale)
		if not voices.is_empty():
			_coach_tts = true
			DisplayServer.tts_speak(tr(label), voices[0], clampi(roundi(main.vol_fx * 100), 0, 100), 1.0, 1.12, 0, true)
			return
	var path := "res://assets/entreno/" + label.to_lower().replace(" ", "-") + ".ogg"
	if not _snd.has(path):
		_snd[path] = load(path)
	_coach.stream = _snd[path]
	_coach.play()


func _quiet_coach() -> void:
	_coach.stop()
	if _coach_tts:
		DisplayServer.tts_stop()
		_coach_tts = false


func _box_input(ev: InputEvent) -> void:
	var linking: bool = g.state == BoxPhase.CONTACT and g.step + 1 < g.series.size()
	if not g.free_mode and g.state not in [BoxPhase.ORDER, BoxPhase.WARNING] and not linking:
		return
	if linking and g.pending >= 0:
		return
	var id := -1
	var pos: Vector2
	var down := false
	var drag := false
	if ev is InputEventScreenTouch:
		id = ev.index
		pos = ev.position
		down = ev.pressed
		if ev.canceled:
			g.hands.erase(id)
			return
	elif ev is InputEventScreenDrag:
		id = ev.index
		pos = ev.position
		drag = true
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		pos = ev.position
		drag = true
	else:
		return
	if down:
		g.hands[id] = pos
		return
	if not g.hands.has(id):
		return
	var start: Vector2 = g.hands[id]
	var side := int(start.x >= field.size.x * 0.5)
	var travel := pos - start
	var inward := travel.x * (1.0 if side == 0 else -1.0)
	var threshold := field.size.x * 0.045
	if not drag:
		g.hands.erase(id)
	if g.free_mode:
		_free_gesture(side, travel, inward, threshold, drag, id)
		return
	if g.state == BoxPhase.WARNING:
		if not g.dodged and side == g.attacker and inward >= maxf(threshold, absf(travel.y)):
			g.dodged = true
			g.dodge_time = gt
			g.hands.clear()
		return
	if drag:
		return
	var punch := 0
	if travel.length() > threshold:
		if -travel.y > absf(travel.x):
			punch = 1
		elif inward > absf(travel.y):
			punch = 2
		else:
			punch = -1
	var gesture := side * 3 + punch if punch >= 0 else 6 + side
	if linking:
		g.pending = gesture
		g.hands.clear()
	else:
		_box_attempt(gesture)


func _box_attempt(gesture: int) -> void:
	if gesture >= 6:
		_box_miss(gesture - 6)
		return
	var side := int(gesture >= 3)
	var punch := gesture % 3
	var landed: bool = gesture == g.order
	g.gloves[side] = {"kind": punch, "time": 0.0, "landed": landed}
	if landed:
		_box_phase(BoxPhase.CONTACT, BOX_CONTACT[punch] + BOX_RECOVERY[punch])
	else:
		_box_miss(side)


func _box_series(center: Vector2, progress: float) -> void:
	var count: int = g.series.size()
	var unit := minf(field.size.x / 720.0, field.size.y / 1280.0)
	var gap := 177.0 * unit
	var first := center - Vector2(gap * (count - 1) * 0.5, 0)
	var done := Color("#63F5AB")
	var failed := Color("#FF493F")
	if count > 1:
		var last := first + Vector2(gap * (count - 1), 0)
		field.draw_line(first, last, Hud.NAVY, 20 * unit, true)
		field.draw_line(first, last, Color("#AEC1DC"), 6 * unit, true)
		if g.step > 0:
			field.draw_line(first, first + Vector2(gap * g.step, 0), done, 7 * unit, true)
	for i in count:
		var id: int = g.series[i]
		var current: bool = i == g.step
		var completed: bool = i < g.step or (current and g.state == BoxPhase.CONTACT and gt - g.since >= BOX_CONTACT[id % 3])
		var pos := first + Vector2(gap * i, 0)
		var radius := unit * (1.24 if current else 0.99)
		var tint := done if completed else (Hud.C_YELLOW if current else Color("#E0EBFF"))
		if current and g.failed:
			tint = failed
		_xf_local(pos, 0, Vector2.ONE * radius)
		field.draw_circle(Vector2(0, 5), 66, Color("#09132ABC"), true, -1, true)
		field.draw_circle(Vector2.ZERO, 64, Hud.NAVY, true, -1, true)
		field.draw_circle(Vector2.ZERO, 60, tint, true, -1, true)
		_draw_box_cue(id, Vector2.ZERO)
		if current and g.state == BoxPhase.ORDER:
			field.draw_arc(Vector2.ZERO, 59, -PI/2, TAU*progress-PI/2, 64, Color("#38445D"), 6, true)
			if progress > 0.72:
				field.draw_arc(Vector2.ZERO, 59, TAU*progress-PI/2, 1.5*PI, 48, failed, 6, true)
		if completed:
			field.draw_circle(Vector2(39, -42), 21, Hud.NAVY)
			field.draw_circle(Vector2(39, -42), 18, done)
			field.draw_polyline(PackedVector2Array([Vector2(29,-42), Vector2(36,-35), Vector2(49,-49)]), Hud.NAVY, 6, true)
		_xf_reset()
		_mar_label("IZQ" if id < 3 else "DER", pos + Vector2(0, unit * 97), 27, tint)
	if g.failed:
		_box_cross(first + Vector2(gap * g.step, 0), progress)
	else:
		var order: int = g.order
		var label: String = BOX_PUNCHES[order % 3] + (" IZQUIERDO" if order < 3 else " DERECHO")
		_mar_label(label, center + Vector2(0, unit * 151), 48, Hud.C_YELLOW)


func _draw_box_cue(order: int, center: Vector2) -> void:
	var hand := 1.0 if order < 3 else -1.0
	var color := Color("#ff5244") if order < 3 else Color("#49beff")
	field.draw_circle(center, 55, Color("#142031"))
	field.draw_arc(center, 52, 0, TAU, 48, color, 5, true)
	if order % 3 == 0:
		field.draw_circle(center, 13, color)
		field.draw_arc(center, 24 + 3 * sin(gt * 5), 0, TAU, 32, color, 4, true)
		return
	var points := PackedVector2Array()
	for i in 12:
		var t := i / 11.0
		var point := Vector2(0, 28 - 55 * t) if order % 3 == 1 else Vector2(hand * (-26 + 51 * t), 18 - 24 * sin(t * PI * 0.70))
		points.append(center + point)
	field.draw_polyline(points, color, 11, true)
	var tip := points[-1]
	var dir := (tip - points[-2]).normalized()
	field.draw_colored_polygon(PackedVector2Array([tip + dir * 9, tip - dir * 9 + dir.orthogonal() * 12, tip - dir * 9 - dir.orthogonal() * 12]), color)


# Coordenadas de pantalla normalizadas para que el arco conserve su silueta en móvil.
func _box_pose(side: int, punch: int, elapsed: float) -> Transform2D:
	var home := Vector2(0.20, 0.83)
	var point := home
	var angle := -0.13
	var scale_k := 1.0
	# Apuntar a la cara también en pantallas alargadas donde limita el ancho del ring.
	var unit := _box_scale()
	var cheek := Vector2(0.5 - 47 * unit / field.size.x, 0.723 - 387 * unit / field.size.y)
	var chin := Vector2(0.5, 0.723 - 354 * unit / field.size.y)
	var t := clampf(elapsed / BOX_CONTACT[punch], 0.0, 1.0)
	var extend := smoothstep(0.0, 1.0, t)
	match punch:
		0: # Directo: un solo eje desde la guardia hasta el centro.
			point = home.lerp(cheek, extend)
			angle += 0.23 * extend
			scale_k -= 0.35 * extend
		1: # Gancho: carga baja y subida casi vertical bajo la barbilla.
			var low := Vector2(0.43, 0.87)
			var lift := smoothstep(0.38, 1.0, t)
			point = home.lerp(low, smoothstep(0.0, 0.38, t)).lerp(chin, lift)
			angle += 0.62 * sin(PI * extend) - 0.14 * lift
			scale_k += 0.09 * sin(PI * extend) - 0.24 * lift
		2: # Crochet: abre hacia la cuerda y barre de lado con el guante girado.
			point = home.bezier_interpolate(Vector2(0.055, 0.63), Vector2(0.09, cheek.y), cheek, extend)
			angle += 1.35 * extend
			scale_k -= 0.18 * extend
	var back := smoothstep(0.0, BOX_RECOVERY[punch], elapsed - BOX_CONTACT[punch])
	point = point.lerp(home, back)
	angle = lerpf(angle, -0.13, back)
	scale_k = lerpf(scale_k, 1.0, back)
	if side == 1:
		point.x = 1.0 - point.x
		angle = -angle
	return Transform2D(angle, Vector2.ONE * scale_k, 0.0, point * field.size)


# Piezas del campeón en los píxeles de la ilustración original (480 × 529).
# Los apoyos se quedan en la lona. Cadera, cintura y cabeza siguen arcos distintos.
const BOX_CHAMP := preload("res://assets/entreno/campeon.webp")
const BOX_FACES := preload("res://assets/entreno/rostros.webp")
const BOX_FALL := preload("res://assets/entreno/caida.webp")
const BOX_ARMS := [
	[Vector2(59, 201), Vector2(109, 192), Vector2(115, 177), Vector2(133, 157), Vector2(154, 149),
	Vector2(175, 150), Vector2(194, 158), Vector2(209, 175), Vector2(215, 195), Vector2(213, 216),
	Vector2(203, 230), Vector2(186, 236), Vector2(171, 235), Vector2(158, 249), Vector2(146, 276), Vector2(120, 303), Vector2(56, 303)],
	[Vector2(310, 279), Vector2(302, 256), Vector2(285, 254), Vector2(272, 239), Vector2(269, 220),
	Vector2(274, 198), Vector2(287, 181), Vector2(304, 171), Vector2(325, 167), Vector2(344, 172),
	Vector2(361, 185), Vector2(373, 212), Vector2(415, 222), Vector2(415, 311), Vector2(345, 307)]
]

func _box_scale() -> float:
	return minf(field.size.y * 0.395 / 529.0, field.size.x / 524.0)


func _box_piece(points: PackedVector2Array, tint := Color.WHITE, dest := PackedVector2Array()) -> void:
	var uv := PackedVector2Array()
	for p in points:
		uv.append(p / Vector2(480, 529))
	field.draw_polygon(points if dest.is_empty() else dest, PackedColorArray([tint]), uv, BOX_CHAMP)

func _box_band(y: float, bottom: float, top_shift: Vector2, low_shift: Vector2) -> void:
	var corners := PackedVector2Array([Vector2(0, y), Vector2(480, y), Vector2(480, bottom), Vector2(0, bottom)])
	_box_piece(corners, Color.WHITE, PackedVector2Array([corners[0]+top_shift, corners[1]+top_shift,
		corners[2]+low_shift, corners[3]+low_shift]))

# Halo rojizo, hematoma violeta y costuras raspadas. La forma irregular
# se mantiene en coordenadas de la cara para que no se deslice al esquivar.
func _box_bruise(face: Transform2D, p: Vector2, count: int, slope: float, chin := false) -> void:
	if count == 0:
		return
	var depth := clampf((count - 1) / 3.0, 0.0, 1.0)
	var radius := lerpf(24.0, 35.0, depth) if not chin else lerpf(16.0, 22.0, depth)
	var local := face * Transform2D(slope, Vector2(1, 0.57 if chin else 0.64), 0, p)
	field.draw_set_transform_matrix(local)
	for i in 9:
		var t := i / 8.0
		var tint := Color("#af4744").lerp(Color("#47203e"), smoothstep(0, 0.62, t))
		tint.a = (0.085 + 0.126 * t) * (1.0 + 0.55 * depth)
		var offset := Vector2(-4 * t, 3 * t)
		field.draw_circle(offset, radius * (1.12 - 0.095 * i), tint, true, -1, true)
	# Pequeñas zonas de inflamación rompen el borde circular y dejan ver el tejido.
	for i in 5:
		var point := Vector2.from_angle(2.4 * i + slope) * radius * 0.69
		field.draw_circle(point, radius * (0.29 + i * 0.026), Color(0.37, 0.09, 0.22, 0.14 + depth * 0.13), true, -1, true)
	field.draw_arc(Vector2(0, 1), radius * 0.81, 0.78, 2.45, 16, Color("#ffab985c"), 2.8, true)
	# Arañazos de largo desigual en los pómulos. Dejar libre la costura del hocico.
	if not chin:
		var direction := 1 if slope > 0 else -1
		for i in mini(3, count + 1):
			var start := Vector2(direction * (7 * i - 10), 6 - 2 * i)
			var end := start + Vector2(direction * (7 - i), -14 + 3 * i)
			field.draw_line(start, end, Color("#2a113b"), 5, true)
			field.draw_line(start + Vector2(1, 1), end + Vector2(1, 1), Color("#e79a76bb"), 1.5, true)
	field.draw_set_transform_matrix(face)


# La cadera inicia el desplazamiento y los guantes recuperan la guardia al final.
# Cada canal llega al máximo cerca del contacto y vuelve a cero con velocidad nula.
func _box_evade(lag: float) -> float:
	if g.free_mode:
		if not g.moving:
			return 0.0
	elif g.state != BoxPhase.CONTACT or g.step + 1 >= g.series.size():
		return 0.0
	var elapsed: float = gt - g.since
	var contact: float = BOX_CONTACT[g.order % 3]
	var start := lag * 0.025
	var peak := contact * (0.77 + lag * 0.17)
	var release := contact + 0.025 + lag * 0.018
	return smoothstep(start, peak, elapsed) * (1.0 - smoothstep(release, g.window, elapsed))


# Las cuatro vistas comparten un pivote en la nuca. La posición de cada
# contusión se expresa en el espacio de la pose para que siga al pómulo.
func _box_face(face: Transform2D, age: float) -> void:
	var pose := 1 if g.state == BoxPhase.ORDER and fmod(gt + 1.15, 3.17) < 0.095 else 0
	if age < 0.52:
		pose = 3 if g.impact_kind == 1 else 2
	elif age < 0.72:
		pose = 1
	var mirror: bool = pose == 2 and g.impact_side == 1
	if mirror:
		face = face * Transform2D(0, Vector2(-1, 1), 0, Vector2(480, 0))
	field.draw_set_transform_matrix(face)
	var tile := BOX_FACES.get_size() * 0.5
	var rect := Rect2(111, -24, 258, 240)
	field.draw_texture_rect_region(BOX_FACES, rect, Rect2(Vector2(pose%2, pose/2)*tile, tile))
	var left := Vector2(191, 122)
	var right := Vector2(298, 122)
	var jaw := Vector2(246, 174)
	if pose == 2:
		left = Vector2(242, 119)
		right = Vector2(340, 108)
		jaw = Vector2(303, 163)
	elif pose == 3:
		left = Vector2(181, 82)
		right = Vector2(304, 82)
		jaw = Vector2(246, 144)
	_box_bruise(face, left, g.marks[int(mirror)], 0.19)
	_box_bruise(face, right, g.marks[int(not mirror)], -0.19)
	_box_bruise(face, jaw, g.marks[2], 0.0, true)


func _box_fall(base: Transform2D, t: float) -> void:
	# Los pies se mantienen cerca de la lona mientras la cadera cae hacia atrás.
	var frame := 0 if t < 0.98 else (1 if t < 1.16 else (2 if t < 1.40 else 3))
	var tile := BOX_FALL.get_size() * 0.5
	var drop := smoothstep(0.8, 1.23, t)
	var bounce := sin(PI * clampf((t - 1.16) / 0.30, 0, 1))
	var w := lerpf(495, 453, drop)
	var h := w - 46 * drop + 18 * bounce
	var offset := 19.0 * (1 if g.impact_side == 0 else -1) * (1.0-drop)
	var bottom := 535.0 - 22*drop - 7*bounce
	var mat := base * Transform2D(0, Vector2(w,h)/tile, 0, Vector2(240+offset-w*0.5,bottom-h))
	field.draw_set_transform_matrix(mat)
	field.draw_texture_rect_region(BOX_FALL, Rect2(Vector2.ZERO,tile), Rect2(Vector2(frame%2,frame/2)*tile,tile))
	var center: Vector2 = [Vector2(333,113),Vector2(323,211),Vector2(327,210),Vector2(315,219)][frame]
	_box_bruise(mat, center + Vector2(-59,9), g.marks[0], 0.16)
	_box_bruise(mat, center + Vector2(59,7), g.marks[1], -0.16)
	_box_bruise(mat, center + Vector2(0,55), g.marks[2], 0, true)
	_xf_reset()


func _box_champion(base: Transform2D, warning: float, reach: float, slip: float) -> void:
	var beat := gt * 5.2
	var impact_age := 1.0 - float(g.recoil)
	var hit := smoothstep(0, 0.20, impact_age) * (1.0 - smoothstep(0.20, 1.0, impact_age))
	var weight := _box_evade(0)
	var evade := _box_evade(0.65)
	var cover := _box_evade(1.0)
	var away := 1.0 if g.order < 3 else -1.0
	var dodge := Vector2.ZERO
	var retreat := 0.0
	match g.order % 3:
		0: # Directo: sacar la cabeza de la línea del guante.
			dodge = Vector2(away * 105, 19)
		1: # Gancho ascendente: cargar el pie trasero, mentón recogido.
			dodge = Vector2(away * 72, -21)
			retreat = evade
		2: # Crochet: flexionar las rodillas y rodar por debajo en U.
			var turn := smoothstep(0.08, 0.86, (gt - g.since) / g.window)
			dodge = Vector2(away * lerpf(60, -55, turn), 91)
	var sign_x := 1.0 if g.attacker == 0 else -1.0
	var direction := 1.0 if g.impact_side == 0 else -1.0
	var punch_x: float = hit * direction * (50 if g.impact_kind == 2 else 22)
	var dip: float = absf(slip) * 43 + warning * 12 - hit * (34 if g.impact_kind == 1 else 8)
	var sway := sin(beat * 0.63) * 12 + slip * 94 + sign_x * (reach * 34 - warning * 17) + punch_x
	var hip := Vector2(sway * 0.29, cos(beat * 2) * 3 + dip * 0.32)
	hip += Vector2(dodge.x * 0.26, maxf(0, dodge.y) * 0.32) * weight
	var belt := Vector2(sway * 0.38 + dodge.x * weight * 0.36, hip.y)
	var neck := Vector2(sway * 0.79, dip * 0.83 + cos(beat * 2 - 0.4) * 5)
	neck += dodge * Vector2(0.71, 0.78) * evade
	var chin := Vector2(240, 175)
	var head := Vector2(sway * 0.94, dip * 0.90 + cos(beat * 2 - 0.7) * 5)
	var rebound := sin(PI * smoothstep(0.53, 1, impact_age))
	var tilt := slip * 0.21 + sin(beat) * 0.035
	tilt += direction * (hit * (0.33 if g.impact_kind == 2 else 0.18) - rebound * 0.07)
	head += Vector2(direction * (hit * 16 - rebound * 9), -hit * (18 if g.impact_kind == 1 else 4))
	head += dodge * evade
	tilt += evade * dodge.x * 0.0021 - retreat * away * 0.09
	field.draw_set_transform_matrix(base)
	_box_band(435, 529, Vector2.ZERO, Vector2.ZERO)
	_box_band(358, 435, hip, Vector2.ZERO)
	_box_band(306, 358, belt, hip)
	# El pecho continúa detrás de los guantes incluso al levantar la guardia.
	_box_piece(PackedVector2Array([Vector2(145, 264), Vector2(313, 264), Vector2(313, 307), Vector2(145, 307)]),
		Color.WHITE, PackedVector2Array([Vector2(145, 264)+belt, Vector2(313, 264)+belt, Vector2(313, 307)+belt, Vector2(145, 307)+belt]))
	# Mantener el ancho de la costura central al girar los hombros.
	var chest_top := [217, 229, 254, 268]
	var chest_low := [158, 229, 254, 301]
	var shoulder := [149, 229, 254, 330]
	var waist := [150, 229, 254, 312]
	for i in 3:
		_box_piece(PackedVector2Array([Vector2(chest_top[i], 197), Vector2(chest_top[i+1], 197),
			Vector2(chest_low[i+1], 265), Vector2(chest_low[i], 265)]), Color.WHITE,
			PackedVector2Array([Vector2(shoulder[i], 151 + absf(shoulder[i]-240)*0.46)+neck, Vector2(shoulder[i+1], 151 + absf(shoulder[i+1]-240)*0.46)+neck,
			Vector2(waist[i+1], 265)+belt, Vector2(waist[i], 265)+belt]))
	var face := base * Transform2D(tilt, Vector2.ONE * (1.0 - 0.13 * retreat), 0.0, chin + head).translated_local(-chin)
	_box_face(face, impact_age)
	for i in 2:
		var side: int = g.attacker if i == 1 else 1 - g.attacker
		var active := i == 1
		var ext := reach if active else 0.0
		var load_up := warning if active else 0.0
		var pivot := Vector2(163, 198) if side == 0 else Vector2(322, 218)
		var guard := neck * 0.9 + Vector2(4 * sin(beat + side * PI), 6 * cos(beat + side * PI) - 5)
		guard += Vector2(-sign_x * 15 * load_up, 10 * load_up - (0 if active else 18 * (warning + reach)))
		var inward := 1.0 if side == 0 else -1.0
		guard += Vector2(-inward * 12, 28) * hit
		guard += Vector2(12 * inward, -27 if inward == away else -11) * cover
		var target := Vector2(240 + sign_x * 16, 194 - 32 * sin(PI * ext))
		var pos := (pivot + guard).lerp(target, ext)
		if active and g.get("arc", false):
			# Crochet del oso. El hombro acompaña el arco y la mano vuelve a la guardia.
			pos += Vector2(-sign_x * 76.0, -26.0) * sin(PI * ext)
			pos.x -= sign_x * 18.0 * load_up
		if active and g.free_mode and g.lean_side == side:
			var age: float = gt - g.dodge_time
			var bypass := smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.37, 0.58, age))
			pos.x -= sign_x * 106.0 * ext * bypass
		var scale_arm := 1.10 + 1.52 * ext + 0.055 * sin(ext * PI)
		var rot := 0.054 * sin(beat + side) + sign_x * (ext * 0.52 - load_up * 0.16)
		if active and g.get("arc", false):
			rot += sign_x * ext * 0.69
		rot += inward * cover * 0.16
		scale_arm -= 0.09 * retreat
		var arm := base * Transform2D(rot, Vector2.ONE * scale_arm, 0, pos).translated_local(-pivot)
		field.draw_set_transform_matrix(arm)
		var flash := 0.0
		if active and g.state == BoxPhase.WARNING:
			flash = 0.5 + 0.5 * cos((gt - g.since) * TAU * 3.0 / g.window)
			field.draw_circle(pivot, 68, Color(1, 0.52, 0.04, flash * 0.4))
			field.draw_arc(pivot, 57 + 10 * flash, 0, TAU, 48, Color(1, 0.92, 0.4, 0.35 + flash * 0.65), 5, true)
		_box_piece(PackedVector2Array(BOX_ARMS[side]), Color(1.0 + flash * 1.8, 1.0 + flash * 1.8, 1.0 + flash * 1.8, 1))
	_xf_reset()

func _box_cross(center: Vector2, t: float) -> void:
	var scale_x := 0.84 + 0.36 * sin(PI * minf(1, t * 3))
	_xf_local(center, -0.15, Vector2.ONE * scale_x)
	var star := PackedVector2Array()
	for i in 24:
		star.append(Vector2.from_angle(PI * i / 12) * (108 if i % 2 == 0 else 68))
	field.draw_colored_polygon(star, Hud.C_YELLOW)
	star.append(star[0])
	field.draw_polyline(star, Hud.NAVY, 7, true)
	for i in 3:
		for d in [-1, 1]:
			var end := Vector2(43, 43*d)
			field.draw_line(-end, end, [Hud.NAVY, Color.WHITE, Color("#ef313e")][i], [46, 33, 23][i], true)
	_xf_reset()

# La punta del índice se desliza sobre la flecha. Se refleja todo el gesto
# para la izquierda, sin dibujar ningún control en el lado contrario.
const BOX_FINGER := [
	Vector2(-10, 48), Vector2(-10, 9), Vector2(-8, 3), Vector2(-3, 0),
	Vector2(3, 0), Vector2(8, 3), Vector2(10, 9), Vector2(10, 34),
	Vector2(16, 31), Vector2(23, 32), Vector2(28, 37), Vector2(35, 36),
	Vector2(42, 39), Vector2(45, 44), Vector2(52, 44), Vector2(59, 49),
	Vector2(61, 58), Vector2(59, 76), Vector2(52, 91), Vector2(51, 101),
	Vector2(3, 101), Vector2(1, 92), Vector2(-11, 80), Vector2(-35, 55),
	Vector2(-37, 49), Vector2(-34, 43), Vector2(-28, 41), Vector2(-21, 42),
	Vector2(-10, 51), Vector2(-10, 48)
]

func _box_defense(sz: Vector2) -> void:
	if g.dodged:
		return
	var dir := 1.0 if g.attacker == 0 else -1.0
	var unit := minf(sz.x / 720.0, sz.y / 1280.0)
	var origin := Vector2(sz.x * 0.5 - dir * 290 * unit, sz.y * 0.785)
	var scale_xy := Vector2(dir, 1) * unit
	_xf_local(origin, 0, scale_xy)
	# Dejar la punta visible durante todo el recorrido, incluso en el aviso más corto.
	var arrow := PackedVector2Array([Vector2(-12, -6), Vector2(196, -12),
		Vector2(188, -39), Vector2(268, 0), Vector2(188, 39),
		Vector2(196, 12), Vector2(-12, 6), Vector2(-12, -6)])
	field.draw_polyline(arrow, Hud.NAVY, 12, true)
	field.draw_colored_polygon(arrow, Hud.C_YELLOW)
	field.draw_line(Vector2(8, -4), Vector2(194, -7), Color.WHITE, 4, true)
	var elapsed: float = gt - g.since
	var cycle := fposmod(elapsed / (g.window * 0.5), 1.0)
	var slide := smoothstep(0.0, 0.85, cycle)
	var opacity := 1.0 - smoothstep(0.83, 1.0, cycle)
	if elapsed >= g.window * 0.5:
		opacity *= smoothstep(0, 0.09, cycle)
	var tip := Vector2(157 * slide, -3)
	_xf_local(origin + tip * scale_xy, -dir * 0.10 * sin(PI * slide), scale_xy)
	var ink := Color(Hud.NAVY, opacity)
	var white := Color(Color.WHITE, opacity)
	for i in 2:
		var y := 27 + 40 * i
		var start := Vector2(-34, y)
		var end := start - Vector2((44 + 21 * i) * slide, 0)
		field.draw_line(start, end, ink, 10, true)
		field.draw_line(start, end, white, 4, true)
	var hand := PackedVector2Array(BOX_FINGER)
	field.draw_colored_polygon(hand, white)
	field.draw_polyline(hand, ink, 6, true)
	for joint in [Vector2(10, 34), Vector2(28, 37), Vector2(45, 44)]:
		field.draw_line(joint, joint + Vector2(0, 13), ink, 5, true)
	field.draw_line(Vector2(5, 92), Vector2(50, 92), Color(Hud.C_YELLOW, opacity), 9, true)
	_xf_reset()

# Dos trazos cortos siguen el arco real del guante y desaparecen al recogerlo.
func _box_trail(side: int, action: Dictionary) -> void:
	var kind: int = action.kind
	var contact: float = BOX_CONTACT[kind]
	var elapsed: float = action.time
	if elapsed <= 0.02 or elapsed > contact + 0.07:
		return
	var alpha := 1.0 - smoothstep(contact, contact + 0.07, elapsed)
	var tint := Color("#FF947B") if side == 0 else Color("#81DFFF")
	var end := minf(elapsed, contact)
	var begin := maxf(0, end - 0.085)
	var previous := _box_pose(side, kind, begin).origin
	for i in range(1, 7):
		var fraction := i / 6.0
		var point := _box_pose(side, kind, lerpf(begin, end, fraction)).origin
		var offset := (point - previous).normalized().orthogonal() * field.size.x * 0.042
		if point.distance_squared_to(previous) > 1:
			field.draw_line(previous - offset, point - offset, Color(tint, alpha * fraction * 0.85), 2 + fraction * 7, true)
			field.draw_line(previous + offset, point + offset, Color(Color.WHITE, alpha * fraction * 0.64), 1 + fraction * 4, true)
		previous = point


func _esq_draw() -> void:
	var sz := field.size
	var t := clampf((gt - g.since) / g.window, 0, 1)
	var defense: bool = g.state in [BoxPhase.WARNING, BoxPhase.STRIKE, BoxPhase.RESET]
	var reset := smoothstep(0, 1, t) if g.state == BoxPhase.RESET else 0.0
	var warning := smoothstep(0, 1, t) if g.state == BoxPhase.WARNING else 0.0
	var reach := 0.0
	if g.state == BoxPhase.STRIKE:
		reach = smoothstep(0, 1, t)
		warning = 1.0 - reach
	elif g.state == BoxPhase.RESET:
		reach = 1.0 - reset
		if g.free_mode and g.dodged:
			# Retirar el guante que pasó de largo antes del contraataque.
			reach = 1.0 - smoothstep(0.0, 0.44, t)
	var slip := 0.0
	if g.state == BoxPhase.SLIP and not g.free_mode:
		slip = g.slip * smoothstep(0, 0.37, t) * (1.0 - smoothstep(0.44, 1, t))
	var lean := 0.0
	if g.free_mode:
		var age: float = gt - g.dodge_time + maxf(g.finish_time, 0.0)
		lean = (1 if g.lean_side == 0 else -1) * smoothstep(0, 0.12, age) * (1.0 - smoothstep(0.37, 0.58, age))
		lean *= 1.0 - smoothstep(0.0, 0.14, gt - g.center_at)
	elif defense and g.dodged:
		lean = (1 if g.attacker == 0 else -1) * smoothstep(0, 0.16, gt-g.dodge_time) * (1.0-reset)
	# El zoom del remate solo afecta al ring, nunca al HUD o a los controles.
	var saved := _xf
	if g.finish_time >= 0:
		var closeup := smoothstep(0.0, 0.43, g.finish_time) * (1.0 - smoothstep(0.58, 1.12, g.finish_time))
		var anchor := sz * Vector2(0.5, 0.45)
		var zoom := 1.0 + 0.39 * closeup
		_xf = saved * Transform2D(0, Vector2.ONE * zoom, 0, anchor * (1.0 - zoom))
		_xf_reset()
	var camera := Vector2(-lean * sz.x * 0.26, -absf(lean) * sz.y * 0.045)
	field.draw_texture_rect(preload("res://assets/entreno/ring.webp"), Rect2(camera * 0.16 - sz * 0.05, sz * 1.1), false)
	var foot := sz * Vector2(0.5, 0.723) + camera
	var k := _box_scale()
	var grounded := smoothstep(0.91, 1.18, g.finish_time)
	var shadow_center := foot - Vector2(0, k * lerpf(3, 73, grounded))
	for layer in 5:
		var spread := 1.0 - layer * 0.115
		_shadow(shadow_center, k * lerpf(178, 223, grounded) * spread,
			k * lerpf(22, 66, grounded) * spread, 0.105 + grounded * 0.066)
	if grounded < 1:
		for side in [-1, 1]:
			_shadow(foot + Vector2(side*107*k,-5*k), k*54, k*9, 0.34*(1.0-grounded))
	for i in 28:
		var dust := Vector2(fposmod(i*117.7 + 16*sin(gt*0.86+i),sz.x), fposmod(i*211.3-gt*(7+i%9),sz.y*0.68))
		field.draw_circle(dust + camera*0.32, 1.1 + (i%4)*0.46, Color(1,0.84,0.52,0.24+0.16*sin(gt+i)))
	var base := _xf * Transform2D(0, Vector2.ONE * k, 0, foot).translated_local(Vector2(-240, -529))
	var fin: float = g.finish_time
	if fin >= 0.8:
		_box_fall(base, fin)
	else:
		_box_champion(base, warning, reach, slip)
	for side in 2:
		var action: Dictionary = g.gloves[side]
		if not action.is_empty():
			_box_trail(side, action)
		var pose := _box_pose(side, int(action.get("kind", 0)), float(action.get("time", 0)))
		pose.origin += Vector2(lean * sz.x * 0.06, 5 * sin(gt * 5 + side * PI) + g.hurt * 52)
		var glove := preload("res://assets/entreno/guante.webp") if side == 0 else preload("res://assets/entreno/guante_azul.webp")
		var glove_size := Vector2(sz.x * 0.21, sz.x * 0.31)
		field.draw_set_transform_matrix(_xf * pose)
		field.draw_texture_rect(glove, Rect2(-glove_size * 0.5, glove_size), false)
		_xf_reset()
	_xf = saved
	_xf_reset()
	if phase == 2:
		return
	if g.hurt > 0:
		field.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.06, 0.02, 0.26*g.hurt))
	var center := sz * Vector2(0.5, 0.185)
	center.y = maxf(center.y, time_bar.global_position.y - field.global_position.y + time_bar.size.y + 88)
	if g.free_mode:
		_free_hud(sz, center)
		return
	if defense:
		if g.state == BoxPhase.WARNING:
			_box_defense(sz)
		var msg := "¡BIEN!" if g.dodged else ("¡GOLPE!" if g.state == BoxPhase.RESET else "¡ESQUIVA!")
		_mar_label(msg, center + Vector2(0, 20), 68, Hud.C_YELLOW)
		if g.state == BoxPhase.WARNING and not g.dodged:
			_mar_label("DESLIZA AL CENTRO", sz * Vector2(0.5, 0.966), 40, Color.WHITE)
		return
	_box_series(center, t)
	for side in 2:
		_mar_label("IZQ" if side == 0 else "DER", sz * Vector2(0.2 if side == 0 else 0.8, 0.928), 36, Color.WHITE)
	_mar_label("TOCA: DIRECTO   ·   ↑ GANCHO   ·   AL CENTRO: CROCHET", sz * Vector2(0.5, 0.975), 29, Color.WHITE)

# ============================================================ 4. MARCHA AL COMPÁS
# 7 dic (Pablo): «distintas marchas militares que suenan bien si se marcha correctamente. Hay que
# añadir pulsaciones seguidas, pulsaciones a la par y pulsaciones en el centro (saludo a la vez, o
# mirar al mismo lado a la vez)». Tres marchas (tools/gen_marchas_entreno.py) en dos pistas: la
# base suena siempre y la melodía solo cuando el pelotón lleva el paso; al fallar, trompetazo
# desafinado y la melodía se apaga hasta recuperar el paso. Tres carriles: izquierda, centro y
# derecha; a la par = izquierda y derecha a la vez; redoble = toques seguidos; centro = saludo o
# vista a la derecha. Sube el ritmo (cadencia).

const MARCH_CATALOG = preload("res://assets/audio/entreno_marcha_catalog.json")
const MAR_DIRECTIONS := {"T": Vector2.ZERO, "U": Vector2.UP, "D": Vector2.DOWN, "L": Vector2.LEFT, "R": Vector2.RIGHT}
const MAR_HELP := [
	"Toca la diana mientras baja. También puedes tocar su carril cuando se acerque al aro.",
	"Si ves tres dianas seguidas, toca cada una una vez.",
	"Dos dianas doradas unidas llegan juntas. Toca sus dos aros a la vez, con un dedo en cada uno.",
	"Cuando una flecha llegue a su aro, desliza en la dirección que indica. Puedes empezar el gesto en cualquier punto de la botonera inferior.",
]
const MAR_GOLD := Color("#ffd079")
const MAR_LANE_COLORS := [Color("#ffb965"), Color("#69e6bc"), Color("#73c9ff")]
const MAR_IMPACT_TIME := 0.38
const MAR_PAD_TOP := 115.0
var _mar_audio: AudioStreamSynchronized
var _last_march: String = ""


var _march_bag: Array = []
var _bells: AudioStreamPlayer

func _build_bells() -> void:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(22050)
	for i in 11025:
		var t := float(i) / sound.mix_rate
		var wave := TAU * 523.25 * t
		var sample := sin(wave) + 0.39 * sin(wave * 2.01) + 0.17 * sin(wave * 3.97)
		var envelope := minf(1, t * 170) * exp(-9.0 * t) * minf(1, (0.5 - t) * 40)
		pcm.encode_s16(i * 2, int(sample * envelope * 15000))
	sound.data = pcm
	_bells = AudioStreamPlayer.new()
	_bells.bus = "Musica"
	_bells.stream = sound
	_bells.volume_db = -12
	add_child(_bells)

func _march_countermelody(st: float) -> void:
	var eighth := floori((st / float(g.beat) - g.cin) * 2)
	if eighth < 0 or eighth >= int(g.beats) * 2 or eighth == g.get("last_eighth", -1):
		return
	g.last_eighth = eighth
	var phrase := eighth % 8
	if phrase != 3 and phrase != 6 and not (phrase == 7 and eighth % 32 == 31):
		return
	var root: int = int(g.roots[eighth / (2 * int(g.chord_beats))])
	var interval := 7 if phrase == 3 else (4 if phrase == 6 else 12)
	_bells.pitch_scale = pow(2.0, (root + interval + 12 - 72) / 12.0)
	_bells.volume_db = -13.0 + linear_to_db(clampf(g.health, 0.1, 1))
	_bells.play()

func _mar_init(chart_id := "") -> void:
	var catalog: Dictionary = MARCH_CATALOG.data
	if chart_id.is_empty():
		if _march_bag.is_empty():
			_march_bag = catalog.charts.keys()
		var options := _march_bag.filter(func(id): return catalog.charts[id].song != _last_march)
		if options.is_empty():
			options = _march_bag
		chart_id = options[rng.randi_range(0, options.size() - 1)]
		_march_bag.erase(chart_id)
	var chart: Dictionary = catalog.charts[chart_id]
	var key: String = chart.song
	_last_march = key
	var song: Dictionary = catalog.songs[key]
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
	var chart_notes: Array = meta.notes
	if chart_id != key:
		chart_notes = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/entreno_marcha_%s.json" % chart_id))
	for e in chart_notes:
		var lvl: int = int(e.get("lvl", 0))
		var mx: int = int(e.get("max", 99))
		if lvl > L or mx < L:
			continue
		var beat_index := floori(float(e["b"]))
		var gesture := Vector2.ZERO
		match String(e["kind"]):
			"paso":
				# Desplazar el motivo por compás alterna las direcciones entre manos.
				var phrase: String = chart.gestures
				gesture = MAR_DIRECTIONS[phrase[(beat_index + floori(beat_index / 8.0)) % phrase.length()]]
			"saludo": gesture = Vector2.UP
			"vista": gesture = Vector2.RIGHT
		notes.append({"gesture": gesture, "t": (cin + float(e["b"])) * beat, "lane": int(e["lane"]), "kind": String(e["kind"]), "res": -1})
	var base := "res://assets/audio/entreno_marcha_%s_base.ogg" % key
	var melody := "res://assets/audio/entreno_marcha_%s_mel.ogg" % key
	_mar_audio = null
	_music.stream = null
	if ResourceLoader.exists(base):
		_mar_audio = AudioStreamSynchronized.new()
		_mar_audio.stream_count = 2 if ResourceLoader.exists(melody) else 1
		_mar_audio.set_sync_stream(0, load(base))
		if _mar_audio.stream_count == 2:
			_mar_audio.set_sync_stream(1, load(melody))
		_music.stream = _mar_audio
	g = {"chart_id": chart_id, "beats": meta.beats, "roots": song.roots, "chord_beats": song.chord_beats,
		"notes": notes, "beat": beat, "cin": cin, "title": String(meta.get("title", "")), "perfect": 0, "good": 0, "miss": 0,
		"count": 0, "impacts": [], "stumble": {}, "started": false, "dur": (cin + int(meta.beats)) * beat + 1.6,
		"judge": "", "judge_t": 0.0, "combo": 0, "health": 1.0, "salute": 0.0, "vista": 0.0, "stomp": 0.0, "roll": 0.0}
	title_lbl.text = (tr("MARCHA: %s") % tr(String(g["title"])).to_upper()) + (" II" if chart_id != key else "")
	how_box.offset_top = -245
	how_box.offset_bottom = -100
	_mar_show_page(0)
	_reset_pad()


func _mar_show_page(page: int) -> void:
	march_page = page
	how_lbl.text = "%d/%d  %s" % [page + 1, MAR_HELP.size(), tr(MAR_HELP[page])]
	march_next.visible = page + 1 < MAR_HELP.size()
	g["demo_start"] = Time.get_ticks_msec()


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
	var impacts: Array = g["impacts"]
	for i in range(impacts.size() - 1, -1, -1):
		impacts[i]["age"] += delta
		if float(impacts[i]["age"]) >= MAR_IMPACT_TIME:
			impacts.remove_at(i)
	for k in ["judge_t", "salute", "vista", "stomp", "roll"]:
		g[k] = maxf(float(g[k]) - delta, 0.0)
	var st_d: Dictionary = g["stumble"]
	for k in st_d.keys():
		st_d[k] = float(st_d[k]) - delta
		if float(st_d[k]) <= 0.0:
			st_d.erase(k)
	# Las pistas comparten reloj de audio; solo cambia el volumen de la melodía.
	if _mar_audio and _mar_audio.stream_count == 2 and _music.playing:
		var want := linear_to_db(clampf(float(g["health"]), 0.03, 1.0))
		var current := _mar_audio.get_sync_stream_volume(1)
		_mar_audio.set_sync_stream_volume(1, move_toward(current, want, delta * 40.0))
	if phase == 0:
		return
	var st: float = _song_time()
	if _music.playing:
		gt = st
	if phase == 1:
		_march_countermelody(st)
		time_bar.value = clampf(1.0 - st / float(g["dur"]), 0.0, 1.0)
		for n in g["notes"]:
			if int(n["res"]) < 0 and st > float(n["t"]) + (WIN_TAP if n.gesture == Vector2.ZERO else WIN_GOOD):
				n["res"] = 0
				_mar_miss(int(n["lane"]))
		if not _music.playing and bool(g["started"]):
			_finish()
		elif _music.playing and st >= float(g["dur"]) - 0.3:
			g["song_end"] = st
			_finish()


func _mar_impact(lane: int, result: int) -> void:
	g["impacts"].append({"lane": lane, "result": result, "age": 0.0})


func _mar_miss(lane: int) -> void:
	_mar_impact(lane, 0)
	g["miss"] = int(g["miss"]) + 1
	g["combo"] = 0
	g["health"] = maxf(float(g["health"]) - 0.45, 0.0)
	_mar_judge("FALLO", Hud.C_LOSS)
	g["stumble"][rng.randi() % 12] = 0.5
	_snd_play("entreno_pifia", -8.0, rng.randf_range(0.95, 1.05), 0.3)
	_update_score()


func _mar_note_y(dt: float, line_y: float, track_height: float, pad_radius: float) -> float:
	return line_y + minf(-dt / NOTE_FALL * track_height, pad_radius * 0.32)


func _mar_target_at(pos: Vector2, now: float) -> Dictionary:
	var line_y := _mar_line()
	var height := line_y - 214.0 - _safe_top()
	var radius := minf(79.0, field.size.x * 0.108)
	var nearest := {}
	var distance := radius * 0.85
	for note in g.notes:
		if note.res >= 0:
			continue
		var dt := float(note.t) - now
		if note.gesture != Vector2.ZERO:
			# En la botonera, espera la dirección si hay una flecha a tiempo.
			if pos.y >= line_y - MAR_PAD_TOP and absf(dt) <= WIN_GOOD:
				return {}
			continue
		if note.kind == "par":
			continue
		if dt > NOTE_FALL or dt < -WIN_TAP:
			continue
		var center := Vector2(_mar_lane_x(note.lane), _mar_note_y(dt, line_y, height, radius))
		var d := pos.distance_to(center)
		if d < distance:
			distance = d
			nearest = note
	return nearest


func _mar_pointer(index: int, kind: int, pos: Vector2) -> void:
	if kind == 1:
		var now := _song_time()
		var target := _mar_target_at(pos, now)
		if not target.is_empty():
			_touches.erase(index)
			_mar_hit(target, absf(float(target.t) - now) <= WIN_PERFECT)
			return
		_touches[index] = {"start": pos, "time": _song_time(), "lane": clampi(floori(pos.x * 3 / field.size.x), 0, 2)}
		return
	if not _touches.has(index):
		return
	var touch: Dictionary = _touches[index]
	var travel := pos - Vector2(touch.start)
	var threshold := clampf(field.size.x * 0.035, 18.0, 36.0)
	var gesture := Vector2.ZERO
	if maxf(absf(travel.x), absf(travel.y)) >= threshold:
		gesture = Vector2(signf(travel.x), 0) if absf(travel.x) > absf(travel.y) else Vector2(0, signf(travel.y))
	elif kind != 2:
		return
	_touches.erase(index)
	if gesture != Vector2.ZERO or _song_time() - float(touch.time) <= 0.30:
		var across_pads: bool = gesture != Vector2.ZERO and touch.start.y >= _mar_line() - MAR_PAD_TOP
		_mar_gesture(int(touch.lane), gesture, across_pads)


func _mar_gesture(lane: int, gesture: Vector2, across_pads := false) -> void:
	var st: float = _song_time()
	var best_n: Dictionary = {}
	var best_d: float = INF
	var priority := -1
	for n in g.notes:
		if n.res >= 0:
			continue
		var d := absf(st - float(n.t))
		if d > (WIN_TAP if gesture == Vector2.ZERO and n.gesture == Vector2.ZERO else WIN_GOOD):
			continue
		# En la botonera manda la dirección de la flecha y luego la proximidad al pulso.
		# Los toques conservan su carril, incluso en parejas y redobles.
		var rank := 0
		if across_pads and n.gesture != Vector2.ZERO:
			rank = 2 if n.gesture == gesture else 1
		elif n.lane != lane:
			continue
		if rank > priority or (rank == priority and d < best_d):
			priority = rank
			best_d = d
			best_n = n
	if best_n.is_empty():
		# toque sin nada que tocar: traspiés (no cuenta como fallo, pero desafina un poco)
		_mar_impact(lane, -1)
		_snd_play("entreno_pisada", -14.0, 0.8)
		g["health"] = maxf(float(g["health"]) - 0.08, 0.0)
		return
	lane = int(best_n.lane)
	if gesture != Vector2(best_n.gesture):
		best_n.res = 0
		_mar_miss(lane)
		_mar_judge("GESTO INCORRECTO", Hud.C_LOSS)
		return
	_mar_hit(best_n, best_d <= WIN_PERFECT)


func _mar_hit(best_n: Dictionary, perfect: bool) -> void:
	var lane := int(best_n.lane)
	var kind: String = best_n["kind"]
	g["combo"] = int(g["combo"]) + 1
	_mar_impact(lane, 2 if perfect else 1)
	_snd_play("entreno_redoble" if kind == "redoble" else "entreno_pisada",
		-6.0 if perfect else -10.0, rng.randf_range(0.97, 1.03))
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
	var drift := sin(maxf(st, 0) * 0.32) * 8.0
	field.draw_texture_rect(preload("res://assets/entreno/desfile.webp"), Rect2(-10, -12 + drift, W + 20, H + 24), false)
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
		var uniform := "elite_blackwatch_run" if col == 1 else "elite_bersaglieri_run"
		_draw_sprite("res://assets/toon/" + uniform, 0, f, Vector2(x, y + 8 - bob), 128.0 + row * 5.0, Color(1, 0.75, 0.75) if stum > 0.0 else Color.WHITE, rot)
		if salute > 0.0:
			# brazo derecho a la visera del casco
			var k2: float = minf(salute * 4.0, 1.0)
			var sh := Vector2(x + 26.0, y - 70.0 - bob)
			var hand := sh.lerp(Vector2(x + 14.0, y - 118.0 - bob), k2)
			field.draw_line(sh, hand, Color("#1B2A4A"), 17.0, true)
			field.draw_line(sh, hand, Color("#45A93C"), 11.0, true)
			field.draw_circle(hand, 9.0, Color("#45A93C"))
	var sx: float = W * 0.5
	var sy: float = H * 0.33 - 120.0
	_draw_sprite("res://assets/toon/sargento_run", 0, int(beat_ph * 6.0) if march_on else 0, Vector2(sx, sy), 150.0, Color.WHITE, 0.3 * minf(vista * 3.0, 1.0) if vista > 0.0 else 0.0)
	# tambor del pelotón a la izquierda del sargento: baquetas que golpean a cada tiempo
	var dx: float = W * 0.32
	var dy: float = sy + 10.0
	_draw_sprite("res://assets/toon/soldado_run", 0, int(beat_ph * 6.0) if march_on else 0, Vector2(dx, dy), 140.0)
	_mar_drum(Vector2(dx, dy - 76.0), st / beat if march_on else -1.0, float(g["roll"]) > 0.0)
	if phase == 0 and begin_btn.visible:
		_mar_demo()
	else:
		_mar_tracks(st, g.notes)


func _mar_demo() -> void:
	var elapsed := fmod((Time.get_ticks_msec() - int(g.demo_start)) * 0.001, 2.8)
	var kind: String = ["paso", "redoble", "par", "paso"][march_page]
	var lanes: Array = [[0], [1, 1, 1], [0, 2], [2]][march_page]
	var notes := []
	for i in lanes.size():
		var at := NOTE_FALL + (float(g.beat) * 0.25 * i if march_page == 1 else 0.0)
		notes.append({"t": at, "lane": lanes[i], "kind": kind, "res": -1,
			"gesture": Vector2.UP if march_page == 3 else Vector2.ZERO})
	_mar_tracks(elapsed, notes)


func _mar_drum(p: Vector2, beat_position: float, rolling: bool) -> void:
	var rim := Color("#d1a26d")
	var head := Color("#ffe4b9")
	# Casco lacado, dos aros de latón y parche visible en perspectiva.
	_shadow(p + Vector2(0, 27), 38.0, 11.0, 0.70)
	_xf_local(p + Vector2(0, 27), 0.0, Vector2(1.0, 0.30))
	field.draw_circle(Vector2.ZERO, 37.0, Color("#271b2a"), true, -1.0, true)
	field.draw_circle(Vector2(0, -6.0), 33.0, rim, true, -1.0, true)
	_xf_reset()
	_mar_gradient(Rect2(p - Vector2(35.0, 1.0), Vector2(70.0, 27.0)), Color("#cd5556"), Color("#722331"))
	for i in 5:
		var x := p.x - 29.0 + i * 14.5
		field.draw_line(Vector2(x - 3.0, p.y), Vector2(x + 2.0, p.y + 24.0), Color("#482631"), 5.0, true)
		field.draw_line(Vector2(x - 4.0, p.y), Vector2(x + 1.0, p.y + 24.0), rim, 2.0, true)
	_xf_local(p, 0.0, Vector2(1.0, 0.36))
	field.draw_circle(Vector2.ZERO, 37.0, Color("#4b3341"), true, -1.0, true)
	field.draw_circle(Vector2(0, -2.0), 34.0, rim, true, -1.0, true)
	field.draw_circle(Vector2(0, -4.0), 30.0, head, true, -1.0, true)
	field.draw_arc(Vector2(0, -4.0), 27.0, 0.26, 2.73, 24, Color("#b98562"), 1.5, true)
	_xf_reset()
	for side in [-1.0, 1.0]:
		var strike := 0.7
		if beat_position >= 0.0:
			var cadence := beat_position * (4.0 if rolling else 1.0)
			strike = absf(sin((cadence + (0.50 if side > 0 else 0.0)) * PI))
		var tip := p + Vector2(side * 13.0, -4.0 - strike * 28.0)
		var grip := p + Vector2(side * 45.0, -21.0 - strike * 15.0)
		field.draw_line(grip, tip, Color("#422a29"), 8.0, true)
		field.draw_line(grip, tip, Color("#dbad73"), 4.0, true)
		field.draw_circle(tip, 4.0, head, true, -1.0, true)


func _mar_tracks(st: float, notes: Array) -> void:
	var line_y := _mar_line()
	var top_y := 214.0 + _safe_top()
	var lanes_height := line_y - top_y
	var hit_row := Rect2(0, line_y - MAR_PAD_TOP, field.size.x, field.size.y - line_y + MAR_PAD_TOP)
	_mar_gradient(hit_row, Color("#111e32c0"), Color("#0a1424f5"))

	var pad_radius := minf(79.0, field.size.x * 0.108)
	var proximity := [0.0, 0.0, 0.0]
	var visible_notes: Array[Dictionary] = []
	for n in notes:
		var dt := float(n["t"]) - st
		if dt > NOTE_FALL or dt < -0.3 or int(n["res"]) > 0:
			continue
		var lane := int(n["lane"])
		if n["res"] < 0:
			proximity[lane] = maxf(proximity[lane], 1.0 - absf(dt) / 0.46)
		visible_notes.append({"note": n, "dt": dt, "p": Vector2(_mar_lane_x(lane), _mar_note_y(dt, line_y, lanes_height, pad_radius))})

	for lane in 3:
		var col: Color = MAR_LANE_COLORS[lane]
		var x := _mar_lane_x(lane)
		var track := Rect2(x - pad_radius, top_y, pad_radius * 2.0, lanes_height)
		_mar_gradient(track, Color(col, 0.025), Color(col, 0.18))
		for side in [-1, 1]:
			var rail := x + float(side) * pad_radius
			_mar_gradient(Rect2(rail - 1.5, top_y, 3.0, lanes_height), Color(col, 0.04), Color(col, 0.54))
		# Marcas de compás. Sus centros llegan a la diana con el pulso de la música.
		for i in 5:
			var beat: float = g["beat"]
			var t_next := ceilf(st / beat + float(i)) * beat - st
			if t_next < 0.0 or t_next > NOTE_FALL:
				continue
			var y := line_y - t_next / NOTE_FALL * lanes_height
			field.draw_line(Vector2(x - 16.0, y), Vector2(x + 16.0, y), Color(col, 0.28 * (1.0 - t_next / NOTE_FALL)), 3.0, true)
		_mar_pad(Vector2(x, line_y), pad_radius, lane, proximity[lane])

	# Los enlaces se dibujan debajo de todas las fichas para que se lean las parejas simultáneas.
	var prev: Dictionary = {}
	for v in visible_notes:
		var n: Dictionary = v["note"]
		var p: Vector2 = v["p"]
		var kind: String = n["kind"]
		if n["res"] < 0:
			if not prev.is_empty():
				var other: Dictionary = prev["note"]
				var op: Vector2 = prev["p"]
				if kind == "par" and other["kind"] == kind and is_equal_approx(float(other["t"]), float(n["t"])):
					_mar_link(op, p, MAR_GOLD)

			prev = v
	for i in range(visible_notes.size() - 1, -1, -1):
		var v: Dictionary = visible_notes[i]
		var n: Dictionary = v["note"]
		var lane: int = n["lane"]
		var kind: String = n["kind"]
		var col: Color = MAR_GOLD if kind == "par" else MAR_LANE_COLORS[lane]
		var nearness := clampf(1.0 - float(v["dt"]) / NOTE_FALL, 0.0, 1.0)
		var radius := pad_radius * 0.68
		_mar_note(v["p"], radius, col, kind, n.gesture, 0.22 if n["res"] == 0 else minf(nearness * 5.0 + 0.28, 1.0))

	_mar_impacts(line_y, pad_radius)
	if float(g["judge_t"]) > 0.0:
		var jt: String = g["judge"]
		var jc: Color = g.get("judge_col", Color.WHITE)
		var age := 1.0 - float(g["judge_t"]) / 0.5
		var anchor := Vector2(field.size.x * 0.5, line_y - pad_radius - 55.0 - age * 26.0)
		_mar_label(jt, anchor, 48, Color(jc, minf(1.0, (1.0 - age) * 3.5)))
	# La altura del medidor refleja el volumen de la melodía.
	var hb := Rect2(field.size.x - 26.0, top_y + 42.0, 10.0, 190.0)
	var hv: float = clampf(float(g["health"]), 0.0, 1.0)
	field.draw_rect(hb.grow(4.0), Color("#0a1424ef"))
	field.draw_rect(Rect2(hb.position.x, hb.end.y - hb.size.y * hv, hb.size.x, hb.size.y * hv), MAR_LANE_COLORS[1].lerp(MAR_GOLD, 1.0 - hv))
	_mar_music_glyph(Vector2(hb.get_center().x, hb.position.y - 22.0), 13.0, MAR_GOLD)


func _mar_gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	field.draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _mar_pad(p: Vector2, r: float, lane: int, near: float) -> void:
	var col: Color = MAR_LANE_COLORS[lane]
	field.draw_circle(p + Vector2(0, 7), r + 12.0, Color("#091121d4"), true, -1.0, true)
	field.draw_circle(p, r + 8.0, Color(col, 0.10 + near * 0.14), true, -1.0, true)
	field.draw_circle(p, r, Color("#14253b"), true, -1.0, true)
	field.draw_circle(p, r * 0.75, Color("#0e1a2e").lerp(col, near * 0.16), true, -1.0, true)
	field.draw_arc(p, r, 0.0, TAU, 48, Color(col, 0.56 + near * 0.44), 4.0 + near * 4.0, true)
	field.draw_arc(p, r * 0.75, 0.0, TAU, 36, Color(col, 0.22 + near * 0.32), 2.5, true)
	for quarter in 4:
		var start := quarter * PI * 0.5 + 0.15
		field.draw_arc(p, r + 9.0, start, start + 0.42, 8, Color(col, 0.5 + near * 0.5), 4.0, true)
	var label: String = tr(["IZQ", "CENTRO", "DER"][lane])
	_mar_label(label, p + Vector2(0, r + 49.0), 31, col)


func _mar_label(label: String, p: Vector2, point_size: int, col: Color) -> void:
	label = tr(label)
	var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x
	point_size = mini(point_size, int(point_size * (field.size.x - 28.0) / maxf(width, 1.0)))
	width = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x
	var pos := p - Vector2(width * 0.5, 0.0)
	field.draw_string_outline(_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, 9, Color(Hud.NAVY, col.a))
	field.draw_string(_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, col)


func _mar_link(from: Vector2, to: Vector2, col: Color) -> void:
	field.draw_line(from, to, Color("#10192fef"), 15.0, true)
	field.draw_line(from, to, col, 7.0, true)
	field.draw_circle(from.lerp(to, 0.5), 8.0, col.lightened(0.60), true, -1.0, true)


func _mar_note(p: Vector2, r: float, col: Color, kind: String, gesture: Vector2, alpha: float) -> void:
	var edge := PackedVector2Array([Vector2(-1, -0.48), Vector2(-0.49, -1), Vector2(0.49, -1),
		Vector2(1, -0.48), Vector2(1, 0.48), Vector2(0.49, 1), Vector2(-0.49, 1), Vector2(-1, 0.48)])
	_xf_local(p, 0.0, Vector2.ONE * r)
	var shadow := PackedVector2Array()
	for v in edge:
		shadow.append(v + Vector2(0, 0.14))
	field.draw_colored_polygon(shadow, Color(0.02, 0.04, 0.09, alpha * 0.85))
	var colors := PackedColorArray()
	for v in edge:
		colors.append(Color(col.lightened(0.45).lerp(col.darkened(0.46), (v.y + 1.0) * 0.50), alpha))
	field.draw_polygon(edge, colors)
	field.draw_circle(Vector2.ZERO, 0.80, Color("#142136", alpha), true, -1.0, true)
	field.draw_arc(Vector2.ZERO, 0.80, 0.0, TAU, 32, Color(col, alpha * 0.60), 0.035, true)
	_xf_reset()
	var ink := Color(col.lightened(0.78), alpha)
	if gesture == Vector2.ZERO:
		field.draw_arc(p, r * 0.41, 0, TAU, 32, ink, r * 0.10, true)
		field.draw_circle(p, r * 0.14, ink, true, -1, true)
	else:
		_xf_local(p, gesture.angle(), Vector2.ONE * r)
		field.draw_colored_polygon(PackedVector2Array([Vector2(-0.57, -0.13), Vector2(0.05, -0.13),
			Vector2(0.05, -0.44), Vector2(0.61, 0), Vector2(0.05, 0.44), Vector2(0.05, 0.13), Vector2(-0.57, 0.13)]), ink)
		_xf_reset()
	if kind == "saludo" or kind == "vista":
		_mar_label(tr("SALUDO" if kind == "saludo" else "VISTA"), p + Vector2(0, -r - 12.0), 26, Color(col.lightened(0.38), alpha))


func _mar_music_glyph(p: Vector2, r: float, col: Color) -> void:
	_xf_local(p, 0.0, Vector2.ONE * r)
	field.draw_circle(Vector2(-0.32, 0.51), 0.31, col, true, -1.0, true)
	field.draw_polyline(PackedVector2Array([Vector2(-0.07, 0.54), Vector2(-0.07, -0.78), Vector2(0.67, -0.43)]), col, 0.18, true)
	_xf_reset()


func _mar_impacts(line_y: float, r: float) -> void:
	for fx in g["impacts"]:
		var t: float = fx["age"] / MAR_IMPACT_TIME
		var p := Vector2(_mar_lane_x(fx["lane"]), line_y)
		var result: int = fx["result"]
		var col: Color = [Color("#abb9cd"), Hud.C_LOSS, MAR_LANE_COLORS[fx["lane"]], MAR_GOLD][result + 1]
		var shine := 1.0 - t
		var eased := 1.0 - pow(shine, 3.0)
		var outer := r * (0.77 + eased * (0.84 if result > 0 else 0.43))
		field.draw_circle(p, r * (0.92 + eased * 0.12), Color(col, shine * shine * (0.40 if result > 0 else 0.18)), true, -1.0, true)
		field.draw_arc(p, outer, 0.0, TAU, 48, Color(col, shine * 0.85), 2.0 + shine * 7.0, true)
		if result > 0:
			for i in (12 if result == 2 else 6):
				var angle := TAU * float(i) / (12.0 if result == 2 else 6.0) + 0.21
				var ray := Vector2.from_angle(angle)
				var spot := p + ray * (r + eased * (42.0 + 15.0 * float(i % 3)))
				field.draw_line(spot - ray * 7.0 * shine, spot + ray * 12.0 * shine, Color(col.lightened(0.36), shine), 2.5 + shine * 3.0, true)
		elif result == 0:
			var v := Vector2.ONE * (r * 0.25)
			field.draw_line(p - v, p + v, Color(col, shine), 5.0, true)
			field.draw_line(p + Vector2(-v.x, v.y), p + Vector2(v.x, -v.y), Color(col, shine), 5.0, true)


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
