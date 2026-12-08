class_name SelectorIdioma
extends CanvasLayer
## Selector de idioma (6 dic, Pablo: «sale por defecto la primera vez que se abre la app, así que
## es prácticamente una carta de presentación»; eligió la idea del paracaidista). El logo no cambia
## con el idioma. Al tocar una bandera cae del cielo un soldadito en paracaídas (la tela, con los
## bandera entera del país), aterriza levantando polvo delante del pelotón, clava la bandera, que se
## despliega ondeando, y el pelotón grita el «¡hurra!» del juego (el mismo en todos los idiomas).
## Sale al primer arranque (con el idioma del móvil ya elegido y su paracaidista cayendo) y desde
## el botón IDIOMA de OPCIONES.

signal closed

## idioma -> [bandera (assets/flags), colores (confeti y humo), grito del pelotón]
const LOOK := {
	"es": ["es", ["#AA151B", "#F1BF00"], "¡HURRA!"],
	"en": ["gb", ["#012169", "#FFFFFF", "#C8102E"], "¡HURRA!"],
	"fr": ["fr", ["#000091", "#FFFFFF", "#E1000F"], "¡HURRA!"],
	"de": ["de", ["#000000", "#DD0000", "#FFCC00"], "¡HURRA!"],
	"it": ["it", ["#009246", "#FFFFFF", "#CE2B37"], "¡HURRA!"],
	"pt": ["br", ["#009C3B", "#FFDF00", "#002776"], "¡HURRA!"],
}
const FALL := 1.7          # segundos de caída
const DROP_H := 15.0
const CANOPY_R := 1.35
const VIEW_E := 0.75      # elevación con la que la cámara ve la tela (para estampar la bandera)
const CHUTE_UP := 3.5     # alto del paracaídas sobre los pies       # altura desde la que cae
const HERO := 2.1          # tamaño del paracaidista frente a un soldado del pelotón
const SIZE := 1.07         # mástil frente al del abanderado (la tela va al doble: CLOTH)
const CLOTH := 1.6
const ON_SCREEN := 450.0   # alto en pantalla del cuadro del paracaidista (el soldadito ocupa la mitad)

var main: Node
var root: Control
var logo: TextureRect
var ask: Label
var shout: Label
var flag_btns: Dictionary = {}
var ok_btn: Button
var lang: String = ""
var _drop: Dictionary = {}      # paracaidista en curso o ya en el suelo
var _old: Array = []            # los anteriores, que se van con una nube de humo
var _logo_y: float = 0.0
var first_time: bool = false


