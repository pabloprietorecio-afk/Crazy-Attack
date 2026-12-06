class_name RinconesTanda6
extends RefCounted
## Rincones 14 a 17 (6 dic 2026; Pablo: «Todos ellos. Adelante! Como siempre con máxima
## definición y resolución en escenarios, objetos y personajes propios»). Van por turno detrás del
## despacho: 14 cocina, 15 feria nocturna, 16 casa encantada de Halloween, 17 fábrica de juguetes.
##
## Cada uno tiene su propia pista (nunca una carretera):
##   cocina:    una tabla de cortar de listones sobre la encimera de mármol y los armarios
##   feria:     tablones pintados de rojo y crema con guirnaldas de bombillas a los lados
##   encantada: una alfombra de pasillo morada y raída sobre un aparador de madera oscura
##   fábrica:   una cinta transportadora que se mueve, con rodillos y bastidor de acero
## Texturas: tools/gen_rincones6.py. Gigantes: scripts/gigantes_tanda6.gd. Mismo método que
## rincones_oficios.gd (MultiMesh troceado y dado propio de Scenery: no cambia el trazado del nivel).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID
const WALL_X := 36.0

const CHROME := Color("#DCE3EC")
const STEEL := Color("#9AA4B2")
const IRON := Color("#2E2F35")
const WHITE := Color("#F8F8F4")
const RED := Color("#E2242F")
const GOLD := Color("#E2B44C")
const INK := Color("#1E1A24")
const BULBS := [Color("#FFE89A"), Color("#FF7A9A"), Color("#7AE0FF"), Color("#B6FF7A"), Color("#FFB45A")]

static var _mats: Dictionary = {}


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 14) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 16, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


## Varilla barata de a a b (cilindro de pocos lados): cables, radios, aros. Mucho más ligera que
## MeshKit.limb (cápsula), que en guirnaldas y norias se iba de triángulos
static func rod(a: Vector3, b: Vector3, r: float, c: Color, kind: int = MeshKit.PLASTIC, segs: int = 5) -> Dictionary:
	var d: Vector3 = b - a
	var l: float = maxf(d.length(), 0.001)
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = l
	m.radial_segments = segs
	m.rings = 1
	m.cap_top = false
	m.cap_bottom = false
	return {"mesh": m, "xf": Transform3D(Basis(x, y, z), (a + b) * 0.5), "color": c, "kind": kind}


static func toy(p: Array) -> ArrayMesh:
	return Scenery.toy(p)


## Tipo de objeto (malla hecha una vez y repetida con MultiMesh)
static func _ty(s: Scenery, name: String, maker: Callable, shadow: bool = true, range_end: float = MID, mat: Material = null) -> void:
	s._type(name, Scenery.cached(name, maker), mat, shadow, range_end)


## Gira sin parar un nodo del decorado (noria, tiovivo, engranajes). El tween va atado al nodo:
## se acaba solo al cambiar de nivel.
static func _spin(n: Node3D, axis: String, secs: float) -> void:
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "rotation:" + axis, TAU * signf(secs), absf(secs)).from(0.0)


## Pieza suelta del decorado (no se repite: noria, tiovivo...) con su malla de juguete
static func _solo(s: Scenery, mesh: Mesh, pos: Vector3, yaw: float = 0.0, sc: float = 1.0, shadow: bool = false) -> MeshInstance3D:
	var mi := s._mesh(mesh, null, pos, shadow)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	return mi


## Telaraña / lámina con transparencia recortada y las dos caras
static func _cut_mat(name: String, tint: Color = Color.WHITE, emit: float = 0.0) -> StandardMaterial3D:
	var key: String = "cut_%s_%s_%s" % [name, tint.to_html(), emit]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/%s.png" % name)
		m.albedo_color = tint
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = tint
			m.emission_energy_multiplier = emit
		_mats[key] = m
	return _mats[key]


# ============================================================ COCINA

static func cocina(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("cocina_suelo", 1.0 / 16.0, 0.5, Color.WHITE, 1.0), 420.0)
	# tabla de cortar (la pista), encimera de mármol que sobresale y armarios bajos hasta el suelo
	var w: float = HALF * 2 + 0.6
	var board := BoxMesh.new()
	board.size = Vector3(w, 0.5, total)
	s._mesh(board, Scenery.tex("cocina_tabla", 1.0 / w, 0.6, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), Vector3(0, -0.25, zc))
	var slab := BoxMesh.new()
	slab.size = Vector3(w + 5.0, 0.9, total)
	s._mesh(slab, Scenery.tex("cocina_marmol", 1.0 / 10.0, 0.15), Vector3(0, -0.95, zc))
	var cab := BoxMesh.new()
	cab.size = Vector3(w + 3.6, -LOW - 1.4, total)
	s._mesh(cab, Scenery.tex("cocina_madera", 1.0 / 8.0, 0.45), Vector3(0, LOW + (-LOW - 1.4) * 0.5, zc))
	var kick := BoxMesh.new()
	kick.size = Vector3(w + 3.0, 0.7, total)
	s._mesh(kick, Scenery.flat_mat(Color("#3A3A40"), 0.5), Vector3(0, LOW + 0.35, zc))
	# puertas de los armarios: tiradores cromados y juntas cada 4 m, a los dos lados
	_ty(s, "co_puerta", func() -> Mesh: return toy([
		T(bx(0.12, 4.4, 3.7), Vector3.ZERO, Color("#82A88E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.2, 0.25, 1.6), Vector3(0.12, 1.6, 0), CHROME)]), false, NEAR)
	EscenasNuevas._along(s, 4.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("co_puerta", Scenery.xf(Vector3(sd * (w * 0.5 + 1.84), LOW + 3.4, z), 0.0 if sd > 0 else PI)), 26.0)
	# sobre la encimera, junto a la tabla: lo que se está cocinando (cerca de la pista)
	_cocina_encimera(s)
	_cocina_props(s)
	_cocina_paredes(s)


static func _pot_mesh(c: Color, steam: bool) -> ArrayMesh:
	var p: Array = [T(cyl(2.2, 3.0, 28), Vector3(0, 1.5, 0), c),
		T(cyl(2.28, 0.25, 28), Vector3(0, 3.0, 0), c.darkened(0.15)),
		T(cyl(2.1, 0.3, 28, 1.6), Vector3(0, 3.25, 0), c.lightened(0.1)),
		T(cyl(0.3, 0.45, 12), Vector3(0, 3.6, 0), INK),
		T(cyl(1.6, 0.08, 20), Vector3(0, 0.02, 0), IRON)]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.9, 0.3, 0.5), Vector3(sd * 2.55, 2.5, 0), INK))
	if steam:
		for q in 4:
			p.append(E(Vector3(sin(q * 1.9) * 0.6, 4.3 + q * 0.9, cos(q * 1.9) * 0.4), Vector3.ONE * (0.55 + q * 0.18), Color(1, 1, 1), Vector3.ZERO, MeshKit.COTTON, 12))
	return toy(p)


## Fogón encendido: placa de hierro, quemador con la corona de llamas azules y la punta naranja
static func _burner_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(2.6, 0.4, 28), Vector3(0, 0.2, 0), IRON),
		T(cyl(1.4, 0.3, 24), Vector3(0, 0.5, 0), Color("#4A4A52")),
		T(cyl(0.9, 0.36, 20), Vector3(0, 0.55, 0), Color("#1A1A1E"))]
	for q in 18:
		var a: float = q * TAU / 18.0
		var at := Vector3(cos(a) * 1.15, 0.7, sin(a) * 1.15)
		p.append(MeshKit.cone(at + Vector3(0, 0.3, 0), 0.16, 0.7, Color("#3A8CFF"), Vector3(sin(a) * -18, 0, cos(a) * 18), MeshKit.GLOW))
		p.append(MeshKit.cone(at + Vector3(0, 0.75, 0), 0.08, 0.35, Color("#FFB040"), Vector3(sin(a) * -18, 0, cos(a) * 18), MeshKit.GLOW))
	# parrilla
	for q in 4:
		var a2: float = q * PI * 0.5 + PI * 0.25
		p.append(T(bx(2.4, 0.18, 0.18), Vector3(cos(a2) * 1.3, 1.25, sin(a2) * 1.3), IRON, Vector3.ONE, Vector3(0, -rad_to_deg(a2), 0)))
	return toy(p)


static func _pan_mesh(egg: bool) -> ArrayMesh:
	var p: Array = [T(cyl(2.2, 0.55, 28, 2.5), Vector3(0, 0.3, 0), Color("#2A2A30")),
		T(cyl(2.1, 0.08, 28), Vector3(0, 0.5, 0), Color("#3A3A42")),
		T(bx(4.0, 0.3, 0.6), Vector3(4.3, 0.55, 0), Color("#6E4A2A"), Vector3.ONE, Vector3(0, 0, 6), MeshKit.MATTE)]
	if egg:
		p.append(E(Vector3(-0.2, 0.6, 0.1), Vector3(1.3, 0.1, 1.1), WHITE, Vector3.ZERO, MeshKit.PLASTIC, 18))
		p.append(E(Vector3(-0.1, 0.72, 0.15), Vector3(0.5, 0.3, 0.5), Color("#FFB61E"), Vector3.ZERO, MeshKit.PLASTIC, 14))
	return toy(p)


## Taco de cuchillos de madera con cinco mangos negros
static func _knife_block_mesh() -> ArrayMesh:
	var p: Array = [T(bx(2.6, 4.2, 3.2), Vector3(0, 2.1, 0), Color("#B07A44"), Vector3.ONE, Vector3(-18, 0, 0), MeshKit.MATTE)]
	for q in 5:
		var x: float = -0.9 + q * 0.45
		p.append(T(bx(0.32, 2.0, 0.55), Vector3(x, 4.9 - absf(x) * 0.3, -0.75), INK, Vector3.ONE, Vector3(-18, 0, 0)))
		p.append(T(cyl(0.06, 0.34, 6), Vector3(x, 5.4 - absf(x) * 0.3, -0.92), CHROME, Vector3.ONE, Vector3(-18, 0, 90)))
	return toy(p)


## Cuchillo de chef gigante clavado de punta (hoja de acero con brillo, mango con remaches)
static func _knife_stuck_mesh() -> ArrayMesh:
	var p: Array = [T(bx(0.14, 6.0, 1.5), Vector3(0, 3.0, 0), CHROME),
		T(bx(0.15, 6.0, 0.25), Vector3(0, 3.0, 0.74), Color("#F4F8FF")),
		T(bx(0.5, 0.3, 1.8), Vector3(0, 6.1, -0.1), STEEL),
		T(bx(0.55, 3.0, 1.1), Vector3(0, 7.7, -0.15), INK)]
	for q in 3:
		p.append(T(cyl(0.16, 0.6, 10), Vector3(0, 6.7 + q * 0.9, -0.15), CHROME, Vector3.ONE, Vector3(0, 0, 90)))
	return toy(p)


static func _tomato_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 1.1, 0), Vector3(1.4, 1.1, 1.4), Color("#E2302A"), Vector3.ZERO, MeshKit.PLASTIC, 20)]
	for q in 5:
		var a: float = q * TAU / 5.0
		p.append(E(Vector3(cos(a) * 0.35, 2.2, sin(a) * 0.35), Vector3(0.42, 0.08, 0.14), Color("#3E8E2E"), Vector3(0, -rad_to_deg(a), 0), MeshKit.MATTE, 8))
	p.append(T(cyl(0.08, 0.4, 6), Vector3(0, 2.4, 0), Color("#3E8E2E")))
	return toy(p)


static func _carrot_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.6, 5.0, 14, 0.05), Vector3(0, 0.6, 0), Color("#FF7A1A"), Vector3.ONE, Vector3(0, 0, 86))]
	for q in 5:
		p.append(T(bx(0.08, 0.04, 0.9), Vector3(-1.2 + q * 0.6, 0.9, 0), Color("#D85E10"), Vector3.ONE, Vector3(0, 0, 0)))
	for q in 4:
		p.append(T(cyl(0.12, 2.2, 6, 0.02), Vector3(-3.4, 1.1 + q * 0.12, -0.3 + q * 0.2), Color("#4AAE3A"), Vector3.ONE, Vector3(-20 + q * 14, 0, 60)))
	return toy(p)


static func _pepper_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for q in 4:
		var a: float = q * TAU / 4.0
		p.append(E(Vector3(cos(a) * 0.45, 1.2, sin(a) * 0.45), Vector3(0.85, 1.25, 0.85), c, Vector3.ZERO, MeshKit.PLASTIC, 16))
	p.append(T(cyl(0.18, 0.7, 8), Vector3(0, 2.6, 0), Color("#3E8E2E"), Vector3.ONE, Vector3(0, 0, 12)))
	p.append(T(cyl(0.55, 0.12, 10), Vector3(0, 2.35, 0), Color("#3E8E2E")))
	return toy(p)


## Huevera de cartón con huevos (uno roto)
static func _eggbox_mesh() -> ArrayMesh:
	var card := Color("#C9B48E")
	var p: Array = [T(bx(6.6, 0.9, 2.4), Vector3(0, 0.45, 0), card, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(6.6, 0.15, 2.4), Vector3(0, 1.6, -1.5), card, Vector3.ONE, Vector3(-70, 0, 0), MeshKit.MATTE)]
	for q in 6:
		var x: float = -2.5 + q * 1.0
		if q == 4:
			p.append(E(Vector3(x, 1.0, 0), Vector3(0.45, 0.25, 0.45), Color("#F6EEDC"), Vector3.ZERO, MeshKit.PLASTIC, 10))
			p.append(E(Vector3(x, 1.05, 0), Vector3(0.25, 0.12, 0.25), Color("#FFB61E"), Vector3.ZERO, MeshKit.PLASTIC, 10))
			continue
		p.append(E(Vector3(x, 1.35, 0), Vector3(0.45, 0.62, 0.45), Color("#F4E2C4") if q % 2 else Color("#E8C49A"), Vector3.ZERO, MeshKit.PLASTIC, 14))
	return toy(p)


