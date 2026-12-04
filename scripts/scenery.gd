class_name Scenery
extends RefCounted
## Rincones de la casa (ronda 10, APK 3): cada nivel pasa en un sitio distinto, a escala de
## soldadito. El cuarto sigue en main.gd; aquí van el arenero del patio (desierto), la ciudad
## de bloques de construcción y la selva de macetas. Todo con texturas con relieve
## (tools/gen_escenarios.py) y objetos hechos por código.
##
## Rendimiento (móvil): cada tipo de objeto es una malla que se repite con MultiMesh, troceada
## a lo largo del nivel para que la cámara descarte los trozos que no ve. Los objetos usan su
## propio dado: el trazado del nivel (puertas, hordas) no cambia con el decorado.

const THEMES := ["cuarto", "arenero", "ciudad", "selva"]
const NAMES := {"cuarto": "EL CUARTO", "arenero": "EL ARENERO", "ciudad": "LA CIUDAD DE BLOQUES", "selva": "LA SELVA DE MACETAS"}
const LOW := -7.0       # suelo de abajo (= BRIDGE_H de main.gd)
const HALF := 4.0       # media pista (= TRACK_HALF)
const CHUNK := 40.0
## Distancia a la que dejan de dibujarse los objetos pequeños (al fondo apenas se ven y la
## cámara llega a ver todo el nivel): ahorra triángulos en el móvil
const NEAR := 130.0
const MID := 220.0

## Luz y niebla de cada rincón
const ENV := {
	"cuarto": {"bg": "#8FD0FF", "fog": "#BFE3FF", "fog_d": 0.0016, "amb": Color(0.78, 0.84, 1.0), "amb_e": 0.5, "sun": Color(1.0, 0.92, 0.8), "sun_e": 1.15},
	"arenero": {"bg": "#8ED3FF", "fog": "#FFF0D2", "fog_d": 0.0018, "amb": Color(0.9, 0.88, 0.95), "amb_e": 0.55, "sun": Color(1.0, 0.92, 0.78), "sun_e": 1.3},
	"ciudad": {"bg": "#A9DAFF", "fog": "#DCEBFF", "fog_d": 0.0016, "amb": Color(0.8, 0.86, 1.0), "amb_e": 0.55, "sun": Color(1.0, 0.95, 0.86), "sun_e": 1.2},
	"selva": {"bg": "#BFE6C2", "fog": "#CFEBC6", "fog_d": 0.0024, "amb": Color(0.82, 0.95, 0.8), "amb_e": 0.55, "sun": Color(1.0, 0.93, 0.76), "sun_e": 1.15},
}

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}

var root: Node3D
var total: float
var r := RandomNumberGenerator.new()
var _types: Dictionary = {}
var _items: Dictionary = {}


static func theme_for(level: int) -> String:
	return THEMES[(level - 1) % THEMES.size()]


func _init(parent: Node3D, total_len: float, seed_v: int) -> void:
	root = parent
	total = total_len
	r.seed = seed_v


func build(theme: String) -> void:
	match theme:
		"arenero":
			_sandbox()
		"ciudad":
			_city()
		"selva":
			_jungle()
	_finish()


# ------------------------------------------------------------ utilidades

## Material con textura proyectada en coordenadas del mundo (sirve para suelos, cajas y
## montones sin UV) y su mapa de normales si existe.
static func tex(name: String, per_m: float, rough: float = 0.85, tint: Color = Color.WHITE, nscale: float = 1.0, offset: Vector3 = Vector3.ZERO) -> StandardMaterial3D:
	var key: String = "%s_%s_%s_%s_%s" % [name, per_m, tint.to_html(), nscale, offset]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.png" % name)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * per_m
	m.uv1_offset = offset
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rough
	var np: String = "res://assets/tex/%s_n.png" % name
	if ResourceLoader.exists(np):
		m.normal_enabled = true
		m.normal_texture = load(np)
		m.normal_scale = nscale
	_mat_cache[key] = m
	return m


## Hoja con transparencia recortada (las dos caras)
static func leaf_mat(name: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "leaf_" + name + tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.png" % name)
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.4, 0.1)
	_mat_cache[key] = m
	return m


static func flat_mat(c: Color, rough: float = 0.6, glow: float = 0.0) -> StandardMaterial3D:
	var key: String = "flat_%s_%s_%s" % [c.to_html(), rough, glow]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mat_cache[key] = m
	return m


## Juguete de plástico de varias piezas (material de juguete del juego, sin contorno)
static func toy(parts: Array) -> ArrayMesh:
	return MeshKit.merge([[parts, MeshKit.PLASTIC, MeshKit.toy_mat()]])


static func P(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func cached(key: String, maker: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = maker.call()
	return _mesh_cache[key]


static func xf(pos: Vector3, yaw: float = 0.0, sc: Vector3 = Vector3.ONE, tilt_x: float = 0.0, tilt_z: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)) * Basis.from_scale(sc), pos)


func _type(name: String, mesh: Mesh, mat: Material = null, shadow: bool = false, range_end: float = MID) -> void:
	if not _types.has(name):
		_types[name] = {"mesh": mesh, "mat": mat, "shadow": shadow, "range": range_end}
		_items[name] = []


## Huecos de los muñecos poseídos de main.gd (ronda 13): lo que caería ahí no se pone.
var keep_out: Array = []   # Vector2(x, z)


func _put(name: String, t: Transform3D) -> void:
	for k in keep_out:
		var ko: Vector2 = k
		if absf(t.origin.x - ko.x) < 5.0 and absf(t.origin.z - ko.y) < 5.0 and t.origin.y < LOW + 9.0:
			return
	_items[name].append(t)


