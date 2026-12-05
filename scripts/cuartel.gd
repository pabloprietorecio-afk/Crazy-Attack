class_name Cuartel
extends SubViewport
## Cuartel entre misiones (5 dic: Pablo aprobó la propuesta con «Adelante con el cuartel»).
## Un fuerte de juguete en el suelo del cuarto, en 3D y en su propio mundo, que se ve en la parte
## de arriba de la pantalla del cuartel (hud.gd). Seis niveles: cada uno añade edificios y adornos
## y los cuerpos de élite que tienes forman en el patio. Todo hecho por código a escala de
## soldadito (un soldadito mide unos 0,65). Sin escudos, banderas ni emblemas reales: los
## banderines son de un color y la enfermería lleva una tirita, no una cruz.

const LEVELS := [
	{"name": "CAMPAMENTO", "price": 0},
	{"name": "BARRACÓN", "price": 600},
	{"name": "FUERTE DE BLOQUES", "price": 1200},
	{"name": "BASE CON HELIPUERTO", "price": 2000},
	{"name": "FORTALEZA", "price": 3000},
	{"name": "CUARTEL GENERAL", "price": 4500},
]
const MAX_LEVEL := 6
# interior del fuerte (las murallas del nivel 3 van por este borde)
const WX := 4.55
const WZ0 := -3.3
const WZ1 := 2.35
const FOV_W := 56.0          # campo de visión horizontal
const FIT_ASPECT := 1.45     # más apaisado que esto, se encaja por el alto
const BRICK_COLS := [Color("#E8344E"), Color("#FFD23F"), Color("#2FA8FF"), Color("#3FBF3F")]

var level: int = 1
var corps_have: Array = []
var corps_worn: String = ""
var ranks: Array = []          # sargentos y capitanes de salida que forman (0 = sargento, 1 = capitán)

var _fort: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D
var _t: float = 0.0
var _since: int = 0            # nivel al que pertenecen las piezas que se están montando
var _pop: int = 0              # nivel recién comprado: sus piezas aparecen creciendo
var _new: Array = []
var _anims: Array = []         # soldados que se mueven
var _spin: Array = []          # [nodo, velocidad] que giran sobre Y (rotor, radar)
var _waves: Array = []         # banderines que ondean
var _flames: Array = []        # [nodo, luz] de la hoguera
var _sparks: Array = []        # chispas de los fuegos artificiales
var _spark_mesh: SphereMesh
var _rocket_cd: float = 0.0


func _init() -> void:
	own_world_3d = true
	transparent_bg = false
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(720, 420)
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	_build_world()
	rebuild()


## Lo llama la interfaz al enseñar u ocultar el cuartel: solo se dibuja mientras se ve.
func set_active(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func set_quality(high: bool) -> void:
	msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X


## Vuelve a montar el fuerte si ha cambiado algo (nivel, cuerpos o rangos)
func set_state(lv: int, have: Array, worn: String, rank_list: Array) -> void:
	var changed: bool = lv != level or have != corps_have or worn != corps_worn or rank_list != ranks
	level = clampi(lv, 1, MAX_LEVEL)
	corps_have = have.duplicate()
	corps_worn = worn
	ranks = rank_list.duplicate()
	if changed and _fort != null:
		rebuild()


## Al comprar un nivel: lo nuevo aparece creciendo con un rebote y salen fuegos artificiales
func celebrate(lv: int) -> void:
	level = lv
	_pop = lv
	rebuild()
	_pop = 0
	var tw := create_tween()
	var i: int = 0
	for n in _new:
		var nd: Node3D = n[0]
		var target: Vector3 = n[1]
		nd.scale = target * 0.01
		tw.parallel().tween_property(nd, "scale", target, 0.45).set_delay(0.1 + i * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1
	_new.clear()
	for k in 3 + lv:
		get_tree().create_timer(0.25 + k * 0.32, true, false, true).timeout.connect(func() -> void:
			_burst(Vector3(randf_range(-3.5, 3.5), randf_range(2.6, 3.8), randf_range(-2.8, 0.0))))


# ------------------------------------------------------------ mundo

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#F6E7D2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -32, 0)
	_sun.light_color = Color(1.0, 0.93, 0.82)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 22.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.shadow_blur = 0.8
	add_child(_sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.3
	add_child(fill)
	_cam = Camera3D.new()
	_cam.far = 80.0
	add_child(_cam)
	_cam.current = true
	_place_cam()
	# suelo de tablas del cuarto y la pared del fondo con su friso
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 40)
	floor_mi.mesh = pm
	floor_mi.material_override = Scenery.tex("madera", 1.0 / 4.0, 0.55)
	add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = Vector3(60, 3.6, 0.3)
	wall.mesh = wb
	wall.material_override = Scenery.tex("friso", 1.0 / 5.4, 0.75)
	wall.position = Vector3(0, 1.8, -5.6)
	add_child(wall)
	var paper := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(60, 14, 0.3)
	paper.mesh = pb
	paper.material_override = Scenery.tex("papel_infantil", 1.0 / 10.0, 0.92)
	paper.position = Vector3(0, 10.6, -5.65)
	add_child(paper)
	_fort = Node3D.new()
	add_child(_fort)
	_spark_mesh = MeshKit.sphere(0.06, 6, 4)


func _place_cam() -> void:
	# el fuerte cabe entero a lo ancho y a lo alto: en vistas apaisadas (móviles 16:9) se ajusta
	# por el alto para no cortar la muralla de delante ni las banderas
	var asp: float = float(size.x) / max(float(size.y), 1.0)
	if asp > FIT_ASPECT:
		_cam.keep_aspect = Camera3D.KEEP_HEIGHT
		_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV_W * 0.5)) / FIT_ASPECT))
	else:
		_cam.keep_aspect = Camera3D.KEEP_WIDTH
		_cam.fov = FOV_W
	# vaivén lento alrededor del fuerte para que se note que es 3D
	var yaw: float = sin(_t * 0.25) * 0.11
	var target := Vector3(0, 0.3, -0.5)
	var off := Vector3(0, 6.0, 8.6).rotated(Vector3.UP, yaw)
	_cam.look_at_from_position(target + off, target, Vector3.UP)