static func _spoon_mesh() -> ArrayMesh:
	var wood := Color("#C9935A")
	return toy([T(cyl(0.22, 8.0, 10), Vector3(0, 0.25, 0), wood, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		E(Vector3(0, 0.3, 4.6), Vector3(0.9, 0.25, 1.3), wood, Vector3.ZERO, MeshKit.MATTE, 14)])


static func _rolling_pin_mesh() -> ArrayMesh:
	var wood := Color("#E0B47A")
	return toy([T(cyl(0.85, 6.0, 20), Vector3(0, 0.85, 0), wood, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.3, 2.0, 10), Vector3(0, 0.85, 4.0), wood.darkened(0.15), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.3, 2.0, 10), Vector3(0, 0.85, -4.0), wood.darkened(0.15), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE)])


static func _whisk_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.3, 3.0, 12), Vector3(0, 0.3, -2.5), Color("#E2242F"), Vector3.ONE, Vector3(90, 0, 0))]
	for q in 6:
		var a: float = q * PI / 6.0
		p.append(E(Vector3(0, 0.3, 0.6), Vector3(0.05, 1.0 * cos(a) * 0 + 1.0, 2.2), CHROME, Vector3(0, 0, rad_to_deg(a)), MeshKit.PLASTIC, 12))
	return toy(p)


## Tarros de especias en fila (pimentón, orégano, cúrcuma) con tapa de colores y etiqueta
static func _spices_mesh() -> ArrayMesh:
	var p: Array = []
	var fill := [Color("#C8321E"), Color("#6E8E2E"), Color("#F2B21E")]
	var caps := [RED, Color("#2FA8FF"), Color("#3FBF3F")]
	for q in 3:
		var x: float = -1.5 + q * 1.5
		p.append(T(cyl(0.6, 2.2, 16), Vector3(x, 1.1, 0), Color(0.9, 0.95, 1.0)))
		p.append(T(cyl(0.55, 1.5, 16), Vector3(x, 0.8, 0), fill[q], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(cyl(0.64, 0.4, 16), Vector3(x, 2.4, 0), caps[q]))
		p.append(T(bx(0.9, 0.8, 0.05), Vector3(x, 1.2, 0.6), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return toy(p)


static func _kettle_mesh() -> ArrayMesh:
	var c := Color("#E2242F")
	var p: Array = [E(Vector3(0, 2.4, 0), Vector3(2.6, 2.4, 2.6), c, Vector3.ZERO, MeshKit.PLASTIC, 24),
		T(cyl(2.0, 0.3, 24), Vector3(0, 0.15, 0), INK),
		T(cyl(0.8, 0.4, 16), Vector3(0, 4.8, 0), CHROME),
		T(cyl(0.35, 0.5, 10), Vector3(0, 5.2, 0), INK),
		T(cyl(0.45, 3.0, 12, 0.25), Vector3(2.9, 3.1, 0), c, Vector3.ONE, Vector3(0, 0, -50)),
		T(bx(0.5, 0.5, 3.6), Vector3(0, 5.6, 0), INK)]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.5, 1.4, 0.5), Vector3(0, 5.0, sd * 1.6), INK))
	return toy(p)


