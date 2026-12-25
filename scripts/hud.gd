class_name Hud
extends CanvasLayer
## Interfaz: barra superior (pausa, progreso del nivel, botones), menú, pausa,
## resultado con estrellas, contador del pelotón y textos flotantes.
##
## Sistema visual (no inventar valores sueltos):
## · Una sola fuente: Lilita One (ajuste del proyecto gui/theme/custom_font).
## · Paleta C_*: verde = acción principal y ganancia, azul = pelotón y acción
##   secundaria, rojo = peligro y pérdida, amarillo = botones (monedas) y avisos,
##   naranja = mejoras, lima = peluches y jefe.
## · Tamaños de letra F_* y márgenes S_* en una escala fija.

signal play_pressed
signal next_pressed
signal retry_pressed
signal menu_pressed
signal difficulty_changed(idx: int)
signal scene_changed(step: int)   # ronda 13: ◀ / ▶ del selector de escenario del menú
signal pause_pressed
signal resume_pressed
signal settings_changed(sound: bool, vibration: bool)
signal gfx_changed(high: bool, fps: bool)
signal mission_chosen(level: int)   # ronda 15: selector de misiones
signal tip_play(level: int)         # recomendación tras varios fracasos: jugar una anterior
signal tip_shop
signal volumes_changed(music: float, fx: float)   # ronda 15: opciones (0..1)
signal shop_opened
signal shop_buy(key: String)
signal special_pressed(key: String)
signal lang_pressed   # 6 dic: botón IDIOMA de OPCIONES (abre el selector de banderas)
signal maneuver_pressed(kind: String)   # 5 dic: esquivas, separar («abrir») o juntar el pelotón
signal training_pressed                  # 6 dic: minijuegos de entrenamiento del cuartel
signal shop_ad(tag: String)              # 6 dic: botón de anuncio con premio en el cuartel
signal retry_armed_pressed
signal rescue_pressed
signal rescue_declined
signal result_ad_pressed                 # 6 dic: anuncio con premio en la pantalla de resultado

const NAVY := Color("#1B2A4A")
const C_YELLOW := Color("#FFE23B")
const C_GREEN := Color("#3FBF3F")
const C_GAIN := Color("#7DFF8A")
const C_BLUE := Color("#2FA8FF")
const C_CYAN := Color("#7DF9FF")
const C_RED := Color("#E8344E")
const C_LOSS := Color("#FF6B6B")
const C_ORANGE := Color("#FF9A1F")
const C_PINK := Color("#FF9AC1")
const C_LIME := Color("#B6FF3B")
const C_OFF := Color("#6B7A99")
const C_CARD := Color("#24345C")

const F_HERO := 120
const F_TITLE := 96
const F_H1 := 64
const F_H2 := 44
const F_BODY := 34
const F_SMALL := 26

const S1 := 8
const S2 := 16
const S3 := 24
const S4 := 40
const TOP_H := 88

const DIFF_NAMES := ["Siesta", "Recreo", "Pesadilla", "Inferno"]
const DIFF_DESC := ["Fácil", "Normal", "Difícil", "Extremo"]

var sfx: Node   # lo pone main: sonidos de la interfaz

var root: Control
var top: HBoxContainer
var pause_btn: Button
var prog_box: VBoxContainer
var prog_label: Label
var prog_bar: ProgressBar
var prog_boss: Label
var top_coins: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_hp: Label
var boss_name: Label
var shout: Label
var hint: Label
var weapons: Label
var count_box: PanelContainer
var count_lbl: Label
var menu: Control
var menu_box: VBoxContainer
var menu_mission: Button
var menu_mission_stars: Array = []
var menu_scene: Label
var diff_buttons: Array = []
var lang_btn: Button
var pause_layer: Control
var sound_btn: Button
var vib_btn: Button
var result: Control
var result_box: VBoxContainer
var result_title: Label
var result_stars: Array = []
var result_rows: VBoxContainer
var result_next: Button
var result_menu: Button
# graduación del jugador (ronda 14)
var rank_card: Control
var rank_button: Button
var rank_badge: Grados.Divisa
var rank_caption: Label
var rank_divisa: Grados.Divisa
var rank_name_lbl: Label
var rank_bar: ProgressBar
var rank_info: Label
var promo: Control
var promo_divisa: Grados.Divisa
var promo_name: Label
var promo_coins: Label
var promo_rays: Control
var promo_confetti: CPUParticles2D
var _promo_tw: Tween
# selector de misiones (ronda 15)
var missions: Control
var mis_box: VBoxContainer
var mis_grid: GridContainer
var mis_total: Label
var mis_page_lbl: Label
var mis_prev: Button
var mis_next: Button
var _mis_page: int = 0
var _mis_level: int = 1
var _mis_top: int = 1
var _mis_stars: Dictionary = {}
const MIS_COLS := 4
const MIS_PAGE := 16
const THEME_COLS := {"cuarto": Color("#2FA8FF"), "arenero": Color("#F2A93B"), "ciudad": Color("#E8344E"), "selva": Color("#3FBF3F"),
	"playa": Color("#1FB8D8"), "cojines": Color("#E0609E"), "jardin": Color("#6FAE2E"), "espacio": Color("#5B4BD8"), "hamburgueseria": Color("#FF4F7E"),
	"hospital": Color("#2FB89A"), "libreria": Color("#A0522D"), "cine": Color("#C8203A"), "despacho": Color("#3A7BD5"),
	"bano": Color("#2FB6C8"), "cocina": Color("#E8743A"), "feria": Color("#D8287A"), "encantada": Color("#7A3AC8"), "fabrica": Color("#E8A21A"),
	"castillo": Color("#8E8478"), "barco": Color("#2A3A5A"), "volcan": Color("#E2541E"), "polo": Color("#5FB8E8"),
	"hielo": Color("#5FB8F0"), "caverna": Color("#7A5AC8"), "fondo_marino": Color("#1E8EC8")}
const THEME_SHORT := {"cuarto": "Dormitorio", "bano": "Baño", "arenero": "Arenero", "ciudad": "Ciudad", "selva": "Selva",
	"playa": "Playa", "cojines": "Cojines", "jardin": "Jardín", "espacio": "Espacio", "hamburgueseria": "Burger",
	"hospital": "Hospital", "libreria": "Librería", "cine": "Cine", "despacho": "Despacho",
	"cocina": "Cocina", "feria": "Feria", "encantada": "Encantada", "fabrica": "Fábrica",
	"castillo": "Castillo", "barco": "Barco", "volcan": "Volcán", "polo": "Polo Norte",
	"hielo": "Hielo", "caverna": "Caverna", "fondo_marino": "Mar"}
# opciones (ronda 15): misión y volúmenes de música y de efectos (también en la pausa)
var options: Control
var opt_box: VBoxContainer
var opt_mission: Button
var _vol_music: float = 1.0
var _vol_fx: float = 1.0
var _vol_sliders: Array = []   # [HSlider, "music" | "fx", Label]
var _grab_tex: ImageTexture
# consejo del resultado tras varios fracasos seguidos
var result_tip: Control
var tip_text: Label
var tip_btn: Button
var _tip_level: int = 0
var _shout_tw: Tween
var _result_won: bool = false
var _sound_on: bool = true
var _vib_on: bool = true
var _gfx_high: bool = true
var _fps_on: bool = false
var gfx_btn: Button
var fps_btn: Button
var fps_lbl: Label
var _fps_t: float = 0.0
var _safe_top: float = 0.0
var _safe_bottom: float = 0.0
var _safe_side: float = 0.0
var _count_flash_col: Color = C_BLUE
var _count_flash_until: int = 0
var _count_tw: Tween
var _floats: Array = []
var _prog_boss_on: bool = false
# cuartel con la tienda dentro: pestañas que rellena main con set_shop
const SHOP_TABS := [["armeria", "ARMERÍA"], ["reclutas", "RECLUTAS"], ["sastre", "SASTRE"], ["mejoras", "MEJORAS"], ["botones", "BOTONES"]]
const C_AD := Color("#B04BE0")   # morado de los botones de anuncio con premio (6 dic)
var rescue: ColorRect
var rescue_ad: Button
var result_armed: Button
var result_ad: Button
var _toast: Label
var _toast_tw: Tween
var cuartel: Cuartel
var _result_tw: Tween
var cq_view: TextureRect
var cq_fade: TextureRect
var cq_head: HBoxContainer
var cq_level_lbl: Label
var cq_up_title: Label
var cq_up_desc: Label
var cq_up_btn: Button
var shop: Control
var shop_box: VBoxContainer
var shop_list: VBoxContainer
var shop_coins: Label
var shop_tab_btns: Array = []
var _shop_tab: int = 0
var _shop_tab_shown: int = -1
var shop_scroll: ScrollContainer
var _shop_data: Dictionary = {}
var _recolor_shader: Shader
# especiales en partida: columna de iconos a la derecha
const SPECIAL_KEYS := ["misil", "tanque", "super", "bombardero", "bolos", "fuegos", "jeep", "heli", "perro", "dron", "medico", "ingeniero"]
var spec_box: GridContainer
var _spec_rows: int = 0
var spec_buttons: Dictionary = {}
var man_box: VBoxContainer
var man_icons: Dictionary = {}
# munición de las armas nuevas (granadas): barra vertical a la derecha, debajo de los especiales
var ammo_row: HBoxContainer
var ammo_box: VBoxContainer
var ammo_bar: ProgressBar
var ammo_lbl: Label
var heavy_box: VBoxContainer
var heavy_bar: ProgressBar
var heavy_lbl: Label
var heavy_icon: TextureRect
var _heavy_kind: String = ""


func _ready() -> void:
	# la interfaz sigue viva con el juego en pausa (botones, tweens y textos)
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_boss()
	_build_count()
	_build_shout()
	_build_top()
	_build_menu()
	_build_specials()
	_build_maneuvers()
	_build_ammo()
	_build_pause()
	_build_result()
	_build_promo()
	_build_shop()
	_build_options()
	_build_missions()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)


# ------------------------------------------------------------ piezas comunes