func _process(delta: float) -> void:
	if render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_t += delta
	_place_cam()
	for s in _spin:
		(s[0] as Node3D).rotate_y(float(s[1]) * delta)
	for i in _waves.size():
		var w: Node3D = _waves[i]
		w.rotation.y = sin(_t * 3.0 + i * 1.7) * 0.35
	for f in _flames:
		var fl: Node3D = f[0]
		var k: float = 1.0 + sin(_t * 17.0) * 0.08 + sin(_t * 29.0 + 1.0) * 0.06
		fl.scale = Vector3(1.0, k * 1.1, 1.0)
		(f[1] as OmniLight3D).light_energy = 1.2 * k
	for a in _anims:
		_animate(a)
	if level >= MAX_LEVEL:
		_rocket_cd -= delta
		if _rocket_cd <= 0.0:
			_rocket_cd = randf_range(2.2, 3.6)
			_burst(Vector3(randf_range(-2.5, 2.5), randf_range(3.0, 3.8), randf_range(-3.0, -1.5)))
	var g := Vector3(0, -3.2, 0)
	for i in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[i]
		var nd: MeshInstance3D = sp["n"]
		sp["v"] = (sp["v"] as Vector3) + g * delta
		nd.position += (sp["v"] as Vector3) * delta
		sp["life"] = float(sp["life"]) - delta
		var lf: float = float(sp["life"]) / 1.3
		nd.scale = Vector3.ONE * max(lf, 0.01)
		if float(sp["life"]) <= 0.0:
			nd.queue_free()
			_sparks.remove_at(i)


func _animate(a: Dictionary) -> void:
	var rig: Dictionary = a["rig"]
	var root: Node3D = rig["root"]
	var ph: float = float(a["ph"])
	match String(a["kind"]):
		"pushup":
			# flexiones: tumbado boca abajo, sube y baja (con el fusil a la espalda)
			ToonPoses.pose(rig, "soldado", "run", 0.0)
			var k: float = 0.5 + 0.5 * sin(_t * 4.0 + ph)
			(rig["hip"] as Node3D).rotation = Vector3.ZERO
			root.rotation = Vector3(-1.32 - k * 0.12, float(a["yaw"]), 0)
			root.position = (a["base"] as Vector3) + Vector3(0, 0.05 + k * 0.07, 0)
		"parade":
			# desfile en óvalo por el patio
			var u: float = fmod(_t * 0.09 + ph, 1.0)
			var ang: float = u * TAU
			var c := Vector3(0, 0, 0.3)
			var p := c + Vector3(cos(ang) * 2.0, 0, sin(ang) * 0.5)
			var d := Vector3(-sin(ang) * 2.0, 0, cos(ang) * 0.5)
			root.position = p
			root.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
			ToonPoses.pose(rig, "soldado", "run", fmod(_t * 1.4 + ph, 1.0))
		"shoot":
			ToonPoses.pose(rig, "soldado", "shoot", fmod(_t * 0.8 + ph, 1.0))
		"lookout":
			ToonPoses.pose(rig, "soldado", "shoot", 0.6)
			root.rotation.y = float(a["yaw"]) + sin(_t * 0.6 + ph) * 0.9
		_:
			# firmes: respiran un poco
			ToonPoses.pose(rig, "soldado", "run", 0.0)
			var hip: Node3D = rig["hip"]
			hip.rotation = Vector3.ZERO
			hip.position.y = 0.24 + sin(_t * 2.0 + ph) * 0.004


# ------------------------------------------------------------ montaje del fuerte

func rebuild() -> void:
	for c in _fort.get_children():
		c.queue_free()
	_anims.clear()
	_spin.clear()
	_waves.clear()
	_flames.clear()
	_new.clear()
	var L: int = level
	_since = 1
	_ground(L)
	_since = 1
	_crates(Vector3(4.0, 0, 1.95))
	if L <= 1:
		_tent(Vector3(-2.9, 0, -2.3), Color("#7C8A4A"))
		_tent(Vector3(2.9, 0, -2.3), Color("#8A7C4A"))
	if L <= 2:
		_sandbags()
		_campfire(Vector3(-3.1, 0, 1.2))
	if L < 6:
		_flag(Vector3(0, 0, -2.8), 2.4, Color("#FF8A1F"))
	_since = 2
	if L >= 2:
		_barracks(Vector3(-2.85, 0, -2.35))
		_tower(Vector3(3.35, 0, -2.4))
		_range()
	_since = 3
	if L >= 3:
		_walls()
		_garage(Vector3(-3.4, 0, -0.45))
		_infirmary(Vector3(1.95, 0, -2.55))
	_since = 4
	if L >= 4:
		_helipad(Vector3(-3.0, 0, 1.25))
		_radar(Vector3(3.35, 2.3, -2.4))
		for sx in [-1.0, 1.0]:
			_floodlight(Vector3(sx * 3.75, 0, 2.15), sx)
	_since = 5
	if L >= 5:
		for cx in [-WX, WX]:
			for cz in [WZ0, WZ1]:
				_corner_tower(Vector3(cx, 0, cz))
		for sx in [-1.0, 1.0]:
			_cannon(Vector3(sx * 1.45, 0.42, WZ1))
	_since = 6
	if L >= 6:
		_hq(Vector3(0, 0, -2.55))
		_showcase(Vector3(1.4, 0, -1.55))
		_garland()
	_since = 0   # la tropa no crece al comprar: ya estaba
	_troops(L)