static func _flour_mesh() -> ArrayMesh:
	var p: Array = [T(bx(3.2, 5.0, 2.2), Vector3(0, 2.5, 0), Color("#F2EAD8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.0, 0.9, 2.0), Vector3(0, 5.3, 0), Color("#F2EAD8"), Vector3.ONE, Vector3(10, 0, 0), MeshKit.MATTE),
		T(bx(2.6, 2.2, 0.05), Vector3(0, 2.6, 1.11), Color("#2F6ED8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 2.6, 1.15), Vector3(0.8, 0.8, 0.05), Color("#F2C21A"), Vector3.ZERO, MeshKit.MATTE, 14)]
	# montoncito de harina derramada
	p.append(E(Vector3(1.8, 0.05, 1.4), Vector3(1.6, 0.25, 1.2), Color("#FBF8F0"), Vector3.ZERO, MeshKit.COTTON, 14))
	return toy(p)


static func _oil_mesh() -> ArrayMesh:
	return toy([T(cyl(1.2, 7.0, 20), Vector3(0, 3.5, 0), Color("#C8D84A")),
		T(cyl(1.2, 3.0, 20, 0.45), Vector3(0, 8.5, 0), Color("#C8D84A")),
		T(cyl(0.5, 1.0, 12), Vector3(0, 10.4, 0), Color("#2F7E2E")),
		T(cyl(1.25, 2.6, 20), Vector3(0, 3.6, 0), Color("#2F7E2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 3.6, 1.22), Vector3(0.7, 0.7, 0.06), Color("#F2C21A"), Vector3.ZERO, MeshKit.MATTE, 12)])


static func _blender_mesh() -> ArrayMesh:
	return toy([T(bx(3.4, 3.0, 3.4), Vector3(0, 1.5, 0), Color("#F4F1EA")),
		T(cyl(0.3, 0.2, 10), Vector3(-0.8, 1.6, 1.75), RED, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(0.3, 0.2, 10), Vector3(0.0, 1.6, 1.75), Color("#3FBF3F"), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(1.3, 6.0, 20, 1.8), Vector3(0, 6.0, 0), Color(0.85, 0.93, 1.0)),
		T(cyl(1.2, 3.0, 20, 1.5), Vector3(0, 4.6, 0), Color("#FF7AA8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(1.9, 0.6, 20), Vector3(0, 9.2, 0), INK)])


static func _towel_roll_mesh() -> ArrayMesh:
	return toy([T(cyl(1.6, 6.0, 22), Vector3(0, 3.0, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.6, 6.05, 14), Vector3(0, 3.0, 0), Color("#C9A878"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.0, 0.05, 3.8), Vector3(1.0, 0.03, 2.6), WHITE, Vector3.ONE, Vector3(0, 20, 0), MeshKit.MATTE)])


## Lo de encima de la encimera (justo al lado de la tabla): fogones encendidos con ollas,
## sartenes, cuchillos clavados, tomates y tarros. A la altura de la pista (y = -0.5)
static func _cocina_encimera(s: Scenery) -> void:
	_ty(s, "co_fogon", func() -> Mesh: return _burner_mesh(), false, MID)
	_ty(s, "co_olla", func() -> Mesh: return _pot_mesh(Color("#E2242F"), true), true)
	_ty(s, "co_ollaA", func() -> Mesh: return _pot_mesh(Color("#2F6ED8"), true), true)
	_ty(s, "co_sarten", func() -> Mesh: return _pan_mesh(true), true, NEAR)
	_ty(s, "co_cuchillo", func() -> Mesh: return _knife_stuck_mesh(), true, NEAR)
	_ty(s, "co_tomate", func() -> Mesh: return _tomato_mesh(), true, NEAR)
	_ty(s, "co_especias", func() -> Mesh: return _spices_mesh(), true, NEAR)
	var y: float = -0.5
	var x0: float = HALF + 0.3 + 1.6
	var z: float = 8.0
	while z > -s.total + 20.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-1.5, 1.5)
			var pick: float = s.r.randf()
			var x: float = sd * (x0 + s.r.randf_range(0.0, 0.6))
			if pick < 0.3:
				# fogón encendido, con la olla encima casi siempre (el que no, enseña la llama)
				s._put("co_fogon", Scenery.xf(Vector3(x, y - 0.4, zq), 0.0, Vector3.ONE * 0.6))
				if s.r.randf() < 0.6:
					s._put("co_olla" if s.r.randf() < 0.5 else "co_ollaA", Scenery.xf(Vector3(x, y + 0.4, zq), s.r.randf_range(0, TAU), Vector3.ONE * 0.55))
			elif pick < 0.45:
				s._put("co_sarten", Scenery.xf(Vector3(x, y, zq), sd * PI * 0.5 + PI * 0.5 + s.r.randf_range(-0.3, 0.3), Vector3.ONE * 0.55))
			elif pick < 0.6:
				s._put("co_cuchillo", Scenery.xf(Vector3(x - sd * 0.6, y, zq), s.r.randf_range(-0.4, 0.4), Vector3.ONE * 0.6, s.r.randf_range(-0.12, 0.12), sd * 0.1))
			elif pick < 0.8:
				for q in 2:
					s._put("co_tomate", Scenery.xf(Vector3(x + q * sd * 0.9, y, zq + q * 1.1), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.45, 0.6)))
			else:
				s._put("co_especias", Scenery.xf(Vector3(x, y, zq), sd * PI * 0.5, Vector3.ONE * 0.55))
		z -= s.r.randf_range(6.0, 9.0)


static func _cocina_props(s: Scenery) -> void:
	_ty(s, "co_tacos", func() -> Mesh: return _knife_block_mesh())
	_ty(s, "co_huevera", func() -> Mesh: return _eggbox_mesh())
	_ty(s, "co_zanahoria", func() -> Mesh: return _carrot_mesh())
	_ty(s, "co_pimientoR", func() -> Mesh: return _pepper_mesh(Color("#D8241E")))
	_ty(s, "co_pimientoV", func() -> Mesh: return _pepper_mesh(Color("#3FAF2E")))
	_ty(s, "co_pimientoA", func() -> Mesh: return _pepper_mesh(Color("#F2C21A")))
	_ty(s, "co_cuchara", func() -> Mesh: return _spoon_mesh(), true, NEAR)
	_ty(s, "co_rodillo", func() -> Mesh: return _rolling_pin_mesh(), true, NEAR)
	_ty(s, "co_varillas", func() -> Mesh: return _whisk_mesh(), true, NEAR)
	_ty(s, "co_tetera", func() -> Mesh: return _kettle_mesh())
	_ty(s, "co_harina", func() -> Mesh: return _flour_mesh())
	_ty(s, "co_aceite", func() -> Mesh: return _oil_mesh())
	_ty(s, "co_batidora", func() -> Mesh: return _blender_mesh())
	_ty(s, "co_rollo", func() -> Mesh: return _towel_roll_mesh())
	_ty(s, "co_ollaG", func() -> Mesh: return _pot_mesh(Color("#F2C21A"), false))
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(10.5, 16.0)
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.14:
			s._put("co_tacos", Scenery.xf(Vector3(x, LOW, zq), -sd * 0.6 + s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.4))
		elif pick < 0.28:
			s._put("co_huevera", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.4))
		elif pick < 0.42:
			s._put("co_zanahoria", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
			s._put("co_zanahoria", Scenery.xf(Vector3(x + 1.2, LOW, zq + 1.0), yaw + 0.5, Vector3.ONE * 1.1))
		elif pick < 0.56:
			s._put(["co_pimientoR", "co_pimientoV", "co_pimientoA"][s.r.randi() % 3], Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.5))
		elif pick < 0.66:
			s._put("co_cuchara", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
		elif pick < 0.74:
			s._put("co_rodillo", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
		elif pick < 0.82:
			s._put("co_varillas", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
		elif pick < 0.92:
			s._put("co_ollaG", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
		else:
			s._put("co_harina", Scenery.xf(Vector3(x, LOW, zq), -sd * 0.5, Vector3.ONE * 1.3))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			var x2: float = sd * s.r.randf_range(20.0, 27.0)
			if pick2 < 0.25:
				s._put("co_tetera", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
			elif pick2 < 0.45:
				s._put("co_aceite", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.6))
			elif pick2 < 0.65:
				s._put("co_batidora", Scenery.xf(Vector3(x2, LOW, zq), -sd * 0.5, Vector3.ONE * 1.5))
			elif pick2 < 0.82:
				s._put("co_rollo", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.6))
			else:
				s._put("co_harina", Scenery.xf(Vector3(x2, LOW, zq), -sd * 0.5, Vector3.ONE * 2.0))
		z -= s.r.randf_range(12.0, 17.0)


## Fondo de la cocina: armarios bajos con encimera, azulejo blanco, armarios altos, estantes con
## tarros, láminas, y al fondo la nevera, el horno con su campana y la ventana
static func _cocina_paredes(s: Scenery) -> void:
	var total: float = s.total
	RinconesOficios._room(s, Scenery.tex("cocina_madera", 1.0 / 8.0, 0.45), Scenery.tex("cocina_azulejo", 1.0 / 12.0, 0.2, Color.WHITE, 1.0),
		Scenery.tex("cocina_marmol", 1.0 / 10.0, 0.15), 11.0)
	s._type("co_marco", Scenery.cached("co_marco", func() -> Mesh: return RinconesOficios._frame_mesh(5.4, 7.8, Color("#B07A44"))), null, false)
	for i in 4:
		var rc: Rect2 = RinconesOficios.cell(i, 4, 1)
		s._type("co_lamina%d" % i, Scenery.cached("co_lamina%d" % i, func() -> Mesh: return RinconesOficios.quad(4.8, 7.2, rc)), RinconesOficios.sheet_mat("cocina_laminas", 0.15), false)
	RinconesOficios._wall_frames(s, "co_marco", "co_lamina", 4, 14.0, 18.0)
	# armarios altos con puertas de cristal y tarros dentro, a lo largo de las paredes
	_ty(s, "co_alto", func() -> Mesh: return _upper_cabinet_mesh(), false, MID)
	var z: float = 0.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("co_alto", Scenery.xf(Vector3(sd * (WALL_X - 2.0), LOW + 30.0, z + (0.0 if sd < 0 else 9.0)), -sd * PI * 0.5))
		z -= 18.0
	# al fondo: nevera con imanes, horno con fogones y campana, ventana con cortinas
	var back: float = -total - 50.8
	_solo(s, _fridge_mesh(), Vector3(-34.0, LOW, back + 6.0), 0.0, 1.0, false)
	_solo(s, _oven_mesh(), Vector3(6.0, LOW, back + 5.0), 0.0, 1.0, false)
	_solo(s, _window_mesh(), Vector3(46.0, LOW + 30.0, back), 0.0, 1.0, false)


static func _upper_cabinet_mesh() -> ArrayMesh:
	var wood := Color("#82A88E")
	var p: Array = [T(bx(16.0, 12.0, 4.0), Vector3(0, 0, -1.6), wood, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 2:
		var x: float = -4.0 + q * 8.0
		p.append(T(bx(7.4, 11.0, 0.3), Vector3(x, 0, 0.5), wood.darkened(0.08), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(6.0, 9.4, 0.32), Vector3(x, 0, 0.52), Color("#D6ECF2"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(T(bx(0.3, 1.6, 0.3), Vector3(x + (3.0 if q == 0 else -3.0), -4.0, 0.8), CHROME))
		# tarros detrás del cristal
		for k in 3:
			var jc: Color = [Color("#F2C21A"), Color("#C8321E"), Color("#6E8E2E"), Color("#F4E2C4")][(q + k) % 4]
			p.append(T(cyl(0.8, 2.6, 12), Vector3(x - 2.0 + k * 2.0, -2.6, -0.4), jc, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
			p.append(T(cyl(0.9, 0.5, 12), Vector3(x - 2.0 + k * 2.0, -1.1, -0.4), RED if k == 1 else WHITE))
			p.append(T(cyl(0.7, 2.0, 12), Vector3(x - 2.0 + k * 2.0, 2.4, -0.4), [Color("#FFFFFF"), Color("#8E5A2A"), Color("#FF9A3A")][k], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(7.0, 0.3, 3.0), Vector3(x, 0.6, -0.6), WHITE))
	return toy(p)


static func _fridge_mesh() -> ArrayMesh:
	var body := Color("#8FD6E8")
	var p: Array = [T(bx(26.0, 66.0, 16.0), Vector3(0, 33.0, 0), body),
		T(bx(26.2, 0.6, 16.2), Vector3(0, 44.0, 0.1), body.darkened(0.2)),
		T(bx(1.2, 10.0, 1.2), Vector3(10.5, 50.0, 8.4), CHROME),
		T(bx(1.2, 14.0, 1.2), Vector3(10.5, 30.0, 8.4), CHROME)]
	# imanes y dibujos pegados
	var mags := [RED, Color("#F2C21A"), Color("#3FBF3F"), Color("#2F6ED8"), Color("#FF7AA8")]
	for q in 9:
		var at := Vector3(-9.0 + (q % 3) * 7.0 + sin(q) * 1.5, 20.0 + (q / 3) * 12.0 + cos(q * 2.0) * 2.0, 8.1)
		p.append(T(bx(5.0, 6.0, 0.1), at, [WHITE, Color("#FFF4C4"), Color("#DDF2FF")][q % 3], Vector3.ONE, Vector3(0, 0, sin(q * 3.0) * 10.0), MeshKit.MATTE))
		p.append(E(at + Vector3(0, 2.6, 0.2), Vector3(0.9, 0.9, 0.5), mags[q % 5], Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(T(bx(3.4, 0.25, 0.05), at + Vector3(0, 0.6, 0.06), Color("#5A6070"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(2.4, 0.25, 0.05), at + Vector3(-0.4, -0.6, 0.06), Color("#5A6070"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return toy(p)


static func _oven_mesh() -> ArrayMesh:
	var p: Array = [T(bx(34.0, 18.0, 14.0), Vector3(0, 9.0, 0), WHITE),
		T(bx(26.0, 10.0, 0.4), Vector3(0, 8.0, 7.1), IRON),
		T(bx(20.0, 6.0, 0.42), Vector3(0, 8.6, 7.15), Color("#FF8A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(bx(24.0, 0.8, 1.2), Vector3(0, 14.2, 7.6), CHROME),
		T(bx(34.0, 1.0, 14.0), Vector3(0, 18.5, 0), Color("#2A2A30"))]
	for q in 4:
		p.append(T(cyl(0.7, 0.8, 12), Vector3(-12.0 + q * 2.2, 16.0, 7.3), INK, Vector3.ONE, Vector3(90, 0, 0)))
	# fogones encendidos arriba
	for q in 4:
		var at := Vector3(-9.0 + (q % 2) * 18.0, 19.1, -3.0 + (q / 2) * 6.0)
		p.append(T(cyl(2.4, 0.3, 20), at, IRON))
		for k in 12:
			var a: float = k * TAU / 12.0
			p.append(MeshKit.cone(at + Vector3(cos(a) * 1.3, 0.6, sin(a) * 1.3), 0.2, 0.9, Color("#3A8CFF"), Vector3.ZERO, MeshKit.GLOW))
	# campana extractora
	p.append(T(cyl(10.0, 14.0, 4, 3.0), Vector3(0, 42.0, -1.0), STEEL, Vector3(1.4, 1, 0.7), Vector3(0, 45, 0)))
	p.append(T(bx(8.0, 30.0, 6.0), Vector3(0, 63.0, -3.0), STEEL))
	return toy(p)


static func _window_mesh() -> ArrayMesh:
	var p: Array = [T(bx(34.0, 26.0, 0.6), Vector3(0, 0, 0.2), WHITE),
		T(bx(30.0, 22.0, 0.7), Vector3(0, 0, 0.25), Color("#9ED8FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(bx(1.0, 22.0, 0.9), Vector3(0, 0, 0.4), WHITE),
		T(bx(30.0, 1.0, 0.9), Vector3(0, 0, 0.4), WHITE),
		T(bx(36.0, 1.2, 3.0), Vector3(0, -13.4, 1.4), WHITE)]
	for sd in [-1.0, 1.0]:
		for k in 5:
			p.append(T(bx(3.0, 28.0, 1.0), Vector3(sd * (15.0 + k * 1.2), -1.0, 1.0 + (k % 2) * 0.6), [Color("#E2242F"), WHITE][k % 2], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# macetas de hierbas en el alféizar
	for q in 3:
		p.append(T(cyl(1.6, 2.6, 14, 2.0), Vector3(-8.0 + q * 8.0, -11.5, 1.8), Color("#C8673E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		for k in 5:
			p.append(E(Vector3(-8.0 + q * 8.0 + sin(k * 2.3) * 1.0, -9.2 + k * 0.3, 1.8 + cos(k * 2.3) * 0.8), Vector3(0.9, 0.6, 0.9), Color("#4AAE3A"), Vector3.ZERO, MeshKit.MATTE, 10))
	return toy(p)


# ============================================================ FERIA NOCTURNA

static func feria(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("feria_cesped", 1.0 / 14.0, 0.95, Color.WHITE, 1.0), 420.0)
	RinconesOficios._deck(s, "feria_tablas", 0.75, Scenery.tex("feria_madera", 1.0 / 7.0, 0.6), Scenery.flat_mat(GOLD, 0.3))
	# postes con guirnaldas de bombillas de colores a los dos lados de la pasarela
	_ty(s, "fe_poste", func() -> Mesh: return _post_mesh(), false, MID)
	_ty(s, "fe_guirnalda", func() -> Mesh: return _garland_mesh(12.0, 11), false, MID)
	EscenasNuevas._along(s, 12.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("fe_poste", Scenery.xf(Vector3(sd * (HALF + 1.1), LOW, z), 0.0))
			s._put("fe_guirnalda", Scenery.xf(Vector3(sd * (HALF + 1.1), 5.2, z - 6.0), 0.0)), 20.0)
	# guirnaldas que cruzan por encima de la pasarela cada 24 m (alto, para no tapar)
	_ty(s, "fe_cruce", func() -> Mesh: return _garland_cross_mesh(), false, MID)
	EscenasNuevas._along(s, 24.0, func(z: float) -> void:
		s._put("fe_cruce", Scenery.xf(Vector3(0, 5.2, z), 0.0)), 8.0)
	_feria_props(s)
	_feria_grandes(s)


static func _post_mesh() -> ArrayMesh:
	return toy([T(cyl(0.16, 12.6, 10), Vector3(0, 6.3, 0), Color("#E8344E")),
		T(cyl(0.3, 0.4, 12), Vector3(0, 12.6, 0), GOLD),
		E(Vector3(0, 13.0, 0), Vector3(0.3, 0.3, 0.3), Color("#FFE89A"), Vector3.ZERO, MeshKit.GLOW, 10)])


## Guirnalda colgando entre dos postes (a lo largo de Z): cable en curva y bombillas de colores
static func _garland_mesh(length: float, n: int) -> ArrayMesh:
	var p: Array = []
	var prev := Vector3(0, 0, length * 0.5)
	for q in n + 1:
		var t: float = float(q) / float(n)
		var at := Vector3(0, -1.4 * 4.0 * t * (1.0 - t), length * 0.5 - t * length)
		if q > 0:
			p.append(rod(prev, at, 0.04, INK, MeshKit.MATTE))
		if q > 0 and q < n:
			p.append(E(at + Vector3(0, -0.28, 0), Vector3(0.2, 0.28, 0.2), BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
		prev = at
	return toy(p)


static func _garland_cross_mesh() -> ArrayMesh:
	var p: Array = []
	var w: float = HALF * 2 + 2.2
	var n: int = 9
	var prev := Vector3(-w * 0.5, 0, 0)
	for q in n + 1:
		var t: float = float(q) / float(n)
		var at := Vector3(-w * 0.5 + t * w, 3.0 - 1.2 * 4.0 * t * (1.0 - t) + 1.2, 0)
		at.y = 1.2 - 1.2 * 4.0 * t * (1.0 - t) + 1.4
		if q > 0:
			p.append(rod(prev, at, 0.04, INK, MeshKit.MATTE))
		if q > 0 and q < n:
			p.append(E(at + Vector3(0, -0.28, 0), Vector3(0.2, 0.28, 0.2), BULBS[(q + 2) % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
			# banderín triangular
			p.append(T(cyl(0.45, 0.04, 3), at + Vector3(0, -0.6, 0.0), BULBS[(q + 1) % BULBS.size()].darkened(0.1), Vector3(1, 1, 1.6), Vector3(90, 0, 0), MeshKit.MATTE))
		prev = at
	return toy(p)


## Caseta de algodón de azúcar: mostrador rosa, toldo a rayas, nubes de algodón en palos
static func _cotton_stand_mesh() -> ArrayMesh:
	var pink := Color("#FF8AC4")
	var p: Array = [T(bx(7.0, 4.2, 4.0), Vector3(0, 2.1, 0), pink),
		T(bx(7.4, 0.4, 4.4), Vector3(0, 4.3, 0), WHITE)]
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.18, 6.5, 8), Vector3(sd * 3.3, 7.6, -1.6), WHITE))
		p.append(T(cyl(0.18, 6.5, 8), Vector3(sd * 3.3, 7.6, 1.8), WHITE))
	for q in 7:
		p.append(T(bx(1.1, 0.3, 5.6), Vector3(-3.3 + q * 1.1, 11.1, 0.4), [pink, WHITE][q % 2], Vector3.ONE, Vector3(-14, 0, 0), MeshKit.MATTE))
		p.append(T(cyl(0.55, 0.3, 3), Vector3(-3.3 + q * 1.1, 10.3, 3.3), [pink, WHITE][q % 2], Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	# máquina de algodón (cuba) y palos con nubes
	p.append(T(cyl(1.4, 1.2, 20), Vector3(1.6, 5.0, 0), CHROME))
	p.append(E(Vector3(1.6, 5.9, 0), Vector3(1.3, 0.7, 1.3), Color("#FFC6E2"), Vector3.ZERO, MeshKit.COTTON, 14))
	for q in 4:
		var at := Vector3(-2.6 + q * 0.9, 5.0, 1.4 - (q % 2) * 0.6)
		p.append(T(cyl(0.06, 2.4, 6), at + Vector3(0, 1.0, 0), WHITE))
		p.append(E(at + Vector3(0, 2.6, 0), Vector3(0.8, 0.9, 0.8), [Color("#FFB3DA"), Color("#B3E0FF"), Color("#FFF0B3")][q % 3], Vector3.ZERO, MeshKit.COTTON, 14))
	# bombillas en el borde del toldo
	for q in 8:
		p.append(E(Vector3(-3.5 + q * 1.0, 9.9, 3.5), Vector3.ONE * 0.18, BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
	return toy(p)


## Caseta de tiro: mostrador azul, fondo con dianas, patitos en fila y peluches de premio colgados
static func _shooting_mesh() -> ArrayMesh:
	var blue := Color("#2D4FB8")
	var p: Array = [T(bx(9.0, 3.6, 2.4), Vector3(0, 1.8, 1.6), blue),
		T(bx(9.4, 0.4, 2.8), Vector3(0, 3.7, 1.6), GOLD),
		T(bx(9.0, 10.0, 0.4), Vector3(0, 5.0, -2.2), Color("#1E2A5E")),
		T(bx(9.6, 1.8, 6.0), Vector3(0, 10.6, 0), RED, Vector3.ONE, Vector3(-10, 0, 0))]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.5, 10.0, 0.5), Vector3(sd * 4.5, 5.0, 2.6), GOLD))
	for q in 3:
		var at := Vector3(-3.0 + q * 3.0, 6.5, -1.95)
		for k in 4:
			p.append(T(cyl(1.1 - k * 0.27, 0.05 + k * 0.02, 20), at, [WHITE, RED, WHITE, RED][k], Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	for q in 6:
		var at2 := Vector3(-3.6 + q * 1.45, 4.2, -1.6)
		p.append(E(at2, Vector3(0.45, 0.4, 0.35), Color("#FFD23F"), Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(E(at2 + Vector3(0.25, 0.45, 0), Vector3(0.24, 0.24, 0.24), Color("#FFD23F"), Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(MeshKit.cone(at2 + Vector3(0.5, 0.45, 0), 0.1, 0.25, Color("#FF8A2A"), Vector3(0, 0, -90), MeshKit.PLASTIC))
	# peluches de premio colgando del techo (ositos de colores)
	for q in 4:
		var c: Color = [Color("#FF8AC4"), Color("#7AE0FF"), Color("#B6FF7A"), Color("#FFB45A")][q]
		var at3 := Vector3(-3.4 + q * 2.3, 8.6, 2.2)
		p.append(E(at3, Vector3(0.6, 0.7, 0.5), c, Vector3.ZERO, MeshKit.PLUSH, 12))
		p.append(E(at3 + Vector3(0, 0.95, 0), Vector3(0.5, 0.45, 0.45), c, Vector3.ZERO, MeshKit.PLUSH, 12))
		for sd2 in [-1.0, 1.0]:
			p.append(E(at3 + Vector3(sd2 * 0.38, 1.35, 0), Vector3.ONE * 0.18, c, Vector3.ZERO, MeshKit.PLUSH, 8))
	for q in 10:
		p.append(E(Vector3(-4.3 + q * 0.95, 11.4, 3.0), Vector3.ONE * 0.18, BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
	return toy(p)


## Racimo de globos atados a un peso
static func _balloons_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.5, 0.6, 10), Vector3(0, 0.3, 0), GOLD)]
	var cols := [Color("#FF5F6E"), Color("#FFD23F"), Color("#5FC8FF"), Color("#8AE05A"), Color("#C78AFF")]
	for q in 5:
		var a: float = q * TAU / 5.0
		var top := Vector3(cos(a) * 1.2, 8.0 + (q % 2) * 1.2, sin(a) * 1.2)
		p.append(rod(Vector3(0, 0.6, 0), top - Vector3(0, 1.1, 0), 0.03, WHITE, MeshKit.MATTE))
		p.append(E(top, Vector3(0.9, 1.1, 0.9), cols[q], Vector3.ZERO, MeshKit.PLASTIC, 16))
		p.append(MeshKit.cone(top - Vector3(0, 1.1, 0), 0.15, 0.3, cols[q], Vector3(180, 0, 0), MeshKit.PLASTIC))
	return toy(p)


## Martillo de fuerza: torre con la escala de colores, campana arriba y el mazo apoyado
static func _striker_mesh() -> ArrayMesh:
	var p: Array = [T(bx(2.4, 0.8, 2.4), Vector3(0, 0.4, 0), RED),
		T(bx(1.2, 16.0, 0.6), Vector3(0, 8.4, 0), WHITE)]
	for q in 7:
		p.append(T(bx(1.3, 2.0, 0.1), Vector3(0, 1.8 + q * 2.1, 0.33), [Color("#3FBF3F"), Color("#8AD83A"), Color("#D8D83A"), Color("#FFB03A"), Color("#FF7A2A"), Color("#FF3A2A"), Color("#D81E5A")][q], Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	p.append(E(Vector3(0, 17.0, 0.2), Vector3(1.2, 1.0, 1.2), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 16))
	p.append(T(cyl(0.12, 7.0, 8), Vector3(2.4, 3.4, 0.5), Color("#C9935A"), Vector3.ONE, Vector3(0, 0, 16), MeshKit.MATTE))
	p.append(T(cyl(0.7, 2.2, 14), Vector3(1.4, 6.8, 0.5), RED, Vector3.ONE, Vector3(0, 0, 106)))
	return toy(p)


## Tómbola de patitos: piscina redonda con agua y patitos de goma
static func _ducks_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(3.6, 1.6, 28), Vector3(0, 0.8, 0), Color("#2FB89A")),
		T(cyl(3.2, 1.62, 28), Vector3(0, 0.82, 0), Color("#5FD8FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(cyl(3.75, 0.3, 28), Vector3(0, 1.65, 0), WHITE)]
	for q in 7:
		var a: float = q * TAU / 7.0
		var at := Vector3(cos(a) * 2.2, 1.85, sin(a) * 2.2)
		p.append(E(at, Vector3(0.5, 0.4, 0.4), Color("#FFD23F"), Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 10))
		p.append(E(at + Vector3(0, 0.45, 0).rotated(Vector3.UP, a), Vector3(0.28, 0.28, 0.28), Color("#FFD23F"), Vector3.ZERO, MeshKit.PLASTIC, 10))
	return toy(p)


## Caja de palomitas y algodones tirados por el césped
static func _ticket_mesh() -> ArrayMesh:
	return toy([T(bx(2.0, 0.04, 1.0), Vector3.ZERO, Color("#FF5F6E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.3, 0.05, 0.9), Vector3(0.6, 0.0, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


static func _feria_props(s: Scenery) -> void:
	_ty(s, "fe_algodon", func() -> Mesh: return _cotton_stand_mesh())
	_ty(s, "fe_tiro", func() -> Mesh: return _shooting_mesh(), true, MID)
	_ty(s, "fe_globos", func() -> Mesh: return _balloons_mesh())
	_ty(s, "fe_martillo", func() -> Mesh: return _striker_mesh())
	_ty(s, "fe_patos", func() -> Mesh: return _ducks_mesh())
	_ty(s, "fe_entrada", func() -> Mesh: return _ticket_mesh(), false, NEAR)
	for i in 4:
		var rc := Rect2(float(i) * 0.25 + 0.002, 0.004, 0.246, 0.992)
		s._type("fe_cartel%d" % i, Scenery.cached("fe_cartel%d" % i, func() -> Mesh: return RinconesOficios.quad(7.2, 4.8, rc)), RinconesOficios.sheet_mat("feria_carteles", 0.55), false)
	_ty(s, "fe_caballete", func() -> Mesh: return toy([
		T(bx(0.4, 9.0, 0.4), Vector3(-3.0, 4.5, -0.3), Color("#E8344E")), T(bx(0.4, 9.0, 0.4), Vector3(3.0, 4.5, -0.3), Color("#E8344E")),
		T(bx(7.8, 5.4, 0.3), Vector3(0, 6.2, -0.5), Color("#2A1A12"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]))
	var ci := [s.r.randi() % 4]
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(10.0, 15.0)
		var face: float = -sd * PI * 0.5 + PI
		if pick < 0.2:
			s._put("fe_algodon", Scenery.xf(Vector3(x - sd * 1.0, LOW, zq), -sd * PI * 0.5, Vector3.ONE * 1.3))
		elif pick < 0.4:
			s._put("fe_tiro", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5, Vector3.ONE * 1.25))
		elif pick < 0.55:
			s._put("fe_globos", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.6)))
		elif pick < 0.68:
			s._put("fe_caballete", Scenery.xf(Vector3(x, LOW, zq), face + PI))
			s._put("fe_cartel%d" % (ci[0] % 4), Scenery.xf(Vector3(x, LOW + 3.8, zq) + Vector3(0, 0, -0.68).rotated(Vector3.UP, face + PI), face + PI))
			ci[0] += 1
		elif pick < 0.8:
			s._put("fe_martillo", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5, Vector3.ONE * 1.2))
		elif pick < 0.92:
			s._put("fe_patos", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		else:
			for q in 4:
				s._put("fe_entrada", Scenery.xf(Vector3(x + s.r.randf_range(-2, 2), LOW + 0.03, zq + s.r.randf_range(-2, 2)), s.r.randf_range(0, TAU), Vector3.ONE * 1.4))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)


## Noria (40 m) y tiovivo que giran, carpas de circo y farolas, en la fila de atrás
static func _feria_grandes(s: Scenery) -> void:
	var total: float = s.total
	var wheel: Mesh = Scenery.cached("fe_noria_rueda", func() -> Mesh: return _wheel_mesh())
	var legs: Mesh = Scenery.cached("fe_noria_pie", func() -> Mesh: return _wheel_legs_mesh())
	var car: Mesh = Scenery.cached("fe_tiovivo", func() -> Mesh: return _carousel_mesh())
	var roof: Mesh = Scenery.cached("fe_carpa", func() -> Mesh: return _tent_mesh())
	var z: float = -10.0
	var k: int = 0
	while z > -total - 20.0:
		var sd: float = -1.0 if k % 2 == 0 else 1.0
		var kind: int = k % 3
		var x: float = sd * s.r.randf_range(25.0, 30.0)
		if kind == 0:
			var base := Vector3(x, LOW, z)
			_solo(s, legs, base, PI * 0.5)
			var rw := _solo(s, wheel, base + Vector3(0, 22.0, 0), PI * 0.5)
			var holder := Node3D.new()
			rw.get_parent().add_child(holder)
			holder.position = rw.position
			holder.rotation.y = PI * 0.5
			rw.reparent(holder)
			rw.position = Vector3.ZERO
			rw.rotation = Vector3.ZERO
			_spin(rw, "z", 40.0)
		elif kind == 1:
			var c := _solo(s, car, Vector3(x, LOW, z), 0.0, 1.0)
			_spin(c, "y", -14.0)
		else:
			_solo(s, roof, Vector3(x - sd * 2.0, LOW, z), s.r.randf_range(0, TAU), 1.0)
		# al otro lado, una carpa pequeña o farola para equilibrar
		_solo(s, roof, Vector3(-sd * s.r.randf_range(26.0, 31.0), LOW, z - 22.0), s.r.randf_range(0, TAU), 0.7)
		z -= s.r.randf_range(38.0, 50.0)
		k += 1
	# al fondo, una noria enorme
	var back := Vector3(0, LOW, -total - 60.0)
	_solo(s, legs, back, 0.0, 1.8)
	var big := _solo(s, wheel, back + Vector3(0, 22.0 * 1.8, 0), 0.0, 1.8)
	_spin(big, "z", 60.0)


## Rueda de la noria (en el plano XY): aros, radios, cestas de colores y bombillas
static func _wheel_mesh() -> ArrayMesh:
	var p: Array = []
	var R: float = 18.0
	var n: int = 12
	for q in 32:
		var a: float = q * TAU / 32.0
		var a2: float = (q + 1) * TAU / 32.0
		for zz in [-1.2, 1.2]:
			p.append(rod(Vector3(cos(a) * R, sin(a) * R, zz), Vector3(cos(a2) * R, sin(a2) * R, zz), 0.22, WHITE, MeshKit.PLASTIC))
		p.append(E(Vector3(cos(a) * R, sin(a) * R, 1.5), Vector3.ONE * 0.35, BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
	for q in n:
		var a3: float = q * TAU / float(n)
		var rim := Vector3(cos(a3) * R, sin(a3) * R, 0)
		for zz2 in [-1.2, 1.2]:
			p.append(rod(Vector3(0, 0, zz2), rim + Vector3(0, 0, zz2), 0.14, Color("#E8344E"), MeshKit.PLASTIC))
		# cesta colgando (el centro de la cesta queda debajo del aro)
		var cc: Color = [Color("#FF5F6E"), Color("#FFD23F"), Color("#5FC8FF"), Color("#8AE05A")][q % 4]
		p.append(T(bx(2.6, 2.0, 2.6), rim + Vector3(0, -2.0, 0), cc))
		p.append(T(bx(3.0, 0.3, 3.0), rim + Vector3(0, -0.8, 0), WHITE))
		p.append(E(rim + Vector3(0, -0.4, 0), Vector3.ONE * 0.3, BULBS[(q + 1) % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
	p.append(T(cyl(1.6, 3.4, 18), Vector3.ZERO, GOLD, Vector3.ONE, Vector3(90, 0, 0)))
	p.append(E(Vector3(0, 0, 1.8), Vector3(1.2, 1.2, 0.4), Color("#FFE89A"), Vector3.ZERO, MeshKit.GLOW, 14))
	return toy(p)


static func _wheel_legs_mesh() -> ArrayMesh:
	var p: Array = []
	for zz in [-2.6, 2.6]:
		p.append(rod(Vector3(-11.0, 0, zz), Vector3(0, 22.0, zz * 0.6), 0.5, STEEL, MeshKit.PLASTIC))
		p.append(rod(Vector3(11.0, 0, zz), Vector3(0, 22.0, zz * 0.6), 0.5, STEEL, MeshKit.PLASTIC))
		p.append(rod(Vector3(-6.0, 11.0, zz * 0.8), Vector3(6.0, 11.0, zz * 0.8), 0.3, STEEL, MeshKit.PLASTIC))
	p.append(T(bx(8.0, 1.6, 6.0), Vector3(0, 0.8, 4.0), Color("#2D4FB8")))
	p.append(T(bx(3.0, 3.0, 3.0), Vector3(0, 1.5, 7.0), Color("#FF5F6E")))
	return toy(p)


## Tiovivo: plataforma, barras doradas con caballitos de colores, techo a rayas con bombillas
static func _carousel_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(9.0, 1.2, 32), Vector3(0, 0.6, 0), Color("#C9963A")),
		T(cyl(9.2, 0.3, 32), Vector3(0, 1.3, 0), RED),
		T(cyl(1.6, 12.0, 18), Vector3(0, 7.0, 0), Color("#FF8AC4")),
		T(cyl(9.6, 1.0, 32), Vector3(0, 12.6, 0), GOLD)]
	for q in 16:
		var a: float = q * TAU / 16.0
		p.append(T(bx(3.6, 0.4, 0.2), Vector3(cos(a) * 9.5, 11.9, sin(a) * 9.5), [RED, WHITE][q % 2], Vector3.ONE, Vector3(0, -rad_to_deg(a) + 90, 0), MeshKit.MATTE))
		p.append(E(Vector3(cos(a) * 9.6, 12.6, sin(a) * 9.6), Vector3.ONE * 0.3, BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
		# techo cónico a gajos
		p.append(T(cyl(1.85, 6.0, 3, 0.0), Vector3(cos(a) * 4.8, 15.5, sin(a) * 4.8), [RED, WHITE][q % 2], Vector3(1, 1, 0.3), Vector3(sin(a) * 0 - 0, -rad_to_deg(a) + 90, 0) + Vector3(0, 0, 0), MeshKit.MATTE))
	p.append(MeshKit.cone(Vector3(0, 15.5, 0), 10.0, 6.0, RED, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(0, 18.8, 0), Vector3.ONE * 0.8, GOLD, Vector3.ZERO, MeshKit.PLASTIC, 12))
	for q in 8:
		var a2: float = q * TAU / 8.0 + 0.2
		var at := Vector3(cos(a2) * 6.5, 0, sin(a2) * 6.5)
		var hc: Color = [WHITE, Color("#FFD23F"), Color("#5FC8FF"), Color("#FF8AC4")][q % 4]
		var yaw: float = -rad_to_deg(a2)
		p.append(T(cyl(0.12, 11.0, 8), at + Vector3(0, 6.8, 0), GOLD))
		var hy: float = 4.0 + (q % 2) * 1.2
		p.append(E(at + Vector3(0, hy, 0), Vector3(0.7, 0.75, 1.6), hc, Vector3(0, yaw, 0), MeshKit.PLASTIC, 14))
		var fwd := Vector3(-sin(a2), 0, cos(a2))
		p.append(E(at + Vector3(0, hy + 1.1, 0) + fwd * 1.5, Vector3(0.45, 0.8, 0.55), hc, Vector3(30, yaw, 0), MeshKit.PLASTIC, 12))
		p.append(E(at + Vector3(0, hy + 1.5, 0) + fwd * 1.1, Vector3(0.2, 0.6, 0.4), [RED, Color("#2D4FB8")][q % 2], Vector3(20, yaw, 0), MeshKit.MATTE, 8))
		for k in 4:
			var lx: float = -0.4 if k % 2 == 0 else 0.4
			var lz: float = -1.0 if k < 2 else 1.0
			var off: Vector3 = fwd * lz + fwd.cross(Vector3.UP) * lx
			p.append(rod(at + Vector3(0, hy - 0.4, 0) + off, at + Vector3(0, hy - 2.0, 0) + off * 1.2, 0.14, hc, MeshKit.PLASTIC))
		p.append(E(at + Vector3(0, hy + 0.55, 0), Vector3(0.6, 0.18, 0.7), Color("#E8344E"), Vector3(0, yaw, 0), MeshKit.PLASTIC, 10))
	return toy(p)


## Carpa de circo a rayas con banderita y bombillas en el borde
static func _tent_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 12:
		var a: float = q * TAU / 12.0
		p.append(T(bx(5.2, 9.0, 0.3), Vector3(cos(a) * 9.6, 4.5, sin(a) * 9.6), [RED, Color("#FFF4E2")][q % 2], Vector3.ONE, Vector3(0, -rad_to_deg(a) + 90, 0), MeshKit.MATTE))
		p.append(E(Vector3(cos(a) * 10.0, 9.2, sin(a) * 10.0), Vector3.ONE * 0.35, BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 6))
	for q in 12:
		var a2: float = (q + 0.5) * TAU / 12.0
		p.append(T(cyl(2.6, 8.0, 3, 0.0), Vector3(cos(a2) * 5.0, 12.4, sin(a2) * 5.0), [Color("#FFF4E2"), RED][q % 2], Vector3(1, 1, 0.25), Vector3(0, -rad_to_deg(a2) + 90, 0), MeshKit.MATTE))
	p.append(MeshKit.cone(Vector3(0, 12.6, 0), 10.2, 8.0, RED, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(0.15, 4.0, 8), Vector3(0, 18.0, 0), GOLD))
	p.append(T(bx(2.0, 1.2, 0.06), Vector3(1.0, 19.3, 0), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# entrada oscura con las cortinas recogidas
	p.append(T(bx(4.0, 7.0, 0.4), Vector3(0, 3.5, 9.8), Color("#2A1018"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return toy(p)


# ============================================================ CASA ENCANTADA

static func encantada(s: Scenery) -> void:
	var total: float = s.total
	s._ground(Scenery.tex("encantada_tablas", 1.0 / 14.0, 0.7, Color.WHITE, 1.0), 420.0)
	RinconesOficios._deck(s, "encantada_alfombra", 0.95, Scenery.tex("encantada_boiserie", 1.0 / 7.0, 0.55), Scenery.flat_mat(Color("#2A160C"), 0.5))
	# balaustrada de madera torneada a los dos lados de la alfombra (barandilla del pasillo)
	_ty(s, "en_balaustre", func() -> Mesh: return _baluster_mesh(), false, NEAR)
	EscenasNuevas._along(s, 6.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("en_balaustre", Scenery.xf(Vector3(sd * (HALF + 0.85), -0.4, z), 0.0)), 26.0)
	_encantada_props(s)
	_encantada_paredes(s)


static func _baluster_mesh() -> ArrayMesh:
	var wood := Color("#3A2418")
	var p: Array = [T(bx(0.6, 0.4, 6.0), Vector3(0, 3.0, 0), wood)]
	for q in 3:
		var z: float = -2.0 + q * 2.0
		p.append(T(cyl(0.14, 2.6, 10), Vector3(0, 1.6, z), wood))
		p.append(E(Vector3(0, 1.0, z), Vector3(0.22, 0.3, 0.22), wood.lightened(0.1), Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(0, 2.2, z), Vector3(0.2, 0.2, 0.2), wood.lightened(0.1), Vector3.ZERO, MeshKit.PLASTIC, 8))
	# telaraña entre dos barrotes de vez en cuando (hilos sueltos)
	p.append(rod(Vector3(0, 2.8, -2.0), Vector3(0, 1.6, -0.6), 0.015, Color(0.92, 0.92, 0.96), MeshKit.MATTE))
	return toy(p)


## Calabaza tallada con la cara que brilla por dentro (vela)
static func _jack_mesh(c: Color, mood: int) -> ArrayMesh:
	var p: Array = []
	for q in 8:
		var a: float = q * TAU / 8.0
		p.append(E(Vector3(cos(a) * 0.9, 1.6, sin(a) * 0.9), Vector3(1.3, 1.55, 1.3), c, Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 12))
	p.append(T(cyl(0.25, 1.0, 8, 0.18), Vector3(0.1, 3.4, 0), Color("#4A6A2A"), Vector3.ONE, Vector3(0, 0, -14), MeshKit.MATTE))
	var glow := Color("#FFB020")
	var fz: float = 2.15
	# ojos triangulares, nariz y boca con dientes
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.45, 0.2, 3), Vector3(sd * 0.75, 2.1, fz - 0.05), glow, Vector3(1, 1, 1), Vector3(90, 0, 180 if mood == 1 else 0), MeshKit.GLOW))
	p.append(T(cyl(0.22, 0.2, 3), Vector3(0, 1.55, fz + 0.02), glow, Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	p.append(E(Vector3(0, 0.95, fz - 0.15), Vector3(1.2, 0.35 if mood == 0 else 0.5, 0.18), glow, Vector3.ZERO, MeshKit.GLOW, 14))
	for q in 3:
		p.append(T(bx(0.25, 0.3, 0.3), Vector3(-0.6 + q * 0.6, 1.2, fz), c, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	return toy(p)


static func _candle_mesh(n: int) -> ArrayMesh:
	var p: Array = [T(cyl(1.0, 0.3, 14), Vector3(0, 0.15, 0), GOLD), T(cyl(0.15, 3.0, 8), Vector3(0, 1.8, 0), GOLD)]
	for q in n:
		var x: float = 0.0 if n == 1 else (-1.4 + q * 1.4)
		if n > 1:
			p.append(T(cyl(0.1, 1.5, 6), Vector3(x * 0.5, 3.2, 0), GOLD, Vector3.ONE, Vector3(0, 0, x * -25)))
		p.append(T(cyl(0.3, 0.2, 10), Vector3(x, 3.7, 0), GOLD))
		var h: float = 1.4 + 0.4 * sin(q * 2.0)
		p.append(T(cyl(0.22, h, 10), Vector3(x, 3.8 + h * 0.5, 0), Color("#F2EEDC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(E(Vector3(x + 0.18, 3.8 + h - 0.2, 0.1), Vector3(0.07, 0.3, 0.07), Color("#F2EEDC"), Vector3.ZERO, MeshKit.MATTE, 6))
		p.append(E(Vector3(x, 3.8 + h + 0.32, 0), Vector3(0.14, 0.3, 0.14), Color("#FFC43A"), Vector3.ZERO, MeshKit.GLOW, 8))
	return toy(p)


static func _cauldron_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 2.0, 0), Vector3(2.6, 2.1, 2.6), Color("#1E1E24"), Vector3.ZERO, MeshKit.PLASTIC, 22),
		T(cyl(2.3, 0.4, 24), Vector3(0, 3.9, 0), Color("#2A2A30")),
		T(cyl(2.1, 0.3, 24), Vector3(0, 3.85, 0), Color("#7CFF3A"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)]
	for q in 3:
		var a: float = q * TAU / 3.0
		p.append(T(cyl(0.25, 1.0, 8), Vector3(cos(a) * 1.8, 0.4, sin(a) * 1.8), Color("#1E1E24")))
	for q in 5:
		p.append(E(Vector3(sin(q * 2.1) * 1.0, 4.1 + (q % 2) * 0.2, cos(q * 2.1) * 1.0), Vector3.ONE * (0.25 + 0.1 * (q % 3)), Color("#B6FF3A"), Vector3.ZERO, MeshKit.GLOW, 8))
	for q in 3:
		p.append(E(Vector3(sin(q * 1.7) * 0.5, 5.0 + q * 1.1, 0.2), Vector3.ONE * (0.5 + q * 0.25), Color("#9CFF7A"), Vector3.ZERO, MeshKit.COTTON, 12))
	# leña encendida debajo
	for q in 3:
		p.append(T(cyl(0.25, 2.6, 8), Vector3(0, 0.25, 0), Color("#5A3A22"), Vector3.ONE, Vector3(90, q * 60, 0), MeshKit.MATTE))
	p.append(MeshKit.cone(Vector3(0, 0.6, 0), 0.6, 1.0, Color("#FF7A1A"), Vector3.ZERO, MeshKit.GLOW))
	return toy(p)


static func _tomb_mesh(round_top: bool) -> ArrayMesh:
	var stone := Color("#8A8E96")
	var p: Array = [T(bx(3.0, 3.6, 0.8), Vector3(0, 1.8, 0), stone, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(4.0, 0.6, 2.4), Vector3(0, 0.3, 0.6), Color("#5E7A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	if round_top:
		p.append(T(cyl(1.5, 0.8, 18), Vector3(0, 3.6, 0), stone, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	else:
		p.append(T(bx(0.6, 2.8, 0.82), Vector3(0, 4.4, 0), stone, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(2.2, 0.6, 0.82), Vector3(0, 4.8, 0), stone, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.8, 0.25, 0.1), Vector3(0, 2.6, 0.42), Color("#3A3E46"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.2, 0.25, 0.1), Vector3(0, 2.0, 0.42), Color("#3A3E46"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# mano de esqueleto que asoma de la tierra
	for q in 4:
		p.append(T(cyl(0.08, 0.7, 6), Vector3(-0.8 + q * 0.18, 0.9, 1.3), Color("#F2EAD0"), Vector3.ONE, Vector3(-10, 0, -15 + q * 10)))
	return toy(p)


static func _coffin_mesh() -> ArrayMesh:
	var wood := Color("#3A2418")
	return toy([T(cyl(2.0, 7.0, 6), Vector3(0, 0.7, 0), wood, Vector3(0.6, 1, 1.0), Vector3(90, 0, 0)),
		T(cyl(1.6, 6.5, 6), Vector3(0.6, 1.9, 0.6), wood.lightened(0.1), Vector3(0.6, 1, 0.18), Vector3(90, 0, 18)),
		T(bx(0.25, 0.25, 2.2), Vector3(0.6, 2.4, 0.2), GOLD, Vector3.ONE, Vector3(0, 0, 18)),
		T(bx(1.2, 0.25, 0.25), Vector3(0.6, 2.4, -0.3), GOLD, Vector3.ONE, Vector3(0, 0, 18)),
		E(Vector3(-0.2, 1.6, -1.0), Vector3(0.4, 0.4, 0.4), Color("#7CFF3A"), Vector3.ZERO, MeshKit.GLOW, 10)])


static func _witch_hat_mesh() -> ArrayMesh:
	return toy([T(cyl(2.6, 0.2, 24), Vector3(0, 0.1, 0), Color("#2A1A3A")),
		T(cyl(1.4, 4.2, 18, 0.05), Vector3(0.3, 2.2, 0), Color("#2A1A3A"), Vector3.ONE, Vector3(0, 0, -12)),
		T(cyl(1.45, 0.5, 18), Vector3(0.05, 0.5, 0), Color("#8A3AE0")),
		T(bx(0.6, 0.5, 0.1), Vector3(0.05, 0.5, 1.45), GOLD)])


static func _broom_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.18, 9.0, 8), Vector3(0, 0.3, 0), Color("#6E4A2A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE)]
	for q in 10:
		var a: float = q * TAU / 10.0
		p.append(T(cyl(0.12, 3.0, 5, 0.04), Vector3(cos(a) * 0.4, 0.3 + sin(a) * 0.4, 5.6), Color("#D8B060"), Vector3.ONE, Vector3(90 + sin(a) * 8, 0, cos(a) * 8), MeshKit.MATTE))
	p.append(T(cyl(0.5, 0.5, 10), Vector3(0, 0.3, 4.1), Color("#8A3A2A"), Vector3.ONE, Vector3(90, 0, 0)))
	return toy(p)


static func _skull_mesh() -> ArrayMesh:
	var bone := Color("#F2EAD0")
	return toy([E(Vector3(0, 1.2, 0), Vector3(1.0, 0.95, 1.1), bone, Vector3.ZERO, MeshKit.PLASTIC, 16),
		E(Vector3(0, 0.55, 0.45), Vector3(0.7, 0.4, 0.6), bone, Vector3.ZERO, MeshKit.PLASTIC, 12),
		E(Vector3(-0.38, 1.2, 0.88), Vector3(0.26, 0.28, 0.12), Color("#7CFF3A"), Vector3.ZERO, MeshKit.GLOW, 10),
		E(Vector3(0.38, 1.2, 0.88), Vector3(0.26, 0.28, 0.12), Color("#7CFF3A"), Vector3.ZERO, MeshKit.GLOW, 10),
		T(cyl(0.12, 0.1, 3), Vector3(0, 0.82, 1.02), INK, Vector3.ONE, Vector3(90, 0, 180))])


static func _spider_mesh() -> ArrayMesh:
	var c := Color("#1A1420")
	var p: Array = [E(Vector3(0, 0.8, -0.6), Vector3(1.1, 0.9, 1.3), c, Vector3.ZERO, MeshKit.PLUSH, 14),
		E(Vector3(0, 0.7, 0.7), Vector3(0.6, 0.5, 0.6), c, Vector3.ZERO, MeshKit.PLUSH, 12),
		E(Vector3(0, 1.25, -0.9), Vector3(0.5, 0.06, 0.5), Color("#D8243A"), Vector3(-20, 0, 0), MeshKit.MATTE, 10)]
	for q in 4:
		p.append(E(Vector3(-0.25 + (q % 2) * 0.5, 0.85 + (q / 2) * 0.15, 1.2), Vector3.ONE * 0.1, Color("#FF2E2E"), Vector3.ZERO, MeshKit.GLOW, 8))
	for sd in [-1.0, 1.0]:
		for q in 4:
			var z: float = 0.6 - q * 0.5
			var knee := Vector3(sd * 1.6, 1.6, z + 0.2)
			p.append(rod(Vector3(sd * 0.4, 0.8, z * 0.6 + 0.3), knee, 0.09, c, MeshKit.PLUSH, 6))
			p.append(rod(knee, Vector3(sd * 2.4, 0.0, z * 1.3), 0.08, c, MeshKit.PLUSH, 6))
	return toy(p)


static func _spellbook_mesh() -> ArrayMesh:
	return toy([T(bx(3.0, 0.8, 4.0), Vector3(0, 0.4, 0), Color("#4A1F5C"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(2.8, 0.7, 3.85), Vector3(0.1, 0.4, 0), Color("#F2E6C8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.0, 0.8, 4.0), Vector3(-0.3, 1.2, 0.2), Color("#2E5E34"), Vector3.ONE, Vector3(0, 12, 0), MeshKit.MATTE),
		E(Vector3(-0.3, 1.62, 0.2), Vector3(0.6, 0.06, 0.6), GOLD, Vector3.ZERO, MeshKit.GLOW, 10),
		T(bx(0.3, 0.1, 1.6), Vector3(0.4, 0.82, 2.2), Color("#D8243A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


static func _ghost_mesh() -> ArrayMesh:
	var w := Color("#EEF4FF")
	var p: Array = [E(Vector3(0, 4.0, 0), Vector3(1.6, 2.0, 1.4), w, Vector3.ZERO, MeshKit.COTTON, 12),
		T(cyl(1.55, 2.6, 18, 1.55), Vector3(0, 2.2, 0), w, Vector3(1, 1, 0.9), Vector3.ZERO, MeshKit.COTTON)]
	for q in 6:
		var a: float = q * TAU / 6.0
		p.append(MeshKit.cone(Vector3(cos(a) * 1.2, 0.8, sin(a) * 1.1), 0.45, 0.9, w, Vector3(180, 0, 0), MeshKit.COTTON))
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 0.55, 4.4, 1.25), Vector3(0.3, 0.45, 0.12), INK, Vector3.ZERO, MeshKit.MATTE, 10))
		p.append(E(Vector3(sd * 1.6, 3.6, 0.4), Vector3(0.6, 0.35, 0.35), w, Vector3(0, 0, sd * -30), MeshKit.COTTON, 10))
	p.append(E(Vector3(0, 3.6, 1.25), Vector3(0.35, 0.45, 0.12), INK, Vector3.ZERO, MeshKit.MATTE, 10))
	return toy(p)


static func _encantada_props(s: Scenery) -> void:
	_ty(s, "en_calabaza", func() -> Mesh: return _jack_mesh(Color("#FF7A1A"), 0))
	_ty(s, "en_calabazaB", func() -> Mesh: return _jack_mesh(Color("#F26A10"), 1))
	_ty(s, "en_vela", func() -> Mesh: return _candle_mesh(3))
	_ty(s, "en_vela1", func() -> Mesh: return _candle_mesh(1), true, NEAR)
	_ty(s, "en_caldero", func() -> Mesh: return _cauldron_mesh())
	_ty(s, "en_lapida", func() -> Mesh: return _tomb_mesh(true))
	_ty(s, "en_cruz", func() -> Mesh: return _tomb_mesh(false))
	_ty(s, "en_ataud", func() -> Mesh: return _coffin_mesh())
	_ty(s, "en_sombrero", func() -> Mesh: return _witch_hat_mesh(), true, NEAR)
	_ty(s, "en_escoba", func() -> Mesh: return _broom_mesh(), true, NEAR)
	_ty(s, "en_calavera", func() -> Mesh: return _skull_mesh(), true, NEAR)
	_ty(s, "en_arana", func() -> Mesh: return _spider_mesh())
	_ty(s, "en_libro", func() -> Mesh: return _spellbook_mesh(), true, NEAR)
	_ty(s, "en_fantasma", func() -> Mesh: return _ghost_mesh(), false)
	s._type("en_tela", Scenery.cached("en_tela", func() -> Mesh: return RinconesOficios.quad(7.0, 7.0, Rect2(0, 0, 1, 1))), _cut_mat("encantada_telarana", Color(0.95, 0.95, 1.0), 0.25), false, MID)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(10.0, 15.5)
		var face: float = -sd * 0.6
		if pick < 0.2:
			s._put("en_calabaza" if s.r.randf() < 0.5 else "en_calabazaB", Scenery.xf(Vector3(x, LOW, zq), face + s.r.randf_range(-0.3, 0.3), Vector3.ONE * s.r.randf_range(1.5, 2.1)))
			if s.r.randf() < 0.5:
				s._put("en_calabaza", Scenery.xf(Vector3(x + sd * 2.6, LOW, zq + 1.8), face, Vector3.ONE * 1.1))
		elif pick < 0.32:
			s._put("en_vela", Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * 1.6))
		elif pick < 0.44:
			s._put("en_caldero", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.56:
			s._put("en_lapida" if s.r.randf() < 0.6 else "en_cruz", Scenery.xf(Vector3(x, LOW, zq), face + s.r.randf_range(-0.2, 0.2), Vector3.ONE * 1.5, 0.0, s.r.randf_range(-0.12, 0.12)))
		elif pick < 0.64:
			s._put("en_ataud", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.4, 0.4), Vector3.ONE * 1.3))
		elif pick < 0.72:
			s._put("en_arana", Scenery.xf(Vector3(x, LOW, zq), face + PI * 0.5 * sd, Vector3.ONE * s.r.randf_range(1.2, 1.6)))
		elif pick < 0.8:
			s._put("en_sombrero", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.4))
			s._put("en_escoba", Scenery.xf(Vector3(x + sd * 1.5, LOW, zq - 2.0), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.88:
			s._put("en_calavera", Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * 1.5))
			s._put("en_vela1", Scenery.xf(Vector3(x + sd * 1.8, LOW, zq + 0.6), 0.0, Vector3.ONE * 1.2))
		else:
			s._put("en_libro", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
			s._put("en_vela1", Scenery.xf(Vector3(x - sd * 1.6, LOW, zq - 1.0), 0.0, Vector3.ONE * 1.2))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	# telarañas grandes colgando entre el decorado y la barandilla (de cara a la cámara)
	var z: float = 4.0
	while z > -s.total - 20.0:
		for sd in [-1.0, 1.0]:
			if s.r.randf() < 0.55:
				var x2: float = sd * s.r.randf_range(7.5, 11.0)
				s._put("en_tela", Scenery.xf(Vector3(x2, LOW + s.r.randf_range(1.0, 4.0), z + s.r.randf_range(-3, 3)), s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(0.9, 1.4)))
		z -= s.r.randf_range(10.0, 15.0)
	# fila de atrás: fantasmas flotando, ataúdes de pie y calabazas grandes
	z = 0.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var p2: float = s.r.randf()
			var x3: float = sd * s.r.randf_range(19.0, 27.0)
			if p2 < 0.3:
				s._put("en_fantasma", Scenery.xf(Vector3(x3, LOW + s.r.randf_range(4.0, 9.0), zq), -sd * 0.7, Vector3.ONE * s.r.randf_range(1.6, 2.2)))
			elif p2 < 0.55:
				s._put("en_calabaza", Scenery.xf(Vector3(x3, LOW, zq), -sd * 0.6, Vector3.ONE * s.r.randf_range(2.8, 3.4)))
			elif p2 < 0.75:
				s._put("en_cruz", Scenery.xf(Vector3(x3, LOW, zq), -sd * 0.6, Vector3.ONE * 2.4, 0.0, s.r.randf_range(-0.15, 0.15)))
			else:
				s._put("en_caldero", Scenery.xf(Vector3(x3, LOW, zq), 0.0, Vector3.ONE * 2.2))
		z -= s.r.randf_range(13.0, 18.0)


static func _encantada_paredes(s: Scenery) -> void:
	var total: float = s.total
	RinconesOficios._room(s, Scenery.tex("encantada_boiserie", 1.0 / 10.0, 0.5), Scenery.tex("encantada_papel", 1.0 / 16.0, 0.85, Color.WHITE, 1.0),
		Scenery.flat_mat(Color("#2A160C"), 0.4), 12.0)
	s._type("en_marco", Scenery.cached("en_marco", func() -> Mesh: return _ornate_frame_mesh()), null, false)
	for i in 4:
		var rc: Rect2 = RinconesOficios.cell(i, 4, 1)
		s._type("en_cuadro%d" % i, Scenery.cached("en_cuadro%d" % i, func() -> Mesh: return RinconesOficios.quad(4.8, 7.2, rc)), RinconesOficios.sheet_mat("encantada_cuadros", 0.25), false)
	RinconesOficios._wall_frames(s, "en_marco", "en_cuadro", 4, 15.0, 16.0)
	# apliques de pared con velas entre los cuadros
	_ty(s, "en_aplique", func() -> Mesh: return _candle_mesh(3), false, MID)
	_ty(s, "en_telaP", func() -> Mesh: return RinconesOficios.quad(12.0, 12.0, Rect2(0, 0, 1, 1)), false, 0.0, _cut_mat("encantada_telarana", Color(0.85, 0.85, 0.95)))
	var z: float = -2.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("en_aplique", Scenery.xf(Vector3(sd * (WALL_X - 1.4), LOW + 16.0, z + (0.0 if sd < 0 else 8.0)), -sd * PI * 0.5, Vector3.ONE * 1.6))
			if s.r.randf() < 0.5:
				s._put("en_telaP", Scenery.xf(Vector3(sd * (WALL_X - 0.6), LOW + 34.0, z + s.r.randf_range(-4, 4)), -sd * PI * 0.5, Vector3.ONE * s.r.randf_range(1.0, 1.6), 0.0, s.r.randf_range(-0.6, 0.6)))
		z -= 16.0
	# al fondo: ventanal gótico con la luna llena y árboles secos, y una lámpara de araña
	var back: float = -total - 50.8
	_solo(s, _moon_window_mesh(), Vector3(0, LOW + 14.0, back), 0.0, 1.0, false)
	for sd in [-1.0, 1.0]:
		_solo(s, _armor_mesh(), Vector3(sd * 34.0, LOW, back + 8.0), sd * -0.4, 1.0, false)


static func _ornate_frame_mesh() -> ArrayMesh:
	var g := Color("#B08A3A")
	var p: Array = [T(bx(6.4, 9.0, 0.4), Vector3.ZERO, g), T(bx(5.4, 8.0, 0.44), Vector3.ZERO, Color("#1A1014"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			p.append(E(Vector3(sx * 3.1, sy * 4.4, 0.25), Vector3(0.55, 0.55, 0.3), g, Vector3.ZERO, MeshKit.PLASTIC, 10))
	p.append(E(Vector3(0, 4.7, 0.25), Vector3(1.2, 0.5, 0.3), g, Vector3.ZERO, MeshKit.PLASTIC, 12))
	return toy(p)


static func _moon_window_mesh() -> ArrayMesh:
	var wood := Color("#2A160C")
	var p: Array = [T(bx(44.0, 50.0, 0.6), Vector3(0, 25.0, 0.2), wood),
		T(bx(38.0, 40.0, 0.7), Vector3(0, 22.0, 0.3), Color("#1E2450"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(cyl(19.0, 0.7, 24), Vector3(0, 42.0, 0.3), Color("#1E2450"), Vector3(1, 1, 0.5), Vector3(90, 0, 0), MeshKit.GLOW),
		T(cyl(9.0, 0.8, 32), Vector3(8.0, 36.0, 0.5), Color("#FFF4C8"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW)]
	# cruces del ventanal y árboles secos recortados
	p.append(T(bx(1.2, 52.0, 1.0), Vector3(0, 26.0, 0.9), wood))
	p.append(T(bx(38.0, 1.2, 1.0), Vector3(0, 22.0, 0.9), wood))
	var tree := Color("#0A0A10")
	for q in 2:
		var bx0: float = -12.0 + q * 26.0
		p.append(rod(Vector3(bx0, 2.0, 0.7), Vector3(bx0 + 1.0, 20.0, 0.7), 1.0, tree, MeshKit.MATTE))
		for k in 5:
			var y: float = 8.0 + k * 3.0
			var sd: float = -1.0 if k % 2 == 0 else 1.0
			p.append(rod(Vector3(bx0 + 0.6, y, 0.7), Vector3(bx0 + sd * (5.0 + k), y + 4.0, 0.7), 0.35, tree, MeshKit.MATTE))
	# murciélagos delante de la luna
	for q in 5:
		var at := Vector3(2.0 + q * 3.2, 30.0 + sin(q * 2.0) * 4.0, 0.9)
		p.append(E(at, Vector3(0.5, 0.4, 0.2), tree, Vector3.ZERO, MeshKit.MATTE, 8))
		for sd2 in [-1.0, 1.0]:
			p.append(T(cyl(1.0, 0.1, 3), at + Vector3(sd2 * 1.0, 0.2, 0), tree, Vector3(1, 1, 0.5), Vector3(90, 0, sd2 * 20), MeshKit.MATTE))
	return toy(p)


static func _armor_mesh() -> ArrayMesh:
	var m := Color("#AEB6C2")
	var p: Array = [T(bx(6.0, 1.6, 6.0), Vector3(0, 0.8, 0), Color("#3A3E46"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 14.0, 0), Vector3(3.2, 4.0, 2.2), m, Vector3.ZERO, MeshKit.PLASTIC, 18),
		E(Vector3(0, 20.0, 0), Vector3(1.8, 2.2, 1.9), m, Vector3.ZERO, MeshKit.PLASTIC, 16),
		T(bx(2.6, 0.3, 0.4), Vector3(0, 20.2, 1.8), INK),
		E(Vector3(-0.6, 20.2, 1.9), Vector3(0.25, 0.15, 0.1), Color("#FF2E2E"), Vector3.ZERO, MeshKit.GLOW, 8),
		E(Vector3(0.6, 20.2, 1.9), Vector3(0.25, 0.15, 0.1), Color("#FF2E2E"), Vector3.ZERO, MeshKit.GLOW, 8),
		T(cyl(0.2, 3.0, 6), Vector3(0, 22.8, 0), Color("#D8243A"))]
	for sd in [-1.0, 1.0]:
		p.append(MeshKit.limb(Vector3(sd * 1.4, 10.0, 0), Vector3(sd * 1.6, 1.6, 0.3), 1.0, m, MeshKit.PLASTIC))
		p.append(MeshKit.limb(Vector3(sd * 3.4, 16.0, 0), Vector3(sd * 4.0, 10.0, 1.6), 0.8, m, MeshKit.PLASTIC))
		p.append(E(Vector3(sd * 3.4, 16.6, 0), Vector3(1.4, 1.2, 1.4), m, Vector3.ZERO, MeshKit.PLASTIC, 12))
	p.append(T(bx(0.5, 22.0, 0.5), Vector3(4.2, 11.0, 2.0), Color("#6E4A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(MeshKit.cone(Vector3(4.2, 23.0, 2.0), 1.0, 3.0, m, Vector3.ZERO, MeshKit.PLASTIC))
	return toy(p)


# ============================================================ FÁBRICA DE JUGUETES

static func fabrica(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("fabrica_chapa", 1.0 / 6.0, 0.4, Color.WHITE, 1.0), 420.0)
	# la cinta: material propio que se desplaza hacia donde marcha el pelotón
	var w: float = HALF * 2 + 0.6
	var belt_mat: StandardMaterial3D = (Scenery.tex("fabrica_cinta", 1.0 / w, 0.7, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)) as StandardMaterial3D)
	var top := BoxMesh.new()
	top.size = Vector3(w, 0.3, total)
	var belt := s._mesh(top, belt_mat, Vector3(0, -0.15, zc))
	var tw := belt.create_tween().set_loops()
	tw.tween_property(belt_mat, "uv1_offset:z", -1.0, w / 1.2).from(0.0)
	# bastidor de la cinta: largueros, rodillos y patas
	var steel := Scenery.flat_mat(Color("#5A6472"), 0.35)
	for sd in [-1.0, 1.0]:
		var rail := BoxMesh.new()
		rail.size = Vector3(0.5, 1.6, total)
		s._mesh(rail, steel, Vector3(sd * (w * 0.5 + 0.1), -0.7, zc))
		var low_rail := BoxMesh.new()
		low_rail.size = Vector3(0.4, 0.4, total)
		s._mesh(low_rail, Scenery.tex("fabrica_rayas", 1.0 / 2.0, 0.6), Vector3(sd * (w * 0.5 + 0.1), LOW + 1.4, zc))
	var under := BoxMesh.new()
	under.size = Vector3(w - 0.6, 0.4, total)
	s._mesh(under, Scenery.flat_mat(Color("#1E2024"), 0.8), Vector3(0, -1.4, zc))
	_ty(s, "fa_rodillo", func() -> Mesh: return toy([T(cyl(0.55, w - 0.2, 16), Vector3.ZERO, Color("#8E959E"), Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.3, w + 0.6, 10), Vector3.ZERO, CHROME, Vector3.ONE, Vector3(0, 0, 90))]), false, NEAR)
	EscenasNuevas._along(s, 3.0, func(z: float) -> void:
		s._put("fa_rodillo", Scenery.xf(Vector3(0, -0.9, z), 0.0)), 28.0)
	_ty(s, "fa_pata", func() -> Mesh: return _belt_leg_mesh(w), false, MID)
	EscenasNuevas._along(s, 12.0, func(z: float) -> void:
		s._put("fa_pata", Scenery.xf(Vector3(0, LOW, z), 0.0)), 24.0)
	_fabrica_props(s)
	_fabrica_paredes(s)


static func _belt_leg_mesh(w: float) -> ArrayMesh:
	var c := Color("#F2C21A")
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.6, -LOW - 1.4, 0.6), Vector3(sd * (w * 0.5 - 0.2), (-LOW - 1.4) * 0.5, 0), c))
		p.append(T(bx(1.4, 0.3, 1.4), Vector3(sd * (w * 0.5 - 0.2), 0.15, 0), Color("#3A3E46")))
	p.append(T(bx(w - 0.4, 0.4, 0.4), Vector3(0, 2.0, 0), c))
	p.append(MeshKit.limb(Vector3(-w * 0.5 + 0.3, 0.6, 0), Vector3(w * 0.5 - 0.3, 4.6, 0), 0.15, c, MeshKit.PLASTIC))
	return toy(p)


## Brazo robot industrial amarillo con pinza, girado hacia la cinta
static func _robot_arm_mesh() -> ArrayMesh:
	var c := Color("#F2A21A")
	var d := Color("#3A3E46")
	var p: Array = [T(cyl(1.8, 1.0, 20), Vector3(0, 0.5, 0), d),
		T(cyl(1.4, 1.6, 20), Vector3(0, 1.8, 0), c),
		E(Vector3(0, 2.8, 0), Vector3(1.2, 1.0, 1.2), c, Vector3.ZERO, MeshKit.PLASTIC, 16)]
	var sh := Vector3(0, 3.0, 0)
	var el := Vector3(0, 10.5, -1.6)
	var wr := Vector3(0, 11.0, -4.4)
	p.append(MeshKit.limb(sh, el, 0.75, c, MeshKit.PLASTIC))
	p.append(T(cyl(0.9, 1.8, 16), el, d, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(MeshKit.limb(el, wr, 0.55, c, MeshKit.PLASTIC))
	p.append(T(cyl(0.6, 1.0, 12), wr + Vector3(0, -0.4, 0), d))
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.25, 1.8, 0.5), wr + Vector3(sd * 0.55, -1.6, 0), CHROME, Vector3.ONE, Vector3(0, 0, sd * 12)))
	p.append(MeshKit.limb(sh + Vector3(0.9, 0, 0), el + Vector3(0.9, 0, 0), 0.12, INK, MeshKit.MATTE))
	p.append(E(Vector3(0, 3.0, 1.25), Vector3(0.3, 0.3, 0.1), Color("#3AFF6A"), Vector3.ZERO, MeshKit.GLOW, 8))
	return toy(p)


static func _carton_mesh(open: bool) -> ArrayMesh:
	var card := Color("#C9965A")
	var p: Array = [T(bx(4.0, 3.4, 3.4), Vector3(0, 1.7, 0), card, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(4.02, 0.5, 0.6), Vector3(0, 3.2, 0), Color("#B08A5A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.8, 1.0, 0.05), Vector3(-0.8, 1.8, 1.71), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.4, 0.3, 0.06), Vector3(-0.8, 1.9, 1.72), RED, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.3, 0.05, 3), Vector3(1.0, 2.2, 1.72), INK, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE)]
	if open:
		p.append(T(bx(4.0, 0.06, 1.6), Vector3(0, 3.6, 2.2), card, Vector3.ONE, Vector3(-40, 0, 0), MeshKit.MATTE))
		p.append(T(bx(4.0, 0.06, 1.6), Vector3(0, 3.6, -2.2), card, Vector3.ONE, Vector3(40, 0, 0), MeshKit.MATTE))
		# asoman piezas: una cabeza de muñeca y un brazo de robot
		p.append(E(Vector3(-0.8, 3.6, 0.2), Vector3(0.8, 0.85, 0.8), Color("#F2C8B0"), Vector3.ZERO, MeshKit.PLASTIC, 14))
		p.append(E(Vector3(-1.1, 3.8, 0.9), Vector3(0.16, 0.16, 0.1), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(-0.5, 3.8, 0.9), Vector3(0.16, 0.16, 0.1), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(T(cyl(0.3, 2.2, 10), Vector3(1.0, 3.8, -0.3), CHROME, Vector3.ONE, Vector3(20, 0, -30)))
	return toy(p)


static func _pallet_mesh() -> ArrayMesh:
	var wood := Color("#C9A06A")
	var p: Array = []
	for q in 5:
		p.append(T(bx(6.0, 0.25, 0.9), Vector3(0, 0.9, -2.4 + q * 1.2), wood, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for q in 3:
		p.append(T(bx(0.9, 0.7, 6.0), Vector3(-2.5 + q * 2.5, 0.4, 0), wood.darkened(0.1), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for q in 4:
		p.append(T(bx(2.8, 2.6, 2.8), Vector3(-1.45 + (q % 2) * 2.9, 2.35, -1.45 + (q / 2) * 2.9), Color("#C9965A"), Vector3.ONE, Vector3(0, q * 7, 0), MeshKit.MATTE))
	p.append(T(bx(6.0, 0.06, 0.4), Vector3(0, 3.7, 0), Color("#3A7BD5"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return toy(p)


## Cesta de rejilla llena de cabezas de muñeca, ojos y ruedas
static func _parts_bin_mesh(kind: int) -> ArrayMesh:
	var p: Array = [T(bx(4.6, 2.4, 3.4), Vector3(0, 1.2, 0), Color("#2F6ED8"))]
	for q in 9:
		var at := Vector3(-1.5 + (q % 3) * 1.5, 2.5 + (q % 2) * 0.3, -1.0 + (q / 3) * 1.0)
		if kind == 0:
			p.append(E(at, Vector3(0.65, 0.7, 0.65), Color("#F2C8B0"), Vector3(0, q * 40, q * 12), MeshKit.PLASTIC, 12))
			p.append(E(at + Vector3(-0.22, 0.1, 0.55).rotated(Vector3.UP, q * 0.7), Vector3.ONE * 0.12, INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
			p.append(E(at + Vector3(0.22, 0.1, 0.55).rotated(Vector3.UP, q * 0.7), Vector3.ONE * 0.12, INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
			p.append(E(at + Vector3(0, 0.45, -0.1), Vector3(0.6, 0.35, 0.6), [Color("#F2C21A"), Color("#8A4A22"), Color("#2A1A12")][q % 3], Vector3.ZERO, MeshKit.PLASTIC, 10))
		else:
			p.append(T(cyl(0.6, 0.4, 16), at, INK, Vector3.ONE, Vector3(90, q * 30, 0)))
			p.append(T(cyl(0.3, 0.42, 10), at, [RED, Color("#F2C21A"), CHROME][q % 3], Vector3.ONE, Vector3(90, q * 30, 0)))
	return toy(p)


static func _gear_mesh(R: float, teeth: int, c: Color) -> ArrayMesh:
	var p: Array = [T(cyl(R, 1.0, 32), Vector3.ZERO, c, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(R * 0.35, 1.3, 20), Vector3.ZERO, c.darkened(0.25), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(R * 0.12, 1.5, 12), Vector3.ZERO, CHROME, Vector3.ONE, Vector3(90, 0, 0))]
	for q in teeth:
		var a: float = q * TAU / float(teeth)
		p.append(T(bx(R * 0.28, R * 0.24, 1.0), Vector3(cos(a) * (R + R * 0.1), sin(a) * (R + R * 0.1), 0), c, Vector3.ONE, Vector3(0, 0, rad_to_deg(a))))
	for q in 5:
		var a2: float = q * TAU / 5.0
		p.append(T(cyl(R * 0.14, 1.1, 12), Vector3(cos(a2) * R * 0.62, sin(a2) * R * 0.62, 0), c.darkened(0.4), Vector3.ONE, Vector3(90, 0, 0)))
	return toy(p)


static func _paint_cans_mesh() -> ArrayMesh:
	var p: Array = []
	var cs := [RED, Color("#2F6ED8"), Color("#3FBF3F")]
	for q in 3:
		var at := Vector3(-1.4 + q * 1.4, 0, (q % 2) * 0.8)
		p.append(T(cyl(0.9, 2.0, 18), at + Vector3(0, 1.0, 0), CHROME))
		p.append(T(cyl(0.92, 1.0, 18), at + Vector3(0, 1.0, 0), cs[q], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(cyl(0.85, 0.06, 18), at + Vector3(0, 2.03, 0), cs[q], Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(E(Vector3(0.6, 0.02, 2.0), Vector3(1.6, 0.04, 1.0), RED, Vector3.ZERO, MeshKit.PLASTIC, 12))
	return toy(p)


static func _beacon_mesh() -> ArrayMesh:
	return toy([T(bx(1.6, 9.0, 1.6), Vector3(0, 4.5, 0), Color("#F2C21A")),
		T(cyl(0.9, 0.5, 14), Vector3(0, 9.2, 0), Color("#3A3E46")),
		E(Vector3(0, 10.0, 0), Vector3(0.8, 0.9, 0.8), Color("#FF8A1A"), Vector3.ZERO, MeshKit.GLOW, 14)])


static func _cone_mesh() -> ArrayMesh:
	return toy([T(bx(2.2, 0.3, 2.2), Vector3(0, 0.15, 0), Color("#FF6A1A")),
		T(cyl(0.2, 3.0, 16, 0.0), Vector3(0, 1.8, 0), Color("#FF6A1A"), Vector3(4.5, 1, 4.5)),
		T(cyl(0.6, 0.5, 16, 0.45), Vector3(0, 1.7, 0), WHITE, Vector3(1.2, 1, 1.2))])


## Máquina de inyección de juguetes: cuerpo grande con tolva, ventanilla y cabezas que salen
static func _machine_mesh() -> ArrayMesh:
	var c := Color("#3A7BD5")
	var p: Array = [T(bx(10.0, 9.0, 8.0), Vector3(0, 4.5, 0), c),
		T(bx(10.4, 0.8, 8.4), Vector3(0, 9.4, 0), Color("#F2C21A")),
		T(cyl(3.4, 6.0, 18, 0.8), Vector3(0, 13.2, 0), STEEL),
		T(bx(4.0, 3.0, 0.3), Vector3(-2.0, 5.5, 4.1), Color("#9ED8FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(bx(2.6, 1.4, 0.3), Vector3(2.8, 6.8, 4.1), INK),
		T(bx(5.0, 0.4, 3.0), Vector3(3.0, 2.2, 5.0), STEEL)]
	for q in 3:
		p.append(E(Vector3(2.8 - 0.8 + q * 0.8, 6.8, 4.3), Vector3.ONE * 0.22, [RED, Color("#3AFF6A"), Color("#F2C21A")][q], Vector3.ZERO, MeshKit.GLOW, 8))
		p.append(E(Vector3(1.8 + q * 1.1, 2.9, 5.0), Vector3(0.5, 0.55, 0.5), Color("#F2C8B0"), Vector3.ZERO, MeshKit.PLASTIC, 12))
	# tubos
	p.append(MeshKit.limb(Vector3(-4.0, 9.8, -2.0), Vector3(-4.0, 16.0, -2.0), 0.5, CHROME, MeshKit.PLASTIC))
	p.append(MeshKit.limb(Vector3(-4.0, 16.0, -2.0), Vector3(-9.0, 16.0, -2.0), 0.5, CHROME, MeshKit.PLASTIC))
	return toy(p)


static func _forklift_mesh() -> ArrayMesh:
	var c := Color("#F2A21A")
	var p: Array = [T(bx(3.4, 2.2, 5.0), Vector3(0, 1.8, 0), c),
		T(bx(3.0, 3.0, 2.4), Vector3(0, 4.3, -0.8), c),
		T(bx(2.6, 2.4, 2.0), Vector3(0, 4.4, -0.7), Color("#9ED8FF")),
		T(bx(0.3, 6.0, 0.3), Vector3(-1.2, 3.6, 2.8), INK), T(bx(0.3, 6.0, 0.3), Vector3(1.2, 3.6, 2.8), INK),
		T(bx(0.4, 0.2, 3.4), Vector3(-0.8, 1.0, 4.4), CHROME), T(bx(0.4, 0.2, 3.4), Vector3(0.8, 1.0, 4.4), CHROME),
		E(Vector3(0, 6.0, -0.8), Vector3(0.5, 0.35, 0.5), Color("#FF8A1A"), Vector3.ZERO, MeshKit.GLOW, 10)]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.append(T(cyl(0.9, 0.7, 16), Vector3(sx * 1.8, 0.9, sz * 1.6), INK, Vector3.ONE, Vector3(0, 0, 90)))
	return toy(p)


static func _fabrica_props(s: Scenery) -> void:
	_ty(s, "fa_brazo", func() -> Mesh: return _robot_arm_mesh())
	_ty(s, "fa_caja", func() -> Mesh: return _carton_mesh(false))
	_ty(s, "fa_cajaA", func() -> Mesh: return _carton_mesh(true))
	_ty(s, "fa_pale", func() -> Mesh: return _pallet_mesh())
	_ty(s, "fa_cabezas", func() -> Mesh: return _parts_bin_mesh(0))
	_ty(s, "fa_ruedas", func() -> Mesh: return _parts_bin_mesh(1))
	_ty(s, "fa_pintura", func() -> Mesh: return _paint_cans_mesh(), true, NEAR)
	_ty(s, "fa_baliza", func() -> Mesh: return _beacon_mesh(), false)
	_ty(s, "fa_cono", func() -> Mesh: return _cone_mesh(), true, NEAR)
	_ty(s, "fa_maquina", func() -> Mesh: return _machine_mesh())
	_ty(s, "fa_carretilla", func() -> Mesh: return _forklift_mesh())
	_ty(s, "fa_engranaje", func() -> Mesh: return _gear_mesh(3.0, 12, Color("#8E959E")))
	# brazos robot junto a la cinta (en el suelo, por fuera), girados hacia la pista
	var z: float = -6.0
	while z > -s.total + 10.0:
		var sd: float = -1.0 if s.r.randf() < 0.5 else 1.0
		s._put("fa_brazo", Scenery.xf(Vector3(sd * (HALF + 5.4), LOW, z), -sd * PI * 0.5 + PI, Vector3.ONE * 1.1))
		s._put("fa_baliza", Scenery.xf(Vector3(sd * (HALF + 2.2), LOW, z + 4.0), 0.0))
		z -= s.r.randf_range(22.0, 32.0)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(10.0, 15.5)
		var yaw: float = s.r.randf_range(-0.5, 0.5)
		if pick < 0.2:
			s._put("fa_caja" if s.r.randf() < 0.5 else "fa_cajaA", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.3, 1.7)))
			if s.r.randf() < 0.5:
				s._put("fa_caja", Scenery.xf(Vector3(x, LOW + 3.4 * 1.4, zq), yaw + 0.3, Vector3.ONE * 1.2))
		elif pick < 0.34:
			s._put("fa_pale", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
		elif pick < 0.48:
			s._put("fa_cabezas", Scenery.xf(Vector3(x, LOW, zq), -sd * 0.5, Vector3.ONE * 1.4))
		elif pick < 0.58:
			s._put("fa_ruedas", Scenery.xf(Vector3(x, LOW, zq), -sd * 0.5, Vector3.ONE * 1.4))
		elif pick < 0.68:
			s._put("fa_pintura", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
		elif pick < 0.8:
			for q in 3:
				s._put("fa_cono", Scenery.xf(Vector3(x + q * sd * 1.6, LOW, zq + q * 1.4), 0.0, Vector3.ONE * 1.2))
		elif pick < 0.9:
			s._put("fa_engranaje", Scenery.xf(Vector3(x, LOW + 0.5, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3, PI * 0.5))
		else:
			s._put("fa_carretilla", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	z = 0.0
	while z > -s.total - 30.0:
		for sd2 in [-1.0, 1.0]:
			var zq2: float = z + s.r.randf_range(-3.0, 3.0)
			var p2: float = s.r.randf()
			var x2: float = sd2 * s.r.randf_range(20.0, 27.0)
			if p2 < 0.45:
				s._put("fa_maquina", Scenery.xf(Vector3(x2, LOW, zq2), -sd2 * PI * 0.5, Vector3.ONE * 1.2))
			elif p2 < 0.7:
				s._put("fa_pale", Scenery.xf(Vector3(x2, LOW, zq2), s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.8))
			else:
				s._put("fa_carretilla", Scenery.xf(Vector3(x2, LOW, zq2), s.r.randf_range(0, TAU), Vector3.ONE * 1.6))
		z -= s.r.randf_range(14.0, 19.0)


static func _fabrica_paredes(s: Scenery) -> void:
	var total: float = s.total
	RinconesOficios._room(s, Scenery.tex("fabrica_rayas", 1.0 / 6.0, 0.6), Scenery.tex("fabrica_ladrillo", 1.0 / 14.0, 0.85, Color.WHITE, 1.0),
		Scenery.flat_mat(Color("#3A3E46"), 0.4), 3.0)
	s._type("fa_marco", Scenery.cached("fa_marco", func() -> Mesh: return RinconesOficios._frame_mesh(5.4, 7.8, Color("#3A3E46"))), null, false)
	for i in 4:
		var rc: Rect2 = RinconesOficios.cell(i, 4, 1)
		s._type("fa_cartel%d" % i, Scenery.cached("fa_cartel%d" % i, func() -> Mesh: return RinconesOficios.quad(4.8, 7.2, rc)), RinconesOficios.sheet_mat("fabrica_carteles", 0.2), false)
	RinconesOficios._wall_frames(s, "fa_marco", "fa_cartel", 4, 9.0, 18.0)
	# ventanales industriales arriba y engranajes gigantes que giran en las paredes
	_ty(s, "fa_ventanal", func() -> Mesh: return _factory_window_mesh(), false, 0.0)
	var z: float = 4.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("fa_ventanal", Scenery.xf(Vector3(sd * (WALL_X - 0.5), LOW + 34.0, z + (0.0 if sd < 0 else 10.0)), -sd * PI * 0.5))
		z -= 20.0
	var gear: Mesh = Scenery.cached("fa_engranajeG", func() -> Mesh: return _gear_mesh(7.0, 16, Color("#C9A040")))
	var gear2: Mesh = Scenery.cached("fa_engranajeG2", func() -> Mesh: return _gear_mesh(4.6, 12, Color("#8E959E")))
	z = -20.0
	var k: int = 0
	while z > -total - 40.0:
		var sd2: float = -1.0 if k % 2 == 0 else 1.0
		var g1 := _solo(s, gear, Vector3(sd2 * (WALL_X - 1.4), LOW + 20.0, z), -sd2 * PI * 0.5)
		var holder := Node3D.new()
		g1.get_parent().add_child(holder)
		holder.position = g1.position
		holder.rotation.y = -sd2 * PI * 0.5
		g1.reparent(holder)
		g1.position = Vector3.ZERO
		g1.rotation = Vector3.ZERO
		_spin(g1, "z", 16.0)
		var g2 := _solo(s, gear2, Vector3.ZERO)
		var holder2 := Node3D.new()
		g2.get_parent().add_child(holder2)
		holder2.position = Vector3(sd2 * (WALL_X - 1.6), LOW + 20.0 + 9.4, z - 6.4 * sd2 * 0 - 6.4)
		holder2.rotation.y = -sd2 * PI * 0.5
		g2.reparent(holder2)
		g2.position = Vector3.ZERO
		g2.rotation = Vector3.ZERO
		_spin(g2, "z", -16.0 * 4.6 / 7.0)
		z -= 46.0
		k += 1
	# al fondo, la gran grúa de gancho y un rótulo luminoso
	var back: float = -total - 50.8
	_solo(s, _back_crane_mesh(), Vector3(0, LOW, back + 4.0), 0.0, 1.0, false)


static func _factory_window_mesh() -> ArrayMesh:
	var p: Array = [T(bx(18.0, 14.0, 0.5), Vector3(0, 0, 0.1), Color("#3A3E46")),
		T(bx(17.0, 13.0, 0.6), Vector3(0, 0, 0.15), Color("#BFE6FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)]
	for q in 5:
		p.append(T(bx(0.4, 13.0, 0.8), Vector3(-6.8 + q * 3.4, 0, 0.3), Color("#3A3E46")))
	for q in 3:
		p.append(T(bx(17.0, 0.4, 0.8), Vector3(0, -4.4 + q * 4.4, 0.3), Color("#3A3E46")))
	return toy(p)


## Pórtico de la grúa del fondo: columnas amarillas, viga, carro y cable con la garra
static func _back_crane_mesh() -> ArrayMesh:
	var c := Color("#F2C21A")
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(3.0, 60.0, 3.0), Vector3(sd * 40.0, 30.0, 0), c))
		for k in 10:
			p.append(T(bx(3.1, 0.6, 3.1), Vector3(sd * 40.0, 4.0 + k * 6.0, 0), INK))
	p.append(T(bx(86.0, 4.0, 4.0), Vector3(0, 61.0, 0), c))
	p.append(T(bx(6.0, 4.0, 6.0), Vector3(-6.0, 57.0, 0), Color("#3A3E46")))
	p.append(T(cyl(0.2, 24.0, 6), Vector3(-6.0, 43.0, 0), INK))
	p.append(T(cyl(2.0, 1.6, 16), Vector3(-6.0, 30.4, 0), CHROME))
	for q in 3:
		var a: float = q * TAU / 3.0
		p.append(MeshKit.limb(Vector3(-6.0, 29.8, 0), Vector3(-6.0 + cos(a) * 3.2, 25.0, sin(a) * 3.2), 0.35, CHROME, MeshKit.PLASTIC))
		p.append(MeshKit.limb(Vector3(-6.0 + cos(a) * 3.2, 25.0, sin(a) * 3.2), Vector3(-6.0 + cos(a) * 1.6, 22.6, sin(a) * 1.6), 0.3, CHROME, MeshKit.PLASTIC))
	# osito colgando de la garra (premio)
	p.append(E(Vector3(-6.0, 21.0, 0), Vector3(1.6, 1.8, 1.4), Color("#C9935A"), Vector3.ZERO, MeshKit.PLUSH, 14))
	p.append(E(Vector3(-6.0, 23.4, 0), Vector3(1.3, 1.2, 1.2), Color("#C9935A"), Vector3.ZERO, MeshKit.PLUSH, 14))
	# rótulo luminoso
	p.append(T(bx(30.0, 6.0, 1.0), Vector3(20.0, 50.0, 1.0), Color("#1E1E22")))
	for q in 8:
		p.append(E(Vector3(7.5 + q * 3.6, 50.0, 1.6), Vector3(1.2, 1.8, 0.3), BULBS[q % BULBS.size()], Vector3.ZERO, MeshKit.GLOW, 10))
	return toy(p)