static func lbl(text: String, size: int, color: Color = Color.WHITE, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = NAVY
	ls.shadow_size = 1
	ls.shadow_color = Color(0.06, 0.09, 0.2, 0.55)
	ls.shadow_offset = Vector2(0, max(size / 14, 2))
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func flat(c: Color, radius: int = 28, border: Color = NAVY, bw: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = S3
	s.content_margin_right = S3
	s.content_margin_top = 14
	s.content_margin_bottom = 18
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 0
	s.shadow_offset = Vector2(0, 8)
	s.anti_aliasing = true
	return s


## Botón de juguete: cara de color con canto oscuro debajo (se hunde al pulsar).
static func btn(text: String, c: Color, size: int = F_H2) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", NAVY)
	b.add_theme_constant_override("outline_size", 10)
	_style_btn(b, c)
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(func() -> void: b.self_modulate = Color(1.0, 0.87, 0.64))
	b.button_up.connect(func() -> void: b.self_modulate = Color.WHITE)
	return b


static func _style_btn(b: Button, c: Color, border: Color = NAVY, bw: int = 6) -> void:
	var n := flat(c, 28, border, bw)
	n.border_width_bottom = bw + 8
	n.shadow_size = 1
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n)
	var pr := flat(c.darkened(0.12), 28, border, bw)
	pr.border_width_top = bw + 6
	pr.border_width_bottom = bw + 2
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


var loading_cover: ColorRect
var loading_message: Label

func load_screen(action: Callable) -> void:
	if loading_cover and loading_cover.visible:
		return
	if not loading_cover:
		loading_cover = ColorRect.new()
		loading_cover.color = Color(0.04, 0.07, 0.13, 1.0)
		root.add_child(loading_cover)
		loading_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var message := lbl(tr("Cargando recursos") + "…", F_H2, C_YELLOW)
		loading_message = message
		loading_cover.add_child(message)
		message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loading_cover.move_to_front()
	loading_cover.show()
	get_viewport().disable_3d = true
	update_loading(0.0, "Cargando recursos")
	# Dejar que se presente el aviso antes de construir el escenario en el hilo principal.
	await get_tree().process_frame
	await get_tree().process_frame
	await action.call()
	update_loading(1.0, "Preparando misión")
	get_viewport().disable_3d = shop.visible
	await get_tree().process_frame
	loading_cover.hide()


func update_loading(progress: float, stage: String) -> void:
	if is_instance_valid(loading_message):
		loading_message.text = "%s… %d %%" % [tr(stage), roundi(progress * 100.0)]


func _click() -> void:
	if sfx:
		sfx.call("play", "click", -2.0, 1.0)


## Márgenes seguros (muesca, cámara, barra de gestos) en unidades del lienzo.
func _apply_safe_area() -> void:
	_safe_top = 0.0
	_safe_bottom = 0.0
	_safe_side = 0.0
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win: Vector2i = DisplayServer.window_get_size()
		var vis: Vector2 = get_viewport().get_visible_rect().size
		if win.y > 0 and safe.size.y > 0:
			var k: float = vis.y / float(win.y)
			_safe_top = clamp(float(safe.position.y) * k, 0.0, 160.0)
			_safe_bottom = clamp(float(win.y - safe.end.y) * k, 0.0, 160.0)
		if win.x > 0 and safe.size.x > 0:
			_safe_side = clampf(float(maxi(safe.position.x, win.x - safe.end.x)) * vis.x / float(win.x), 0.0, 160.0)
	top.offset_top = _safe_top + S2
	top.offset_bottom = top.offset_top + TOP_H
	hint.offset_top = -226 - _safe_bottom
	hint.offset_bottom = -166 - _safe_bottom
	weapons.offset_top = -156 - _safe_bottom
	weapons.offset_bottom = -106 - _safe_bottom
	menu_box.offset_top = _safe_top + 150
	mis_box.offset_top = _safe_top + S4
	mis_box.offset_bottom = -S4 - _safe_bottom
	opt_box.offset_top = _safe_top + S4
	opt_box.offset_bottom = -S4 - _safe_bottom
	if rank_card:
		rank_card.position = Vector2(S3, _safe_top + S2)
	menu_box.offset_bottom = -S4 * 2 - _safe_bottom
	_layout_cq()
	_layout_result.call_deferred()


# ------------------------------------------------------------ barra superior

func _build_top() -> void:
	top = HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = S3
	top.offset_right = -S3
	top.offset_top = S2
	top.offset_bottom = S2 + TOP_H
	top.add_theme_constant_override("separation", S2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	# pausa: botón cuadrado con dos barras dibujadas (sin texto)
	pause_btn = btn("", C_BLUE)
	pause_btn.custom_minimum_size = Vector2(TOP_H, TOP_H)
	pause_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for k in 2:
		var bar := ColorRect.new()
		bar.color = Color.WHITE
		bar.size = Vector2(12, 32)
		bar.position = Vector2(28 + k * 20, 20)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pause_btn.add_child(bar)
	pause_btn.pressed.connect(func() -> void:
		_click()
		pause_pressed.emit())
	top.add_child(pause_btn)
	# progreso del nivel: cuánto falta para el jefe
	prog_box = VBoxContainer.new()
	prog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_box.add_theme_constant_override("separation", 2)
	prog_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(prog_box)
	prog_label = lbl("MISIÓN 1 · Recreo", F_SMALL)
	prog_box.add_child(prog_label)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", S1)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_box.add_child(ph)
	prog_bar = ProgressBar.new()
	prog_bar.custom_minimum_size = Vector2(0, 26)
	prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog_bar.show_percentage = false
	prog_bar.add_theme_stylebox_override("background", flat(Color("#33405F"), 13, NAVY, 4))
	var fill := flat(C_YELLOW, 13, NAVY, 4)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	prog_bar.add_theme_stylebox_override("fill", fill)
	prog_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(prog_bar)
	prog_boss = lbl("JEFE", F_SMALL, C_LOSS, 8)
	ph.add_child(prog_boss)
	# botones (las monedas del juego)
	var coin_box := HBoxContainer.new()
	coin_box.add_theme_constant_override("separation", S1)
	coin_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(coin_box)
	coin_box.add_child(_coin_icon(44))
	top_coins = lbl("0", F_H2, C_YELLOW)
	top_coins.custom_minimum_size = Vector2(70, 0)
	top_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	coin_box.add_child(top_coins)


## Botón de abrigo dibujado: disco amarillo con cuatro agujeros.
func _coin_icon(s: int) -> Control:
	var coin := Panel.new()
	coin.custom_minimum_size = Vector2(s, s)
	coin.add_theme_stylebox_override("panel", flat(C_YELLOW, s / 2, NAVY, 5))
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hs: int = max(s / 7, 4)
	for k in 4:
		var hole := Panel.new()
		hole.size = Vector2(hs, hs)
		hole.position = Vector2(s * 0.5 - hs - 1 + (k % 2) * (hs + 2), s * 0.5 - hs - 1 + (k / 2) * (hs + 2))
		hole.add_theme_stylebox_override("panel", flat(Color("#C9A100"), hs / 2, NAVY, 0))
		hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.add_child(hole)
	return coin


func set_top(level: int, diff: int, coins: int) -> void:
	prog_label.text = tr("MISIÓN %d · %s") % [level, tr(DIFF_NAMES[diff])]
	prog_boss.text = tr("JEFE")
	top_coins.text = str(coins)


## Progreso hasta el jefe (0..1); en la pelea con el jefe la barra se pone roja.
func set_progress(frac: float, boss_fight: bool) -> void:
	prog_bar.value = clamp(frac, 0.0, 1.0) * 100.0
	if boss_fight != _prog_boss_on:
		_prog_boss_on = boss_fight
		var f: StyleBoxFlat = prog_bar.get_theme_stylebox("fill")
		f.bg_color = C_RED if boss_fight else C_YELLOW
	prog_boss.modulate.a = (0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)) if boss_fight else 1.0


# ------------------------------------------------------------ jefe y pelotón

func _build_boss() -> void:
	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_box.offset_top = 130
	boss_box.offset_left = 60
	boss_box.offset_right = -60
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = lbl("LA OSA MADRE", 30, C_LIME)
	boss_box.add_child(boss_name)
	boss_hp = lbl("624", 76, Color.WHITE, 18)
	boss_box.add_child(boss_hp)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(0, 30)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("background", flat(Color("#3a2433"), 17, NAVY, 5))
	var fill := flat(C_RED, 17, NAVY, 0)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	boss_bar.add_theme_stylebox_override("fill", fill)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(boss_bar)


func _build_count() -> void:
	count_box = PanelContainer.new()
	var st := flat(C_BLUE, 26, Color.WHITE, 5)
	st.content_margin_top = 2
	st.content_margin_bottom = 4
	st.content_margin_left = 18
	st.content_margin_right = 18
	count_box.add_theme_stylebox_override("panel", st)
	count_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_lbl = lbl("10", 54, Color.WHITE, 12)
	count_box.add_child(count_lbl)
	root.add_child(count_box)


## 5 dic: Pablo pidió la chapa abajo del todo (delante del pelotón tapaba al perro y a lo que se
## acercaba). Sigue al pelotón de lado y se queda pegada al borde de abajo. Devuelve dónde ha
## quedado (centro de su borde inferior) para que los +N / -N salgan a su lado.
func set_count(text: String, screen_pos: Vector2, alive: bool) -> Vector2:
	count_lbl.text = text
	count_box.reset_size()
	count_box.pivot_offset = Vector2(count_box.size.x * 0.5, count_box.size.y)
	var vis: Vector2 = get_viewport().get_visible_rect().size
	var half: float = count_box.size.x * 0.5
	var at := Vector2(clamp(screen_pos.x, S3 + half, vis.x - S3 - half), vis.y - _safe_bottom - S2)
	count_box.position = at - Vector2(half, count_box.size.y)
	var st: StyleBoxFlat = count_box.get_theme_stylebox("panel")
	var base: Color = C_BLUE if alive else C_RED
	var left: float = float(_count_flash_until - Time.get_ticks_msec()) / 350.0
	st.bg_color = base.lerp(_count_flash_col, clamp(left, 0.0, 1.0))
	return at


## El marcador del pelotón reacciona a cada cambio: salta y se tiñe de verde o rojo.
func count_bump(gain: bool) -> void:
	_count_flash_col = Color("#22C55E") if gain else C_RED
	_count_flash_until = Time.get_ticks_msec() + 350
	if _count_tw and _count_tw.is_running():
		return
	count_box.scale = Vector2.ONE * (1.3 if gain else 1.15)
	_count_tw = create_tween()
	_count_tw.tween_property(count_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Texto que sale de un punto de la pantalla, sube y se desvanece (+12, ×2, -5...).
func float_text(text: String, pos: Vector2, color: Color, size: int = F_H2, rise: float = 110.0) -> void:
	while _floats.size() >= 10:
		var old: Variant = _floats.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()
	var l := lbl(text, size, color, max(size / 6, 8))
	root.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size * 0.5
	l.position = pos - l.size * 0.5
	l.scale = Vector2.ONE * 0.4
	_floats.append(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.08)
	tw.parallel().tween_property(l, "position:y", l.position.y - rise, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		_floats.erase(l)
		l.queue_free())


func _build_shout() -> void:
	shout = lbl("", 72, C_YELLOW, 16)
	shout.set_anchors_preset(Control.PRESET_CENTER)
	shout.offset_left = -360
	shout.offset_right = 360
	shout.offset_top = -380
	shout.offset_bottom = -260
	shout.pivot_offset = Vector2(360, 60)
	shout.modulate.a = 0.0
	shout.z_index = 5   # por encima de los botones de los especiales (5 dic: ya pueden ser dos columnas)
	shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shout)
	hint = lbl("Desliza para mover el pelotón", F_BODY)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -226   # encima de las armas, que van encima de la chapa del pelotón
	hint.offset_bottom = -166
	hint.visible = false
	root.add_child(hint)
	weapons = lbl("", 32, C_YELLOW, 9)
	weapons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	weapons.offset_top = -156
	weapons.offset_bottom = -106
	root.add_child(weapons)


# ------------------------------------------------------------ menú

func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.12, 0.25, 0.25)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(shade)
	menu_box = VBoxContainer.new()
	var v := menu_box
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 50
	v.offset_right = -50
	v.offset_top = 150
	v.offset_bottom = -80
	v.add_theme_constant_override("separation", 22)
	menu.add_child(v)
	# logo del título (6 dic): «TOY SOLDIER» de juguete con relieve y la Z de tela cosida del icono
	# (assets/ui/logo_toysoldierz.png, generado con tools/gen_logo.py)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo_toysoldierz.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 300)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	v.add_child(lbl("La Plaga de Peluche", F_H2, C_PINK))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	# graduación (ronda 14): arriba a la izquierda, en el hueco libre junto a los botones (dentro
	# de la columna empujaba «¡A la carga!» fuera de las pantallas 16:9)
	rank_card = _build_rank_card()
	menu.add_child(rank_card)
	# selector de misiones (ronda 15): la misión elegida con sus mejores estrellas; al pulsar se
	# abre la lista para repetir cualquiera de las ya superadas
	var mh := HBoxContainer.new()
	mh.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(mh)
	menu_mission = btn("MISIÓN 1", C_CARD, F_H2)
	_style_btn(menu_mission, C_CARD, Color.WHITE, 6)
	menu_mission.add_theme_color_override("font_color", C_YELLOW)
	menu_mission.add_theme_color_override("font_hover_color", C_YELLOW)
	menu_mission.add_theme_color_override("font_pressed_color", C_YELLOW)
	menu_mission.add_theme_color_override("font_hover_pressed_color", C_YELLOW)
	menu_mission.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu_mission.custom_minimum_size = Vector2(470, 0)
	menu_mission.pressed.connect(func() -> void:
		_click()
		show_missions())
	mh.add_child(menu_mission)
	var ms := HBoxContainer.new()
	ms.add_theme_constant_override("separation", 4)
	ms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ms.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	ms.offset_left = -170
	ms.offset_right = -S3
	ms.offset_top = 0
	ms.offset_bottom = -8
	ms.alignment = BoxContainer.ALIGNMENT_END
	menu_mission.add_child(ms)
	for i in 3:
		var st := Star.new()
		st.custom_minimum_size = Vector2(44, 44)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ms.add_child(st)
		menu_mission_stars.append(st)
	# ronda 15 (Pablo): el escenario ya no se elige, lo pone la misión; aquí solo se dice cuál es
	menu_scene = lbl("", 30, Color.WHITE, 8)
	v.add_child(menu_scene)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 12)
	v.add_child(dh)
	for i in DIFF_NAMES.size():
		var b := btn(Idioma.t(DIFF_NAMES[i]) + "\n" + Idioma.t(DIFF_DESC[i]), C_BLUE, 25)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_diff.bind(i))
		dh.add_child(b)
		diff_buttons.append(b)
	var oh := HBoxContainer.new()
	oh.add_theme_constant_override("separation", 12)
	v.add_child(oh)
	# 5 dic: las dos mejoras naranjas y la tienda pasan al cuartel
	var shop_open := btn("CUARTEL", C_ORANGE, F_H2)
	shop_open.custom_minimum_size = Vector2(0, 100)
	shop_open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_open.size_flags_stretch_ratio = 1.4
	shop_open.pressed.connect(func() -> void:
		_click()
		shop_opened.emit())
	oh.add_child(shop_open)
	var opt_open := btn("OPCIONES", C_BLUE, F_BODY + 2)
	opt_open.custom_minimum_size = Vector2(0, 100)
	opt_open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_open.pressed.connect(func() -> void:
		_click()
		show_options())
	oh.add_child(opt_open)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	v.add_child(actions)
	rank_button = _build_rank_button()
	actions.add_child(rank_button)
	var play := btn("¡A LA CARGA!", C_GREEN, 46)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.custom_minimum_size = Vector2(0, 140)
	play.pressed.connect(func() -> void: play_pressed.emit())
	actions.add_child(play)