func _init(m: Node) -> void:
	main = m
	layer = 50
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	# degradados arriba y abajo para leer el logo y las banderas; en medio se ve el mundo
	for top in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.04, 0.06, 0.14, 0.92))
		g.set_color(1, Color(0.04, 0.06, 0.14, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		var tr2 := TextureRect.new()
		tr2.texture = gt
		tr2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr2.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			tr2.offset_bottom = 430
		else:
			tr2.offset_top = -620
		tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr2.stretch_mode = TextureRect.STRETCH_SCALE
		root.add_child(tr2)
	logo = TextureRect.new()
	logo.texture = load("res://assets/ui/logo_toysoldierz.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_TOP_WIDE)
	logo.offset_top = 40
	logo.offset_bottom = 280
	logo.offset_left = 30
	logo.offset_right = -30
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(logo)
	_logo_y = logo.offset_top
	# grito del pelotón, grande, sobre el mundo
	shout = Hud.lbl("", 96, Hud.C_YELLOW, 22)
	shout.set_anchors_preset(Control.PRESET_CENTER)
	shout.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	shout.modulate.a = 0.0
	root.add_child(shout)
	# abajo: la pregunta, 6 banderas en 2 filas y el botón de aceptar
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -560
	v.offset_bottom = -40
	v.offset_left = 36
	v.offset_right = -36
	v.add_theme_constant_override("separation", 18)
	v.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(v)
	ask = Hud.lbl("ELIGE TU IDIOMA", 44, Color.WHITE, 12)
	v.add_child(ask)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	v.add_child(grid)
	for l in Idioma.LANGS:
		var code: String = l[0]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pivot_offset = Vector2(100, 75)
		var bv := VBoxContainer.new()
		bv.set_anchors_preset(Control.PRESET_FULL_RECT)
		bv.offset_top = 14
		bv.offset_bottom = -10
		bv.add_theme_constant_override("separation", 6)
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bv)
		var ft := TextureRect.new()
		ft.texture = load("res://assets/flags/%s.png" % LOOK[code][0])
		ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ft.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(ft)
		var nl := Hud.lbl(String(l[1]), 26, Color.WHITE, 8)
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		bv.add_child(nl)
		b.pressed.connect(func() -> void: choose(code))
		grid.add_child(b)
		flag_btns[code] = b
	ok_btn = Hud.btn("¡A LA ORDEN!", Hud.C_GREEN, Hud.F_H1)
	ok_btn.custom_minimum_size = Vector2(0, 120)
	ok_btn.pressed.connect(close)
	v.add_child(ok_btn)
	_style_flags()


## Abre el selector. Con auto, cae ya el paracaidista del idioma puesto (primer arranque).
func open(auto: bool) -> void:
	lang = Idioma.current()
	_style_flags()
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.25)
	if auto:
		_start_drop(lang)


## Cae el paracaidista del idioma puesto (primer arranque, al irse el sello de OsoStudio)
func drop_now() -> void:
	if _drop.is_empty():
		_start_drop(lang)


func choose(code: String) -> void:
	_click()
	if code == lang and not _drop.is_empty():
		return
	lang = code
	Idioma.set_lang(code)
	_style_flags()
	_pop(ask)
	_pop(ok_btn)
	if main and main.has_method("_on_lang_changed"):
		main.call("_on_lang_changed")
	_start_drop(code)


func close() -> void:
	_click()
	Idioma.set_lang(lang)   # queda guardado aunque no se haya tocado ninguna bandera
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		for d in _old + ([_drop] if not _drop.is_empty() else []):
			_free_drop(d)
		closed.emit()
		queue_free())


func _click() -> void:
	if main and main.get("sfx"):
		main.sfx.play("click", -2.0, 1.0)


func _style_flags() -> void:
	for code in flag_btns:
		var b: Button = flag_btns[code]
		var on: bool = code == lang
		var sb := Hud.flat(Hud.C_CARD if not on else Color("#24407A"), 28, Hud.C_YELLOW if on else Hud.NAVY, 8 if on else 5)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, sb)
		b.scale = Vector2.ONE * (1.06 if on else 1.0)
		b.modulate = Color.WHITE if on else Color(0.85, 0.88, 0.95)


func _pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 0.85
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------ el paracaidista

## Punto del suelo que se ve en el hueco entre el logo y las banderas
func _land_spot() -> Vector3:
	var cam: Camera3D = main.get("cam")
	var vs: Vector2 = root.get_viewport().get_visible_rect().size
	var sp := Vector2(vs.x * 0.5, vs.y * 0.53)
	var o: Vector3 = cam.project_ray_origin(sp)
	var n: Vector3 = cam.project_ray_normal(sp)
	var t: float = -o.y / n.y if absf(n.y) > 0.001 else 20.0
	return o + n * clampf(t, 4.0, 60.0)


