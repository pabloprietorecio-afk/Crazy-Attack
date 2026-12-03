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
	s.radial_segments = segs
	s.rings = rings
	return s


static func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = max(h, r * 2.0)
	c.radial_segments = 10
	c.rings = 3
	return c


static func cylinder(r: float, h: float, segs: int = 12, r_top: float = -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r if r_top < 0.0 else r_top
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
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