func _build_rank_button() -> Button:
	var b := btn("", C_CARD)
	b.custom_minimum_size = Vector2(228, 124)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.offset_bottom = -8
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_badge = Grados.Divisa.new()
	rank_badge.custom_minimum_size.x = 44
	rank_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rank_badge)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(labels)
	rank_caption = lbl("Soldado raso", 23, C_YELLOW, 5)
	rank_caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	rank_caption.resized.connect(_fit_rank_caption)
	labels.add_child(rank_caption)
	labels.add_child(lbl("Expediente", 21, Color.WHITE, 5))
	return b


func _on_diff(i: int) -> void:
	set_difficulty(i)
	difficulty_changed.emit(i)


# ------------------------------------------------------------ graduación (ronda 14)

func _rank_bar(h: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.add_theme_stylebox_override("background", flat(Color("#33405F"), h / 2, NAVY, 4))
	var fill := flat(C_LIME, h / 2, NAVY, 4)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	b.add_theme_stylebox_override("fill", fill)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Tarjeta del menú: divisa, empleo y barra de méritos hasta el siguiente.
func _build_rank_card() -> Control:
	var card := PanelContainer.new()
	var cs := flat(C_CARD, 24, Color.WHITE, 4)
	cs.content_margin_left = 12
	cs.content_margin_right = 16
	cs.content_margin_top = 6
	cs.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", cs)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(S3, S2)
	card.custom_minimum_size = Vector2(500, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(h)
	rank_divisa = Grados.Divisa.new()
	rank_divisa.custom_minimum_size = Vector2(52, 84)
	rank_divisa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rank_divisa)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	rank_name_lbl = lbl("Soldado raso", 34, C_YELLOW, 8)
	rank_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(rank_name_lbl)
	rank_bar = _rank_bar(18)
	v.add_child(rank_bar)
	rank_info = lbl("", 22, Color.WHITE, 6)
	rank_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(rank_info)
	return card


func _next_text(merits: int) -> String:
	var pr: Array = Grados.progress(merits)
	var i: int = Grados.index_for(merits)
	if int(pr[1]) <= 0:
		return "¡Lo más alto del escalafón!"
	return tr("%d / %d méritos para %s") % [int(pr[0]), int(pr[1]), tr(Grados.rank_name(i + 1))]


func _fit_rank_caption() -> void:
	if rank_caption.size.x <= 0:
		return
	var font := rank_caption.get_theme_font("font")
	var pixels := 23
	for word in rank_caption.text.split(" "):
		while pixels > 14 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > rank_caption.size.x:
			pixels -= 1
	rank_caption.label_settings.font_size = pixels


func set_rank(i: int, merits: int) -> void:
	rank_divisa.rank = i
	rank_badge.rank = i
	rank_caption.text = tr(Grados.rank_name(i))
	_fit_rank_caption()
	rank_button.accessibility_name = tr("Mi historial militar") + ", " + rank_caption.text
	rank_name_lbl.text = tr(Grados.rank_name(i)).to_upper()
	var pr: Array = Grados.progress(merits)
	rank_bar.value = 1.0 if int(pr[1]) <= 0 else float(pr[0]) / float(pr[1])
	rank_info.text = _next_text(merits)


## Pantalla de ascenso: divisa nueva que entra de golpe, rayos que giran y confeti.
func _build_promo() -> void:
	promo = Control.new()
	promo.set_anchors_preset(Control.PRESET_FULL_RECT)
	promo.visible = false
	root.add_child(promo)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.07, 0.18, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	promo.add_child(shade)
	promo_rays = Rays.new()
	promo_rays.set_anchors_preset(Control.PRESET_CENTER)
	promo_rays.size = Vector2(1400, 1400)
	promo_rays.position = Vector2(-700, -760)
	promo_rays.pivot_offset = Vector2(700, 700)
	promo_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	promo.add_child(promo_rays)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 50
	v.offset_right = -50
	v.offset_top = 170
	v.offset_bottom = -90
	v.add_theme_constant_override("separation", S2)
	promo.add_child(v)
	v.add_child(lbl("¡ASCENSO!", F_HERO - 10, C_YELLOW, 22))
	promo_divisa = Grados.Divisa.new()
	promo_divisa.custom_minimum_size = Vector2(220, 340)
	promo_divisa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	promo_divisa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(promo_divisa)
	v.add_child(lbl("Ahora eres", F_BODY, Color.WHITE, 8))
	promo_name = lbl("CABO", F_H1, C_LIME, 14)
	promo_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(promo_name)
	promo_coins = lbl("+75 botones de paga", F_H2, C_YELLOW, 10)
	v.add_child(promo_coins)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	var ok := btn("¡A LA ORDEN!", C_GREEN, F_H1 - 4)
	ok.custom_minimum_size = Vector2(0, 130)
	ok.pressed.connect(func() -> void:
		_click()
		hide_promotion())
	v.add_child(ok)
	promo_confetti = CPUParticles2D.new()
	promo_confetti.emitting = false
	promo_confetti.one_shot = true
	promo_confetti.amount = 140
	promo_confetti.lifetime = 3.2
	promo_confetti.explosiveness = 0.85
	promo_confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	promo_confetti.emission_rect_extents = Vector2(360, 10)
	promo_confetti.direction = Vector2(0, 1)
	promo_confetti.spread = 30.0
	promo_confetti.initial_velocity_min = 120.0
	promo_confetti.initial_velocity_max = 420.0
	promo_confetti.gravity = Vector2(0, 420)
	promo_confetti.angular_velocity_min = -360.0
	promo_confetti.angular_velocity_max = 360.0
	promo_confetti.scale_amount_min = 8.0
	promo_confetti.scale_amount_max = 16.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	grad.colors = PackedColorArray([C_YELLOW, C_PINK, C_BLUE, C_LIME, C_ORANGE, C_RED])
	promo_confetti.color_initial_ramp = grad
	promo.add_child(promo_confetti)


## Rayos de sol que giran detrás de la divisa.
class Rays extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = size.x * 0.5
		for k in 16:
			var a: float = float(k) * TAU / 16.0
			var p := PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * r, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * r])
			draw_colored_polygon(p, Color(1.0, 0.88, 0.3, 0.13))


func show_promotion(i: int, coins: int) -> void:
	promo.visible = true
	promo.modulate.a = 0.0
	promo_divisa.rank = i
	promo_name.text = tr(Grados.rank_name(i)).to_upper()
	promo_coins.text = tr("+%d botones de paga") % coins
	promo_divisa.pivot_offset = promo_divisa.custom_minimum_size * 0.5
	promo_divisa.scale = Vector2.ONE * 0.1
	promo_name.pivot_offset = Vector2(310, 40)
	promo_name.scale = Vector2.ONE * 0.4
	promo_confetti.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5, -20)
	promo_confetti.restart()
	promo_confetti.emitting = true
	if _promo_tw:
		_promo_tw.kill()
	_promo_tw = create_tween()
	_promo_tw.tween_property(promo, "modulate:a", 1.0, 0.25)
	_promo_tw.tween_property(promo_divisa, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_promo_tw.parallel().tween_property(promo_name, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.15)
	var rt := create_tween().set_loops(0)
	rt.bind_node(promo_rays)
	promo_rays.rotation = 0.0
	rt.tween_property(promo_rays, "rotation", TAU, 14.0).from(0.0)
	if sfx:
		sfx.call("play", "win", 0.0)
		get_tree().create_timer(0.35, true, false, true).timeout.connect(func() -> void:
			if sfx:
				sfx.call("voice", "hurra", 0.0, 0.0))


func hide_promotion() -> void:
	var tw := create_tween()
	tw.tween_property(promo, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void: promo.visible = false)


func is_promotion_shown() -> bool:
	return promo.visible


func set_scene(name: String, by_level: bool) -> void:
	menu_scene.text = name


func set_difficulty(i: int) -> void:
	for k in diff_buttons.size():
		var b: Button = diff_buttons[k]
		var c: Color = C_BLUE if k != i else Color("#9C342B") if k == 3 else C_RED if k == 2 else Color("#1E90FF")
		_style_btn(b, c, Color.WHITE if k == i else NAVY, 8 if k == i else 6)
		b.modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.75)


# ------------------------------------------------------------ pausa