func _start_drop(code: String) -> void:
	if not _drop.is_empty():
		_old.append(_drop)
		_drop["leaving"] = 0.0
	var world: Node3D = main.get("level_root") if main.get("level_root") else main
	var node := Node3D.new()
	world.add_child(node)
	var spot_w: Vector3 = _land_spot()
	node.position = spot_w
	# lejos de la cámara se vería diminuto: se escala para que el soldadito mida ~ON_SCREEN px
	var cam: Camera3D = main.get("cam")
	var vh: float = root.get_viewport().get_visible_rect().size.y
	var dist: float = cam.global_position.distance_to(spot_w + Vector3(0, 1.0, 0))
	var ppm: float = vh / (2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5))
	node.scale = Vector3.ONE * clampf(ON_SCREEN / (ppm * 1.2 * 0.87 / 0.73 * HERO), 1.0, 16.0)
	var spot := Vector3.ZERO
	var cols: Array = LOOK[code][1]
	# soldadito: el cuadro de la hoja del pelotón, más grande
	var sp := Sprite3D.new()
	var sets: Dictionary = main.get("sprite_sets")
	var key: String = "soldado3d" if sets.has("soldado3d") else "soldado"
	if sets.has(key) and sets[key].has("run"):
		var m: Dictionary = sets[key]["run"]
		var tex: Texture2D = main._anim_tex(m) if main.has_method("_anim_tex") else m["tex"]
		var fw: float = float(tex.get_width()) / float(m["cols"])
		var fh: float = float(tex.get_height()) / float(m["rows"])
		sp.texture = tex
		sp.region_enabled = true
		sp.region_rect = Rect2(fw * 2.0, 0, fw, fh)
		sp.pixel_size = 1.2 * 0.87 / 0.73 * HERO / fh
		sp.offset = Vector2(0, fh * 0.5)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	node.add_child(sp)
	# paracaídas hecho con la bandera entera del país, y cuerdas
	var chute := MeshInstance3D.new()
	chute.mesh = _canopy()
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.albedo_texture = load("res://assets/flags/%s.png" % LOOK[code][0])
	cm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.roughness = 0.6
	cm.rim_enabled = true
	cm.rim = 0.4
	chute.material_override = cm
	node.add_child(chute)
	var cords: Array = []
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.95, 0.95, 0.9)
	cord_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 6:
		var c := MeshInstance3D.new()
		c.mesh = MeshKit.cylinder(0.022, 1.0, 5)
		c.material_override = cord_mat
		node.add_child(c)
		cords.append(c)
	# bandera (como la del abanderado, más grande); sale al clavarla
	var fl: Node3D = preload("res://scripts/bandera.gd").new()
	fl.set_country(String(LOOK[code][0]))
	fl.visible = false
	node.add_child(fl)
	var from := spot + Vector3(-3.0, DROP_H, -1.5)
	_drop = {"node": node, "sprite": sp, "chute": chute, "cords": cords, "flag": fl, "spot": spot, "from": from,
		"t": 0.0, "landed": false, "planted": false, "cheered": false, "code": code, "cols": cols}
	if main.get("sfx"):
		main.sfx.play("avion", -10.0, 1.25)


## Paracaídas hecho con UNA bandera entera (6 dic, Pablo): la tela se proyecta sobre la cúpula como si
## se hubiera cosido con la bandera extendida, estampada de cara a la cámara para que se lea entera. Gajos con el borde algo hundido, como tela tensa.
func _canopy() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gores := 16
	var sub := 4            # divisiones de cada gajo (para que la bandera no se quiebre)
	var rings := 14
	var r := CANOPY_R
	var h := CANOPY_R * 0.55
	var p := func(a: float, v: float, sag: float) -> Vector3:
		var ang: float = v * PI * 0.5
		var rr: float = r * sin(ang) * (1.0 - 0.07 * sag)
		return Vector3(cos(a) * rr, h * cos(ang) - 0.04 * sag * v, sin(a) * rr)
	# la bandera se estampa mirando a la cámara (que ve la tela desde atrás y algo de arriba), para
	# que se lea ENTERA: arriba de la bandera en lo alto de la tela, abajo en el borde que da al jugador
	var vdir := Vector3(0.0, cos(VIEW_E), -sin(VIEW_E))   # «arriba» de la pantalla, en la tela
	var vmin := INF
	var vmax := -INF
	for k in 33:
		for g in 33:
			var pt: Vector3 = p.call(TAU * g / 32.0, k / 32.0, 0.0)
			if pt.z >= -0.05:   # solo la cara que mira al jugador
				vmin = minf(vmin, pt.dot(vdir))
				vmax = maxf(vmax, pt.dot(vdir))
	var uv := func(a: float, v: float) -> Vector2:
		var pt: Vector3 = p.call(a, v, 0.0)
		return Vector2(0.5 + 0.5 * pt.x / r, clampf((vmax - pt.dot(vdir)) / (vmax - vmin), 0.0, 1.0))
	for g in gores:
		for j in sub:
			var t0: float = float(j) / sub
			var t1: float = float(j + 1) / sub
			var a0: float = TAU * (g + t0) / gores
			var a1: float = TAU * (g + t1) / gores
			var s0: float = 1.0 - pow(sin(t0 * PI), 0.6)   # 1 en la costura, 0 en el centro del gajo
			var s1: float = 1.0 - pow(sin(t1 * PI), 0.6)
			for k in rings:
				var v0: float = float(k) / rings
				var v1: float = float(k + 1) / rings
				var q := [p.call(a0, v0, s0), p.call(a1, v0, s1), p.call(a1, v1, s1), p.call(a0, v1, s0)]
				var w := [uv.call(a0, v0), uv.call(a1, v0), uv.call(a1, v1), uv.call(a0, v1)]
				var sh := [1.0 - 0.12 * v0 - 0.08 * s0, 1.0 - 0.12 * v0 - 0.08 * s1, 1.0 - 0.12 * v1 - 0.08 * s1, 1.0 - 0.12 * v1 - 0.08 * s0]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(sh[i], sh[i], sh[i]))
					st.set_uv(w[i])
					st.add_vertex(q[i])
	st.generate_normals()
	return st.commit()


