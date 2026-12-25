class_name Cuartel
extends SubViewport
## Cuartel entre misiones (5 dic: Pablo aprobó la propuesta con «Adelante con el cuartel»).
## Una maqueta de base militar sobre un tablero en el suelo del cuarto, en 3D y en su propio
## mundo, que se ve en la parte de arriba de la pantalla del cuartel (hud.gd). Seis niveles: cada
## uno añade su parte de la base y los cuerpos de élite que tienes forman en el patio. Todo hecho
## por código a escala de soldadito (un soldadito mide unos 0,65), con las texturas de
## tools/gen_cuartel.py. Sin escudos, banderas ni emblemas reales: los banderines son de un color.

const LEVELS := [
	{"name": "CAMPAMENTO", "price": 0},
	{"name": "BARRACÓN", "price": 600},
	{"name": "BASE CERCADA", "price": 1200},
	{"name": "BASE CON HELIPUERTO", "price": 2000},
	{"name": "FORTALEZA", "price": 3000},
	{"name": "CUARTEL GENERAL", "price": 4500},
]
const MAX_LEVEL := 6
const FOV_W := 56.0          # campo de visión horizontal
const FIT_ASPECT := 1.45     # más apaisado que esto, se encaja por el alto

var level: int = 1
var corps_have: Array = []
var corps_worn: String = ""
var ranks: Array = []          # sargentos y capitanes de salida que forman (0 = sargento, 1 = capitán)

var lazy_build := false
var _fort: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _low_cut: bool = false   # gama baja con NORMALES: sin MSAA ni glow ni sombras, al 70 % de resolución
var _t: float = 0.0
var _since: int = 0            # nivel al que pertenecen las piezas que se están montando
var _pop: int = 0              # nivel recién comprado: sus piezas aparecen creciendo
var _new: Array = []
var _anims: Array = []         # soldados que se mueven
var _spin: Array = []          # [nodo, velocidad] que giran sobre Y (rotor, radar)
var _waves: Array = []         # banderines que ondean
var _flames: Array = []        # [llamas, material del resplandor] de la hoguera
var _sparks: Array = []        # chispas de los fuegos artificiales
var _spark_mesh: SphereMesh
var _rocket_cd: float = 0.0
# 5 dic (Pablo: «un pequeño vuelo de cámara de un par de segundos hasta llegar a esa altura del
# cuartel», soldados marchando, el helicóptero y los tiradores disparando a las dianas)
const INTRO_TIME := 2.4
var _intro_t: float = INTRO_TIME   # tiempo desde que se abre el cuartel (vuelo de cámara)
var _heli: Node3D = null           # helicóptero: despega, vuela un rato y aterriza
var _heli_rotor: Array = []        # su entrada en _spin, para cambiar la velocidad del rotor
var _targets: Array = []           # dianas del campo de tiro: [nodo, tiempo desde el último impacto]
var _fx: Array = []                # fogonazos, trazadoras, chispas y humo: {n, life, v, k}
var _smoke_at: Vector3 = Vector3.INF
var _smoke_cd: float = 0.0
var _route: PackedVector3Array = PackedVector3Array()   # recorrido de la marcha (cerrado)
var _route_len: PackedFloat32Array = PackedFloat32Array()
var _fx_mats: Dictionary = {}
var _flash_mesh: SphereMesh = MeshKit.sphere(0.075, 8, 5)
var _tracer_mesh: BoxMesh = MeshKit.box(Vector3(0.028, 0.028, 0.32))
var _puff_mesh: SphereMesh = MeshKit.sphere(0.07, 10, 6)


func _init() -> void:
	own_world_3d = true
	transparent_bg = false
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(720, 420)
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	if not lazy_build:
		_ensure_built()


func _ensure_built() -> void:
	if _env != null:
		return
	_build_world()
	rebuild()


## Lo llama la interfaz al enseñar u ocultar el cuartel: solo se dibuja mientras se ve.
func set_active(on: bool) -> void:
	if on:
		_ensure_built()
	if on and render_target_update_mode == SubViewport.UPDATE_DISABLED:
		_intro_t = 0.0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func set_quality(high: bool, low_cut: bool = false) -> void:
	_low_cut = low_cut
	msaa_3d = Viewport.MSAA_DISABLED if low_cut else (Viewport.MSAA_4X if high else Viewport.MSAA_2X)
	if _env:
		_env.glow_enabled = not low_cut
	if _sun:
		_sun.shadow_enabled = not low_cut


## Factor de resolución del SubViewport (hud.gd lo multiplica por los píxeles reales).
func render_scale() -> float:
	return 0.7 if _low_cut else 1.0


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
	env.glow_enabled = not _low_cut
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -32, 0)
	_sun.light_color = Color(1.0, 0.93, 0.82)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = not _low_cut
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
	floor_mi.position.y = -0.18
	add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = Vector3(60, 3.6, 0.3)
	wall.mesh = wb
	wall.material_override = Scenery.tex("friso", 1.0 / 5.4, 0.75)
	wall.position = Vector3(0, 1.62, -5.6)
	add_child(wall)
	var paper := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(60, 14, 0.3)
	paper.mesh = pb
	paper.material_override = Scenery.tex("papel_infantil", 1.0 / 10.0, 0.92)
	paper.position = Vector3(0, 10.42, -5.65)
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
	# vaivén lento alrededor de la base para que se note que es 3D; desde bastante arriba, como
	# una foto aérea, y lo bastante lejos para que quepan las torres de las esquinas de delante
	var yaw: float = sin(_t * 0.25) * 0.09
	var target := Vector3(0, 0.2, -0.3)
	var dist: float = 12.34
	var elev: float = 0.866       # unos 50 grados
	if _intro_t < INTRO_TIME:
		# al entrar: arranca a ras de suelo delante de la puerta, por la derecha, y sube girando
		# hasta la vista aérea (suave al salir y al llegar)
		var u: float = clampf(_intro_t / INTRO_TIME, 0.0, 1.0)
		var e: float = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
		target = Vector3(0, 0.4, 1.5).lerp(target, e)
		dist = lerpf(4.2, dist, e)
		elev = lerpf(0.3, elev, e)
		yaw = lerpf(0.85, yaw, e)
	var off := Vector3(0, sin(elev), cos(elev)).rotated(Vector3.UP, yaw) * dist
	_cam.look_at_from_position(target + off, target, Vector3.UP)


func _process(delta: float) -> void:
	if render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_t += delta
	_intro_t += delta
	_place_cam()
	_step_heli()
	_step_fx(delta)
	for s in _spin:
		(s[0] as Node3D).rotate_y(float(s[1]) * delta)
	for i in _waves.size():
		var w: Node3D = _waves[i]
		w.rotation.y = sin(_t * 3.0 + i * 1.7) * 0.35
	for f in _flames:
		var fl: Node3D = f[0]
		var k: float = 1.0 + sin(_t * 17.0) * 0.08 + sin(_t * 29.0 + 1.0) * 0.06
		fl.scale = Vector3(1.0, k * 1.1, 1.0)
		(f[1] as StandardMaterial3D).albedo_color = Color(1, 1, 1, clampf(0.75 + (k - 1.0) * 2.5, 0.0, 1.0))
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
		"shoot":
			# tiradores del campo de tiro: cada culatazo es un disparo con fogonazo y trazadora
			var u: float = fmod(_t * 0.55 + ph, 1.0)
			ToonPoses.pose(rig, "soldado", "shoot", u)
			var k: float = fmod(u * 2.0, 1.0)
			if k < float(a.get("k", 1.0)):
				_fire(root)
			a["k"] = k
		"march":
			# en columna por el borde del patio, con el paso marcado
			if _route_len.is_empty():
				return
			var total: float = _route_len[_route_len.size() - 1]
			var d: float = fposmod(_t * 0.42 - ph, total)
			var i: int = _route_len.bsearch(d)
			i = clampi(i, 1, _route.size() - 1)
			var a0: Vector3 = _route[i - 1]
			var a1: Vector3 = _route[i]
			var seg: float = maxf(_route_len[i] - _route_len[i - 1], 0.001)
			var q: Vector3 = a0.lerp(a1, (d - _route_len[i - 1]) / seg)
			var dir: Vector3 = (a1 - a0).normalized()
			var side := Vector3(-dir.z, 0, dir.x)
			root.position = q + side * float(a.get("file", 0.0)) + Vector3(0, 0.02, 0)
			root.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
			ToonPoses.pose(rig, "soldado", "run", fmod(_t * 1.05, 1.0))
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
	_targets.clear()
	_fx.clear()
	_heli = null
	_heli_rotor = []
	_smoke_at = Vector3.INF
	_new.clear()
	var L: int = level
	# 5 dic (Pablo: «extremadamente simple y muy alejado del resto del juego; hay que darle
	# textura, complejidad y más parecido a una vista aérea de un cuartel de verdad»): maqueta de
	# una base militar sobre un tablero en el suelo del cuarto, con texturas como las de los
	# escenarios (tools/gen_cuartel.py). Cada nivel añade su parte de la base.
	_since = 1
	_board(L)
	_trees()
	_crates(Vector3(-1.75, 0, 2.3))
	_drums(Vector3(4.45, 0, -1.55), 3)
	if L <= 4:
		_jeep(Vector3(1.75, 0, 2.15), -25.0)
	if L <= 2:
		_tent(Vector3(2.9, 0, -2.5), Color("#7E8452"))
		_sandbags()
		_campfire(Vector3(-3.3, 0, 1.25))
		# tiendas individuales en fila al otro lado del fuego
		for k in 3:
			_pup_tent(Vector3(-4.25 + k * 0.72, 0, -0.85), 0.0)
	if L <= 1:
		_tent(Vector3(-2.9, 0, -2.5), Color("#8A845A"))
		_mess(Vector3(3.55, 0, 0.55))
	if L < 6:
		_flag(Vector3(0, 0, -2.75), 2.2, Color("#FF8A1F"))
	_since = 2
	if L >= 2:
		_barracks(Vector3(-2.9, 0, -2.8))
		_watchtower(Vector3(-4.6, 0, 2.42), false)
		_range()
		_truck(Vector3(3.4, 0, -0.85), 0.0)
	_since = 3
	if L >= 3:
		_barracks(Vector3(2.9, 0, -2.8))
		_fence(L)
		_booth(Vector3(-1.0, 0, 2.38))
		if L < 5:
			_truck(Vector3(4.3, 0, -0.85), 0.0)
		_jersey(Vector3(-0.95, 0, 2.9))
		_jersey(Vector3(0.95, 0, 2.9))
		if L == 3:
			# la pista de obstáculos ocupa el lado izquierdo hasta que llegan el hangar y el helipuerto
			_obstacles(Vector3(-3.65, 0, 0.3))
	_since = 4
	if L >= 4:
		_hangar(Vector3(-3.75, 0, -0.85))
		_helipad(Vector3(-3.55, 0.016, 1.3), 0.78)
		_radar(Vector3(-3.75, 0.88, -1.2))
		for lp in [Vector3(-2.42, 0, 1.85), Vector3(2.42, 0, 1.85), Vector3(-2.42, 0, -1.85), Vector3(2.42, 0, -1.85)]:
			_lamp(lp)
		_jeep(Vector3(-2.12, 0, 1.0), 165.0)
	_since = 5
	if L >= 5:
		_watchtower(Vector3(4.6, 0, 2.42), true)
		_watchtower(Vector3(-4.6, 0, -3.6), true)
		_watchtower(Vector3(4.6, 0, -3.6), true)
		_concertina(Vector3(-4.2, 0, 2.86), Vector3(-1.3, 0, 2.86))
		_concertina(Vector3(1.3, 0, 2.86), Vector3(4.2, 0, 2.86))
		_bunker(Vector3(1.75, 0, 2.2))
		_tank_net(Vector3(4.3, 0, -0.62))
	_since = 6
	if L >= 6:
		_hq(Vector3(0, 0, -2.85))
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