func _build_pause() -> void:
	pause_layer = Control.new()
	pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.visible = false
	root.add_child(pause_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.08, 0.2, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(shade)
	var card := PanelContainer.new()
	var cs := flat(C_CARD, 40, Color.WHITE, 6)
	cs.content_margin_left = S4
	cs.content_margin_right = S4
	cs.content_margin_top = S4
	cs.content_margin_bottom = S4
	card.add_theme_stylebox_override("panel", cs)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -290
	card.offset_right = 290
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_layer.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", S3)
	card.add_child(v)
	v.add_child(lbl("PAUSA", F_TITLE, C_YELLOW, 18))
	var cont := btn("CONTINUAR", C_GREEN, F_H1)
	cont.custom_minimum_size = Vector2(0, 130)
	cont.pressed.connect(func() -> void:
		_click()
		resume_pressed.emit())
	v.add_child(cont)
	var again := btn("REINICIAR", C_BLUE, F_H2)
	again.custom_minimum_size = Vector2(0, 100)
	again.pressed.connect(func() -> void:
		_click()
		retry_pressed.emit())
	v.add_child(again)
	var m := btn("MENÚ", C_ORANGE, F_H2)
	m.custom_minimum_size = Vector2(0, 100)
	m.pressed.connect(func() -> void:
		_click()
		menu_pressed.emit())
	v.add_child(m)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", S2)
	v.add_child(th)
	sound_btn = btn("", C_BLUE, 30)
	vib_btn = btn("", C_BLUE, 30)
	for b in [sound_btn, vib_btn]:
		var bb: Button = b
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.custom_minimum_size = Vector2(0, 96)
		th.add_child(bb)
	v.add_child(_vol_row("Música", "music"))
	v.add_child(_vol_row("Efectos", "fx"))
	sound_btn.pressed.connect(func() -> void:
		_sound_on = not _sound_on
		_refresh_toggles()
		settings_changed.emit(_sound_on, _vib_on)
		_click())
	vib_btn.pressed.connect(func() -> void:
		_vib_on = not _vib_on
		_refresh_toggles()
		settings_changed.emit(_sound_on, _vib_on)
		_click())

	_refresh_toggles()


## Textos montados a trozos que no se traducen solos al cambiar de idioma
func _relang() -> void:
	if lang_btn:
		# auto_translate apagado: «ENGLISH» no debe pasar por la tabla
		lang_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		lang_btn.text = tr("IDIOMA") + "\n" + Idioma.name_of(Idioma.current())
	for i in diff_buttons.size():
		(diff_buttons[i] as Button).text = tr(DIFF_NAMES[i]) + "\n" + tr(DIFF_DESC[i])
	_refresh_toggles()
	if opt_mission:
		opt_mission.text = tr("ELEGIR MISIÓN") + "\n" + tr("(ahora la %d)") % _mis_level


func _refresh_toggles() -> void:
	if gfx_btn:
		gfx_btn.text = tr("GRÁFICOS") + "\n" + tr("ALTOS" if _gfx_high else "NORMALES")
		_style_btn(gfx_btn, C_PINK if _gfx_high else C_OFF)
		fps_btn.text = tr("VER FPS") + "\n" + tr("SÍ" if _fps_on else "NO")
		_style_btn(fps_btn, C_BLUE if _fps_on else C_OFF)
	if sound_btn == null:
		return
	sound_btn.text = tr("SONIDO") + "\n" + tr("SÍ" if _sound_on else "NO")
	vib_btn.text = tr("VIBRACIÓN") + "\n" + tr("SÍ" if _vib_on else "NO")
	_style_btn(sound_btn, C_BLUE if _sound_on else C_OFF)
	_style_btn(vib_btn, C_BLUE if _vib_on else C_OFF)


func set_settings(sound: bool, vibration: bool) -> void:
	_sound_on = sound
	_vib_on = vibration
	_refresh_toggles()


func set_gfx(high: bool, fps: bool) -> void:
	_gfx_high = high
	_fps_on = fps
	if fps_lbl == null:
		fps_lbl = lbl("", 24, Color.WHITE, 6)
		fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		fps_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fps_lbl.position = Vector2(S2, 150)
		fps_lbl.z_index = 50
		add_child(fps_lbl)
	fps_lbl.visible = fps
	_refresh_toggles()


func _process(delta: float) -> void:
	_update_fps(delta)


func _update_fps(delta: float) -> void:
	if fps_lbl == null or not _fps_on:
		return
	_fps_t -= delta
	if _fps_t <= 0.0:
		_fps_t = 0.5
		fps_lbl.text = "%d FPS" % int(round(Engine.get_frames_per_second()))


func show_pause() -> void:
	pause_layer.visible = true
	pause_layer.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pause_layer, "modulate:a", 1.0, 0.15)


func hide_pause() -> void:
	pause_layer.visible = false


func is_pause_shown() -> bool:
	return pause_layer.visible


# ------------------------------------------------------------ resultado

## Estrella dibujada (sin depender de que la fuente tenga el carácter).
class Star extends Control:
	var lit: bool = false

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r1: float = min(size.x, size.y) * 0.5
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var shine := PackedVector2Array()
		# canto oscuro: 7 px en las grandes del resultado, más fino en las pequeñas del selector
		var bw: float = min(7.0, r1 * 0.16)
		for i in 10:
			var a: float = -PI / 2.0 + float(i) * PI / 5.0
			var r: float = r1 if i % 2 == 0 else r1 * 0.5
			var dir := Vector2(cos(a), sin(a))
			outer.append(c + dir * r)
			inner.append(c + dir * (r - bw) + Vector2(0, 1))
			shine.append(c + Vector2(-r1 * 0.12, -r1 * 0.14) + dir * r * 0.42)
		draw_colored_polygon(outer, Color("#1B2A4A"))
		draw_colored_polygon(inner, Color("#FFE23B") if lit else Color("#3A4566"))
		if lit:
			draw_colored_polygon(shine, Color(1, 1, 1, 0.35))


func _build_result() -> void:
	result = Control.new()
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.visible = false
	root.add_child(result)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.1, 0.22, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.add_child(shade)
	result_box = VBoxContainer.new()
	var v := result_box
	# No anclar el VBox a ambos lados: su tamaño mínimo (textos de anuncios)
	# puede ensancharlo por la derecha y desplazar toda la pantalla final.
	v.set_anchors_preset(Control.PRESET_TOP_LEFT)
	v.add_theme_constant_override("separation", S3)
	result.add_child(v)
	v.minimum_size_changed.connect(_layout_result, CONNECT_DEFERRED)
	result.resized.connect(_layout_result, CONNECT_DEFERRED)
	result_title = lbl("¡VICTORIA!", F_HERO - 10, C_YELLOW, 22)
	v.add_child(result_title)
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", S2)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sh)
	for i in 3:
		var s := Star.new()
		s.custom_minimum_size = Vector2(150, 150) if i == 1 else Vector2(120, 120)
		s.size_flags_vertical = Control.SIZE_SHRINK_END if i != 1 else Control.SIZE_SHRINK_BEGIN
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.add_child(s)
		result_stars.append(s)
	var card := PanelContainer.new()
	var cs := flat(C_CARD, 36, Color.WHITE, 6)
	cs.content_margin_left = S4
	cs.content_margin_right = S4
	cs.content_margin_top = S3
	cs.content_margin_bottom = S3
	card.add_theme_stylebox_override("panel", cs)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(card)
	result_rows = VBoxContainer.new()
	result_rows.add_theme_constant_override("separation", S2)
	result_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(result_rows)
	_build_tip(v)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	# 6 dic: anuncio con premio (doblar botones al ganar; reintentar con más soldados al perder)
	result_ad = btn("▶ DOBLAR BOTONES", C_AD, F_BODY)
	result_ad.custom_minimum_size = Vector2(0, 96)
	result_ad.visible = false
	result_ad.pressed.connect(func() -> void:
		_click()
		result_ad_pressed.emit())
	v.add_child(result_ad)
	result_armed = btn("", C_AD, F_BODY)
	result_armed.custom_minimum_size = Vector2(0, 82)
	result_armed.hide()
	result_armed.pressed.connect(func() -> void: retry_armed_pressed.emit())
	v.add_child(result_armed)
	result_next = btn("SIGUIENTE", C_GREEN, F_H1 - 4)
	result_next.custom_minimum_size = Vector2(0, 130)
	result_next.pressed.connect(_on_result_main)
	v.add_child(result_next)
	var m := btn("MENÚ", C_ORANGE, F_H2)
	m.custom_minimum_size = Vector2(0, 100)
	m.pressed.connect(func() -> void:
		if _result_won:
			next_pressed.emit()   # al cuartel
		else:
			tip_shop.emit())
	v.add_child(m)
	result_menu = m


## Conserva el aspecto original a escala 1 si cabe. Si un texto traducido, los dos
## anuncios o un móvil estrecho exigen más espacio, ajusta el bloque completo y céntralo.
func _layout_result() -> void:
	if not is_instance_valid(result_box) or not result.visible:
		return
	var vis := result.size
	var margin := 36.0 + _safe_side
	var top_y := _safe_top + 150.0
	var bottom_y := _safe_bottom + 80.0
	var available := Vector2(maxf(1.0, vis.x - 2.0 * margin), maxf(1.0, vis.y - top_y - bottom_y))
	var minimum := result_box.get_combined_minimum_size()
	var content_width := maxf(available.x, minimum.x)
	var fit := minf(1.0, minf(available.x / maxf(content_width, 1.0), available.y / maxf(minimum.y, 1.0)))
	# Godot puede ampliar size al mínimo que impongan los hijos. Medir el
	# tamaño real después de asignarlo, no centrar a partir del tamaño solicitado.
	result_box.size = Vector2(content_width, available.y / fit)
	var actual := result_box.size
	fit = minf(1.0, minf(available.x / maxf(actual.x, 1.0), available.y / maxf(actual.y, 1.0)))
	result_box.scale = Vector2.ONE * fit
	result_box.position = Vector2((vis.x - actual.x * fit) * 0.5, top_y)


func _row(name: String, value: String, color: Color = Color.WHITE) -> Label:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_rows.add_child(h)
	var a := lbl(name, F_BODY, Color("#C9D6F2"), 8)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var b := lbl(value, F_H2, color, 10)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(b)
	return b


func _on_result_main() -> void:
	# 5 dic (Pablo): al ganar, SIGUIENTE MISIÓN sin pasar por el cuartel (el nivel ya subió
	# al ganar, así que basta con volver a montar la misión)
	retry_pressed.emit()


func show_menu(level: int) -> void:
	promo.visible = false
	missions.visible = false
	options.visible = false
	menu_mission.text = tr("MISIÓN %d") % level
	menu.visible = true
	shop.visible = false
	spec_box.visible = false
	man_box.visible = false
	ammo_box.visible = false
	heavy_box.visible = false
	result.visible = false
	pause_layer.visible = false
	boss_box.visible = false
	hint.visible = false
	pause_btn.visible = false
	prog_box.modulate.a = 0.0


func show_play() -> void:
	promo.visible = false
	missions.visible = false
	options.visible = false
	menu.visible = false
	shop.visible = false
	result.visible = false
	pause_layer.visible = false
	hint.visible = true
	pause_btn.visible = true
	man_box.visible = true
	prog_box.modulate.a = 1.0
	set_progress(0.0, false)


## Pantalla final: estrellas según los soldados que llegan vivos, cifras de la
## partida y botones ganados contando hacia arriba.
## stats: kills, alive, gain, stars (0..3), progress (0..100)
## Botón de anuncio de la pantalla de resultado ("" = escondido)
func set_result_ad(text: String) -> void:
	result_ad.visible = text != ""
	result_ad.text = text
	_layout_result.call_deferred()


## Aviso corto abajo (anuncios y compras)
func toast(text: String) -> void:
	if _toast == null:
		# píldora oscura arriba, bajo la barra de botones, para que no tape los botones de abajo
		var pc := PanelContainer.new()
		var ps := flat(Color(0.09, 0.13, 0.24, 0.92), 30, C_YELLOW, 4)
		ps.content_margin_top = 10
		ps.content_margin_bottom = 12
		pc.add_theme_stylebox_override("panel", ps)
		pc.set_anchors_preset(Control.PRESET_TOP_WIDE)
		pc.offset_left = S4
		pc.offset_right = -S4
		pc.offset_top = _safe_top + 96
		pc.z_index = 20
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pc)
		_toast = lbl("", F_SMALL + 2, Color.WHITE, 8)
		_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast.custom_minimum_size = Vector2(1, 0)
		pc.add_child(_toast)
	var box: Control = _toast.get_parent()
	_toast.text = text
	box.modulate.a = 1.0
	box.visible = true
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.6)
	_toast_tw.tween_property(box, "modulate:a", 0.0, 0.5)
	_toast_tw.tween_callback(func() -> void: box.visible = false)


