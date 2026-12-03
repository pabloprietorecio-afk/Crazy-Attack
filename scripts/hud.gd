class_name Hud
extends CanvasLayer
## Interfaz: menú, marcador, barra del jefe y pantalla de resultado.

signal play_pressed
signal next_pressed
signal retry_pressed
signal menu_pressed
signal difficulty_changed(idx: int)
signal upgrade_pressed(key: String)

const NAVY := Color("#1B2A4A")
const DIFF_NAMES := ["Siesta", "Recreo", "Pesadilla"]
const DIFF_DESC := ["Fácil", "Normal", "Difícil"]

var root: Control
var top_level: Label
var top_coins: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_hp: Label
var boss_name: Label
var shout: Label
var hint: Label
var menu: Control
var result: Control
var result_title: Label
var result_info: Label
var result_next: Button
var diff_buttons: Array = []
var up_buttons: Dictionary = {}
var menu_level: Label
var _shout_tw: Tween
var weapons: Label
var count_box: PanelContainer
var count_lbl: Label


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top()
	_build_boss()
	_build_count()
	_build_shout()
	_build_menu()
	_build_result()


static func lbl(text: String, size: int, color: Color = Color.WHITE, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = NAVY
	ls.shadow_size = 0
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
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 14
	s.content_margin_bottom = 18
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 0
	s.shadow_offset = Vector2(0, 8)
	return s


static func btn(text: String, c: Color, size: int = 44) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", NAVY)
	b.add_theme_constant_override("outline_size", 10)
	var n := flat(c)
	n.shadow_size = 1
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n)
	var pr := flat(c.darkened(0.15))
	pr.content_margin_top = 20
	pr.content_margin_bottom = 12
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	return b


func _build_top() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_top = 40
	bar.offset_left = 24
	bar.offset_right = -24
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	top_level = lbl("NIVEL 1", 40)
	top_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(top_level)
	var coin := Panel.new()
	coin.custom_minimum_size = Vector2(44, 44)
	var cs := flat(Color("#FFE23B"), 22, NAVY, 5)
	coin.add_theme_stylebox_override("panel", cs)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(coin)
	top_coins = lbl(" 0", 40, Color("#FFE23B"))
	bar.add_child(top_coins)


func _build_boss() -> void:
	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_box.offset_top = 110
	boss_box.offset_left = 60
	boss_box.offset_right = -60
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = lbl("LA OSA MADRE", 30, Color("#B6FF3B"))
	boss_box.add_child(boss_name)
	boss_hp = lbl("624", 76, Color.WHITE, 18)
	boss_box.add_child(boss_hp)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(0, 30)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("background", flat(Color("#3a2433"), 17, NAVY, 5))
	var fill := flat(Color("#E8344E"), 17, NAVY, 0)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	boss_bar.add_theme_stylebox_override("fill", fill)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(boss_bar)


func _build_count() -> void:
	count_box = PanelContainer.new()
	var st := flat(Color("#2FA8FF"), 26, Color.WHITE, 5)
	st.content_margin_top = 2
	st.content_margin_bottom = 4
	st.content_margin_left = 18
	st.content_margin_right = 18
	count_box.add_theme_stylebox_override("panel", st)
	count_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_lbl = lbl("10", 54, Color.WHITE, 12)
	count_box.add_child(count_lbl)
	root.add_child(count_box)


func set_count(text: String, screen_pos: Vector2, alive: bool) -> void:
	count_lbl.text = text
	count_box.reset_size()
	count_box.position = screen_pos - Vector2(count_box.size.x * 0.5, count_box.size.y)
	var st: StyleBoxFlat = count_box.get_theme_stylebox("panel")
	st.bg_color = Color("#2FA8FF") if alive else Color("#E8344E")


func _build_shout() -> void:
	shout = lbl("", 72, Color("#FFE23B"), 16)
	shout.set_anchors_preset(Control.PRESET_CENTER)
	shout.offset_left = -360
	shout.offset_right = 360
	shout.offset_top = -380
	shout.offset_bottom = -260
	shout.pivot_offset = Vector2(360, 60)
	shout.modulate.a = 0.0
	root.add_child(shout)
	hint = lbl("Desliza para mover el pelotón", 34)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -170
	hint.offset_bottom = -110
	hint.visible = false
	root.add_child(hint)
	weapons = lbl("", 32, Color("#FFE23B"), 9)
	weapons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	weapons.offset_top = -100
	weapons.offset_bottom = -50
	root.add_child(weapons)