## Las piezas del nivel recién comprado se apuntan para crecer con un rebote
func _add(n: Node3D) -> Node3D:
	_fort.add_child(n)
	if _pop > 0 and _since == _pop:
		_new.append([n, n.scale])
	return n


func _toy_node(parts: Array, pos: Vector3, yaw_deg: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Scenery.toy(parts)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi)
	return mi


func _tex_box(sz: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	if parent:
		parent.add_child(mi)
	else:
		_add(mi)
	return mi


static func P(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


func _ground(L: int) -> void:
	if L <= 2:
		# campamento sobre un arenero: mancha de arena ovalada
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 5.4
		cm.bottom_radius = 5.5
		cm.height = 0.06
		cm.radial_segments = 48
		mi.mesh = cm
		mi.scale = Vector3(1.0, 1.0, 0.7)
		mi.position = Vector3(0, 0.03, -0.45)
		mi.material_override = Scenery.tex("arena", 1.0 / 1.8, 0.95)
		_fort.add_child(mi)
	else:
		# placa de construcción verde con sus tetones
		var pl := _tex_box(Vector3(WX * 2 + 0.9, 0.08, WZ1 - WZ0 + 0.9), Vector3(0, 0.04, (WZ0 + WZ1) * 0.5),
			Scenery.tex("placa", 1.0 / 0.72, 0.4, Color("#5CC34F")), _fort)
		pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tent(pos: Vector3, c: Color) -> void:
	var p: Array = []
	var pr := PrismMesh.new()
	pr.size = Vector3(1.6, 1.1, 2.0)
	p.append(P(pr, Vector3(0, 0.55, 0), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	var op := PrismMesh.new()
	op.size = Vector3(0.72, 0.78, 0.04)
	p.append(P(op, Vector3(0, 0.39, 1.0), Color("#3B3A2C"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# solapas recogidas a los lados de la entrada
	for sx in [-1.0, 1.0]:
		p.append(MeshKit.limb(Vector3(sx * 0.36, 0.05, 1.02), Vector3(sx * 0.08, 0.76, 1.02), 0.05, c.lightened(0.12), MeshKit.MATTE))
	p.append(MeshKit.limb(Vector3(0, 1.1, -1.05), Vector3(0, 1.1, 1.05), 0.025, Color("#6B4A2E"), MeshKit.MATTE))
	# vientos y estacas
	for sx in [-1.0, 1.0]:
		for sz in [-0.75, 0.75]:
			p.append(MeshKit.limb(Vector3(sx * 0.45, 0.8, sz), Vector3(sx * 1.15, 0.02, sz * 1.15), 0.008, Color("#EDE3C8"), MeshKit.MATTE))
			p.append(P(MeshKit.cylinder(0.025, 0.12, 6), Vector3(sx * 1.15, 0.05, sz * 1.15), Color("#8A6A44"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	_toy_node(p, pos)


func _sandbags() -> void:
	var p: Array = []
	var bag := Color("#CDB57E")
	# dos medias lunas de sacos a los lados de la entrada del campamento
	for sx in [-1.0, 1.0]:
		for row in 2:
			for k in 6:
				var a: float = deg_to_rad(-60.0 + k * 22.0 + row * 11.0)
				var cx: float = sx * (1.7 + cos(a) * 0.9)
				var cz: float = 2.0 + sin(a) * 0.5
				p.append(MeshKit.ellip(Vector3(cx, 0.09 + row * 0.15, cz), Vector3(0.2, 0.09, 0.12), bag.darkened(0.06 * ((k + row) % 2)),
					Vector3(0, rad_to_deg(-a) * sx, 0), MeshKit.MATTE, 10))
	_toy_node(p, Vector3.ZERO)


func _campfire(pos: Vector3) -> void:
	var p: Array = []
	for k in 8:
		var a: float = k * TAU / 8.0
		p.append(MeshKit.ellip(Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3), Vector3(0.09, 0.06, 0.08), Color("#9A9A92"), Vector3.ZERO, MeshKit.MATTE, 8))
	for k in 3:
		var a2: float = k * TAU / 3.0
		p.append(MeshKit.limb(Vector3(cos(a2) * 0.22, 0.04, sin(a2) * 0.22), Vector3(-cos(a2) * 0.05, 0.16, -sin(a2) * 0.05), 0.04, Color("#6B4A2E"), MeshKit.MATTE))
	_toy_node(p, pos)
	var fl := MeshInstance3D.new()
	var f: Array = [MeshKit.ellip(Vector3(0, 0.12, 0), Vector3(0.11, 0.2, 0.11), Color("#FF8A1F"), Vector3.ZERO, MeshKit.GLOW, 10),
		MeshKit.ellip(Vector3(0, 0.1, 0), Vector3(0.06, 0.13, 0.06), Color("#FFE23B"), Vector3.ZERO, MeshKit.GLOW, 8)]
	fl.mesh = Scenery.toy(f)
	fl.position = pos + Vector3(0, 0.08, 0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(fl)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.6, 0.25)
	lt.omni_range = 2.2
	lt.position = pos + Vector3(0, 0.5, 0)
	_add(lt)
	_flames.append([fl, lt])
	# troncos para sentarse alrededor
	for k in 2:
		var a3: float = PI * 0.25 + k * PI * 0.6
		var lg: Array = [MeshKit.limb(Vector3(-0.22, 0.07, 0), Vector3(0.22, 0.07, 0), 0.07, Color("#7A5636"), MeshKit.MATTE)]
		_toy_node(lg, pos + Vector3(cos(a3) * 0.7, 0, sin(a3) * 0.7), rad_to_deg(-a3) + 90.0)


func _crates(pos: Vector3) -> void:
	var cm: ArrayMesh = MeshKit.crate()
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.scale = Vector3.ONE * 0.3
		mi.position = pos + [Vector3(0, 0, 0), Vector3(-0.36, 0, 0.05), Vector3(-0.17, 0.33, 0.02)][i]
		mi.rotation.y = [0.1, -0.25, 0.4][i]
		_add(mi)


func _flag(pos: Vector3, h: float, c: Color) -> void:
	var p: Array = [P(MeshKit.cylinder(0.025, h, 8), Vector3(0, h * 0.5, 0), Color("#D8DCE2")),
		P(MeshKit.sphere(0.05, 8, 5), Vector3(0, h + 0.03, 0), Color("#FFD23F")),
		P(MeshKit.cylinder(0.14, 0.06, 12), Vector3(0, 0.03, 0), Color("#8E949C"))]
	_toy_node(p, pos)
	# banderín de un solo color (sin escudos ni emblemas) que ondea
	var piv := Node3D.new()
	piv.position = pos + Vector3(0, h - 0.25, 0)
	var pr := PrismMesh.new()
	pr.size = Vector3(0.42, 0.75, 0.02)
	var fm := MeshInstance3D.new()
	fm.mesh = Scenery.toy([P(pr, Vector3(0.375, 0, 0), c, Vector3.ONE, Vector3(0, 0, -90), MeshKit.MATTE)])
	piv.add_child(fm)
	_add(piv)
	_waves.append(piv)


func _barracks(pos: Vector3) -> void:
	var w := 2.6
	var d := 1.5
	var h := 0.95
	var body := _tex_box(Vector3(w, h, d), pos + Vector3(0, h * 0.5, 0), Scenery.tex("tablas", 1.0 / 0.9, 0.8, Color("#D9A86C")))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var p: Array = []
	var roof := PrismMesh.new()
	roof.size = Vector3(d + 0.35, 0.6, w + 0.3)
	p.append(P(roof, Vector3(0, h + 0.3, 0), Color("#B5523B"), Vector3.ONE, Vector3(0, 90, 0)))
	p.append(P(MeshKit.box(Vector3(0.44, 0.64, 0.05)), Vector3(0, 0.32, d * 0.5 + 0.02), Color("#6B4024"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.sphere(0.03, 6, 4), Vector3(0.14, 0.32, d * 0.5 + 0.06), Color("#FFD23F")))
	p.append(P(MeshKit.box(Vector3(0.7, 0.08, 0.3)), Vector3(0, 0.04, d * 0.5 + 0.15), Color("#9A9A92"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sx in [-0.85, 0.85]:
		p.append(P(MeshKit.box(Vector3(0.5, 0.38, 0.04)), Vector3(sx, 0.56, d * 0.5 + 0.01), Color("#FFFFFF")))
		p.append(P(MeshKit.box(Vector3(0.42, 0.3, 0.05)), Vector3(sx, 0.56, d * 0.5 + 0.02), Color("#9FD8FF")))
		p.append(P(MeshKit.box(Vector3(0.04, 0.3, 0.06)), Vector3(sx, 0.56, d * 0.5 + 0.03), Color("#FFFFFF")))
	# chimenea
	p.append(P(MeshKit.box(Vector3(0.22, 0.45, 0.22)), Vector3(0.8, h + 0.45, -0.25), Color("#C9673F")))
	_toy_node(p, pos)


func _tower(pos: Vector3) -> void:
	var p: Array = []
	var wood := Color("#8A5A34")
	var top := 1.5
	for sx in [-0.34, 0.34]:
		for sz in [-0.34, 0.34]:
			p.append(MeshKit.limb(Vector3(sx * 1.25, 0, sz * 1.25), Vector3(sx, top, sz), 0.045, wood, MeshKit.MATTE))
	for k in 2:
		var y0: float = 0.35 + k * 0.55
		for s in [-1.0, 1.0]:
			p.append(MeshKit.limb(Vector3(-0.38, y0, s * 0.38), Vector3(0.38, y0 + 0.4, s * 0.38), 0.025, wood.lightened(0.1), MeshKit.MATTE))
			p.append(MeshKit.limb(Vector3(s * 0.38, y0, -0.38), Vector3(s * 0.38, y0 + 0.4, 0.38), 0.025, wood.lightened(0.1), MeshKit.MATTE))
	p.append(P(MeshKit.box(Vector3(1.05, 0.08, 1.05)), Vector3(0, top, 0), Color("#A8723F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for s in [-1.0, 1.0]:
		p.append(P(MeshKit.box(Vector3(1.05, 0.3, 0.05)), Vector3(0, top + 0.18, s * 0.5), Color("#B98451"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(P(MeshKit.box(Vector3(0.05, 0.3, 1.05)), Vector3(s * 0.5, top + 0.18, 0), Color("#B98451"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(MeshKit.limb(Vector3(s * 0.48, top, 0.48), Vector3(s * 0.48, top + 0.62, 0.48), 0.03, wood, MeshKit.MATTE))
		p.append(MeshKit.limb(Vector3(s * 0.48, top, -0.48), Vector3(s * 0.48, top + 0.62, -0.48), 0.03, wood, MeshKit.MATTE))
	var roof := MeshKit.cylinder(0.82, 0.42, 4, 0.0)
	p.append(P(roof, Vector3(0, top + 0.83, 0), Color("#3D7A3A"), Vector3.ONE, Vector3(0, 45, 0)))
	# escalera
	for s in [-0.16, 0.16]:
		p.append(MeshKit.limb(Vector3(s, 0, 0.85), Vector3(s, top, 0.52), 0.02, wood, MeshKit.MATTE))
	for k in 6:
		var u: float = (k + 0.5) / 6.0
		p.append(MeshKit.limb(Vector3(-0.16, u * top, 0.85 - u * 0.33), Vector3(0.16, u * top, 0.85 - u * 0.33), 0.014, wood.lightened(0.2), MeshKit.MATTE))
	_toy_node(p, pos)
	# vigía que mira a un lado y a otro
	_soldier(pos + Vector3(0, top + 0.04, 0.1), PI, "lookout", 0.0, "")


func _range() -> void:
	# campo de tiro: tres dianas en la derecha y dos tiradores
	for k in 3:
		var p: Array = [P(MeshKit.box(Vector3(0.06, 0.5, 0.06)), Vector3(0, 0.25, 0), Color("#8A5A34"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
		var rings: Array = [[0.27, Color("#E8344E")], [0.2, Color("#FFFFFF")], [0.13, Color("#E8344E")], [0.06, Color("#FFD23F")]]
		for i in rings.size():
			p.append(P(MeshKit.cylinder(float(rings[i][0]), 0.03 + i * 0.008, 20), Vector3(-0.02 - i * 0.004, 0.62, 0), rings[i][1], Vector3.ONE, Vector3(0, 0, 90)))
		_toy_node(p, Vector3(4.15, 0, -0.15 + k * 0.7))
	for k in 2:
		_soldier(Vector3(2.45, 0.02, 0.2 + k * 0.7), -PI * 0.5, "shoot", k * 0.37, "")
	var sb: Array = []
	for k in 6:
		sb.append(MeshKit.ellip(Vector3(4.45, 0.08 + (k % 2) * 0.13, -0.45 + (k / 2) * 0.75), Vector3(0.12, 0.08, 0.24), Color("#CDB57E"), Vector3.ZERO, MeshKit.MATTE, 10))
	_toy_node(sb, Vector3.ZERO)


func _brick(p: Array, pos: Vector3, len_x: float, c: Color, along_z: bool) -> void:
	var sz := Vector3(len_x, 0.38, 0.3) if not along_z else Vector3(0.3, 0.38, len_x)
	p.append(P(MeshKit.box(sz), pos, c))
	var n: int = int(round(len_x / 0.3))
	for i in n:
		var o: float = -len_x * 0.5 + 0.15 + i * 0.3
		var sp := pos + (Vector3(o, 0.21, 0) if not along_z else Vector3(0, 0.21, o))
		p.append(P(MeshKit.cylinder(0.085, 0.05, 10), sp, c.lightened(0.06)))


func _walls() -> void:
	# muralla de piezas de construcción: dos hiladas atrás y a los lados, una delante con la puerta
	var p: Array = []
	var ci: int = 0
	for row in 2:
		var off: float = 0.3 * row
		# fondo y frente (a lo largo de X)
		var x: float = -WX + off
		while x < WX - 0.05:
			var ln: float = min(1.2, WX - x)
			_brick(p, Vector3(x + ln * 0.5, 0.19 + row * 0.38, WZ0), ln, BRICK_COLS[ci % 4], false)
			if row == 0 and (x + ln < -0.9 or x > 0.9):
				var l2: float = ln
				var x2: float = x
				if x2 < -0.9 and x2 + l2 > -0.9:
					l2 = -0.9 - x2
				if x2 < 0.9 and x2 + l2 > 0.9:
					l2 = x2 + l2 - 0.9
					x2 = 0.9
				_brick(p, Vector3(x2 + l2 * 0.5, 0.19, WZ1), l2, BRICK_COLS[(ci + 2) % 4], false)
			x += ln
			ci += 1
		# lados (a lo largo de Z)
		var z: float = WZ0 + 0.3 + off
		while z < WZ1 - 0.05:
			var lz: float = min(1.2, WZ1 - z)
			for sx in [-WX, WX]:
				_brick(p, Vector3(sx, 0.19 + row * 0.38, z + lz * 0.5), lz, BRICK_COLS[(ci + 1) % 4], true)
			z += lz
			ci += 1
	# postes de la puerta
	for sx in [-1.0, 1.0]:
		p.append(P(MeshKit.box(Vector3(0.36, 1.05, 0.36)), Vector3(sx * 1.05, 0.525, WZ1), Color("#FFFFFF")))
		p.append(P(MeshKit.cylinder(0.1, 0.06, 10), Vector3(sx * 1.05, 1.08, WZ1), Color("#FFFFFF")))
	p.append(P(MeshKit.box(Vector3(2.46, 0.24, 0.32)), Vector3(0, 1.17, WZ1), Color("#E8344E")))
	_toy_node(p, Vector3.ZERO)


func _garage(pos: Vector3) -> void:
	var p: Array = []
	var w := 1.55
	var d := 1.45
	var h := 0.8
	p.append(P(MeshKit.box(Vector3(w, h, 0.12)), Vector3(0, h * 0.5, -d * 0.5), Color("#FFD23F")))
	for sx in [-1.0, 1.0]:
		p.append(P(MeshKit.box(Vector3(0.12, h, d)), Vector3(sx * w * 0.5, h * 0.5, 0), Color("#FFD23F")))
	p.append(P(MeshKit.box(Vector3(w + 0.16, 0.12, d + 0.12)), Vector3(0, h + 0.06, 0), Color("#2FA8FF")))
	for k in 5:
		p.append(P(MeshKit.box(Vector3(w + 0.1, 0.03, 0.06)), Vector3(0, h - 0.03 - k * 0.04, d * 0.5 - 0.02), Color("#E8344E") if k % 2 == 0 else Color("#FFFFFF")))
	_toy_node(p, pos)
	# el tanque de juguete aparcado dentro (el especial de la armería)
	var tk: Dictionary = MeshKit.toy_tank()
	var tn := Node3D.new()
	tn.position = pos + Vector3(0, 0, 0.05)
	tn.rotation.y = PI
	tn.scale = Vector3.ONE * 0.4
	for k in ["hull", "turret"]:
		var mi := MeshInstance3D.new()
		mi.mesh = tk[k]
		if k == "turret":
			mi.position = Vector3(0, 0.87, 0)
		tn.add_child(mi)
	_add(tn)


func _infirmary(pos: Vector3) -> void:
	var p: Array = []
	p.append(P(MeshKit.box(Vector3(1.2, 0.8, 1.0)), Vector3(0, 0.4, 0), Color("#F4F4F0")))
	p.append(P(MeshKit.box(Vector3(1.32, 0.1, 1.12)), Vector3(0, 0.85, 0), Color("#7CC8FF")))
	p.append(P(MeshKit.box(Vector3(0.36, 0.55, 0.05)), Vector3(0, 0.275, 0.51), Color("#7CC8FF")))
	# letrero con una tirita (no una cruz: es un emblema protegido)
	p.append(P(MeshKit.capsule(0.09, 0.62), Vector3(0, 0.67, 0.53), Color("#F2C7A0"), Vector3(1, 1, 0.3), Vector3(0, 0, 90)))
	p.append(P(MeshKit.box(Vector3(0.18, 0.12, 0.04)), Vector3(0, 0.67, 0.56), Color("#E8B48A")))
	for k in 4:
		p.append(P(MeshKit.sphere(0.012, 5, 3), Vector3(-0.2 + (k % 2) * 0.4 + (k / 2) * 0.04 - 0.02, 0.67 + (k / 2) * 0.04 - 0.02, 0.565), Color("#C98A6A")))
	for sx in [-0.4, 0.4]:
		p.append(P(MeshKit.box(Vector3(0.24, 0.22, 0.05)), Vector3(sx, 0.45, 0.51), Color("#BFE6FF")))
	_toy_node(p, pos)


func _helipad(pos: Vector3) -> void:
	var p: Array = []
	p.append(P(MeshKit.cylinder(0.98, 0.05, 32), Vector3(0, 0.025, 0), Color("#4A4F57"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(0.88, 0.055, 32), Vector3(0, 0.026, 0), Color("#FFFFFF"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(0.82, 0.06, 32), Vector3(0, 0.027, 0), Color("#4A4F57"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sx in [-0.22, 0.22]:
		p.append(P(MeshKit.box(Vector3(0.09, 0.02, 0.62)), Vector3(sx, 0.065, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.box(Vector3(0.44, 0.02, 0.09)), Vector3(0, 0.065, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	_toy_node(p, pos, 0.0, false)
	# helicóptero de juguete con el rotor girando
	var heli := Node3D.new()
	heli.position = pos + Vector3(0.05, 0.07, 0.0)
	heli.rotation.y = deg_to_rad(-35.0)
	var b: Array = []
	var yel := Color("#FFC83A")
	b.append(MeshKit.ellip(Vector3(0, 0.33, 0), Vector3(0.36, 0.25, 0.25), yel, Vector3.ZERO, MeshKit.PLASTIC, 18))
	b.append(MeshKit.ellip(Vector3(0.18, 0.37, 0), Vector3(0.2, 0.17, 0.2), Color("#9FE3FF"), Vector3.ZERO, MeshKit.PLASTIC, 14))
	b.append(MeshKit.limb(Vector3(-0.25, 0.38, 0), Vector3(-0.95, 0.46, 0), 0.06, yel, MeshKit.PLASTIC))
	b.append(P(MeshKit.box(Vector3(0.16, 0.24, 0.04)), Vector3(-0.95, 0.56, 0), Color("#E8344E")))
	for sz in [-0.2, 0.2]:
		b.append(MeshKit.limb(Vector3(-0.28, 0.03, sz), Vector3(0.3, 0.03, sz), 0.022, Color("#3C424C"), MeshKit.PLASTIC))
		b.append(MeshKit.limb(Vector3(0.0, 0.03, sz), Vector3(0.0, 0.15, sz * 0.6), 0.018, Color("#3C424C"), MeshKit.PLASTIC))
	b.append(P(MeshKit.cylinder(0.04, 0.12, 8), Vector3(0, 0.62, 0), Color("#3C424C")))
	var bm := MeshInstance3D.new()
	bm.mesh = Scenery.toy(b)
	heli.add_child(bm)
	var rot := Node3D.new()
	rot.position = Vector3(0, 0.69, 0)
	var rm := MeshInstance3D.new()
	rm.mesh = Scenery.toy([P(MeshKit.box(Vector3(1.5, 0.02, 0.09)), Vector3.ZERO, Color("#3C424C")),
		P(MeshKit.box(Vector3(0.09, 0.02, 1.5)), Vector3.ZERO, Color("#3C424C"))])
	rot.add_child(rm)
	heli.add_child(rot)
	_spin.append([rot, 9.0])
	var tr := Node3D.new()
	tr.position = Vector3(-0.95, 0.56, 0.04)
	var trm := MeshInstance3D.new()
	trm.mesh = Scenery.toy([P(MeshKit.box(Vector3(0.3, 0.04, 0.01)), Vector3.ZERO, Color("#3C424C"))])
	tr.add_child(trm)
	tr.rotation.x = PI * 0.5
	heli.add_child(tr)
	_add(heli)


func _radar(pos: Vector3) -> void:
	var piv := Node3D.new()
	piv.position = pos
	var m := MeshInstance3D.new()
	m.mesh = Scenery.toy([P(MeshKit.cylinder(0.03, 0.35, 8), Vector3(0, 0.17, 0), Color("#B8BEC8")),
		P(MeshKit.cylinder(0.3, 0.12, 16, 0.06), Vector3(0, 0.42, 0.05), Color("#F4F4F0"), Vector3.ONE, Vector3(-65, 0, 0)),
		P(MeshKit.sphere(0.04, 8, 5), Vector3(0, 0.46, 0.18), Color("#E8344E"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])
	piv.add_child(m)
	_add(piv)
	_spin.append([piv, 1.6])


func _floodlight(pos: Vector3, side: float) -> void:
	var p: Array = [P(MeshKit.cylinder(0.035, 1.6, 8), Vector3(0, 0.8, 0), Color("#8E949C")),
		P(MeshKit.cylinder(0.16, 0.06, 12), Vector3(0, 0.03, 0), Color("#5A6068")),
		P(MeshKit.box(Vector3(0.32, 0.22, 0.16)), Vector3(0, 1.66, 0), Color("#3C424C"), Vector3.ONE, Vector3(-25, 0, 0)),
		P(MeshKit.box(Vector3(0.26, 0.16, 0.04)), Vector3(0, 1.62, -0.09), Color("#FFF4B0"), Vector3.ONE, Vector3(-25, 0, 0), MeshKit.GLOW)]
	_toy_node(p, pos, 180.0 + side * 25.0)


func _corner_tower(pos: Vector3) -> void:
	var p: Array = []
	var h := 1.45
	for k in 4:
		p.append(P(MeshKit.cylinder(0.5, h / 4.0, 20), Vector3(0, h / 8.0 + k * h / 4.0, 0), BRICK_COLS[k]))
	for k in 8:
		var a: float = k * TAU / 8.0
		p.append(P(MeshKit.box(Vector3(0.18, 0.2, 0.16)), Vector3(cos(a) * 0.42, h + 0.1, sin(a) * 0.42), Color("#FFFFFF"), Vector3.ONE, Vector3(0, -rad_to_deg(a), 0)))
	p.append(P(MeshKit.cylinder(0.42, 0.06, 20), Vector3(0, h + 0.01, 0), Color("#DDDDDD")))
	_toy_node(p, pos)
	_flag(pos + Vector3(0, h, 0), 0.75, [Color("#2FA8FF"), Color("#FF5FA2"), Color("#B6FF3B"), Color("#FFD23F")][int(pos.x > 0) * 2 + int(pos.z > 0)])


func _cannon(pos: Vector3) -> void:
	var p: Array = []
	p.append(MeshKit.limb(Vector3(0, 0.22, -0.2), Vector3(0, 0.3, 0.45), 0.09, Color("#2F3328"), MeshKit.PLASTIC))
	p.append(P(MeshKit.sphere(0.11, 10, 6), Vector3(0, 0.22, -0.24), Color("#2F3328")))
	p.append(P(MeshKit.box(Vector3(0.26, 0.12, 0.42)), Vector3(0, 0.12, -0.05), Color("#8A5A34"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sx in [-0.17, 0.17]:
		p.append(P(MeshKit.cylinder(0.14, 0.05, 14), Vector3(sx, 0.14, 0.02), Color("#6B4024"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	_toy_node(p, pos)


func _hq(pos: Vector3) -> void:
	var p: Array = []
	var w := 2.3
	var d := 1.15
	var h := 1.3
	p.append(P(MeshKit.box(Vector3(w, h, d)), Vector3(0, h * 0.5 + 0.18, 0), Color("#F3E6C8")))
	p.append(P(MeshKit.box(Vector3(w + 0.3, 0.12, d + 0.5)), Vector3(0, 0.06, 0.12), Color("#D8CBB0")))
	p.append(P(MeshKit.box(Vector3(w + 0.1, 0.1, d + 0.3)), Vector3(0, 0.15, 0.08), Color("#E4D8BE")))
	p.append(P(MeshKit.box(Vector3(w + 0.2, 0.12, d + 0.2)), Vector3(0, h + 0.24, 0.02), Color("#C9B98F")))
	var ped := PrismMesh.new()
	ped.size = Vector3(w + 0.1, 0.42, 0.2)
	p.append(P(ped, Vector3(0, h + 0.51, d * 0.5 + 0.02), Color("#E8344E")))
	for k in 4:
		var cx: float = -0.84 + k * 0.56
		p.append(P(MeshKit.cylinder(0.08, h - 0.05, 12), Vector3(cx, h * 0.5 + 0.2, d * 0.5 + 0.18), Color("#FFFFFF")))
	p.append(P(MeshKit.box(Vector3(0.5, 0.72, 0.05)), Vector3(0, 0.56, d * 0.5 + 0.01), Color("#6B4024"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for row in 2:
		for sx in [-0.86, -0.56, 0.56, 0.86]:
			p.append(P(MeshKit.box(Vector3(0.2, 0.26, 0.04)), Vector3(sx, 0.62 + row * 0.42, d * 0.5 + 0.01), Color("#9FD8FF")))
	for sx in [-0.28, 0.28]:
		p.append(P(MeshKit.box(Vector3(0.2, 0.26, 0.04)), Vector3(sx, 1.04, d * 0.5 + 0.01), Color("#9FD8FF")))
	_toy_node(p, pos)
	_flag(pos + Vector3(0, h + 0.3, -0.2), 1.3, Color("#FF8A1F"))


func _showcase(pos: Vector3) -> void:
	# vitrina de medallas (las de los ascensos), brillando
	var p: Array = [P(MeshKit.box(Vector3(0.6, 0.36, 0.34)), Vector3(0, 0.18, 0), Color("#8A5A34"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	var cols := [Color("#FFD23F"), Color("#D8DCE2"), Color("#E0905A")]
	for k in 3:
		p.append(P(MeshKit.cylinder(0.075, 0.03, 14), Vector3(-0.18 + k * 0.18, 0.47, 0.0), cols[k], Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
		p.append(P(MeshKit.box(Vector3(0.06, 0.12, 0.02)), Vector3(-0.18 + k * 0.18, 0.6, 0.0), [Color("#E8344E"), Color("#2FA8FF"), Color("#3FBF3F")][k]))
	_toy_node(p, pos)
	var g := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.62, 0.42, 0.36)
	g.mesh = gb
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.9, 1.0, 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.metallic_specular = 1.0
	g.material_override = gm
	g.position = pos + Vector3(0, 0.57, 0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(g)


func _garland() -> void:
	# guirnaldas de banderines de colores entre las torres (sin escudos)
	var p: Array = []
	var cols := [Color("#E8344E"), Color("#FFD23F"), Color("#2FA8FF"), Color("#3FBF3F"), Color("#FF5FA2")]
	for line in [[Vector3(-WX, 1.62, WZ0), Vector3(WX, 1.62, WZ0)], [Vector3(-WX, 1.62, WZ1), Vector3(-1.05, 1.15, WZ1)], [Vector3(1.05, 1.15, WZ1), Vector3(WX, 1.62, WZ1)]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var n: int = int(a.distance_to(b) / 0.32)
		for i in n:
			var u: float = (i + 0.5) / float(n)
			var q: Vector3 = a.lerp(b, u) - Vector3(0, sin(u * PI) * 0.35, 0)
			var tri := PrismMesh.new()
			tri.size = Vector3(0.2, 0.22, 0.01)
			p.append(P(tri, q - Vector3(0, 0.12, 0), cols[i % cols.size()], Vector3.ONE, Vector3(180, 0, 0), MeshKit.MATTE))
	_toy_node(p, Vector3.ZERO, 0.0, false)


# ------------------------------------------------------------ tropa

func _soldier(pos: Vector3, yaw: float, kind: String, ph: float, corps: String, rank: int = 0) -> Dictionary:
	var rig: Dictionary = MeshKit.toon_soldier_rig(rank, corps)
	var root: Node3D = rig["root"]
	root.position = pos
	root.rotation.y = yaw
	_add(root)
	_anims.append({"rig": rig, "kind": kind, "ph": ph, "yaw": yaw, "base": pos})
	_animate(_anims[_anims.size() - 1])
	return rig


func _troops(L: int) -> void:
	# los cuerpos de élite que tienes forman de cara, el que llevas puesto un paso por delante
	var line: Array = []
	for r in ranks:
		line.append(["", int(r) + 1])
	for c in corps_have:
		line.append([String(c), 0])
	if line.is_empty():
		line = [["", 0], ["", 0], ["", 0]]
	var n: int = line.size()
	var gap: float = min(0.52, 5.4 / max(n, 1))
	for i in n:
		var x: float = (i - (n - 1) * 0.5) * gap
		var ck: String = line[i][0]
		var z: float = -0.95 + (0.28 if ck != "" and ck == corps_worn else 0.0)
		var rig: Dictionary = _soldier(Vector3(x, 0.02, z), PI, "attention", i * 0.7, ck, int(line[i][1]))
		# los que forman, algo más grandes que el resto para que se distingan sus gorros
		(rig["root"] as Node3D).scale = Vector3.ONE * 1.25
	if L >= 5:
		for i in 7:
			_soldier(Vector3.ZERO, 0.0, "parade", i / 7.0, "")
	else:
		for i in 4:
			_soldier(Vector3(-1.05 + i * 0.7, 0.0, 0.42), PI * 0.5, "pushup", i * 0.8, "")


func _burst(pos: Vector3) -> void:
	var c: Color = [Color("#FFE23B"), Color("#FF5FA2"), Color("#2EE6C8"), Color("#2FA8FF"), Color("#B6FF3B")][randi() % 5]
	var mat := MeshKit.glow_mat(c, 5.0)
	for i in 22:
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = _spark_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = pos
		add_child(mi)
		_sparks.append({"n": mi, "v": d * randf_range(1.6, 2.6), "life": randf_range(0.9, 1.3)})