func show_result(won: bool, stats: Dictionary) -> void:
	_result_won = won
	hint.visible = false
	boss_box.visible = false
	pause_btn.visible = false
	man_box.visible = false
	result.visible = true
	prog_box.modulate.a = 0.0
	result_title.text = "¡VICTORIA!" if won else "¡OH, NO!"
	result_title.label_settings.font_color = C_YELLOW if won else C_RED
	# 5 dic: al ganar se pasa por el cuartel (y su ¡A LA CARGA! sigue); al perder, reintentar
	# o ir al cuartel a por refuerzos
	result_next.text = "SIGUIENTE MISIÓN" if won else "REINTENTAR"
	result_menu.text = "AL CUARTEL"
	for c in result_rows.get_children():
		result_rows.remove_child(c)
		c.queue_free()
	_row("Peluches reventados", str(int(stats.get("kills", 0))))
	if won:
		_row("Soldados vivos", str(int(stats.get("alive", 0))), C_GAIN)
	else:
		_row("Recorrido", "%d%%" % int(stats.get("progress", 0)), C_LOSS)
	var coin_lbl := _row("Botones", "+0", C_YELLOW)
	# una misión ya superada da la mitad de méritos: que se vea por qué salen menos
	var merit_lbl := _row("Méritos (repetida)" if bool(stats.get("replay", false)) else "Méritos", "+0", C_LIME)
	var m_gain: int = int(stats.get("merits", 0))
	var m_before: int = int(stats.get("m_before", 0))
	var m_after: int = int(stats.get("m_after", m_before))
	var r_before: int = int(stats.get("r_before", 0))
	var r_after: int = int(stats.get("r_after", r_before))
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", S2)
	rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_rows.add_child(rh)
	var dv := Grados.Divisa.new()
	dv.custom_minimum_size = Vector2(48, 78)
	dv.rank = r_before
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(dv)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rh.add_child(rv)
	var rn := lbl(tr(Grados.rank_name(r_before)).to_upper(), F_SMALL + 4, C_YELLOW, 8)
	rn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rv.add_child(rn)
	var rb := _rank_bar(22)
	var pr0: Array = Grados.progress(m_before)
	rb.value = 0.0 if int(pr0[1]) <= 0 else float(pr0[0]) / float(pr0[1])
	rv.add_child(rb)
	# tras varios fracasos seguidos, consejo con la misión anterior y la tienda (en el sitio de
	# las estrellas, que al perder están apagadas)
	_tip_level = int(stats.get("tip", 0)) if not won else 0
	result_tip.visible = _tip_level > 0
	(result_stars[0] as Control).get_parent().visible = not result_tip.visible
	if result_tip.visible:
		tip_text.text = tr("Esta misión se resiste. Gana botones en la misión %d y compra refuerzos en el cuartel.") % _tip_level
		tip_btn.text = tr("JUGAR") + "\n" + tr("MISIÓN %d") % _tip_level
	var stars: int = int(stats.get("stars", 0))
	for i in 3:
		var s: Star = result_stars[i]
		s.lit = false
		s.queue_redraw()
		s.pivot_offset = s.custom_minimum_size * 0.5
		s.scale = Vector2.ONE
	result.modulate.a = 0.0
	_layout_result.call_deferred()
	result_title.pivot_offset = Vector2(300, 60)
	result_title.scale = Vector2.ONE * 0.5
	if _result_tw:
		_result_tw.kill()   # si se enseña otro resultado antes de acabar, el anterior no toca filas ya borradas
	var tw := create_tween()
	_result_tw = tw
	tw.tween_property(result, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(result_title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in stars:
		var s2: Star = result_stars[i]
		var pitch: float = 1.0 + i * 0.18
		tw.tween_callback(func() -> void:
			s2.lit = true
			s2.queue_redraw()
			s2.scale = Vector2.ONE * 1.5
			if sfx:
				sfx.call("play", "pop", 0.0, pitch))
		tw.tween_property(s2, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var gain: int = int(stats.get("gain", 0))
	tw.tween_method(func(x: float) -> void: coin_lbl.text = "+%d" % int(x), 0.0, float(gain), clamp(gain * 0.01, 0.3, 0.9))
	tw.tween_callback(func() -> void:
		if sfx and gain > 0:
			sfx.call("play", "pickup", -4.0, 1.2))
	# méritos: la barra se llena; si hay ascenso, llega al final y sale la pantalla de ascenso
	tw.tween_method(func(x: float) -> void: merit_lbl.text = "+%d" % int(x), 0.0, float(m_gain), 0.5)
	var promoted: bool = r_after > r_before
	var pr1: Array = Grados.progress(m_after)
	var to_v: float = 1.0 if promoted else (1.0 if int(pr1[1]) <= 0 else float(pr1[0]) / float(pr1[1]))
	tw.tween_property(rb, "value", to_v, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# con ascenso, los botones esperan a que salga (si no, se podría pasar de largo)
	for b in [result_next, result_menu]:
		var bt: Button = b
		bt.mouse_filter = Control.MOUSE_FILTER_IGNORE if promoted else Control.MOUSE_FILTER_STOP
		bt.modulate.a = 0.55 if promoted else 1.0
	if promoted:
		var promo_c: int = int(stats.get("promo", 0))
		tw.tween_callback(func() -> void:
			for b in [result_next, result_menu]:
				var bt: Button = b
				bt.mouse_filter = Control.MOUSE_FILTER_STOP
				bt.modulate.a = 1.0
			dv.rank = r_after
			rn.text = tr(Grados.rank_name(r_after)).to_upper()
			rb.value = 0.0 if int(pr1[1]) <= 0 else float(pr1[0]) / float(pr1[1])
			show_promotion(r_after, promo_c))


func _build_tip(v: VBoxContainer) -> void:
	var card := PanelContainer.new()
	var cs := flat(Color("#3A2350"), 32, C_PINK, 5)
	cs.content_margin_left = S3
	cs.content_margin_right = S3
	cs.content_margin_top = S2
	cs.content_margin_bottom = S2
	card.add_theme_stylebox_override("panel", cs)
	card.visible = false
	v.add_child(card)
	result_tip = card
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", S2)
	card.add_child(tv)
	tip_text = lbl("", F_SMALL + 2, Color.WHITE, 8)
	tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tip_text)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", S2)
	tv.add_child(th)
	tip_btn = btn("JUGAR\nMISIÓN 1", C_BLUE, 30)
	tip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_btn.pressed.connect(func() -> void: tip_play.emit(_tip_level))
	th.add_child(tip_btn)
	var ts := btn("CUARTEL", C_ORANGE, F_BODY)
	ts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts.pressed.connect(func() -> void: tip_shop.emit())
	th.add_child(ts)


func is_result_shown() -> bool:
	return result.visible


## Vida del enemigo grande: número enorme y barra, pegados encima de su cabeza
## (si no está en pantalla, debajo de la barra superior).
func set_boss(name: String, frac: float, hp: int = -1, head: Vector2 = Vector2(-1, -1)) -> void:
	boss_box.visible = true
	boss_name.text = name
	boss_bar.value = frac * 100.0
	boss_hp.visible = hp >= 0
	boss_hp.text = str(max(hp, 0))
	var w: float = 360.0
	var min_y: float = _safe_top + S2 + TOP_H + S2
	if head.x >= 0.0:
		boss_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		boss_box.size = Vector2(w, 0)
		var sz: Vector2 = get_viewport().get_visible_rect().size
		var x: float = clamp(head.x - w * 0.5, 16.0, sz.x - w - 16.0)
		var y: float = clamp(head.y - boss_box.get_combined_minimum_size().y, min_y, sz.y * 0.6)
		boss_box.position = boss_box.position.lerp(Vector2(x, y), 0.35) if boss_box.position.y > 1.0 else Vector2(x, y)
	else:
		boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
		boss_box.offset_top = min_y
		boss_box.offset_left = 60
		boss_box.offset_right = -60


func hide_boss() -> void:
	boss_box.visible = false


func shout_text(t: String, c: Color = C_YELLOW, size: int = 72) -> void:
	shout.text = t
	shout.label_settings.font_color = c
	shout.label_settings.font_size = size
	if _shout_tw:
		_shout_tw.kill()
	shout.modulate.a = 1.0
	shout.scale = Vector2(0.4, 0.4)
	_shout_tw = create_tween()
	_shout_tw.tween_property(shout, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shout_tw.tween_interval(0.6)
	_shout_tw.tween_property(shout, "modulate:a", 0.0, 0.3)


func set_weapons(text: String) -> void:
	weapons.text = text


# ------------------------------------------------------------ cuartel (con la tienda dentro)
# 5 dic: Pablo aprobó el cuartel («Adelante con el cuartel»). Arriba se ve el fuerte en 3D
# (Cuartel, un SubViewport con su propio mundo), debajo la tarjeta de MEJORAR CUARTEL, las
# cuatro pestañas de la tienda y ¡A LA CARGA! para ir a la siguiente misión.

# La leyenda sigue siendo el texto nativo del botón para conservar sus traducciones.
# El icono ocupa el margen superior y no intercepta los toques.
enum ShopAction { MENU, TRAIN, CHARGE }
const SHOP_ACTIONS := preload("res://assets/ui/cuartel_acciones.webp")
# Tres celdas cuadradas con margen transparente. Compensar la silueta horizontal del casco.
const SHOP_ICON_SIZES := [44.0, 50.0, 60.0]


func _shop_action(label: String, color: Color, action: ShopAction, weight: float) -> Button:
	var b := btn(label, color, F_BODY - 3)
	b.custom_minimum_size = Vector2(0, 124)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = weight
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("outline_size", 8)
	for state in ["normal", "pressed"]:
		var style := b.get_theme_stylebox(state) as StyleBoxFlat
		var offset := 5 if state == "pressed" else 0
		style.content_margin_top = 60 + offset
		style.content_margin_bottom = 18 - offset
		style.content_margin_left = 10
		style.content_margin_right = 10
	b.draw.connect(_draw_shop_icon.bind(b, action))
	return b


func _shop_icon_rect(b: Button, action: ShopAction) -> Rect2:
	var side: float = SHOP_ICON_SIZES[action]
	var center := Vector2(roundf(b.size.x * 0.5), 41 if b.is_pressed() else 36)
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)


func _draw_shop_icon(b: Button, action: ShopAction) -> void:
	var cell := SHOP_ACTIONS.get_height()
	var source := Rect2(action * cell, 0, cell, cell)
	var dest := _shop_icon_rect(b, action)
	var pressed := b.is_pressed()
	# Reflejo del borde de plástico y sombra de contacto más corta al presionar.
	var y := 16.0 if pressed else 10.0
	b.draw_line(Vector2(29, y), Vector2(b.size.x - 29, y), Color(1, 1, 1, 0.24), 2.0, true)
	var shadow := dest
	shadow.position.y += 1 if pressed else 3
	b.draw_texture_rect_region(SHOP_ACTIONS, shadow, source, Color(0.06, 0.09, 0.19, 0.33))
	b.draw_texture_rect_region(SHOP_ACTIONS, dest, source)


func _build_shop() -> void:
	shop = Control.new()
	shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.visible = false
	root.add_child(shop)
	var shade := ColorRect.new()
	shade.color = Color("#16203D")
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.add_child(shade)
	# el fuerte: se dibuja solo mientras se ve el cuartel y a la resolución real de la pantalla
	cuartel = Cuartel.new()
	cuartel.lazy_build = true
	add_child(cuartel)
	cq_view = TextureRect.new()
	cq_view.texture = cuartel.get_texture()
	cq_view.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cq_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cq_view.stretch_mode = TextureRect.STRETCH_SCALE
	cq_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop.add_child(cq_view)
	# degradado bajo el título para que se lea sobre la pared del cuarto
	var fade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.09, 0.13, 0.24, 0.7))
	gr.set_color(1, Color(0.09, 0.13, 0.24, 0.0))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cq_view.add_child(fade)
	cq_fade = fade
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", S1)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = S3
	head.offset_right = -S3
	shop.add_child(head)
	cq_head = head
	var title := lbl("CUARTEL", F_H1 + 8, C_YELLOW, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_coin_icon(52))
	shop_coins = lbl("0", F_H1, C_YELLOW)
	shop_coins.custom_minimum_size = Vector2(90, 0)
	head.add_child(shop_coins)
	# 6 dic: «+» junto a los botones: lleva a la pestaña BOTONES (comprar o ver anuncio)
	var plus := btn("+", C_GREEN, 40)
	plus.custom_minimum_size = Vector2(64, 64)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.pressed.connect(func() -> void:
		_click()
		_shop_tab = SHOP_TABS.size() - 1
		_fill_shop())
	head.add_child(plus)
	# nombre del nivel, abajo a la izquierda del fuerte
	cq_level_lbl = lbl("NIVEL 1 · CAMPAMENTO", F_SMALL + 2, Color.WHITE, 8)
	var lp := PanelContainer.new()
	var ls := flat(Color(0.09, 0.13, 0.24, 0.78), 22, Color.WHITE, 4)
	ls.content_margin_left = S2
	ls.content_margin_right = S2
	ls.content_margin_top = 4
	ls.content_margin_bottom = 6
	lp.add_theme_stylebox_override("panel", ls)
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lp.add_child(cq_level_lbl)
	lp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lp.offset_left = S3
	lp.offset_bottom = -S2
	lp.offset_top = -S2
	cq_view.add_child(lp)
	shop_box = VBoxContainer.new()
	var v := shop_box
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = S3
	v.offset_right = -S3
	v.offset_top = 420
	v.offset_bottom = -S4
	v.add_theme_constant_override("separation", S2)
	shop.add_child(v)
	# tarjeta de mejorar el cuartel
	var card := PanelContainer.new()
	var cs := flat(Color("#4A2E12"), 30, C_ORANGE, 5)
	cs.content_margin_left = S2 + 4
	cs.content_margin_right = S2
	cs.content_margin_top = S1 + 4
	cs.content_margin_bottom = S1 + 4
	card.add_theme_stylebox_override("panel", cs)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(card)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", S2)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ch)
	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 2)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(cv)
	cq_up_title = lbl("", F_BODY, C_ORANGE, 8)
	cq_up_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cq_up_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cq_up_title.custom_minimum_size = Vector2(1, 0)
	cv.add_child(cq_up_title)
	cq_up_desc = lbl("", 22, Color("#F6E2C8"), 5)
	cq_up_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cq_up_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cq_up_desc.custom_minimum_size = Vector2(1, 0)
	cv.add_child(cq_up_desc)
	cq_up_btn = btn("MEJORAR", C_ORANGE, 26)
	cq_up_btn.custom_minimum_size = Vector2(170, 104)
	cq_up_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cq_up_btn.pressed.connect(func() -> void:
		_click()
		shop_buy.emit("hq_up"))
	ch.add_child(cq_up_btn)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", S1)
	v.add_child(tabs)
	for i in SHOP_TABS.size():
		var tb := btn(String(SHOP_TABS[i][1]), C_BLUE, 21)   # 6 dic: cinco pestañas
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 76)
		tb.clip_text = true   # cuatro pestañas: el texto no debe ensanchar la pantalla
		tb.pressed.connect(func() -> void:
			_click()
			_shop_tab = i
			_fill_shop())
		tabs.add_child(tb)
		shop_tab_btns.append(tb)
	# la lista se desliza con el dedo
	shop_scroll = ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	v.add_child(shop_scroll)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", S2)
	shop_scroll.add_child(shop_list)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", S2)
	v.add_child(bh)
	var back := _shop_action("MENÚ", C_ORANGE, ShopAction.MENU, 0.72)
	back.pressed.connect(func() -> void:
		_click()
		shop.visible = false)
	bh.add_child(back)
	var train := _shop_action("ENTRENAR", C_PINK, ShopAction.TRAIN, 1.08)
	train.pressed.connect(func() -> void:
		_click()
		training_pressed.emit())
	bh.add_child(train)
	var go := _shop_action("¡A LA CARGA!", C_GREEN, ShopAction.CHARGE, 1.30)
	go.pressed.connect(func() -> void:
		shop.visible = false
		play_pressed.emit())
	bh.add_child(go)
	shop.visibility_changed.connect(_on_cq_visibility)
	get_viewport().size_changed.connect(_layout_cq)
	_layout_cq.call_deferred()