func _finish() -> void:
	for name in _types:
		var items: Array = _items[name]
		if items.is_empty():
			continue
		var chunks: Dictionary = {}
		for t in items:
			var k: int = int(floor(-(t as Transform3D).origin.z / CHUNK))
			if not chunks.has(k):
				chunks[k] = []
			chunks[k].append(t)
		var ty: Dictionary = _types[name]
		for k in chunks:
			var list: Array = chunks[k]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = ty["mesh"]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			if ty["mat"] != null:
				mi.material_override = ty["mat"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ty["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if float(ty["range"]) > 0.0:
				mi.visibility_range_end = float(ty["range"])
				mi.visibility_range_end_margin = 8.0
			root.add_child(mi)


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.position = pos
	return mi


## Prisma de sección trapecio a lo largo de Z (techo en y = 0): loma de arena, muro inclinado
static func prism(top_w: float, bot_w: float, h: float, length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0: float = length * 0.5
	var z1: float = -length * 0.5
	for sd in [-1.0, 1.0]:
		var s: float = sd
		var a := Vector3(s * top_w * 0.5, 0.0, 0.0)
		var b := Vector3(s * bot_w * 0.5, -h, 0.0)
		var n := Vector3(s * h, (bot_w - top_w) * 0.5, 0.0).normalized()
		var q: Array = [a + Vector3(0, 0, z0), b + Vector3(0, 0, z0), b + Vector3(0, 0, z1), a + Vector3(0, 0, z1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.add_vertex(q[i])
	return st.commit()


## Hoja curvada (tira de 7 tramos que se dobla hacia delante y con el nervio en V). Mide 1 de
## ancho y 1 de largo: se escala en cada copia. Base en el origen, crece hacia +Y y cae hacia +Z.
static func leaf_mesh(bend: float, fold: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_seg: int = 7
	var pts: Array = []
	var p := Vector3.ZERO
	for i in n_seg + 1:
		var s: float = float(i) / float(n_seg)
		pts.append(p)
		var th: float = bend * s * s
		p += Vector3(0.0, cos(th), sin(th)) / float(n_seg)
	for i in n_seg:
		var s0: float = float(i) / float(n_seg)
		var s1: float = float(i + 1) / float(n_seg)
		var c0: Vector3 = pts[i]
		var c1: Vector3 = pts[i + 1]
		var dir: Vector3 = (c1 - c0).normalized()
		var nrm: Vector3 = Vector3.RIGHT.cross(dir).normalized()
		var verts: Array = []
		for c in [[c0, s0], [c1, s1]]:
			var cc: Vector3 = c[0]
			var ss: float = c[1]
			for u in [0.0, 0.5, 1.0]:
				var x: float = (u - 0.5)
				var lift: float = absf(x) * fold
				verts.append([cc + Vector3(x, 0, 0) - nrm * lift, Vector2(u, 1.0 - ss)])
		# 0 1 2 (abajo) / 3 4 5 (arriba)
		for tri in [[0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5]]:
			for k in tri:
				st.set_normal(nrm)
				st.set_uv(verts[k][1])
				st.add_vertex(verts[k][0])
	return st.commit()


func _ground(mat: Material, width: float = 120.0) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, total + 140.0)
	_mesh(pm, mat, Vector3(0, LOW - 0.02, -total * 0.5 + 40.0))


func _side_walls(mat: Material, x: float, h: float = 70.0) -> void:
	var zc: float = -total * 0.5 + 30.0
	for s in [-1.0, 1.0]:
		var w := BoxMesh.new()
		w.size = Vector3(1.0, h, total + 160.0)
		_mesh(w, mat, Vector3(s * x, LOW + h * 0.5 - 2.0, zc))


## Recorre los dos lados del nivel: callback(x_signo, z) cada `step` metros con algo de azar
func _each_side(z_from: float, step_min: float, step_max: float, cb: Callable) -> void:
	var z: float = z_from
	while z > -total:
		for s in [-1.0, 1.0]:
			cb.call(s, z + r.randf_range(-2.0, 2.0))
		z -= r.randf_range(step_min, step_max)


# ============================================================ ARENERO (desierto del patio)

func _sandbox() -> void:
	var sand := tex("arena", 1.0 / 7.0, 0.95)
	_ground(sand, 70.0)
	# pista: camino de arena apretada con las rodadas de un camión de juguete
	var trail := tex("arena_camino", 1.0 / (HALF * 2.0), 0.95, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0))
	var top := BoxMesh.new()
	top.size = Vector3(HALF * 2 + 1.0, 0.06, total)
	_mesh(top, trail, Vector3(0, 0.0, -total * 0.5 + 30))
	# la pista va por encima de una loma de arena (los gigantes salen de ella)
	_mesh(prism(HALF * 2 + 1.4, HALF * 2 + 22.0, -LOW + 0.6, total), tex("arena", 1.0 / 7.0, 0.95, Color("#F2E2C4")), Vector3(0, -0.03, -total * 0.5 + 30))
	# bordes: caballones de arena y cuerda con estacas de madera
	var berm := MeshKit.cylinder(0.42, total, 10)
	for s in [-1.0, 1.0]:
		var bm := _mesh(berm, sand, Vector3(s * (HALF + 0.45), 0.0, -total * 0.5 + 30))
		bm.rotation.x = PI * 0.5
		bm.scale = Vector3(1.0, 1.0, 0.55)
		var rope := MeshKit.cylinder(0.045, total, 6)
		var rm := _mesh(rope, flat_mat(Color("#E8D3A0"), 0.9), Vector3(s * (HALF + 0.62), 0.78, -total * 0.5 + 30))
		rm.rotation.x = PI * 0.5
	_type("estaca", cached("estaca", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.08, 1.0, 6), Vector3(0, 0.45, 0), Color("#B9864E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.cylinder(0.11, 0.1, 6), Vector3(0, 0.78, 0), Color("#8A5A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, NEAR)
	var zz: float = 30.0
	while zz > -total + 30.0:
		for s in [-1.0, 1.0]:
			_put("estaca", xf(Vector3(s * (HALF + 0.62), 0.0, zz)))
		zz -= 2.5
	# marco de madera del arenero y césped por fuera, con valla blanca y flores gigantes
	var wood := tex("madera", 1.0 / 9.0, 0.6)
	var zc: float = -total * 0.5 + 30.0
	for s in [-1.0, 1.0]:
		var fr := BoxMesh.new()
		fr.size = Vector3(2.4, 10.0, total + 170.0)
		_mesh(fr, wood, Vector3(s * 26.0, LOW + 4.0, zc), true)
		var cap := BoxMesh.new()
		cap.size = Vector3(3.4, 0.6, total + 170.0)
		_mesh(cap, tex("madera", 1.0 / 9.0, 0.5, Color("#FFE9C8")), Vector3(s * 26.0, LOW + 9.3, zc))
		var lawn := PlaneMesh.new()
		lawn.size = Vector2(70.0, total + 170.0)
		_mesh(lawn, tex("cesped", 1.0 / 6.0, 0.95), Vector3(s * (27.2 + 35.0), LOW + 0.5, zc))
	var end := BoxMesh.new()
	end.size = Vector3(54.4, 10.0, 2.4)
	_mesh(end, wood, Vector3(0, LOW + 4.0, -total - 18.0), true)
	# seto al fondo
	var hedge := BoxMesh.new()
	hedge.size = Vector3(220.0, 34.0, 8.0)
	_mesh(hedge, tex("cesped", 1.0 / 5.0, 1.0, Color("#3E7F3A")), Vector3(0, LOW + 16.0, -total - 70.0))
	_sandbox_fence()
	_sandbox_props()


func _sandbox_fence() -> void:
	_type("piquete", cached("piquete", func() -> Mesh: return toy([
		P(MeshKit.box(Vector3(1.0, 11.0, 0.3)), Vector3(0, 5.5, 0), Color("#F7F4EC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.cylinder(0.72, 0.3, 4, 0.0), Vector3(0, 11.3, 0), Color("#F7F4EC"), Vector3(1.0, 1.4, 0.42), Vector3(0, 45, 0), MeshKit.MATTE)])), null, false, 0.0)
	_type("travesano", cached("travesano", func() -> Mesh: return toy([
		P(MeshKit.box(Vector3(0.3, 0.8, 8.0)), Vector3(0, 3.0, 0), Color("#ECE6D8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.box(Vector3(0.3, 0.8, 8.0)), Vector3(0, 8.0, 0), Color("#ECE6D8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, 0.0)
	var z: float = 40.0
	var k: int = 0
	while z > -total - 60.0:
		for s in [-1.0, 1.0]:
			_put("piquete", xf(Vector3(s * 47.0, LOW + 0.5, z), PI * 0.5))
			if k % 5 == 0:
				_put("travesano", xf(Vector3(s * 46.7, LOW + 0.5, z - 4.0)))
		z -= 1.6
		k += 1
	# flores y matas en el césped (entre el marco y la valla)
	var cols := [Color("#FF4F6E"), Color("#FFD23F"), Color("#FF8BC2"), Color("#FF8A2B"), Color("#B07CFF")]
	for i in cols.size():
		var c: Color = cols[i]
		_type("tulipan%d" % i, cached("tulipan%d" % i, func() -> Mesh: return _tulip_mesh(c)))
	_type("margarita", cached("margarita", func() -> Mesh: return _daisy_mesh()))
	_type("mata", cached("mata", func() -> Mesh: return MeshKit.sphere(1.0, 12, 7)), tex("cesped", 1.0 / 4.0, 1.0, Color("#5E9C46"), 1.5))
	z = 20.0
	while z > -total - 20.0:
		for s in [-1.0, 1.0]:
			var x: float = s * r.randf_range(29.5, 43.0)
			var pick: float = r.randf()
			var zz: float = z + r.randf_range(-3.0, 3.0)
			if pick < 0.5:
				_put("tulipan%d" % r.randi_range(0, cols.size() - 1), xf(Vector3(x, LOW + 0.5, zz), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(0.8, 1.25), r.randf_range(-0.12, 0.12), r.randf_range(-0.12, 0.12)))
			elif pick < 0.75:
				_put("margarita", xf(Vector3(x, LOW + 0.5, zz), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(0.8, 1.2), r.randf_range(-0.15, 0.15)))
			else:
				for q in 3:
					var sc: float = r.randf_range(2.5, 4.5)
					_put("mata", xf(Vector3(x + r.randf_range(-2.5, 2.5), LOW + 0.5 + sc * 0.4, zz + r.randf_range(-3, 3)), 0.0, Vector3(sc, sc * 0.85, sc)))
		z -= r.randf_range(5.0, 8.0)


static func _tulip_mesh(c: Color) -> ArrayMesh:
	var g := Color("#3E9B3A")
	var p: Array = [P(MeshKit.cylinder(0.22, 13.0, 8), Vector3(0, 6.5, 0), g)]
	p.append(MeshKit.ellip(Vector3(0.9, 3.5, 0), Vector3(0.5, 3.6, 0.25), Color("#4FAE45"), Vector3(0, 0, -16), MeshKit.PLASTIC, 8))
	p.append(MeshKit.ellip(Vector3(-0.8, 2.6, 0.2), Vector3(0.45, 3.0, 0.22), Color("#4FAE45"), Vector3(0, 30, 18), MeshKit.PLASTIC, 8))
	for i in 5:
		var a: float = TAU * float(i) / 5.0
		p.append(MeshKit.ellip(Vector3(cos(a) * 0.55, 14.2, sin(a) * 0.55), Vector3(0.85, 1.7, 0.55), c, Vector3(0, -rad_to_deg(a), 10), MeshKit.PLASTIC, 9))
	p.append(MeshKit.ellip(Vector3(0, 13.6, 0), Vector3(0.9, 0.9, 0.9), c.darkened(0.15), Vector3.ZERO, MeshKit.PLASTIC, 10))
	return toy(p)


static func _daisy_mesh() -> ArrayMesh:
	var p: Array = [P(MeshKit.cylinder(0.18, 10.0, 8), Vector3(0, 5.0, 0), Color("#3E9B3A"))]
	for i in 9:
		var a: float = TAU * float(i) / 9.0
		p.append(MeshKit.ellip(Vector3(cos(a) * 1.25, 10.1, sin(a) * 1.25), Vector3(1.0, 0.12, 0.4), Color("#FFFFFF"), Vector3(0, -rad_to_deg(a), 8), MeshKit.PLASTIC, 6))
	p.append(MeshKit.ellip(Vector3(0, 10.2, 0), Vector3(0.65, 0.35, 0.65), Color("#FFC21A"), Vector3.ZERO, MeshKit.PLASTIC, 10))
	return toy(p)


func _sandbox_props() -> void:
	var sand_m := tex("arena", 1.0 / 7.0, 0.95)
	var damp := tex("arena", 1.0 / 3.0, 0.9, Color("#E3C79A"), 1.2)
	_type("duna", cached("duna", func() -> Mesh: return MeshKit.sphere(1.0, 14, 7)), sand_m)
	_type("castillo", cached("castillo", func() -> Mesh: return _castle_mesh()), damp, true)
	_type("bandera", cached("bandera", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.05, 2.2, 6), Vector3(0, 1.1, 0), Color("#E9D2A6"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.box(Vector3(0.06, 0.6, 0.9)), Vector3(0, 1.85, 0.45), Color("#FF3B4E"))])), null, false, NEAR)
	_type("estrella", cached("estrella", func() -> Mesh: return _star_mesh()), damp, false, NEAR)
	var bucket_cols := [Color("#FF4F5E"), Color("#2FA8FF"), Color("#FFD23F"), Color("#3FBF3F")]
	for i in bucket_cols.size():
		var bc: Color = bucket_cols[i]
		_type("cubo%d" % i, cached("cubo%d" % i, func() -> Mesh: return _bucket_mesh(bc)), null, true)
		_type("pala%d" % i, cached("pala%d" % i, func() -> Mesh: return _spade_mesh(bc)), null, true, NEAR)
		_type("molde%d" % i, cached("molde%d" % i, func() -> Mesh: return _mold_mesh(bc)), null, false, NEAR)
	_type("molinillo", cached("molinillo", func() -> Mesh: return _pinwheel_mesh()), null, true, NEAR)
	_type("camion", cached("camion", func() -> Mesh: return _truck_mesh()), null, true)
	_type("piedra", cached("piedra", func() -> Mesh: return toy([MeshKit.ellip(Vector3.ZERO, Vector3.ONE, Color("#9C948A"), Vector3.ZERO, MeshKit.MATTE, 8)])), null, false, NEAR)
	_type("piedra2", cached("piedra2", func() -> Mesh: return toy([MeshKit.ellip(Vector3.ZERO, Vector3.ONE, Color("#C9B9A6"), Vector3.ZERO, MeshKit.MATTE, 8)])), null, false, NEAR)
	_type("concha", cached("concha", func() -> Mesh: return _shell_mesh()), null, false, NEAR)
	# lomas de arena a los dos lados (dan relieve de dunas)
	var z: float = 25.0
	while z > -total - 10.0:
		for s in [-1.0, 1.0]:
			var x: float = s * r.randf_range(12.0, 23.0)
			_put("duna", xf(Vector3(x, LOW - 0.4, z + r.randf_range(-4, 4)), r.randf_range(0, PI), Vector3(r.randf_range(5.0, 9.0), r.randf_range(1.2, 2.8), r.randf_range(6.0, 11.0))))
		z -= r.randf_range(9.0, 14.0)
	# juguetes del arenero
	var f := func(s: float, zq: float) -> void:
		var x: float = s * r.randf_range(10.0, 22.0)
		var y: float = LOW
		var pick: float = r.randf()
		var ci: int = r.randi_range(0, bucket_cols.size() - 1)
		var yaw: float = r.randf_range(0, TAU)
		if pick < 0.2:
			var sc: float = r.randf_range(1.6, 2.4)
			_put("castillo", xf(Vector3(x, y - 0.1, zq), yaw, Vector3.ONE * sc))
			_put("bandera", xf(Vector3(x, y + 4.2 * sc, zq), r.randf_range(0, TAU), Vector3.ONE * sc * 0.9))
		elif pick < 0.4:
			_put("cubo%d" % ci, xf(Vector3(x, y, zq), yaw, Vector3.ONE * r.randf_range(1.6, 2.2), r.randf_range(-0.1, 0.1)))
			_put("pala%d" % ((ci + 1) % bucket_cols.size()), xf(Vector3(x + r.randf_range(-3, 3), y + 0.8, zq + r.randf_range(2.5, 4.0)), r.randf_range(0, TAU), Vector3.ONE * 1.8, -1.2, r.randf_range(-0.3, 0.3)))
		elif pick < 0.5:
			# cubo volcado y su torre de arena al lado
			_put("cubo%d" % ci, xf(Vector3(x, y + 1.6, zq), yaw, Vector3.ONE * 1.9, PI * 0.5 - 0.05))
			_put("estrella", xf(Vector3(x + s * 3.5, y, zq - 3.0), yaw, Vector3.ONE * 2.0))
		elif pick < 0.6:
			_put("molde%d" % ci, xf(Vector3(x, y + 0.05, zq), yaw, Vector3.ONE * r.randf_range(1.8, 2.4)))
			_put("estrella", xf(Vector3(x + r.randf_range(2, 4), y, zq + r.randf_range(-3, 3)), yaw, Vector3.ONE * 2.0))
		elif pick < 0.7:
			_put("molinillo", xf(Vector3(x, y, zq), r.randf_range(-0.4, 0.4) + (0.0 if s < 0 else PI), Vector3.ONE * r.randf_range(1.6, 2.2), r.randf_range(-0.15, 0.05)))
		elif pick < 0.78:
			_put("camion", xf(Vector3(x, y + 0.02, zq), yaw, Vector3.ONE * r.randf_range(1.7, 2.0)))
		elif pick < 0.9:
			for q in r.randi_range(3, 6):
				var sc: float = r.randf_range(0.5, 1.4)
				_put("piedra" if r.randf() < 0.6 else "piedra2", xf(Vector3(x + r.randf_range(-3, 3), y + sc * 0.3, zq + r.randf_range(-3, 3)), r.randf_range(0, TAU), Vector3(sc, sc * 0.6, sc * 0.85)))
		else:
			for q in r.randi_range(2, 4):
				_put("concha", xf(Vector3(x + r.randf_range(-3, 3), y + 0.05, zq + r.randf_range(-3, 3)), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(0.9, 1.4)))
	_each_side(15.0, 5.5, 8.5, f)


static func _castle_mesh() -> ArrayMesh:
	# castillo de arena de cubo: torreones troncocónicos con almenas, muralla y torre del homenaje
	var w := Color("#FFFFFF")
	var p: Array = []
	p.append(P(MeshKit.cylinder(2.4, 1.0, 16, 2.1), Vector3(0, 0.5, 0), w))
	for i in 4:
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		var c := Vector3(cos(a) * 1.7, 0.0, sin(a) * 1.7)
		p.append(P(MeshKit.cylinder(0.75, 2.4, 12, 0.6), c + Vector3(0, 2.0, 0), w))
		for k in 5:
			var b: float = TAU * float(k) / 5.0
			p.append(P(MeshKit.box(Vector3(0.28, 0.32, 0.28)), c + Vector3(cos(b) * 0.5, 3.35, sin(b) * 0.5), w))
	for i in 4:
		var a2: float = TAU * float(i) / 4.0
		p.append(P(MeshKit.box(Vector3(2.4, 1.3, 0.4)), Vector3(cos(a2) * 1.7, 1.6, sin(a2) * 1.7), w, Vector3.ONE, Vector3(0, -rad_to_deg(a2) + 90, 0)))
	p.append(P(MeshKit.cylinder(0.95, 3.4, 14, 0.8), Vector3(0, 2.6, 0), w))
	p.append(P(MeshKit.cylinder(0.85, 0.5, 14, 0.85), Vector3(0, 4.45, 0), w))
	return MeshKit.merge([[p, MeshKit.MATTE, MeshKit.toy_mat()]])


static func _star_mesh() -> ArrayMesh:
	var p: Array = [P(MeshKit.cylinder(0.55, 0.5, 10), Vector3(0, 0.25, 0), Color.WHITE)]
	for i in 5:
		var a: float = TAU * float(i) / 5.0
		p.append(MeshKit.ellip(Vector3(cos(a) * 0.75, 0.2, sin(a) * 0.75), Vector3(0.75, 0.25, 0.3), Color.WHITE, Vector3(0, -rad_to_deg(a), 0), MeshKit.MATTE, 8))
	return MeshKit.merge([[p, MeshKit.MATTE, MeshKit.toy_mat()]])


static func _bucket_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	p.append(P(MeshKit.cylinder(0.75, 1.7, 18, 1.0), Vector3(0, 0.85, 0), c))
	p.append(P(MeshKit.cylinder(1.06, 0.16, 18), Vector3(0, 1.68, 0), c.lightened(0.15)))
	p.append(P(MeshKit.cylinder(0.92, 0.04, 18), Vector3(0, 1.5, 0), Color("#E3C79A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(P(MeshKit.cylinder(0.68, 0.06, 16), Vector3(0, 0.02, 0), c.darkened(0.2)))
	# asa
	for i in 4:
		var a0: float = PI * float(i) / 4.0
		var a1: float = PI * float(i + 1) / 4.0
		p.append(P(MeshKit.cylinder(0.05, Vector3(cos(a0) - cos(a1), sin(a0) - sin(a1), 0).length() + 0.06, 6), Vector3((cos(a0) + cos(a1)) * 0.5, 1.7 + (sin(a0) + sin(a1)) * 0.5, 0), Color("#F5F5F5"), Vector3.ONE, Vector3(0, 0, rad_to_deg((a0 + a1) * 0.5))))
	return toy(p)


static func _spade_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	p.append(P(MeshKit.cylinder(0.09, 2.2, 8), Vector3(0, 1.1, 0), c))
	p.append(P(MeshKit.box(Vector3(0.5, 0.2, 0.18)), Vector3(0, 2.25, 0), c.lightened(0.2)))
	p.append(MeshKit.ellip(Vector3(0, -0.45, 0), Vector3(0.48, 0.65, 0.08), c, Vector3.ZERO, MeshKit.PLASTIC, 12))
	return toy(p)


static func _mold_mesh(c: Color) -> ArrayMesh:
	# molde de estrella de mar visto desde arriba, boca abajo
	var p: Array = [P(MeshKit.cylinder(0.5, 0.4, 10), Vector3(0, 0.2, 0), c)]
	for i in 5:
		var a: float = TAU * float(i) / 5.0 + 0.3
		p.append(MeshKit.ellip(Vector3(cos(a) * 0.7, 0.18, sin(a) * 0.7), Vector3(0.72, 0.2, 0.28), c, Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 8))
	return toy(p)


static func _pinwheel_mesh() -> ArrayMesh:
	var p: Array = [P(MeshKit.cylinder(0.06, 4.0, 6), Vector3(0, 2.0, 0), Color("#F2F2F2"))]
	var cols := [Color("#FF4F6E"), Color("#FFD23F"), Color("#2FA8FF"), Color("#3FBF3F")]
	for i in 4:
		var a: float = TAU * float(i) / 4.0
		p.append(P(MeshKit.box(Vector3(0.05, 0.9, 0.55)), Vector3(0.12, 4.0 + cos(a) * 0.45, sin(a) * 0.45), cols[i], Vector3.ONE, Vector3(rad_to_deg(a) + 30, 0, 0)))
	p.append(P(MeshKit.sphere(0.12, 8, 5), Vector3(0.2, 4.0, 0), Color("#FFFFFF")))
	return toy(p)


static func _truck_mesh() -> ArrayMesh:
	# volquete de juguete (mira hacia +X): cabina amarilla, caja abierta con arena y ruedas gordas
	var y := Color("#FFC21A")
	var o := Color("#FF8A1A")
	var p: Array = []
	p.append(P(MeshKit.box(Vector3(3.4, 0.3, 1.3)), Vector3(-0.1, 0.62, 0), Color("#3A3F48")))
	p.append(P(MeshKit.box(Vector3(1.1, 0.9, 1.5)), Vector3(1.15, 1.2, 0), y))
	p.append(P(MeshKit.box(Vector3(0.75, 0.55, 1.42)), Vector3(1.05, 1.82, 0), y))
	p.append(P(MeshKit.box(Vector3(0.05, 0.42, 1.2)), Vector3(1.44, 1.84, 0), Color("#9FE3FF")))
	p.append(P(MeshKit.box(Vector3(0.6, 0.4, 0.05)), Vector3(1.05, 1.85, 0.72), Color("#9FE3FF")))
	p.append(P(MeshKit.box(Vector3(0.6, 0.4, 0.05)), Vector3(1.05, 1.85, -0.72), Color("#9FE3FF")))
	p.append(P(MeshKit.box(Vector3(0.2, 0.3, 1.55)), Vector3(1.75, 0.85, 0), Color("#D0D0D0")))
	for sz in [-0.5, 0.5]:
		p.append(P(MeshKit.sphere(0.12, 8, 5), Vector3(1.72, 1.15, sz), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	# caja volquete inclinada hacia atrás
	var tilt := Vector3(0, 0, 10)
	var bc := Vector3(-0.75, 1.35, 0)
	p.append(P(MeshKit.box(Vector3(2.1, 0.12, 1.5)), bc, o, Vector3.ONE, tilt))
	p.append(P(MeshKit.box(Vector3(2.1, 0.7, 0.1)), bc + Vector3(0, 0.38, 0.72), o, Vector3.ONE, tilt))
	p.append(P(MeshKit.box(Vector3(2.1, 0.7, 0.1)), bc + Vector3(0, 0.38, -0.72), o, Vector3.ONE, tilt))
	p.append(P(MeshKit.box(Vector3(0.12, 0.95, 1.5)), bc + Vector3(1.02, 0.55, 0), o, Vector3.ONE, tilt))
	p.append(MeshKit.ellip(bc + Vector3(-0.1, 0.42, 0), Vector3(0.95, 0.32, 0.62), Color("#E8CB94"), tilt, MeshKit.MATTE, 12))
	for sx in [-1.2, -0.35, 1.15]:
		for sz in [-0.8, 0.8]:
			p.append(P(MeshKit.cylinder(0.5, 0.42, 12), Vector3(sx, 0.5, sz), Color("#2A2A2A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
			p.append(P(MeshKit.cylinder(0.25, 0.44, 10), Vector3(sx, 0.5, sz), Color("#E8344E"), Vector3.ONE, Vector3(90, 0, 0)))
	return toy(p)


static func _shell_mesh() -> ArrayMesh:
	var p: Array = []
	for i in 5:
		var a: float = lerp(-1.0, 1.0, float(i) / 4.0)
		p.append(MeshKit.ellip(Vector3(sin(a) * 0.35, 0.12, cos(a) * 0.35 - 0.2), Vector3(0.18, 0.12, 0.6), Color("#FFD9C2").lerp(Color("#FF9E8A"), float(i % 2) * 0.6), Vector3(0, rad_to_deg(a), 0), MeshKit.PLASTIC, 6))
	return toy(p)


# ============================================================ CIUDAD DE BLOQUES

const CITY_COLS := ["#E8344E", "#FFD23F", "#2FA8FF", "#3FBF3F", "#FF9A1F", "#F4F4F4", "#8E6CFF"]


func _city() -> void:
	_ground(tex("placa", 1.0 / 3.0, 0.5, Color("#BFC5CF"), 1.0), 130.0)
	# autopista elevada: asfalto con líneas, quitamiedos de piezas rojas y blancas, pilares
	var road := BoxMesh.new()
	road.size = Vector3(HALF * 2 + 1.0, 0.06, total)
	var zc: float = -total * 0.5 + 30.0
	_mesh(road, tex("asfalto", 1.0 / 5.0, 0.9, Color.WHITE, 1.2), Vector3(0, 0.0, zc))
	var deck := BoxMesh.new()
	deck.size = Vector3(HALF * 2 + 1.4, 1.6, total)
	_mesh(deck, tex("ladrillo", 1.0 / 9.6, 0.55, Color("#C9CED8")), Vector3(0, -0.83, zc), true)
	for s in [-1.0, 1.0]:
		var line := BoxMesh.new()
		line.size = Vector3(0.18, 0.08, total)
		_mesh(line, flat_mat(Color("#F4F4F4"), 0.5), Vector3(s * (HALF - 0.35), 0.01, zc))
	_type("pilar", cached("pilar", func() -> Mesh: return MeshKit.box(Vector3(1.0, 1.0, 1.0))), tex("ladrillo", 1.0 / 9.6, 0.55, Color("#AEB4BF")), true)
	var z: float = 24.0
	while z > -total + 30.0:
		for s in [-1.0, 1.0]:
			_put("pilar", xf(Vector3(s * 3.0, LOW + (-LOW - 1.6) * 0.5, z), 0.0, Vector3(2.0, -LOW - 1.6, 2.0)))
		z -= 16.0
	for c in ["r", "w"]:
		var col: Color = Color("#E8344E") if c == "r" else Color("#F4F4F4")
		_type("rail_" + c, cached("rail_" + c, func() -> Mesh: return _brick_mesh(Vector3(0.5, 0.6, 1.5), col, 1, 2)), null, true, 0.0)
	z = 30.0
	var k: int = 0
	while z > -total + 30.0:
		for s in [-1.0, 1.0]:
			_put("rail_r" if k % 2 == 0 else "rail_w", xf(Vector3(s * (HALF + 0.42), 0.0, z)))
		z -= 1.55
		k += 1
	# calles a los dos lados, con aceras y líneas
	var asph := tex("asfalto", 1.0 / 5.0, 0.9)
	var walk := tex("placa", 1.0 / 2.0, 0.5, Color("#E4E6EA"))
	for s in [-1.0, 1.0]:
		var st := BoxMesh.new()
		st.size = Vector3(6.0, 0.1, total + 150.0)
		_mesh(st, asph, Vector3(s * 12.5, LOW + 0.05, zc - 10.0))
		for e in [-1.0, 1.0]:
			var curb := BoxMesh.new()
			curb.size = Vector3(1.6, 0.35, total + 150.0)
			_mesh(curb, walk, Vector3(s * 12.5 + e * 3.8, LOW + 0.17, zc - 10.0))
	_type("raya", cached("raya", func() -> Mesh: return MeshKit.box(Vector3(0.16, 0.04, 1.4))), flat_mat(Color("#F4F4F4"), 0.5), false, NEAR)
	z = 30.0
	while z > -total - 60.0:
		for s in [-1.0, 1.0]:
			_put("raya", xf(Vector3(s * 12.5, LOW + 0.11, z)))
		z -= 3.2
	_city_blocks()
	_city_street()
	# paredes del cuarto con nubes pintadas (la ciudad está en un rincón del cuarto de juegos)
	_side_walls(flat_mat(Color("#9ED3FF"), 0.9), 42.0, 80.0)
	_type("nube", cached("nube", func() -> Mesh: return toy([
		MeshKit.ellip(Vector3(0, 0, 0), Vector3(4.0, 2.2, 0.4), Color("#FFFFFF"), Vector3.ZERO, MeshKit.MATTE, 12),
		MeshKit.ellip(Vector3(3.2, -0.6, 0), Vector3(2.8, 1.6, 0.4), Color("#FFFFFF"), Vector3.ZERO, MeshKit.MATTE, 12),
		MeshKit.ellip(Vector3(-3.0, -0.7, 0), Vector3(2.6, 1.5, 0.4), Color("#FFFFFF"), Vector3.ZERO, MeshKit.MATTE, 12)])))
	z = 10.0
	while z > -total:
		for s in [-1.0, 1.0]:
			_put("nube", xf(Vector3(s * 41.4, r.randf_range(16.0, 40.0), z + r.randf_range(-8, 8)), PI * 0.5, Vector3.ONE * r.randf_range(1.0, 1.8)))
		z -= r.randf_range(22.0, 34.0)
	var back := BoxMesh.new()
	back.size = Vector3(170.0, 90.0, 2.0)
	_mesh(back, flat_mat(Color("#9ED3FF"), 0.9), Vector3(0, 30.0, -total - 40.0))


## Pieza de construcción: caja con tetones arriba (nx x nz)
static func _brick_mesh(sz: Vector3, c: Color, nx: int, nz: int) -> ArrayMesh:
	var p: Array = [P(MeshKit.box(sz), Vector3(0, sz.y * 0.5, 0), c)]
	for i in nx:
		for j in nz:
			var px: float = (float(i) + 0.5) / float(nx) * sz.x - sz.x * 0.5
			var pz: float = (float(j) + 0.5) / float(nz) * sz.z - sz.z * 0.5
			p.append(P(MeshKit.cylinder(minf(sz.x / float(nx), sz.z / float(nz)) * 0.3, 0.16, 8), Vector3(px, sz.y + 0.08, pz), c))
	return toy(p)


func _city_blocks() -> void:
	for i in CITY_COLS.size():
		var c := Color(CITY_COLS[i])
		_type("edif%d" % i, cached("edif_box", func() -> Mesh: return MeshKit.box(Vector3.ONE)), tex("ladrillo", 1.0 / 9.6, 0.45, c, 1.0), true)
		_type("teton%d" % i, cached("teton%d" % i, func() -> Mesh: return toy([P(MeshKit.cylinder(0.75, 0.55, 10), Vector3(0, 0.275, 0), c)])))
	_type("ventana", cached("ventana", func() -> Mesh:
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		return q), _window_mat())
	_type("deposito", cached("deposito", func() -> Mesh: return toy([
		P(MeshKit.cylinder(1.1, 1.8, 14), Vector3(0, 2.2, 0), Color("#A86A3C"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.cylinder(1.25, 0.9, 14, 0.0), Vector3(0, 3.55, 0), Color("#7A4A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.cylinder(0.08, 1.3, 6), Vector3(0.8, 0.65, 0.8), Color("#555555")),
		P(MeshKit.cylinder(0.08, 1.3, 6), Vector3(-0.8, 0.65, -0.8), Color("#555555")),
		P(MeshKit.cylinder(0.08, 1.3, 6), Vector3(0.8, 0.65, -0.8), Color("#555555")),
		P(MeshKit.cylinder(0.08, 1.3, 6), Vector3(-0.8, 0.65, 0.8), Color("#555555"))])))
	_type("antena", cached("antena", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.08, 4.0, 6), Vector3(0, 2.0, 0), Color("#D0D0D0")),
		P(MeshKit.sphere(0.25, 8, 5), Vector3(0, 4.1, 0), Color("#FF3B3B"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])))
	for s in [-1.0, 1.0]:
		var sd: float = s
		var z: float = 22.0
		while z > -total - 40.0:
			var depth: float = r.randf_range(6.0, 11.0)
			var width: float = r.randf_range(7.0, 12.0)
			var h: float = r.randf_range(7.0, 26.0)
			var x0: float = 16.5 + width * 0.5 + r.randf_range(0.0, 2.0)
			var ci: int = r.randi_range(0, CITY_COLS.size() - 1)
			var center := Vector3(sd * x0, LOW, z - depth * 0.5)
			_put("edif%d" % ci, xf(center + Vector3(0, h * 0.5, 0), 0.0, Vector3(width, h, depth)))
			# a veces un cuerpo más estrecho encima, de otro color
			var top_h: float = h
			var top_w: float = width
			var top_d: float = depth
			var top_ci: int = ci
			if h > 12.0 and r.randf() < 0.45:
				var h2: float = r.randf_range(4.0, 9.0)
				top_w = width * 0.62
				top_d = depth * 0.7
				top_ci = (ci + r.randi_range(1, 5)) % CITY_COLS.size()
				_put("edif%d" % top_ci, xf(center + Vector3(0, h + h2 * 0.5, 0), 0.0, Vector3(top_w, h2, top_d)))
				top_h = h + h2
			# tetones del tejado (como una pieza gigante)
			var nx: int = maxi(int(top_w / 2.4), 1)
			var nz: int = maxi(int(top_d / 2.4), 1)
			for i in nx:
				for j in nz:
					var px: float = (float(i) + 0.5) / float(nx) * top_w - top_w * 0.5
					var pz: float = (float(j) + 0.5) / float(nz) * top_d - top_d * 0.5
					_put("teton%d" % top_ci, xf(center + Vector3(px, top_h, pz)))
			var extra: float = r.randf()
			if extra < 0.25:
				_put("deposito", xf(center + Vector3(sd * top_w * 0.2, top_h + 0.5, 0), r.randf_range(0, TAU)))
			elif extra < 0.45:
				_put("antena", xf(center + Vector3(-sd * top_w * 0.25, top_h + 0.5, top_d * 0.2)))
			# ventanas: en la fachada que mira a la pista y en la de delante
			var floors: int = int((h - 2.0) / 3.0)
			var cols_x: int = maxi(int((depth - 1.5) / 2.6), 1)
			for f in floors:
				var wy: float = LOW + 2.4 + float(f) * 3.0
				for c2 in cols_x:
					var wz: float = center.z - depth * 0.5 + (float(c2) + 0.5) * depth / float(cols_x)
					_put("ventana", Transform3D(Basis.from_euler(Vector3(0, -sd * PI * 0.5, 0)) * Basis.from_scale(Vector3(1.5, 1.8, 1.0)), Vector3(sd * (x0 - width * 0.5) - sd * 0.03, wy, wz)))
				var cols_f: int = maxi(int((width - 1.5) / 2.6), 1)
				for c3 in cols_f:
					var wx: float = center.x - width * 0.5 + (float(c3) + 0.5) * width / float(cols_f)
					_put("ventana", Transform3D(Basis.from_scale(Vector3(1.5, 1.8, 1.0)), Vector3(wx, wy, center.z + depth * 0.5 + 0.03)))
			z -= depth + r.randf_range(1.0, 4.0)


static func _window_mat() -> StandardMaterial3D:
	var key: String = "ventana_mat"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/ventana.png")
	m.roughness = 0.2
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.25
	_mat_cache[key] = m
	return m


func _city_street() -> void:
	var car_cols := [Color("#FF5F5F"), Color("#2FA8FF"), Color("#FFD23F"), Color("#3FBF3F"), Color("#FF9A1F"), Color("#F4F4F4")]
	for i in car_cols.size():
		var cc: Color = car_cols[i]
		_type("coche%d" % i, cached("coche_c%d" % i, func() -> Mesh: return _car_mesh(cc)), null, true)
	_type("arbol", cached("arbol", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.3, 2.4, 10), Vector3(0, 1.2, 0), Color("#8A5A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		MeshKit.ellip(Vector3(0, 3.6, 0), Vector3(1.7, 1.7, 1.7), Color("#3FBF3F"), Vector3.ZERO, MeshKit.PLASTIC, 12),
		MeshKit.ellip(Vector3(0.7, 4.4, 0.3), Vector3(1.0, 1.0, 1.0), Color("#63D85F"), Vector3.ZERO, MeshKit.PLASTIC, 10)])), null, true)
	_type("arbol2", cached("arbol2", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.28, 1.6, 10), Vector3(0, 0.8, 0), Color("#8A5A2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		P(MeshKit.cylinder(1.6, 1.8, 12, 0.0), Vector3(0, 2.4, 0), Color("#2A9F44")),
		P(MeshKit.cylinder(1.25, 1.6, 12, 0.0), Vector3(0, 3.5, 0), Color("#37B653")),
		P(MeshKit.cylinder(0.9, 1.4, 12, 0.0), Vector3(0, 4.5, 0), Color("#4CCB62"))])), null, true)
	_type("farola", cached("farola", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.12, 6.0, 8), Vector3(0, 3.0, 0), Color("#5A6270")),
		P(MeshKit.box(Vector3(1.4, 0.14, 0.14)), Vector3(0.6, 6.0, 0), Color("#5A6270")),
		P(MeshKit.box(Vector3(0.6, 0.25, 0.4)), Vector3(1.25, 5.85, 0), Color("#5A6270")),
		P(MeshKit.box(Vector3(0.5, 0.08, 0.32)), Vector3(1.25, 5.7, 0), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])))
	_type("semaforo", cached("semaforo", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.1, 4.2, 8), Vector3(0, 2.1, 0), Color("#3A3F48")),
		P(MeshKit.box(Vector3(0.5, 1.4, 0.45)), Vector3(0, 4.6, 0), Color("#2A2E35")),
		P(MeshKit.sphere(0.15, 8, 5), Vector3(0, 5.05, 0.24), Color("#FF3B3B"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		P(MeshKit.sphere(0.15, 8, 5), Vector3(0, 4.6, 0.24), Color("#FFC21A")),
		P(MeshKit.sphere(0.15, 8, 5), Vector3(0, 4.15, 0.24), Color("#2EE66B"))])))
	_type("cono", cached("cono2", func() -> Mesh: return toy([
		P(MeshKit.box(Vector3(0.9, 0.12, 0.9)), Vector3(0, 0.06, 0), Color("#FF7A1A")),
		P(MeshKit.cylinder(0.36, 1.1, 8, 0.06), Vector3(0, 0.65, 0), Color("#FF7A1A")),
		P(MeshKit.cylinder(0.27, 0.22, 8, 0.2), Vector3(0, 0.75, 0), Color("#FFFFFF"))])), null, false, NEAR)
	_type("parque", cached("parque", func() -> Mesh: return MeshKit.box(Vector3.ONE)), tex("placa", 1.0 / 3.0, 0.5, Color("#6CCB5F")))
	var z: float = 18.0
	while z > -total:
		for s in [-1.0, 1.0]:
			var sd: float = s
			var zq: float = z + r.randf_range(-2, 2)
			var pick: float = r.randf()
			# franja entre la autopista y la calle (x 7..9) y la propia calle
			if pick < 0.3:
				_put("parque", xf(Vector3(sd * 7.8, LOW + 0.05, zq - 3.0), 0.0, Vector3(2.6, 0.12, 9.0)))
				_put("arbol" if r.randf() < 0.5 else "arbol2", xf(Vector3(sd * 7.8, LOW + 0.1, zq - 1.0), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(1.0, 1.3)))
				_put("arbol" if r.randf() < 0.5 else "arbol2", xf(Vector3(sd * 7.8, LOW + 0.1, zq - 5.0), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(0.9, 1.2)))
			elif pick < 0.55:
				_put("farola", xf(Vector3(sd * 8.6, LOW + 0.3, zq), 0.0 if sd > 0 else PI))
			elif pick < 0.7:
				_put("semaforo", xf(Vector3(sd * 8.8, LOW + 0.3, zq), 0.0 if sd > 0 else PI))
			else:
				for q in r.randi_range(2, 4):
					_put("cono", xf(Vector3(sd * r.randf_range(10.2, 11.0), LOW + 0.1, zq - float(q) * 1.6), r.randf_range(0, 1)))
			# coches por la calle
			if r.randf() < 0.75:
				var lane: float = sd * 12.5 + (1.4 if r.randf() < 0.5 else -1.4)
				_put("coche%d" % r.randi_range(0, car_cols.size() - 1), xf(Vector3(lane, LOW + 0.1, zq - r.randf_range(0, 6)), PI * 0.5 + (0.0 if r.randf() < 0.5 else PI), Vector3.ONE * 1.25))
		z -= r.randf_range(9.0, 13.0)


static func _car_mesh(c: Color) -> ArrayMesh:
	# coche de juguete con tetones en el techo (mira hacia +X)
	var p: Array = []
	p.append(P(MeshKit.box(Vector3(2.6, 0.7, 1.4)), Vector3(0, 0.75, 0), c))
	p.append(P(MeshKit.box(Vector3(1.4, 0.6, 1.25)), Vector3(-0.2, 1.35, 0), c))
	p.append(P(MeshKit.box(Vector3(1.2, 0.45, 1.3)), Vector3(-0.2, 1.35, 0), Color("#9FE3FF")))
	for i in 2:
		p.append(P(MeshKit.cylinder(0.22, 0.12, 10), Vector3(-0.55 + float(i) * 0.7, 1.71, 0), c))
	for sx in [-0.85, 0.85]:
		for sz in [-0.72, 0.72]:
			p.append(P(MeshKit.cylinder(0.38, 0.3, 10), Vector3(sx, 0.38, sz), Color("#262626"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
			p.append(P(MeshKit.cylinder(0.18, 0.32, 8), Vector3(sx, 0.38, sz), Color("#E0E0E0"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(P(MeshKit.sphere(0.14, 8, 5), Vector3(1.3, 0.85, 0.45), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	p.append(P(MeshKit.sphere(0.14, 8, 5), Vector3(1.3, 0.85, -0.45), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	return toy(p)


# ============================================================ SELVA DE MACETAS

func _jungle() -> void:
	_ground(tex("tierra", 1.0 / 6.0, 0.95, Color.WHITE, 1.2), 110.0)
	var zc: float = -total * 0.5 + 30.0
	# pasarela de palitos de helado sobre cañas de bambú
	var under := BoxMesh.new()
	under.size = Vector3(HALF * 2 + 0.6, 0.2, total)
	_mesh(under, flat_mat(Color("#3A2616"), 1.0), Vector3(0, -0.2, zc))
	var stick_cols := [Color("#F1D3A0"), Color("#E9C68E"), Color("#F5DDB2")]
	for i in stick_cols.size():
		var sc: Color = stick_cols[i]
		_type("palito%d" % i, cached("palito%d" % i, func() -> Mesh: return toy([
			P(MeshKit.box(Vector3(HALF * 2 + 0.4, 0.14, 0.86)), Vector3(0, 0, 0), sc, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
			P(MeshKit.cylinder(0.43, 0.14, 12), Vector3(HALF + 0.2, 0, 0), sc, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
			P(MeshKit.cylinder(0.43, 0.14, 12), Vector3(-HALF - 0.2, 0, 0), sc, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, 0.0)
	var z: float = 30.0
	while z > -total + 30.0:
		_put("palito%d" % r.randi_range(0, stick_cols.size() - 1), xf(Vector3(r.randf_range(-0.12, 0.12), -0.04, z), r.randf_range(-0.025, 0.025)))
		z -= 0.98
	# cañas de bambú a los lados (borde de la pasarela) y postes hasta el suelo
	_type("bambu", cached("bambu", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.3, 6.0, 12), Vector3(0, 0, 0), Color("#B9CC4E"), Vector3.ONE, Vector3(90, 0, 0)),
		P(MeshKit.cylinder(0.34, 0.22, 12), Vector3(0, 0, 2.9), Color("#7FA032"), Vector3.ONE, Vector3(90, 0, 0)),
		MeshKit.ellip(Vector3(0.18, 0.22, 1.2), Vector3(0.06, 0.06, 0.9), Color("#D9E27A"), Vector3.ZERO, MeshKit.PLASTIC, 6)])), null, true, 0.0)
	_type("poste", cached("poste", func() -> Mesh: return toy([
		P(MeshKit.cylinder(0.32, 1.0, 12), Vector3(0, 0.5, 0), Color("#A9BE45")),
		P(MeshKit.cylinder(0.36, 0.08, 12), Vector3(0, 0.5, 0), Color("#7FA032"))])), null, true)
	z = 30.0
	var k: int = 0
	while z > -total + 30.0:
		for s in [-1.0, 1.0]:
			_put("bambu", xf(Vector3(s * (HALF + 0.55), 0.22, z - 3.0), 0.0, Vector3.ONE, 0.0, 0.0))
			if k % 2 == 0:
				_put("poste", xf(Vector3(s * (HALF + 0.55), LOW, z - 3.0), 0.0, Vector3(1.0, -LOW + 0.2, 1.0)))
		z -= 6.0
		k += 1
	_jungle_plants()
	_side_walls(flat_mat(Color("#E4EFD6"), 0.9), 40.0, 80.0)
	# ventanales con luz al fondo de las paredes
	var glow := QuadMesh.new()
	glow.size = Vector2(18.0, 26.0)
	z = -10.0
	while z > -total:
		for s in [-1.0, 1.0]:
			var g := _mesh(glow, MeshKit.glow_mat(Color("#FFF6D8"), 1.3), Vector3(s * 39.4, 22.0, z))
			g.rotation.y = -s * PI * 0.5
		z -= 70.0
	var back := BoxMesh.new()
	back.size = Vector3(170.0, 90.0, 2.0)
	_mesh(back, flat_mat(Color("#E4EFD6"), 0.9), Vector3(0, 30.0, -total - 40.0))


func _jungle_plants() -> void:
	var terra := tex("terracota", 1.0 / 4.0, 0.85, Color.WHITE, 1.0)
	_type("maceta", cached("maceta", func() -> Mesh: return MeshKit.cylinder(1.0, 1.0, 20, 1.25)), terra, true)
	_type("borde", cached("borde", func() -> Mesh: return MeshKit.cylinder(1.0, 1.0, 20)), terra, true)
	_type("tierra_m", cached("tierra_m", func() -> Mesh: return MeshKit.cylinder(1.0, 1.0, 20)), tex("tierra", 1.0 / 3.0, 0.95))
	_type("musgo", cached("musgo", func() -> Mesh: return MeshKit.sphere(1.0, 12, 6)), tex("musgo", 1.0 / 3.0, 1.0, Color.WHITE, 1.2))
	_type("hoja", cached("leaf_banana", func() -> Mesh: return leaf_mesh(1.6, 0.18)), leaf_mat("hoja"))
	_type("hoja_d", cached("leaf_banana", func() -> Mesh: return leaf_mesh(1.6, 0.18)), leaf_mat("hoja", Color("#9CC48A")))
	_type("monstera", cached("leaf_monstera", func() -> Mesh: return leaf_mesh(1.1, 0.1)), leaf_mat("hoja_partida"))
	_type("helecho", cached("leaf_fern", func() -> Mesh: return leaf_mesh(2.2, 0.05)), leaf_mat("helecho"))
	_type("tallo", cached("tallo", func() -> Mesh: return toy([P(MeshKit.cylinder(1.0, 1.0, 8, 0.7), Vector3(0, 0.5, 0), Color("#5E9C3A"))])))
	_type("seta", cached("seta", func() -> Mesh: return _mushroom_mesh()), null, false, NEAR)
	_type("piedra", cached("piedra", func() -> Mesh: return toy([MeshKit.ellip(Vector3.ZERO, Vector3.ONE, Color("#9C948A"), Vector3.ZERO, MeshKit.MATTE, 8)])), null, false, NEAR)
	_type("regadera", cached("regadera", func() -> Mesh: return _watering_can_mesh()), null, true, NEAR)
	# montículos de musgo y piedras por el suelo
	var z: float = 25.0
	while z > -total - 10.0:
		for s in [-1.0, 1.0]:
			_put("musgo", xf(Vector3(s * r.randf_range(7.0, 30.0), LOW - 0.3, z + r.randf_range(-4, 4)), r.randf_range(0, PI), Vector3(r.randf_range(3.0, 7.0), r.randf_range(0.7, 1.6), r.randf_range(3.0, 7.0))))
			if r.randf() < 0.5:
				for q in r.randi_range(2, 4):
					var sc: float = r.randf_range(0.5, 1.3)
					_put("piedra", xf(Vector3(s * r.randf_range(7.0, 28.0), LOW + sc * 0.25, z + r.randf_range(-4, 4)), r.randf_range(0, TAU), Vector3(sc, sc * 0.6, sc * 0.9)))
		z -= r.randf_range(6.0, 10.0)
	# macetas con plantas y plantas sueltas
	var f := func(s: float, zq: float) -> void:
		var pick: float = r.randf()
		if pick < 0.45:
			var x: float = s * r.randf_range(11.0, 24.0)
			var pr: float = r.randf_range(2.2, 3.4)
			var ph: float = pr * r.randf_range(1.5, 2.0)
			_put("maceta", xf(Vector3(x, LOW + ph * 0.5, zq), 0.0, Vector3(pr * 0.8, ph, pr * 0.8)))
			_put("borde", xf(Vector3(x, LOW + ph, zq), 0.0, Vector3(pr * 1.06, 0.7, pr * 1.06)))
			_put("tierra_m", xf(Vector3(x, LOW + ph + 0.3, zq), 0.0, Vector3(pr * 0.96, 0.1, pr * 0.96)))
			_plant(Vector3(x, LOW + ph + 0.3, zq), pr, r.randi_range(0, 2))
		elif pick < 0.8:
			_plant(Vector3(s * r.randf_range(8.0, 22.0), LOW, zq), r.randf_range(1.6, 2.6), 2 if r.randf() < 0.6 else 0)
		elif pick < 0.92:
			for q in r.randi_range(2, 4):
				_put("seta", xf(Vector3(s * r.randf_range(8.0, 20.0), LOW, zq + r.randf_range(-2, 2)), r.randf_range(0, TAU), Vector3.ONE * r.randf_range(1.0, 1.8)))
		else:
			_put("regadera", xf(Vector3(s * r.randf_range(10.0, 18.0), LOW, zq), r.randf_range(0, TAU), Vector3.ONE * 2.2))
	_each_side(15.0, 5.0, 8.0, f)
	# plantas altas junto a las paredes (llenan los lados)
	z = 20.0
	while z > -total:
		for s in [-1.0, 1.0]:
			_plant(Vector3(s * r.randf_range(27.0, 35.0), LOW, z + r.randf_range(-3, 3)), r.randf_range(4.0, 6.5), 0)
		z -= r.randf_range(10.0, 15.0)


## Planta: 0 platanera (hojas largas que se abren desde el centro), 1 costilla de Adán
## (hojas partidas con tallo), 2 helecho (frondas que caen en corona)
func _plant(at: Vector3, size: float, kind: int) -> void:
	if kind == 0:
		var n: int = r.randi_range(5, 7)
		for i in n:
			var yaw: float = TAU * float(i) / float(n) + r.randf_range(-0.3, 0.3)
			var L: float = size * r.randf_range(2.4, 3.4)
			_put("hoja" if r.randf() < 0.7 else "hoja_d", xf(at + Vector3(0, size * 0.3, 0), yaw, Vector3(size * 0.9, L, L), r.randf_range(-0.2, 0.25)))
		_put("tallo", xf(at, 0.0, Vector3(size * 0.16, size * 0.6, size * 0.16)))
	elif kind == 1:
		var n2: int = r.randi_range(6, 9)
		for i in n2:
			var yaw2: float = TAU * float(i) / float(n2) + r.randf_range(-0.25, 0.25)
			var hgt: float = size * r.randf_range(0.6, 1.6)
			var dir := Vector3(sin(yaw2), 0, cos(yaw2))
			_put("tallo", Transform3D(Basis.looking_at(dir * 0.5 + Vector3.UP, Vector3.FORWARD).rotated(Vector3.UP, 0.0) * Basis.from_euler(Vector3(-PI * 0.5, 0, 0)) * Basis.from_scale(Vector3(0.08, hgt * 1.15, 0.08)), at))
			var tip: Vector3 = at + (dir * 0.5 + Vector3.UP).normalized() * hgt
			_put("monstera", xf(tip, yaw2, Vector3(size * 1.3, size * 1.5, size * 1.5), r.randf_range(0.2, 0.6)))
	else:
		var n3: int = r.randi_range(9, 13)
		for i in n3:
			var yaw3: float = TAU * float(i) / float(n3) + r.randf_range(-0.2, 0.2)
			var L3: float = size * r.randf_range(1.6, 2.3)
			_put("helecho", xf(at + Vector3(0, 0.1, 0), yaw3, Vector3(size * 0.75, L3, L3), r.randf_range(0.0, 0.35)))


static func _mushroom_mesh() -> ArrayMesh:
	var p: Array = [P(MeshKit.cylinder(0.22, 1.0, 10, 0.18), Vector3(0, 0.5, 0), Color("#F4EEDC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	p.append(MeshKit.ellip(Vector3(0, 1.05, 0), Vector3(0.75, 0.45, 0.75), Color("#E8344E"), Vector3.ZERO, MeshKit.PLASTIC, 12))
	for i in 4:
		var a: float = TAU * float(i) / 4.0 + 0.4
		p.append(P(MeshKit.sphere(0.11, 6, 3), Vector3(cos(a) * 0.46, 1.3, sin(a) * 0.46), Color("#FFFFFF"), Vector3(1, 0.5, 1)))
	p.append(P(MeshKit.sphere(0.1, 6, 4), Vector3(0, 1.5, 0), Color("#FFFFFF"), Vector3(1, 0.5, 1)))
	return toy(p)


static func _watering_can_mesh() -> ArrayMesh:
	var c := Color("#2FB86A")
	var p: Array = [P(MeshKit.cylinder(0.7, 1.3, 12), Vector3(0, 0.65, 0), c)]
	p.append(P(MeshKit.cylinder(0.72, 0.1, 12), Vector3(0, 1.32, 0), c.lightened(0.2)))
	p.append(P(MeshKit.cylinder(0.1, 1.45, 8), Vector3(1.1, 0.9, 0), c, Vector3.ONE, Vector3(0, 0, -45)))
	p.append(P(MeshKit.cylinder(0.2, 0.25, 10, 0.12), Vector3(1.68, 1.5, 0), c.lightened(0.1), Vector3.ONE, Vector3(0, 0, -50)))
	for i in 4:
		var a0: float = PI * float(i) / 4.0
		var a1: float = PI * float(i + 1) / 4.0
		var p0 := Vector3(-cos(a0) * 0.6 - 0.2, 1.35 + sin(a0) * 0.55, 0)
		var p1 := Vector3(-cos(a1) * 0.6 - 0.2, 1.35 + sin(a1) * 0.55, 0)
		var mid: Vector3 = (p0 + p1) * 0.5
		var ang: float = atan2(p1.y - p0.y, p1.x - p0.x) - PI * 0.5
		p.append(P(MeshKit.cylinder(0.07, (p1 - p0).length() + 0.05, 6), mid, c, Vector3.ONE, Vector3(0, 0, rad_to_deg(ang))))
	return toy(p)
