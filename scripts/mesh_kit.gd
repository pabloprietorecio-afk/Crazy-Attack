class_name MeshKit
extends RefCounted
## Mallas de los juguetes hechas por código. Cada pieza lleva su color y su tipo de superficie
## (plástico, peluche, hilo, ojo, mate, relleno) en el color del vértice; el shader toy.gdshader
## pinta el detalle (pelo, manchas, rebaba del molde, brillo) sin imágenes.

const GREEN := Color("#3FBF3F")
const GREEN_DARK := Color("#2A8F30")
const GREEN_LIGHT := Color("#63D85F")
const PINK := Color("#C98BA6")
const PINK_PALE := Color("#E3B9C9")
const LILAC := Color("#8A7AA8")
const LILAC_PALE := Color("#B3A6C9")
const BROWN := Color("#5A3B2A")
const BROWN_PALE := Color("#8A6247")
const OLIVE := Color("#6E6B2F")
const OLIVE_PALE := Color("#8E8A45")
const BONE := Color("#F2EAD0")
const LIME := Color("#B6FF3B")
const NAVY := Color("#1B2A4A")
const STUFFING := Color("#E8C95A")
const SEAM := Color("#3a2433")

const PLASTIC := 0
const PLUSH := 1
const THREAD := 2
const GLOW := 3
const MATTE := 4
const COTTON := 5

static var _toy_shader: Shader
## Gráficos ALTOS: las piezas redondas (esferas, cilindros, cápsulas) con más lados, para que de cerca
## no se vean facetas. Solo multiplica las de 8 lados o más: las de menos son formas a propósito
## (pirámides, prismas). main.gd lo pone en _apply_gfx antes de montar el nivel.
static var seg_k: float = 1.0
static var _outline_shader: Shader
static var _mats: Dictionary = {}