## El fuerte ocupa todo el ancho arriba; en pantallas más altas que 16:9 crece un poco
func _layout_cq() -> void:
	if cq_view == null:
		return
	var vis: Vector2 = get_viewport().get_visible_rect().size
	var vh: float = 400.0 + max(vis.y - 1280.0, 0.0) * 0.35
	cq_view.offset_top = 0
	cq_view.offset_bottom = _safe_top + vh
	cq_fade.offset_bottom = _safe_top + 120
	cq_head.offset_top = _safe_top + S1
	cq_head.offset_bottom = _safe_top + S1 + 80
	shop_box.offset_top = _safe_top + vh + S2
	shop_box.offset_bottom = -S3 - _safe_bottom
	# el SubViewport a los píxeles de verdad (en el Xiaomi el lienzo de 720 se ve a 1220)
	var win: Vector2i = DisplayServer.window_get_size()
	var k: float = 1.0
	if vis.x > 0.0 and win.x > 0:
		k = clamp(float(win.x) / vis.x, 1.0, 2.0)
	k *= cuartel.render_scale()   # gama baja: el fuerte se dibuja al 70 % y se estira
	cuartel.size = Vector2i(int(vis.x * k), int((_safe_top + vh) * k))


func _on_cq_visibility() -> void:
	var on: bool = shop.visible
	cuartel.set_active(on)
	# los cánticos de marcha del pelotón mientras se ve el cuartel
	if sfx:
		sfx.call("cuartel_chants", on)
	# con el cuartel delante no hace falta dibujar el escenario de detrás
	get_viewport().disable_3d = on or (is_instance_valid(loading_cover) and loading_cover.visible)


func show_shop() -> void:
	_layout_cq()
	shop.visible = true
	if shop_scroll:
		shop_scroll.scroll_vertical = 0
	shop.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(shop, "modulate:a", 1.0, 0.15)


func is_shop_shown() -> bool:
	return shop.visible


## Nivel del cuartel y la tarjeta de mejorar. next: {} si está al máximo; si no, name, price,
## opens (qué se abre) y enabled (alcanza el dinero)
func set_hq(lv: int, lv_name: String, next: Dictionary) -> void:
	cq_level_lbl.text = tr("NIVEL %d · %s") % [lv, tr(lv_name)]
	if next.is_empty():
		cq_up_title.text = "CUARTEL AL MÁXIMO"
		cq_up_desc.text = "Ya lo tienes todo abierto. ¡A por los peluches!"
		cq_up_btn.visible = false
	else:
		cq_up_title.text = String(next["name"])
		cq_up_desc.text = tr("Abre: %s") % String(next.get("opens", ""))
		cq_up_btn.visible = true
		cq_up_btn.text = tr("MEJORAR") + "\n%d" % int(next["price"])
		cq_up_btn.modulate = Color.WHITE if bool(next.get("enabled", false)) else Color(1, 1, 1, 0.5)


## data: {pestaña: [artículos]}; cada artículo: key, title, desc, badge, icon (Texture2D),
## hsv (Vector3, solo uniformes), btn (texto), color (del botón), enabled (se puede pulsar),
## lock (nivel de cuartel que hace falta, 0 = abierto). {"section": texto} pone un subtítulo.
func set_shop(data: Dictionary, coins: int) -> void:
	_shop_data = data
	shop_coins.text = str(coins)
	_fill_shop()


func _fill_shop() -> void:
	for i in shop_tab_btns.size():
		var tb: Button = shop_tab_btns[i]
		_style_btn(tb, C_PINK if i == _shop_tab else C_CARD, Color.WHITE if i == _shop_tab else NAVY, 6)
		# 6 dic: con cinco pestañas el texto necesita casi todo el ancho del botón
		for sn in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb: StyleBox = tb.get_theme_stylebox(sn)
			sb.content_margin_left = 2
			sb.content_margin_right = 2
	for c in shop_list.get_children():
		shop_list.remove_child(c)
		c.queue_free()
	var items: Array = _shop_data.get(String(SHOP_TABS[_shop_tab][0]), [])
	var sub: String = ["Todo es de un solo uso: los especiales se lanzan en partida con su icono y el arma elegida sale con el pelotón",
		"Soldados de rango con los que empiezas y cuerpos de élite para todo el pelotón",
		"El color de tus soldaditos de plástico",
		"Mejoras para siempre. Cada nivel del cuartel deja subir 3 niveles más",
		"Más botones para el cuartel: un anuncio corto o un paquete de la tienda de Google Play"][_shop_tab]
	var sl := lbl(sub, F_SMALL, Color("#C9D6F2"), 6)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size = Vector2(1, 0)
	shop_list.add_child(sl)
	for it in items:
		if it.has("section"):
			var st := lbl(String(it["section"]), F_BODY - 4, C_YELLOW, 8)
			st.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			shop_list.add_child(st)
		else:
			shop_list.add_child(_shop_row(it))
	# al comprar se queda donde estaba; al cambiar de pestaña vuelve arriba
	if shop_scroll and _shop_tab != _shop_tab_shown:
		shop_scroll.scroll_vertical = 0
	_shop_tab_shown = _shop_tab


func _shop_row(it: Dictionary) -> Control:
	var lock: int = int(it.get("lock", 0))
	var row := PanelContainer.new()
	var rs := flat(Color("#2E4170") if lock == 0 else Color("#283453"), 26, NAVY, 5)
	rs.content_margin_left = S2
	rs.content_margin_right = S2
	rs.content_margin_top = S1 + 2
	rs.content_margin_bottom = S1 + 2
	if bool(it.get("selected", false)):
		rs.border_color = C_YELLOW
	row.add_theme_stylebox_override("panel", rs)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", S2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var ic := TextureRect.new()
	ic.texture = it.get("icon", null)
	ic.custom_minimum_size = Vector2(112, 112)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if it.has("hsv"):
		if _recolor_shader == null:
			_recolor_shader = load("res://shaders/recolor_ui.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _recolor_shader
		m.set_shader_parameter("recolor", it["hsv"] != Vector3(0, 1, 1))
		m.set_shader_parameter("tint_hsv", it["hsv"])
		m.set_shader_parameter("fabric", it.get("pattern", 0))
		ic.material = m
	if lock > 0:
		# cerrado: el dibujo en sombra con un candado encima
		ic.self_modulate = Color(0.32, 0.36, 0.48)
		var pl := Padlock.new()
		pl.custom_minimum_size = Vector2(46, 54)
		pl.size = Vector2(46, 54)
		pl.position = Vector2(33, 29)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.add_child(pl)
	if bool(it.get("coin_icon", false)):
		# 6 dic: paquetes de botones: un montón de botones dibujados
		ic.texture = null
		for j in 3:
			var cn := _coin_icon(64 - j * 6)
			cn.position = Vector2(8 + j * 26, 40 - j * 18 + (j % 2) * 30)
			ic.add_child(cn)
	h.add_child(ic)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 2)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mid)
	var t := lbl(String(it.get("title", "")), F_BODY, Color.WHITE if lock == 0 else Color("#AEB9D6"), 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # nombres largos (cuerpos de élite) sin salirse
	t.custom_minimum_size = Vector2(1, 0)
	mid.add_child(t)
	if String(it.get("desc", "")) != "":
		# espacio duro antes de «%» para que «15 %» no se parta entre dos líneas
		var d := lbl(tr(String(it["desc"])).replace(" %", " %"), 22, Color("#C9D6F2") if lock == 0 else Color("#8E9AB8"), 5)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(1, 0)
		mid.add_child(d)
	if String(it.get("badge", "")) != "":
		var bd := lbl(String(it["badge"]), F_SMALL, C_YELLOW, 7)
		bd.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		mid.add_child(bd)
	var b := btn(String(it.get("btn", "")) if lock == 0 else tr("CUARTEL") + "\n" + tr("NIVEL %d") % lock, it.get("color", C_GREEN) if lock == 0 else C_OFF, 26 if lock == 0 else 23)
	b.custom_minimum_size = Vector2(170, 104)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var enabled: bool = bool(it.get("enabled", true)) and lock == 0
	b.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.5)
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # arrastrar encima del botón también desliza la lista
	var key: String = String(it.get("key", ""))
	b.pressed.connect(func() -> void:
		_click()
		if key.begins_with("ad:"):
			shop_ad.emit(key.substr(3))
		else:
			shop_buy.emit(key))
	if key.begins_with("ad:"):
		_style_btn(b, C_AD)
	# 6 dic: segundo botón morado para llevárselo (o probarlo) viendo un anuncio
	var ad_tag: String = String(it.get("ad", ""))
	if ad_tag == "":
		h.add_child(b)
		return row
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", S1)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bv)
	bv.add_child(b)
	var ab := btn(String(it.get("ad_btn", "▶ GRATIS")), C_AD, 22)
	ab.custom_minimum_size = Vector2(170, 64)
	ab.mouse_filter = Control.MOUSE_FILTER_PASS
	ab.pressed.connect(func() -> void:
		_click()
		shop_ad.emit(ad_tag))
	bv.add_child(ab)
	return row