func _process(delta: float) -> void:
	if main == null:
		return
	# el logo vuelve a su sitio tras el golpe
	logo.offset_top = lerpf(logo.offset_top, _logo_y, minf(delta * 10.0, 1.0))
	logo.offset_bottom = logo.offset_top + 240.0
	for d in _old.duplicate():
		d["leaving"] = float(d["leaving"]) + delta
		var n: Node3D = d["node"]
		if is_instance_valid(n):
			n.scale = Vector3.ONE * maxf(1.0 - float(d["leaving"]) * 4.0, 0.01)
		if float(d["leaving"]) > 0.25:
			_free_drop(d)
			_old.erase(d)
	if _drop.is_empty():
		return
	var d: Dictionary = _drop
	d["t"] = float(d["t"]) + delta
	var t: float = d["t"]
	var sp: Sprite3D = d["sprite"]
	var chute: MeshInstance3D = d["chute"]
	var spot: Vector3 = d["spot"]
	var from: Vector3 = d["from"]
	if t < FALL:
		# cae frenando, de lado a lado (el paracaídas se mece)
		var u: float = t / FALL
		var e: float = 1.0 - pow(1.0 - u, 2.2)
		var pos: Vector3 = from.lerp(spot, e)
		pos.x += sin(t * 3.4) * 0.6 * (1.0 - u)
		sp.position = pos
		var sway: float = sin(t * 3.4 + 0.6) * 0.16
		chute.position = pos + Vector3(0, CHUTE_UP, 0)
		chute.rotation = Vector3(0.2, 0.0, sway)
		_cords(d, 1.0)
	else:
		if not d["landed"]:
			d["landed"] = true
			sp.position = spot
			var n0: Node3D = d["node"]
			Fx.smoke(main, n0.to_global(Vector3(0, 0.2, 0)), 18)
			Fx.plastic_bits(main, n0.to_global(Vector3.ZERO), 8)
			if main.get("sfx"):
				main.sfx.play("thud", 2.0, 0.8)
		# el paracaídas se desinfla y cae hacia delante
		var k: float = clampf((t - FALL) / 0.55, 0.0, 1.0)
		chute.position = spot + Vector3(-1.5 * k, CHUTE_UP * (1.0 - k) + 0.15, -1.2 * k)
		chute.rotation = Vector3(0.2 - 1.0 * k, 0.0, 1.1 * k)
		chute.scale = Vector3(1.0 + 0.2 * k, maxf(1.0 - 0.85 * k, 0.05), 1.0 + 0.2 * k)
		_cords(d, 1.0 - k)
		if k >= 1.0:
			chute.visible = false
		# aplastado al tocar el suelo y vuelta
		var sq: float = clampf((t - FALL) / 0.25, 0.0, 1.0)
		sp.scale = Vector3(1.0 + 0.25 * sin(sq * PI), 1.0 - 0.25 * sin(sq * PI), 1.0)
		var fl: Node3D = d["flag"]
		var tp: float = t - FALL - 0.3
		if tp >= 0.0:
			if not d["planted"]:
				d["planted"] = true
				fl.visible = true
				_plant_fx(d)
			# el mástil baja de golpe y la tela se despliega
			var pu: float = clampf(tp / 0.14, 0.0, 1.0)
			var unf: float = clampf((tp - 0.08) / 0.45, 0.0, 1.0)
			var fpos: Vector3 = spot + Vector3(0.75, 1.6 * (1.0 - pu), 0.1)
			fl.call("step", delta, fpos, SIZE, true, 0.0)
			var fm: MeshInstance3D = fl.get("flag")
			fm.scale = Vector3(maxf(ease(unf, 0.4) * (1.0 + 0.12 * sin(unf * PI)), 0.02) * CLOTH, CLOTH, CLOTH)
		if t - FALL > 0.75 and not d["cheered"]:
			d["cheered"] = true
			_cheer(d)