static func toy_mat(outline: Color = Color.TRANSPARENT, width: float = 0.0) -> ShaderMaterial:
	var key: String = outline.to_html() + str(width)
	if _mats.has(key):
		return _mats[key]
	if _toy_shader == null:
		_toy_shader = load("res://shaders/toy.gdshader")
		_outline_shader = load("res://shaders/outline.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _toy_shader
	if width > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline_shader
		o.set_shader_parameter("color", outline)
		o.set_shader_parameter("width", width)
		m.next_pass = o
	_mats[key] = m
	return m


static func part(mesh: PrimitiveMesh, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	b = b.scaled(scale)
	return {"mesh": mesh, "xf": Transform3D(b, pos), "color": color, "kind": kind}


static func _arrays_for(parts: Array, default_kind: int) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var m: PrimitiveMesh = p["mesh"]
		var xf: Transform3D = p["xf"]
		var c: Color = p["color"]
		var k: int = p["kind"] if int(p["kind"]) >= 0 else default_kind
		c.a = k / 10.0
		var arr: Array = m.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base: int = verts.size()
		var nb: Basis = xf.basis.inverse().transposed()
		for q in v.size():
			verts.append(xf * v[q])
			norms.append((nb * n[q]).normalized())
			cols.append(c)
		if ii.is_empty():
			for q in v.size():
				idx.append(base + q)
		else:
			for q in ii.size():
				idx.append(base + ii[q])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out


## groups: Array de [parts: Array, tipo por defecto: int, material: Material]
static func merge(groups: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for g in groups:
		var parts: Array = g[0]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays_for(parts, int(g[1])))
		am.surface_set_material(am.get_surface_count() - 1, g[2])
	return am


static func glow_mat(c: Color, energy: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.3
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func sphere(r: float, segs: int = 10, rings: int = 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = _segs(segs)
	# los anillos suben menos que los lados: las facetas se notan sobre todo en el contorno
	s.rings = mini(int(round(rings * sqrt(seg_k))), 32) if segs >= 8 else rings
	return s


static func _segs(n: int) -> int:
	if n < 8 or seg_k == 1.0:
		return n
	return mini(int(round(n * seg_k)), 64)


static func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = max(h, r * 2.0)
	c.radial_segments = _segs(10)
	c.rings = 3 if seg_k <= 1.0 else 5
	return c


static func cylinder(r: float, h: float, segs: int = 12, r_top: float = -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r if r_top < 0.0 else r_top
	c.bottom_radius = r
	c.height = h
	c.radial_segments = _segs(segs)
	c.rings = 1
	return c


## Soldadito de plástico verde con peana (mira hacia -Z). Unos 0,65 m de alto.
static func soldier() -> ArrayMesh:
	var g := GREEN
	var gd := GREEN_DARK
	var gl := GREEN_LIGHT
	var p: Array = []
	p.append(part(cylinder(0.18, 0.04, 16), Vector3(0, 0.02, 0), gd))
	p.append(part(cylinder(0.15, 0.025, 16), Vector3(0, 0.05, 0), g))
	p.append(part(box(Vector3(0.075, 0.06, 0.13)), Vector3(-0.055, 0.09, -0.06), gd))
	p.append(part(box(Vector3(0.075, 0.06, 0.13)), Vector3(0.055, 0.09, 0.05), gd))
	p.append(part(capsule(0.045, 0.2), Vector3(-0.055, 0.19, -0.04), g, Vector3.ONE, Vector3(-12, 0, 0)))
	p.append(part(capsule(0.045, 0.2), Vector3(0.055, 0.19, 0.04), g, Vector3.ONE, Vector3(12, 0, 0)))
	p.append(part(capsule(0.095, 0.26), Vector3(0, 0.37, 0), g, Vector3(1.1, 1, 0.85)))
	p.append(part(cylinder(0.1, 0.035, 12), Vector3(0, 0.29, 0), gd, Vector3(1.08, 1, 0.88)))
	p.append(part(box(Vector3(0.05, 0.045, 0.03)), Vector3(-0.05, 0.29, -0.085), gd))
	p.append(part(box(Vector3(0.05, 0.045, 0.03)), Vector3(0.05, 0.29, -0.085), gd))
	p.append(part(box(Vector3(0.15, 0.16, 0.07)), Vector3(0, 0.4, 0.1), gd))
	p.append(part(cylinder(0.03, 0.15, 8), Vector3(0, 0.49, 0.1), g, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(part(capsule(0.035, 0.2), Vector3(0.1, 0.4, -0.05), g, Vector3.ONE, Vector3(70, 0, 15)))
	p.append(part(capsule(0.035, 0.2), Vector3(-0.08, 0.4, -0.08), g, Vector3.ONE, Vector3(75, -30, -10)))
	p.append(part(sphere(0.085, 12, 8), Vector3(0, 0.57, 0), gl))
	p.append(part(sphere(0.016, 6, 4), Vector3(-0.032, 0.575, -0.078), NAVY, Vector3.ONE, Vector3.ZERO, MATTE))
	p.append(part(sphere(0.016, 6, 4), Vector3(0.032, 0.575, -0.078), NAVY, Vector3.ONE, Vector3.ZERO, MATTE))
	var helmet := sphere(0.105, 12, 5)
	helmet.is_hemisphere = true
	helmet.height = 0.1
	p.append(part(helmet, Vector3(0, 0.6, 0.005), gd))
	p.append(part(cylinder(0.12, 0.012, 16), Vector3(0, 0.6, 0.005), gd, Vector3(1, 1, 1.05)))
	p.append(part(box(Vector3(0.045, 0.06, 0.12)), Vector3(0.1, 0.4, 0.02), gd))
	p.append(part(box(Vector3(0.04, 0.05, 0.2)), Vector3(0.1, 0.42, -0.13), gd))
	p.append(part(box(Vector3(0.025, 0.06, 0.03)), Vector3(0.1, 0.37, -0.13), gd))
	p.append(part(cylinder(0.012, 0.18, 6), Vector3(0.1, 0.43, -0.31), gd, Vector3.ONE, Vector3(90, 0, 0)))
	return merge([[p, PLASTIC, toy_mat(Color("#123016"), 0.012)]])


## Peluche zombi articulado (mira hacia +Z). Piezas con pivote en cadera, cuello, hombro y cadera.
## variant: 0 osito rosa, 1 oso rabioso lila, 2 oso grande marrón
static func bear_parts(variant: int = 0) -> Dictionary:
	var body_c: Color = [OLIVE, Color("#5E4A6B"), BROWN][variant]
	var pale_c: Color = [OLIVE_PALE, Color("#7E6A8B"), BROWN_PALE][variant]
	var mat := toy_mat(Color("#2a1530"), 0.022)
	var torso: Array = []
	torso.append(part(sphere(0.38, 16, 10), Vector3(0, 0.18, 0), body_c, Vector3(1, 1.1, 0.95)))
	torso.append(part(sphere(0.24, 12, 7), Vector3(0, 0.15, 0.2), pale_c, Vector3(1, 1.1, 0.6)))
	# parche cosido de otra tela
	torso.append(part(box(Vector3(0.22, 0.2, 0.05)), Vector3(-0.2, 0.32, 0.25), [Color("#7FB6D9"), Color("#D9C27F"), Color("#9FD98A")][variant], Vector3.ONE, Vector3(0, -30, 12)))
	# costura reventada en la tripa con relleno asomando
	torso.append(part(box(Vector3(0.03, 0.3, 0.03)), Vector3(0.05, 0.16, 0.34), SEAM, Vector3.ONE, Vector3.ZERO, THREAD))
	for k in 5:
		torso.append(part(box(Vector3(0.1, 0.015, 0.02)), Vector3(0.05, 0.03 + k * 0.065, 0.35), Color("#d8d0c0"), Vector3.ONE, Vector3(0, 0, 8), THREAD))
	torso.append(part(sphere(0.1, 8, 5), Vector3(-0.3, 0.25, 0.15), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	torso.append(part(sphere(0.09, 8, 5), Vector3(0.12, 0.1, 0.33), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	torso.append(part(sphere(0.06, 6, 4), Vector3(0.0, 0.22, 0.34), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	for k in 6:
		torso.append(part(sphere(rng_f(k) * 0.05 + 0.05, 6, 4), Vector3(sin(k * 2.1) * 0.3, 0.05 + k * 0.08, cos(k * 2.1) * 0.25 + 0.05), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	var head: Array = []
	head.append(part(sphere(0.31, 16, 10), Vector3(0, 0.22, 0.02), body_c))
	head.append(part(sphere(0.11, 8, 5), Vector3(-0.23, 0.47, 0), body_c, Vector3(1, 1, 0.6)))
	head.append(part(sphere(0.11, 8, 5), Vector3(0.25, 0.4, 0), body_c, Vector3(1, 1, 0.6), Vector3(0, 0, -50)))
	head.append(part(sphere(0.065, 6, 4), Vector3(-0.23, 0.47, 0.05), pale_c, Vector3(1, 1, 0.5)))
	head.append(part(sphere(0.13, 10, 6), Vector3(0, 0.13, 0.27), pale_c, Vector3(1, 0.8, 0.8)))
	head.append(part(sphere(0.09, 6, 4), Vector3(0.26, 0.3, 0.12), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	head.append(part(sphere(0.07, 6, 4), Vector3(0.3, 0.2, 0.05), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	head.append(part(sphere(0.045, 6, 4), Vector3(0, 0.2, 0.39), NAVY, Vector3.ONE, Vector3.ZERO, PLASTIC))
	# boca cosida demasiado abierta, con hilos tirantes
	head.append(part(box(Vector3(0.26, 0.09, 0.05)), Vector3(0, 0.03, 0.32), Color("#1a0d18"), Vector3.ONE, Vector3.ZERO, MATTE))
	for k in 6:
		head.append(part(box(Vector3(0.014, 0.15, 0.02)), Vector3(-0.11 + k * 0.045, 0.03, 0.355), Color("#d8d0c0"), Vector3.ONE, Vector3(0, 0, (k % 2) * 16 - 8), THREAD))
	# un ojo blanco que brilla y una cuenca vacía; el botón cuelga de un hilo junto a la oreja
	head.append(part(sphere(0.075, 10, 6), Vector3(0.13, 0.27, 0.25), Color("#F4FFF0"), Vector3(1, 0.85, 0.7), Vector3.ZERO, GLOW))
	head.append(part(sphere(0.07, 8, 5), Vector3(-0.12, 0.28, 0.25), Color("#140a08"), Vector3(1, 1, 0.5), Vector3.ZERO, MATTE))
	head.append(part(box(Vector3(0.008, 0.2, 0.008)), Vector3(-0.3, 0.12, 0.08), Color("#d8d0c0"), Vector3.ONE, Vector3.ZERO, THREAD))
	head.append(part(cylinder(0.05, 0.02, 10), Vector3(-0.3, 0.01, 0.08), Color("#111111"), Vector3.ONE, Vector3(90, 0, 0), PLASTIC))
	# dientes afilados en la boca rasgada
	for k in 7:
		var tooth := cylinder(0.022, 0.08, 6, 0.0)
		head.append(part(tooth, Vector3(-0.11 + k * 0.037, 0.06, 0.345), BONE, Vector3.ONE, Vector3(180, 0, 0), PLASTIC))
		head.append(part(tooth, Vector3(-0.095 + k * 0.035, 0.0, 0.345), BONE, Vector3.ONE, Vector3.ZERO, PLASTIC))
	var arm: Array = []
	arm.append(part(capsule(0.09, 0.5), Vector3(0, -0.2, 0), body_c))
	arm.append(part(sphere(0.1, 8, 5), Vector3(0, -0.43, 0), pale_c))
	# garras
	for k in 3:
		arm.append(part(cylinder(0.022, 0.14, 6, 0.0), Vector3(-0.05 + k * 0.05, -0.55, 0.04), Color("#1a1410"), Vector3.ONE, Vector3(200, 0, 0), PLASTIC))
	var leg: Array = []
	leg.append(part(capsule(0.12, 0.34), Vector3(0, -0.12, 0), body_c))
	leg.append(part(sphere(0.13, 8, 5), Vector3(0, -0.25, 0.06), pale_c, Vector3(1, 0.7, 1.2)))
	leg.append(part(sphere(0.08, 6, 4), Vector3(0.06, -0.15, 0.08), STUFFING, Vector3.ONE, Vector3.ZERO, COTTON))
	for k in 3:
		leg.append(part(cylinder(0.022, 0.12, 6, 0.0), Vector3(-0.06 + k * 0.06, -0.29, 0.2), Color("#1a1410"), Vector3.ONE, Vector3(100, 0, 0), PLASTIC))
	return {
		"torso": merge([[torso, PLUSH, mat]]),
		"head": merge([[head, PLUSH, mat]]),
		"arm": merge([[arm, PLUSH, mat]]),
		"leg": merge([[leg, PLUSH, mat]]),
	}


## Tambor de juguete (barril que se revienta a tiros para ganar armas)
static func drum(c: Color) -> ArrayMesh:
	var p: Array = []
	p.append(part(cylinder(0.75, 1.1, 20), Vector3(0, 0.55, 0), c))
	p.append(part(cylinder(0.8, 0.12, 20), Vector3(0, 0.06, 0), Color("#FFD23B")))
	p.append(part(cylinder(0.8, 0.12, 20), Vector3(0, 1.06, 0), Color("#FFD23B")))
	p.append(part(cylinder(0.7, 0.03, 20), Vector3(0, 1.12, 0), Color("#F5F1E8"), Vector3.ONE, Vector3.ZERO, MATTE))
	for k in 8:
		var a: float = k * TAU / 8.0
		p.append(part(box(Vector3(0.04, 0.95, 0.04)), Vector3(cos(a) * 0.76, 0.56, sin(a) * 0.76), Color.WHITE, Vector3.ONE, Vector3(0, -rad_to_deg(a), 25 if k % 2 == 0 else -25)))
	return merge([[p, PLASTIC, toy_mat(NAVY, 0.03)]])


## Insignia militar sobre un poste: se dispara para ganar soldados de rango (1 sargento:
## escudo rojo con tres galones; 2 capitán: escudo azul con dos barras y una estrella).
static func insignia(rank: int) -> ArrayMesh:
	var p: Array = []
	var back: Color = Color("#D93A3A") if rank == 1 else Color("#2E4A9E")
	var gold := Color("#FFD23B")
	var cy: float = 2.25
	p.append(part(cylinder(0.1, 1.7, 10), Vector3(0, 0.85, 0), Color("#8A8F99")))
	p.append(part(cylinder(0.5, 0.12, 16), Vector3(0, 0.06, 0), Color("#5A5F69")))
	# escudo grande, inclinado hacia atrás para que se vea de frente desde la cámara del juego
	var sh: Array = []
	sh.append(part(cylinder(1.2, 0.18, 30), Vector3(0, cy, 0), gold, Vector3.ONE, Vector3(90, 0, 0)))
	sh.append(part(cylinder(1.03, 0.24, 30), Vector3(0, cy, 0), back, Vector3.ONE, Vector3(90, 0, 0)))
	if rank == 1:
		for k in 3:
			var y: float = cy + 0.42 - k * 0.36
			for sx in [-1.0, 1.0]:
				sh.append(part(box(Vector3(0.72, 0.18, 0.1)), Vector3(sx * 0.27, y - 0.15, 0.14), gold, Vector3.ONE, Vector3(0, 0, sx * -30)))
	else:
		for k in 2:
			sh.append(part(box(Vector3(1.15, 0.2, 0.1)), Vector3(0, cy - 0.45 + k * 0.32, 0.14), gold))
		for k in 5:
			var a: float = PI * 0.5 + k * TAU / 5.0
			sh.append(part(box(Vector3(0.12, 0.36, 0.09)), Vector3(cos(a) * 0.14, cy + 0.42 + sin(a) * 0.14, 0.15), gold, Vector3.ONE, Vector3(0, 0, rad_to_deg(a) - 90)))
	var c := Vector3(0, cy, 0)
	var tilt := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-37.0)), c) * Transform3D(Basis.IDENTITY, -c)
	for q in sh:
		q["xf"] = tilt * (q["xf"] as Transform3D)
		p.append(q)
	return merge([[p, PLASTIC, toy_mat(NAVY, 0.03)]])


## Tanque de juguete (especial de un solo uso), mira hacia -Z. Casco y torreta por separado
## para que la torreta gire hacia el blanco.
static func toy_tank() -> Dictionary:
	var ol := Color("#5E7B2E")
	var ol2 := Color("#7A9A3C")
	var dark := Color("#2F3328")
	var line := toon_mat(0.035)
	var hull: Array = []
	hull.append(part(box(Vector3(1.9, 0.5, 2.9)), Vector3(0, 0.62, 0), ol))
	hull.append(part(box(Vector3(1.7, 0.3, 0.6)), Vector3(0, 0.55, -1.55), ol, Vector3.ONE, Vector3(-30, 0, 0)))
	for sx in [-1.0, 1.0]:
		hull.append(part(box(Vector3(0.55, 0.62, 3.2)), Vector3(sx * 1.12, 0.36, 0), dark))
		for k in 5:
			hull.append(part(cylinder(0.24, 0.6, 14), Vector3(sx * 1.12, 0.3, -1.2 + k * 0.6), Color("#55594E"), Vector3.ONE, Vector3(0, 0, 90)))
	var tur: Array = []
	tur.append(ellip(Vector3(0, 0.25, 0.1), Vector3(0.85, 0.36, 0.95), ol2, Vector3.ZERO, T_HARD, 22))
	tur.append(limb(Vector3(0, 0.3, -0.6), Vector3(0, 0.36, -2.1), 0.12, ol2, T_HARD))
	tur.append(ellip(Vector3(0, 0.36, -2.15), Vector3(0.17, 0.17, 0.2), dark, Vector3.ZERO, T_HARD, 12))
	tur.append(part(cylinder(0.26, 0.12, 16), Vector3(0.25, 0.62, 0.3), ol))
	for k in 5:
		var a: float = PI * 0.5 + k * TAU / 5.0
		tur.append(part(box(Vector3(0.09, 0.28, 0.03)), Vector3(-0.3 + cos(a) * 0.1, 0.6, 0.15 - sin(a) * 0.1), Color("#F4F1E8"), Vector3.ONE, Vector3(90, 0, -(rad_to_deg(a) - 90))))
	return {"hull": merge([[hull, T_HARD, line]]), "turret": merge([[tur, T_HARD, line]])}


## Misil (especial de un solo uso): blanco con morro y aletas rojos, mira hacia -Z
static func missile() -> ArrayMesh:
	var line := toon_mat(0.03)
	var p: Array = []
	p.append(limb(Vector3(0, 0, 0.9), Vector3(0, 0, -0.75), 0.22, Color("#F2F0EA"), T_HARD))
	p.append(cone(Vector3(0, 0, -1.05), 0.22, 0.45, Color("#E53935"), Vector3(-90, 0, 0), T_HARD))
	p.append(limb(Vector3(0, 0, -0.35), Vector3(0, 0, -0.45), 0.235, Color("#FFD23F"), T_HARD))
	for k in 4:
		var a: float = k * 90.0 + 45.0
		var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0)
		p.append(part(box(Vector3(0.05, 0.42, 0.5)), d * 0.3 + Vector3(0, 0, 0.75), Color("#E53935"), Vector3.ONE, Vector3(0, 0, a - 90)))
	return merge([[p, T_HARD, line]])


## Granada de piña de juguete (arma con munición): cuerpo verde oliva con surcos, espoleta,
## palanca y anilla amarilla. De pie sobre su base.
static func grenade() -> ArrayMesh:
	var line := toon_mat(0.03)
	var body := Color("#6E8F2E")
	var dark := Color("#46601F")
	var metal := Color("#9AA0AA")
	var p: Array = []
	p.append(ellip(Vector3(0, 0.38, 0), Vector3(0.3, 0.38, 0.3), body, Vector3.ZERO, T_HARD, 18))
	# piña: dos filas de gajos abultados separadas por surcos oscuros
	for y in [0.2, 0.38, 0.56]:
		var w: float = 0.3 * sqrt(1.0 - pow((y - 0.38) / 0.38, 2.0)) + 0.006
		p.append(ellip(Vector3(0, y, 0), Vector3(w, 0.02, w), dark, Vector3.ZERO, T_HARD, 18))
	for y in [0.29, 0.47]:
		var rb: float = 0.3 * sqrt(1.0 - pow((y - 0.38) / 0.38, 2.0))
		for k in 8:
			var a: float = (k + (0.5 if y > 0.4 else 0.0)) * TAU / 8.0
			var dir := Vector3(cos(a), 0, sin(a))
			p.append(ellip(dir * (rb - 0.01) + Vector3(0, y, 0), Vector3(0.085, 0.075, 0.04), body.lightened(0.12), Vector3(0, rad_to_deg(atan2(dir.x, dir.z)), 0), T_HARD, 10))
	p.append(part(cylinder(0.11, 0.14, 12), Vector3(0, 0.8, 0), metal))
	p.append(part(box(Vector3(0.07, 0.4, 0.06)), Vector3(0.15, 0.66, 0), metal, Vector3.ONE, Vector3(0, 0, -16)))
	p.append(part(cylinder(0.1, 0.025, 14), Vector3(-0.16, 0.84, 0), Color("#FFD23F"), Vector3.ONE, Vector3(0, 0, 90)))
	return merge([[p, T_HARD, line]])

# ------------------------------------------------------------ armas pesadas (puertas de arma)
# Ametralladora rotatoria y lanzallamas de juguete. Se usan en la puerta (expositor) y en las
# manos del artillero. Eje del arma hacia -Z; "o" es el punto de la culata sobre el eje.

const GUNMETAL := Color("#3C424C")
const STEEL := Color("#B8BEC8")
const BRASS := Color("#E0B040")
const TOY_YELLOW := Color("#FFD23F")


## Cuerpo de la ametralladora (sin los cañones, que giran aparte)
static func _minigun_body(o: Vector3) -> Array:
	var p: Array = []
	p.append(ellip(o + Vector3(0, 0, -0.12), Vector3(0.06, 0.062, 0.105), GUNMETAL, Vector3.ZERO, T_HARD, 18))
	p.append(ellip(o + Vector3(0, 0, -0.015), Vector3(0.047, 0.047, 0.03), TOY_YELLOW, Vector3.ZERO, T_HARD, 14))
	# asa de transporte arriba y empuñadura abajo
	p.append(limb(o + Vector3(0, 0.1, -0.07), o + Vector3(0, 0.1, -0.18), 0.012, TOY_YELLOW, T_HARD))
	p.append(limb(o + Vector3(0, 0.055, -0.07), o + Vector3(0, 0.1, -0.07), 0.01, GUNMETAL, T_HARD))
	p.append(limb(o + Vector3(0, 0.055, -0.18), o + Vector3(0, 0.1, -0.18), 0.01, GUNMETAL, T_HARD))
	p.append(limb(o + Vector3(0, -0.03, -0.06), o + Vector3(0, -0.1, -0.04), 0.018, Color("#2A2E35"), T_HARD))
	# caja de munición al costado con su cinta de balas
	p.append(part(box(Vector3(0.07, 0.08, 0.09)), o + Vector3(-0.085, -0.02, -0.1), Color("#5E6B2E"), Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.072, 0.014, 0.092)), o + Vector3(-0.085, 0.005, -0.1), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 4:
		p.append(ellip(o + Vector3(-0.05 + k * 0.012, 0.03 + k * 0.006, -0.1), Vector3(0.012, 0.02, 0.01), BRASS, Vector3(0, 0, -30), T_HARD, 8))
	return p


## Los seis cañones con sus aros, centrados en su eje de giro (para hacerlos girar)
static func minigun_barrels() -> ArrayMesh:
	if _toon_bear_cache.has("mg_barrels"):
		return _toon_bear_cache["mg_barrels"]
	var line := toon_mat(0.02)
	var p: Array = []
	for k in 6:
		var a: float = TAU * k / 6.0
		var c := Vector3(cos(a) * 0.03, sin(a) * 0.03, 0)
		p.append(limb(c + Vector3(0, 0, 0.0), c + Vector3(0, 0, -0.34), 0.012, STEEL, T_HARD))
	p.append(limb(Vector3(0, 0, 0.02), Vector3(0, 0, -0.3), 0.014, GUNMETAL, T_HARD))
	for z in [-0.05, -0.2, -0.33]:
		p.append(ellip(Vector3(0, 0, z), Vector3(0.05, 0.05, 0.013), TOY_YELLOW if z > -0.1 else GUNMETAL, Vector3.ZERO, T_HARD, 16))
	_toon_bear_cache["mg_barrels"] = merge([[p, T_HARD, line]])
	return _toon_bear_cache["mg_barrels"]


## Lanzallamas: lanza con escudo térmico, boquilla de latón y piloto azul encendido
static func _flamer_wand(o: Vector3) -> Array:
	var p: Array = []
	p.append(limb(o + Vector3(0, 0, -0.03), o + Vector3(0, 0.022, -0.44), 0.022, Color("#2E3238"), T_HARD))
	p.append(ellip(o + Vector3(0, 0.016, -0.3), Vector3(0.036, 0.036, 0.12), Color("#55606E"), Vector3.ZERO, T_HARD, 16))
	for z in [-0.22, -0.3, -0.38]:
		p.append(ellip(o + Vector3(0, 0.016, z), Vector3(0.04, 0.04, 0.01), TOY_YELLOW, Vector3.ZERO, T_HARD, 14))
	p.append(ellip(o + Vector3(0, 0.024, -0.46), Vector3(0.032, 0.032, 0.03), BRASS, Vector3.ZERO, T_HARD, 14))
	p.append(ellip(o + Vector3(0, -0.012, -0.44), Vector3(0.012, 0.012, 0.012), Color(0.4, 0.8, 3.0), Vector3.ZERO, T_GLOW, 8))
	p.append(limb(o + Vector3(0, -0.01, -0.06), o + Vector3(0, -0.09, -0.04), 0.017, Color("#2A2E35"), T_HARD))
	p.append(limb(o + Vector3(0, 0.0, -0.21), o + Vector3(0, -0.07, -0.2), 0.016, Color("#2A2E35"), T_HARD))
	return p


## Depósitos del lanzallamas (dos rojos y uno pequeño de gas), con la manguera hasta la lanza
static func _flamer_tanks(o: Vector3, hose_to: Vector3) -> Array:
	var p: Array = []
	var red := Color("#D9432B")
	for sx in [-1.0, 1.0]:
		p.append(limb(o + Vector3(sx * 0.052, -0.08, 0), o + Vector3(sx * 0.052, 0.1, 0), 0.048, red, T_HARD))
		p.append(ellip(o + Vector3(sx * 0.052, 0.155, 0), Vector3(0.03, 0.02, 0.03), TOY_YELLOW, Vector3.ZERO, T_HARD, 12))
	p.append(limb(o + Vector3(0, -0.04, 0.045), o + Vector3(0, 0.07, 0.045), 0.026, Color("#E8E4D8"), T_HARD))
	p.append(limb(o + Vector3(-0.07, 0.0, 0.0), o + Vector3(0.07, 0.0, 0.0), 0.012, Color("#2A2E35"), T_HARD))
	# manguera en curva hasta la culata de la lanza
	var a: Vector3 = o + Vector3(0.06, -0.12, 0.0)
	var c: Vector3 = (a + hose_to) * 0.5 + Vector3(0.05, -0.06, 0.0)
	var prev: Vector3 = a
	for k in range(1, 7):
		var u: float = k / 6.0
		var q: Vector3 = a.lerp(c, u).lerp(c.lerp(hose_to, u), u)
		p.append(limb(prev, q, 0.011, Color("#2A2E35"), T_MATTE))
		prev = q
	return p


## Pistola de agua gigante (cuartel, entrega 2): cuerpo naranja de juguete, depósito azul encima,
## bomba verde para cargar presión bajo el cañón y boquilla amarilla. Apunta hacia -z desde o.
const WATER_ORANGE := Color("#FF7A1A")
const WATER_BLUE := Color("#38B6FF")
const WATER_PUMP := Color("#3DDC84")
static func _water_gun(o: Vector3) -> Array:
	var p: Array = []
	var dark := Color("#2A2E35")
	# cuerpo grueso y redondeado
	p.append(ellip(o + Vector3(0, 0, -0.11), Vector3(0.05, 0.058, 0.13), WATER_ORANGE, Vector3.ZERO, T_HARD, 20))
	p.append(ellip(o + Vector3(0, 0.0, -0.005), Vector3(0.042, 0.046, 0.03), Color("#E85D0C"), Vector3.ZERO, T_HARD, 14))
	# depósito de agua encima: azul con el agua más oscura abajo, tapón amarillo y brillo
	p.append(ellip(o + Vector3(0, 0.082, -0.09), Vector3(0.05, 0.042, 0.1), Color("#8FDCFF"), Vector3.ZERO, T_HARD, 18))
	p.append(ellip(o + Vector3(0, 0.07, -0.09), Vector3(0.047, 0.03, 0.095), WATER_BLUE, Vector3.ZERO, T_HARD, 18))
	p.append(ellip(o + Vector3(0.012, 0.118, -0.1), Vector3(0.012, 0.006, 0.06), Color(1.6, 1.8, 2.0), Vector3.ZERO, T_GLOW, 10))
	p.append(limb(o + Vector3(0, 0.12, -0.02), o + Vector3(0, 0.14, -0.02), 0.018, TOY_YELLOW, T_HARD))
	# cañón con aros y boquilla
	p.append(limb(o + Vector3(0, 0.012, -0.2), o + Vector3(0, 0.016, -0.42), 0.017, TOY_YELLOW, T_HARD))
	for z in [-0.26, -0.33]:
		p.append(ellip(o + Vector3(0, 0.014, z), Vector3(0.024, 0.024, 0.008), WATER_ORANGE, Vector3.ZERO, T_HARD, 12))
	p.append(ellip(o + Vector3(0, 0.016, -0.43), Vector3(0.026, 0.026, 0.022), Color("#E8344E"), Vector3.ZERO, T_HARD, 14))
	p.append(ellip(o + Vector3(0, 0.016, -0.45), Vector3(0.01, 0.01, 0.006), Color("#1B2A4A"), Vector3.ZERO, T_HARD, 8))
	# bomba verde con estrías bajo el cañón
	p.append(limb(o + Vector3(0, -0.035, -0.2), o + Vector3(0, -0.035, -0.32), 0.026, WATER_PUMP, T_HARD))
	for k in 4:
		p.append(ellip(o + Vector3(0, -0.035, -0.22 - k * 0.03), Vector3(0.029, 0.029, 0.006), Color("#22A862"), Vector3.ZERO, T_HARD, 12))
	# empuñadura y gatillo
	p.append(limb(o + Vector3(0, -0.03, -0.05), o + Vector3(0, -0.11, -0.03), 0.02, dark, T_HARD))
	p.append(limb(o + Vector3(0, -0.04, -0.09), o + Vector3(0, -0.07, -0.085), 0.008, TOY_YELLOW, T_HARD))
	return p


## Mochila de agua: bidón azul grande con tapas blancas, correas y la manguera hasta el arma
static func _water_tank(o: Vector3, hose_to: Vector3) -> Array:
	var p: Array = []
	p.append(limb(o + Vector3(0, -0.085, 0), o + Vector3(0, 0.1, 0), 0.075, Color("#7FD0FF"), T_HARD))
	p.append(limb(o + Vector3(0, -0.085, 0.004), o + Vector3(0, 0.03, 0.004), 0.073, WATER_BLUE, T_HARD))
	for y in [-0.09, 0.105]:
		p.append(ellip(o + Vector3(0, y, 0), Vector3(0.078, 0.02, 0.078), Color("#F2F2F2"), Vector3.ZERO, T_HARD, 16))
	p.append(limb(o + Vector3(0, 0.12, 0), o + Vector3(0, 0.15, 0), 0.022, TOY_YELLOW, T_HARD))
	p.append(ellip(o + Vector3(0.05, 0.05, 0.05), Vector3(0.01, 0.04, 0.01), Color(1.6, 1.8, 2.0), Vector3.ZERO, T_GLOW, 8))
	var a: Vector3 = o + Vector3(0.05, -0.1, -0.04)
	var c: Vector3 = (a + hose_to) * 0.5 + Vector3(0.06, -0.05, 0.0)
	var prev: Vector3 = a
	for k in range(1, 7):
		var u: float = k / 6.0
		var q: Vector3 = a.lerp(c, u).lerp(c.lerp(hose_to, u), u)
		p.append(limb(prev, q, 0.012, Color("#1E7FC4"), T_MATTE))
		prev = q
	return p


## Mortero de juguete (cuartel, entrega 3): tubo verde oliva inclinado hacia arriba con aros y boca
## amarillos, placa base redonda detrás, bípode delante y asa abajo. La boca mira hacia -z y arriba.
const MORTAR_OLIVE := Color("#6B7A2E")
const MORTAR_A := Vector3(0, -0.03, 0.09)    # culata (relativa a o)
const MORTAR_B := Vector3(0, 0.17, -0.2)     # boca
static func _mortar_tube(o: Vector3) -> Array:
	var p: Array = []
	var dark := Color("#2A2E35")
	var a: Vector3 = o + MORTAR_A
	var b: Vector3 = o + MORTAR_B
	var d: Vector3 = (b - a).normalized()
	var rot := Vector3(rad_to_deg(atan2(d.y, -d.z)), 0, 0)
	p.append(limb(a, b, 0.043, MORTAR_OLIVE, T_HARD))
	for u in [0.34, 0.6]:
		p.append(ellip(a.lerp(b, u), Vector3(0.05, 0.05, 0.011), TOY_YELLOW, rot, T_HARD, 16))
	p.append(ellip(b, Vector3(0.054, 0.054, 0.02), TOY_YELLOW, rot, T_HARD, 18))
	p.append(ellip(b + d * 0.012, Vector3(0.034, 0.034, 0.008), Color("#141018"), rot, T_MATTE, 14))
	# placa base redonda con un tornillo amarillo
	p.append(ellip(a - d * 0.012, Vector3(0.09, 0.09, 0.016), GUNMETAL, rot, T_HARD, 20))
	p.append(ellip(a - d * 0.03, Vector3(0.025, 0.025, 0.012), TOY_YELLOW, rot, T_HARD, 10))
	# bípode (las patas terminan en la mano izquierda del artillero) y tornillo de elevación
	var c: Vector3 = a.lerp(b, 0.62)
	for sx in [-1.0, 1.0]:
		p.append(limb(c, o + Vector3(sx * 0.055, 0.04, -0.2), 0.011, dark, T_HARD))
		p.append(ellip(o + Vector3(sx * 0.055, 0.04, -0.2), Vector3(0.016, 0.01, 0.016), TOY_YELLOW, Vector3.ZERO, T_HARD, 10))
	p.append(limb(c, o + Vector3(0, 0.02, -0.15), 0.012, STEEL, T_HARD))
	# asa (mano derecha)
	p.append(limb(a.lerp(b, 0.5), o + Vector3(0, -0.035, -0.07), 0.016, dark, T_HARD))
	return p


## Caja de bombas de mortero a la espalda: tres colas con aletas asomando
static func _mortar_pack(o: Vector3) -> Array:
	var p: Array = []
	p.append(part(box(Vector3(0.17, 0.14, 0.09)), o, Color("#4E5A22"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	p.append(part(box(Vector3(0.172, 0.022, 0.092)), o + Vector3(0, 0.03, 0.0), TOY_YELLOW, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	for k in 3:
		var q: Vector3 = o + Vector3(-0.05 + k * 0.05, 0.1, 0.008 - k * 0.002)
		p.append(ellip(q, Vector3(0.026, 0.045, 0.026), MORTAR_OLIVE, Vector3.ZERO, T_HARD, 12))
		p.append(ellip(q + Vector3(0, 0.012, 0), Vector3(0.028, 0.007, 0.028), TOY_YELLOW, Vector3.ZERO, T_HARD, 12))
		p.append(limb(q + Vector3(0, 0.03, 0), q + Vector3(0, 0.07, 0), 0.01, GUNMETAL, T_HARD))
		for fa in [0.0, 90.0]:
			p.append(part(box(Vector3(0.04, 0.03, 0.006)), q + Vector3(0, 0.065, 0), GUNMETAL, Vector3.ONE, Vector3(0, fa, 0), T_HARD))
	return p


## Lanzacohetes de juguete: caja verde oliva con seis tubos (2 x 3) y las puntas rojas de los cohetes
## asomando, marco amarillo, mira encima y empuñadura. Apunta hacia -z desde o.
static func _rocket_pod(o: Vector3) -> Array:
	var p: Array = []
	var dark := Color("#2A2E35")
	var c: Vector3 = o + Vector3(0, 0.05, -0.15)
	p.append(part(box(Vector3(0.17, 0.125, 0.33)), c, Color("#5A6B2A"), Vector3.ONE, Vector3.ZERO, T_HARD))
	# franjas amarillas y moradas (el color del arma en el marcador)
	p.append(part(box(Vector3(0.174, 0.129, 0.03)), c + Vector3(0, 0, 0.11), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.174, 0.129, 0.018)), c + Vector3(0, 0, 0.075), Color("#9B59E8"), Vector3.ONE, Vector3.ZERO, T_HARD))
	# marco de la boca
	p.append(part(box(Vector3(0.182, 0.137, 0.022)), c + Vector3(0, 0, -0.16), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	for row in 2:
		for col in 3:
			var q: Vector3 = c + Vector3(-0.052 + col * 0.052, -0.028 + row * 0.056, -0.172)
			p.append(ellip(q, Vector3(0.023, 0.023, 0.006), Color("#141018"), Vector3.ZERO, T_MATTE, 12))
			p.append(ellip(q + Vector3(0, 0, 0.004), Vector3(0.016, 0.016, 0.022), Color("#E8344E"), Vector3.ZERO, T_HARD, 10))
	# mira con lente y empuñadura
	p.append(part(box(Vector3(0.03, 0.03, 0.08)), c + Vector3(-0.05, 0.08, -0.02), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(ellip(c + Vector3(-0.05, 0.08, -0.062), Vector3(0.012, 0.012, 0.004), Color(0.6, 1.6, 2.4), Vector3.ZERO, T_GLOW, 8))
	p.append(limb(o + Vector3(0, -0.01, -0.07), o + Vector3(0, -0.09, -0.05), 0.019, dark, T_HARD))
	p.append(limb(o + Vector3(0, -0.01, -0.2), o + Vector3(0, -0.07, -0.2), 0.016, dark, T_HARD))
	return p


## Caja de cohetes de repuesto a la espalda: cuatro cohetes de pie con las puntas rojas
static func _rocket_pack(o: Vector3) -> Array:
	var p: Array = []
	p.append(part(box(Vector3(0.17, 0.13, 0.09)), o, Color("#4E5A22"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	p.append(part(box(Vector3(0.172, 0.02, 0.092)), o + Vector3(0, 0.035, 0), Color("#9B59E8"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	for k in 4:
		var q: Vector3 = o + Vector3(-0.06 + k * 0.04, 0.08, 0.006)
		p.append(limb(q, q + Vector3(0, 0.07, 0), 0.014, Color("#D8D2C4"), T_HARD))
		p.append(ellip(q + Vector3(0, 0.08, 0), Vector3(0.015, 0.025, 0.015), Color("#E8344E"), Vector3.ZERO, T_HARD, 10))
	return p


## Bomba de mortero en vuelo: gota verde oliva con aro amarillo, cola y cuatro aletas; la punta mira a -z
static func mortar_shell() -> ArrayMesh:
	if _toon_bear_cache.has("mortar_shell"):
		return _toon_bear_cache["mortar_shell"]
	var p: Array = []
	p.append(ellip(Vector3(0, 0, -0.02), Vector3(0.12, 0.12, 0.2), MORTAR_OLIVE, Vector3.ZERO, T_HARD, 18))
	p.append(ellip(Vector3(0, 0, -0.17), Vector3(0.05, 0.05, 0.06), TOY_YELLOW, Vector3.ZERO, T_HARD, 12))
	p.append(ellip(Vector3(0, 0, -0.06), Vector3(0.124, 0.124, 0.03), TOY_YELLOW, Vector3.ZERO, T_HARD, 18))
	p.append(limb(Vector3(0, 0, 0.12), Vector3(0, 0, 0.34), 0.04, GUNMETAL, T_HARD))
	for k in 4:
		p.append(part(box(Vector3(0.2, 0.012, 0.12)), Vector3(0, 0, 0.3), GUNMETAL, Vector3.ONE, Vector3(0, 0, 45 + k * 90), T_HARD))
	var m := merge([[p, T_HARD, toon_mat(0.03)]])
	_toon_bear_cache["mortar_shell"] = m
	return m


## Arma tal como se ve en la puerta (expositor): "body" fija y "spin" lo que gira
static func heavy_display(kind: String) -> Dictionary:
	var line := toon_mat(0.02)
	if kind == "ametralladora":
		return {"body": merge([[_minigun_body(Vector3(0, 0, 0.2)), T_HARD, line]]), "spin": minigun_barrels(), "spin_at": Vector3(0, 0, 0.0)}
	if kind == "agua":
		var w: Array = _water_gun(Vector3(0, 0, 0.22))
		w.append_array(_water_tank(Vector3(0, -0.01, 0.31), Vector3(0, -0.08, 0.2)))
		return {"body": merge([[w, T_HARD, line]]), "spin": null, "spin_at": Vector3.ZERO}
	if kind == "mortero":
		var mo: Array = _mortar_tube(Vector3(0, -0.04, 0.06))
		mo.append_array(_mortar_pack(Vector3(0, -0.06, 0.26)))
		return {"body": merge([[mo, T_HARD, line]]), "spin": null, "spin_at": Vector3.ZERO}
	if kind == "lanzacohetes":
		var rp: Array = _rocket_pod(Vector3(0, -0.04, 0.17))
		rp.append_array(_rocket_pack(Vector3(0, -0.07, 0.33)))
		return {"body": merge([[rp, T_HARD, line]]), "spin": null, "spin_at": Vector3.ZERO}
	var p: Array = _flamer_wand(Vector3(0, 0, 0.22))
	p.append_array(_flamer_tanks(Vector3(0, -0.02, 0.33), Vector3(0, -0.09, 0.18)))
	return {"body": merge([[p, T_HARD, line]]), "spin": null, "spin_at": Vector3.ZERO}


## Artillero: soldadito verde que sujeta el arma pesada a la cadera con las dos manos.
## Devuelve el rig del soldado con "hold" (tronco y brazos), "gun" y "spin" (si gira) colgados
## de la cadera; hay que ocultar los troncos normales tras cada pose.
static func toon_gunner_rig(kind: String) -> Dictionary:
	var key: String = "artillero_" + kind
	var rig: Dictionary = toon_soldier_rig(0)
	if not _toon_bear_cache.has(key):
		var g := Color("#4DAA36")
		var gd := Color("#2E7A22")
		var gl := Color("#6CC24C")
		var line := toon_mat(0.026)
		var fine := toon_mat(0.016)
		var t: Array = []
		t.append(ellip(Vector3(0, 0.12, 0), Vector3(0.125, 0.14, 0.095), g, Vector3(-8, 0, 0), T_SOFT, 18))
		t.append(ellip(Vector3(0, 0.015, 0), Vector3(0.12, 0.04, 0.095), gd, Vector3.ZERO, T_SOFT, 14))
		t.append(limb(Vector3(-0.09, 0.235, 0.1), Vector3(0.09, 0.235, 0.1), 0.038, gl, T_SOFT))
		# brazos: derecho a la empuñadura, izquierdo cruzado hasta el asa de delante
		t.append(limb(Vector3(0.12, 0.21, 0.0), Vector3(0.18, 0.12, -0.03), 0.038, g, T_SOFT))
		t.append(limb(Vector3(0.18, 0.12, -0.03), Vector3(0.12, 0.05, -0.1), 0.034, g, T_SOFT))
		t.append(limb(Vector3(-0.12, 0.21, 0.0), Vector3(-0.12, 0.13, -0.11), 0.038, g, T_SOFT))
		t.append(limb(Vector3(-0.12, 0.13, -0.11), Vector3(0.06, 0.14, -0.2), 0.034, g, T_SOFT))
		var o := Vector3(0.1, 0.07, 0.0)
		var gun: Array = []
		var spin_at := Vector3.ZERO
		if kind == "ametralladora":
			gun = _minigun_body(o + Vector3(0, 0, 0.0))
			# mochila de munición con la cinta de balas hasta el arma
			gun.append(part(box(Vector3(0.18, 0.16, 0.08)), Vector3(0, 0.14, 0.14), Color("#5E6B2E"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
			gun.append(part(box(Vector3(0.182, 0.02, 0.082)), Vector3(0, 0.17, 0.14), TOY_YELLOW, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
			var a := Vector3(0.09, 0.08, 0.15)
			var b := o + Vector3(-0.06, 0.02, -0.1)
			for k in 9:
				var u: float = k / 8.0
				var q: Vector3 = a.lerp(b, u) + Vector3(0.05 * sin(u * PI), -0.05 * sin(u * PI), 0)
				gun.append(ellip(q, Vector3(0.013, 0.02, 0.011), BRASS, Vector3(0, 0, -30), T_HARD, 8))
			spin_at = o + Vector3(0, 0, -0.2)
		elif kind == "agua":
			gun = _water_gun(o + Vector3(0, -0.005, -0.01))
			gun.append_array(_water_tank(Vector3(0, 0.15, 0.17), o + Vector3(0, -0.09, -0.05)))
		elif kind == "mortero":
			gun = _mortar_tube(o)
			gun.append_array(_mortar_pack(Vector3(0, 0.14, 0.15)))
		elif kind == "lanzacohetes":
			gun = _rocket_pod(o)
			gun.append_array(_rocket_pack(Vector3(0, 0.14, 0.15)))
		else:
			gun = _flamer_wand(o + Vector3(0, -0.01, -0.02))
			gun.append_array(_flamer_tanks(Vector3(0, 0.16, 0.16), o + Vector3(0, -0.09, -0.06)))
		_toon_bear_cache[key] = {"hold": merge([[t, T_SOFT, line]]), "gun": merge([[gun, T_HARD, fine]]), "spin_at": spin_at}
	var m: Dictionary = _toon_bear_cache[key]
	var hip: Node3D = rig["hip"]
	var hold := MeshInstance3D.new()
	hold.mesh = m["hold"]
	hip.add_child(hold)
	var gm := MeshInstance3D.new()
	gm.mesh = m["gun"]
	hip.add_child(gm)
	rig["hold"] = hold
	rig["gun"] = gm
	rig["meshes"].append(hold)
	rig["meshes"].append(gm)
	if kind == "ametralladora":
		var sp := MeshInstance3D.new()
		sp.mesh = minigun_barrels()
		sp.position = m["spin_at"]
		hip.add_child(sp)
		rig["spin"] = sp
		rig["meshes"].append(sp)
		rig["muzzle"] = (m["spin_at"] as Vector3) + Vector3(0, 0, -0.36)
	elif kind == "agua":
		rig["muzzle"] = Vector3(0.1, 0.081, -0.47)
	elif kind == "mortero":
		rig["muzzle"] = Vector3(0.1, 0.07, 0) + MORTAR_B + (MORTAR_B - MORTAR_A).normalized() * 0.03
	elif kind == "lanzacohetes":
		rig["muzzle"] = Vector3(0.1, 0.12, -0.34)
	else:
		rig["muzzle"] = Vector3(0.1, 0.08, -0.5)
	return rig


## Balón de playa hinchable (lo que lanza el oso jefe): seis gajos de colores con blanco
## entre medias y tapas blancas; radio 1. Cada gajo lleva sus vértices para que el borde sea nítido.
static func beach_ball() -> ArrayMesh:
	if _toon_bear_cache.has("beach_ball"):
		return _toon_bear_cache["beach_ball"]
	var gore_cols: Array = [Color("#E53935"), Color("#F7F3E8"), Color("#1E88E5"), Color("#F7F3E8"), Color("#FDD835"), Color("#F7F3E8")]
	var cap := Color("#F7F3E8")
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var rings: int = 18
	var per: int = 6
	for g in 6:
		var base: int = verts.size()
		for i in rings + 1:
			var phi: float = PI * float(i) / rings
			var y: float = cos(phi)
			var r: float = sin(phi)
			for j in per + 1:
				var th: float = TAU * (float(g) + float(j) / per) / 6.0
				var v := Vector3(r * cos(th), y, r * sin(th))
				verts.append(v)
				norms.append(v)
				var c: Color = cap if absf(y) > 0.94 else gore_cols[g]
				c.a = T_HARD / 10.0
				cols.append(c)
		for i in rings:
			for j in per:
				var a: int = base + i * (per + 1) + j
				var b: int = a + per + 1
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, toon_mat(0.035))
	_toon_bear_cache["beach_ball"] = am
	return am


## Coche de juguete (obstáculo que cruza la pista)
static func toy_car(c: Color) -> ArrayMesh:
	var p: Array = []
	p.append(part(box(Vector3(2.6, 0.7, 1.4)), Vector3(0, 0.75, 0), c))
	p.append(part(box(Vector3(1.4, 0.6, 1.25)), Vector3(-0.2, 1.35, 0), c))
	p.append(part(box(Vector3(1.2, 0.45, 1.3)), Vector3(-0.2, 1.35, 0), Color("#9FE3FF"), Vector3.ONE, Vector3.ZERO, PLASTIC))
	for sx in [-0.85, 0.85]:
		for sz in [-0.72, 0.72]:
			p.append(part(cylinder(0.38, 0.3, 14), Vector3(sx, 0.38, sz), Color("#262626"), Vector3.ONE, Vector3(90, 0, 0), MATTE))
			p.append(part(cylinder(0.18, 0.32, 10), Vector3(sx, 0.38, sz), Color("#E0E0E0"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(part(sphere(0.14, 8, 5), Vector3(1.3, 0.85, 0.45), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, GLOW))
	p.append(part(sphere(0.14, 8, 5), Vector3(1.3, 0.85, -0.45), Color("#FFF4B0"), Vector3.ONE, Vector3.ZERO, GLOW))
	return merge([[p, PLASTIC, toy_mat(NAVY, 0.035)]])


## Caja sorpresa de arma especial
static func crate() -> ArrayMesh:
	var p: Array = []
	p.append(part(box(Vector3(1.1, 1.1, 1.1)), Vector3(0, 0.55, 0), Color("#FF9A1F")))
	p.append(part(box(Vector3(1.14, 0.18, 1.14)), Vector3(0, 0.55, 0), Color("#FFE23B")))
	p.append(part(box(Vector3(0.18, 1.14, 1.14)), Vector3(0, 0.55, 0), Color("#FFE23B")))
	p.append(part(sphere(0.2, 10, 6), Vector3(0, 1.2, 0), Color("#FF5FA2")))
	return merge([[p, PLASTIC, toy_mat(NAVY, 0.03)]])


## Corcho-cohete del bazuquero
static func rocket() -> ArrayMesh:
	var p: Array = []
	p.append(part(cylinder(0.09, 0.32, 10), Vector3.ZERO, Color("#C98A4B"), Vector3.ONE, Vector3(90, 0, 0), MATTE))
	p.append(part(sphere(0.09, 10, 6), Vector3(0, 0, -0.17), Color("#E8344E"), Vector3(1, 1, 1.4)))
	# 6 dic: banda amarilla y cuatro aletas rojas atrás (antes era un cilindro liso)
	p.append(part(cylinder(0.094, 0.05, 10), Vector3(0, 0, -0.06), Color("#FFD23F"), Vector3.ONE, Vector3(90, 0, 0), PLASTIC))
	for k in 4:
		var a: float = PI * 0.5 * k + PI * 0.25
		p.append(part(box(Vector3(0.012, 0.09, 0.1)), Vector3(cos(a) * 0.1, sin(a) * 0.1, 0.13), Color("#E8344E"), Vector3.ONE, Vector3(0, 0, rad_to_deg(a) - 90.0), PLASTIC))
	return merge([[p, PLASTIC, toy_mat(NAVY, 0.012)]])


static func bullet() -> ArrayMesh:
	# trazadora: núcleo casi blanco que el glow convierte en un rayo brillante
	var p: Array = [part(capsule(0.07, 0.7), Vector3.ZERO, Color("#FFF3B0"), Vector3.ONE, Vector3(90, 0, 0), GLOW)]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.95, 0.7)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.25)
	m.emission_energy_multiplier = 7.0
	return merge([[p, GLOW, m]])


static func rng_f(k: int) -> float:
	return fposmod(sin(k * 12.9898) * 43758.5453, 1.0)


# ------------------------------------------------------------ dibujos animados en 3D
# Personajes con volumen real, luz en bandas y contorno de tinta (shaders/toon.gdshader).
# Tipos de superficie para el shader: TELA 0, DURO 1 (brillo), BRILLA 3, MATE 4.

const T_CLOTH := 0
const T_HARD := 1
const T_GLOW := 3
const T_MATTE := 4
## plástico blando de los soldaditos (6 dic): como la tela de antes, con manchas suaves pero sin la
## pelusa de peluche que se añadió el 5 dic (en los soldados horneados parecía suciedad)
const T_SOFT := 6
const INK := Color("#1A0F1E")

static var _toon_shader: Shader
static var _toon_mats: Dictionary = {}


static func toon_mat(outline_w: float = 0.0) -> ShaderMaterial:
	var key: String = str(outline_w)
	if _toon_mats.has(key):
		return _toon_mats[key]
	if _toon_shader == null:
		_toon_shader = load("res://shaders/toon.gdshader")
		if _outline_shader == null:
			_outline_shader = load("res://shaders/outline.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _toon_shader
	if outline_w > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline_shader
		o.set_shader_parameter("color", INK)
		o.set_shader_parameter("width", outline_w)
		m.next_pass = o
	_toon_mats[key] = m
	return m


## Pieza elipsoidal (esfera deformada) con más resolución para que el contorno quede liso.
static func ellip(pos: Vector3, r: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	# primero se deforma la esfera y luego se gira (part() lo hace al revés)
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))) * Basis.from_scale(r)
	return {"mesh": sphere(1.0, segs, max(segs / 2, 6)), "xf": Transform3D(b, pos), "color": color, "kind": kind}


## Cono (diente, garra) que apunta hacia +Y antes de rotarlo.
static func cone(pos: Vector3, r: float, h: float, color: Color, rot_deg: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return part(cylinder(r, h, 8, 0.0), pos, color, Vector3.ONE, rot_deg, kind)


const T_COTTON := 5


## Punto de la superficie de un elipsoide (centro c, radios r) en la dirección d, con algo de holgura
static func _surf(c: Vector3, r: Vector3, d: Vector3, lift: float = 0.0) -> Vector3:
	var dn: Vector3 = d.normalized()
	var t: float = 1.0 / Vector3(dn.x / r.x, dn.y / r.y, dn.z / r.z).length()
	var p: Vector3 = c + dn * t
	return p + _surf_n(c, r, d) * lift


static func _surf_n(c: Vector3, r: Vector3, d: Vector3) -> Vector3:
	var dn: Vector3 = d.normalized()
	var t: float = 1.0 / Vector3(dn.x / r.x, dn.y / r.y, dn.z / r.z).length()
	var p: Vector3 = dn * t
	return Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()


## Puntada de hilo en p (normal n) que cruza la dirección t; cross = puntada en X
static func _stitch(out: Array, p: Vector3, n: Vector3, t: Vector3, ln: float, col: Color, cross: bool = false) -> void:
	var y: Vector3 = n.cross(t).normalized()
	var x: Vector3 = y.cross(n).normalized()
	var b0 := Basis(x, y, n)
	var angs: Array = [PI * 0.25, -PI * 0.25] if cross else [0.0]
	for a in angs:
		var b: Basis = Basis(n, float(a)) * b0
		out.append({"mesh": box(Vector3(0.011, ln, 0.009)), "xf": Transform3D(b, p), "color": col, "kind": T_MATTE})


## Costura sobre un elipsoide: hilo de la dirección d0 a d1 con n puntadas que lo cruzan
static func _seam(out: Array, c: Vector3, r: Vector3, d0: Vector3, d1: Vector3, n: int, col: Color, ln: float = 0.055, cross: bool = false, line: bool = true) -> void:
	var prev := Vector3.ZERO
	for i in n + 1:
		var d: Vector3 = d0.normalized().slerp(d1.normalized(), float(i) / float(n))
		var p: Vector3 = _surf(c, r, d, 0.003)
		if i > 0:
			if line:
				out.append(limb(prev, p, 0.006, col.lightened(0.05), T_MATTE))
			_stitch(out, (prev + p) * 0.5, _surf_n(c, r, d), (p - prev).normalized(), ln, col, cross)
		prev = p


## Relleno de algodón que revienta por un roto: bolitas blancas de varios tamaños alrededor de p,
## abultando hacia n
static func _stuffing(out: Array, p: Vector3, n: Vector3, rad: float, count: int, seed_k: int = 0) -> void:
	var t: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var b: Vector3 = n.cross(t)
	for k in count:
		var a: float = float(k + seed_k) * 2.39996
		var rr: float = rad * sqrt(float(k) / float(count)) * 0.85
		var sz: float = rad * (0.42 - 0.18 * float(k) / float(count)) * (0.85 + 0.3 * rng_f(k * 7 + seed_k))
		var q: Vector3 = p + (t * cos(a) + b * sin(a)) * rr + n * (sz * 0.55 + rad * 0.12 * (1.0 - rr / rad))
		out.append(ellip(q, Vector3(sz, sz * 0.92, sz * 0.88), Color("#F4F0E6"), Vector3(0, a * 30.0, 0), T_COTTON, 10))


## Roto en la tela: hueco oscuro con el borde deshilachado (dientes de tela) alrededor
static func _tear(out: Array, p: Vector3, n: Vector3, rad: Vector2, edge: Color, seed_k: int = 0, hole: Color = Color("#2A1210")) -> void:
	var t: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var b: Vector3 = n.cross(t)
	var bs := Basis(t, b, n)
	out.append({"mesh": sphere(1.0, 14, 7), "xf": Transform3D(bs * Basis.from_scale(Vector3(rad.x, rad.y, 0.02)), p), "color": hole, "kind": T_MATTE})
	var m: int = 11
	for k in m:
		var a: float = TAU * float(k) / float(m) + rng_f(k + seed_k) * 0.3
		var e: Vector3 = p + (t * cos(a) * rad.x + b * sin(a) * rad.y) * 1.02 + n * 0.008
		var dir: Vector3 = -(t * cos(a) * rad.x + b * sin(a) * rad.y).normalized()
		var ln: float = 0.025 + 0.03 * rng_f(k * 3 + seed_k)
		out.append(cone(Vector3.ZERO, 0.016, ln, edge, Vector3.ZERO, T_CLOTH))
		var y: Vector3 = dir
		var x: Vector3 = y.cross(n).normalized()
		out[out.size() - 1]["xf"] = Transform3D(Basis(x, y, x.cross(y)), e + dir * ln * 0.45)


## Osito zombi de peluche (5 dic, referencia de Pablo «ese oso»): marrón y raído, un ojo de botón
## negro cosido con una X, el otro inyectado en sangre en una herida, costuras en la cabeza, ceño
## de enfado, dientes afilados con baba verde, pajarita roja, parches azul y amarillo y el relleno
## de algodón asomando por la tripa, una oreja, una mano y una rodilla. Mismo esqueleto que antes
## (cadera, cuello, mandíbula, hombros y caderas) y mismas medidas (~1,5 de alto).
static func toon_bear_parts(variant: int = 0) -> Dictionary:
	var fur: Color = [Color("#8A6236"), Color("#6E4A2C"), Color("#8E4A2E")][variant]
	var fur_d: Color = fur.darkened(0.22)
	var pale: Color = [Color("#D9B98A"), Color("#C9A57A"), Color("#DDAF86")][variant]
	var blue := Color("#4A86C8")
	var yellow := Color("#E8B23A")
	var bow := Color("#C8202E")
	var blood := Color("#9E0E22")
	var raw := Color("#5A0F18")
	var bone := Color("#F6EEDA")
	var slime := Color("#8CF03A")
	var thread := Color("#2A1A16")
	var thread_l := Color("#E9DFC6")
	var line := toon_mat(0.022)
	var fine := toon_mat(0.012)
	var flat := toon_mat(0.0)

	# --- tronco (pivote en la cadera)
	var t_main: Array = []
	var t_fine: Array = []
	var t_flat: Array = []
	var bc := Vector3(0, 0.2, 0)
	var br := Vector3(0.4, 0.43, 0.36)
	t_main.append(ellip(bc, br, fur, Vector3.ZERO, -1, 30))
	t_main.append(ellip(Vector3(0, 0.12, 0.17), Vector3(0.28, 0.3, 0.2), pale, Vector3.ZERO, -1, 26))
	# parche azul cosido en el costado y su costura
	var pd := Vector3(-0.62, 0.35, 0.72)
	var pp: Vector3 = _surf(bc, br, pd, 0.004)
	var pn: Vector3 = _surf_n(bc, br, pd)
	var pt: Vector3 = pn.cross(Vector3.UP).normalized()
	t_main.append({"mesh": box(Vector3(0.2, 0.18, 0.03)), "xf": Transform3D(Basis(pt, pn.cross(pt), pn).rotated(pn, 0.2), pp), "color": blue, "kind": T_CLOTH})
	for k in 4:
		var a: float = TAU * (float(k) + 0.5) / 4.0 + 0.2
		var q: Vector3 = pp + (pt * cos(a) * 0.105 + pn.cross(pt) * sin(a) * 0.095).rotated(pn, 0.2) * 1.4 * 0.72
		_stitch(t_flat, q + pn * 0.016, pn, (q - pp).normalized().cross(pn), 0.05, thread_l, false)
	# la tripa reventada: roto grande con el relleno saliendo
	var wd := Vector3(0.22, -0.18, 1.0)
	var wp: Vector3 = _surf(bc, br, wd, 0.0) + Vector3(0, 0, 0.012)
	var wn: Vector3 = _surf_n(bc, br, wd)
	_tear(t_fine, wp, wn, Vector2(0.12, 0.1), pale, 3)
	_stuffing(t_fine, wp + wn * 0.01, wn, 0.12, 13, 1)
	# costura del pecho de arriba abajo y otra en el costado
	_seam(t_flat, bc, br, Vector3(-0.08, 0.75, 1.0), Vector3(-0.16, -0.05, 1.0), 6, thread, 0.06, true)
	_seam(t_flat, bc, br, Vector3(0.95, 0.5, 0.35), Vector3(0.95, -0.3, 0.45), 4, thread, 0.05, false)
	# pajarita roja en el cuello
	for s in [-1.0, 1.0]:
		var pr := PrismMesh.new()
		pr.size = Vector3(0.2, 0.17, 0.07)
		t_main.append(part(pr, Vector3(s * 0.115, 0.42, 0.335), bow, Vector3.ONE, Vector3(-20, 0, -90.0 * s), T_CLOTH))
		t_fine.append(part(box(Vector3(0.013, 0.13, 0.075)), Vector3(s * 0.16, 0.42, 0.33), bow.darkened(0.25), Vector3.ONE, Vector3(-20, 0, 8 * s), T_CLOTH))
	t_main.append(ellip(Vector3(0, 0.42, 0.37), Vector3(0.052, 0.058, 0.04), bow.darkened(0.08), Vector3(-20, 0, 0), T_CLOTH, 12))

	# --- cabeza (pivote en el cuello); grande y redonda
	var h_main: Array = []
	var h_fine: Array = []
	var h_flat: Array = []
	var hc := Vector3(0, 0.27, 0.02)
	var hr := Vector3(0.37, 0.33, 0.32)
	h_main.append(ellip(hc, hr, fur, Vector3.ZERO, -1, 32))
	# orejas redondas: la izquierda cosida, la derecha rota con el relleno fuera
	for s in [-1.0, 1.0]:
		var ec := Vector3(s * 0.29, 0.55, -0.02)
		h_main.append(ellip(ec, Vector3(0.14, 0.14, 0.075), fur, Vector3(0, 0, -s * 18), -1, 20))
		h_fine.append(ellip(ec + Vector3(0, -0.01, 0.045), Vector3(0.085, 0.085, 0.03), pale, Vector3(0, 0, -s * 18), -1, 14))
	_seam(h_flat, Vector3(-0.29, 0.55, -0.02), Vector3(0.14, 0.14, 0.075), Vector3(-0.6, 0.6, 0.5), Vector3(0.4, 0.9, 0.4), 3, thread, 0.045, false)
	_tear(h_fine, Vector3(0.305, 0.555, 0.04), Vector3(0, 0.1, 1).normalized(), Vector2(0.06, 0.055), pale, 5)
	_stuffing(h_fine, Vector3(0.305, 0.555, 0.05), Vector3(0.2, 0.2, 1).normalized(), 0.065, 7, 2)
	# costuras de la cabeza: una de arriba abajo por la frente y otra de oreja a oreja
	_seam(h_flat, hc, hr, Vector3(0.12, 1.0, 0.25), Vector3(0.06, 0.45, 1.0), 6, thread, 0.06, true)
	_seam(h_flat, hc, hr, Vector3(-0.8, 0.75, 0.2), Vector3(0.1, 1.0, 0.05), 5, thread, 0.05, false)
	# ceño fruncido: dos rodetes de tela que bajan hacia el centro
	for s in [-1.0, 1.0]:
		h_main.append(ellip(_surf(hc, hr, Vector3(s * 0.42, 0.42, 1.0), -0.02), Vector3(0.13, 0.05, 0.06), fur_d, Vector3(-10, s * 18, s * 24), -1, 16))
	# ojo izquierdo: botón negro con cuatro agujeros, cosido con una X de hilo claro
	var le: Vector3 = _surf(hc, hr, Vector3(-0.42, 0.18, 1.0), 0.0)
	var ln: Vector3 = _surf_n(hc, hr, Vector3(-0.42, 0.18, 1.0))
	var lb := Basis(ln.cross(Vector3.UP).normalized(), Vector3.UP, ln).orthonormalized()
	lb = Basis(lb.x, lb.z.cross(lb.x), lb.z)
	h_fine.append({"mesh": cylinder(0.098, 0.03, 26), "xf": Transform3D(lb * Basis(Vector3.RIGHT, PI * 0.5), le + ln * 0.01), "color": Color("#1E1F24"), "kind": T_HARD})
	h_fine.append({"mesh": cylinder(0.075, 0.034, 24), "xf": Transform3D(lb * Basis(Vector3.RIGHT, PI * 0.5), le + ln * 0.014), "color": Color("#34363E"), "kind": T_HARD})
	for k in 4:
		var o: Vector3 = lb.x * (-0.026 + (k % 2) * 0.052) + lb.y * (-0.026 + (k / 2) * 0.052)
		h_flat.append(ellip(le + ln * 0.033 + o, Vector3(0.011, 0.011, 0.004), Color("#0E0E12"), Vector3.ZERO, T_MATTE, 8))
	for a in [PI * 0.25, -PI * 0.25]:
		h_flat.append({"mesh": box(Vector3(0.012, 0.13, 0.012)), "xf": Transform3D(Basis(ln, float(a)) * lb, le + ln * 0.036), "color": thread_l, "kind": T_MATTE})
	# ojo derecho: herida abierta alrededor, ojo saltón blanco con venas y el iris rojo
	var rd := Vector3(0.42, 0.16, 1.0)
	var re: Vector3 = _surf(hc, hr, rd, 0.0)
	var rn: Vector3 = _surf_n(hc, hr, rd)
	_tear(h_fine, re + rn * 0.004, rn, Vector2(0.125, 0.112), fur_d, 9, Color("#8A1626"))
	h_flat.append(ellip(re + rn * 0.012 + Vector3(0.055, -0.045, 0), Vector3(0.055, 0.04, 0.02), raw, Vector3(0, 20, -20), T_MATTE, 10))
	h_fine.append(ellip(re + rn * 0.03, Vector3(0.082, 0.08, 0.06), bone, Vector3.ZERO, T_HARD, 22))
	# venas: finas, desde el borde hacia el iris, con un quiebro
	for k in 10:
		var a2: float = TAU * float(k) / 10.0 + 0.3 + rng_f(k) * 0.3
		var v1: Vector3 = re + rn * 0.062 + Vector3(cos(a2), sin(a2), 0) * 0.074
		var vm: Vector3 = re + rn * 0.077 + Vector3(cos(a2 + 0.22), sin(a2 + 0.22), 0) * 0.056
		var v0: Vector3 = re + rn * 0.085 + Vector3(cos(a2 + 0.05), sin(a2 + 0.05), 0) * 0.042
		h_flat.append(limb(v1, vm, 0.0026, Color("#D02A36"), T_MATTE))
		h_flat.append(limb(vm, v0, 0.002, Color("#D02A36"), T_MATTE))
	h_fine.append(ellip(re + rn * 0.084, Vector3(0.038, 0.038, 0.012), Color("#E0202A"), Vector3.ZERO, T_GLOW, 14))
	h_flat.append(ellip(re + rn * 0.093, Vector3(0.017, 0.017, 0.006), Color("#120608"), Vector3.ZERO, T_MATTE, 10))
	h_flat.append(ellip(re + rn * 0.094 + Vector3(-0.012, 0.014, 0), Vector3(0.008, 0.008, 0.003), Color("#FFFFFF"), Vector3.ZERO, T_GLOW, 6))
	# puntadas sobre la mejilla, por fuera de la herida
	_seam(h_flat, hc, hr, Vector3(0.75, 0.05, 0.7), Vector3(0.62, -0.32, 0.8), 3, thread, 0.05, true, false)
	# hocico claro con la nariz grande y brillante
	h_main.append(ellip(Vector3(0, 0.15, 0.27), Vector3(0.21, 0.13, 0.14), pale, Vector3(-8, 0, 0), -1, 22))
	h_fine.append(ellip(Vector3(0, 0.225, 0.41), Vector3(0.075, 0.052, 0.046), Color("#2A1612"), Vector3(-10, 0, 0), T_HARD, 16))
	h_flat.append(limb(Vector3(0, 0.17, 0.405), Vector3(0, 0.12, 0.395), 0.007, thread, T_MATTE))
	# boca abierta: hueco rojo oscuro y una fila de dientes afilados de sierra
	h_flat.append(ellip(Vector3(0, 0.07, 0.3), Vector3(0.18, 0.085, 0.1), raw, Vector3.ZERO, T_MATTE, 16))
	for k in 9:
		var x: float = -0.152 + k * 0.038
		var big: bool = k == 0 or k == 8 or k == 4
		var tl: float = 0.085 if big else 0.06
		h_fine.append(cone(Vector3(x, 0.115 - tl * 0.5, 0.385 - x * x * 1.6), 0.02 if big else 0.016, tl, bone, Vector3(180, 0, (k - 4) * 3), T_HARD))
	# baba verde que cuelga de la boca hasta la pajarita
	h_fine.append(part(capsule(0.017, 0.17), Vector3(-0.075, -0.01, 0.36), slime, Vector3.ONE, Vector3(0, 0, 6), T_HARD))
	h_fine.append(ellip(Vector3(-0.08, -0.1, 0.36), Vector3(0.028, 0.034, 0.028), slime, Vector3.ZERO, T_HARD, 10))
	h_fine.append(part(capsule(0.011, 0.09), Vector3(0.05, 0.02, 0.37), slime, Vector3.ONE, Vector3(0, 0, -4), T_HARD))

	# --- mandíbula (pivote bajo el hocico; se abre girando hacia abajo)
	var j_main: Array = []
	var j_fine: Array = []
	j_main.append(ellip(Vector3(0, -0.035, 0.08), Vector3(0.18, 0.075, 0.12), pale, Vector3.ZERO, -1, 20))
	j_fine.append(ellip(Vector3(0, 0.005, 0.08), Vector3(0.13, 0.035, 0.085), Color("#B01E3C"), Vector3.ZERO, T_MATTE, 12))
	for k in 8:
		var x2: float = -0.125 + k * 0.0357
		var ln2: float = 0.075 if k == 0 or k == 7 else 0.055
		j_fine.append(cone(Vector3(x2, 0.03 + ln2 * 0.5, 0.17 - x2 * x2 * 2.0), 0.017, ln2, bone, Vector3(0, 0, (k - 3.5) * -4), T_HARD))

	# --- brazo (pivote en el hombro, cuelga hacia -Y); el derecho lleva el parche amarillo
	var a_main: Array = []
	var a_fine: Array = []
	var a_flat: Array = []
	a_main.append(part(capsule(0.115, 0.52), Vector3(0, -0.22, 0), fur, Vector3(1, 1, 0.95)))
	a_main.append(ellip(Vector3(0, -0.5, 0.0), Vector3(0.14, 0.125, 0.125), fur, Vector3.ZERO, -1, 20))
	a_fine.append(ellip(Vector3(0, -0.53, 0.075), Vector3(0.085, 0.075, 0.04), pale, Vector3(20, 0, 0), -1, 14))
	_seam(a_flat, Vector3(0, -0.22, 0), Vector3(0.115, 0.3, 0.11), Vector3(0, 0.6, 1), Vector3(0, -0.7, 1), 4, thread, 0.045, false)
	var ar_main: Array = a_main.duplicate()
	var ar_fine: Array = a_fine.duplicate()
	var ar_flat: Array = a_flat.duplicate()
	# derecho: parche amarillo en el antebrazo y la mano rota con el relleno fuera
	ar_main.append({"mesh": box(Vector3(0.15, 0.17, 0.03)), "xf": Transform3D(Basis(Vector3.UP, 0.15), Vector3(0.0, -0.18, 0.112)), "color": yellow, "kind": T_CLOTH})
	for k in 4:
		var yy: float = -0.105 - k * 0.05
		_stitch(ar_flat, Vector3(0.075, yy, 0.12), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.035, thread, false)
		_stitch(ar_flat, Vector3(-0.075, yy, 0.12), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.035, thread, false)
	_tear(ar_fine, Vector3(0.0, -0.53, 0.115), Vector3(0, -0.2, 1).normalized(), Vector2(0.06, 0.05), pale, 11)
	_stuffing(ar_fine, Vector3(0.0, -0.53, 0.125), Vector3(0, -0.2, 1).normalized(), 0.07, 8, 4)

	# --- pierna (pivote en la cadera, el pie en el suelo); la izquierda con la rodilla rota
	var l_main: Array = []
	var l_fine: Array = []
	l_main.append(part(capsule(0.145, 0.34), Vector3(0, -0.12, 0), fur))
	l_main.append(ellip(Vector3(0, -0.25, 0.07), Vector3(0.155, 0.095, 0.2), fur, Vector3.ZERO, -1, 20))
	l_fine.append(ellip(Vector3(0, -0.27, 0.23), Vector3(0.095, 0.055, 0.04), pale, Vector3(-30, 0, 0), -1, 14))
	var lr_main: Array = l_main.duplicate()
	var lr_fine: Array = l_fine.duplicate()
	_tear(l_fine, Vector3(0.0, -0.07, 0.143), Vector3(0, 0.1, 1).normalized(), Vector2(0.07, 0.06), pale, 13)
	_stuffing(l_fine, Vector3(0.0, -0.07, 0.15), Vector3(0, 0.15, 1).normalized(), 0.075, 8, 6)

	return {
		"torso": merge([[t_main, T_CLOTH, line], [t_fine, T_CLOTH, fine], [t_flat, T_MATTE, flat]]),
		"head": merge([[h_main, T_CLOTH, line], [h_fine, T_CLOTH, fine], [h_flat, T_MATTE, flat]]),
		"jaw": merge([[j_main, T_CLOTH, line], [j_fine, T_CLOTH, fine]]),
		"arm": merge([[a_main, T_CLOTH, line], [a_fine, T_CLOTH, fine], [a_flat, T_MATTE, flat]]),
		"arm_r": merge([[ar_main, T_CLOTH, line], [ar_fine, T_CLOTH, fine], [ar_flat, T_MATTE, flat]]),
		"leg": merge([[l_main, T_CLOTH, line], [l_fine, T_CLOTH, fine]]),
		"leg_r": merge([[lr_main, T_CLOTH, line], [lr_fine, T_CLOTH, fine]]),
	}


## Monta el osito de dibujos animados con sus pivotes (mismas claves que _build_bear de main.gd
## y además "jaw"). Las mallas se comparten entre todos los osos de la misma variante.
static var _toon_bear_cache: Dictionary = {}


static func toon_bear_rig(variant: int = 0) -> Dictionary:
	if not _toon_bear_cache.has(variant):
		_toon_bear_cache[variant] = toon_bear_parts(variant)
	var m: Dictionary = _toon_bear_cache[variant]
	var root := Node3D.new()
	var hip := Node3D.new()
	hip.position = Vector3(0, 0.3, 0)
	root.add_child(hip)
	var meshes: Array = []
	var torso := MeshInstance3D.new()
	torso.mesh = m["torso"]
	hip.add_child(torso)
	meshes.append(torso)
	var neck := Node3D.new()
	neck.position = Vector3(0, 0.5, 0.02)
	hip.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = m["head"]
	neck.add_child(head)
	meshes.append(head)
	var jaw := Node3D.new()
	jaw.position = Vector3(0, 0.1, 0.24)
	neck.add_child(jaw)
	var jm := MeshInstance3D.new()
	jm.mesh = m["jaw"]
	jaw.add_child(jm)
	meshes.append(jm)
	var arms: Array = []
	for s in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0.36 * s, 0.44, 0.04)
		hip.add_child(sh)
		var a := MeshInstance3D.new()
		a.mesh = m["arm_r"] if s > 0 and m.has("arm_r") else m["arm"]
		a.scale = Vector3(-1 if s < 0 else 1, 1, 1)
		sh.add_child(a)
		meshes.append(a)
		arms.append(sh)
	var legs: Array = []
	for s in [-1, 1]:
		var lp := Node3D.new()
		lp.position = Vector3(0.19 * s, 0.0, 0.0)
		hip.add_child(lp)
		var l := MeshInstance3D.new()
		l.mesh = m["leg_r"] if s > 0 and m.has("leg_r") else m["leg"]
		lp.add_child(l)
		meshes.append(l)
		legs.append(lp)
	return {"root": root, "hip": hip, "neck": neck, "jaw": jaw, "arms": arms, "legs": legs, "meshes": meshes, "torso": torso, "toon": true}


## Pieza alargada de a a b (brazo, pierna, fusil): cápsula girada para unir los dos puntos.
static func limb(a: Vector3, b: Vector3, r: float, color: Color, kind: int = -1, sq: Vector3 = Vector3.ONE) -> Dictionary:
	var d: Vector3 = b - a
	var l: float = d.length()
	var y: Vector3 = d / max(l, 0.0001)
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	var bs := Basis(x, y, z) * Basis.from_scale(sq)
	return {"mesh": capsule(r, l + r * 2.0), "xf": Transform3D(bs, (a + b) * 0.5), "color": color, "kind": kind}


static func _rig_from(m: Dictionary, hip_y: float, neck_y: float, sh: Vector3, leg_x: float, jaw_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var root := Node3D.new()
	var hip := Node3D.new()
	hip.position = Vector3(0, hip_y, 0)
	root.add_child(hip)
	var meshes: Array = []
	var torso := MeshInstance3D.new()
	torso.mesh = m["torso"]
	hip.add_child(torso)
	meshes.append(torso)
	var neck := Node3D.new()
	neck.position = Vector3(0, neck_y, 0)
	hip.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = m["head"]
	neck.add_child(head)
	meshes.append(head)
	var jaw := Node3D.new()
	jaw.position = jaw_pos
	neck.add_child(jaw)
	if m.has("jaw"):
		var jm := MeshInstance3D.new()
		jm.mesh = m["jaw"]
		jaw.add_child(jm)
		meshes.append(jm)
	var arms: Array = []
	if m.has("arm"):
		for s in [-1, 1]:
			var shn := Node3D.new()
			shn.position = Vector3(sh.x * s, sh.y, sh.z)
			hip.add_child(shn)
			var a := MeshInstance3D.new()
			a.mesh = m["arm_r"] if s > 0 and m.has("arm_r") else m["arm"]
			a.scale = Vector3(-1 if s < 0 else 1, 1, 1)
			shn.add_child(a)
			meshes.append(a)
			arms.append(shn)
	var legs: Array = []
	for s in [-1, 1]:
		var lp := Node3D.new()
		lp.position = Vector3(leg_x * s, 0.0, 0.0)
		hip.add_child(lp)
		var l := MeshInstance3D.new()
		l.mesh = m["leg_r"] if s > 0 and m.has("leg_r") else m["leg"]
		l.scale = Vector3(-1 if s < 0 else 1, 1, 1)
		lp.add_child(l)
		meshes.append(l)
		legs.append(lp)
	return {"root": root, "hip": hip, "neck": neck, "jaw": jaw, "arms": arms, "legs": legs, "meshes": meshes, "torso": torso, "toon": true}


## Soldadito de plástico verde de dibujos animados (mira hacia -Z: se le ve de espaldas).
## Tres troncos: "torso" corriendo con el fusil cruzado, "aim" apuntando al frente y "baz" con
## la bazuca. rank 1 = sargento (plástico caqui y boina roja), 2 = capitán (azul marino, gorra
## de plato y charreteras doradas): más grandes y de otro color para distinguirlos en el grupo.
## Cuerpos de élite (4 dic; Pablo eligió «pelotón entero»): colores del plástico (claro, oscuro,
## brillo) de cada cuerpo. El gorro y lo que llevan a la espalda van en _corps_gear: al pelotón se
## le ve de espaldas y pequeño, así que se reconocen por la silueta de la cabeza y la espalda.
## Sin escudos, banderas ni emblemas reales.
const CORPS_PAL := {
	"marina": ["#3557A0", "#1F3468", "#5274C0"],
	"rangers": ["#6E7C3C", "#4B5628", "#8C9C54"],
	"lanceros": ["#3F8A3E", "#285C28", "#5CAA56"],
	"bersaglieri": ["#3E5272", "#27364E", "#5A7294"],
	"blackwatch": ["#3A5E40", "#223D28", "#527E5A"],
	"seal": ["#33373F", "#1A1C21", "#4A505A"],
	"gurkhas": ["#7E7C48", "#57552E", "#9C9A62"],
	"extranjera": ["#BFA470", "#8E7446", "#D6BE8A"],
	"avispas": ["#2C2C33", "#16161A", "#44444E"],
	"sas": ["#454A52", "#2A2D33", "#5E646E"],
	"desembarco": ["#23347A", "#141F4C", "#3A50A8"],
	"legion": ["#7D8C58", "#56623C", "#9CAC74"],
}


static func toon_soldier_rig(rank: int = 0, corps: String = "") -> Dictionary:
	var key: String = ["soldado", "sargento", "capitan", "super"][clampi(rank, 0, 3)]
	if corps != "" and CORPS_PAL.has(corps):
		key = "elite_" + corps
	else:
		corps = ""
	if not _toon_bear_cache.has(key):
		var pal: Array = [["#4DAA36", "#2E7A22", "#6CC24C"], ["#C9A55C", "#8E7034", "#E0C27E"], ["#3D5FB8", "#233C80", "#5C7ED6"],
			["#E8B53A", "#B07D1A", "#FFD45E"]][clampi(rank, 0, 3)]
		if corps != "":
			pal = CORPS_PAL[corps]
		var g := Color(pal[0])
		var gd := Color(pal[1])
		var gl := Color(pal[2])
		var gold := Color("#F2C230")
		var line := toon_mat(0.026)
		var fine := toon_mat(0.016)
		# tronco con cinturón, cartucheras, mochila y manta enrollada (pivote en la cadera)
		var t: Array = []
		t.append(ellip(Vector3(0, 0.12, 0), Vector3(0.12, 0.14, 0.09), g, Vector3(-8, 0, 0), T_SOFT, 18))
		t.append(ellip(Vector3(0, 0.015, 0), Vector3(0.115, 0.04, 0.09), gd, Vector3.ZERO, T_SOFT, 14))
		t.append(ellip(Vector3(0, 0.14, 0.09), Vector3(0.095, 0.09, 0.055), gd, Vector3(-8, 0, 0), T_SOFT, 14))
		t.append(limb(Vector3(-0.09, 0.235, 0.1), Vector3(0.09, 0.235, 0.1), 0.038, gl, T_SOFT))
		var tf: Array = []
		for px in [-0.08, 0.08]:
			tf.append(ellip(Vector3(px, 0.02, -0.065), Vector3(0.032, 0.032, 0.024), gd, Vector3.ZERO, T_SOFT, 10))
		tf.append(ellip(Vector3(0, 0.1, 0.145), Vector3(0.055, 0.045, 0.02), gd.darkened(0.12), Vector3.ZERO, T_SOFT, 10))
		if rank == 1:
			# galones amarillos en la espalda y en los hombros
			for k in 3:
				for sx in [-1.0, 1.0]:
					tf.append(limb(Vector3(0, 0.215 - k * 0.03, 0.155), Vector3(sx * 0.05, 0.19 - k * 0.03, 0.15), 0.011, Color("#FFD23F"), T_HARD))
		elif rank == 2:
			for sx in [-1.0, 1.0]:
				tf.append(ellip(Vector3(sx * 0.11, 0.245, 0.0), Vector3(0.05, 0.018, 0.045), gold, Vector3(0, 0, sx * -15), T_HARD, 12))
		elif rank == 3:
			# súper soldado: de oro, con capa roja corta (por detrás se le sigue viendo el oro)
			tf.append(ellip(Vector3(0, 0.15, 0.155), Vector3(0.1, 0.13, 0.025), Color("#D32F2F"), Vector3(-10, 0, 0), T_SOFT, 14))
			tf.append(ellip(Vector3(0, 0.02, -0.09), Vector3(0.03, 0.025, 0.012), gold, Vector3.ZERO, T_HARD, 10))
		var corps_head: Array = []
		if corps != "":
			corps_head = _corps_gear(corps, t, tf, g, gd, gl)
		# 6 dic (Pablo: «sube el detalle y definición de todo»): equipo moldeado que se ve desde atrás
		# (la cámara va detrás del pelotón): cinturón con cartucheras y cantimplora, correas de la
		# mochila con su hebilla y tapa
		var belt: Color = gd.darkened(0.22)
		tf.append(ellip(Vector3(0, 0.038, 0.0), Vector3(0.109, 0.02, 0.086), belt, Vector3.ZERO, T_SOFT, 20))
		for px in [-0.045, 0.045]:
			tf.append(ellip(Vector3(px, 0.04, 0.082), Vector3(0.026, 0.024, 0.016), gd, Vector3.ZERO, T_HARD, 10))
		tf.append(ellip(Vector3(0.088, 0.025, 0.05), Vector3(0.026, 0.036, 0.024), gd.darkened(0.08), Vector3(0, 0, 8), T_HARD, 12))
		if corps == "":
			for sx in [-1.0, 1.0]:
				tf.append(limb(Vector3(sx * 0.064, 0.205, 0.13), Vector3(sx * 0.066, 0.258, 0.04), 0.011, belt, T_SOFT))
				tf.append(limb(Vector3(sx * 0.066, 0.258, 0.04), Vector3(sx * 0.07, 0.14, -0.088), 0.011, belt, T_SOFT))
			tf.append(ellip(Vector3(0, 0.205, 0.122), Vector3(0.088, 0.03, 0.04), gd.darkened(0.06), Vector3(-12, 0, 0), T_SOFT, 14))
			tf.append(ellip(Vector3(0, 0.168, 0.15), Vector3(0.016, 0.013, 0.006), Color("#C9B26A"), Vector3.ZERO, T_HARD, 8))
		# corriendo: fusil cogido delante; el cañón asoma inclinado sobre el hombro izquierdo
		var run: Array = t.duplicate()
		run.append(limb(Vector3(0.12, 0.21, 0.0), Vector3(0.18, 0.11, -0.03), 0.036, g, T_SOFT))
		run.append(limb(Vector3(0.18, 0.11, -0.03), Vector3(0.07, 0.07, -0.13), 0.033, g, T_SOFT))
		run.append(limb(Vector3(-0.12, 0.21, 0.0), Vector3(-0.18, 0.14, -0.05), 0.036, g, T_SOFT))
		run.append(limb(Vector3(-0.18, 0.14, -0.05), Vector3(-0.1, 0.22, -0.13), 0.033, g, T_SOFT))
		var run_f: Array = tf.duplicate()
		run_f.append_array(_rifle(Vector3(0.08, 0.05, -0.14), Vector3(-0.25, 0.42, -0.08), gd))
		# apuntando: culata al hombro derecho y cañón al frente, codos abiertos
		var aim: Array = t.duplicate()
		aim.append(limb(Vector3(0.12, 0.21, 0.0), Vector3(0.19, 0.15, -0.07), 0.036, g, T_SOFT))
		aim.append(limb(Vector3(0.19, 0.15, -0.07), Vector3(0.1, 0.19, -0.13), 0.033, g, T_SOFT))
		aim.append(limb(Vector3(-0.12, 0.21, 0.0), Vector3(-0.15, 0.14, -0.14), 0.036, g, T_SOFT))
		aim.append(limb(Vector3(-0.15, 0.14, -0.14), Vector3(0.07, 0.19, -0.27), 0.033, g, T_SOFT))
		var aim_f: Array = tf.duplicate()
		aim_f.append_array(_rifle(Vector3(0.1, 0.22, 0.03), Vector3(0.09, 0.24, -0.36), gd))
		# bazuca al hombro derecho: tubo naranja con bandas amarillas y el corcho-cohete asomando
		# (se tiene que distinguir de lejos del fusil)
		var baz: Array = t.duplicate()
		baz.append(limb(Vector3(0.12, 0.21, 0.0), Vector3(0.2, 0.16, -0.04), 0.036, g, T_SOFT))
		baz.append(limb(Vector3(0.2, 0.16, -0.04), Vector3(0.18, 0.25, -0.1), 0.033, g, T_SOFT))
		baz.append(limb(Vector3(-0.12, 0.21, 0.0), Vector3(-0.07, 0.16, -0.15), 0.036, g, T_SOFT))
		baz.append(limb(Vector3(-0.07, 0.16, -0.15), Vector3(0.15, 0.26, -0.22), 0.033, g, T_SOFT))
		var baz_f: Array = tf.duplicate()
		var tube := Color("#E0562C")
		var band := Color("#FFD23F")
		baz_f.append(limb(Vector3(0.2, 0.29, 0.22), Vector3(0.2, 0.31, -0.36), 0.052, tube, T_HARD))
		baz_f.append(limb(Vector3(0.2, 0.292, 0.13), Vector3(0.2, 0.294, 0.09), 0.057, band, T_HARD))
		baz_f.append(limb(Vector3(0.2, 0.305, -0.22), Vector3(0.2, 0.307, -0.26), 0.057, band, T_HARD))
		baz_f.append(ellip(Vector3(0.2, 0.312, -0.4), Vector3(0.046, 0.046, 0.065), Color("#C98A4B"), Vector3.ZERO, T_HARD, 12))
		baz_f.append(limb(Vector3(0.2, 0.26, -0.12), Vector3(0.2, 0.2, -0.13), 0.02, Color("#2E2E2E"), T_MATTE))
		# cabeza grande y casco con ala (de dibujo animado); boina o gorra de plato según el rango
		var h: Array = []
		h.append(ellip(Vector3(0, 0.06, 0), Vector3(0.08, 0.08, 0.08), Color("#1A1C20") if corps == "sas" else gl, Vector3.ZERO, T_SOFT, 16))
		if corps != "":
			h.append_array(corps_head)
		elif rank == 1:
			h.append(ellip(Vector3(0.015, 0.115, 0.0), Vector3(0.105, 0.045, 0.105), Color("#C8302E"), Vector3(0, 0, -12), T_SOFT, 18))
			h.append(ellip(Vector3(-0.05, 0.13, -0.06), Vector3(0.022, 0.022, 0.012), gold, Vector3.ZERO, T_HARD, 8))
		elif rank == 2:
			h.append(ellip(Vector3(0, 0.135, 0.0), Vector3(0.11, 0.05, 0.11), g, Vector3.ZERO, T_SOFT, 18))
			h.append(ellip(Vector3(0, 0.105, 0.0), Vector3(0.095, 0.022, 0.095), Color("#1A1A24"), Vector3.ZERO, T_HARD, 18))
			h.append(ellip(Vector3(0, 0.1, -0.085), Vector3(0.07, 0.012, 0.045), Color("#1A1A24"), Vector3(-10, 0, 0), T_HARD, 12))
			h.append(ellip(Vector3(0, 0.14, -0.1), Vector3(0.026, 0.024, 0.01), gold, Vector3.ZERO, T_HARD, 10))
		else:
			h.append(ellip(Vector3(0, 0.1, 0.005), Vector3(0.12, 0.085, 0.125), g, Vector3.ZERO, T_HARD, 20))
			h.append(ellip(Vector3(0, 0.08, 0.005), Vector3(0.14, 0.02, 0.145), gd, Vector3.ZERO, T_SOFT, 20))
		# pierna corta de soldadito de plástico con su bota
		var l: Array = []
		l.append(limb(Vector3(0, 0.0, 0), Vector3(0, -0.17, 0), 0.05, g, T_SOFT))
		var lf: Array = []
		lf.append(ellip(Vector3(0, -0.205, -0.03), Vector3(0.055, 0.042, 0.08), gd, Vector3.ZERO, T_SOFT, 12))
		lf.append(ellip(Vector3(0, -0.168, 0.0), Vector3(0.056, 0.022, 0.056), gd.darkened(0.1), Vector3.ZERO, T_SOFT, 14))
		_toon_bear_cache[key] = {
			"torso": merge([[run, T_SOFT, line], [run_f, T_HARD, fine]]),
			"aim": merge([[aim, T_SOFT, line], [aim_f, T_HARD, fine]]),
			"baz": merge([[baz, T_SOFT, line], [baz_f, T_HARD, fine]]),
			"head": merge([[h, T_SOFT, line]]),
			"leg": merge([[l, T_SOFT, line], [lf, T_SOFT, fine]]),
		}
	var m: Dictionary = _toon_bear_cache[key]
	var rig := _rig_from(m, 0.24, 0.27, Vector3.ZERO, 0.06)
	var aim_mi := MeshInstance3D.new()
	aim_mi.mesh = m["aim"]
	aim_mi.visible = false
	(rig["hip"] as Node3D).add_child(aim_mi)
	rig["aim"] = aim_mi
	var baz_mi := MeshInstance3D.new()
	baz_mi.mesh = m["baz"]
	baz_mi.visible = false
	(rig["hip"] as Node3D).add_child(baz_mi)
	rig["baz"] = baz_mi
	return rig


## Fusil de juguete de a a b (culata en a): culata de madera, cajón oscuro, cañón fino y correa
static func _rifle(a: Vector3, b: Vector3, strap: Color) -> Array:
	var out: Array = []
	var wood := Color("#8A5A32")
	var metal := Color("#2E322E")
	out.append(limb(a, a.lerp(b, 0.3), 0.03, wood, T_HARD))
	out.append(limb(a.lerp(b, 0.3), a.lerp(b, 0.62), 0.024, metal, T_HARD))
	out.append(limb(a.lerp(b, 0.42), a.lerp(b, 0.66), 0.027, wood.lightened(0.08), T_HARD))
	out.append(limb(a.lerp(b, 0.62), b, 0.013, metal, T_HARD))
	out.append(limb(a.lerp(b, 0.08), a.lerp(b, 0.6) + Vector3(0, -0.03, 0.04), 0.008, strap.darkened(0.2), T_SOFT))
	return out


## Gorro y equipo de cada cuerpo de élite. Añade a t (tronco) y tf (detalles del tronco) lo que
## llevan en la cintura y la espalda, y devuelve las piezas del gorro (cabeza: centro en y 0,06,
## radio 0,08; la espalda mira a +Z).
static func _corps_gear(corps: String, t: Array, tf: Array, g: Color, gd: Color, gl: Color) -> Array:
	var h: Array = []
	var red := Color("#D32F2F")
	var black := Color("#1C1E24")
	match corps:
		"marina":
			# casco azul marino y flotador naranja en la mochila
			h.append(ellip(Vector3(0, 0.1, 0.005), Vector3(0.12, 0.085, 0.125), Color("#1F2C55"), Vector3.ZERO, T_HARD, 20))
			h.append(ellip(Vector3(0, 0.08, 0.005), Vector3(0.14, 0.02, 0.145), Color("#14203F"), Vector3.ZERO, T_SOFT, 20))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.05
			ring.outer_radius = 0.085
			ring.rings = 14
			ring.ring_segments = 8
			tf.append(part(ring, Vector3(0, 0.15, 0.16), Color("#FF7A1A"), Vector3.ONE, Vector3(90, 0, 0), T_HARD))
			for k in 4:
				var a: float = TAU * float(k) / 4.0 + 0.4
				tf.append(ellip(Vector3(cos(a) * 0.068, 0.15 + sin(a) * 0.068, 0.185), Vector3(0.014, 0.014, 0.01), Color.WHITE, Vector3.ZERO, T_HARD, 8))
		"rangers":
			# boina tostada y cuerda enrollada en la mochila
			h.append(ellip(Vector3(0.015, 0.115, 0.0), Vector3(0.105, 0.045, 0.105), Color("#C8A974"), Vector3(0, 0, -12), T_SOFT, 18))
			tf.append(ellip(Vector3(0, 0.215, 0.13), Vector3(0.07, 0.028, 0.028), Color("#A8865A"), Vector3(0, 0, 90), T_SOFT, 12))
		"lanceros":
			# pañuelo verde anudado atrás con dos puntas y machete cruzado a la espalda
			var band := Color("#2E8B3A")
			h.append(ellip(Vector3(0, 0.09, 0.005), Vector3(0.088, 0.062, 0.09), band, Vector3.ZERO, T_SOFT, 18))
			h.append(ellip(Vector3(0, 0.085, 0.088), Vector3(0.026, 0.022, 0.02), band.darkened(0.15), Vector3.ZERO, T_SOFT, 10))
			h.append(limb(Vector3(0, 0.08, 0.095), Vector3(0.035, -0.005, 0.13), 0.013, band, T_SOFT))
			h.append(limb(Vector3(0, 0.08, 0.095), Vector3(-0.025, -0.015, 0.125), 0.013, band, T_SOFT))
			tf.append(limb(Vector3(-0.09, 0.03, 0.15), Vector3(0.1, 0.28, 0.15), 0.016, Color("#C9CDD4"), T_HARD, Vector3(1.8, 1.0, 0.5)))
			tf.append(limb(Vector3(-0.12, -0.01, 0.15), Vector3(-0.09, 0.03, 0.15), 0.017, Color("#3A2A1E"), T_HARD))
		"bersaglieri":
			# sombrero de ala ancha caído a la derecha con un penacho de plumas negras y verdes
			var hat := Color("#1E2430")
			h.append(ellip(Vector3(0.01, 0.105, 0.0), Vector3(0.165, 0.018, 0.155), hat, Vector3(0, 0, -10), T_SOFT, 20))
			h.append(ellip(Vector3(0.0, 0.135, 0.0), Vector3(0.085, 0.045, 0.085), hat, Vector3(0, 0, -10), T_SOFT, 16))
			# penacho grande cayendo hacia atrás por la derecha (de lejos tiene que verse la mata de plumas)
			for k in 9:
				var a: float = -0.5 + float(k) * 0.16
				var base := Vector3(0.085, 0.155, 0.0)
				var tip := base + Vector3(0.07 + 0.03 * sin(a * 3.0), -0.11 + 0.05 * cos(a * 2.0), 0.16 * sin(a) + 0.05)
				h.append(limb(base, tip, 0.034, Color("#1A2A22") if k % 2 == 0 else Color("#2F5A40"), T_SOFT, Vector3(1.0, 1.0, 0.6)))
		"blackwatch":
			# boina escocesa con borla y plumero rojo, y falda escocesa a cuadros
			var bonnet := Color("#2B3628")
			h.append(ellip(Vector3(0.01, 0.125, 0.0), Vector3(0.12, 0.04, 0.12), bonnet, Vector3(0, 0, 8), T_SOFT, 18))
			h.append(ellip(Vector3(0.02, 0.165, 0.0), Vector3(0.022, 0.02, 0.022), red, Vector3.ZERO, T_SOFT, 8))
			h.append(ellip(Vector3(-0.09, 0.15, -0.005), Vector3(0.032, 0.06, 0.03), red, Vector3(0, 0, 15), T_SOFT, 10))
			var tartan := Color("#1F3A34")
			t.append(part(cylinder(0.135, 0.13, 18, 0.118), Vector3(0, -0.04, 0), tartan, Vector3.ONE, Vector3.ZERO, T_SOFT))
			tf.append(part(cylinder(0.1365, 0.016, 18, 0.1325), Vector3(0, -0.015, 0), Color("#2A3F7A"), Vector3.ONE, Vector3.ZERO, T_SOFT))
			tf.append(part(cylinder(0.131, 0.01, 18, 0.128), Vector3(0, -0.06, 0), red, Vector3.ONE, Vector3.ZERO, T_SOFT))
		"seal":
			# capucha de neopreno con gafas de buceo y botella de aire amarilla a la espalda
			h.append(ellip(Vector3(0, 0.075, 0.005), Vector3(0.09, 0.088, 0.09), black, Vector3.ZERO, T_SOFT, 18))
			h.append(part(cylinder(0.092, 0.022, 18, 0.092), Vector3(0, 0.1, 0.0), Color("#3A3A3A"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
			h.append(ellip(Vector3(0, 0.12, -0.08), Vector3(0.06, 0.03, 0.02), Color("#FFC21A"), Vector3.ZERO, T_HARD, 12))
			tf.append(limb(Vector3(0, 0.03, 0.15), Vector3(0, 0.27, 0.15), 0.045, Color("#FFC21A"), T_HARD))
			tf.append(limb(Vector3(0, 0.27, 0.15), Vector3(0, 0.31, 0.15), 0.014, Color("#9AA0A8"), T_HARD))
		"gurkhas":
			# sombrero de ala ancha levantada por un lado y el cuchillo curvo en el cinturón
			var slouch := Color("#8A7A4A")
			h.append(ellip(Vector3(0.02, 0.1, 0.0), Vector3(0.155, 0.016, 0.15), slouch, Vector3.ZERO, T_SOFT, 20))
			h.append(ellip(Vector3(-0.125, 0.15, 0.0), Vector3(0.022, 0.065, 0.12), slouch, Vector3(0, 0, -12), T_SOFT, 14))
			h.append(ellip(Vector3(0.0, 0.135, 0.0), Vector3(0.085, 0.05, 0.085), slouch, Vector3.ZERO, T_SOFT, 16))
			h.append(part(cylinder(0.087, 0.02, 16, 0.087), Vector3(0, 0.11, 0), Color("#3A2E1E"), Vector3.ONE, Vector3.ZERO, T_SOFT))
			tf.append(limb(Vector3(0.05, 0.03, 0.12), Vector3(0.12, -0.03, 0.115), 0.018, Color("#C9CDD4"), T_HARD, Vector3(1.6, 1.0, 0.5)))
			tf.append(limb(Vector3(0.12, -0.03, 0.115), Vector3(0.16, -0.01, 0.11), 0.016, Color("#C9CDD4"), T_HARD, Vector3(1.4, 1.0, 0.5)))
			tf.append(limb(Vector3(0.0, 0.045, 0.12), Vector3(0.05, 0.03, 0.12), 0.016, Color("#3A2A1E"), T_HARD))
		"extranjera":
			# quepis blanco con visera negra, charreteras verdes con flecos rojos y faja azul
			h.append(part(cylinder(0.078, 0.1, 16, 0.07), Vector3(0, 0.13, 0.0), Color("#F4F4F0"), Vector3.ONE, Vector3(-6, 0, 0), T_HARD))
			h.append(part(cylinder(0.08, 0.02, 16, 0.08), Vector3(0, 0.09, 0.0), black, Vector3.ONE, Vector3(-6, 0, 0), T_HARD))
			h.append(ellip(Vector3(0, 0.085, -0.08), Vector3(0.06, 0.01, 0.04), black, Vector3(-12, 0, 0), T_HARD, 12))
			for sx in [-1.0, 1.0]:
				tf.append(ellip(Vector3(sx * 0.11, 0.245, 0.0), Vector3(0.05, 0.018, 0.045), Color("#2E7D32"), Vector3(0, 0, sx * -15), T_SOFT, 12))
				tf.append(ellip(Vector3(sx * 0.15, 0.228, 0.0), Vector3(0.022, 0.032, 0.042), red, Vector3(0, 0, sx * -15), T_SOFT, 10))
			t.append(ellip(Vector3(0, 0.02, 0), Vector3(0.123, 0.032, 0.097), Color("#1E40AF"), Vector3.ZERO, T_SOFT, 16))
		"avispas":
			# casco negro con raya amarilla, rayas de avispa en la mochila y alitas
			var yel := Color("#FFD21A")
			h.append(ellip(Vector3(0, 0.1, 0.005), Vector3(0.12, 0.085, 0.125), black, Vector3.ZERO, T_HARD, 20))
			h.append(ellip(Vector3(0, 0.12, 0.005), Vector3(0.025, 0.07, 0.13), yel, Vector3.ZERO, T_HARD, 14))
			for k in 3:
				tf.append(ellip(Vector3(0, 0.08 + k * 0.045, 0.142), Vector3(0.097, 0.012, 0.014), yel, Vector3(-8, 0, 0), T_HARD, 12))
			for sx in [-1.0, 1.0]:
				tf.append(ellip(Vector3(sx * 0.075, 0.22, 0.17), Vector3(0.075, 0.03, 0.008), Color("#D8ECFF"), Vector3(0, 0, sx * 28), T_HARD, 12))
		"sas":
			# pasamontañas negro (la cabeza) y boina color arena
			h.append(ellip(Vector3(0.015, 0.115, 0.0), Vector3(0.105, 0.045, 0.105), Color("#D9C49A"), Vector3(0, 0, -12), T_SOFT, 18))
			h.append(ellip(Vector3(-0.05, 0.13, -0.06), Vector3(0.02, 0.02, 0.01), Color("#2A4A8A"), Vector3.ZERO, T_HARD, 8))
		"desembarco":
			# gorra blanca de plato con visera negra y cinturón blanco
			h.append(ellip(Vector3(0, 0.135, 0.0), Vector3(0.11, 0.05, 0.11), Color("#F7F7F2"), Vector3.ZERO, T_HARD, 18))
			h.append(ellip(Vector3(0, 0.105, 0.0), Vector3(0.095, 0.022, 0.095), black, Vector3.ZERO, T_HARD, 18))
			h.append(ellip(Vector3(0, 0.1, -0.085), Vector3(0.07, 0.012, 0.045), black, Vector3(-10, 0, 0), T_HARD, 12))
			t.append(ellip(Vector3(0, 0.015, 0), Vector3(0.121, 0.026, 0.095), Color("#F7F7F2"), Vector3.ZERO, T_SOFT, 16))
			for sx in [-1.0, 1.0]:
				tf.append(limb(Vector3(sx * 0.115, 0.24, 0.0), Vector3(sx * 0.115, 0.2, 0.06), 0.012, red, T_SOFT))
		"legion":
			# gorrillo de cuartel con borla roja colgando delante y cuello de la camisa abierto
			# (la borla cuelga delante, pero se balancea hacia un lado para que se vea de espaldas)
			var cap := Color("#6E7E48")
			h.append(ellip(Vector3(0, 0.13, 0.0), Vector3(0.07, 0.058, 0.115), cap, Vector3(0, 0, 6), T_SOFT, 14))
			h.append(part(cylinder(0.074, 0.012, 14, 0.074), Vector3(0, 0.1, 0.0), red, Vector3(1.0, 1.0, 1.55), Vector3.ZERO, T_SOFT))
			h.append(limb(Vector3(0.0, 0.18, -0.1), Vector3(0.07, 0.12, -0.12), 0.01, red, T_SOFT))
			h.append(ellip(Vector3(0.085, 0.1, -0.12), Vector3(0.03, 0.04, 0.03), red, Vector3.ZERO, T_SOFT, 10))
			for sx in [-1.0, 1.0]:
				tf.append(limb(Vector3(sx * 0.03, 0.255, -0.06), Vector3(sx * 0.07, 0.22, -0.08), 0.012, gl, T_SOFT))
	return h


## Muñeca de porcelana zombi (mira hacia +Z). Unos 1,8 de alto.
static func toon_doll_rig() -> Dictionary:
	var key: String = "muneca"
	if not _toon_bear_cache.has(key):
		var dress := Color("#C8557E")
		var lace := Color("#F4EEF0")
		var skin := Color("#F2E2D6")
		var hair := Color("#E2A93A")
		var ink2 := Color("#22141E")
		var blood := Color("#A0102A")
		var line := toon_mat(0.022)
		var fine := toon_mat(0.012)
		var flat := toon_mat(0.0)
		# tronco: corpiño, falda de campana con puntilla, cuello de volantes y manchas
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(ellip(Vector3(0, 0.26, 0), Vector3(0.16, 0.2, 0.12), dress, Vector3.ZERO, -1, 18))
		t.append(part(cylinder(0.34, 0.38, 22, 0.14), Vector3(0, 0.03, 0), dress))
		t.append(ellip(Vector3(0, 0.12, 0.13), Vector3(0.12, 0.16, 0.05), lace, Vector3(-12, 0, 0), -1, 14))
		t.append(ellip(Vector3(0, 0.46, 0), Vector3(0.15, 0.045, 0.12), lace, Vector3.ZERO, -1, 16))
		for k in 14:
			var a: float = TAU * float(k) / 14.0
			tf.append(ellip(Vector3(cos(a) * 0.33, -0.16, sin(a) * 0.33), Vector3(0.05, 0.035, 0.05), lace, Vector3.ZERO, -1, 8))
		tl.append(ellip(Vector3(0.12, 0.0, 0.25), Vector3(0.06, 0.05, 0.02), blood, Vector3(0, 30, 10), T_MATTE, 10))
		tl.append(ellip(Vector3(-0.05, 0.3, 0.11), Vector3(0.04, 0.03, 0.015), blood, Vector3(0, -10, -20), T_MATTE, 10))
		tl.append(ellip(Vector3(-0.2, -0.05, 0.2), Vector3(0.05, 0.03, 0.02), Color("#5A2034"), Vector3(0, -40, 0), T_MATTE, 10))
		# cabeza de porcelana rajada: cuencas negras con pupila que brilla, boca con dientecitos
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(ellip(Vector3(0, 0.25, 0), Vector3(0.25, 0.27, 0.24), skin, Vector3.ZERO, T_HARD, 26))
		h.append(ellip(Vector3(0, 0.34, -0.05), Vector3(0.27, 0.22, 0.25), hair, Vector3(-15, 0, 0), -1, 22))
		for s in [-1.0, 1.0]:
			for k in 3:
				var top := Vector3(s * (0.2 + k * 0.03), 0.28 - k * 0.02, -0.06 - k * 0.05)
				h.append(limb(top, top + Vector3(s * 0.02, -0.26 + k * 0.03, 0.0), 0.045, hair))
			hf.append(ellip(Vector3(s * 0.075, 0.53, -0.02), Vector3(0.09, 0.055, 0.035), Color("#FF6FA8"), Vector3(0, 0, s * -20), -1, 12))
			hl.append(ellip(Vector3(s * 0.1, 0.27, 0.2), Vector3(0.075, 0.088, 0.03), ink2, Vector3.ZERO, T_MATTE, 14))
			hf.append(ellip(Vector3(s * 0.1, 0.265, 0.225), Vector3(0.018, 0.022, 0.01), Color("#CFFFF4"), Vector3.ZERO, T_GLOW, 8))
			hl.append(ellip(Vector3(s * 0.15, 0.15, 0.19), Vector3(0.05, 0.03, 0.015), Color("#F08BA8"), Vector3(0, s * 30, 0), T_MATTE, 10))
		hf.append(ellip(Vector3(0, 0.55, 0), Vector3(0.035, 0.035, 0.035), Color("#FF6FA8"), Vector3.ZERO, -1, 10))
		hl.append(ellip(Vector3(0, 0.12, 0.215), Vector3(0.05, 0.03, 0.02), Color("#3A0614"), Vector3.ZERO, T_MATTE, 12))
		hl.append(ellip(Vector3(0, 0.145, 0.22), Vector3(0.055, 0.012, 0.015), Color("#B0123A"), Vector3.ZERO, T_MATTE, 10))
		for k in 4:
			hf.append(cone(Vector3(-0.03 + k * 0.02, 0.125, 0.23), 0.008, 0.025, Color("#F4ECD2"), Vector3(180, 0, 0), T_HARD))
		# grieta que baja de la frente al ojo
		var crack := [Vector3(0.02, 0.48, 0.17), Vector3(0.05, 0.42, 0.2), Vector3(0.03, 0.38, 0.215), Vector3(0.07, 0.33, 0.215)]
		for k in crack.size() - 1:
			hl.append(limb(crack[k], crack[k + 1], 0.008, ink2, T_MATTE))
		# brazo de porcelana con manguita abullonada
		var a: Array = []
		a.append(ellip(Vector3(0, -0.02, 0), Vector3(0.075, 0.07, 0.07), dress, Vector3.ZERO, -1, 14))
		a.append(limb(Vector3(0, -0.06, 0), Vector3(0, -0.33, 0), 0.038, skin, T_HARD))
		a.append(ellip(Vector3(0, -0.37, 0.01), Vector3(0.045, 0.05, 0.03), skin, Vector3.ZERO, T_HARD, 10))
		# pierna con media blanca y zapato negro de hebilla
		var l: Array = []
		var lf: Array = []
		l.append(limb(Vector3(0, 0.0, 0), Vector3(0, -0.36, 0), 0.045, lace))
		l.append(ellip(Vector3(0, -0.4, 0.035), Vector3(0.055, 0.04, 0.085), Color("#1E1A24"), Vector3.ZERO, T_HARD, 12))
		lf.append(ellip(Vector3(0, -0.37, 0.06), Vector3(0.05, 0.012, 0.02), Color("#E8C35A"), Vector3.ZERO, T_HARD, 8))
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": merge([[h, T_CLOTH, line], [hf, T_CLOTH, fine], [hl, T_MATTE, flat]]),
			"arm": merge([[a, T_CLOTH, line]]),
			"leg": merge([[l, T_CLOTH, line], [lf, T_HARD, flat]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.42, 0.5, Vector3(0.17, 0.38, 0.0), 0.08)


## Conejo de peluche zombi (5 dic, referencia de Pablo «ese conejo»): morado y raído, orejas
## largas que se doblan (la derecha rota con el relleno fuera), cara de dos telas con una costura
## en medio, un ojo de botón rojo cosido con una X y el otro saltón e inyectado en sangre, ceño de
## enfado, boca abierta llena de dientes, parches y remiendos, y zarpas y pies claros. Es el de
## las hordas (horneado en sprites), el conejo gigante y el Conejo Rabioso del cuadrilátero.
static func toon_bunny_rig() -> Dictionary:
	var key: String = "conejo"
	if not _toon_bear_cache.has(key):
		var fur := Color("#93708F")
		var fur_d := Color("#6A4866")
		var fur_l := Color("#B094AC")
		var pale := Color("#EADBC6")
		var pink := Color("#E79AB4")
		var bone := Color("#F6EEDA")
		var raw := Color("#4E0C1E")
		var thread := Color("#24141E")
		var thread_l := Color("#F0E6D2")
		var line := toon_mat(0.02)
		var fine := toon_mat(0.011)
		var flat := toon_mat(0.0)
		# --- tronco
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		var bc := Vector3(0, 0.17, 0)
		var br := Vector3(0.26, 0.29, 0.24)
		t.append(ellip(bc, br, fur, Vector3.ZERO, -1, 26))
		t.append(ellip(Vector3(0, 0.12, 0.12), Vector3(0.17, 0.2, 0.14), pale, Vector3.ZERO, -1, 20))
		t.append(ellip(Vector3(0, 0.08, -0.23), Vector3(0.085, 0.085, 0.075), pale, Vector3.ZERO, T_COTTON, 14))
		_seam(tl, Vector3(0, 0.12, 0.12), Vector3(0.17, 0.2, 0.14), Vector3(0.1, 0.8, 1.0), Vector3(0.1, -0.6, 1.0), 5, thread, 0.04, true)
		# parche oscuro cosido en el hombro izquierdo y roto con relleno en el derecho
		var pd := Vector3(-0.8, 0.55, 0.45)
		var pp: Vector3 = _surf(bc, br, pd, 0.004)
		var pn: Vector3 = _surf_n(bc, br, pd)
		var pt: Vector3 = pn.cross(Vector3.UP).normalized()
		t.append({"mesh": box(Vector3(0.13, 0.12, 0.025)), "xf": Transform3D(Basis(pt, pn.cross(pt), pn).rotated(pn, -0.3), pp), "color": fur_d, "kind": T_CLOTH})
		_seam(tl, bc, br, pd + Vector3(0.18, 0.2, 0.1), pd + Vector3(0.18, -0.25, 0.1), 3, thread_l, 0.035, false, false)
		var sd := Vector3(0.85, 0.55, 0.5)
		var sp: Vector3 = _surf(bc, br, sd, 0.0)
		var sn: Vector3 = _surf_n(bc, br, sd)
		_tear(tf, sp, sn, Vector2(0.065, 0.055), fur_l, 21)
		_stuffing(tf, sp + sn * 0.008, sn, 0.07, 8, 3)
		# --- cabeza: dos telas cosidas por el medio
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		var hc := Vector3(0, 0.2, 0.02)
		var hr := Vector3(0.255, 0.235, 0.225)
		h.append(ellip(hc, hr, fur, Vector3.ZERO, -1, 28))
		# media cara izquierda de otra tela más oscura (abulta un poco)
		h.append(ellip(hc + Vector3(-0.045, 0.0, 0.012), Vector3(0.215, 0.228, 0.212), fur_d, Vector3.ZERO, T_CLOTH, 24))
		_seam(hl, hc, hr, Vector3(-0.02, 1.0, 0.35), Vector3(0.0, -0.05, 1.0), 6, thread, 0.045, true)
		# parchecito con puntadas arriba a la derecha
		_seam(hl, hc, hr, Vector3(0.55, 0.85, 0.45), Vector3(0.75, 0.55, 0.55), 2, thread, 0.035, true, false)
		# orejas largas que se doblan hacia fuera; la derecha, rota y con relleno
		for s in [-1.0, 1.0]:
			var e0 := Vector3(s * 0.1, 0.36, -0.02)
			var e1 := Vector3(s * 0.17, 0.6, -0.04)
			var e2 := Vector3(s * 0.33, 0.66, 0.0) if s < 0 else Vector3(s * 0.31, 0.6, 0.03)
			# 5 dic: más anchas y planas, en forma de hoja como en la referencia
			h.append(limb(e0, e1, 0.072, fur, -1, Vector3(1.4, 1, 0.42)))
			h.append(limb(e1, e2, 0.068, fur, -1, Vector3(1.35, 1, 0.4)))
			h.append(ellip(e1, Vector3(0.095, 0.085, 0.032), fur, Vector3.ZERO, -1, 14))
			hf.append(limb(e0 + Vector3(0, 0.04, 0.026), e1 + Vector3(0, 0, 0.024), 0.042, pink, -1, Vector3(1.5, 1, 0.3)))
			hf.append(limb(e1 + Vector3(0, 0, 0.024), e2.lerp(e1, 0.25) + Vector3(0, 0, 0.024), 0.038, pink, -1, Vector3(1.45, 1, 0.3)))
			if s > 0:
				var ep: Vector3 = e1.lerp(e2, 0.45) + Vector3(0, 0, 0.03)
				_tear(hf, ep, Vector3(0, 0.25, 1).normalized(), Vector2(0.05, 0.045), fur_l, 17)
				_stuffing(hf, ep + Vector3(0, 0, 0.006), Vector3(0, 0.3, 1).normalized(), 0.055, 7, 5)
			else:
				for k in 3:
					var q: Vector3 = e0.lerp(e1, 0.3 + k * 0.25) + Vector3(0, 0, 0.034)
					_stitch(hl, q, Vector3(0, 0, 1), (e1 - e0).normalized(), 0.04, thread, true)
		# ojo izquierdo: botón rojo con cuatro agujeros, cosido con una X de hilo claro
		var le: Vector3 = _surf(hc, hr, Vector3(-0.45, 0.2, 1.0), 0.0)
		var ln: Vector3 = _surf_n(hc, hr, Vector3(-0.45, 0.2, 1.0))
		var lx: Vector3 = ln.cross(Vector3.UP).normalized()
		var lb := Basis(-lx, ln.cross(-lx), ln) if lx.x < 0.0 else Basis(lx, ln.cross(lx), ln)
		hf.append({"mesh": cylinder(0.072, 0.026, 24), "xf": Transform3D(lb * Basis(Vector3.RIGHT, PI * 0.5), le + ln * 0.008), "color": Color("#B3121F"), "kind": T_HARD})
		hf.append({"mesh": cylinder(0.055, 0.03, 22), "xf": Transform3D(lb * Basis(Vector3.RIGHT, PI * 0.5), le + ln * 0.012), "color": Color("#E0283A"), "kind": T_HARD})
		for k in 4:
			var o: Vector3 = lb.x * (-0.019 + (k % 2) * 0.038) + lb.y * (-0.019 + (k / 2) * 0.038)
			hl.append(ellip(le + ln * 0.028 + o, Vector3(0.008, 0.008, 0.003), Color("#5A0610"), Vector3.ZERO, T_MATTE, 8))
		for a in [PI * 0.25, -PI * 0.25]:
			hl.append({"mesh": box(Vector3(0.01, 0.095, 0.01)), "xf": Transform3D(Basis(ln, float(a)) * lb, le + ln * 0.031), "color": thread_l, "kind": T_MATTE})
		# ojo derecho: saltón, blanco con venas, pupila pequeña; ceño de tela encima
		var rd := Vector3(0.45, 0.2, 1.0)
		var re: Vector3 = _surf(hc, hr, rd, 0.0)
		var rn: Vector3 = _surf_n(hc, hr, rd)
		hf.append(ellip(re + rn * 0.005, Vector3(0.078, 0.074, 0.03), Color("#5E5A66"), Vector3.ZERO, T_CLOTH, 16))
		hf.append(ellip(re + rn * 0.026, Vector3(0.064, 0.062, 0.05), bone, Vector3.ZERO, T_HARD, 22))
		for k in 5:
			var a2: float = TAU * float(k) / 5.0 + 0.9
			var v0: Vector3 = re + rn * 0.07 + Vector3(cos(a2), sin(a2), 0) * 0.026
			var v1: Vector3 = re + rn * 0.05 + Vector3(cos(a2 + 0.3), sin(a2 + 0.3), 0) * 0.058
			hl.append(limb(v0, v1, 0.0038, Color("#D8303A"), T_MATTE))
		hf.append(ellip(re + rn * 0.07 + Vector3(-0.012, 0.004, 0), Vector3(0.02, 0.02, 0.01), Color("#5A4A3A"), Vector3.ZERO, T_HARD, 12))
		hl.append(ellip(re + rn * 0.077 + Vector3(-0.014, 0.004, 0), Vector3(0.011, 0.011, 0.004), Color("#120608"), Vector3.ZERO, T_MATTE, 8))
		hl.append(ellip(re + rn * 0.078 + Vector3(-0.02, 0.012, 0), Vector3(0.005, 0.005, 0.002), Color("#FFFFFF"), Vector3.ZERO, T_GLOW, 6))
		for s in [-1.0, 1.0]:
			h.append(ellip(_surf(hc, hr, Vector3(s * 0.45, 0.52, 1.0), -0.015), Vector3(0.085, 0.032, 0.04), fur_d if s < 0 else fur, Vector3(-10, s * 15, s * 26), -1, 14))
		# hocico claro, nariz rosa y boca abierta con dientes de sierra (dos paletas en medio)
		h.append(ellip(Vector3(0, 0.105, 0.175), Vector3(0.125, 0.075, 0.085), pale, Vector3(-6, 0, 0), -1, 18))
		hf.append(ellip(Vector3(0, 0.155, 0.27), Vector3(0.03, 0.022, 0.02), pink, Vector3.ZERO, T_HARD, 10))
		hl.append(ellip(Vector3(0, 0.055, 0.205), Vector3(0.115, 0.05, 0.065), raw, Vector3.ZERO, T_MATTE, 14))
		for k in 10:
			var x: float = -0.099 + k * 0.022
			var mid: bool = k == 4 or k == 5
			var tl2: float = 0.05 if mid else (0.042 if k % 2 == 0 else 0.032)
			if mid:
				hf.append(part(box(Vector3(0.02, tl2, 0.012)), Vector3(x, 0.088 - tl2 * 0.5, 0.262 - x * x * 2.2), bone, Vector3.ONE, Vector3.ZERO, T_HARD))
			else:
				hf.append(cone(Vector3(x, 0.088 - tl2 * 0.5, 0.258 - x * x * 2.2), 0.011, tl2, bone, Vector3(180, 0, (k - 4.5) * 3), T_HARD))
		# bigotes de hilo
		for s in [-1.0, 1.0]:
			for k in 2:
				hl.append(limb(Vector3(s * 0.1, 0.12 - k * 0.022, 0.215), Vector3(s * 0.21, 0.135 - k * 0.04, 0.19), 0.0045, thread, T_MATTE))
		# --- mandíbula con su fila de dientes
		var j: Array = []
		var jf: Array = []
		j.append(ellip(Vector3(0, -0.022, 0.06), Vector3(0.1, 0.04, 0.07), pale, Vector3.ZERO, -1, 16))
		jf.append(ellip(Vector3(0, 0.0, 0.06), Vector3(0.075, 0.02, 0.05), Color("#B01E3C"), Vector3.ZERO, T_MATTE, 10))
		for k in 7:
			var x3: float = -0.066 + k * 0.022
			jf.append(cone(Vector3(x3, 0.018, 0.105 - x3 * x3 * 2.5), 0.01, 0.036, bone, Vector3(0, 0, (k - 3) * -4), T_HARD))
		# --- zarpa delantera (pivote en el hombro): brazo morado y zarpa clara con uñas
		var a: Array = []
		var af: Array = []
		var al: Array = []
		a.append(limb(Vector3(0, 0, 0), Vector3(0, -0.2, 0), 0.062, fur))
		a.append(ellip(Vector3(0, -0.24, 0.015), Vector3(0.075, 0.065, 0.08), pale, Vector3.ZERO, -1, 16))
		for k in 3:
			var x4: float = -0.03 + k * 0.03
			al.append(limb(Vector3(x4 * 0.9, -0.21, 0.08), Vector3(x4, -0.27, 0.085), 0.004, Color("#9A8A7A"), T_MATTE))
			af.append(cone(Vector3(x4, -0.3, 0.06), 0.011, 0.05, Color("#3A2A2E"), Vector3(200, 0, 0), T_HARD))
		var ar: Array = a.duplicate()
		var arf: Array = af.duplicate()
		var arl: Array = al.duplicate()
		# zarpa derecha remendada
		_stitch(arl, Vector3(0.0, -0.1, 0.062), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.03, thread_l, true)
		_stitch(arl, Vector3(0.0, -0.06, 0.062), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.03, thread_l, true)
		# --- pata trasera: muslo morado y pie grande claro
		var l: Array = []
		var lf: Array = []
		l.append(ellip(Vector3(0, -0.07, 0), Vector3(0.1, 0.13, 0.11), fur, Vector3.ZERO, -1, 16))
		l.append(ellip(Vector3(0, -0.22, 0.08), Vector3(0.08, 0.055, 0.17), pale, Vector3.ZERO, -1, 16))
		for k in 3:
			lf.append(limb(Vector3(-0.03 + k * 0.03, -0.2, 0.2), Vector3(-0.03 + k * 0.03, -0.215, 0.245), 0.004, Color("#9A8A7A"), T_MATTE))
		var lr: Array = l.duplicate()
		var lrf: Array = lf.duplicate()
		# muslo izquierdo con un parche
		l.append(ellip(Vector3(0.0, -0.04, 0.1), Vector3(0.06, 0.055, 0.02), fur_l, Vector3(0, 0, 15), T_CLOTH, 12))
		_stitch(lf, Vector3(0.05, -0.02, 0.112), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.03, thread, false)
		_stitch(lf, Vector3(-0.05, -0.06, 0.112), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.03, thread, false)
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": merge([[h, T_CLOTH, line], [hf, T_CLOTH, fine], [hl, T_MATTE, flat]]),
			"jaw": merge([[j, T_CLOTH, line], [jf, T_HARD, fine]]),
			"arm": merge([[a, T_CLOTH, line], [af, T_HARD, fine], [al, T_MATTE, flat]]),
			"arm_r": merge([[ar, T_CLOTH, line], [arf, T_HARD, fine], [arl, T_MATTE, flat]]),
			"leg": merge([[l, T_CLOTH, line], [lf, T_MATTE, flat]]),
			"leg_r": merge([[lr, T_CLOTH, line], [lrf, T_MATTE, flat]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.26, 0.4, Vector3(0.2, 0.3, 0.06), 0.13, Vector3(0, 0.06, 0.16))



# ------------------------------------------------------------ ataques del cielo (ronda 10)

## Avión de juguete: biplano rojo y amarillo de hojalata con un oso zombi de piloto, gafas
## de aviador y bufanda. Morro hacia -Z, ~2,1 de envergadura. Devuelve "body", "prop" (la
## hélice, gira en Z, va en "prop_at") y "pilot" (la cabeza, gira para mirar a la cámara,
## va en "pilot_at").
static func toy_plane() -> Dictionary:
	if _toon_bear_cache.has("plane"):
		return _toon_bear_cache["plane"]
	var red := Color("#E53935")
	var red_d := Color("#B71C1C")
	var yel := Color("#FFD23F")
	var blue := Color("#1E88E5")
	var white := Color("#F7F3E8")
	var p: Array = []
	# fuselaje rechoncho con franja blanca y capó amarillo
	p.append(ellip(Vector3(0, 0, 0.05), Vector3(0.27, 0.27, 0.86), red, Vector3.ZERO, T_HARD, 24))
	p.append(ellip(Vector3(0, 0, 0.42), Vector3(0.2, 0.2, 0.08), white, Vector3.ZERO, T_HARD, 16))
	p.append(part(cylinder(0.25, 0.2, 20), Vector3(0, 0, -0.74), yel, Vector3.ONE, Vector3(90, 0, 0), T_HARD))
	p.append(part(cylinder(0.13, 0.08, 14), Vector3(0, 0, -0.86), red_d, Vector3.ONE, Vector3(90, 0, 0), T_HARD))
	# dos alas amarillas con puntas rojas y puntales azules
	for wy in [-0.15, 0.43]:
		p.append(part(box(Vector3(2.0, 0.07, 0.44)), Vector3(0, wy, -0.22), yel, Vector3.ONE, Vector3.ZERO, T_HARD))
		for sx in [-1.0, 1.0]:
			p.append(part(box(Vector3(0.16, 0.08, 0.45)), Vector3(sx * 1.02, wy, -0.22), red, Vector3.ONE, Vector3.ZERO, T_HARD))
			# diana de colores en cada ala (bando de los peluches)
			p.append(part(cylinder(0.13, 0.02, 16), Vector3(sx * 0.62, wy + 0.04, -0.22), blue, Vector3.ONE, Vector3.ZERO, T_HARD))
			p.append(part(cylinder(0.07, 0.025, 14), Vector3(sx * 0.62, wy + 0.045, -0.22), white, Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-0.78, 0.78]:
		for sz in [-0.38, -0.06]:
			p.append(part(cylinder(0.025, 0.55, 6), Vector3(sx, 0.14, sz), blue, Vector3.ONE, Vector3.ZERO, T_HARD))
	# cola: estabilizador amarillo y timón azul
	p.append(part(box(Vector3(0.82, 0.05, 0.26)), Vector3(0, 0.04, 0.8), yel, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.05, 0.38, 0.3)), Vector3(0, 0.24, 0.82), blue, Vector3.ONE, Vector3(-10, 0, 0), T_HARD))
	# tren de aterrizaje
	for sx in [-0.3, 0.3]:
		p.append(limb(Vector3(sx * 0.4, -0.18, -0.34), Vector3(sx, -0.38, -0.34), 0.022, blue, T_HARD))
		p.append(part(cylinder(0.12, 0.07, 14), Vector3(sx, -0.4, -0.34), Color("#262626"), Vector3.ONE, Vector3(0, 0, 90), T_MATTE))
		p.append(part(cylinder(0.05, 0.075, 10), Vector3(sx, -0.4, -0.34), white, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
	# cabina: aro de madera alrededor del piloto
	p.append(part(cylinder(0.22, 0.07, 18), Vector3(0, 0.25, 0.12), Color("#6B4423"), Vector3.ONE, Vector3.ZERO, T_HARD))
	var body := merge([[p, T_HARD, toon_mat(0.03)]])
	# hélice de madera con buje rojo
	var q: Array = []
	q.append(part(box(Vector3(0.1, 1.0, 0.035)), Vector3.ZERO, Color("#8A5A2B"), Vector3.ONE, Vector3.ZERO, T_HARD))
	q.append(ellip(Vector3(0, 0, -0.04), Vector3(0.08, 0.08, 0.08), red, Vector3.ZERO, T_HARD, 12))
	var prop := merge([[q, T_HARD, toon_mat(0.02)]])
	# piloto: cabeza de oso zombi (la cara mira a -Z) con gafas de aviador y bufanda
	var fur := Color("#8C6B3C")
	var pale := Color("#E3C68C")
	var h: Array = []
	h.append(ellip(Vector3(0, 0.14, 0), Vector3(0.2, 0.18, 0.18), fur, Vector3.ZERO, T_CLOTH, 20))
	for sx in [-1.0, 1.0]:
		h.append(ellip(Vector3(sx * 0.15, 0.29, 0.01), Vector3(0.07, 0.07, 0.045), fur, Vector3.ZERO, T_CLOTH, 12))
		h.append(ellip(Vector3(sx * 0.15, 0.29, -0.025), Vector3(0.04, 0.04, 0.02), pale, Vector3.ZERO, T_CLOTH, 10))
		# gafas: aro de latón y cristal azulado sobre cada ojo
		h.append(part(cylinder(0.06, 0.04, 14), Vector3(sx * 0.075, 0.17, -0.16), BRASS, Vector3.ONE, Vector3(90, 0, 0), T_HARD))
		h.append(part(cylinder(0.045, 0.045, 14), Vector3(sx * 0.075, 0.17, -0.165), Color("#9FE3FF"), Vector3.ONE, Vector3(90, 0, 0), T_HARD))
	# ojo rojo que brilla tras el cristal derecho
	h.append(ellip(Vector3(0.075, 0.17, -0.19), Vector3(0.022, 0.022, 0.01), Color("#FF2A2A"), Vector3.ZERO, T_GLOW, 8))
	h.append(part(box(Vector3(0.42, 0.04, 0.3)), Vector3(0, 0.2, 0.0), Color("#5A3B2A"), Vector3.ONE, Vector3.ZERO, T_CLOTH))
	h.append(ellip(Vector3(0, 0.07, -0.15), Vector3(0.09, 0.07, 0.06), pale, Vector3.ZERO, T_CLOTH, 14))
	h.append(ellip(Vector3(0, 0.1, -0.205), Vector3(0.03, 0.024, 0.02), INK, Vector3.ZERO, T_HARD, 8))
	# boca cosida con dientes
	for k in 3:
		h.append(cone(Vector3((k - 1) * 0.03, 0.03, -0.19), 0.012, 0.035, Color("#F4ECD2"), Vector3(180, 0, 0), T_HARD))
	# bufanda roja y blanca que ondea hacia atrás
	h.append(ellip(Vector3(0, -0.04, 0.0), Vector3(0.17, 0.05, 0.16), red, Vector3.ZERO, T_CLOTH, 14))
	h.append(part(box(Vector3(0.08, 0.03, 0.34)), Vector3(0.06, -0.03, 0.26), white, Vector3.ONE, Vector3(-12, 8, 0), T_CLOTH))
	var pilot := merge([[h, T_CLOTH, toon_mat(0.018)]])
	var out := {"body": body, "prop": prop, "prop_at": Vector3(0, 0, -0.9), "pilot": pilot, "pilot_at": Vector3(0, 0.28, 0.12)}
	_toon_bear_cache["plane"] = out
	return out


## Oso zombi hecho una bola (lo que suelta el avión): brazos y patas abrazando el cuerpo,
## orejas fuera, un ojo cosido y otro rojo. Radio ~1, la cara mira a +Z.
static func bear_ball() -> ArrayMesh:
	if _toon_bear_cache.has("bear_ball"):
		return _toon_bear_cache["bear_ball"]
	var fur := Color("#8C6B3C")
	var fur_d := Color("#6E522C")
	var pale := Color("#E3C68C")
	var p: Array = []
	p.append(ellip(Vector3.ZERO, Vector3(1.0, 0.94, 1.0), fur, Vector3.ZERO, T_CLOTH, 28))
	# parche de otra tela y relleno que asoma por una costura
	p.append(ellip(Vector3(-0.62, 0.2, -0.62), Vector3(0.34, 0.3, 0.12), Color("#4FA3D9"), Vector3(0, -45, 10), T_CLOTH, 16))
	for k in 6:
		var a: float = float(k) * 1.1
		p.append(ellip(Vector3(0.7 + 0.08 * cos(a), 0.42 + 0.08 * sin(a), -0.5), Vector3(0.09, 0.08, 0.07), Color("#FFD23F"), Vector3.ZERO, T_CLOTH, 10))
	for sx in [-1.0, 1.0]:
		# orejas
		p.append(ellip(Vector3(sx * 0.56, 0.78, 0.12), Vector3(0.27, 0.26, 0.17), fur, Vector3(0, 0, -sx * 20), T_CLOTH, 16))
		p.append(ellip(Vector3(sx * 0.56, 0.77, 0.24), Vector3(0.15, 0.14, 0.07), pale, Vector3(0, 0, -sx * 20), T_CLOTH, 12))
		# brazos que abrazan la bola, con garras
		p.append(ellip(Vector3(sx * 0.62, -0.18, 0.62), Vector3(0.26, 0.24, 0.44), fur_d, Vector3(10, sx * 40, 0), T_CLOTH, 16))
		for c in 3:
			p.append(cone(Vector3(sx * (0.36 + c * 0.07), -0.24 + c * 0.03, 0.98), 0.03, 0.12, Color("#F4ECD2"), Vector3(70, 0, 0), T_HARD))
		# patas recogidas por debajo
		p.append(ellip(Vector3(sx * 0.42, -0.78, 0.4), Vector3(0.28, 0.22, 0.32), fur_d, Vector3(30, 0, 0), T_CLOTH, 16))
		p.append(ellip(Vector3(sx * 0.42, -0.82, 0.62), Vector3(0.16, 0.12, 0.08), pale, Vector3(30, 0, 0), T_CLOTH, 12))
	# cara: hocico, nariz, un ojo cosido en X y otro rojo
	p.append(ellip(Vector3(0, 0.12, 0.9), Vector3(0.34, 0.25, 0.2), pale, Vector3.ZERO, T_CLOTH, 18))
	p.append(ellip(Vector3(0, 0.2, 1.06), Vector3(0.1, 0.07, 0.06), INK, Vector3.ZERO, T_HARD, 10))
	for k in 2:
		p.append(part(box(Vector3(0.22, 0.04, 0.04)), Vector3(-0.32, 0.42, 0.88), INK, Vector3.ONE, Vector3(0, 0, 45 if k == 0 else -45), T_MATTE))
	p.append(ellip(Vector3(0.32, 0.42, 0.87), Vector3(0.1, 0.1, 0.05), Color("#F4ECD2"), Vector3.ZERO, T_HARD, 12))
	p.append(ellip(Vector3(0.32, 0.42, 0.91), Vector3(0.05, 0.05, 0.03), Color("#FF2A2A"), Vector3.ZERO, T_GLOW, 10))
	for k in 4:
		p.append(cone(Vector3(-0.12 + k * 0.08, -0.02, 1.02), 0.025, 0.08, Color("#F4ECD2"), Vector3(180, 0, 0), T_HARD))
	var m := merge([[p, T_CLOTH, toon_mat(0.035)]])
	_toon_bear_cache["bear_ball"] = m
	return m


## Globo aerostático de colores con cesta de mimbre. La cesta va en y=0 y el globo encima
## (~4,4 de alto en total). Gajos verticales del arco iris y faja amarilla en la boca.
static func balloon() -> Dictionary:
	if _toon_bear_cache.has("balloon"):
		return _toon_bear_cache["balloon"]
	var gore_cols: Array = [Color("#E53935"), Color("#FB8C00"), Color("#FDD835"), Color("#43A047"),
		Color("#1E88E5"), Color("#8E24AA"), Color("#E53935"), Color("#FB8C00"), Color("#FDD835"),
		Color("#43A047"), Color("#1E88E5"), Color("#8E24AA")]
	# 5 dic (Pablo: «más redondos»): bola casi entera y el doble de segmentos
	var R: float = 1.5
	var yc: float = 2.95
	var rings: int = 40
	var per: int = 9
	var ng: int = gore_cols.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	# perfil: casi esfera arriba que se estrecha hasta la boca
	var prof: Array = []
	for i in rings + 1:
		var s: float = float(i) / rings
		var r: float
		var y: float
		if s < 0.82:
			var a: float = s / 0.82 * PI * 0.78
			r = R * sin(a)
			y = R * cos(a)
		else:
			var u: float = smoothstep(0.0, 1.0, (s - 0.82) / 0.18)
			r = lerp(R * sin(PI * 0.78), R * 0.3, u)
			y = lerp(R * cos(PI * 0.78), -R * 1.18, u)
		prof.append(Vector2(r, y))
	for g in ng:
		var base: int = verts.size()
		for i in rings + 1:
			var pr: Vector2 = prof[i]
			var a2: Vector2 = prof[min(i + 1, rings)] - prof[max(i - 1, 0)]
			var n2 := Vector2(-a2.y, a2.x).normalized()
			if i == 0:
				n2 = Vector2(0, 1)
			for j in per + 1:
				var th: float = TAU * (float(g) + float(j) / per) / ng
				verts.append(Vector3(pr.x * cos(th), yc + pr.y, pr.x * sin(th)))
				norms.append(Vector3(n2.x * cos(th), n2.y, n2.x * sin(th)).normalized())
				var c: Color = gore_cols[g]
				if i <= 1:
					c = Color("#FDD835")
				c.a = T_HARD / 10.0
				cols.append(c)
		for i in rings:
			for j in per:
				var a: int = base + i * (per + 1) + j
				var b: int = a + per + 1
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var env := ArrayMesh.new()
	env.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	env.surface_set_material(0, toon_mat(0.035))
	# faja de la boca, cuerdas y cesta de mimbre con sacos de arena
	var wick := Color("#B07A3F")
	var wick_d := Color("#7A4E24")
	var p: Array = []
	var mouth_y: float = yc - R * 1.18
	p.append(part(cylinder(R * 0.33, 0.14, 18), Vector3(0, mouth_y + 0.05, 0), Color("#FDD835"), Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 8:
		var a3: float = TAU * k / 8.0 + PI / 8.0
		var top := Vector3(cos(a3) * R * 0.32, mouth_y, sin(a3) * R * 0.32)
		var bot := Vector3(signf(cos(a3)) * 0.4, 0.62, signf(sin(a3)) * 0.4)
		p.append(limb(top, bot, 0.016, Color("#EFE6D0"), T_MATTE))
	p.append(part(box(Vector3(0.86, 0.6, 0.86)), Vector3(0, 0.3, 0), wick, Vector3.ONE, Vector3.ZERO, T_MATTE))
	p.append(part(box(Vector3(0.94, 0.09, 0.94)), Vector3(0, 0.62, 0), wick_d, Vector3.ONE, Vector3.ZERO, T_MATTE))
	for k in 3:
		p.append(part(box(Vector3(0.88, 0.035, 0.88)), Vector3(0, 0.12 + k * 0.16, 0), wick_d, Vector3.ONE, Vector3.ZERO, T_MATTE))
	for k in 4:
		var a4: float = TAU * k / 4.0
		p.append(ellip(Vector3(cos(a4) * 0.5, 0.36, sin(a4) * 0.5), Vector3(0.09, 0.13, 0.09), Color("#D9C29A"), Vector3.ZERO, T_CLOTH, 10))
	var basket := merge([[p, T_MATTE, toon_mat(0.025)]])
	var out := {"envelope": env, "basket": basket, "top": yc + R}
	_toon_bear_cache["balloon"] = out
	return out


# ------------------------------------------------------------ gigantes de cada rincón (ronda 10)
# Mismo esqueleto que el oso (cadera, cuello, mandíbula, hombros y caderas): main.gd los anima
# igual al asomar por el lado de la pista y dar el manotazo. Miran hacia +Z.

## Cangrejo de peluche zombi del arenero: ojos en antenas, pinzas enormes y relleno saliendo.
static func toon_crab_rig() -> Dictionary:
	var key: String = "cangrejo"
	if not _toon_bear_cache.has(key):
		var shell := Color("#E2553A")
		var shell_d := Color("#B43A28")
		var belly := Color("#F6C08A")
		var stuff := Color("#FFD23F")
		var bone := Color("#F4ECD2")
		var ink2 := Color("#22141E")
		var thread := Color("#2A1A22")
		var line := toon_mat(0.022)
		var fine := toon_mat(0.012)
		var flat := toon_mat(0.0)
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(ellip(Vector3(0, 0.18, 0), Vector3(0.62, 0.3, 0.46), shell, Vector3.ZERO, -1, 30))
		t.append(ellip(Vector3(0, 0.08, 0.1), Vector3(0.5, 0.18, 0.36), belly, Vector3.ZERO, -1, 24))
		for k in 5:
			var a: float = lerp(-0.9, 0.9, float(k) / 4.0)
			t.append(ellip(Vector3(sin(a) * 0.5, 0.36, cos(a) * 0.12 - 0.08), Vector3(0.11, 0.07, 0.09), shell_d, Vector3.ZERO, -1, 12))
		# herida con relleno en el caparazón y costura
		var wc := Vector3(-0.28, 0.32, 0.25)
		tf.append(ellip(wc, Vector3(0.13, 0.08, 0.05), Color("#3A0712"), Vector3(-30, 20, 0), T_MATTE, 14))
		for k in 8:
			var b: float = float(k) * 2.4
			var rr: float = 0.02 + 0.06 * sqrt(float(k) / 8.0)
			tf.append(ellip(wc + Vector3(cos(b) * rr * 1.3, sin(b) * rr * 0.8, 0.03), Vector3.ONE * (0.045 - 0.02 * float(k) / 8.0), stuff, Vector3.ZERO, -1, 10))
		for k in 5:
			tl.append(part(box(Vector3(0.1, 0.016, 0.02)), Vector3(0.12 + k * 0.06, 0.42 - absf(k - 2.0) * 0.02, 0.18), thread, Vector3.ONE, Vector3(-40, 0, 30 if k % 2 == 0 else -30), T_MATTE))
		# cabeza: ojos en antenas (uno es un botón cosido, el otro brilla) y boca con dientes
		var h: Array = []
		var hf: Array = []
		for s in [-1.0, 1.0]:
			h.append(limb(Vector3(s * 0.12, 0.0, 0.2), Vector3(s * 0.2, 0.32, 0.26), 0.04, shell))
			h.append(ellip(Vector3(s * 0.2, 0.38, 0.27), Vector3(0.11, 0.11, 0.11), Color("#F4F0E6"), Vector3.ZERO, T_HARD, 16))
		hf.append(ellip(Vector3(0.2, 0.38, 0.37), Vector3(0.05, 0.05, 0.025), Color("#FF2A2A"), Vector3.ZERO, T_GLOW, 10))
		hf.append(ellip(Vector3(-0.2, 0.38, 0.37), Vector3(0.07, 0.07, 0.02), ink2, Vector3.ZERO, T_HARD, 12))
		for s2 in [-1.0, 1.0]:
			hf.append(part(box(Vector3(0.1, 0.018, 0.02)), Vector3(-0.2, 0.38, 0.39), thread, Vector3.ONE, Vector3(0, 0, 45 * s2), T_MATTE))
		hf.append(part(capsule(0.025, 0.2), Vector3(0.2, 0.5, 0.3), thread, Vector3.ONE, Vector3(0, 0, -70), T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(ellip(Vector3(0, -0.02, 0.08), Vector3(0.2, 0.07, 0.1), shell_d, Vector3.ZERO, -1, 16))
		jf.append(ellip(Vector3(0, 0.02, 0.1), Vector3(0.15, 0.035, 0.07), Color("#5A0A1E"), Vector3.ZERO, T_MATTE, 12))
		for k in 6:
			var x2: float = -0.12 + k * 0.048
			jf.append(cone(Vector3(x2, 0.05, 0.15 - absf(x2) * 0.3), 0.02, 0.08, bone, Vector3(0, 0, (k - 2.5) * -6), T_HARD))
		# brazo con pinza enorme (cuelga hacia -Y desde el hombro)
		var a2: Array = []
		var af: Array = []
		a2.append(part(capsule(0.08, 0.32), Vector3(0, -0.13, 0), shell))
		a2.append(ellip(Vector3(0, -0.42, 0.02), Vector3(0.2, 0.17, 0.13), shell, Vector3.ZERO, -1, 20))
		a2.append(ellip(Vector3(0.08, -0.66, 0.03), Vector3(0.1, 0.2, 0.09), shell, Vector3(0, 0, -14), -1, 16))
		a2.append(ellip(Vector3(-0.1, -0.62, 0.03), Vector3(0.07, 0.16, 0.07), shell_d, Vector3(0, 0, 20), -1, 14))
		for k in 3:
			af.append(cone(Vector3(0.0, -0.56 - k * 0.08, 0.04), 0.018, 0.07, bone, Vector3(0, 0, 90), T_HARD))
		af.append(ellip(Vector3(0.12, -0.38, 0.12), Vector3(0.05, 0.04, 0.03), stuff, Vector3.ZERO, -1, 10))
		# patas: tres patitas puntiagudas por lado
		var l: Array = []
		for k in 3:
			var zz: float = -0.18 + k * 0.18
			l.append(limb(Vector3(0.05, 0.0, zz), Vector3(0.32, 0.05, zz * 1.3), 0.045, shell))
			l.append(limb(Vector3(0.32, 0.05, zz * 1.3), Vector3(0.42, -0.4, zz * 1.4), 0.035, shell_d))
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": merge([[h, T_CLOTH, line], [hf, T_CLOTH, fine]]),
			"jaw": merge([[j, T_CLOTH, line], [jf, T_CLOTH, fine]]),
			"arm": merge([[a2, T_CLOTH, line], [af, T_CLOTH, fine]]),
			"leg": merge([[l, T_CLOTH, line]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.42, 0.22, Vector3(0.5, 0.2, 0.15), 0.3, Vector3(0, 0.12, 0.3))


## Robot de piezas de construcción de la ciudad: cabeza con tetones y antena, ojos rojos,
## boca de rejilla, pecho con botones y manos de pinza en C.
static func toon_robot_rig() -> Dictionary:
	var key: String = "robot"
	if not _toon_bear_cache.has(key):
		var body := Color("#9AA3B2")
		var dark := Color("#4A5160")
		var red := Color("#E8344E")
		var yel := Color("#FFD23F")
		var eye := Color("#FF2A2A")
		var line := toon_mat(0.02)
		var fine := toon_mat(0.01)
		var t: Array = []
		var tf: Array = []
		t.append(part(box(Vector3(0.62, 0.52, 0.42)), Vector3(0, 0.3, 0), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		t.append(part(box(Vector3(0.5, 0.2, 0.36)), Vector3(0, -0.02, 0), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
		t.append(part(box(Vector3(0.36, 0.26, 0.04)), Vector3(0, 0.32, 0.22), body, Vector3.ONE, Vector3.ZERO, T_HARD))
		for s in [-1.0, 1.0]:
			for k in 2:
				t.append(part(cylinder(0.055, 0.05, 12), Vector3(s * 0.2, 0.585, -0.1 + k * 0.2), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		var btn := [Color("#2EE66B"), yel, Color("#2FA8FF")]
		for k in 3:
			tf.append(part(cylinder(0.035, 0.03, 10), Vector3(-0.1 + k * 0.1, 0.38, 0.245), btn[k], Vector3.ONE, Vector3(90, 0, 0), T_GLOW))
		tf.append(part(box(Vector3(0.22, 0.05, 0.02)), Vector3(0, 0.26, 0.245), Color("#22141E"), Vector3.ONE, Vector3.ZERO, T_MATTE))
		# cables sueltos y una abolladura: está roto y enfadado
		tf.append(limb(Vector3(0.24, 0.12, 0.2), Vector3(0.3, -0.12, 0.24), 0.015, yel, T_HARD))
		tf.append(limb(Vector3(0.2, 0.1, 0.21), Vector3(0.22, -0.16, 0.25), 0.015, Color("#2FA8FF"), T_HARD))
		var h: Array = []
		var hf: Array = []
		h.append(part(box(Vector3(0.44, 0.34, 0.38)), Vector3(0, 0.2, 0), body, Vector3.ONE, Vector3.ZERO, T_HARD))
		for i in 2:
			for k in 2:
				h.append(part(cylinder(0.06, 0.06, 12), Vector3(-0.1 + i * 0.2, 0.4, -0.08 + k * 0.16), body, Vector3.ONE, Vector3.ZERO, T_HARD))
		h.append(part(cylinder(0.015, 0.22, 6), Vector3(0.14, 0.5, 0), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
		hf.append(ellip(Vector3(0.14, 0.62, 0), Vector3(0.04, 0.04, 0.04), eye, Vector3.ZERO, T_GLOW, 8))
		for s2 in [-1.0, 1.0]:
			h.append(part(box(Vector3(0.13, 0.07, 0.03)), Vector3(s2 * 0.1, 0.25, 0.19), Color("#22141E"), Vector3.ONE, Vector3(0, 0, -s2 * 14), T_MATTE))
			hf.append(part(box(Vector3(0.09, 0.03, 0.02)), Vector3(s2 * 0.1, 0.25, 0.205), eye, Vector3.ONE, Vector3(0, 0, -s2 * 14), T_GLOW))
			h.append(part(cylinder(0.05, 0.05, 10), Vector3(s2 * 0.24, 0.2, 0), yel, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
		var j: Array = []
		var jf: Array = []
		j.append(part(box(Vector3(0.34, 0.08, 0.3)), Vector3(0, -0.02, 0.02), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
		for k in 5:
			jf.append(part(box(Vector3(0.035, 0.06, 0.03)), Vector3(-0.12 + k * 0.06, 0.04, 0.15), Color("#F4ECD2"), Vector3.ONE, Vector3.ZERO, T_HARD))
		var a: Array = []
		a.append(part(box(Vector3(0.2, 0.2, 0.2)), Vector3(0, -0.02, 0), yel, Vector3.ONE, Vector3.ZERO, T_HARD))
		a.append(part(box(Vector3(0.14, 0.3, 0.14)), Vector3(0, -0.24, 0), body, Vector3.ONE, Vector3.ZERO, T_HARD))
		a.append(part(box(Vector3(0.17, 0.08, 0.17)), Vector3(0, -0.41, 0), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
		# pinza en C
		a.append(part(box(Vector3(0.22, 0.08, 0.18)), Vector3(0, -0.48, 0), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		a.append(part(box(Vector3(0.06, 0.2, 0.18)), Vector3(-0.08, -0.6, 0), red, Vector3.ONE, Vector3(0, 0, -10), T_HARD))
		a.append(part(box(Vector3(0.06, 0.2, 0.18)), Vector3(0.08, -0.6, 0), red, Vector3.ONE, Vector3(0, 0, 10), T_HARD))
		var l: Array = []
		l.append(part(box(Vector3(0.18, 0.3, 0.2)), Vector3(0, -0.15, 0), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
		l.append(part(box(Vector3(0.22, 0.1, 0.3)), Vector3(0, -0.33, 0.04), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_HARD, line], [tf, T_HARD, fine]]),
			"head": merge([[h, T_HARD, line], [hf, T_HARD, fine]]),
			"jaw": merge([[j, T_HARD, line], [jf, T_HARD, fine]]),
			"arm": merge([[a, T_HARD, line]]),
			"leg": merge([[l, T_HARD, line]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.38, 0.6, Vector3(0.42, 0.5, 0.0), 0.15, Vector3(0, 0.08, 0.05))


## Gorila de peluche zombi de la selva: pecho gris, brazos larguísimos con puños, colmillos.
static func toon_gorilla_rig() -> Dictionary:
	var key: String = "gorila"
	if not _toon_bear_cache.has(key):
		var fur := Color("#3E3848")
		var chest := Color("#8A8494")
		var face := Color("#B59C86")
		var stuff := Color("#FFD23F")
		var bone := Color("#F4ECD2")
		var ink2 := Color("#22141E")
		var thread := Color("#2A1A22")
		var line := toon_mat(0.022)
		var fine := toon_mat(0.012)
		var flat := toon_mat(0.0)
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(ellip(Vector3(0, 0.26, -0.02), Vector3(0.46, 0.44, 0.36), fur, Vector3(10, 0, 0), -1, 28))
		t.append(ellip(Vector3(0, 0.26, 0.16), Vector3(0.3, 0.3, 0.2), chest, Vector3.ZERO, -1, 22))
		for s in [-1.0, 1.0]:
			t.append(ellip(Vector3(s * 0.38, 0.5, 0.0), Vector3(0.2, 0.16, 0.2), fur, Vector3.ZERO, -1, 16))
		var wc := Vector3(0.14, 0.2, 0.34)
		tf.append(ellip(wc, Vector3(0.12, 0.1, 0.04), Color("#3A0712"), Vector3(0, 10, -20), T_MATTE, 14))
		for k in 9:
			var b: float = float(k) * 2.4
			var rr: float = 0.02 + 0.06 * sqrt(float(k) / 9.0)
			tf.append(ellip(wc + Vector3(cos(b) * rr * 1.2, sin(b) * rr, 0.03), Vector3.ONE * (0.045 - 0.018 * float(k) / 9.0), stuff, Vector3.ZERO, -1, 10))
		for k in 4:
			tl.append(part(box(Vector3(0.1, 0.016, 0.02)), Vector3(-0.12, 0.12 + k * 0.07, 0.34), thread, Vector3.ONE, Vector3(0, 0, 30 if k % 2 == 0 else -30), T_MATTE))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(ellip(Vector3(0, 0.2, 0.02), Vector3(0.27, 0.27, 0.25), fur, Vector3.ZERO, -1, 24))
		h.append(ellip(Vector3(0, 0.3, 0.12), Vector3(0.24, 0.08, 0.14), fur, Vector3.ZERO, -1, 16))
		h.append(ellip(Vector3(0, 0.18, 0.17), Vector3(0.19, 0.17, 0.12), face, Vector3.ZERO, -1, 20))
		for s in [-1.0, 1.0]:
			h.append(ellip(Vector3(s * 0.26, 0.22, 0.0), Vector3(0.07, 0.08, 0.04), face, Vector3(0, s * 20, 0), -1, 10))
		hl.append(ellip(Vector3(-0.08, 0.24, 0.27), Vector3(0.045, 0.045, 0.02), ink2, Vector3.ZERO, T_HARD, 12))
		hf.append(ellip(Vector3(0.08, 0.24, 0.27), Vector3(0.04, 0.035, 0.02), Color("#FF2A2A"), Vector3.ZERO, T_GLOW, 10))
		for s2 in [-1.0, 1.0]:
			hl.append(part(box(Vector3(0.07, 0.014, 0.014)), Vector3(-0.08, 0.24, 0.285), thread, Vector3.ONE, Vector3(0, 0, 45 * s2), T_MATTE))
			hf.append(part(capsule(0.022, 0.15), Vector3(s2 * 0.09, 0.32, 0.25), thread, Vector3.ONE, Vector3(-10, 0, -s2 * 60), T_MATTE))
		hf.append(ellip(Vector3(0, 0.17, 0.28), Vector3(0.07, 0.035, 0.03), ink2, Vector3.ZERO, T_MATTE, 10))
		var j: Array = []
		var jf: Array = []
		j.append(ellip(Vector3(0, -0.03, 0.08), Vector3(0.17, 0.07, 0.11), face, Vector3.ZERO, -1, 16))
		jf.append(ellip(Vector3(0, 0.01, 0.09), Vector3(0.13, 0.035, 0.08), Color("#C2264A"), Vector3.ZERO, T_MATTE, 12))
		for k in 6:
			var x2: float = -0.11 + k * 0.044
			var ln2: float = 0.1 if k == 0 or k == 5 else 0.05
			jf.append(cone(Vector3(x2, 0.03 + ln2 * 0.5, 0.16 - absf(x2) * 0.35), 0.02, ln2, bone, Vector3.ZERO, T_HARD))
		var a: Array = []
		var af: Array = []
		a.append(part(capsule(0.13, 0.42), Vector3(0, -0.18, 0), fur))
		a.append(part(capsule(0.12, 0.36), Vector3(0, -0.48, 0.02), fur))
		a.append(ellip(Vector3(0, -0.72, 0.03), Vector3(0.16, 0.14, 0.15), face, Vector3.ZERO, -1, 18))
		for k in 4:
			af.append(ellip(Vector3(-0.09 + k * 0.06, -0.8, 0.1), Vector3(0.035, 0.04, 0.035), face.darkened(0.15), Vector3.ZERO, -1, 8))
		af.append(ellip(Vector3(0.1, -0.32, 0.1), Vector3(0.04, 0.05, 0.03), stuff, Vector3.ZERO, -1, 10))
		var l: Array = []
		l.append(part(capsule(0.14, 0.3), Vector3(0, -0.1, 0), fur))
		l.append(ellip(Vector3(0, -0.24, 0.07), Vector3(0.14, 0.07, 0.18), face, Vector3.ZERO, -1, 14))
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": merge([[h, T_CLOTH, line], [hf, T_CLOTH, fine], [hl, T_MATTE, flat]]),
			"jaw": merge([[j, T_CLOTH, line], [jf, T_CLOTH, fine]]),
			"arm": merge([[a, T_CLOTH, line], [af, T_CLOTH, fine]]),
			"leg": merge([[l, T_CLOTH, line]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.3, 0.62, Vector3(0.44, 0.52, 0.02), 0.18, Vector3(0, 0.12, 0.2))


## Cascanueces zombi (ronda 11): soldadito de madera pintada con casaca roja, morrión negro con
## penacho y una mandíbula de palanca que se le ha descolgado. Cara de terror: ojos muy abiertos
## con la pupila diminuta, cejas levantadas y la boca abierta de par en par.
## Mira hacia +Z; unos 2 de alto con el penacho.
static func toon_nutcracker_rig() -> Dictionary:
	var key: String = "cascanueces"
	if not _toon_bear_cache.has(key):
		var coat := Color("#C42A3C")
		var coat_d := Color("#86182A")
		var gold := Color("#F2C230")
		var white := Color("#F4F0E6")
		var black := Color("#1E1A22")
		var navy := Color("#2B3F8C")
		var skin := Color("#EDD5BE")   # madera pintada, algo pálida
		var wood := Color("#C99A5E")   # madera desnuda donde saltó la pintura
		var ink2 := Color("#22141E")
		var line := toon_mat(0.022)
		var fine := toon_mat(0.012)
		var flat := toon_mat(0.0)
		# --- tronco (pivote en la cadera): casaca con faldones, botones dorados, bandolera blanca,
		# cinturón, charreteras y el sable colgando
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(part(cylinder(0.2, 0.5, 22, 0.215), Vector3(0, 0.25, 0), coat))
		t.append(ellip(Vector3(0, 0.5, 0), Vector3(0.215, 0.06, 0.19), coat, Vector3.ZERO, -1, 18))
		t.append(part(cylinder(0.25, 0.16, 22, 0.205), Vector3(0, -0.05, 0), coat))
		t.append(part(cylinder(0.213, 0.07, 22), Vector3(0, 0.06, 0), black))
		t.append(part(cylinder(0.12, 0.07, 16), Vector3(0, 0.55, 0), coat_d))
		tf.append(part(cylinder(0.125, 0.018, 16), Vector3(0, 0.585, 0), gold))
		t.append(part(cylinder(0.085, 0.1, 14), Vector3(0, 0.63, 0), skin))
		tf.append(part(box(Vector3(0.085, 0.065, 0.025)), Vector3(0, 0.06, 0.214), gold, Vector3.ONE, Vector3.ZERO, T_HARD))
		for k in 5:
			tf.append(ellip(Vector3(0, 0.15 + k * 0.075, 0.214), Vector3(0.022, 0.022, 0.014), gold, Vector3.ZERO, T_HARD, 8))
		# bandolera del hombro izquierdo a la cadera derecha, pegada a la casaca
		tf.append(limb(Vector3(-0.15, 0.47, 0.15), Vector3(0.0, 0.29, 0.218), 0.03, white, T_CLOTH, Vector3(1, 1, 0.4)))
		tf.append(limb(Vector3(0.0, 0.29, 0.218), Vector3(0.15, 0.1, 0.15), 0.03, white, T_CLOTH, Vector3(1, 1, 0.4)))
		for s in [-1.0, 1.0]:
			tf.append(ellip(Vector3(s * 0.2, 0.505, 0.0), Vector3(0.09, 0.032, 0.085), gold, Vector3(0, 0, s * -12), T_HARD, 14))
			for k in 4:
				var fz: float = -0.06 + k * 0.04
				tf.append(limb(Vector3(s * 0.26, 0.49, fz), Vector3(s * 0.275, 0.43, fz), 0.011, gold, T_HARD))
		# sable en su vaina, al costado izquierdo
		tf.append(limb(Vector3(-0.23, 0.0, 0.06), Vector3(-0.27, -0.42, 0.15), 0.022, black, T_HARD))
		tf.append(limb(Vector3(-0.22, 0.06, 0.05), Vector3(-0.2, 0.13, 0.03), 0.02, gold, T_HARD))
		tf.append(ellip(Vector3(-0.225, 0.045, 0.055), Vector3(0.045, 0.012, 0.03), gold, Vector3.ZERO, T_HARD, 10))
		# zombi: pintura saltada, una grieta y suciedad
		tl.append(ellip(Vector3(0.13, 0.33, 0.165), Vector3(0.05, 0.035, 0.012), wood, Vector3(0, 38, 10), T_MATTE, 10))
		tl.append(ellip(Vector3(-0.1, 0.12, 0.19), Vector3(0.04, 0.025, 0.012), wood, Vector3(0, -25, -15), T_MATTE, 10))
		var tcrack := [Vector3(0.17, 0.46, 0.12), Vector3(0.15, 0.4, 0.15), Vector3(0.165, 0.35, 0.13), Vector3(0.14, 0.28, 0.16)]
		for k in tcrack.size() - 1:
			tl.append(limb(tcrack[k], tcrack[k + 1], 0.007, ink2, T_MATTE))
		tl.append(ellip(Vector3(0.05, -0.1, 0.24), Vector3(0.07, 0.04, 0.015), Color("#4A3A2A"), Vector3(0, 10, 0), T_MATTE, 10))
		# --- cabeza (pivote en el cuello): garganta negra detrás de la mandíbula, cabeza de madera,
		# pelo blanco, morrión con visera, placa y penacho
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		hl.append(part(cylinder(0.145, 0.15, 18), Vector3(0, 0.07, 0), Color("#14060A"), Vector3.ONE, Vector3.ZERO, T_MATTE))
		h.append(part(cylinder(0.175, 0.3, 24), Vector3(0, 0.28, 0), skin, Vector3.ONE, Vector3.ZERO, T_HARD))
		h.append(ellip(Vector3(0, 0.13, -0.075), Vector3(0.185, 0.12, 0.125), white, Vector3.ZERO, -1, 18))
		for s in [-1.0, 1.0]:
			h.append(ellip(Vector3(s * 0.165, 0.2, 0.0), Vector3(0.05, 0.11, 0.09), white, Vector3(0, 0, s * -8), -1, 12))
		# morrión
		h.append(part(cylinder(0.185, 0.3, 24, 0.205), Vector3(0, 0.56, 0), black, Vector3.ONE, Vector3.ZERO, T_HARD))
		hf.append(part(cylinder(0.19, 0.04, 24), Vector3(0, 0.435, 0), gold, Vector3.ONE, Vector3.ZERO, T_HARD))
		hf.append(part(cylinder(0.208, 0.026, 24), Vector3(0, 0.702, 0), gold, Vector3.ONE, Vector3.ZERO, T_HARD))
		hf.append(ellip(Vector3(0, 0.42, 0.17), Vector3(0.15, 0.018, 0.085), black, Vector3(-12, 0, 0), T_HARD, 16))
		hf.append(ellip(Vector3(0, 0.57, 0.192), Vector3(0.062, 0.072, 0.02), gold, Vector3.ZERO, T_HARD, 14))
		hf.append(ellip(Vector3(0, 0.57, 0.208), Vector3(0.025, 0.028, 0.01), coat, Vector3.ZERO, T_HARD, 10))
		h.append(ellip(Vector3(0, 0.81, 0.02), Vector3(0.05, 0.115, 0.05), coat, Vector3(-8, 0, 0), -1, 14))
		hf.append(ellip(Vector3(0, 0.91, 0.035), Vector3(0.035, 0.04, 0.035), white, Vector3.ZERO, -1, 10))
		# cara de terror: cuencas hundidas, ojos enormes con la pupila diminuta, cejas levantadas
		# por dentro y una gota de sudor frío
		for s in [-1.0, 1.0]:
			hl.append(ellip(Vector3(s * 0.07, 0.292, 0.157), Vector3(0.074, 0.082, 0.02), Color("#3A2438"), Vector3(0, s * 22, 0), T_MATTE, 16))
			hf.append(ellip(Vector3(s * 0.07, 0.292, 0.165), Vector3(0.058, 0.068, 0.022), white, Vector3(0, s * 22, 0), T_HARD, 16))
			hl.append(ellip(Vector3(s * 0.066, 0.282, 0.19), Vector3(0.013, 0.015, 0.006), ink2, Vector3(0, s * 22, 0), T_MATTE, 8))
			hf.append(part(capsule(0.027, 0.14), Vector3(s * 0.082, 0.382, 0.15), white, Vector3.ONE, Vector3(-14, s * 20, s * 58), -1))
			hl.append(ellip(Vector3(s * 0.125, 0.2, 0.122), Vector3(0.035, 0.026, 0.018), Color("#D8707A"), Vector3(0, s * 45, 0), T_MATTE, 10))
			# bigote blanco caído
			hf.append(ellip(Vector3(s * 0.068, 0.168, 0.17), Vector3(0.08, 0.03, 0.04), white, Vector3(0, s * 15, s * -18), -1, 12))
		hf.append(ellip(Vector3(0, 0.225, 0.19), Vector3(0.036, 0.056, 0.05), Color("#E8A898"), Vector3(10, 0, 0), T_HARD, 12))
		hf.append(ellip(Vector3(0.135, 0.355, 0.11), Vector3(0.026, 0.042, 0.02), Color("#8FD8FF"), Vector3(0, 45, -12), T_HARD, 10))
		# dientes de arriba, cuadrados, al borde de la boca
		for k in 5:
			var ux: float = -0.08 + k * 0.04
			hf.append(part(box(Vector3(0.033, 0.05, 0.03)), Vector3(ux, 0.125, 0.158 - absf(ux) * 0.25), white, Vector3.ONE, Vector3.ZERO, T_HARD))
		# grieta en la mejilla y pintura saltada en la frente
		var crack := [Vector3(-0.15, 0.38, 0.085), Vector3(-0.13, 0.32, 0.11), Vector3(-0.152, 0.26, 0.085), Vector3(-0.135, 0.2, 0.105)]
		for k in crack.size() - 1:
			hl.append(limb(crack[k], crack[k + 1], 0.007, ink2, T_MATTE))
		hl.append(ellip(Vector3(0.11, 0.39, 0.13), Vector3(0.035, 0.022, 0.012), wood, Vector3(0, 40, 0), T_MATTE, 10))
		# --- mandíbula de palanca (pivote atrás, arriba): barbilla salida con barba blanca; al
		# abrirse cae, se adelanta y se tuerce (desencajada)
		var j: Array = []
		var jf: Array = []
		var jl: Array = []
		j.append(ellip(Vector3(0, -0.045, 0.135), Vector3(0.145, 0.06, 0.125), skin, Vector3.ZERO, T_HARD, 18))
		jl.append(ellip(Vector3(0, 0.008, 0.12), Vector3(0.11, 0.014, 0.1), Color("#7A1020"), Vector3.ZERO, T_MATTE, 12))
		for k in 5:
			var jx: float = -0.08 + k * 0.04
			jf.append(part(box(Vector3(0.032, 0.045, 0.028)), Vector3(jx, 0.02, 0.235 - absf(jx) * 0.3), white, Vector3.ONE, Vector3.ZERO, T_HARD))
		j.append(ellip(Vector3(0, -0.095, 0.15), Vector3(0.15, 0.06, 0.115), white, Vector3.ZERO, -1, 16))
		j.append(ellip(Vector3(0, -0.075, 0.245), Vector3(0.09, 0.07, 0.05), white, Vector3.ZERO, -1, 12))
		jf.append(part(capsule(0.014, 0.12), Vector3(0.065, -0.05, 0.265), Color("#9BE34A"), Vector3.ONE, Vector3(0, 0, 6), T_HARD))
		jf.append(ellip(Vector3(0.068, -0.115, 0.265), Vector3(0.022, 0.026, 0.022), Color("#9BE34A"), Vector3.ZERO, T_HARD, 10))
		# --- brazo (pivote en el hombro, cuelga hacia -Y): manga roja, puño dorado, guante blanco
		var a: Array = []
		var af: Array = []
		a.append(ellip(Vector3(0, -0.01, 0), Vector3(0.075, 0.075, 0.075), coat, Vector3.ZERO, -1, 14))
		a.append(limb(Vector3(0, -0.03, 0), Vector3(0, -0.3, 0.01), 0.062, coat))
		af.append(part(cylinder(0.07, 0.05, 14), Vector3(0, -0.325, 0.01), gold, Vector3.ONE, Vector3.ZERO, T_HARD))
		a.append(ellip(Vector3(0, -0.395, 0.015), Vector3(0.056, 0.066, 0.05), white, Vector3.ZERO, -1, 12))
		af.append(ellip(Vector3(-0.045, -0.375, 0.04), Vector3(0.022, 0.035, 0.022), white, Vector3(0, 0, 25), -1, 8))
		# --- pierna (pivote en la cadera): pantalón azul con franja dorada y bota negra alta
		var l: Array = []
		var lf: Array = []
		l.append(limb(Vector3(0, 0.0, 0), Vector3(0, -0.3, 0), 0.078, navy))
		lf.append(limb(Vector3(0.074, -0.02, 0.0), Vector3(0.074, -0.29, 0.0), 0.012, gold, T_HARD))
		l.append(limb(Vector3(0, -0.29, 0), Vector3(0, -0.5, 0), 0.085, black, T_HARD))
		l.append(ellip(Vector3(0, -0.275, 0.0), Vector3(0.1, 0.035, 0.1), black, Vector3.ZERO, T_HARD, 14))
		l.append(ellip(Vector3(0, -0.565, 0.045), Vector3(0.078, 0.05, 0.115), black, Vector3.ZERO, T_HARD, 14))
		_toon_bear_cache[key] = {
			"torso": merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": merge([[h, T_HARD, line], [hf, T_HARD, fine], [hl, T_MATTE, flat]]),
			"jaw": merge([[j, T_HARD, line], [jf, T_HARD, fine], [jl, T_MATTE, flat]]),
			"arm": merge([[a, T_CLOTH, line], [af, T_HARD, fine]]),
			"leg": merge([[l, T_CLOTH, line], [lf, T_HARD, fine]]),
		}
	return _rig_from(_toon_bear_cache[key], 0.615, 0.64, Vector3(0.24, 0.45, 0.0), 0.1, Vector3(0, 0.135, -0.06))


## Soldadito aplastado (ronda 10): tumbado boca arriba y chafado contra el suelo, con brazos
## y piernas abiertos y el fusil al lado. Pocos triángulos: se quedan muchos por el camino.
static func squashed_soldier(c: Color) -> ArrayMesh:
	var d: Color = c.darkened(0.3)
	var l: Color = c.lightened(0.18)
	var p: Array = []
	p.append(ellip(Vector3(0, 0.05, 0.0), Vector3(0.21, 0.05, 0.27), c, Vector3.ZERO, PLASTIC, 8))
	p.append(ellip(Vector3(0, 0.07, -0.02), Vector3(0.14, 0.03, 0.16), d, Vector3.ZERO, PLASTIC, 6))
	p.append(ellip(Vector3(0, 0.05, -0.38), Vector3(0.14, 0.045, 0.13), l, Vector3.ZERO, PLASTIC, 8))
	p.append(ellip(Vector3(0.03, 0.06, -0.47), Vector3(0.18, 0.04, 0.12), d, Vector3(0, 12, 0), PLASTIC, 8))
	for s in [-1.0, 1.0]:
		p.append(ellip(Vector3(s * 0.31, 0.035, -0.14), Vector3(0.19, 0.035, 0.055), c, Vector3(0, s * 32, 0), PLASTIC, 6))
		p.append(ellip(Vector3(s * 0.15, 0.035, 0.36), Vector3(0.065, 0.035, 0.22), c, Vector3(0, s * -14, 0), PLASTIC, 6))
	p.append(part(cylinder(0.17, 0.03, 10), Vector3(0.02, 0.02, 0.62), d))
	p.append(part(box(Vector3(0.05, 0.04, 0.52)), Vector3(0.4, 0.03, 0.06), d, Vector3.ONE, Vector3(0, -18, 0)))
	# ojos en cruz: está K.O.
	for s2 in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			p.append(part(box(Vector3(0.05, 0.01, 0.012)), Vector3(s2 * 0.05, 0.096, -0.36), NAVY, Vector3.ONE, Vector3(0, 45 * k, 0), MATTE))
	return merge([[p, PLASTIC, toy_mat()]])

# ------------------------------------------------------------ personajes hechos con IA (5 dic)
## Modelos de TRELLIS (imagen a 3D, licencia MIT) a partir de las referencias de Pablo, con
## huesos puestos por código: el peso de cada vértice sale de zonas con transiciones suaves, así
## la piel se dobla sin costuras (cada modelo es una sola pieza). Coordenadas del .glb: mira a +Z,
## de -0,5 a 0,5 de alto. Huesos: cuerpo, cabeza, boca, orejas (o coletas), brazos y piernas.
const IA_BONES := ["cuerpo", "cabeza", "boca", "oreja_i", "oreja_d", "brazo_i", "brazo_d", "pierna_i", "pierna_d", "codo_i", "codo_d", "rodilla_i", "rodilla_d", "pecho", "muneca_i", "muneca_d", "tobillo_i", "tobillo_d", "parpado"]
const IA_PARENT := [-1, 13, 1, 1, 1, 13, 13, 0, 0, 5, 6, 7, 8, 0, 9, 10, 11, 12, 1]
## Por personaje: alto en el juego (unidades del muñeco, luego se escala como el jefe), pivotes
## y zonas. cuello [y0, y1]; boca [z0, z1, y0, y1, ancho]; orejas [y0, y1, x0, x1] o vacío;
## brazos [x0, y0, y1, z0]; piernas: y de la cadera; ojos: de donde sale el láser.
## sat/brillo/propia: el color en el juego (shaders/ia_peluche.gdshader).
const IA_SPECS := {
	"conejo": {"glb": "res://modelos_ia/conejo_jefe_pie.glb", "alto": 1.05,
		"cadera": Vector3(0, -0.26, 0), "cuello_p": Vector3(0, -0.02, 0.0), "cuello": [-0.07, 0.02],
		"boca_p": Vector3(0, 0.07, 0.06), "boca": [0.08, 0.14, 0.0, 0.06, 0.12],
		"orejas_p": [Vector3(-0.15, 0.3, 0.0), Vector3(0.12, 0.32, 0.0)], "orejas": [0.26, 0.34, 0.03, 0.1],
		"brazos_p": [Vector3(-0.2, -0.04, 0.0), Vector3(0.2, -0.04, 0.0)], "brazos": [0.19, -0.25, 0.0, -1.0],
		"piernas_p": [Vector3(-0.17, -0.27, 0.0), Vector3(0.17, -0.27, 0.0)], "piernas": -0.27,
		"ojos": [Vector3(-0.12, 0.13, 0.16), Vector3(0.1, 0.13, 0.16)], "sat": 1.12, "brillo": 1.15, "propia": 0.3},
	"oso": {"glb": "res://modelos_ia/oso_jefe.glb", "alto": 1.1,
		"cadera": Vector3(0, -0.28, 0), "cuello_p": Vector3(0, 0.07, 0.02), "cuello": [0.03, 0.11],
		"boca_p": Vector3(0, 0.17, 0.1), "boca": [0.12, 0.19, 0.08, 0.15, 0.13],
		"oso": true, "orejas_p": [Vector3(-0.25, 0.29, -0.02), Vector3(0.20, 0.38, 0)], "orejas": [0.20, 0.32, 0.23, 0.31],
		"brazos_p": [Vector3(-0.2, 0.05, 0.0), Vector3(0.2, 0.05, 0.0)], "brazos": [0.2, -0.22, 0.14, -1.0],
		"piernas_p": [Vector3(-0.15, -0.28, 0.0), Vector3(0.15, -0.28, 0.0)], "piernas": -0.28,
		"ojos": [Vector3(-0.1, 0.29, 0.2), Vector3(0.11, 0.29, 0.19)], "sat": 1.15, "brillo": 1.2, "propia": 0.32,
		# un palo suelto que la IA pegó a la pata derecha (del poste del aro de la referencia)
		"cortar": [AABB(Vector3(0.27, 0.02, -1.0), Vector3(1.0, 1.0, 2.0))]},
	"muneca": {"glb": "res://modelos_ia/muneca.glb", "alto": 1.0,
		"zapato_y": -0.39,
		"cadera": Vector3(0, -0.26, 0), "cuello_p": Vector3(0, 0.06, 0.0), "cuello": [0.02, 0.1],
		"boca_p": Vector3(0, 0.14, 0.08), "boca": [0.14, 0.2, 0.08, 0.13, 0.1],
		"orejas_p": [Vector3(-0.22, 0.33, 0.0), Vector3(0.22, 0.33, 0.0)], "orejas": [0.05, 0.12, 0.2, 0.26],
		"brazos_p": [Vector3(-0.12, 0.0, 0.03), Vector3(0.12, 0.0, 0.03)], "brazos": [0.07, -0.12, 0.04, 0.06],
		"piernas_p": [Vector3(-0.13, -0.26, 0.0), Vector3(0.13, -0.26, 0.0)], "piernas": -0.26,
		"ojos": [Vector3(-0.1, 0.22, 0.22), Vector3(0.1, 0.22, 0.22)], "lean": -0.24, "sat": 1.1, "brillo": 1.12, "propia": 0.3},
	# 6 dic: los tres jefes que faltaban (mira a +Z; medidas sobre el gráfico de vértices)
	"cascanueces": {"glb": "res://modelos_ia/cascanueces.glb", "alto": 1.1,
		"cadera": Vector3(0, -0.2, 0), "cuello_p": Vector3(0, 0.08, 0.0), "cuello": [0.05, 0.12],
		"boca_p": Vector3(0, 0.17, 0.08), "boca": [0.1, 0.18, 0.08, 0.17, 0.1],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.18, 0.14, 0.0), Vector3(0.18, 0.14, 0.0)], "brazos": [0.17, -0.22, 0.17, -1.0],
		"piernas_p": [Vector3(-0.11, -0.2, 0.0), Vector3(0.11, -0.2, 0.0)], "piernas": -0.2,
		"ojos": [Vector3(-0.06, 0.22, 0.17), Vector3(0.06, 0.22, 0.17)], "lean": -0.12, "sat": 1.15, "brillo": 1.25, "propia": 0.34},
	"payaso": {"glb": "res://modelos_ia/payaso.glb", "alto": 1.05,
		"cadera": Vector3(0, -0.25, 0), "cuello_p": Vector3(0, 0.07, 0.0), "cuello": [0.04, 0.12],
		"boca_p": Vector3(0, 0.12, 0.08), "boca": [0.12, 0.2, 0.05, 0.12, 0.1],
		# los cascabeles del gorro hacen de orejas: se bambolean
		"orejas_p": [Vector3(-0.27, 0.3, 0.0), Vector3(0.27, 0.3, 0.0)], "orejas": [0.15, 0.25, 0.28, 0.34],
		"brazos_p": [Vector3(-0.18, 0.04, 0.0), Vector3(0.18, 0.1, 0.0)], "brazos": [0.17, -0.15, 0.16, -1.0],
		"piernas_p": [Vector3(-0.12, -0.25, 0.0), Vector3(0.12, -0.25, 0.0)], "piernas": -0.25,
		"ojos": [Vector3(-0.07, 0.2, 0.2), Vector3(0.08, 0.22, 0.2)], "lean": -0.1, "sat": 1.12, "brillo": 1.2, "propia": 0.32},
	"robot": {"glb": "res://modelos_ia/robot.glb", "alto": 1.0,
		"cadera": Vector3(0, -0.27, 0), "cuello_p": Vector3(0, 0.1, 0.0), "cuello": [0.08, 0.13],
		"boca_p": Vector3(0, 0.17, 0.08), "boca": [0.1, 0.17, 0.09, 0.17, 0.13],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.2, 0.04, 0.0), Vector3(0.2, 0.04, 0.0)], "brazos": [0.2, -0.27, 0.07, -0.12],
		"piernas_p": [Vector3(-0.13, -0.27, 0.0), Vector3(0.13, -0.27, 0.0)], "piernas": -0.27,
		"ojos": [Vector3(-0.06, 0.24, 0.2), Vector3(0.07, 0.24, 0.2)], "lean": -0.1, "sat": 1.12, "brillo": 1.2, "propia": 0.32},
	# 7 dic: oso pardo, conejo gris y ventrílocuo (aún sin papel en la partida; listos para jefes)
	"oso_pardo": {"glb": "res://modelos_ia/oso_pardo.glb", "alto": 1.1,
		"cadera": Vector3(0, -0.25, 0), "cuello_p": Vector3(0, 0.03, 0.0), "cuello": [0.0, 0.08],
		"boca_p": Vector3(0, 0.12, 0.12), "boca": [0.15, 0.24, 0.05, 0.12, 0.1],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.2, 0.02, 0.0), Vector3(0.2, 0.02, 0.0)], "brazos": [0.18, -0.25, 0.05, -1.0],
		"piernas_p": [Vector3(-0.12, -0.25, 0.0), Vector3(0.12, -0.25, 0.0)], "piernas": -0.25,
		"ojos": [Vector3(-0.13, 0.18, 0.25), Vector3(0.08, 0.24, 0.25)], "lean": -0.15, "sat": 1.15, "brillo": 1.2, "propia": 0.32},
	"conejo_gris": {"glb": "res://modelos_ia/conejo_gris.glb", "alto": 1.05,
		"cadera": Vector3(0, -0.25, 0), "cuello_p": Vector3(0, 0.03, 0.0), "cuello": [0.0, 0.07],
		"boca_p": Vector3(0, 0.11, 0.08), "boca": [0.12, 0.2, 0.04, 0.11, 0.1],
		"orejas_p": [Vector3(-0.12, 0.3, 0.0), Vector3(0.1, 0.3, 0.0)], "orejas": [0.26, 0.34, 0.06, 0.12],
		"brazos_p": [Vector3(-0.18, 0.02, 0.0), Vector3(0.18, 0.02, 0.0)], "brazos": [0.17, -0.2, 0.05, -1.0],
		"piernas_p": [Vector3(-0.13, -0.25, 0.0), Vector3(0.13, -0.25, 0.0)], "piernas": -0.25,
		"ojos": [Vector3(-0.1, 0.18, 0.2), Vector3(0.08, 0.18, 0.2)], "lean": -0.12, "sat": 1.15, "brillo": 1.22, "propia": 0.32},
	"ventrilocuo": {"glb": "res://modelos_ia/ventrilocuo.glb", "alto": 1.1,
		"cadera": Vector3(0, -0.22, 0), "cuello_p": Vector3(0, 0.17, 0.0), "cuello": [0.15, 0.2],
		# el muñeco de ventrílocuo tiene la mandíbula suelta: la boca abre de verdad
		"boca_p": Vector3(0, 0.27, 0.06), "boca": [0.08, 0.15, 0.2, 0.27, 0.08],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.17, 0.1, 0.0), Vector3(0.17, 0.1, 0.0)], "brazos": [0.17, -0.32, 0.12, -1.0],
		"piernas_p": [Vector3(-0.08, -0.22, 0.0), Vector3(0.08, -0.22, 0.0)], "piernas": -0.22,
		"ojos": [Vector3(-0.06, 0.38, 0.12), Vector3(0.05, 0.37, 0.12)], "lean": -0.12, "sat": 1.12, "brillo": 1.2, "propia": 0.32,
		# la peana negra que la IA puso bajo los pies
		"cortar": [AABB(Vector3(-1.0, -1.0, -1.0), Vector3(2.0, 0.52, 2.0))]},
	"mono_platillos": {"glb": "res://modelos_ia/mono_platillos.glb", "alto": 1.05,
		"cadera": Vector3(0, -0.22, 0), "cuello_p": Vector3(0, 0.03, 0.0), "cuello": [0.02, 0.08],
		"boca_p": Vector3(0, 0.07, 0.12), "boca": [0.14, 0.2, -0.02, 0.07, 0.12],
		"orejas_p": [], "orejas": [],
		# los brazos llevan los platillos: al moverlos chocan
		"brazos_p": [Vector3(-0.2, 0.06, 0.0), Vector3(0.2, 0.06, 0.0)], "brazos": [0.2, -0.3, 0.13, -1.0],
		"piernas_p": [Vector3(-0.1, -0.25, 0.0), Vector3(0.1, -0.25, 0.0)], "piernas": -0.25,
		"ojos": [Vector3(-0.12, 0.22, 0.2), Vector3(0.07, 0.22, 0.24)], "lean": -0.15, "sat": 1.15, "brillo": 1.25, "propia": 0.34,
		# la peana que la IA puso bajo los pies
		"cortar": [AABB(Vector3(-1.0, -1.0, -1.0), Vector3(2.0, 0.52, 2.0))]},
	"pato": {"glb": "res://modelos_ia/pato.glb", "alto": 1.0,
		"cadera": Vector3(0, -0.3, 0), "cuello_p": Vector3(0, 0.1, 0.0), "cuello": [0.08, 0.14],
		# la mitad de abajo del pico
		"boca_p": Vector3(0, 0.2, 0.12), "boca": [0.14, 0.2, 0.14, 0.2, 0.12],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.19, -0.02, 0.0), Vector3(0.19, -0.02, 0.0)], "brazos": [0.2, -0.34, 0.02, -1.0],
		"piernas_p": [Vector3(-0.1, -0.33, 0.0), Vector3(0.1, -0.33, 0.0)], "piernas": -0.33,
		"ojos": [Vector3(-0.08, 0.28, 0.22), Vector3(0.08, 0.28, 0.2)], "lean": -0.12, "sat": 1.1, "brillo": 1.2, "propia": 0.32},
	"cascanueces_engranajes": {"glb": "res://modelos_ia/cascanueces_engranajes.glb", "alto": 1.15,
		"cadera": Vector3(0, -0.3, 0), "cuello_p": Vector3(0, 0.12, 0.0), "cuello": [0.1, 0.15],
		"boca_p": Vector3(0, 0.12, 0.06), "boca": [0.06, 0.11, 0.06, 0.12, 0.08],
		"orejas_p": [], "orejas": [],
		"brazos_p": [Vector3(-0.19, 0.09, 0.0), Vector3(0.19, 0.09, 0.0)], "brazos": [0.17, -0.4, 0.13, -1.0],
		"piernas_p": [Vector3(-0.1, -0.35, 0.0), Vector3(0.1, -0.35, 0.0)], "piernas": -0.35,
		"ojos": [Vector3(-0.07, 0.22, 0.1), Vector3(0.07, 0.22, 0.13)], "lean": -0.12, "sat": 1.15, "brillo": 1.25, "propia": 0.34},
}
const IA_HIP_Y := 0.3

static func ia_has(key: String) -> bool:
	return IA_SPECS.has(key) and ResourceLoader.exists(String(IA_SPECS[key]["glb"]))

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _ia_pivots(sp: Dictionary) -> Array:
	var ears: Array = sp["orejas_p"]
	var piv: Array = [sp["cadera"], sp["cuello_p"], sp["boca_p"],
		ears[0] if not ears.is_empty() else sp["cuello_p"], ears[1] if not ears.is_empty() else sp["cuello_p"],
		sp["brazos_p"][0], sp["brazos_p"][1], sp["piernas_p"][0], sp["piernas_p"][1]]
	# Conservar los índices anteriores de ojos, mandíbula y ataques.
	for i in 2:
		var shoulder: Vector3 = piv[5 + i]
		var side := -1.0 if i == 0 else 1.0
		var end_y: float = float(sp["brazos"][1])
		piv.append(Vector3(shoulder.x + side * 0.055, lerpf(shoulder.y, end_y, 0.50), shoulder.z + 0.012))
	for i in 2:
		var leg: Vector3 = piv[7 + i]
		piv.append(Vector3(leg.x, lerpf(leg.y, -0.47, 0.50), leg.z + 0.012))
	# El oso tiene los brazos abiertos, no verticales. Medidas del GLB en reposo.
	if sp.has("oso"):
		piv[9] = Vector3(-0.282, 0.003, -0.018)
		piv[10] = Vector3(0.275, -0.015, 0.025)
	piv.append((sp.cadera as Vector3).lerp(sp.cuello_p, 0.40))
	for i in 4:
		piv.append((piv[5+i] as Vector3).lerp(piv[9+i], 1.56))
	piv.append(Vector3(0.102, 0.261, 0.19))
	return piv

static func _ia_skin(mesh: Mesh, sp: Dictionary, textile: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	var cn: Array = sp["cuello"]
	var bo: Array = sp["boca"]
	var ore: Array = sp["orejas"]
	var br: Array = sp["brazos"]
	var ly: float = sp["piernas"]
	var shoe_y: float = sp.get("zapato_y", -INF)
	var cuts: Array = sp.get("cortar", [])
	var piv := _ia_pivots(sp)
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		# Proyección de los descosidos en reposo. Sigue los huesos sin deslizarse.
		if textile:
			var cloth := PackedVector2Array()
			var front := PackedColorArray()
			front.resize(vs.size())
			cloth.resize(vs.size())
			for i in vs.size():
				var v := vs[i]
				cloth[i] = Vector2(v.x, v.y)
				front[i] = Color(smoothstep(-0.02, 0.035, v.z), 1.0, 1.0)
			arr[Mesh.ARRAY_COLOR] = front
			arr[Mesh.ARRAY_TEX_UV2] = cloth
		# Los GLB de origen sólo traen posición y UV. Calcular una vez por malla.
		if arr[Mesh.ARRAY_NORMAL] == null and arr[Mesh.ARRAY_INDEX] != null:
			var normals := PackedVector3Array()
			normals.resize(vs.size())
			var triangles: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for j in range(0, triangles.size(), 3):
				var v0 := vs[triangles[j]]
				var n := (vs[triangles[j+2]]-v0).cross(vs[triangles[j+1]]-v0)
				for k in 3:
					normals[triangles[j+k]] += n
			for j in normals.size():
				normals[j] = normals[j].normalized()
			arr[Mesh.ARRAY_NORMAL] = normals
		var bones := PackedInt32Array()
		var wts := PackedFloat32Array()
		bones.resize(vs.size() * 4)
		wts.resize(vs.size() * 4)
		for i in vs.size():
			var v: Vector3 = vs[i]
			var ax: float = absf(v.x)
			var e: float = 0.0
			if not ore.is_empty():
				e = _ss(ore[0], ore[1], v.y) * _ss(ore[2], ore[3], ax)
			if sp.has("oso") and v.x > 0.0:
				e = _ss(0.34, 0.42, v.y) * _ss(0.13, 0.21, ax)
			var j: float = _ss(bo[0], bo[1], v.z) * _ss(bo[2] - 0.02, bo[2] + 0.02, v.y) * (1.0 - _ss(bo[3] - 0.02, bo[3] + 0.02, v.y)) * (1.0 - _ss(bo[4] - 0.04, bo[4] + 0.04, ax))
			var h: float = _ss(cn[0], cn[1], v.y)
			var a: float = _ss(br[0], br[0] + 0.06, ax) * _ss(br[1] - 0.03, br[1] + 0.03, v.y) * (1.0 - _ss(br[2] - 0.03, br[2] + 0.03, v.y))
			if sp.has("oso"):
				# No estirar la punta inferior de la zarpa derecha hacia el abdomen.
				a = _ss(.196,.265,ax)*_ss(-.29,-.25,v.y)*(1.0-_ss(.045,.126,v.y))
				h *= 1.0-_ss(.218,.288,ax)*(1.0-_ss(.045,.115,v.y))
			if br[3] > -0.5:
				a *= _ss(br[3] - 0.04, br[3] + 0.04, v.z)
			var l: float = (1.0 - _ss(ly - 0.06, ly + 0.03, v.y)) * _ss(0.0, 0.05, ax)
			# La puntera interior de la muñeca llega al eje central. Sigue al pie,
			# incluso allí donde el pantalón normalmente se mezcla con la cadera.
			if v.y < shoe_y + 0.04:
				l = maxf(l, 1.0 - smoothstep(shoe_y, shoe_y + 0.04, v.y))
			var w: Array = []
			w.resize(IA_BONES.size())
			w.fill(0.0)
			var rem: float = 1.0
			w[3 if v.x < 0.0 else 4] = rem * e
			rem -= rem * e
			w[2] = rem * j
			rem -= rem * j
			w[1] = rem * h
			rem -= rem * h
			w[5 if v.x < 0.0 else 6] = rem * a
			rem -= rem * a
			w[7 if v.x < 0.0 else 8] = rem * l
			rem -= rem * l
			w[13] = rem * smoothstep(ly, float(cn[0]), v.y)
			w[0] = rem - float(w[13])
			if sp.has("oso"):
				var eye := Vector2((v.x-0.102)/0.055, (v.y-0.261)/0.06)
				w[18] = float(w[1]) * (1.0-smoothstep(0.55,1.20,eye.length())) * smoothstep(0.10,0.17,v.z)
				w[1] -= w[18]
			# Transiciones de piel en codo y rodilla sin tocar la cabeza o el torso.
			var side := int(v.x >= 0.0)
			for group in 2:
				var upper := 5 + group * 2 + side
				var lower := 9 + group * 2 + side
				var start: Vector3 = piv[upper]
				var axis: Vector3 = (piv[lower] as Vector3) - start
				var along := (v - start).dot(axis) / maxf(axis.length_squared(), 0.0001)
				var blend := smoothstep(0.68, 1.35, along)
				var tip := smoothstep(1.33, 1.84, along)
				w[14 + group * 2 + side] = float(w[upper]) * blend * tip
				w[lower] = float(w[upper]) * blend * (1.0-tip)
				w[upper] = float(w[upper]) * (1.0 - blend)
			# Cuatro influencias sin ordenar los 19 huesos por vértice.
			var idx := [0,0,0,0]
			var top := [-1.0,-1.0,-1.0,-1.0]
			for bone in IA_BONES.size():
				var weight: float = w[bone]
				if weight <= 0.0 or weight <= top[3]:
					continue
				var slot := 3
				while slot > 0 and weight > top[slot-1]:
					idx[slot] = idx[slot-1]
					top[slot] = top[slot-1]
					slot -= 1
				top[slot] = weight
				idx[slot] = bone
			var tot: float = 0.0
			for k in 4:
				tot += maxf(top[k],0.0)
			for k in 4:
				bones[i * 4 + k] = idx[k]
				wts[i * 4 + k] = maxf(top[k],0.0) / maxf(tot, 0.0001)
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = wts
		# triángulos sueltos que sobran (restos del fondo de la referencia)
		if not cuts.is_empty() and arr[Mesh.ARRAY_INDEX] != null:
			var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in range(0, ids.size(), 3):
				var cen: Vector3 = (vs[ids[t]] + vs[ids[t + 1]] + vs[ids[t + 2]]) / 3.0
				var drop := false
				for c in cuts:
					if (c as AABB).has_point(cen):
						drop = true
				if not drop:
					keep.append(ids[t])
					keep.append(ids[t + 1])
					keep.append(ids[t + 2])
			arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, mesh.surface_get_material(si))
	return out

static func ia_rig(key: String) -> Dictionary:
	var sp: Dictionary = IA_SPECS[key]
	var ck: String = "ia_" + key
	var height: float = sp["alto"]
	if not _toon_bear_cache.has(ck):
		var sc: Node = (load(String(sp["glb"])) as PackedScene).instantiate()
		var src: MeshInstance3D = null
		var stack: Array = [sc]
		while not stack.is_empty() and src == null:
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				src = n
			stack.append_array(n.get_children())
		var mesh: Mesh = src.mesh
		var ab: AABB = mesh.get_aabb()
		var k: float = height / max(ab.size.y, 0.001)
		var off := Vector3(-(ab.position.x + ab.size.x * 0.5), -ab.position.y, -(ab.position.z + ab.size.z * 0.5)) * k
		# material propio: más color y algo de luz propia (el glTF sin metalicidad cuenta como
		# metal y salía casi negro); textura limpia si la hay (tools/ia3d/limpiar_textura.py)
		var sm0: BaseMaterial3D = mesh.surface_get_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/ia_peluche.gdshader")
		var tpath: String = String(sp["glb"]).replace(".glb", "_textura.png")
		var tex: Texture2D = load(tpath) if ResourceLoader.exists(tpath) else sm0.albedo_texture
		mat.set_shader_parameter("albedo_tex", tex)
		mat.set_shader_parameter("saturacion", float(sp["sat"]))
		mat.set_shader_parameter("brillo", float(sp["brillo"]))
		mat.set_shader_parameter("propia", float(sp["propia"]))
		mesh = mesh.duplicate()
		for si in mesh.get_surface_count():
			mesh.surface_set_material(si, mat)
		mesh = _ia_skin(mesh, sp, true)
		_toon_bear_cache[ck] = {"mesh": mesh, "k": k, "off": off}
		_toon_bear_cache[ck]["soles"] = _sole_supports(mesh)
		sc.free()
	var m: Dictionary = _toon_bear_cache[ck]
	var root := Node3D.new()
	var hip := Node3D.new()
	hip.position = Vector3(0, IA_HIP_Y, 0)
	root.add_child(hip)
	var torso := Node3D.new()
	torso.scale = Vector3.ONE * float(m["k"])
	# un paso más atrás que su círculo de juego: pelea pegado al pelotón y así no lo tapa
	torso.position = Vector3(m["off"]) - Vector3(0, IA_HIP_Y, 0.12)
	hip.add_child(torso)
	var skel := Skeleton3D.new()
	torso.add_child(skel)
	var piv: Array = _ia_pivots(sp)
	for bi in IA_BONES.size():
		skel.add_bone(IA_BONES[bi])
	for bi in IA_BONES.size():
		var par: int = IA_PARENT[bi]
		skel.set_bone_parent(bi, par)
		var rel: Vector3 = piv[bi] - (piv[par] if par >= 0 else Vector3.ZERO)
		skel.set_bone_rest(bi, Transform3D(Basis(), rel))
	skel.reset_bone_poses()
	var head_at := BoneAttachment3D.new()
	head_at.bone_idx = 1
	skel.add_child(head_at)
	var body := MeshInstance3D.new()
	body.mesh = m["mesh"]
	skel.add_child(body)
	body.skeleton = NodePath("..")
	# nodos vacíos con los nombres de siempre: las poses de los jefes no fallan
	var neck := Node3D.new()
	neck.position = Vector3(0, height * 0.6, 0)
	hip.add_child(neck)
	var jaw := Node3D.new()
	neck.add_child(jaw)
	var arms: Array = []
	var legs: Array = []
	for s in [-1, 1]:
		var a := Node3D.new()
		hip.add_child(a)
		arms.append(a)
		var l := Node3D.new()
		hip.add_child(l)
		legs.append(l)
	return {"root": root, "hip": hip, "neck": neck, "jaw": jaw, "arms": arms, "legs": legs, "meshes": [body],
		"torso": torso, "toon": true, "ia": key, "soles": m.get("soles", []), "lean": float(sp.get("lean", 0.0)), "skel": skel, "head_at": head_at,
		"eyes": (sp["ojos"] as Array).map(func(e): return e - piv[1]), "ears": not (sp["orejas_p"] as Array).is_empty()}


## Agrupa la suela en celdas pequeñas. Sus esquinas inferiores envuelven incluso
## los vértices situados entre el talón y la puntera cuando el pie gira.
static func _sole_supports(mesh: Mesh) -> Array:
	var cells := [{}, {}]
	var bounds := mesh.get_aabb()
	var cell_size := bounds.size.y / 32.0
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			if v.y >= bounds.position.y + bounds.size.y * 0.19:
				continue
			var foot: Dictionary = cells[int(v.x >= 0)]
			var cell := Vector2i(floori(v.x / cell_size), floori(v.z / cell_size))
			var box: AABB = foot.get(cell, AABB(v, Vector3.ZERO))
			foot[cell] = box.expand(v)
	var soles := [PackedVector3Array(), PackedVector3Array()]
	for i in 2:
		for box: AABB in cells[i].values():
			for x: float in [box.position.x, box.end.x]:
				for z: float in [box.position.z, box.end.z]:
					soles[i].append(Vector3(x, box.position.y, z))
	# Conservar extremos de apoyo para 25 inclinaciones en vez de recorrer
	# cientos de esquinas por pie y fotograma. Siempre en espacio de reposo.
	for i in 2:
		var support := PackedVector3Array()
		for x in [-1.0,-.35,0.0,.35,1.0]:
			for z in [-1.0,-.35,0.0,.35,1.0]:
				var normal := Vector3(x,1.0,z)
				var best := INF
				var sample := Vector3.ZERO
				for point: Vector3 in soles[i]:
					var height := normal.dot(point)
					if height < best:
						best = height
						sample = point
				if best < INF and not support.has(sample):
					support.append(sample)
		soles[i] = support
	return soles


# ------------------------------------------------------------ especiales nuevos (5 dic)

## Avión del ejército de juguete (bombardero y el que suelta el tanque): bimotor verde oliva de
## ala alta, morro de cristal, panza con compuertas y un soldadito de piloto. Mira a -Z.
## Devuelve body, prop (una hélice) y prop_at (las dos posiciones de las hélices).
static func army_plane() -> Dictionary:
	if _toon_bear_cache.has("army_plane"):
		return _toon_bear_cache["army_plane"]
	var ol := Color("#6B8E3A")
	var ol_d := Color("#4E6B27")
	var yel := TOY_YELLOW
	var white := Color("#F7F3E8")
	var glass := Color("#9FE3FF")
	var dark := Color("#2F3328")
	var p: Array = []
	# fuselaje rechoncho, morro de cristal y panza más oscura
	p.append(ellip(Vector3(0, 0, 0.1), Vector3(0.42, 0.42, 1.75), ol, Vector3.ZERO, T_HARD, 26))
	p.append(ellip(Vector3(0, -0.12, 0.1), Vector3(0.38, 0.32, 1.6), ol_d, Vector3.ZERO, T_HARD, 22))
	p.append(ellip(Vector3(0, 0.04, -1.45), Vector3(0.3, 0.28, 0.32), glass, Vector3.ZERO, T_HARD, 18))
	p.append(ellip(Vector3(0, 0.3, -0.85), Vector3(0.24, 0.16, 0.34), glass, Vector3.ZERO, T_HARD, 16))
	for k in 3:
		p.append(ellip(Vector3(0, 0.04 + k * 0.1 - 0.1, -1.53), Vector3(0.31, 0.012, 0.25), Color("#3C424C"), Vector3.ZERO, T_HARD, 14))
	# franja amarilla y compuertas de las bombas
	p.append(ellip(Vector3(0, 0, 0.55), Vector3(0.43, 0.43, 0.07), yel, Vector3.ZERO, T_HARD, 20))
	p.append(part(box(Vector3(0.36, 0.05, 1.0)), Vector3(0, -0.4, -0.05), dark, Vector3.ONE, Vector3.ZERO, T_HARD))
	# ala alta con puntas amarillas
	p.append(part(box(Vector3(5.4, 0.12, 0.85)), Vector3(0, 0.36, -0.2), ol, Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-1.0, 1.0]:
		p.append(part(box(Vector3(0.36, 0.13, 0.86)), Vector3(sx * 2.62, 0.36, -0.2), yel, Vector3.ONE, Vector3.ZERO, T_HARD))
		# círculo de nuestro bando: amarillo con un aro blanco (no es ninguna insignia real)
		p.append(part(cylinder(0.26, 0.02, 20), Vector3(sx * 1.95, 0.43, -0.2), white, Vector3.ONE, Vector3.ZERO, T_HARD))
		p.append(part(cylinder(0.19, 0.025, 20), Vector3(sx * 1.95, 0.435, -0.2), yel, Vector3.ONE, Vector3.ZERO, T_HARD))
		# motores bajo el ala con su capó amarillo
		p.append(ellip(Vector3(sx * 1.2, 0.22, -0.45), Vector3(0.24, 0.24, 0.6), ol_d, Vector3.ZERO, T_HARD, 18))
		p.append(part(cylinder(0.22, 0.14, 18), Vector3(sx * 1.2, 0.22, -0.98), yel, Vector3.ONE, Vector3(90, 0, 0), T_HARD))
		p.append(ellip(Vector3(sx * 1.2, 0.22, -1.08), Vector3(0.09, 0.09, 0.09), Color("#E53935"), Vector3.ZERO, T_HARD, 12))
		# ruedas
		p.append(limb(Vector3(sx * 1.2, 0.0, -0.4), Vector3(sx * 1.2, -0.45, -0.4), 0.035, dark, T_HARD))
		p.append(part(cylinder(0.16, 0.1, 16), Vector3(sx * 1.2, -0.5, -0.4), Color("#262626"), Vector3.ONE, Vector3(0, 0, 90), T_MATTE))
		p.append(part(cylinder(0.07, 0.105, 12), Vector3(sx * 1.2, -0.5, -0.4), white, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
	# cola: estabilizador y dos derivas con punta amarilla
	p.append(part(box(Vector3(2.0, 0.08, 0.45)), Vector3(0, 0.12, 1.65), ol, Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-1.0, 1.0]:
		p.append(part(box(Vector3(0.07, 0.62, 0.45)), Vector3(sx * 0.95, 0.4, 1.68), ol_d, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		p.append(part(box(Vector3(0.075, 0.14, 0.46)), Vector3(sx * 0.95, 0.68, 1.71), yel, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	# piloto: soldadito con casco y gafas en la cabina
	p.append(ellip(Vector3(0, 0.38, -0.92), Vector3(0.1, 0.1, 0.1), Color("#4DAA36"), Vector3.ZERO, T_CLOTH, 14))
	p.append(ellip(Vector3(0, 0.45, -0.92), Vector3(0.115, 0.07, 0.12), Color("#2E7A22"), Vector3.ZERO, T_HARD, 14))
	p.append(ellip(Vector3(0, 0.4, -1.01), Vector3(0.08, 0.03, 0.02), BRASS, Vector3.ZERO, T_HARD, 10))
	var body := merge([[p, T_HARD, toon_mat(0.03)]])
	var q: Array = []
	for k in 3:
		q.append(part(box(Vector3(0.09, 0.62, 0.03)), Vector3.ZERO, Color("#8A5A2B"), Vector3.ONE, Vector3(0, 0, k * 120.0), T_HARD))
	q.append(ellip(Vector3(0, 0, -0.03), Vector3(0.06, 0.06, 0.06), Color("#E53935"), Vector3.ZERO, T_HARD, 10))
	var prop := merge([[q, T_HARD, toon_mat(0.02)]])
	var out := {"body": body, "prop": prop, "prop_at": [Vector3(-1.2, 0.22, -1.13), Vector3(1.2, 0.22, -1.13)]}
	_toon_bear_cache["army_plane"] = out
	return out


## Bomba de juguete: gota verde oliva con banda roja y aletas amarillas. El morro mira a -Y.
static func toy_bomb() -> ArrayMesh:
	if _toon_bear_cache.has("toy_bomb"):
		return _toon_bear_cache["toy_bomb"]
	var p: Array = []
	p.append(ellip(Vector3(0, 0, 0), Vector3(0.28, 0.5, 0.28), Color("#5E7B2E"), Vector3.ZERO, T_HARD, 18))
	p.append(ellip(Vector3(0, -0.12, 0), Vector3(0.285, 0.06, 0.285), Color("#E53935"), Vector3.ZERO, T_HARD, 16))
	p.append(limb(Vector3(0, 0.3, 0), Vector3(0, 0.62, 0), 0.08, Color("#46601F"), T_HARD))
	for k in 4:
		var a: float = k * 90.0
		var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		p.append(part(box(Vector3(0.03, 0.3, 0.22)), d * 0.15 + Vector3(0, 0.58, 0), TOY_YELLOW, Vector3.ONE, Vector3(0, -a, 0), T_HARD))
	var m := merge([[p, T_HARD, toon_mat(0.03)]])
	_toon_bear_cache["toy_bomb"] = m
	return m


## Bola de bolos gigante: morada brillante con vetas jaspeadas y los tres agujeros. Radio 1.
static func bowling_ball() -> ArrayMesh:
	if _toon_bear_cache.has("bowling_ball"):
		return _toon_bear_cache["bowling_ball"]
	# esfera propia con el color por vértice: vetas jaspeadas moradas y azules (con piezas
	# superpuestas salían rayas finas y parecía un ovillo de lana)
	var base := Color("#4426A8")
	var lilac := Color("#9A6BF2")
	var blue := Color("#2F7BFF")
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var rings: int = 28
	var segs: int = 48
	for i in rings + 1:
		var phi: float = PI * float(i) / rings
		for j in segs + 1:
			var th: float = TAU * float(j) / segs
			var v := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			verts.append(v)
			norms.append(v)
			var m1: float = sin(3.2 * v.x + 2.6 * sin(2.4 * v.y + 1.7 * v.z) + 1.4 * sin(3.1 * v.z))
			var m2: float = sin(2.7 * v.z - 2.2 * sin(2.9 * v.x - 1.1 * v.y) + 1.9 * v.y)
			var c: Color = base.lerp(lilac, smoothstep(0.55, 0.95, m1) * 0.85)
			c = c.lerp(blue, smoothstep(0.7, 1.0, m2) * 0.7)
			c.a = T_HARD / 10.0
			cols.append(c)
	for i in rings:
		for j in segs:
			var a: int = i * (segs + 1) + j
			var b: int = a + segs + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, toon_mat(0.035))
	# agujeros para los dedos (dos juntos y el del pulgar): discos oscuros pegados a la superficie
	var p: Array = []
	var holes: Array = [Vector3(-0.22, 0.9, -0.3), Vector3(0.22, 0.9, -0.3), Vector3(0.0, 0.78, 0.55)]
	for h in holes:
		var d: Vector3 = (h as Vector3).normalized()
		var e: Vector3 = Basis.looking_at(d).get_euler()
		p.append(ellip(d * 0.985, Vector3(0.14, 0.14, 0.03), Color("#140A26"), Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z)), T_MATTE, 16))
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays_for(p, T_MATTE))
	am.surface_set_material(1, toon_mat(0.0))
	_toon_bear_cache["bowling_ball"] = am
	return am


## Batería de fuegos artificiales: caja de cartón roja con estrellas amarillas y 9 tubos de
## colores arriba (de donde salen los cohetes). Base en y = 0, 1 m de lado.
static func firework_battery() -> ArrayMesh:
	if _toon_bear_cache.has("fw_battery"):
		return _toon_bear_cache["fw_battery"]
	var p: Array = []
	p.append(part(box(Vector3(1.0, 0.7, 1.0)), Vector3(0, 0.35, 0), Color("#E53935"), Vector3.ONE, Vector3.ZERO, T_MATTE))
	p.append(part(box(Vector3(1.02, 0.1, 1.02)), Vector3(0, 0.55, 0), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_MATTE))
	p.append(part(box(Vector3(1.02, 0.06, 1.02)), Vector3(0, 0.12, 0), Color("#1E88E5"), Vector3.ONE, Vector3.ZERO, T_MATTE))
	# estrellas en los costados (pentágono de cinco puntas hecho con conos)
	for side in 4:
		var a: float = side * PI * 0.5
		var n := Vector3(sin(a), 0, cos(a))
		var c: Vector3 = n * 0.51 + Vector3(0, 0.33, 0)
		for k in 5:
			var ang: float = k * TAU / 5.0
			var off := Vector3(cos(a), 0, -sin(a)) * sin(ang) * 0.1 + Vector3(0, cos(ang) * 0.1, 0)
			p.append(ellip(c + off, Vector3(0.05, 0.05, 0.05) + n.abs() * -0.035, TOY_YELLOW, Vector3.ZERO, T_HARD, 8))
		p.append(ellip(c, Vector3(0.07, 0.07, 0.07) + n.abs() * -0.055, TOY_YELLOW, Vector3.ZERO, T_HARD, 10))
	var tubes: Array = [Color("#FF5FA2"), Color("#2EE6C8"), Color("#FFE23B"), Color("#2FA8FF"), Color("#B6FF3B"), Color("#FF9A1F")]
	for i in 3:
		for j in 3:
			var c2: Color = tubes[(i * 3 + j) % tubes.size()]
			var tp := Vector3((i - 1) * 0.3, 0.75, (j - 1) * 0.3)
			p.append(part(cylinder(0.12, 0.42, 14), tp, c2, Vector3.ONE, Vector3.ZERO, T_HARD))
			p.append(part(cylinder(0.08, 0.02, 12), tp + Vector3(0, 0.21, 0), Color("#2A2018"), Vector3.ONE, Vector3.ZERO, T_MATTE))
	var m := merge([[p, T_HARD, toon_mat(0.03)]])
	_toon_bear_cache["fw_battery"] = m
	return m


## Cohete de feria: tubo de color con cono y varilla de madera. Mira a +Y.
static func firework_rocket(c: Color) -> ArrayMesh:
	var key: String = "fw_rocket_" + c.to_html()
	if _toon_bear_cache.has(key):
		return _toon_bear_cache[key]
	var p: Array = []
	p.append(limb(Vector3(0, -0.2, 0), Vector3(0, 0.25, 0), 0.07, c, T_HARD))
	p.append(cone(Vector3(0, 0.36, 0), 0.075, 0.22, Color("#F7F3E8"), Vector3.ZERO, T_HARD))
	p.append(ellip(Vector3(0, 0.05, 0), Vector3(0.075, 0.03, 0.075), TOY_YELLOW, Vector3.ZERO, T_HARD, 10))
	p.append(limb(Vector3(0.06, -0.15, 0), Vector3(0.06, -0.75, 0), 0.012, Color("#B9884E"), T_MATTE))
	var m := merge([[p, T_HARD, toon_mat(0.02)]])
	_toon_bear_cache[key] = m
	return m


## Paracaídas de juguete: cúpula de gajos blancos y verdes con sus cuerdas hasta un punto 1,6 m
## por debajo (donde se cuelga la carga). La cúpula está en y = 0, radio 1.
static func parachute() -> ArrayMesh:
	if _toon_bear_cache.has("parachute"):
		return _toon_bear_cache["parachute"]
	var p: Array = []
	var cols: Array = [Color("#F7F3E8"), Color("#7A9A3C")]
	for k in 8:
		var a: float = k * 45.0
		p.append(ellip(Vector3(0, 0, 0), Vector3(1.0, 0.5, 0.42), cols[k % 2], Vector3(0, a, 0), T_CLOTH, 20))
	p.append(ellip(Vector3(0, 0.46, 0), Vector3(0.18, 0.08, 0.18), TOY_YELLOW, Vector3.ZERO, T_HARD, 12))
	for k in 8:
		var a2: float = k * TAU / 8.0
		p.append(limb(Vector3(cos(a2) * 0.92, -0.1, sin(a2) * 0.92), Vector3(0, -1.6, 0), 0.012, Color("#E8E4D8"), T_MATTE))
	var m := merge([[p, T_CLOTH, toon_mat(0.025)]])
	_toon_bear_cache["parachute"] = m
	return m


# ------------------------------------------------------------ acompañantes del pelotón (5 dic)
# Jeep, helicóptero, perro de cuerda, dron, ambulancia del médico y torreta del ingeniero. Todos de
# juguete, verde oliva con detalles amarillos y el círculo amarillo y blanco de nuestro bando (no es
# ninguna insignia real). El frente mira hacia -z.

const ARMY_OL := Color("#6B8E3A")
const ARMY_OL_D := Color("#4E6B27")
const ARMY_DARK := Color("#2F3328")
const ARMY_GLASS := Color("#9FE3FF")
const ARMY_WHITE := Color("#F7F3E8")


## Rueda de juguete (eje en x): neumático negro, llanta amarilla y tapacubos
static func _toy_wheel(p: Array, c: Vector3, r: float, w: float) -> void:
	p.append(part(cylinder(r, w, 18), c, Color("#262626"), Vector3.ONE, Vector3(0, 0, 90), T_MATTE))
	p.append(part(cylinder(r * 0.58, w + 0.02, 14), c, TOY_YELLOW, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
	p.append(part(cylinder(r * 0.22, w + 0.04, 10), c, Color("#8E949C"), Vector3.ONE, Vector3(0, 0, 90), T_HARD))
	# tacos del neumático (se ven girar)
	for k in 8:
		var a: float = k * TAU / 8.0
		p.append(part(box(Vector3(w + 0.01, r * 0.2, r * 0.2)), c + Vector3(0, sin(a), cos(a)) * r * 0.97, Color("#1A1A1A"), Vector3.ONE, Vector3(rad_to_deg(a), 0, 0), T_MATTE))


## Círculo de nuestro bando: amarillo con aro blanco, mirando hacia n (normal)
static func _our_mark(p: Array, c: Vector3, rot: Vector3, r: float) -> void:
	p.append(part(cylinder(r, 0.02, 20), c, ARMY_WHITE, Vector3.ONE, rot, T_HARD))
	p.append(part(cylinder(r * 0.72, 0.03, 20), c, TOY_YELLOW, Vector3.ONE, rot, T_HARD))


## Soldadito sentado o de pie, hecho de piezas (cuerpo, brazos hasta las manos, cabeza y casco)
static func _mini_trooper(p: Array, base: Vector3, hands: Vector3, sc: float = 1.0) -> void:
	var g := Color("#4DAA36")
	var gd := Color("#2E7A22")
	p.append(ellip(base + Vector3(0, 0.22, 0) * sc, Vector3(0.17, 0.22, 0.13) * sc, g, Vector3(-6, 0, 0), T_CLOTH, 16))
	p.append(ellip(base + Vector3(0, 0.55, 0) * sc, Vector3(0.12, 0.12, 0.12) * sc, Color("#6CC24C"), Vector3.ZERO, T_CLOTH, 14))
	p.append(ellip(base + Vector3(0, 0.62, 0.0) * sc, Vector3(0.155, 0.1, 0.16) * sc, g, Vector3.ZERO, T_HARD, 16))
	p.append(ellip(base + Vector3(0, 0.585, 0.0) * sc, Vector3(0.18, 0.025, 0.185) * sc, gd, Vector3.ZERO, T_HARD, 16))
	for sx in [-1.0, 1.0]:
		var sh: Vector3 = base + Vector3(sx * 0.16, 0.34, 0) * sc
		var hd: Vector3 = hands + Vector3(sx * 0.09, 0, 0) * sc
		var el: Vector3 = (sh + hd) * 0.5 + Vector3(sx * 0.08, -0.06, 0.04) * sc
		p.append(limb(sh, el, 0.05 * sc, g, T_CLOTH))
		p.append(limb(el, hd, 0.045 * sc, g, T_CLOTH))


## Jeep con ametralladora: "body" (chasis), "wheel" con "wheel_at" (4), "gun" (afuste con el
## artillero, gira en y) en "gun_at" y su boca en "muzzle" (coordenadas del afuste)
static func toy_jeep() -> Dictionary:
	if _toon_bear_cache.has("toy_jeep"):
		return _toon_bear_cache["toy_jeep"]
	var ol := ARMY_OL
	var od := ARMY_OL_D
	var p: Array = []
	# chasis, capó y morro con la rejilla y los faros
	p.append(part(box(Vector3(1.42, 0.36, 2.5)), Vector3(0, 0.58, 0.0), ol, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(1.32, 0.22, 0.95)), Vector3(0, 0.84, -0.74), ol, Vector3.ONE, Vector3(-3, 0, 0), T_HARD))
	p.append(part(box(Vector3(1.1, 0.34, 0.06)), Vector3(0, 0.66, -1.26), ARMY_DARK, Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 6:
		p.append(part(box(Vector3(0.06, 0.26, 0.02)), Vector3(-0.3 + k * 0.12, 0.67, -1.3), od, Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-1.0, 1.0]:
		p.append(ellip(Vector3(sx * 0.47, 0.75, -1.28), Vector3(0.13, 0.13, 0.05), TOY_YELLOW, Vector3.ZERO, T_HARD, 14))
		p.append(ellip(Vector3(sx * 0.47, 0.75, -1.31), Vector3(0.09, 0.09, 0.03), Color(2.6, 2.4, 1.5), Vector3.ZERO, T_GLOW, 12))
		# guardabarros redondos sobre las ruedas
		for z in [-0.82, 0.82]:
			p.append(ellip(Vector3(sx * 0.7, 0.74, z), Vector3(0.2, 0.14, 0.46), od, Vector3.ZERO, T_HARD, 16))
	# parachoques amarillo con cabrestante
	p.append(part(box(Vector3(1.5, 0.14, 0.14)), Vector3(0, 0.44, -1.33), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(cylinder(0.1, 0.4, 12), Vector3(0, 0.44, -1.42), ARMY_DARK, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
	# parabrisas abatible: marco y cristal
	p.append(part(box(Vector3(1.3, 0.48, 0.05)), Vector3(0, 1.15, -0.28), ARMY_GLASS, Vector3.ONE, Vector3(-12, 0, 0), T_HARD))
	p.append(limb(Vector3(-0.66, 0.9, -0.25), Vector3(-0.66, 1.4, -0.33), 0.04, od, T_HARD))
	p.append(limb(Vector3(0.66, 0.9, -0.25), Vector3(0.66, 1.4, -0.33), 0.04, od, T_HARD))
	p.append(limb(Vector3(-0.66, 1.4, -0.33), Vector3(0.66, 1.4, -0.33), 0.04, od, T_HARD))
	# asientos y conductor
	for sx in [-0.33, 0.33]:
		p.append(part(box(Vector3(0.44, 0.12, 0.4)), Vector3(sx, 0.82, 0.12), Color("#3B3226"), Vector3.ONE, Vector3.ZERO, T_MATTE))
		p.append(part(box(Vector3(0.44, 0.4, 0.1)), Vector3(sx, 1.0, 0.32), Color("#3B3226"), Vector3.ONE, Vector3(-8, 0, 0), T_MATTE))
	_mini_trooper(p, Vector3(-0.33, 0.82, 0.1), Vector3(-0.33, 1.08, -0.3), 0.95)
	p.append(part(cylinder(0.2, 0.05, 16), Vector3(-0.33, 1.05, -0.3), ARMY_DARK, Vector3.ONE, Vector3(60, 0, 0), T_HARD))
	# caja de atrás con bidones y la rueda de repuesto
	p.append(part(box(Vector3(1.44, 0.3, 0.06)), Vector3(0, 0.88, 1.24), od, Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-1.0, 1.0]:
		p.append(part(box(Vector3(0.06, 0.3, 1.0)), Vector3(sx * 0.7, 0.88, 0.75), od, Vector3.ONE, Vector3.ZERO, T_HARD))
		_our_mark(p, Vector3(sx * 0.72, 0.6, 0.15), Vector3(0, 0, 90), 0.22)
	_toy_wheel(p, Vector3(0, 0.95, 1.36), 0.33, 0.2)
	p.append(part(box(Vector3(0.24, 0.32, 0.18)), Vector3(0.45, 0.92, 1.0), Color("#3E5A20"), Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.24, 0.05, 0.19)), Vector3(0.45, 1.06, 1.0), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	# antena con banderín amarillo
	p.append(limb(Vector3(-0.62, 0.9, 1.15), Vector3(-0.66, 2.1, 1.2), 0.015, ARMY_DARK, T_HARD))
	p.append(part(box(Vector3(0.02, 0.18, 0.3)), Vector3(-0.66, 2.0, 1.36), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_CLOTH))
	var body := merge([[p, T_HARD, toon_mat(0.03)]])
	var w: Array = []
	_toy_wheel(w, Vector3.ZERO, 0.4, 0.3)
	var wheel := merge([[w, T_HARD, toon_mat(0.02)]])
	# ametralladora en su afuste (gira en y): poste, cuerpo, cañón con aros, escudo y artillero de pie
	var g: Array = []
	g.append(limb(Vector3(0, -0.55, 0), Vector3(0, 0.05, 0), 0.06, ARMY_DARK, T_HARD))
	g.append(part(box(Vector3(0.2, 0.22, 0.62)), Vector3(0, 0.14, -0.15), GUNMETAL, Vector3.ONE, Vector3.ZERO, T_HARD))
	g.append(limb(Vector3(0, 0.16, -0.45), Vector3(0, 0.16, -1.2), 0.045, GUNMETAL, T_HARD))
	for z in [-0.6, -0.85, -1.1]:
		g.append(ellip(Vector3(0, 0.16, z), Vector3(0.07, 0.07, 0.02), TOY_YELLOW if z > -1.0 else GUNMETAL, Vector3.ZERO, T_HARD, 12))
	g.append(part(box(Vector3(0.16, 0.18, 0.2)), Vector3(-0.2, 0.08, -0.12), Color("#5E6B2E"), Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 5:
		g.append(ellip(Vector3(-0.12 + k * 0.025, 0.2 + k * 0.01, -0.12), Vector3(0.02, 0.035, 0.018), BRASS, Vector3(0, 0, -30), T_HARD, 8))
	g.append(part(box(Vector3(0.95, 0.5, 0.05)), Vector3(0, 0.22, -0.42), ol, Vector3.ONE, Vector3(-6, 0, 0), T_HARD))
	g.append(part(box(Vector3(0.97, 0.08, 0.06)), Vector3(0, 0.46, -0.45), TOY_YELLOW, Vector3.ONE, Vector3(-6, 0, 0), T_HARD))
	g.append(part(box(Vector3(0.1, 0.12, 0.06)), Vector3(0, 0.17, -0.45), ARMY_DARK, Vector3.ONE, Vector3.ZERO, T_HARD))
	_mini_trooper(g, Vector3(0, -0.45, 0.42), Vector3(0, 0.12, 0.08), 1.05)
	var gun := merge([[g, T_HARD, toon_mat(0.025)]])
	var out := {"body": body, "wheel": wheel, "wheel_at": [Vector3(-0.72, 0.4, -0.82), Vector3(0.72, 0.4, -0.82), Vector3(-0.72, 0.4, 0.82), Vector3(0.72, 0.4, 0.82)],
		"gun": gun, "gun_at": Vector3(0.18, 1.32, 0.62), "muzzle": Vector3(0, 0.16, -1.25)}
	_toon_bear_cache["toy_jeep"] = out
	return out


## Helicóptero escolta: "body", "rotor" en "rotor_at" (gira en y), "tail" en "tail_at" (gira en x)
## y las bocas de los lanzacohetes en "pods"
static func toy_heli() -> Dictionary:
	if _toon_bear_cache.has("toy_heli"):
		return _toon_bear_cache["toy_heli"]
	var ol := ARMY_OL
	var od := ARMY_OL_D
	var p: Array = []
	# cabina gorda con cristalera delante y panza oscura
	p.append(ellip(Vector3(0, 0, 0), Vector3(0.95, 0.9, 1.5), ol, Vector3.ZERO, T_HARD, 26))
	p.append(ellip(Vector3(0, -0.28, 0.05), Vector3(0.85, 0.62, 1.38), od, Vector3.ZERO, T_HARD, 22))
	p.append(ellip(Vector3(0, 0.18, -0.95), Vector3(0.78, 0.62, 0.72), ARMY_GLASS, Vector3.ZERO, T_HARD, 22))
	p.append(ellip(Vector3(0, 0.0, -1.2), Vector3(0.6, 0.06, 0.5), Color("#3C424C"), Vector3(20, 0, 0), T_HARD, 14))
	# piloto dentro
	p.append(ellip(Vector3(0, 0.2, -0.85), Vector3(0.2, 0.2, 0.2), Color("#6CC24C"), Vector3.ZERO, T_CLOTH, 14))
	p.append(ellip(Vector3(0, 0.33, -0.85), Vector3(0.24, 0.14, 0.24), Color("#4DAA36"), Vector3.ZERO, T_HARD, 14))
	p.append(ellip(Vector3(0, 0.24, -1.03), Vector3(0.15, 0.05, 0.03), BRASS, Vector3.ZERO, T_HARD, 10))
	# franja amarilla y círculo de nuestro bando a los lados
	p.append(ellip(Vector3(0, 0, 0.55), Vector3(0.96, 0.91, 0.12), TOY_YELLOW, Vector3.ZERO, T_HARD, 22))
	for sx in [-1.0, 1.0]:
		_our_mark(p, Vector3(sx * 0.9, 0.12, 0.05), Vector3(0, 0, 90), 0.3)
	# cola larga con deriva, estabilizador y puntas amarillas
	p.append(limb(Vector3(0, 0.2, 1.1), Vector3(0, 0.45, 3.9), 0.2, ol, T_HARD))
	p.append(limb(Vector3(0, 0.29, 2.2), Vector3(0, 0.31, 2.4), 0.215, TOY_YELLOW, T_HARD))
	p.append(part(box(Vector3(0.1, 1.0, 0.55)), Vector3(0, 0.85, 3.85), od, Vector3.ONE, Vector3(-12, 0, 0), T_HARD))
	p.append(part(box(Vector3(0.105, 0.22, 0.56)), Vector3(0, 1.28, 3.95), TOY_YELLOW, Vector3.ONE, Vector3(-12, 0, 0), T_HARD))
	p.append(part(box(Vector3(1.4, 0.07, 0.38)), Vector3(0, 0.4, 3.4), od, Vector3.ONE, Vector3.ZERO, T_HARD))
	# alas cortas con dos lanzacohetes de puntas rojas
	p.append(part(box(Vector3(2.7, 0.1, 0.5)), Vector3(0, -0.2, 0.1), od, Vector3.ONE, Vector3.ZERO, T_HARD))
	var pods: Array = []
	for sx in [-1.0, 1.0]:
		p.append(limb(Vector3(sx * 1.2, -0.38, 0.5), Vector3(sx * 1.2, -0.38, -0.45), 0.2, Color("#3E5A20"), T_HARD))
		p.append(ellip(Vector3(sx * 1.2, -0.38, -0.45), Vector3(0.21, 0.21, 0.04), TOY_YELLOW, Vector3.ZERO, T_HARD, 14))
		for k in 4:
			var a: float = k * TAU / 4.0 + 0.78
			p.append(ellip(Vector3(sx * 1.2 + cos(a) * 0.1, -0.38 + sin(a) * 0.1, -0.47), Vector3(0.05, 0.05, 0.05), Color("#E8344E"), Vector3.ZERO, T_HARD, 10))
		pods.append(Vector3(sx * 1.2, -0.38, -0.6))
	# patines de aterrizaje
	for sx in [-1.0, 1.0]:
		p.append(limb(Vector3(sx * 0.7, -1.05, -0.9), Vector3(sx * 0.7, -1.05, 0.9), 0.05, ARMY_DARK, T_HARD))
		p.append(limb(Vector3(sx * 0.7, -1.05, -0.9), Vector3(sx * 0.68, -0.95, -1.15), 0.05, ARMY_DARK, T_HARD))
		for z in [-0.5, 0.5]:
			p.append(limb(Vector3(sx * 0.7, -1.05, z), Vector3(sx * 0.45, -0.6, z), 0.04, ARMY_DARK, T_HARD))
	# mástil del rotor
	p.append(limb(Vector3(0, 0.8, 0.0), Vector3(0, 1.15, 0.0), 0.12, ARMY_DARK, T_HARD))
	p.append(ellip(Vector3(0, 0.82, 0.1), Vector3(0.45, 0.2, 0.6), od, Vector3.ZERO, T_HARD, 16))
	var body := merge([[p, T_HARD, toon_mat(0.035)]])
	var r: Array = []
	for k in 2:
		r.append(part(box(Vector3(6.2, 0.05, 0.34)), Vector3.ZERO, ARMY_DARK, Vector3.ONE, Vector3(0, k * 90.0, 0), T_HARD))
		for sx in [-1.0, 1.0]:
			var tip := Vector3(sx * 2.95, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(k * 90.0))
			r.append(part(box(Vector3(0.3, 0.06, 0.35)), tip, TOY_YELLOW, Vector3.ONE, Vector3(0, k * 90.0, 0), T_HARD))
	r.append(ellip(Vector3(0, 0.04, 0), Vector3(0.22, 0.12, 0.22), TOY_YELLOW, Vector3.ZERO, T_HARD, 12))
	var rotor := merge([[r, T_HARD, toon_mat(0.02)]])
	var tr: Array = [part(box(Vector3(0.04, 1.0, 0.14)), Vector3.ZERO, ARMY_DARK, Vector3.ONE, Vector3.ZERO, T_HARD),
		part(box(Vector3(0.04, 0.14, 1.0)), Vector3.ZERO, ARMY_DARK, Vector3.ONE, Vector3.ZERO, T_HARD),
		ellip(Vector3.ZERO, Vector3(0.06, 0.09, 0.09), TOY_YELLOW, Vector3.ZERO, T_HARD, 10)]
	var tail := merge([[tr, T_HARD, toon_mat(0.015)]])
	var out := {"body": body, "rotor": rotor, "rotor_at": Vector3(0, 1.2, 0), "tail": tail, "tail_at": Vector3(0.16, 0.95, 3.95), "pods": pods}
	_toon_bear_cache["toy_heli"] = out
	return out


## Perro soldado de cuerda: "body" (tronco, cabeza con casco, orejas, manta y cola), "leg" con
## "leg_at" (4, giran en x) y la llave de cuerda "key" en "key_at" (gira en z)
static func wind_dog() -> Dictionary:
	if _toon_bear_cache.has("wind_dog"):
		return _toon_bear_cache["wind_dog"]
	var fur := Color("#C9965A")
	var fur_l := Color("#E8C48F")
	var fur_d := Color("#7A4E2A")
	var p: Array = []
	p.append(ellip(Vector3(0, 0.78, 0.05), Vector3(0.42, 0.4, 0.78), fur, Vector3.ZERO, T_CLOTH, 22))
	p.append(ellip(Vector3(0, 0.66, -0.25), Vector3(0.34, 0.3, 0.42), fur_l, Vector3.ZERO, T_CLOTH, 18))
	# manta militar con ribete amarillo y nuestro círculo
	p.append(ellip(Vector3(0, 0.98, 0.1), Vector3(0.45, 0.25, 0.62), ARMY_OL, Vector3.ZERO, T_CLOTH, 20))
	p.append(ellip(Vector3(0, 0.9, 0.1), Vector3(0.47, 0.06, 0.64), TOY_YELLOW, Vector3.ZERO, T_CLOTH, 20))
	for sx in [-1.0, 1.0]:
		_our_mark(p, Vector3(sx * 0.4, 1.0, 0.12), Vector3(0, 0, sx * 70.0), 0.15)
	# cabeza, hocico, nariz, ojos con brillo, cejas de valiente y lengua
	var hc := Vector3(0, 1.2, -0.82)
	p.append(ellip(hc, Vector3(0.36, 0.34, 0.36), fur, Vector3.ZERO, T_CLOTH, 20))
	p.append(ellip(hc + Vector3(0, -0.1, -0.3), Vector3(0.22, 0.17, 0.25), fur_l, Vector3.ZERO, T_CLOTH, 16))
	p.append(ellip(hc + Vector3(0, -0.03, -0.53), Vector3(0.085, 0.07, 0.06), Color("#1A1418"), Vector3.ZERO, T_HARD, 12))
	p.append(ellip(hc + Vector3(0, -0.24, -0.42), Vector3(0.08, 0.04, 0.09), Color("#E8546B"), Vector3(20, 0, 0), T_HARD, 10))
	for sx in [-1.0, 1.0]:
		p.append(ellip(hc + Vector3(sx * 0.15, 0.08, -0.29), Vector3(0.07, 0.08, 0.04), Color("#1A1418"), Vector3.ZERO, T_HARD, 12))
		p.append(ellip(hc + Vector3(sx * 0.13, 0.11, -0.32), Vector3(0.022, 0.022, 0.01), Color.WHITE, Vector3.ZERO, T_HARD, 8))
		p.append(part(box(Vector3(0.14, 0.03, 0.03)), hc + Vector3(sx * 0.15, 0.2, -0.3), fur_d, Vector3.ONE, Vector3(0, 0, sx * 18.0), T_CLOTH))
		# orejas caídas
		p.append(ellip(hc + Vector3(sx * 0.33, -0.02, 0.05), Vector3(0.11, 0.27, 0.15), fur_d, Vector3(0, 0, sx * 28.0), T_CLOTH, 14))
	# casco de soldado
	p.append(ellip(hc + Vector3(0, 0.22, 0.02), Vector3(0.31, 0.17, 0.32), Color("#4DAA36"), Vector3.ZERO, T_HARD, 18))
	p.append(ellip(hc + Vector3(0, 0.16, 0.02), Vector3(0.36, 0.035, 0.37), Color("#2E7A22"), Vector3.ZERO, T_HARD, 18))
	# collar rojo con chapa dorada
	p.append(ellip(Vector3(0, 1.0, -0.6), Vector3(0.3, 0.08, 0.2), Color("#D32F2F"), Vector3(40, 0, 0), T_HARD, 16))
	p.append(ellip(Vector3(0, 0.88, -0.72), Vector3(0.07, 0.07, 0.025), BRASS, Vector3(30, 0, 0), T_HARD, 12))
	# cola en alto
	p.append(limb(Vector3(0, 0.95, 0.75), Vector3(0, 1.35, 1.05), 0.07, fur, T_CLOTH))
	p.append(ellip(Vector3(0, 1.38, 1.08), Vector3(0.09, 0.11, 0.09), fur_l, Vector3.ZERO, T_CLOTH, 10))
	# tornillos de juguete en los costados
	for sx in [-1.0, 1.0]:
		p.append(ellip(Vector3(sx * 0.41, 0.72, 0.3), Vector3(0.02, 0.06, 0.06), Color("#B8BEC8"), Vector3.ZERO, T_HARD, 10))
	var body := merge([[p, T_CLOTH, toon_mat(0.03)]])
	var l: Array = []
	l.append(limb(Vector3(0, 0.0, 0), Vector3(0, -0.42, 0), 0.11, fur, T_CLOTH))
	l.append(ellip(Vector3(0, -0.47, -0.05), Vector3(0.13, 0.08, 0.16), fur_l, Vector3.ZERO, T_CLOTH, 12))
	var leg := merge([[l, T_CLOTH, toon_mat(0.025)]])
	var k: Array = []
	k.append(limb(Vector3(0, 0, 0), Vector3(0, 0.3, 0), 0.05, BRASS, T_HARD))
	for sx in [-1.0, 1.0]:
		k.append(ellip(Vector3(sx * 0.17, 0.4, 0), Vector3(0.16, 0.12, 0.04), BRASS, Vector3.ZERO, T_HARD, 14))
		k.append(ellip(Vector3(sx * 0.17, 0.4, 0), Vector3(0.08, 0.05, 0.045), Color("#B07D1A"), Vector3.ZERO, T_HARD, 10))
	var key := merge([[k, T_HARD, toon_mat(0.02)]])
	var out := {"body": body, "leg": leg, "leg_at": [Vector3(-0.24, 0.5, -0.45), Vector3(0.24, 0.5, -0.45), Vector3(-0.24, 0.5, 0.5), Vector3(0.24, 0.5, 0.5)],
		"key": key, "key_at": Vector3(0, 1.15, 0.3)}
	_toon_bear_cache["wind_dog"] = out
	return out


## Caja de madera del perro: "box" (caja abierta por arriba) y "lid" (tapa con lazo)
static func dog_crate() -> Dictionary:
	if _toon_bear_cache.has("dog_crate"):
		return _toon_bear_cache["dog_crate"]
	var wood := Color("#C08A4E")
	var wood_d := Color("#8A5A2B")
	var p: Array = []
	p.append(part(box(Vector3(1.6, 0.1, 1.6)), Vector3(0, 0.05, 0), wood_d, Vector3.ONE, Vector3.ZERO, T_MATTE))
	for k in 4:
		var rot := Vector3(0, k * 90.0, 0)
		var off := Vector3(0, 0.7, 0.77).rotated(Vector3.UP, deg_to_rad(k * 90.0))
		p.append(part(box(Vector3(1.6, 1.3, 0.08)), off, wood, Vector3.ONE, rot, T_MATTE))
		for y in [0.25, 0.7, 1.15]:
			p.append(part(box(Vector3(1.62, 0.08, 0.1)), off + Vector3(0, y - 0.7, 0), wood_d, Vector3.ONE, rot, T_MATTE))
		# huella de perro amarilla pintada en cada lado
		var o2 := Vector3(0, 0.7, 0.82).rotated(Vector3.UP, deg_to_rad(k * 90.0))
		p.append(part(cylinder(0.2, 0.02, 16), o2, TOY_YELLOW, Vector3.ONE, Vector3(90, k * 90.0, 0), T_HARD))
		for j in 3:
			var o3 := Vector3(-0.17 + j * 0.17, 0.98 - absf(j - 1) * 0.06, 0.82).rotated(Vector3.UP, deg_to_rad(k * 90.0))
			p.append(part(cylinder(0.07, 0.02, 12), o3, TOY_YELLOW, Vector3.ONE, Vector3(90, k * 90.0, 0), T_HARD))
	var box_m := merge([[p, T_MATTE, toon_mat(0.03)]])
	var q: Array = []
	q.append(part(box(Vector3(1.72, 0.14, 1.72)), Vector3.ZERO, ARMY_OL, Vector3.ONE, Vector3.ZERO, T_HARD))
	q.append(part(box(Vector3(1.74, 0.16, 0.28)), Vector3.ZERO, Color("#D32F2F"), Vector3.ONE, Vector3.ZERO, T_CLOTH))
	q.append(part(box(Vector3(0.28, 0.16, 1.74)), Vector3.ZERO, Color("#D32F2F"), Vector3.ONE, Vector3.ZERO, T_CLOTH))
	for sx in [-1.0, 1.0]:
		q.append(ellip(Vector3(sx * 0.22, 0.2, 0), Vector3(0.24, 0.13, 0.1), Color("#D32F2F"), Vector3(0, 0, sx * -25.0), T_CLOTH, 14))
	q.append(ellip(Vector3(0, 0.15, 0), Vector3(0.1, 0.1, 0.1), Color("#B71C1C"), Vector3.ZERO, T_CLOTH, 12))
	var lid := merge([[q, T_HARD, toon_mat(0.03)]])
	var out := {"box": box_m, "lid": lid}
	_toon_bear_cache["dog_crate"] = out
	return out


## Dron de juguete: "body" (cuerpo naranja, brazos, motores, ojo láser rojo y dos granadas
## colgadas), "prop" con "prop_at" (4, giran en y) y el ojo en "eye"
static func toy_drone() -> Dictionary:
	if _toon_bear_cache.has("toy_drone"):
		return _toon_bear_cache["toy_drone"]
	var orange := Color("#FF8A1F")
	var grey := Color("#3C424C")
	var p: Array = []
	p.append(ellip(Vector3(0, 0.05, 0), Vector3(0.5, 0.22, 0.6), orange, Vector3.ZERO, T_HARD, 22))
	p.append(ellip(Vector3(0, -0.06, 0), Vector3(0.46, 0.16, 0.56), grey, Vector3.ZERO, T_HARD, 20))
	p.append(ellip(Vector3(0, 0.2, 0.05), Vector3(0.3, 0.09, 0.36), ARMY_WHITE, Vector3.ZERO, T_HARD, 18))
	_our_mark(p, Vector3(0, 0.29, 0.05), Vector3.ZERO, 0.16)
	var arms: Array = [Vector3(-0.85, 0.05, -0.85), Vector3(0.85, 0.05, -0.85), Vector3(-0.85, 0.05, 0.85), Vector3(0.85, 0.05, 0.85)]
	for k in 4:
		var a: Vector3 = arms[k]
		p.append(limb(Vector3(a.x * 0.3, 0.05, a.z * 0.3), a, 0.07, grey, T_HARD))
		p.append(part(cylinder(0.13, 0.2, 14), a + Vector3(0, 0.04, 0), orange, Vector3.ONE, Vector3.ZERO, T_HARD))
		# aro protector de la hélice
		for j in 10:
			var b0: float = j * TAU / 10.0
			var b1: float = (j + 1) * TAU / 10.0
			p.append(limb(a + Vector3(cos(b0) * 0.48, 0.12, sin(b0) * 0.48), a + Vector3(cos(b1) * 0.48, 0.12, sin(b1) * 0.48), 0.03, grey, T_HARD))
		# luces: verdes detrás, rojas delante
		p.append(ellip(a + Vector3(0, -0.08, 0), Vector3(0.05, 0.05, 0.05), Color(0.5, 2.6, 0.8) if a.z > 0 else Color(2.8, 0.4, 0.4), Vector3.ZERO, T_GLOW, 8))
	# ojo-láser delante y patas
	p.append(ellip(Vector3(0, -0.12, -0.5), Vector3(0.14, 0.13, 0.12), ARMY_DARK, Vector3.ZERO, T_HARD, 14))
	p.append(ellip(Vector3(0, -0.13, -0.6), Vector3(0.075, 0.075, 0.04), Color(3.2, 0.35, 0.35), Vector3.ZERO, T_GLOW, 12))
	for sx in [-1.0, 1.0]:
		p.append(limb(Vector3(sx * 0.3, -0.15, -0.2), Vector3(sx * 0.38, -0.42, -0.2), 0.03, grey, T_HARD))
		p.append(limb(Vector3(sx * 0.3, -0.15, 0.25), Vector3(sx * 0.38, -0.42, 0.25), 0.03, grey, T_HARD))
		p.append(limb(Vector3(sx * 0.38, -0.42, -0.35), Vector3(sx * 0.38, -0.42, 0.4), 0.035, grey, T_HARD))
		# granadas colgadas
		p.append(ellip(Vector3(sx * 0.14, -0.3, 0.12), Vector3(0.09, 0.11, 0.09), Color("#5E7B2E"), Vector3.ZERO, T_HARD, 12))
		p.append(ellip(Vector3(sx * 0.14, -0.2, 0.12), Vector3(0.05, 0.03, 0.05), TOY_YELLOW, Vector3.ZERO, T_HARD, 8))
	var body := merge([[p, T_HARD, toon_mat(0.025)]])
	var q: Array = [part(box(Vector3(0.85, 0.025, 0.11)), Vector3.ZERO, Color("#262626"), Vector3.ONE, Vector3(0, 0, 4), T_HARD),
		ellip(Vector3.ZERO, Vector3(0.06, 0.04, 0.06), TOY_YELLOW, Vector3.ZERO, T_HARD, 8)]
	var prop := merge([[q, T_HARD, toon_mat(0.012)]])
	var pa: Array = []
	for a in arms:
		pa.append((a as Vector3) + Vector3(0, 0.17, 0))
	var out := {"body": body, "prop": prop, "prop_at": pa, "eye": Vector3(0, -0.13, -0.62)}
	_toon_bear_cache["toy_drone"] = out
	return out


## Ambulancia de juguete del médico: "body" (furgón blanco con franja verde y la cruz blanca sobre
## verde de los primeros auxilios), "wheel" con "wheel_at" y las luces "lights" (naranja y azul,
## para encenderlas por turnos) en "lights_at"
static func toy_ambulance() -> Dictionary:
	if _toon_bear_cache.has("toy_ambulance"):
		return _toon_bear_cache["toy_ambulance"]
	var white := ARMY_WHITE
	var green := Color("#1E9E4A")
	var p: Array = []
	p.append(part(box(Vector3(1.6, 1.35, 2.3)), Vector3(0, 1.12, 0.45), white, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(1.55, 1.0, 1.0)), Vector3(0, 0.92, -1.15), white, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(1.45, 0.5, 0.06)), Vector3(0, 1.18, -1.64), ARMY_GLASS, Vector3.ONE, Vector3(-10, 0, 0), T_HARD))
	p.append(part(box(Vector3(1.62, 0.22, 3.4)), Vector3(0, 0.78, -0.1), green, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(1.66, 0.16, 0.16)), Vector3(0, 0.42, -1.65), Color("#3C424C"), Vector3.ONE, Vector3.ZERO, T_HARD))
	for sx in [-1.0, 1.0]:
		p.append(ellip(Vector3(sx * 0.55, 0.72, -1.66), Vector3(0.13, 0.11, 0.04), Color(2.6, 2.4, 1.5), Vector3.ZERO, T_GLOW, 12))
		p.append(part(box(Vector3(0.05, 0.5, 0.75)), Vector3(sx * 0.79, 1.22, -1.1), ARMY_GLASS, Vector3.ONE, Vector3.ZERO, T_HARD))
		# cruz de primeros auxilios: cuadrado verde con la cruz blanca
		var c := Vector3(sx * 0.81, 1.32, 0.55)
		p.append(part(box(Vector3(0.04, 0.62, 0.62)), c, green, Vector3.ONE, Vector3.ZERO, T_HARD))
		p.append(part(box(Vector3(0.06, 0.44, 0.13)), c, white, Vector3.ONE, Vector3.ZERO, T_HARD))
		p.append(part(box(Vector3(0.06, 0.13, 0.44)), c, white, Vector3.ONE, Vector3.ZERO, T_HARD))
		for z in [-1.05, 0.95]:
			p.append(ellip(Vector3(sx * 0.78, 0.6, z), Vector3(0.16, 0.12, 0.42), Color("#DCD7CC"), Vector3.ZERO, T_HARD, 14))
	p.append(part(box(Vector3(0.62, 0.04, 0.62)), Vector3(0, 1.81, 0.55), green, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.44, 0.06, 0.13)), Vector3(0, 1.82, 0.55), white, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.13, 0.06, 0.44)), Vector3(0, 1.82, 0.55), white, Vector3.ONE, Vector3.ZERO, T_HARD))
	p.append(part(box(Vector3(0.9, 0.1, 0.25)), Vector3(0, 1.84, -0.62), Color("#3C424C"), Vector3.ONE, Vector3.ZERO, T_HARD))
	_mini_trooper(p, Vector3(-0.38, 0.55, -1.05), Vector3(-0.38, 0.85, -1.45), 0.9)
	var body := merge([[p, T_HARD, toon_mat(0.03)]])
	var w: Array = []
	_toy_wheel(w, Vector3.ZERO, 0.36, 0.28)
	var wheel := merge([[w, T_HARD, toon_mat(0.02)]])
	var la: Array = [ellip(Vector3.ZERO, Vector3(0.17, 0.13, 0.13), Color(3.2, 1.6, 0.3), Vector3.ZERO, T_GLOW, 12)]
	var lb: Array = [ellip(Vector3.ZERO, Vector3(0.17, 0.13, 0.13), Color(0.4, 1.4, 3.4), Vector3.ZERO, T_GLOW, 12)]
	var lights: Array = [merge([[la, T_GLOW, toon_mat(0.0)]]), merge([[lb, T_GLOW, toon_mat(0.0)]])]
	var out := {"body": body, "wheel": wheel, "wheel_at": [Vector3(-0.78, 0.36, -1.05), Vector3(0.78, 0.36, -1.05), Vector3(-0.78, 0.36, 0.95), Vector3(0.78, 0.36, 0.95)],
		"lights": lights, "lights_at": [Vector3(-0.28, 1.95, -0.62), Vector3(0.28, 1.95, -0.62)]}
	_toon_bear_cache["toy_ambulance"] = out
	return out


## Torreta del ingeniero: "base" (trípode sobre un anillo de sacos) y "gun" (ametralladora de tres
## cañones con escudo, gira en y) en "gun_at"; su boca en "muzzle" (coordenadas del arma)
static func toy_turret() -> Dictionary:
	if _toon_bear_cache.has("toy_turret"):
		return _toon_bear_cache["toy_turret"]
	var sand := Color("#C9B48A")
	var sand_d := Color("#A8946A")
	var p: Array = []
	for k in 10:
		var a: float = k * TAU / 10.0
		p.append(ellip(Vector3(cos(a) * 0.95, 0.16, sin(a) * 0.95), Vector3(0.32, 0.17, 0.2), sand if k % 2 == 0 else sand_d, Vector3(0, -rad_to_deg(a) + 90.0, 0), T_CLOTH, 14))
	for k in 3:
		var a2: float = k * TAU / 3.0 + 0.5
		p.append(limb(Vector3(cos(a2) * 0.55, 0.05, sin(a2) * 0.55), Vector3(0, 0.75, 0), 0.05, ARMY_DARK, T_HARD))
	p.append(part(cylinder(0.16, 0.2, 14), Vector3(0, 0.78, 0), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	var base := merge([[p, T_CLOTH, toon_mat(0.025)]])
	var g: Array = []
	g.append(part(box(Vector3(0.42, 0.36, 0.75)), Vector3(0, 0.12, 0.05), ARMY_OL, Vector3.ONE, Vector3.ZERO, T_HARD))
	g.append(part(box(Vector3(0.44, 0.06, 0.77)), Vector3(0, 0.3, 0.05), TOY_YELLOW, Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 3:
		var a3: float = k * TAU / 3.0
		var o := Vector3(cos(a3) * 0.07, 0.12 + sin(a3) * 0.07, 0)
		g.append(limb(o + Vector3(0, 0, -0.3), o + Vector3(0, 0, -1.15), 0.035, GUNMETAL, T_HARD))
	for z in [-0.55, -0.95]:
		g.append(ellip(Vector3(0, 0.12, z), Vector3(0.14, 0.14, 0.025), TOY_YELLOW if z > -0.8 else GUNMETAL, Vector3.ZERO, T_HARD, 14))
	g.append(part(box(Vector3(1.05, 0.62, 0.06)), Vector3(0, 0.25, -0.38), ARMY_OL_D, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	g.append(part(box(Vector3(1.07, 0.09, 0.07)), Vector3(0, 0.55, -0.42), TOY_YELLOW, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
	g.append(part(box(Vector3(0.12, 0.14, 0.07)), Vector3(0, 0.12, -0.4), ARMY_DARK, Vector3.ONE, Vector3.ZERO, T_HARD))
	_our_mark(g, Vector3(0.3, 0.3, -0.43), Vector3(90, 0, 0), 0.12)
	g.append(part(box(Vector3(0.22, 0.24, 0.3)), Vector3(-0.32, 0.08, 0.1), Color("#5E6B2E"), Vector3.ONE, Vector3.ZERO, T_HARD))
	for k in 5:
		g.append(ellip(Vector3(-0.22 + k * 0.03, 0.22, -0.02 - k * 0.04), Vector3(0.02, 0.04, 0.018), BRASS, Vector3(0, 0, -30), T_HARD, 8))
	var gun := merge([[g, T_HARD, toon_mat(0.025)]])
	var out := {"base": base, "gun": gun, "gun_at": Vector3(0, 0.95, 0), "muzzle": Vector3(0, 0.12, -1.2)}
	_toon_bear_cache["toy_turret"] = out
	return out


## Equipo que se cuelga del soldadito (rig de toon_soldier_rig): "head" va en el cuello y "back"
## en la cadera. medico: brazalete del casco y mochila blancos con la cruz de primeros auxilios;
## ingeniero: casco de obra amarillo, cinturón de herramientas y llave inglesa.
static func trooper_gear(kind: String) -> Dictionary:
	var key: String = "gear_" + kind
	if _toon_bear_cache.has(key):
		return _toon_bear_cache[key]
	var h: Array = []
	var b: Array = []
	var green := Color("#1E9E4A")
	if kind == "medico":
		h.append(ellip(Vector3(0, 0.1, 0.005), Vector3(0.127, 0.032, 0.132), ARMY_WHITE, Vector3.ZERO, T_CLOTH, 18))
		h.append(part(box(Vector3(0.07, 0.07, 0.02)), Vector3(0, 0.13, -0.125), green, Vector3.ONE, Vector3(-20, 0, 0), T_HARD))
		h.append(part(box(Vector3(0.05, 0.016, 0.025)), Vector3(0, 0.13, -0.128), ARMY_WHITE, Vector3.ONE, Vector3(-20, 0, 0), T_HARD))
		h.append(part(box(Vector3(0.016, 0.05, 0.025)), Vector3(0, 0.13, -0.128), ARMY_WHITE, Vector3.ONE, Vector3(-20, 0, 0), T_HARD))
		b.append(part(box(Vector3(0.2, 0.17, 0.1)), Vector3(0, 0.14, 0.15), ARMY_WHITE, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		b.append(part(box(Vector3(0.1, 0.1, 0.012)), Vector3(0, 0.15, 0.205), green, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		b.append(part(box(Vector3(0.07, 0.022, 0.016)), Vector3(0, 0.15, 0.209), ARMY_WHITE, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		b.append(part(box(Vector3(0.022, 0.07, 0.016)), Vector3(0, 0.15, 0.209), ARMY_WHITE, Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		b.append(limb(Vector3(-0.08, 0.24, 0.12), Vector3(0.08, 0.24, 0.12), 0.02, green, T_CLOTH))
	else:
		h.append(ellip(Vector3(0, 0.125, 0.005), Vector3(0.14, 0.1, 0.145), TOY_YELLOW, Vector3.ZERO, T_HARD, 20))
		h.append(ellip(Vector3(0, 0.09, 0.0), Vector3(0.165, 0.02, 0.17), Color("#F2B01E"), Vector3.ZERO, T_HARD, 20))
		h.append(limb(Vector3(0, 0.2, -0.12), Vector3(0, 0.23, 0.12), 0.018, Color("#F2B01E"), T_HARD))
		b.append(ellip(Vector3(0, 0.03, 0), Vector3(0.125, 0.035, 0.1), Color("#7A4E2A"), Vector3.ZERO, T_CLOTH, 16))
		for sx in [-1.0, 1.0]:
			b.append(part(box(Vector3(0.05, 0.06, 0.04)), Vector3(sx * 0.1, 0.0, -0.06), Color("#8A5A2B"), Vector3.ONE, Vector3.ZERO, T_CLOTH))
		# llave inglesa y martillo en el cinturón
		b.append(limb(Vector3(0.12, 0.02, 0.02), Vector3(0.15, -0.14, 0.0), 0.012, STEEL, T_HARD))
		b.append(ellip(Vector3(0.155, -0.155, 0.0), Vector3(0.03, 0.022, 0.012), STEEL, Vector3.ZERO, T_HARD, 8))
		b.append(limb(Vector3(-0.12, 0.02, 0.02), Vector3(-0.14, -0.12, 0.02), 0.012, Color("#C08A4E"), T_HARD))
		b.append(part(box(Vector3(0.07, 0.03, 0.03)), Vector3(-0.14, -0.13, 0.02), GUNMETAL, Vector3.ONE, Vector3.ZERO, T_HARD))
		# caja de herramientas a la espalda
		b.append(part(box(Vector3(0.18, 0.12, 0.08)), Vector3(0, 0.15, 0.14), Color("#D9432B"), Vector3.ONE, Vector3(-8, 0, 0), T_HARD))
		b.append(limb(Vector3(-0.05, 0.23, 0.13), Vector3(0.05, 0.23, 0.13), 0.012, ARMY_DARK, T_HARD))
	var out := {"head": merge([[h, T_HARD, toon_mat(0.016)]]), "back": merge([[b, T_HARD, toon_mat(0.016)]])}
	_toon_bear_cache[key] = out
	return out

## Accesorios de juguete compartidos por los osos. Cada accesorio usa una sola malla.
static var _bear_equipment: Dictionary = {}

static func equip_bear(rig: Dictionary, helmet: bool) -> void:
	var navy := Color("#304958")
	var enamel := Color("#407B83")
	var brass := Color("#E6B75E")
	if not _bear_equipment.has(helmet):
		var pieces: Array = []
		if helmet:
			var dome := sphere(1.0, 32, 12)
			dome.is_hemisphere = true
			dome.height = 1.0
			pieces.append(part(dome, Vector3.ZERO, enamel, Vector3(0.39, 0.21, 0.33)))
			pieces.append(ellip(Vector3(0, 0.005, 0.018), Vector3(0.415, 0.025, 0.37), navy))
			pieces.append(ellip(Vector3(0, 0.09, 0.293), Vector3(0.047, 0.05, 0.014), brass))
		else:
			pieces.append(ellip(Vector3.ZERO, Vector3(0.34, 0.26, 0.115), navy))
			pieces.append(ellip(Vector3(0, 0.012, 0.022), Vector3(0.318, 0.237, 0.107), enamel))
			for side in [-1, 1]:
				pieces.append(limb(Vector3(side * 0.19, 0.17, 0.035), Vector3(side * 0.22, 0.24, -0.18), 0.047, navy))
				for y in [-0.09, 0.11]:
					pieces.append(ellip(Vector3(side * 0.245, y, 0.08), Vector3(0.023, 0.023, 0.016), brass))
				pieces.append(limb(Vector3(side * 0.087, 0.055, 0.12), Vector3(0, -0.015, 0.137), 0.018, brass))
		_bear_equipment[helmet] = merge([[pieces, T_HARD, toon_mat()]])
	var gear := MeshInstance3D.new()
	gear.mesh = _bear_equipment[helmet]
	if rig.has("couture"):
		var enamel_mat := ShaderMaterial.new()
		enamel_mat.shader = preload("res://shaders/esmalte_jefe.gdshader")
		enamel_mat.set_shader_parameter("grain", preload("res://assets/tex/arpillera.png"))
		gear.material_override = enamel_mat
		rig["enamel"] = gear
	if rig.has("ia"):
		# El modelo importado usa las unidades del esqueleto original.
		var socket: Node3D
		if helmet:
			socket = rig["head_at"]
			gear.position = Vector3(0, 0.295, -0.02)
		else:
			var anchor := BoneAttachment3D.new()
			(rig["skel"] as Skeleton3D).add_child(anchor)
			anchor.bone_idx = 13
			socket = anchor
			gear.position = Vector3(0, 0.005, 0.20)
		gear.scale = Vector3.ONE * (0.72 if helmet else 0.62)
		socket.add_child(gear)
	else:
		var socket: Node3D = rig["neck"] if helmet else rig["hip"]
		gear.position = Vector3(0, 0.49, 0.02) if helmet else Vector3(0, 0.21, 0.33)
		socket.add_child(gear)