# ------------------------------------------------------------ especiales en partida

func _build_specials() -> void:
	# rejilla: una columna con hasta 3 especiales y dos cuando se llevan más (5 dic: hay 6)
	spec_box = GridContainer.new()
	spec_box.columns = 1
	spec_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	spec_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	# arriba a la derecha: ahí la pista ya se ha estrechado y no tapa puertas ni peluches
	spec_box.offset_left = -S2 - 112
	spec_box.offset_right = -S2
	spec_box.offset_top = -400
	spec_box.offset_bottom = -20
	spec_box.add_theme_constant_override("h_separation", S1)
	spec_box.add_theme_constant_override("v_separation", S2)
	spec_box.visible = false
	spec_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spec_box)
	for key in SPECIAL_KEYS:
		var b := btn("", Color("#34488A"))
		_style_btn(b, Color("#34488A"), Color.WHITE, 5)
		b.custom_minimum_size = Vector2(112, 112)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/ui/icon_%s.png" % key)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 4
		ic.offset_top = 2
		ic.offset_right = -4
		ic.offset_bottom = -10
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		# cuántos quedan: chapa roja en la esquina
		var badge := PanelContainer.new()
		var bs := flat(C_RED, 20, NAVY, 4)
		bs.content_margin_left = 10
		bs.content_margin_right = 10
		bs.content_margin_top = 0
		bs.content_margin_bottom = 2
		badge.add_theme_stylebox_override("panel", bs)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(-14, -12)
		var n := lbl("1", F_SMALL, Color.WHITE, 6)
		badge.add_child(n)
		b.add_child(badge)
		var tl := lbl("", F_SMALL, C_YELLOW, 8)
		tl.set_anchors_preset(Control.PRESET_FULL_RECT)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tl)
		b.pressed.connect(func() -> void: special_pressed.emit(key))
		spec_box.add_child(b)
		spec_buttons[key] = {"btn": b, "count": n, "badge": badge, "timer": tl}


## counts: cuántos quedan de cada especial; active: segundos que le quedan al que está en marcha
func set_specials(counts: Dictionary, active: Dictionary, show: bool) -> void:
	var any: bool = false
	for key in SPECIAL_KEYS:
		var e: Dictionary = spec_buttons[key]
		var n: int = int(counts.get(key, 0))
		var left: float = float(active.get(key, 0.0))
		var b: Button = e["btn"]
		b.visible = n > 0 or left > 0.0
		any = any or b.visible
		(e["count"] as Label).text = str(n)
		(e["badge"] as Control).visible = n > 0
		(e["timer"] as Label).text = ("%d" % int(ceil(left))) if left > 0.0 else ""
		b.modulate = Color(1, 1, 1, 0.55) if left > 0.0 else Color.WHITE
		b.disabled = left > 0.0
	var nvis: int = 0
	for key in SPECIAL_KEYS:
		if (spec_buttons[key]["btn"] as Button).visible:
			nvis += 1
	# hasta 3 en una columna, hasta 8 en dos y más en tres con botones algo más pequeños; la
	# rejilla crece hacia arriba para no tapar las barras de munición de debajo
	var cols: int = 1 if nvis <= 3 else (2 if nvis <= 8 else 3)
	var bs: int = 112 if cols < 3 else 88
	var rows: int = maxi(ceili(float(nvis) / float(cols)), 1)
	if spec_box.columns != cols or _spec_rows != rows:
		spec_box.columns = cols
		_spec_rows = rows
		spec_box.offset_left = -S2 - bs * cols - S1 * (cols - 1)
		spec_box.offset_bottom = -20
		spec_box.offset_top = -20 - maxi(rows * bs + (rows - 1) * S2, 380)
		for key in SPECIAL_KEYS:
			(spec_buttons[key]["btn"] as Button).custom_minimum_size = Vector2(bs, bs)
	spec_box.visible = show and any


# ------------------------------------------------------------ esquivas (5 dic)

## Icono de la esquiva dibujado: soldaditos (puntos) con flechas hacia fuera o hacia dentro, y
## la recarga como una cortina oscura que baja.
class ManIcon extends Control:
	var kind: String = "abrir"
	var charge: float = 1.0      # 0..1 recargado
	var active: bool = false

	func _draw() -> void:
		var sz: Vector2 = size
		var c: Vector2 = sz * 0.5 + Vector2(0, -6)
		var dot := Color("#F4F1EA")
		var arrow := Color("#FFE23B")
		var dx: float = 30.0 if kind == "abrir" else 9.0
		for side in [-1.0, 1.0]:
			for k in 3:
				var p := c + Vector2(side * (dx + (k % 2) * 7.0), -16.0 + 16.0 * k)
				draw_circle(p, 6.0, Color("#2E7D32"))
				draw_circle(p + Vector2(0, -3), 3.2, dot)
		# flechas
		for side in [-1.0, 1.0]:
			var a: Vector2
			var b: Vector2
			if kind == "abrir":
				a = c + Vector2(side * 8.0, 0)
				b = c + Vector2(side * 22.0, 0)
			else:
				a = c + Vector2(side * 44.0, 0)
				b = c + Vector2(side * 24.0, 0)
			draw_line(a, b, arrow, 5.0)
			var d: Vector2 = (b - a).normalized()
			var nrm := Vector2(-d.y, d.x)
			draw_colored_polygon(PackedVector2Array([b + d * 8.0, b + nrm * 8.0, b - nrm * 8.0]), arrow)
		if charge < 1.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(sz.x, sz.y * (1.0 - charge))), Color(0.05, 0.07, 0.15, 0.6))
		if active:
			draw_rect(Rect2(Vector2(2, 2), sz - Vector2(4, 4)), Color("#7DF9FF"), false, 4.0)


func _build_maneuvers() -> void:
	# a la izquierda, a la altura de los especiales: con el pulgar derecho se arrastra el pelotón
	man_box = VBoxContainer.new()
	man_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	man_box.offset_left = S2
	man_box.offset_right = S2 + 112
	man_box.offset_top = -250
	man_box.offset_bottom = 0
	man_box.add_theme_constant_override("separation", S2)
	man_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	man_box.visible = false
	root.add_child(man_box)
	for kind in ["abrir", "juntar"]:
		var b := btn("", Color("#2E6B4F"))
		_style_btn(b, Color("#2E6B4F"), Color.WHITE, 5)
		b.custom_minimum_size = Vector2(112, 112)
		var ic := ManIcon.new()
		ic.kind = kind
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		var tl := lbl("SEPARAR" if kind == "abrir" else "JUNTAR", 18, Color.WHITE, 5)
		tl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tl.offset_top = -30
		tl.offset_bottom = -4
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tl)
		b.pressed.connect(func() -> void: maneuver_pressed.emit(kind))
		man_box.add_child(b)
		man_icons[kind] = {"btn": b, "icon": ic}


## ready: 0..1 cuánto se ha recargado; active: la maniobra en marcha ("" ninguna)
func set_maneuver(ready: float, active: String) -> void:
	for kind in man_icons:
		var e: Dictionary = man_icons[kind]
		var ic: ManIcon = e["icon"]
		var act: bool = active == kind
		if absf(ic.charge - ready) > 0.004 or ic.active != act:
			ic.charge = ready
			ic.active = act
			ic.queue_redraw()
		(e["btn"] as Button).disabled = ready < 1.0


# ------------------------------------------------------------ munición

func _build_ammo() -> void:
	# dos columnas a la derecha: arma pesada (la de fuera) y granadas a su izquierda
	ammo_row = HBoxContainer.new()
	ammo_row.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	ammo_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ammo_row.offset_left = -S2 - 200
	ammo_row.offset_right = -S2 + 4
	ammo_row.offset_top = 10
	ammo_row.offset_bottom = 330
	ammo_row.alignment = BoxContainer.ALIGNMENT_END
	ammo_row.add_theme_constant_override("separation", 4)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ammo_row)
	var gcol: Dictionary = _ammo_col("res://assets/ui/icon_granada.png", C_LIME)
	ammo_box = gcol["box"]
	ammo_bar = gcol["bar"]
	ammo_lbl = gcol["lbl"]
	ammo_row.add_child(ammo_box)
	var hcol: Dictionary = _ammo_col("res://assets/ui/icon_ametralladora.png", Color("#FFB03B"))
	heavy_box = hcol["box"]
	heavy_bar = hcol["bar"]
	heavy_lbl = hcol["lbl"]
	heavy_icon = hcol["icon"]
	ammo_row.add_child(heavy_box)