func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.12, 0.25, 0.25)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 50
	v.offset_right = -50
	v.offset_top = 150
	v.offset_bottom = -80
	v.add_theme_constant_override("separation", 22)
	menu.add_child(v)
	var t1 := lbl("CRAZY", 120, Color("#3FBF3F"), 22)
	var t2 := lbl("ATTACK", 120, Color("#FFE23B"), 22)
	t1.rotation_degrees = -3
	v.add_child(t1)
	v.add_child(t2)
	v.add_child(lbl("La Plaga de Peluche", 40, Color("#FF9AC1")))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sp)
	menu_level = lbl("Nivel 1", 44)
	v.add_child(menu_level)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 12)
	v.add_child(dh)
	for i in 3:
		var b := btn(DIFF_NAMES[i] + "\n" + DIFF_DESC[i], Color("#2FA8FF"), 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_diff.bind(i))
		dh.add_child(b)
		diff_buttons.append(b)
	var uh := HBoxContainer.new()
	uh.add_theme_constant_override("separation", 12)
	v.add_child(uh)
	for key in ["cuartel", "taller"]:
		var b := btn("", Color("#FF9A1F"), 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: upgrade_pressed.emit(key))
		uh.add_child(b)
		up_buttons[key] = b
	var play := btn("¡A LA CARGA!", Color("#3FBF3F"), 64)
	play.custom_minimum_size = Vector2(0, 140)
	play.pressed.connect(func() -> void: play_pressed.emit())
	v.add_child(play)


func _on_diff(i: int) -> void:
	set_difficulty(i)
	difficulty_changed.emit(i)


func set_difficulty(i: int) -> void:
	for k in diff_buttons.size():
		var b: Button = diff_buttons[k]
		var c: Color = Color("#2FA8FF") if k != i else Color("#E8344E") if k == 2 else Color("#1E90FF")
		var s := flat(c, 28, Color.WHITE if k == i else NAVY, 8 if k == i else 6)
		b.add_theme_stylebox_override("normal", s)
		b.add_theme_stylebox_override("hover", s)
		b.modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.75)


func set_upgrade(key: String, title: String, lvl: int, cost: int, affordable: bool) -> void:
	var b: Button = up_buttons[key]
	b.text = "%s nv.%d\n%d botones" % [title, lvl, cost]
	b.modulate = Color.WHITE if affordable else Color(1, 1, 1, 0.55)


func _build_result() -> void:
	result = Control.new()
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.visible = false
	root.add_child(result)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.12, 0.25, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 60
	v.offset_right = -60
	v.offset_top = 300
	v.offset_bottom = -160
	v.add_theme_constant_override("separation", 30)
	result.add_child(v)
	result_title = lbl("¡VICTORIA!", 110, Color("#FFE23B"), 22)
	v.add_child(result_title)
	result_info = lbl("", 44)
	v.add_child(result_info)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	result_next = btn("SIGUIENTE", Color("#3FBF3F"), 60)
	result_next.custom_minimum_size = Vector2(0, 130)
	result_next.pressed.connect(_on_result_main)
	v.add_child(result_next)
	var m := btn("Fuerte", Color("#FF9A1F"), 44)
	m.pressed.connect(func() -> void: menu_pressed.emit())
	v.add_child(m)


var _result_won: bool = false


func _on_result_main() -> void:
	if _result_won:
		next_pressed.emit()
	else:
		retry_pressed.emit()


func show_menu(level: int) -> void:
	menu_level.text = "Nivel %d" % level
	menu.visible = true
	result.visible = false
	boss_box.visible = false
	hint.visible = false


func show_play() -> void:
	menu.visible = false
	result.visible = false
	hint.visible = true


func show_result(won: bool, info: String) -> void:
	_result_won = won
	hint.visible = false
	boss_box.visible = false
	result.visible = true
	result_title.text = "¡VICTORIA!" if won else "¡OH, NO!"
	result_title.label_settings.font_color = Color("#FFE23B") if won else Color("#E8344E")
	result_info.text = info
	result_next.text = "SIGUIENTE" if won else "REINTENTAR"
	result.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(result, "modulate:a", 1.0, 0.35)


func set_top(level: int, diff: int, coins: int) -> void:
	top_level.text = "NIVEL %d · %s" % [level, DIFF_NAMES[diff]]
	top_coins.text = " %d" % coins


## Vida del enemigo grande: número enorme y barra, pegados encima de su cabeza
## (si no está en pantalla, arriba como antes).
func set_boss(name: String, frac: float, hp: int = -1, head: Vector2 = Vector2(-1, -1)) -> void:
	boss_box.visible = true
	boss_name.text = name
	boss_bar.value = frac * 100.0
	boss_hp.visible = hp >= 0
	boss_hp.text = str(max(hp, 0))
	var w: float = 360.0
	if head.x >= 0.0:
		boss_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		boss_box.size = Vector2(w, 0)
		var sz: Vector2 = get_viewport().get_visible_rect().size
		var x: float = clamp(head.x - w * 0.5, 16.0, sz.x - w - 16.0)
		var y: float = clamp(head.y - boss_box.get_combined_minimum_size().y, 100.0, sz.y * 0.6)
		boss_box.position = boss_box.position.lerp(Vector2(x, y), 0.35) if boss_box.position.y > 1.0 else Vector2(x, y)
	else:
		boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
		boss_box.offset_top = 110
		boss_box.offset_left = 60
		boss_box.offset_right = -60


func hide_boss() -> void:
	boss_box.visible = false


func shout_text(t: String, c: Color = Color("#FFE23B"), size: int = 72) -> void:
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