static func B(sz: Vector3, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.MATTE) -> Dictionary:
	return MeshKit.part(MeshKit.box(sz), pos, c, Vector3.ONE, rot, kind)


# ------------------------------------------------------------ materiales

const CONCRETE := Color("#CDBE96")
const OLIVE := Color("#56603A")
const DARK := Color("#2B2E2A")
const GLASS := Color("#2C4257")
const FRAME := Color("#E9E6DC")
var _mats: Dictionary = {}


func _tm(name: String, per_m: float, rough: float = 0.85, tint: Color = Color.WHITE) -> StandardMaterial3D:
	return Scenery.tex(name, per_m, rough, tint)


## Malla y red con huecos (recorte por transparencia, las dos caras)
func _alpha_mat(name: String, per_m: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "a_%s_%s" % [name, per_m]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/%s.png" % name)
		m.albedo_color = tint
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.35
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * per_m
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.6
		_mats[key] = m
	return _mats[key]


## Arpillera de los sacos terreros: textura y, encima, el tono de cada saco (color del vértice)
func _bag_mat() -> StandardMaterial3D:
	if not _mats.has("bag"):
		var m: StandardMaterial3D = _tm("arpillera", 1.0 / 0.32, 0.95).duplicate()
		m.vertex_color_use_as_albedo = true
		m.uv1_world_triplanar = false
		_mats["bag"] = m
	return _mats["bag"]


func _bag_node(parts: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.merge([[parts, MeshKit.MATTE, _bag_mat()]])
	_add(mi)
	return mi


## Hilera de sacos terreros de a a b, `rows` de alto y al tresbolillo
func _bag_row(p: Array, a: Vector3, b: Vector3, rows: int, size: float = 1.0) -> void:
	var d: Vector3 = b - a
	var n: int = maxi(1, int(round(d.length() / (0.29 * size))))
	var yaw: float = rad_to_deg(atan2(-d.z, d.x))
	for r in rows:
		var odd: bool = r % 2 == 1
		for i in n - (1 if odd else 0):
			var u: float = (float(i) + (1.0 if odd else 0.5)) / float(n)
			var c: Vector3 = a.lerp(b, u) + Vector3(0, (0.06 + r * 0.1) * size, 0)
			var tone: float = 0.86 + 0.24 * fposmod(sin(float(i * 7 + r * 13) + a.x * 3.1) * 437.58, 1.0)
			p.append(MeshKit.ellip(c, Vector3(0.155, 0.062, 0.1) * size, Color(tone, tone * 0.97, tone * 0.9),
				Vector3(0, yaw + (fposmod(float(i * 31 + r), 7.0) - 3.0) * 2.0, 0), MeshKit.MATTE, 10))


## Ventana en una fachada que mira a +Z: marco, cristal oscuro con reflejo, travesaño y alféizar
func _win(p: Array, c: Vector3, w: float, h: float) -> void:
	p.append(B(Vector3(w + 0.05, h + 0.05, 0.02), c, FRAME))
	p.append(B(Vector3(w, h, 0.03), c + Vector3(0, 0, 0.005), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(B(Vector3(w * 0.32, h * 0.55, 0.032), c + Vector3(-w * 0.22, h * 0.12, 0.006), Color("#7C9AB4"), Vector3.ZERO, MeshKit.PLASTIC))
	p.append(B(Vector3(0.014, h, 0.036), c + Vector3(0, 0, 0.008), FRAME))
	p.append(B(Vector3(w, 0.014, 0.036), c + Vector3(0, h * 0.18, 0.008), FRAME))
	p.append(B(Vector3(w + 0.09, 0.022, 0.06), c + Vector3(0, -h * 0.5 - 0.03, 0.02), Color("#B5AE9C")))


## Rueda tumbada de lado (eje X) con su llanta
func _wheel(p: Array, c: Vector3, r: float, w: float) -> void:
	p.append(P(MeshKit.cylinder(r, w, 14), c, Color("#232526"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(r * 0.55, w + 0.01, 10), c, Color("#4B5232"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(r * 0.18, w + 0.02, 8), c, Color("#8E949C"), Vector3.ONE, Vector3(0, 0, 90)))


# ------------------------------------------------------------ suelo

func _board(L: int) -> void:
	# tablero de la maqueta: madera pintada de verde oscuro, con el césped encima
	var bd := _tex_box(Vector3(10.3, 0.18, 7.1), Vector3(0, -0.09, -0.48), _tm("tablas", 1.0 / 0.7, 0.8, Color("#4A5634")), _fort)
	bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gr := _tex_box(Vector3(10.1, 0.01, 6.9), Vector3(0, -0.005, -0.48), _tm("cesped", 1.0 / 1.1, 0.95, Color("#C8D8A8")), _fort)
	gr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# placa de latón en el canto de delante
	_fort.add_child(_static_toy([B(Vector3(1.1, 0.09, 0.02), Vector3(0, -0.09, 3.08), Color("#C9A44A"), Vector3.ZERO, MeshKit.PLASTIC),
		B(Vector3(1.0, 0.06, 0.022), Vector3(0, -0.09, 3.085), Color("#B08A34"), Vector3.ZERO, MeshKit.PLASTIC)]))
	var asphalt: Material = _tm("asfalto", 1.0 / 1.3, 0.9, Color("#B9B9B9"))
	var dirt: Material = _tm("tierra", 1.0 / 1.0, 0.95)
	var gravel: Material = _tm("grava", 1.0 / 0.55, 0.95)
	var lines: Array = []
	if L >= 3:
		# patio de armas asfaltado con bordillo y marcas blancas, y el camino de la entrada
		_flat(Vector3(4.6, 0.012, 3.5), Vector3(0, 0.006, 0.0), asphalt)
		_flat(Vector3(1.1, 0.012, 1.32), Vector3(0, 0.006, 2.4), asphalt)
		var curb: Material = _tm("hormigon", 1.0 / 0.8, 0.9, Color("#D8D4C8"))
		for s in [-1.0, 1.0]:
			_flat(Vector3(4.7, 0.035, 0.05), Vector3(0, 0.017, s * 1.775), curb)
			_flat(Vector3(0.05, 0.035, 3.5), Vector3(s * 2.325, 0.017, 0.0), curb)
			_flat(Vector3(0.05, 0.035, 1.25), Vector3(s * 0.575, 0.017, 2.42), curb)
		var wl := Color("#F2F0E8")
		for s in [-1.0, 1.0]:
			lines.append(B(Vector3(4.3, 0.004, 0.035), Vector3(0, 0.013, s * 1.6), wl))
			lines.append(B(Vector3(0.035, 0.004, 3.2), Vector3(s * 2.15, 0.013, 0.0), wl))
		# marcas de formación: una cruz por puesto en la fila de delante del edificio
		for i in 9:
			var x: float = -2.0 + i * 0.5
			lines.append(B(Vector3(0.14, 0.004, 0.025), Vector3(x, 0.013, -0.62), wl))
			lines.append(B(Vector3(0.025, 0.004, 0.14), Vector3(x, 0.013, -0.62), wl))
		# círculo del centro (anillo de segmentos)
		for i in 24:
			var a: float = i * TAU / 24.0
			lines.append(B(Vector3(0.13, 0.004, 0.03), Vector3(cos(a) * 0.62, 0.013, 0.55 + sin(a) * 0.62), wl, Vector3(0, -rad_to_deg(a) + 90.0, 0)))
		# línea discontinua del camino y línea de parada en la barrera
		for i in 4:
			lines.append(B(Vector3(0.03, 0.004, 0.16), Vector3(0, 0.013, 1.95 + i * 0.28), wl))
		lines.append(B(Vector3(1.0, 0.004, 0.05), Vector3(0, 0.013, 2.2), wl))
		# parque de vehículos: asfalto con plazas pintadas
		_flat(Vector3(1.8, 0.012, 2.65), Vector3(3.85, 0.007, -0.58), asphalt)
		for i in 3:
			lines.append(B(Vector3(0.03, 0.004, 1.9), Vector3(2.98 + i * 0.88, 0.014, -0.9), Color("#F2D23C")))
		# manchas de aceite
		for q in [Vector3(3.4, 0.0135, -0.5), Vector3(4.25, 0.0135, -1.2), Vector3(0.2, 0.0135, 2.6)]:
			lines.append(P(MeshKit.cylinder(0.12, 0.002, 12), q, Color("#3A3A3A"), Vector3(1.0, 1.0, 0.7)))
	else:
		# campamento: explanada de tierra pisada y un camino de tierra hasta la entrada
		_flat(Vector3(4.6, 0.012, 3.5), Vector3(0, 0.006, 0.0), dirt)
		_flat(Vector3(1.0, 0.012, 1.32), Vector3(0, 0.006, 2.4), dirt)
	if L >= 2:
		# caminos de grava: por detrás, junto a los barracones, y por los dos lados del patio
		_flat(Vector3(9.0, 0.01, 0.36), Vector3(0, 0.005, -2.08), gravel)
		for s in [-1.0, 1.0]:
			_flat(Vector3(0.4, 0.01, 4.3), Vector3(s * 2.6, 0.005, 0.1), gravel)
	if not lines.is_empty():
		_fort.add_child(_static_toy(lines, false))


func _flat(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := _tex_box(sz, pos, mat, _fort)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _static_toy(parts: Array, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Scenery.toy(parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Árboles de copa redonda detrás de la valla del fondo
func _trees() -> void:
	var p: Array = []
	var greens := [Color("#3F7A35"), Color("#4E8C3E"), Color("#356B2E"), Color("#5A9446")]
	for i in 8:
		var x: float = -4.55 + i * 1.3 + sin(i * 2.3) * 0.15
		var z: float = -3.86 + cos(i * 1.7) * 0.06
		var h: float = 0.42 + 0.12 * fposmod(i * 0.37, 1.0)
		p.append(P(MeshKit.cylinder(0.05, h, 8), Vector3(x, h * 0.5, z), Color("#6B4A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		for k in 4:
			var a: float = k * 2.1 + i
			var r: float = 0.3 - k * 0.03
			p.append(MeshKit.ellip(Vector3(x + cos(a) * 0.17, h + 0.22 + k * 0.1, z + sin(a) * 0.12), Vector3(r, r * 0.9, r), greens[(i + k) % 4], Vector3.ZERO, MeshKit.MATTE, 14))
	_toy_node(p, Vector3.ZERO)


# ------------------------------------------------------------ edificios

func _barracks(pos: Vector3) -> void:
	var w := 2.5
	var d := 0.95
	var h := 0.6
	var wall := _tex_box(Vector3(w, h, d), pos + Vector3(0, h * 0.5, 0), _tm("hormigon", 1.0 / 1.1, 0.9, CONCRETE))
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_tex_box(Vector3(w + 0.05, 0.09, d + 0.05), pos + Vector3(0, 0.045, 0), _tm("hormigon", 1.0 / 1.1, 0.9, Color("#8E8A7E")))
	# tejado de chapa ondulada a dos aguas
	var roof := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(d + 0.26, 0.34, w + 0.18)
	roof.mesh = pr
	roof.rotation_degrees.y = 90.0
	roof.position = pos + Vector3(0, h + 0.17, 0)
	roof.material_override = _tm("chapa", 1.0 / 0.75, 0.55, Color("#7C875A"))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(roof)
	var p: Array = []
	var fz: float = d * 0.5 + 0.01
	for k in 6:
		var x: float = -1.05 + k * 0.42
		if k == 1 or k == 4:
			# puertas con tejadillo, escalón y luz
			p.append(B(Vector3(0.22, 0.38, 0.03), Vector3(x, 0.27, fz), Color("#4A5230")))
			p.append(B(Vector3(0.025, 0.025, 0.04), Vector3(x + 0.07, 0.27, fz + 0.01), Color("#C9A44A"), Vector3.ZERO, MeshKit.PLASTIC))
			p.append(B(Vector3(0.34, 0.03, 0.18), Vector3(x, 0.5, fz + 0.08), Color("#3E4530")))
			p.append(B(Vector3(0.36, 0.06, 0.16), Vector3(x, 0.03, fz + 0.08), Color("#A8A396")))
			p.append(B(Vector3(0.05, 0.03, 0.03), Vector3(x, 0.47, fz + 0.03), Color("#FFF2B0"), Vector3.ZERO, MeshKit.GLOW))
			# letrero encima de la puerta (sin letras)
			p.append(B(Vector3(0.24, 0.06, 0.02), Vector3(x, 0.55, fz + 0.005), Color("#2F4A2A")))
		else:
			_win(p, Vector3(x, 0.36, fz), 0.22, 0.2)
	# canalón, bajantes, aire acondicionado, extintor y un banco
	p.append(B(Vector3(w + 0.16, 0.03, 0.04), Vector3(0, h + 0.02, d * 0.5 + 0.13), Color("#6E7568")))
	for sx in [-1.0, 1.0]:
		p.append(B(Vector3(0.03, h, 0.03), Vector3(sx * (w * 0.5 + 0.02), h * 0.5, d * 0.5 + 0.1), Color("#6E7568")))
	p.append(B(Vector3(0.2, 0.16, 0.14), Vector3(w * 0.5 + 0.1, 0.12, 0.0), Color("#D8D8D0")))
	p.append(P(MeshKit.cylinder(0.055, 0.005, 12), Vector3(w * 0.5 + 0.201, 0.12, 0.0), Color("#5A5E62"), Vector3.ONE, Vector3(0, 0, 90)))
	p.append(P(MeshKit.cylinder(0.025, 0.1, 8), Vector3(-0.42, 0.1, fz + 0.03), Color("#D8262E"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(B(Vector3(0.36, 0.03, 0.1), Vector3(0.21, 0.12, fz + 0.2), Color("#8A5A34")))
	for sx in [-0.15, 0.15]:
		p.append(B(Vector3(0.03, 0.1, 0.08), Vector3(0.21 + sx, 0.05, fz + 0.2), Color("#3C3C3C")))
	_toy_node(p, pos)


## Nave de medio cilindro de chapa (la chapa va girada: las ondas dan la vuelta al arco)
func _hangar(pos: Vector3) -> void:
	var r := 0.9
	var ln := 1.9
	if not _mats.has("hangar"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/chapa_t.png")
		m.albedo_color = Color("#A3A99A")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/tex/chapa_t_n.png")
		m.uv1_scale = Vector3(6.0, 2.0, 1.0)
		m.roughness = 0.5
		m.metallic = 0.25
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["hangar"] = m
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = ln
	cm.radial_segments = 40
	cm.rings = 1
	mi.mesh = cm
	mi.rotation_degrees.x = 90.0
	mi.position = pos
	mi.material_override = _mats["hangar"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(mi)
	var p: Array = []
	var fz: float = ln * 0.5 + 0.005
	# fachada de delante: portón oscuro con marco a rayas amarillas y negras, y un ventanuco
	p.append(B(Vector3(1.12, 0.66, 0.02), Vector3(0, 0.33, fz), Color("#1E2124")))
	p.append(B(Vector3(1.1, 0.02, 0.03), Vector3(0, 0.45, fz + 0.005), Color("#3A3E42")))
	for k in 9:
		var x: float = -0.56 + k * 0.14
		p.append(B(Vector3(0.07, 0.05, 0.03), Vector3(x, 0.685, fz + 0.005), Color("#F2C230") if k % 2 == 0 else Color("#222222")))
	for sx in [-1.0, 1.0]:
		for k in 5:
			p.append(B(Vector3(0.05, 0.07, 0.03), Vector3(sx * 0.585, 0.05 + k * 0.14, fz + 0.005), Color("#F2C230") if k % 2 == 0 else Color("#222222")))
	p.append(B(Vector3(0.36, 0.08, 0.02), Vector3(0, 0.79, fz), Color("#2F4A2A")))
	# nervios de la nave
	for k in 5:
		var z: float = -ln * 0.5 + 0.1 + k * (ln - 0.2) / 4.0
		var tm := TorusMesh.new()
		tm.inner_radius = r - 0.005
		tm.outer_radius = r + 0.025
		tm.rings = 32
		tm.ring_segments = 4
		p.append(P(tm, Vector3(0, 0, z), Color("#8C9286"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	# ojos de buey en el costado que mira al patio
	for k in 3:
		var z2: float = -0.55 + k * 0.5
		p.append(P(MeshKit.cylinder(0.06, 0.02, 12), Vector3(r * 0.74 + 0.01, r * 0.67, z2), GLASS, Vector3.ONE, Vector3(0, 0, 48), MeshKit.PLASTIC))
	_toy_node(p, pos)


func _booth(pos: Vector3) -> void:
	_tex_box(Vector3(0.5, 0.5, 0.48), pos + Vector3(0, 0.26, 0), _tm("hormigon", 1.0 / 0.8, 0.9, Color("#E0DCCF")))
	var p: Array = []
	p.append(B(Vector3(0.66, 0.05, 0.64), Vector3(0, 0.535, 0), Color("#3E4530")))
	p.append(B(Vector3(0.5, 0.06, 0.02), Vector3(0, 0.505, 0.33), Color("#C9262E")))
	for s in [-1.0, 1.0]:
		p.append(B(Vector3(0.38, 0.2, 0.02), Vector3(0, 0.36, s * 0.245), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(B(Vector3(0.02, 0.2, 0.34), Vector3(s * 0.255, 0.36, 0), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
	# barrera a rayas rojas y blancas que corta el camino
	p.append(B(Vector3(0.07, 0.32, 0.07), Vector3(0.36, 0.16, 0.1), Color("#5A5E62")))
	p.append(B(Vector3(0.12, 0.1, 0.1), Vector3(0.36, 0.3, 0.1), Color("#C9262E")))
	for k in 8:
		p.append(B(Vector3(0.16, 0.035, 0.035), Vector3(0.48 + k * 0.155, 0.3, 0.1), Color("#E8344E") if k % 2 == 0 else Color("#FFFFFF"), Vector3.ZERO, MeshKit.PLASTIC))
	# señal de alto (disco rojo liso) en su poste
	p.append(P(MeshKit.cylinder(0.012, 0.5, 6), Vector3(-0.35, 0.25, 0.3), Color("#8E949C")))
	p.append(P(MeshKit.cylinder(0.09, 0.012, 16), Vector3(-0.35, 0.5, 0.31), Color("#D8262E"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.PLASTIC))
	_toy_node(p, pos)


func _jersey(pos: Vector3) -> void:
	var p: Array = []
	for k in 2:
		var x: float = (k - 0.5) * 0.52
		p.append(B(Vector3(0.48, 0.06, 0.18), Vector3(x, 0.03, 0), Color("#B9B5A8")))
		p.append(B(Vector3(0.48, 0.14, 0.08), Vector3(x, 0.13, 0), Color("#C4C0B4")))
		p.append(B(Vector3(0.12, 0.05, 0.085), Vector3(x - 0.12, 0.17, 0), Color("#E8344E")))
		p.append(B(Vector3(0.12, 0.05, 0.085), Vector3(x + 0.12, 0.17, 0), Color("#FFFFFF")))
	_toy_node(p, pos)


func _hq(pos: Vector3) -> void:
	var w := 2.3
	var d := 1.0
	var h := 1.0
	var wall := _tex_box(Vector3(w, h, d), pos + Vector3(0, h * 0.5 + 0.08, 0), _tm("hormigon", 1.0 / 1.2, 0.9, Color("#E6DCC0")))
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_tex_box(Vector3(w + 0.1, 0.1, d + 0.1), pos + Vector3(0, 0.05, 0), _tm("hormigon", 1.0 / 1.2, 0.9, Color("#9C978A")))
	_tex_box(Vector3(w + 0.1, 0.07, d + 0.1), pos + Vector3(0, h + 0.115, 0), _tm("hormigon", 1.0 / 1.2, 0.9, Color("#BDB6A4")))
	var tower := _tex_box(Vector3(0.72, h + 0.3, 0.34), pos + Vector3(0, (h + 0.3) * 0.5 + 0.08, d * 0.5 + 0.12), _tm("hormigon", 1.0 / 1.2, 0.9, Color("#D6C9A8")))
	tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var p: Array = []
	var fz: float = d * 0.5 + 0.01
	for row in 2:
		for x in [-1.0, -0.76, -0.52, 0.52, 0.76, 1.0]:
			_win(p, Vector3(x, 0.38 + row * 0.4, fz), 0.16, 0.22)
	# torre de la entrada: ventanal alto, pórtico con dos pilares, puertas de cristal y escalones
	var tz: float = d * 0.5 + 0.3
	p.append(B(Vector3(0.4, 0.5, 0.02), Vector3(0, 0.9, tz), FRAME))
	p.append(B(Vector3(0.36, 0.46, 0.025), Vector3(0, 0.9, tz + 0.004), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
	for k in 3:
		p.append(B(Vector3(0.36, 0.012, 0.03), Vector3(0, 0.75 + k * 0.15, tz + 0.006), FRAME))
	p.append(B(Vector3(0.9, 0.05, 0.42), Vector3(0, 0.56, tz + 0.2), Color("#BDB6A4")))
	for sx in [-0.38, 0.38]:
		p.append(B(Vector3(0.06, 0.48, 0.06), Vector3(sx, 0.3, tz + 0.36), Color("#E6DCC0")))
	p.append(B(Vector3(0.36, 0.4, 0.02), Vector3(0, 0.3, tz + 0.003), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(B(Vector3(0.012, 0.4, 0.025), Vector3(0, 0.3, tz + 0.006), FRAME))
	for k in 3:
		p.append(B(Vector3(0.7 - k * 0.08, 0.035, 0.12), Vector3(0, 0.0175 + k * 0.035, tz + 0.5 - k * 0.08), Color("#C9C3B2")))
	p.append(B(Vector3(0.5, 0.09, 0.02), Vector3(0, 1.28, tz), Color("#2F4A2A")))
	for k in 3:
		p.append(B(Vector3(0.09, 0.05, 0.01), Vector3(-0.15 + k * 0.15, 1.28, tz + 0.012), Color("#C9A44A"), Vector3.ZERO, MeshKit.PLASTIC))
	# pretil y cosas del tejado: aire acondicionado, depósito, parabólica y antena con luz roja
	var ry: float = h + 0.15
	for s in [-1.0, 1.0]:
		p.append(B(Vector3(w + 0.1, 0.06, 0.04), Vector3(0, ry + 0.03, s * (d * 0.5 + 0.03)), Color("#BDB6A4")))
		p.append(B(Vector3(0.04, 0.06, d + 0.1), Vector3(s * (w * 0.5 + 0.03), ry + 0.03, 0), Color("#BDB6A4")))
	for k in 3:
		p.append(B(Vector3(0.22, 0.12, 0.16), Vector3(-0.85 + k * 0.3, ry + 0.06, -0.2), Color("#D8D8D0")))
		p.append(P(MeshKit.cylinder(0.05, 0.005, 12), Vector3(-0.85 + k * 0.3, ry + 0.121, -0.2), Color("#5A5E62")))
	p.append(P(MeshKit.cylinder(0.14, 0.26, 16), Vector3(0.75, ry + 0.2, -0.15), Color("#C9CDD2")))
	p.append(P(MeshKit.cylinder(0.15, 0.03, 16), Vector3(0.75, ry + 0.34, -0.15), Color("#9EA4AA")))
	for sx in [-0.09, 0.09]:
		for sz in [-0.09, 0.09]:
			p.append(P(MeshKit.cylinder(0.012, 0.08, 6), Vector3(0.75 + sx, ry + 0.04, -0.15 + sz), Color("#6E7278")))
	p.append(P(MeshKit.cylinder(0.17, 0.05, 18, 0.03), Vector3(0.25, ry + 0.2, 0.2), Color("#F2F2EE"), Vector3.ONE, Vector3(-50, 25, 0)))
	p.append(P(MeshKit.cylinder(0.015, 0.16, 6), Vector3(0.25, ry + 0.08, 0.2), Color("#8E949C")))
	var mx: float = -0.3
	var mh: float = 1.15
	for k in 3:
		var a: float = k * TAU / 3.0
		p.append(MeshKit.limb(Vector3(mx + cos(a) * 0.06, ry, 0.1 + sin(a) * 0.06), Vector3(mx + cos(a) * 0.02, ry + mh, 0.1 + sin(a) * 0.02), 0.008, Color("#C8CCD2")))
		p.append(MeshKit.limb(Vector3(mx, ry + mh * 0.6, 0.1), Vector3(mx + cos(a) * 0.45, ry + 0.01, 0.1 + sin(a) * 0.3), 0.003, Color("#9EA4AA")))
	for k in 6:
		var y: float = ry + 0.1 + k * mh / 6.0
		p.append(P(MeshKit.cylinder(0.05 - k * 0.006, 0.006, 3), Vector3(mx, y, 0.1), Color("#C8CCD2")))
	p.append(P(MeshKit.sphere(0.03, 8, 5), Vector3(mx, ry + mh + 0.02, 0.1), Color("#FF3030"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	# jardineras con arbustos a los lados del pórtico
	for sx in [-1.0, 1.0]:
		p.append(B(Vector3(0.5, 0.08, 0.18), Vector3(sx * 0.72, 0.04, tz + 0.15), Color("#9C978A")))
		for k in 3:
			p.append(MeshKit.ellip(Vector3(sx * 0.72 + (k - 1) * 0.15, 0.12, tz + 0.15), Vector3(0.09, 0.08, 0.08), Color("#3F7A35").lightened(k * 0.06), Vector3.ZERO, MeshKit.MATTE, 10))
	_toy_node(p, pos)
	# tres mástiles con banderas lisas delante del edificio
	var fc := [Color("#2FA8FF"), Color("#FF8A1F"), Color("#3FBF3F")]
	for k in 3:
		_flag(pos + Vector3(-0.55 + k * 0.55, 0, 1.38), 1.55 + (0.25 if k == 1 else 0.0), fc[k])


# ------------------------------------------------------------ defensas

func _fence(L: int) -> void:
	var p: Array = []
	var x0 := -4.85
	var x1 := 4.85
	var z0 := -3.55
	var z1 := 2.7
	var h := 0.5
	var post := Color("#8C9096")
	var segs: Array = [[Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(0, 0, -1)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(-1, 0, 0)],
		[Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(1, 0, 0)], [Vector3(x0, 0, z1), Vector3(-0.78, 0, z1), Vector3(0, 0, 1)],
		[Vector3(0.78, 0, z1), Vector3(x1, 0, z1), Vector3(0, 0, 1)]]
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var out: Vector3 = sg[2]
		var n: int = int(ceil(a.distance_to(b) / 0.7))
		for i in n + 1:
			var q: Vector3 = a.lerp(b, float(i) / float(n))
			p.append(P(MeshKit.cylinder(0.018, h + 0.06, 6), q + Vector3(0, (h + 0.06) * 0.5, 0), post))
			if L >= 5:
				p.append(MeshKit.limb(q + Vector3(0, h + 0.05, 0), q + Vector3(0, h + 0.16, 0) + out * 0.1, 0.008, post))
		p.append(MeshKit.limb(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.01, post))
		p.append(MeshKit.limb(a + Vector3(0, 0.03, 0), b + Vector3(0, 0.03, 0), 0.006, post))
		if L >= 5:
			# tres hilos de espino en los brazos inclinados
			for k in 3:
				var off: Vector3 = Vector3(0, h + 0.075 + k * 0.035, 0) + out * (0.025 + k * 0.03)
				p.append(MeshKit.limb(a + off, b + off, 0.0035, Color("#B4B9BE")))
		var mid: Vector3 = (a + b) * 0.5
		var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
		var len: float = a.distance_to(b)
		var sz := Vector3(len, h - 0.02, 0.004) if along_x else Vector3(0.004, h - 0.02, len)
		var panel := _tex_box(sz, mid + Vector3(0, h * 0.5 + 0.02, 0), _alpha_mat("valla", 1.0 / 0.3))
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# pilares de la entrada
	for sx in [-1.0, 1.0]:
		p.append(B(Vector3(0.14, 0.72, 0.14), Vector3(sx * 0.82, 0.36, z1), Color("#C4C0B4")))
		p.append(B(Vector3(0.18, 0.04, 0.18), Vector3(sx * 0.82, 0.74, z1), Color("#9C978A")))
		p.append(P(MeshKit.sphere(0.035, 8, 5), Vector3(sx * 0.82, 0.79, z1), Color("#FFF2B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	_toy_node(p, Vector3.ZERO)


## Rollos de alambre de espino (concertina) en el suelo, por fuera de la valla
func _concertina(a: Vector3, b: Vector3) -> void:
	var p: Array = []
	var n: int = int(a.distance_to(b) / 0.085)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.1
	tm.outer_radius = 0.108
	tm.rings = 14
	tm.ring_segments = 3
	for i in n:
		var q: Vector3 = a.lerp(b, (float(i) + 0.5) / float(n)) + Vector3(0, 0.105, 0)
		p.append(P(tm, q, Color("#AEB3B8"), Vector3.ONE, Vector3(0, 18.0 if i % 2 == 0 else -18.0, 90)))
	var mi := _toy_node(p, Vector3.ZERO)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _sandbags() -> void:
	# campamento: dos medias lunas de sacos a los lados de la entrada
	var p: Array = []
	for sx in [-1.0, 1.0]:
		var pts: Array = []
		for k in 6:
			var a: float = deg_to_rad(-70.0 + k * 28.0)
			pts.append(Vector3(sx * (1.65 + cos(a) * 0.7), 0, 2.05 + sin(a) * 0.42))
		for k in pts.size() - 1:
			_bag_row(p, pts[k], pts[k + 1], 2)
	_bag_node(p)


## Búnker de sacos terreros en U junto a la entrada, con su ametralladora
func _bunker(pos: Vector3) -> void:
	var p: Array = []
	_bag_row(p, pos + Vector3(-0.45, 0, 0.3), pos + Vector3(0.45, 0, 0.3), 3)
	_bag_row(p, pos + Vector3(-0.5, 0, 0.28), pos + Vector3(-0.5, 0, -0.3), 3)
	_bag_row(p, pos + Vector3(0.5, 0, 0.28), pos + Vector3(0.5, 0, -0.3), 3)
	_bag_node(p)
	var g: Array = []
	g.append(MeshKit.limb(Vector3(0, 0.38, 0.1), Vector3(0, 0.4, 0.5), 0.02, Color("#2B2E2A")))
	g.append(B(Vector3(0.08, 0.08, 0.2), Vector3(0, 0.37, 0.05), Color("#2B2E2A")))
	g.append(MeshKit.limb(Vector3(0, 0.33, 0.05), Vector3(0, 0.0, 0.05), 0.015, Color("#3C424C")))
	_toy_node(g, pos)
	_soldier(pos + Vector3(0, 0.02, -0.12), 0.0, "lookout", 1.3, "")


func _watchtower(pos: Vector3, metal: bool) -> void:
	var p: Array = []
	var col := Color("#70757C") if metal else Color("#7A5232")
	var kind: int = MeshKit.PLASTIC if metal else MeshKit.MATTE
	var top := 1.35
	var sp := 0.33
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.append(MeshKit.limb(Vector3(sx * sp * 1.12, 0, sz * sp * 1.12), Vector3(sx * sp * 0.88, top, sz * sp * 0.88), 0.03, col, kind))
	for k in 2:
		var y0: float = 0.12 + k * 0.6
		var y1: float = y0 + 0.55
		var e0: float = sp * lerpf(1.12, 0.88, y0 / top)
		var e1: float = sp * lerpf(1.12, 0.88, y1 / top)
		for s in [-1.0, 1.0]:
			p.append(MeshKit.limb(Vector3(-e0, y0, s * e0), Vector3(e1, y1, s * e1), 0.012, col.lightened(0.1), kind))
			p.append(MeshKit.limb(Vector3(e0, y0, s * e0), Vector3(-e1, y1, s * e1), 0.012, col.lightened(0.1), kind))
			p.append(MeshKit.limb(Vector3(s * e0, y0, -e0), Vector3(s * e1, y1, e1), 0.012, col.lightened(0.1), kind))
			p.append(MeshKit.limb(Vector3(s * e0, y0, e0), Vector3(s * e1, y1, -e1), 0.012, col.lightened(0.1), kind))
	p.append(B(Vector3(0.86, 0.05, 0.86), Vector3(0, top, 0), Color("#8A6A44") if not metal else Color("#5A5E62")))
	# tejadillo de chapa sobre cuatro postes
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.append(P(MeshKit.cylinder(0.014, 0.62, 6), Vector3(sx * 0.38, top + 0.31, sz * 0.38), col, Vector3.ONE, Vector3.ZERO, kind))
	# escalera
	for s in [-0.12, 0.12]:
		p.append(MeshKit.limb(Vector3(s, 0, 0.78), Vector3(s, top, 0.45), 0.014, col, kind))
	for k in 7:
		var u: float = (k + 0.5) / 7.0
		p.append(MeshKit.limb(Vector3(-0.12, u * top, 0.78 - u * 0.33), Vector3(0.12, u * top, 0.78 - u * 0.33), 0.008, col.lightened(0.2), kind))
	# foco en una esquina
	p.append(B(Vector3(0.12, 0.1, 0.12), Vector3(0.33, top + 0.28, 0.33), Color("#3C424C"), Vector3(-20, 45, 0)))
	p.append(B(Vector3(0.09, 0.07, 0.02), Vector3(0.37, top + 0.27, 0.37), Color("#FFF4B0"), Vector3(-20, 45, 0), MeshKit.GLOW))
	_toy_node(p, pos)
	var roof := _tex_box(Vector3(0.98, 0.04, 0.98), pos + Vector3(0, top + 0.64, 0), _tm("chapa", 1.0 / 0.6, 0.55, Color("#7C875A")))
	roof.rotation_degrees.x = 6.0
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# nido de sacos terreros en la plataforma
	var bags: Array = []
	var y := Vector3(0, top + 0.025, 0)
	for s in [-1.0, 1.0]:
		_bag_row(bags, pos + y + Vector3(-0.36, 0, s * 0.36), pos + y + Vector3(0.36, 0, s * 0.36), 2, 0.62)
		_bag_row(bags, pos + y + Vector3(s * 0.36, 0, -0.3), pos + y + Vector3(s * 0.36, 0, 0.3), 2, 0.62)
	_bag_node(bags)
	_soldier(pos + Vector3(0, top + 0.03, 0.05), PI, "lookout", pos.x, "")


func _range() -> void:
	# campo de tiro a la derecha: dianas sobre un talud de sacos y dos tiradores tumbados detrás
	for k in 3:
		var p: Array = [B(Vector3(0.05, 0.42, 0.05), Vector3(0, 0.21, 0), Color("#8A5A34"))]
		var rings: Array = [[0.22, Color("#E8344E")], [0.16, Color("#FFFFFF")], [0.1, Color("#E8344E")], [0.045, Color("#FFD23F")]]
		for i in rings.size():
			p.append(P(MeshKit.cylinder(float(rings[i][0]), 0.025 + i * 0.006, 20), Vector3(-0.02 - i * 0.003, 0.52, 0), rings[i][1], Vector3.ONE, Vector3(0, 0, 90)))
		var tg := _toy_node(p, Vector3(4.5, 0, 1.0 + k * 0.48))
		_targets.append([tg, 9.0])
	var bags: Array = []
	_bag_row(bags, Vector3(4.72, 0, 0.75), Vector3(4.72, 0, 2.05), 3)
	_bag_row(bags, Vector3(3.3, 0, 1.0), Vector3(3.3, 0, 1.9), 1)
	_bag_node(bags)
	for k in 2:
		_soldier(Vector3(3.05, 0.02, 1.2 + k * 0.5), -PI * 0.5, "shoot", k * 0.37, "")


# ------------------------------------------------------------ vehículos y cosas

func _truck(pos: Vector3, yaw: float) -> void:
	var p: Array = []
	var od := OLIVE
	p.append(B(Vector3(0.46, 0.08, 1.5), Vector3(0, 0.2, 0.0), DARK))
	p.append(B(Vector3(0.56, 0.34, 0.4), Vector3(0, 0.43, 0.48), od))
	p.append(B(Vector3(0.52, 0.2, 0.3), Vector3(0, 0.33, 0.82), od))
	p.append(B(Vector3(0.44, 0.13, 0.02), Vector3(0, 0.32, 0.975), DARK))
	for k in 5:
		p.append(B(Vector3(0.012, 0.12, 0.024), Vector3(-0.16 + k * 0.08, 0.32, 0.98), Color("#4A4E48")))
	for sx in [-0.17, 0.17]:
		p.append(P(MeshKit.cylinder(0.035, 0.02, 10), Vector3(sx, 0.38, 0.975), Color("#FFF2C0"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	p.append(B(Vector3(0.5, 0.15, 0.02), Vector3(0, 0.53, 0.685), GLASS, Vector3(-12, 0, 0), MeshKit.PLASTIC))
	for sx in [-1.0, 1.0]:
		p.append(B(Vector3(0.02, 0.13, 0.22), Vector3(sx * 0.285, 0.52, 0.5), GLASS, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(B(Vector3(0.04, 0.06, 0.02), Vector3(sx * 0.31, 0.5, 0.7), DARK))
		# guardabarros, depósito y bidones colgados
		p.append(B(Vector3(0.1, 0.03, 0.32), Vector3(sx * 0.27, 0.29, 0.72), od.darkened(0.1)))
		p.append(P(MeshKit.cylinder(0.05, 0.22, 10), Vector3(sx * 0.27, 0.22, 0.2), od.darkened(0.15), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(B(Vector3(0.6, 0.05, 0.05), Vector3(0, 0.22, 1.0), DARK))
	# caja de carga con laterales de tablas
	p.append(B(Vector3(0.58, 0.05, 0.95), Vector3(0, 0.28, -0.27), od.darkened(0.08)))
	for sx in [-1.0, 1.0]:
		p.append(B(Vector3(0.02, 0.12, 0.95), Vector3(sx * 0.29, 0.36, -0.27), od.darkened(0.12)))
	p.append(B(Vector3(0.58, 0.12, 0.02), Vector3(0, 0.36, -0.745), od.darkened(0.12)))
	for z in [0.72, -0.18, -0.5]:
		for sx in [-1.0, 1.0]:
			_wheel(p, Vector3(sx * 0.27, 0.13, z), 0.13, 0.09)
	var mi := _toy_node(p, pos, yaw)
	# toldo de lona sobre la caja
	var cov := Node3D.new()
	cov.position = pos
	cov.rotation_degrees.y = yaw
	var lona: Material = _tm("lona", 1.0 / 0.5, 0.95, Color("#7D8455"))
	var bx := _tex_box(Vector3(0.6, 0.28, 0.93), Vector3(0, 0.47, -0.27), lona, cov)
	bx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var arc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.93
	cm.radial_segments = 20
	cm.rings = 1
	arc.mesh = cm
	arc.material_override = lona
	arc.rotation_degrees.x = 90.0
	arc.scale = Vector3(1.0, 1.0, 0.5)
	arc.position = Vector3(0, 0.6, -0.27)
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cov.add_child(arc)
	_add(cov)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _jeep(pos: Vector3, yaw: float) -> void:
	var p: Array = []
	var od := Color("#5E683F")
	p.append(B(Vector3(0.42, 0.14, 0.82), Vector3(0, 0.2, 0), od))
	p.append(B(Vector3(0.4, 0.06, 0.28), Vector3(0, 0.29, 0.26), od.lightened(0.04)))
	p.append(B(Vector3(0.36, 0.1, 0.02), Vector3(0, 0.22, 0.415), DARK))
	for sx in [-0.13, 0.13]:
		p.append(P(MeshKit.cylinder(0.03, 0.02, 10), Vector3(sx, 0.25, 0.42), Color("#FFF2C0"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	p.append(B(Vector3(0.4, 0.15, 0.015), Vector3(0, 0.37, 0.1), Color("#9FBFD6"), Vector3(-15, 0, 0), MeshKit.PLASTIC))
	p.append(B(Vector3(0.42, 0.17, 0.025), Vector3(0, 0.37, 0.1), od.darkened(0.2), Vector3(-15, 0, 0)))
	for z in [-0.05, -0.25]:
		for sx in [-0.1, 0.1]:
			p.append(B(Vector3(0.14, 0.04, 0.13), Vector3(sx, 0.29, z), Color("#3B3226")))
			p.append(B(Vector3(0.14, 0.12, 0.03), Vector3(sx, 0.35, z - 0.065), Color("#3B3226")))
	p.append(MeshKit.limb(Vector3(-0.19, 0.27, -0.15), Vector3(-0.19, 0.48, -0.15), 0.012, Color("#3C424C")))
	p.append(MeshKit.limb(Vector3(0.19, 0.27, -0.15), Vector3(0.19, 0.48, -0.15), 0.012, Color("#3C424C")))
	p.append(MeshKit.limb(Vector3(-0.19, 0.48, -0.15), Vector3(0.19, 0.48, -0.15), 0.012, Color("#3C424C")))
	p.append(MeshKit.limb(Vector3(0.17, 0.27, -0.38), Vector3(0.21, 0.8, -0.42), 0.005, Color("#3C424C")))
	_wheel(p, Vector3(0, 0.25, -0.44), 0.1, 0.07)
	for z in [0.26, -0.27]:
		for sx in [-1.0, 1.0]:
			_wheel(p, Vector3(sx * 0.22, 0.1, z), 0.1, 0.08)
	_toy_node(p, pos, yaw)


## El tanque de juguete (el especial de la armería) aparcado en su plaza bajo una red de camuflaje
## colgada de cuatro postes y un mástil, que cae por los lados; asoman el morro y el cañón
func _tank_net(pos: Vector3) -> void:
	var tk: Dictionary = MeshKit.toy_tank()
	var tn := Node3D.new()
	tn.position = pos
	tn.rotation.y = PI
	tn.scale = Vector3.ONE * 0.29
	for k in ["hull", "turret"]:
		var mi := MeshInstance3D.new()
		mi.mesh = tk[k]
		if k == "turret":
			mi.position = Vector3(0, 0.87, 0)
			mi.rotation.y = 0.25
		tn.add_child(mi)
	_add(tn)
	var hw := 0.46
	var z0 := -0.62
	var z1 := 0.2
	var hp := 0.5
	var p: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [z0, z1]:
			p.append(P(MeshKit.cylinder(0.012, hp, 6), Vector3(sx * hw, hp * 0.5, sz), Color("#6B4A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	_toy_node(p, pos)
	# la red: rejilla que se apoya en los postes y en un mástil en medio, combada entre ellos y
	# cayendo por fuera hasta casi el suelo, con arrugas
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 22
	var nv := 22
	var m := 0.22
	var pts: Array = []
	for j in nv + 1:
		for i in nu + 1:
			var u: float = lerpf(-m, 1.0 + m, float(i) / nu)
			var v: float = lerpf(-m, 1.0 + m, float(j) / nv)
			var uc: float = clampf(u, 0.0, 1.0)
			var vc: float = clampf(v, 0.0, 1.0)
			var y: float = hp - 0.06 * sin(PI * uc) * sin(PI * vc) * 2.0
			y += 0.14 * exp(-((uc - 0.5) * (uc - 0.5) + (vc - 0.5) * (vc - 0.5)) / 0.03)
			var out: float = Vector2(u - uc, v - vc).length()
			y -= out * 1.9
			y += 0.012 * sin(u * 23.0 + v * 7.0) + 0.01 * sin(v * 19.0 - u * 5.0)
			var x: float = lerpf(-hw, hw, u) + (u - uc) * -0.25
			var z: float = lerpf(z0, z1, v) + (v - vc) * -0.25
			pts.append(Vector3(x, maxf(y, 0.03), z))
	for j in nv:
		for i in nu:
			var a0: int = j * (nu + 1) + i
			var a1: int = a0 + 1
			var a2: int = a0 + nu + 1
			var a3: int = a2 + 1
			for q in [a0, a2, a1, a1, a2, a3]:
				st.add_vertex(pts[q])
	st.generate_normals()
	var net := MeshInstance3D.new()
	net.mesh = st.commit()
	net.material_override = _alpha_mat("camuflaje", 1.0 / 0.55)
	net.position = pos
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(net)


## Tienda individual de lona, baja, con su entrada oscura y estacas
func _pup_tent(pos: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(0.52, 0.34, 0.72)
	mi.mesh = pr
	mi.material_override = _tm("lona", 1.0 / 0.45, 0.95, Color("#8C915E"))
	mi.position = pos + Vector3(0, 0.17, 0)
	mi.rotation_degrees.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add(mi)
	var p: Array = []
	var op := PrismMesh.new()
	op.size = Vector3(0.24, 0.24, 0.02)
	p.append(P(op, Vector3(0, 0.12, 0.362), Color("#2E2F24"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(MeshKit.limb(Vector3(0, 0.34, -0.38), Vector3(0, 0.34, 0.38), 0.012, Color("#6B4A2E"), MeshKit.MATTE))
	for sx in [-1.0, 1.0]:
		for sz in [-0.3, 0.3]:
			p.append(MeshKit.limb(Vector3(sx * 0.2, 0.1, sz), Vector3(sx * 0.4, 0.0, sz), 0.005, Color("#EDE3C8"), MeshKit.MATTE))
	_toy_node(p, pos, yaw)


## Comedor de campaña: toldo de lona sobre cuatro palos, mesa larga con bancos y la olla
func _mess(pos: Vector3) -> void:
	var p: Array = []
	var wood := Color("#9A7148")
	p.append(B(Vector3(0.95, 0.03, 0.34), Vector3(0, 0.22, 0), wood))
	for sx in [-0.4, 0.4]:
		p.append(B(Vector3(0.04, 0.21, 0.28), Vector3(sx, 0.105, 0), wood.darkened(0.2)))
	for sz in [-0.3, 0.3]:
		p.append(B(Vector3(0.9, 0.025, 0.1), Vector3(0, 0.13, sz), wood.lightened(0.06)))
		for sx in [-0.38, 0.38]:
			p.append(B(Vector3(0.03, 0.12, 0.08), Vector3(sx, 0.06, sz), wood.darkened(0.2)))
	# platos y cantimploras sobre la mesa
	for k in 4:
		p.append(P(MeshKit.cylinder(0.04, 0.012, 10), Vector3(-0.33 + k * 0.22, 0.24, 0.08 * (1 if k % 2 == 0 else -1)), Color("#C8CCD2")))
	p.append(P(MeshKit.cylinder(0.028, 0.07, 8), Vector3(0.05, 0.27, 0.0), Color("#4E5A34")))
	# palos del toldo y la olla en su trípode
	for sx in [-0.55, 0.55]:
		for sz in [-0.42, 0.42]:
			p.append(P(MeshKit.cylinder(0.014, 0.62, 6), Vector3(sx, 0.31, sz), Color("#6B4A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for k in 3:
		var a: float = k * TAU / 3.0
		p.append(MeshKit.limb(Vector3(0.85 + cos(a) * 0.14, 0, 0.55 + sin(a) * 0.14), Vector3(0.85, 0.32, 0.55), 0.01, Color("#3C424C")))
	p.append(P(MeshKit.cylinder(0.09, 0.12, 14), Vector3(0.85, 0.2, 0.55), Color("#5A5E62")))
	p.append(P(MeshKit.cylinder(0.08, 0.01, 14), Vector3(0.85, 0.262, 0.55), Color("#C9B48A")))
	_toy_node(p, pos)
	var top := _tex_box(Vector3(1.22, 0.02, 0.98), pos + Vector3(0, 0.62, 0), _tm("lona", 1.0 / 0.45, 0.95, Color("#7D8455")))
	top.rotation_degrees.x = 4.0
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Pista de obstáculos sobre tierra: neumáticos, muro de tablas, viga de equilibrio, red para trepar
## y alambre bajo para arrastrarse
func _obstacles(pos: Vector3) -> void:
	_flat(Vector3(1.45, 0.012, 3.5), pos + Vector3(0, 0.006, 0), _tm("tierra", 1.0 / 1.0, 0.95))
	var p: Array = []
	var tire := TorusMesh.new()
	tire.inner_radius = 0.045
	tire.outer_radius = 0.105
	tire.rings = 14
	tire.ring_segments = 8
	for r in 4:
		for c in 2:
			p.append(P(tire, Vector3(-0.15 + c * 0.3 + (r % 2) * 0.04, 0.03, -1.45 + r * 0.22), Color("#262829"), Vector3(1, 1.4, 1), Vector3.ZERO, MeshKit.MATTE))
	# muro de tablas con sus dos puntales
	var wood := Color("#9A7148")
	for k in 4:
		p.append(B(Vector3(0.9, 0.09, 0.05), Vector3(0, 0.05 + k * 0.1, -0.35), wood.lightened(0.05 * (k % 2))))
	for sx in [-0.47, 0.47]:
		p.append(B(Vector3(0.06, 0.46, 0.07), Vector3(sx, 0.23, -0.35), wood.darkened(0.25)))
		p.append(MeshKit.limb(Vector3(sx, 0.35, -0.35), Vector3(sx, 0.0, -0.62), 0.018, wood.darkened(0.25), MeshKit.MATTE))
	# viga de equilibrio en zigzag
	p.append(MeshKit.limb(Vector3(-0.45, 0.2, 0.05), Vector3(0.1, 0.2, 0.3), 0.035, Color("#7A5636"), MeshKit.MATTE))
	p.append(MeshKit.limb(Vector3(0.1, 0.2, 0.3), Vector3(-0.3, 0.2, 0.6), 0.035, Color("#7A5636"), MeshKit.MATTE))
	for q in [Vector3(-0.45, 0, 0.05), Vector3(0.1, 0, 0.3), Vector3(-0.3, 0, 0.6)]:
		p.append(P(MeshKit.cylinder(0.03, 0.2, 8), q + Vector3(0, 0.1, 0), Color("#6B4A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# pórtico con red de cuerda para trepar
	var fz: float = 0.95
	for sx in [-0.45, 0.45]:
		p.append(P(MeshKit.cylinder(0.025, 0.9, 8), Vector3(sx, 0.45, fz), Color("#6B4A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(MeshKit.limb(Vector3(-0.47, 0.88, fz), Vector3(0.47, 0.88, fz), 0.022, Color("#6B4A2E"), MeshKit.MATTE))
	for k in 7:
		var x: float = -0.39 + k * 0.13
		p.append(MeshKit.limb(Vector3(x, 0.86, fz), Vector3(x, 0.0, fz + 0.32), 0.006, Color("#D8C89A"), MeshKit.MATTE))
	for k in 6:
		var u: float = (k + 0.5) / 6.0
		p.append(MeshKit.limb(Vector3(-0.42, 0.86 * (1.0 - u), fz + 0.32 * u), Vector3(0.42, 0.86 * (1.0 - u), fz + 0.32 * u), 0.006, Color("#D8C89A"), MeshKit.MATTE))
	# alambre bajo sobre estacas para pasar arrastrándose
	for r in 3:
		for c in 2:
			p.append(P(MeshKit.cylinder(0.008, 0.16, 5), Vector3(-0.35 + c * 0.7, 0.08, 1.45 + r * 0.17), Color("#8E949C")))
		p.append(MeshKit.limb(Vector3(-0.35, 0.15, 1.45 + r * 0.17), Vector3(0.35, 0.15, 1.45 + r * 0.17), 0.004, Color("#B4B9BE")))
	_toy_node(p, pos)
	# un recluta pasando la viga y otro esperando
	_soldier(pos + Vector3(-0.2, 0.24, 0.17), deg_to_rad(65.0), "attention", 0.3, "")
	_soldier(pos + Vector3(0.4, 0.02, -0.9), 0.0, "attention", 1.1, "")


func _drums(pos: Vector3, n: int) -> void:
	var p: Array = []
	var cols := [Color("#4E5A34"), Color("#2F5F8A"), Color("#A8322E"), Color("#4E5A34")]
	for i in n:
		var q: Vector3 = Vector3((i % 2) * 0.19, 0, (i / 2) * 0.19 + (i % 2) * 0.08)
		var c: Color = cols[i % cols.size()]
		p.append(P(MeshKit.cylinder(0.085, 0.25, 14), q + Vector3(0, 0.125, 0), c))
		for y in [0.07, 0.18]:
			p.append(P(MeshKit.cylinder(0.088, 0.012, 14), q + Vector3(0, y, 0), c.darkened(0.2)))
		p.append(P(MeshKit.cylinder(0.02, 0.01, 8), q + Vector3(0.04, 0.255, 0.02), Color("#8E949C")))
	# uno tumbado
	p.append(P(MeshKit.cylinder(0.085, 0.25, 14), Vector3(-0.22, 0.085, 0.1), cols[1], Vector3.ONE, Vector3(90, 30, 0)))
	_toy_node(p, pos)


func _lamp(pos: Vector3) -> void:
	var p: Array = [P(MeshKit.cylinder(0.05, 0.04, 10), Vector3(0, 0.02, 0), Color("#5A5E62")),
		P(MeshKit.cylinder(0.016, 0.95, 8), Vector3(0, 0.48, 0), Color("#6E7278")),
		MeshKit.limb(Vector3(0, 0.93, 0), Vector3(0, 0.98, 0.16), 0.012, Color("#6E7278")),
		B(Vector3(0.1, 0.035, 0.16), Vector3(0, 0.975, 0.2), Color("#3C424C"), Vector3.ZERO, MeshKit.PLASTIC),
		B(Vector3(0.07, 0.01, 0.12), Vector3(0, 0.955, 0.2), Color("#FFF2B0"), Vector3.ZERO, MeshKit.GLOW)]
	var yaw: float = rad_to_deg(atan2(-pos.x, -pos.z))
	_toy_node(p, pos, yaw)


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
	# resplandor en el suelo: un disco que suma luz, en vez de una luz de verdad (con la luz
	# puntual, el renderizador móvil oscurecía todo el tablero que tocaba)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gg := Gradient.new()
	gg.set_color(0, Color(1.0, 0.62, 0.25, 0.55))
	gg.set_color(1, Color(1.0, 0.5, 0.2, 0.0))
	gt.gradient = gg
	gm.albedo_texture = gt
	var glow := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(2.2, 2.2)
	glow.mesh = qm
	glow.material_override = gm
	glow.position = pos + Vector3(0, 0.02, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(glow)
	_flames.append([fl, gm])
	_smoke_at = pos + Vector3(0, 0.3, 0)
	# troncos para sentarse alrededor
	for k in 2:
		var a3: float = PI * 0.25 + k * PI * 0.6
		var lg: Array = [MeshKit.limb(Vector3(-0.22, 0.07, 0), Vector3(0.22, 0.07, 0), 0.07, Color("#7A5636"), MeshKit.MATTE)]
		_toy_node(lg, pos + Vector3(cos(a3) * 0.7, 0, sin(a3) * 0.7), rad_to_deg(-a3) + 90.0)


## Palé con cajas de munición verdes (tapa más oscura, cierres y asas de cuerda)
func _crates(pos: Vector3) -> void:
	var p: Array = []
	var wood := Color("#B08A5A")
	for k in 3:
		p.append(B(Vector3(0.62, 0.025, 0.08), Vector3(0, 0.0125, -0.18 + k * 0.18), wood))
	for k in 5:
		p.append(B(Vector3(0.1, 0.02, 0.48), Vector3(-0.26 + k * 0.13, 0.035, 0), wood.lightened(0.08)))
	var spots: Array = [[Vector3(-0.15, 0.045, -0.12), 0.0], [Vector3(0.15, 0.045, -0.12), 0.0], [Vector3(-0.15, 0.045, 0.12), 0.0],
		[Vector3(0.15, 0.045, 0.12), 0.0], [Vector3(0.0, 0.205, -0.02), 12.0], [Vector3(-0.42, 0.0, 0.3), -28.0]]
	for i in spots.size():
		var c: Vector3 = spots[i][0]
		var yaw: float = spots[i][1]
		var col: Color = Color("#55603A").lightened(0.05 * (i % 3))
		var r := Vector3(0, yaw, 0)
		var bx := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0))
		p.append(B(Vector3(0.28, 0.13, 0.22), c + Vector3(0, 0.065, 0), col, r))
		p.append(B(Vector3(0.29, 0.035, 0.23), c + Vector3(0, 0.14, 0), col.darkened(0.18), r))
		for sx in [-0.09, 0.09]:
			p.append(B(Vector3(0.03, 0.03, 0.012), c + bx * Vector3(sx, 0.11, 0.113), Color("#9EA4AA"), r, MeshKit.PLASTIC))
		for sx in [-1.0, 1.0]:
			p.append(B(Vector3(0.012, 0.02, 0.08), c + bx * Vector3(sx * 0.145, 0.08, 0), Color("#D8C89A"), r))
		# franja amarilla de munición
		p.append(B(Vector3(0.12, 0.022, 0.012), c + bx * Vector3(0, 0.06, 0.113), Color("#E8C23A"), r))
	_toy_node(p, pos, 8.0)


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



## Helipuerto sobre una losa de hormigón, con su helicóptero de juguete; k lo escala entero
func _helipad(pos: Vector3, k: float = 1.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * k
	var slab := _tex_box(Vector3(2.15, 0.03, 2.15), Vector3(0, -0.004, 0), _tm("hormigon", 1.0 / 1.0, 0.9, Color("#C9C6BC")), root)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p: Array = []
	p.append(P(MeshKit.cylinder(0.98, 0.05, 32), Vector3(0, 0.025, 0), Color("#4A4F57"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(0.88, 0.055, 32), Vector3(0, 0.026, 0), Color("#FFFFFF"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(0.82, 0.06, 32), Vector3(0, 0.027, 0), Color("#4A4F57"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sx in [-0.22, 0.22]:
		p.append(P(MeshKit.box(Vector3(0.09, 0.02, 0.62)), Vector3(sx, 0.065, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.box(Vector3(0.44, 0.02, 0.09)), Vector3(0, 0.065, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	var pad := _static_toy(p, false)
	root.add_child(pad)
	# helicóptero de juguete con el rotor girando
	var heli := Node3D.new()
	heli.position = Vector3(0.05, 0.07, 0.0)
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
	_heli_rotor = [rot, 4.0]
	_spin.append(_heli_rotor)
	var tr := Node3D.new()
	tr.position = Vector3(-0.95, 0.56, 0.04)
	var trm := MeshInstance3D.new()
	trm.mesh = Scenery.toy([P(MeshKit.box(Vector3(0.3, 0.04, 0.01)), Vector3.ZERO, Color("#3C424C"))])
	tr.add_child(trm)
	tr.rotation.x = PI * 0.5
	heli.add_child(tr)
	_spin.append([tr, 26.0])
	_heli = heli
	root.add_child(heli)
	_add(root)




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
	for i in 4:
		_soldier(Vector3(-1.05 + i * 0.7, 0.0, 0.42), PI * 0.5, "pushup", i * 0.8, "")
	# una columna marcha por el borde del patio con su sargento delante; en la fortaleza son dos
	# filas y más soldados
	_make_route()
	var n_m: int = 5 if L < 5 else 9
	for i in n_m:
		var two: bool = L >= 5 and i > 0
		var row: int = 0 if i == 0 else ((i - 1) / 2 + 1 if two else i)
		var file: float = 0.0 if not two else (0.16 if i % 2 == 1 else -0.16)
		var rig: Dictionary = _soldier(Vector3.ZERO, 0.0, "march", row * 0.44, "", 1 if i == 0 else 0)
		_anims[_anims.size() - 1]["file"] = file
		_animate(_anims[_anims.size() - 1])


## Rectángulo de esquinas redondeadas por delante de los que forman y por dentro de las líneas
func _make_route() -> void:
	_route = PackedVector3Array()
	var hx := 1.8
	var z0 := -0.12
	var z1 := 1.36
	var r := 0.32
	var corners: Array = [[Vector3(hx - r, 0, z1 - r), 0.0], [Vector3(hx - r, 0, z0 + r), -PI * 0.5],
		[Vector3(-hx + r, 0, z0 + r), PI], [Vector3(-hx + r, 0, z1 - r), PI * 0.5]]
	# sentido contrario a las agujas del reloj visto desde arriba: por delante va de izquierda a derecha
	for c in corners:
		var ctr: Vector3 = c[0]
		var a0: float = c[1]
		for k in 7:
			var a: float = a0 + (k / 6.0) * PI * 0.5
			_route.append(ctr + Vector3(cos(a), 0, -sin(a)) * r)
	_route.append(_route[0])
	_route_len = PackedFloat32Array()
	var acc: float = 0.0
	_route_len.append(0.0)
	for i in range(1, _route.size()):
		acc += _route[i].distance_to(_route[i - 1])
		_route_len.append(acc)


func _fx_mat(c: Color, energy: float) -> StandardMaterial3D:
	var key: String = "%s_%s" % [c.to_html(), energy]
	if not _fx_mats.has(key):
		_fx_mats[key] = MeshKit.glow_mat(c, energy)
	return _fx_mats[key]


func _fx_node(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	_fort.add_child(mi)
	return mi


## Disparo de un tirador del campo de tiro: fogonazo en la boca del fusil, trazadora hasta la diana
## más cercana, chispas y la diana que se tambalea al llegar
func _fire(root: Node3D) -> void:
	if _targets.is_empty():
		return
	var muzzle: Vector3 = root.transform * Vector3(0.09, 0.47, -0.4)
	var best: int = 0
	for i in _targets.size():
		if absf((_targets[i][0] as Node3D).position.z - muzzle.z) < absf((_targets[best][0] as Node3D).position.z - muzzle.z):
			best = i
	var tg: Node3D = _targets[best][0]
	var hit: Vector3 = tg.position + Vector3(-0.04, 0.52 + randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
	var fl := _fx_node(_flash_mesh, _fx_mat(Color("#FFD86A"), 6.0), muzzle)
	_fx.append({"n": fl, "life": 0.08, "k": "flash"})
	var tr := _fx_node(_tracer_mesh, _fx_mat(Color("#FFE9A0"), 6.0), muzzle)
	tr.look_at_from_position(muzzle, hit, Vector3.UP)
	var t_fly: float = muzzle.distance_to(hit) / 9.0
	_fx.append({"n": tr, "life": t_fly, "k": "tracer", "a": muzzle, "b": hit, "t0": t_fly, "tg": best})


func _step_fx(delta: float) -> void:
	for t in _targets:
		t[1] = float(t[1]) + delta
		var e: float = float(t[1])
		(t[0] as Node3D).rotation.z = -0.22 * exp(-e * 5.0) * sin(e * 26.0) if e < 1.5 else 0.0
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		var nd: MeshInstance3D = f["n"]
		f["life"] = float(f["life"]) - delta
		match String(f["k"]):
			"tracer":
				var u: float = 1.0 - clampf(float(f["life"]) / float(f["t0"]), 0.0, 1.0)
				nd.position = (f["a"] as Vector3).lerp(f["b"], u)
				if float(f["life"]) <= 0.0:
					var tg: Array = _targets[int(f["tg"])]
					tg[1] = 0.0
					for k in 4:
						var sp := _fx_node(_spark_mesh, _fx_mat(Color("#FFC24A"), 4.0), f["b"])
						sp.scale = Vector3.ONE * 0.45
						_fx.append({"n": sp, "life": 0.3, "k": "spark",
							"v": Vector3(randf_range(-1.6, -0.6), randf_range(0.2, 1.4), randf_range(-0.8, 0.8))})
			"spark":
				f["v"] = (f["v"] as Vector3) + Vector3(0, -4.0, 0) * delta
				nd.position += (f["v"] as Vector3) * delta
				nd.scale = Vector3.ONE * maxf(float(f["life"]) / 0.3, 0.01) * 0.45
			"smoke":
				nd.position += Vector3(0.05, 0.32, 0.02) * delta
				var lf: float = clampf(float(f["life"]) / 2.2, 0.0, 1.0)
				nd.scale = Vector3.ONE * (1.0 + (1.0 - lf) * 2.2)
				var sm: StandardMaterial3D = nd.material_override
				var sc: Color = sm.albedo_color
				sc.a = 0.42 * lf * minf(1.0, (1.0 - lf) * 8.0)
				sm.albedo_color = sc
		if float(f["life"]) <= 0.0:
			nd.queue_free()
			_fx.remove_at(i)
	# humo de la hoguera
	if _smoke_at != Vector3.INF:
		_smoke_cd -= delta
		if _smoke_cd <= 0.0:
			_smoke_cd = 0.32
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.82, 0.8, 0.78, 0.0)
			m.roughness = 1.0
			var pf := _fx_node(_puff_mesh, m, _smoke_at + Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04)))
			_fx.append({"n": pf, "life": 2.2, "k": "smoke"})


## Ciclo del helicóptero (16 s): en tierra con el rotor al ralentí, despega, vuela un poco sobre
## el helipuerto girando despacio y vuelve a posarse
func _step_heli() -> void:
	if _heli == null or not is_instance_valid(_heli):
		return
	var p: float = fmod(_t + 2.0, 16.0)
	var h: float = 0.0
	var rot_v: float = 5.0
	var tilt: float = 0.0
	if p < 3.0:
		rot_v = lerpf(5.0, 24.0, p / 3.0)
	elif p < 5.0:
		var u: float = (p - 3.0) / 2.0
		h = 1.0 * u * u * (3.0 - 2.0 * u)
		rot_v = 24.0
		tilt = sin(u * PI) * 0.08
	elif p < 10.0:
		h = 1.0 + sin((p - 5.0) * 2.2) * 0.05
		rot_v = 24.0
		tilt = sin((p - 5.0) * 1.3) * 0.06
	elif p < 12.0:
		var u2: float = (p - 10.0) / 2.0
		h = 1.0 - u2 * u2 * (3.0 - 2.0 * u2)
		rot_v = 24.0
	else:
		rot_v = lerpf(24.0, 5.0, (p - 12.0) / 4.0)
	_heli.position = Vector3(0.05, 0.07 + h, 0.0)
	var yaw_fly: float = 0.0 if p < 5.0 or p > 10.0 else sin((p - 5.0) / 5.0 * PI) * 1.1
	_heli.rotation = Vector3(tilt * 0.5, deg_to_rad(-35.0) + yaw_fly, tilt)
	if not _heli_rotor.is_empty():
		_heli_rotor[1] = rot_v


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