func _ammo_col(icon: String, c: Color) -> Dictionary:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(96, 0)
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	var ic := TextureRect.new()
	if ResourceLoader.exists(icon):
		ic.texture = load(icon)
	ic.custom_minimum_size = Vector2(80, 80)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ic)
	var bar := ProgressBar.new()
	bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(34, 170)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", flat(Color("#33405F"), 17, NAVY, 4))
	var fill := flat(c, 17, NAVY, 4)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	bar.add_theme_stylebox_override("fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	var lb := lbl("0", F_H2, c, 10)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(lb)
	return {"box": box, "bar": bar, "lbl": lb, "icon": ic}


## Munición del arma pesada (ametralladora: balas; mortero: bombas; lanzacohetes: ráfagas;
## lanzallamas y pistola de agua: depósito en %)
func set_heavy(kind: String, n: int, mx: int) -> void:
	heavy_box.visible = kind != "" and n > 0 and not menu.visible
	if not heavy_box.visible:
		return
	if kind != _heavy_kind:
		_heavy_kind = kind
		var path: String = "res://assets/ui/icon_%s.png" % kind
		if ResourceLoader.exists(path):
			heavy_icon.texture = load(path)
		var c: Color = {"ametralladora": Color("#FFB03B"), "agua": Color("#3FC8FF"), "mortero": Color("#D9C24A"),
			"lanzacohetes": Color("#B57BFF")}.get(kind, Color("#FF6A2B"))
		(heavy_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = c
		heavy_lbl.add_theme_color_override("font_color", c)
	heavy_bar.max_value = max(mx, 1)
	heavy_bar.value = n
	heavy_lbl.text = str(n) if kind in ["ametralladora", "mortero", "lanzacohetes"] else "%d%%" % int(round(100.0 * n / max(mx, 1)))


## Granadas que quedan (la barra se vacía de arriba abajo); sin munición no se ve
func set_ammo(n: int, mx: int) -> void:
	ammo_box.visible = n > 0 and not menu.visible
	if n <= 0:
		return
	ammo_bar.max_value = max(mx, 1)
	ammo_bar.value = n
	ammo_lbl.text = str(n)


# ------------------------------------------------------------ selector de misiones (ronda 15)
# Pablo (4 dic): «hay que poner un selector de misiones para que pueda repetir desde la misión 1;
# en el selector, ver con cuántas estrellas acabó la misión». Páginas de 16 (sin desplazar con el
# dedo, que en móvil se confunde con pulsar una casilla); cada casilla lleva el color del rincón de
# la casa en el que se juega, sus mejores estrellas, y un candado si aún no se ha llegado.

func _build_missions() -> void:
	missions = Control.new()
	missions.set_anchors_preset(Control.PRESET_FULL_RECT)
	missions.visible = false
	root.add_child(missions)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.08, 0.2, 0.97)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	missions.add_child(shade)
	mis_box = VBoxContainer.new()
	var v := mis_box
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = S4
	v.offset_right = -S4
	v.offset_top = S4
	v.offset_bottom = -S4
	v.add_theme_constant_override("separation", S3)
	missions.add_child(v)
	v.add_child(lbl("MISIONES", F_TITLE, C_YELLOW, 18))
	var th := HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", S1)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(th)
	var ts := Star.new()
	ts.lit = true
	ts.custom_minimum_size = Vector2(52, 52)
	ts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(ts)
	mis_total = lbl("", F_BODY, Color.WHITE, 8)
	th.add_child(mis_total)
	mis_grid = GridContainer.new()
	mis_grid.columns = MIS_COLS
	mis_grid.add_theme_constant_override("h_separation", S2)
	mis_grid.add_theme_constant_override("v_separation", S2)
	v.add_child(mis_grid)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	v.add_child(ph)
	mis_prev = btn("◀", C_PINK, F_H2)
	mis_prev.custom_minimum_size = Vector2(96, 84)
	mis_prev.pressed.connect(func() -> void:
		_click()
		_mis_page -= 1
		_fill_missions())
	ph.add_child(mis_prev)
	mis_page_lbl = lbl("", 30, Color.WHITE, 8)
	mis_page_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(mis_page_lbl)
	mis_next = btn("▶", C_PINK, F_H2)
	mis_next.custom_minimum_size = Vector2(96, 84)
	mis_next.pressed.connect(func() -> void:
		_click()
		_mis_page += 1
		_fill_missions())
	ph.add_child(mis_next)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	var back := btn("VOLVER", C_ORANGE, F_H2)
	back.custom_minimum_size = Vector2(0, 110)
	back.pressed.connect(func() -> void:
		_click()
		hide_missions())
	v.add_child(back)


## level: misión elegida; top: la más alta a la que se ha llegado; stars: {misión: 1..3}
func set_missions(level: int, top: int, stars: Dictionary) -> void:
	_mis_level = level
	_mis_top = maxi(top, 1)
	_mis_stars = stars
	menu_mission.text = tr("MISIÓN %d") % level
	var n: int = int(stars.get(level, 0))
	for i in 3:
		var st: Star = menu_mission_stars[i]
		st.lit = i < n
		st.queue_redraw()
	if missions.visible:
		_fill_missions()


func show_missions() -> void:
	_mis_page = (_mis_level - 1) / MIS_PAGE
	_fill_missions()
	missions.visible = true
	missions.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(missions, "modulate:a", 1.0, 0.15)


func hide_missions() -> void:
	missions.visible = false


func is_missions_shown() -> bool:
	return missions.visible


func _fill_missions() -> void:
	for c in mis_grid.get_children():
		mis_grid.remove_child(c)
		c.queue_free()
	var pages: int = maxi(1, ceili(float(_mis_top) / float(MIS_PAGE)))
	_mis_page = clampi(_mis_page, 0, pages - 1)
	var first: int = _mis_page * MIS_PAGE + 1
	for lv in range(first, first + MIS_PAGE):
		mis_grid.add_child(_mission_tile(lv))
	mis_page_lbl.text = tr("Misiones %d a %d") % [first, first + MIS_PAGE - 1]
	for b in [mis_prev, mis_next]:
		var on: bool = (_mis_page > 0) if b == mis_prev else (_mis_page < pages - 1)
		var bt: Button = b
		bt.disabled = not on
		bt.modulate.a = 1.0 if on else 0.3
	var got: int = 0
	for k in _mis_stars:
		if int(k) < _mis_top:
			got += int(_mis_stars[k])
	mis_total.text = tr("%d de %d estrellas") % [got, (_mis_top - 1) * 3]


func _mission_tile(lv: int) -> Control:
	var locked: bool = lv > _mis_top
	var th: String = Scenery.theme_for(lv)
	var col: Color = C_OFF if locked else Color(THEME_COLS.get(th, C_BLUE))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chosen: bool = lv == _mis_level
	_style_btn(b, col, Color.WHITE if chosen else NAVY, 8 if chosen else 6)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -16
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(lbl(str(lv), F_H2 + 4, Color.WHITE if not locked else Color("#C9D6F2"), 10))
	if locked:
		var lk := Padlock.new()
		lk.custom_minimum_size = Vector2(40, 46)
		lk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lk)
		b.pressed.connect(func() -> void:
			if sfx:
				sfx.call("play", "gate_bad", -10.0, 1.3)
			var tw := create_tween()
			b.pivot_offset = b.size * 0.5
			tw.tween_property(b, "rotation", 0.08, 0.05)
			tw.tween_property(b, "rotation", -0.08, 0.08)
			tw.tween_property(b, "rotation", 0.0, 0.05))
		return b
	var sh := HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", 0)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sh)
	var n: int = int(_mis_stars.get(lv, 0))
	for i in 3:
		var st := Star.new()
		st.lit = i < n
		st.custom_minimum_size = Vector2(36, 36)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.add_child(st)
	var tag := lbl("¡NUEVA!" if lv == _mis_top else String(THEME_SHORT.get(th, "")), 20, C_YELLOW if lv == _mis_top else Color.WHITE, 6)
	v.add_child(tag)
	b.pressed.connect(func() -> void:
		missions.visible = false
		mission_chosen.emit(lv))
	return b


## Candado dibujado para las misiones a las que aún no se ha llegado.
class Padlock extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var navy := Color("#1B2A4A")
		var metal := Color("#C9D6F2")
		var c := Vector2(w * 0.5, h * 0.46)
		draw_arc(c, w * 0.27, PI, TAU, 18, navy, w * 0.2, true)
		draw_arc(c, w * 0.27, PI, TAU, 18, metal, w * 0.1, true)
		var body := Rect2(w * 0.1, h * 0.42, w * 0.8, h * 0.56)
		draw_rect(body, navy)
		draw_rect(body.grow(-3.0), Color("#FFD23F"))
		draw_circle(Vector2(w * 0.5, h * 0.64), w * 0.09, navy)
		draw_rect(Rect2(w * 0.46, h * 0.66, w * 0.08, h * 0.18), navy)


# ------------------------------------------------------------ opciones (ronda 15)
# Pablo (4 dic): «menú de opciones con la parte de elegir la misión y además volumen de sonido y
# volumen de música». Los dos volúmenes también están en la pausa, para tocarlos jugando.

func _build_options() -> void:
	options = Control.new()
	options.set_anchors_preset(Control.PRESET_FULL_RECT)
	options.visible = false
	root.add_child(options)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.08, 0.2, 0.96)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	options.add_child(shade)
	opt_box = VBoxContainer.new()
	var v := opt_box
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = S4
	v.offset_right = -S4
	v.offset_top = S4
	v.offset_bottom = -S4
	v.add_theme_constant_override("separation", S4)
	options.add_child(v)
	v.add_child(lbl("OPCIONES", F_TITLE, C_YELLOW, 18))
	opt_mission = btn("ELEGIR MISIÓN", C_GREEN, F_H2)
	opt_mission.custom_minimum_size = Vector2(0, 130)
	opt_mission.pressed.connect(func() -> void:
		_click()
		show_missions())
	v.add_child(opt_mission)
	var card := PanelContainer.new()
	var cs := flat(C_CARD, 36, Color.WHITE, 6)
	cs.content_margin_left = S3
	cs.content_margin_right = S3
	cs.content_margin_top = S3
	cs.content_margin_bottom = S3
	card.add_theme_stylebox_override("panel", cs)
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", S3)
	card.add_child(cv)
	cv.add_child(lbl("VOLUMEN", F_H2, Color.WHITE, 10))
	cv.add_child(_vol_row("Música", "music"))
	cv.add_child(_vol_row("Efectos y voces", "fx"))
	v.add_child(_gfx_row())
	# 6 dic: idioma (cada pulsación pasa al siguiente; el nombre va en su propio idioma)
	lang_btn = btn("", C_BLUE, 30)
	lang_btn.custom_minimum_size = Vector2(0, 110)
	lang_btn.pressed.connect(func() -> void:
		_click()
		lang_pressed.emit())
	v.add_child(lang_btn)
	_relang()
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	var back := btn("VOLVER", C_ORANGE, F_H2)
	back.custom_minimum_size = Vector2(0, 110)
	back.pressed.connect(func() -> void:
		_click()
		options.visible = false)
	v.add_child(back)


## Calidad de imagen y contador de FPS (en OPCIONES: en la pausa ya no cabían en 16:9)
func _gfx_row() -> Control:
	var gr := HBoxContainer.new()
	gr.add_theme_constant_override("separation", S2)
	gfx_btn = btn("", C_BLUE, 30)
	fps_btn = btn("", C_BLUE, 30)
	for b in [gfx_btn, fps_btn]:
		var bb: Button = b
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.custom_minimum_size = Vector2(0, 110)
		gr.add_child(bb)
	gfx_btn.pressed.connect(func() -> void:
		_gfx_high = not _gfx_high
		_refresh_toggles()
		gfx_changed.emit(_gfx_high, _fps_on)
		_click())
	fps_btn.pressed.connect(func() -> void:
		_fps_on = not _fps_on
		_refresh_toggles()
		gfx_changed.emit(_gfx_high, _fps_on)
		_click())
	_refresh_toggles()
	return gr

## Fila con nombre, barra deslizante grande (para el dedo) y el valor en %.
func _vol_row(title: String, key: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", S2)
	var l := lbl(title, F_BODY - 4, Color("#C9D6F2"), 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(150, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 5
	sl.value = 100
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(0, 64)
	sl.focus_mode = Control.FOCUS_NONE
	if _grab_tex == null:
		var img := Image.create(56, 56, false, Image.FORMAT_RGBA8)
		for y in 56:
			for x in 56:
				var d: float = Vector2(x - 27.5, y - 27.5).length()
				var c := Color(0, 0, 0, 0)
				if d < 27.5:
					c = NAVY
				if d < 21.5:
					c = C_YELLOW
				img.set_pixel(x, y, c)
		_grab_tex = ImageTexture.create_from_image(img)
	sl.add_theme_icon_override("grabber", _grab_tex)
	sl.add_theme_icon_override("grabber_highlight", _grab_tex)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#0F1A33")
	track.set_corner_radius_all(12)
	track.border_color = NAVY
	track.set_border_width_all(3)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	sl.add_theme_stylebox_override("slider", track)
	var fill := track.duplicate()
	fill.bg_color = C_LIME
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	h.add_child(sl)
	var val := lbl("100", F_BODY - 4, C_YELLOW, 8)
	val.custom_minimum_size = Vector2(70, 0)
	h.add_child(val)
	_vol_sliders.append([sl, key, val])
	sl.value_changed.connect(func(x: float) -> void:
		if key == "music":
			_vol_music = x / 100.0
		else:
			_vol_fx = x / 100.0
		_sync_volumes()
		volumes_changed.emit(_vol_music, _vol_fx))
	return h


func _sync_volumes() -> void:
	for e in _vol_sliders:
		var sl: HSlider = e[0]
		var x: float = (_vol_music if String(e[1]) == "music" else _vol_fx) * 100.0
		sl.set_value_no_signal(x)
		(e[2] as Label).text = str(int(round(x)))


func set_volumes(music_v: float, fx_v: float) -> void:
	_vol_music = music_v
	_vol_fx = fx_v
	_sync_volumes()


func show_options() -> void:
	opt_mission.text = tr("ELEGIR MISIÓN") + "\n" + tr("(ahora la %d)") % _mis_level
	options.visible = true
	options.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(options, "modulate:a", 1.0, 0.15)


func is_options_shown() -> bool:
	return options.visible


func offer_rescue(soldiers: int) -> void:
	if not rescue:
		rescue = ColorRect.new()
		rescue.color = Color(0.06, 0.08, 0.16, 0.88)
		root.add_child(rescue)
		rescue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var center := CenterContainer.new()
		rescue.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var choices := VBoxContainer.new()
		center.add_child(choices)
		choices.add_theme_constant_override("separation", S3)
		choices.add_child(lbl(tr("¿VOLVER AL COMBATE?"), F_H2, C_YELLOW))
		rescue_ad = btn("", C_AD, F_BODY)
		rescue_ad.pressed.connect(func() -> void: rescue_pressed.emit())
		choices.add_child(rescue_ad)
		var finish := btn(tr("TERMINAR MISIÓN"), C_ORANGE, F_BODY)
		finish.pressed.connect(func() -> void: rescue_declined.emit())
		choices.add_child(finish)
	rescue_ad.text = tr("▶ ANUNCIO · VOLVER CON %d SOLDADOS") % soldiers
	rescue.show()