func _cords(d: Dictionary, k: float) -> void:
	var sp: Sprite3D = d["sprite"]
	var chute: MeshInstance3D = d["chute"]
	var hand: Vector3 = (d["node"] as Node3D).to_global(sp.position + Vector3(0, 1.75, 0))
	for i in 6:
		var c: MeshInstance3D = d["cords"][i]
		c.visible = k > 0.05
		if not c.visible:
			continue
		var a: float = TAU * (i + 0.5) / 6.0
		var rim: Vector3 = chute.global_transform * Vector3(cos(a) * CANOPY_R * 0.93, 0.08, sin(a) * CANOPY_R * 0.93)
		var mid: Vector3 = (rim + hand) * 0.5
		var dir: Vector3 = rim - hand
		var ln: float = dir.length()
		if ln < 0.01:
			continue
		var y: Vector3 = dir / ln
		var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var z: Vector3 = x.cross(y)
		c.global_transform = Transform3D(Basis(x, y * ln, z), mid)


func _plant_fx(d: Dictionary) -> void:
	var n0: Node3D = d["node"]
	var c0 := Color(String(d["cols"][0]))
	var k: float = n0.scale.x
	Fx.confetti(main, n0.to_global(Vector3(0.6, 1.5, 0)), c0, 40, 1.2 * sqrt(k))
	for col in d["cols"]:
		Fx.confetti(main, n0.to_global(Vector3(0.6, 2.5, 0)), Color(String(col)), 14, 0.9 * sqrt(k))
	Fx.smoke(main, n0.to_global(Vector3(0.75, 0.1, 0.1)), 14)
	main.set("shake", maxf(float(main.get("shake")), 0.35))
	if main.get("sfx"):
		main.sfx.play("boom", -4.0, 1.15)
		main.sfx.play("clac", 0.0, 0.8)
	if main.has_method("_vibrate"):
		main.call("_vibrate", 60)
	# el logo se sacude con el golpe (no cambia de color ni de nombre)
	logo.offset_top = _logo_y + 22.0


func _cheer(d: Dictionary) -> void:
	var code: String = d["code"]
	if main.get("sfx"):
		# 6 dic, Pablo: el mismo «¡hurra!» del juego para todos los idiomas
		main.sfx.voice("hurra", 0.0, 0.0)
	# confeti sobre el pelotón, que contesta al grito
	var sx: float = main.get("squad_x")
	var sz: float = main.get("squad_z")
	Fx.confetti(main, Vector3(sx, 1.6, sz), Color(String(d["cols"][0])), 30, 1.0)
	shout.text = String(LOOK[code][2])
	shout.reset_size()
	shout.position = Vector2(root.size.x * 0.5, root.size.y * 0.31) - shout.size * 0.5
	shout.pivot_offset = shout.size * 0.5
	shout.scale = Vector2.ONE * 0.3
	shout.modulate.a = 1.0
	var tw := shout.create_tween()
	tw.tween_property(shout, "scale", Vector2.ONE * 1.1, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(shout, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.7)
	tw.tween_property(shout, "modulate:a", 0.0, 0.35)


func _free_drop(d: Dictionary) -> void:
	var n: Node3D = d.get("node")
	if is_instance_valid(n):
		if d.get("leaving", -1.0) as float >= 0.0:
			Fx.smoke(main, n.global_position + Vector3(0.4, 0.8, 0), 8)
		n.queue_free()
