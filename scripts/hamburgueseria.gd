class_name Hamburgueseria
extends RefCounted
## La hamburguesería de los años 60 (6 dic 2026; Pablo: «otro escenario tipo hamburguesería de
## estas estilo años 60 con pinups y hamburguesas y batidos gigantes»). Va la 9.ª en el turno de
## rincones (Scenery.THEMES), detrás del espacio.
##
## La pista es la barra del local: encimera de fórmica turquesa con bumeranes, canto cromado y
## frente de escay rojo acolchado, con taburetes a los lados. Abajo, suelo de ajedrez; a los lados
## reservados, máquinas de discos y hamburguesas, batidos, patatas, refrescos y perritos gigantes;
## carteles pin-up de pie junto a la pista y en las paredes, con letreros de neón.
## Texturas: tools/gen_hamburgueseria.py. Mismo método que escenas_nuevas.gd (MultiMesh troceado
## y dado propio de Scenery: no cambia el trazado del nivel).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID
const WALL_X := 36.0

const BUN := Color("#E9A24C")
const BUN_D := Color("#C97A2E")
const PATTY := Color("#6B3A22")
const CHEESE := Color("#FFC531")
const LETTUCE := Color("#7CCB4A")
const TOMATO := Color("#E8343E")
const SESAME := Color("#FFF4D8")
const CHROME := Color("#DCE3EC")
const RED := Color("#D81E33")
const CREAM := Color("#FFF8EE")
const SHAKES := [Color("#FF9EC4"), Color("#8A5230"), Color("#FFF1C9"), Color("#9EE6A8")]   # fresa, chocolate, vainilla, menta

static var _mats: Dictionary = {}


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 12) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 14, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


static func build(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("ajedrez", 1.0 / 12.0, 0.22, Color.WHITE, 0.8), 420.0)
	# la barra: encimera, canto cromado y frente de escay acolchado hasta el suelo
	var top := BoxMesh.new()
	top.size = Vector3(HALF * 2 + 0.6, 0.3, total)
	s._mesh(top, Scenery.tex("formica", 1.0 / 7.0, 0.3), Vector3(0, -0.15, zc))
	var body := BoxMesh.new()
	body.size = Vector3(HALF * 2 + 0.1, -LOW, total)
	s._mesh(body, Scenery.tex("vinilo", 1.0 / 3.2, 0.45, Color.WHITE, 1.0), Vector3(0, LOW * 0.5 - 0.1, zc))
	var chrome := Scenery.flat_mat(CHROME, 0.12)
	for sd in [-1.0, 1.0]:
		var edge := BoxMesh.new()
		edge.size = Vector3(0.32, 0.5, total)
		s._mesh(edge, chrome, Vector3(sd * (HALF + 0.3), -0.12, zc))
		var band := BoxMesh.new()
		band.size = Vector3(0.14, 0.35, total)
		s._mesh(band, chrome, Vector3(sd * (HALF + 0.08), -2.2, zc))
		var kick := BoxMesh.new()
		kick.size = Vector3(0.2, 0.9, total)
		s._mesh(kick, chrome, Vector3(sd * (HALF + 0.1), LOW + 0.45, zc))
	# taburetes de barra a los dos lados, uno cada 6 m
	s._type("hb_taburete", Scenery.cached("hb_taburete", func() -> Mesh: return _stool_mesh()), null, true, NEAR)
	var k := [0]   # contador (las lambdas copian los enteros)
	EscenasNuevas._along(s, 6.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("hb_taburete", Scenery.xf(Vector3(sd * (HALF + 2.1), LOW, z + (1.5 if sd > 0 else -1.5)), s.r.randf_range(0, TAU), Vector3.ONE * 0.85))
		k[0] += 1, 26.0)
	_props(s)
	_walls(s)


# ------------------------------------------------------------ materiales

static func _poster_mat() -> StandardMaterial3D:
	if not _mats.has("cartel"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/carteles.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.6
		# un poco de luz propia: con la luz cálida del local se veían apagados
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.22
		_mats["cartel"] = m
	return _mats["cartel"]


static func _neon_mat() -> StandardMaterial3D:
	if not _mats.has("neon"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/neones.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.6, 1.6, 1.6)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_mats["neon"] = m
	return _mats["neon"]


## Rectángulo de w x h mirando a +Z, con la base en el origen y la parte `rect` de la textura
static func quad(w: float, h: float, rect: Rect2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := [Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), Vector3(w * 0.5, h, 0), Vector3(-w * 0.5, h, 0)]
	var uv := [Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y), Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.position.y)]
	for i in [0, 2, 1, 0, 3, 2]:   # Godot: caras de delante en sentido horario
		st.set_normal(Vector3.BACK)
		st.set_uv(uv[i])
		st.add_vertex(q[i])
	return st.commit()


static func _poster_rect(i: int) -> Rect2:
	return Rect2(float(i) * 0.25 + 0.002, 0.003, 0.246, 0.994)


static func _neon_rect(i: int) -> Rect2:
	return Rect2(float(i % 2) * 0.5, float(i / 2) * 0.5, 0.5, 0.5)


# ------------------------------------------------------------ comida gigante

## Hamburguesa: pan de abajo, carne, queso fundido que gotea, lechuga rizada, tomate y pan de
## arriba con sésamo. Mide ~2 de ancho y ~1,75 de alto.
static func _burger_mesh(double: bool) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.2, 0), Vector3(1.0, 0.22, 1.0), BUN, Vector3.ZERO, MeshKit.MATTE, 16)]
	var y: float = 0.42
	for layer in (2 if double else 1):
		p.append(T(cyl(1.06, 0.3, 22), Vector3(0, y + 0.12, 0), PATTY, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(1.85, 0.06, 1.85), Vector3(0, y + 0.3, 0), CHEESE, Vector3.ONE, Vector3(0, 45 + layer * 20, 0)))
		for q in 4:
			var a: float = deg_to_rad(45.0 + layer * 20.0) + q * PI * 0.5
			p.append(E(Vector3(cos(a) * 1.22, y + 0.17, sin(a) * 1.22), Vector3(0.12, 0.2, 0.12), CHEESE, Vector3.ZERO, MeshKit.PLASTIC, 6))
		y += 0.36
	p.append(E(Vector3(0, y + 0.02, 0), Vector3(1.12, 0.07, 1.12), LETTUCE, Vector3.ZERO, MeshKit.MATTE, 18))
	for q in 10:
		var a2: float = q * TAU / 10.0
		p.append(E(Vector3(cos(a2) * 1.1, y - 0.02, sin(a2) * 1.1), Vector3(0.3, 0.08, 0.22), LETTUCE.darkened(0.08 * (q % 2)), Vector3(0, -rad_to_deg(a2), 20), MeshKit.MATTE, 6))
	p.append(T(cyl(0.98, 0.12, 20), Vector3(0, y + 0.1, 0), TOMATO, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(E(Vector3(0, y + 0.2, 0), Vector3(1.06, 0.78, 1.06), BUN, Vector3.ZERO, MeshKit.MATTE, 18))
	for q in 16:
		var a3: float = q * 2.39996
		var rr: float = 0.25 + 0.6 * sqrt(float(q) / 16.0)
		var top_y: float = y + 0.2 + 0.78 * sqrt(maxf(0.0, 1.0 - (rr / 1.06) * (rr / 1.06)))
		p.append(T(bx(0.08, 0.05, 0.14), Vector3(cos(a3) * rr, top_y, sin(a3) * rr), SESAME, Vector3.ONE, Vector3(0, rad_to_deg(a3), 0), MeshKit.PLASTIC))
	return Scenery.toy(p)


## Batido en copa alta: pie y tallo de cristal, batido, borde de cristal, nata, guinda y pajita
## a rayas. Mide ~5,2 de alto.
static func _shake_mesh(flavour: Color) -> ArrayMesh:
	var glass := Color("#E4F4FF")
	var p: Array = [T(cyl(0.62, 0.1, 18), Vector3(0, 0.05, 0), glass),
		T(cyl(0.12, 0.6, 10), Vector3(0, 0.4, 0), glass),
		T(cyl(0.3, 0.2, 14, 0.46), Vector3(0, 0.78, 0), glass),
		T(cyl(0.44, 2.5, 20, 0.84), Vector3(0, 2.1, 0), flavour, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.9, 0.14, 22, 0.92), Vector3(0, 3.38, 0), glass)]
	# reflejos del cristal: dos tiras claras a lo largo de la copa
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.08, 2.3, 0.02), Vector3(sd * 0.42, 2.1, 0.55), Color("#FFFFFF"), Vector3.ONE, Vector3(-8.5, sd * 25, sd * 7.5)))
	# nata en remolino
	var ys := [3.55, 3.85, 4.12, 4.36]
	var rs := [0.86, 0.68, 0.48, 0.28]
	for i in 4:
		p.append(E(Vector3(0, ys[i], 0), Vector3(rs[i], 0.22, rs[i]), CREAM, Vector3(0, i * 30, 0), MeshKit.MATTE, 12))
	p.append(E(Vector3(0, 4.68, 0), Vector3(0.22, 0.22, 0.22), Color("#E0102A"), Vector3.ZERO, MeshKit.PLASTIC, 12))
	p.append(T(cyl(0.025, 0.4, 6), Vector3(0.07, 4.98, 0), Color("#3F8A2A"), Vector3.ONE, Vector3(0, 0, -20)))
	# pajita a rayas inclinada
	for i in 7:
		var u: float = float(i) / 7.0
		var at := Vector3(0.18 + u * 0.55, 3.3 + u * 2.0, -0.12)
		p.append(T(cyl(0.085, 0.31, 8), at, Color("#E8263E") if i % 2 == 0 else Color("#FFFFFF"), Vector3.ONE, Vector3(0, 0, -15)))
	# gotas de batido que caen por fuera
	for q in 3:
		var a: float = 0.6 + q * 1.9
		p.append(E(Vector3(cos(a) * 0.86, 3.05 - q * 0.2, sin(a) * 0.86), Vector3(0.1, 0.32, 0.1), flavour, Vector3.ZERO, MeshKit.PLASTIC, 8))
	return Scenery.toy(p)


## Cucurucho de patatas fritas: caja roja con rayas blancas y patatas de pie
static func _fries_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.62, 1.4, 4, 0.9), Vector3(0, 0.7, 0), RED, Vector3(1.0, 1.0, 0.6), Vector3(0, 45, 0), MeshKit.MATTE)]
	for q in 3:
		p.append(T(bx(0.16, 1.38, 0.05), Vector3(-0.38 + q * 0.38, 0.7, 0.44), Color("#FFFFFF"), Vector3.ONE, Vector3(-6, 0, 0), MeshKit.MATTE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for q in 22:
		var x: float = rng.randf_range(-0.7, 0.7)
		var z: float = rng.randf_range(-0.3, 0.3)
		var h: float = rng.randf_range(1.1, 1.6)
		p.append(T(bx(0.14, h, 0.14), Vector3(x, 1.05 + h * 0.35, z), Color("#FFD34A").darkened(rng.randf_range(0.0, 0.15)), Vector3.ONE,
			Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 90), rng.randf_range(-14, 14)), MeshKit.MATTE))
	return Scenery.toy(p)


## Bote de salsa de bocha (kétchup rojo o mostaza amarilla)
static func _bottle_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([T(cyl(0.45, 2.0, 16), Vector3(0, 1.0, 0), c),
		E(Vector3(0, 2.0, 0), Vector3(0.45, 0.3, 0.45), c, Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(cyl(0.2, 0.3, 10), Vector3(0, 2.35, 0), Color("#FFFFFF")),
		MeshKit.cone(Vector3(0, 2.75, 0), 0.12, 0.55, c),
		T(cyl(0.46, 0.5, 16), Vector3(0, 1.1, 0), Color("#FFFFFF"), Vector3(1.01, 1, 1.01), Vector3.ZERO, MeshKit.MATTE)])


## Vaso de refresco con tapa y pajita
static func _soda_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(0.5, 1.9, 16, 0.66), Vector3(0, 0.95, 0), Color("#FFFFFF"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.6, 0.6, 16, 0.64), Vector3(0, 1.2, 0), RED, Vector3(1.01, 1, 1.01), Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 1.92, 0), Vector3(0.7, 0.1, 0.7), Color("#ECEFF4"), Vector3.ZERO, MeshKit.PLASTIC, 16),
		T(cyl(0.07, 1.4, 8), Vector3(0.15, 2.4, 0), Color("#2FA8E8"), Vector3.ONE, Vector3(0, 0, -12))])


## Perrito caliente: pan, salchicha y un zigzag de mostaza
static func _hotdog_mesh() -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(MeshKit.capsule(0.32, 2.6), Vector3(sd * 0.26, 0.3, 0), BUN, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	p.append(T(MeshKit.capsule(0.24, 3.0), Vector3(0, 0.52, 0), Color("#B4402A"), Vector3.ONE, Vector3(90, 0, 0)))
	for q in 7:
		p.append(T(bx(0.08, 0.06, 0.5), Vector3(0, 0.77, -1.05 + q * 0.35), Color("#FFD21E"), Vector3.ONE, Vector3(0, 50 if q % 2 == 0 else -50, 0)))
	return Scenery.toy(p)


## Disco de vinilo tirado en el suelo
static func _record_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.6, 0.08, 28), Vector3(0, 0.04, 0), Color("#15141A")),
		T(cyl(0.55, 0.1, 18), Vector3(0, 0.05, 0), Color("#E8344E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.08, 0.12, 8), Vector3(0, 0.06, 0), Color("#F4F0E6"))])


# ------------------------------------------------------------ mobiliario

## Taburete de barra: pie ancho y tubo cromados, asiento de escay rojo con aro cromado
static func _stool_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.1, 0.3, 14, 0.9), Vector3(0, 0.15, 0), CHROME),
		T(cyl(0.2, 4.6, 8), Vector3(0, 2.6, 0), CHROME),
		T(cyl(0.8, 0.2, 12), Vector3(0, 1.6, 0), CHROME),
		T(cyl(1.55, 0.3, 16), Vector3(0, 4.95, 0), CHROME),
		E(Vector3(0, 5.25, 0), Vector3(1.5, 0.42, 1.5), RED, Vector3.ZERO, MeshKit.PLASTIC, 16)])


## Reservado: dos bancos de escay rojo frente a frente (a lo largo de Z) y una mesa de fórmica
## con canto cromado, servilletero y botes. Mide ~10 de largo y ~7 de alto.
static func _booth_mesh() -> ArrayMesh:
	var table_top := Color("#6FD6CE")
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(7.0, 2.6, 2.6), Vector3(0, 1.3, sd * 3.6), RED, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(T(bx(7.0, 4.4, 1.0), Vector3(0, 4.4, sd * 4.6), RED, Vector3.ONE, Vector3(sd * 8, 0, 0), MeshKit.PLASTIC))
		# respaldo redondeado con ribete cromado y botones del capitoné
		p.append(T(cyl(0.5, 7.0, 12), Vector3(0, 6.6, sd * 4.75), RED, Vector3.ONE, Vector3(0, 0, 90)))
		p.append(T(bx(7.1, 0.2, 2.7), Vector3(0, 2.62, sd * 3.6), CHROME))
		for q in 5:
			p.append(E(Vector3(-2.6 + q * 1.3, 4.4, sd * 4.05), Vector3(0.12, 0.12, 0.06), Color("#8E0F1E"), Vector3.ZERO, MeshKit.PLASTIC, 6))
	p.append(T(cyl(0.3, 3.6, 10), Vector3(0, 1.8, 0), CHROME))
	p.append(T(cyl(1.4, 0.2, 16), Vector3(0, 0.1, 0), CHROME))
	p.append(T(bx(6.0, 0.35, 4.0), Vector3(0, 3.75, 0), table_top, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(T(bx(6.15, 0.2, 4.15), Vector3(0, 3.6, 0), CHROME))
	# servilletero, kétchup y mostaza, y un batido pequeño
	p.append(T(bx(0.9, 0.9, 0.5), Vector3(-1.8, 4.4, 0), CHROME))
	p.append(T(bx(0.7, 0.5, 0.52), Vector3(-1.8, 4.55, 0), Color("#FFFFFF"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(0.2, 0.9, 10), Vector3(-0.9, 4.38, 0.2), TOMATO))
	p.append(T(cyl(0.2, 0.9, 10), Vector3(-0.5, 4.38, -0.2), Color("#FFD21E")))
	p.append(T(cyl(0.22, 1.1, 12, 0.36), Vector3(1.5, 4.5, 0.6), SHAKES[0], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(1.5, 5.12, 0.6), Vector3(0.36, 0.2, 0.36), CREAM, Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


## Máquina de discos de los 50: mueble de madera con arco de luz, tubos de colores que brillan,
## ventana de los discos y rejilla cromada. Mira a +Z; ~7 de alto.
static func _jukebox_mesh() -> ArrayMesh:
	var wood := Color("#8E3E22")
	var p: Array = [T(bx(4.0, 4.4, 2.2), Vector3(0, 2.2, 0), wood, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(2.0, 2.2, 24), Vector3(0, 4.4, 0), wood, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		# arco de luz y tubos de los lados
		T(cyl(1.82, 0.3, 24), Vector3(0, 4.4, 1.05), Color("#FFB03B"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(cyl(1.4, 0.32, 24), Vector3(0, 4.4, 1.08), wood.darkened(0.2), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(1.25, 0.34, 24), Vector3(0, 4.4, 1.1), Color("#FF4F7E"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(cyl(1.0, 0.36, 22), Vector3(0, 4.5, 1.12), Color("#2A1A22"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE)]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.35, 4.3, 0.3), Vector3(sd * 1.82, 2.2, 1.06), Color("#3FE0FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
		p.append(T(bx(0.3, 4.4, 2.3), Vector3(sd * 2.0, 2.2, 0), CHROME))
	# ventana de los discos (con la luz de dentro) y discos asomando
	p.append(T(bx(2.4, 1.2, 0.2), Vector3(0, 3.3, 1.08), Color("#FFF2B0"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	for q in 5:
		p.append(T(cyl(0.45, 0.06, 14), Vector3(-0.9 + q * 0.45, 3.25, 1.2), Color("#15141A"), Vector3.ONE, Vector3(90, 0, 0)))
	# botonera y rejilla cromada
	p.append(T(bx(3.0, 0.5, 0.3), Vector3(0, 2.4, 1.1), CHROME))
	for q in 6:
		p.append(T(bx(0.32, 0.22, 0.12), Vector3(-1.1 + q * 0.44, 2.4, 1.28), [Color("#FF4F7E"), Color("#FFD23F"), Color("#3FE0FF")][q % 3], Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	for q in 5:
		p.append(T(bx(2.8, 0.14, 0.14), Vector3(0, 0.6 + q * 0.32, 1.12), CHROME))
	return Scenery.toy(p)


## Cartel de pie (de cartón con caballete): solo el marco y el pie; la lámina va aparte
static func _poster_stand_mesh() -> ArrayMesh:
	var frame := Color("#F4ECDA")
	return Scenery.toy([T(bx(5.4, 7.9, 0.3), Vector3(0, 4.25, -0.18), frame, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.3, 4.8, 0.3), Vector3(0, 2.4, -1.4), Color("#C9A26E"), Vector3.ONE, Vector3(-18, 0, 0), MeshKit.MATTE),
		T(bx(5.6, 0.4, 0.5), Vector3(0, 0.2, 0), Color("#C9A26E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


# ------------------------------------------------------------ reparto

static func _props(s: Scenery) -> void:
	s._type("hb_burger", Scenery.cached("hb_burger", func() -> Mesh: return _burger_mesh(false)), null, true)
	s._type("hb_doble", Scenery.cached("hb_doble", func() -> Mesh: return _burger_mesh(true)), null, true)
	for i in SHAKES.size():
		var fl: Color = SHAKES[i]
		s._type("hb_batido%d" % i, Scenery.cached("hb_batido%d" % i, func() -> Mesh: return _shake_mesh(fl)), null, true)
		# los de la segunda fila, sin sombra (ahorran la mitad de sus triángulos en el móvil)
		s._type("hb_batidoL%d" % i, Scenery.cached("hb_batido%d" % i, func() -> Mesh: return _shake_mesh(fl)), null, false)
	s._type("hb_patatas", Scenery.cached("hb_patatas", func() -> Mesh: return _fries_mesh()), null, true)
	s._type("hb_ketchup", Scenery.cached("hb_ketchup", func() -> Mesh: return _bottle_mesh(TOMATO)), null, true, NEAR)
	s._type("hb_mostaza", Scenery.cached("hb_mostaza", func() -> Mesh: return _bottle_mesh(Color("#FFD21E"))), null, true, NEAR)
	s._type("hb_refresco", Scenery.cached("hb_refresco", func() -> Mesh: return _soda_mesh()), null, true, NEAR)
	s._type("hb_perrito", Scenery.cached("hb_perrito", func() -> Mesh: return _hotdog_mesh()), null, true, NEAR)
	s._type("hb_disco", Scenery.cached("hb_disco", func() -> Mesh: return _record_mesh()), null, false, NEAR)
	s._type("hb_reservado", Scenery.cached("hb_reservado", func() -> Mesh: return _booth_mesh()), null, false)
	s._type("hb_jukebox", Scenery.cached("hb_jukebox", func() -> Mesh: return _jukebox_mesh()), null, false)
	s._type("hb_dobleL", Scenery.cached("hb_doble", func() -> Mesh: return _burger_mesh(true)), null, false)
	s._type("hb_caballete", Scenery.cached("hb_caballete", func() -> Mesh: return _poster_stand_mesh()), null, true)
	for i in 4:
		var rc: Rect2 = _poster_rect(i)
		s._type("hb_cartel%d" % i, Scenery.cached("hb_cartel%d" % i, func() -> Mesh: return quad(4.8, 7.2, rc)), _poster_mat(), false)
	var pi := [int(s.r.randi() % 4)]
	var big := [0]
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var face: float = -sd * 0.5   # mirando a la pista y a la cámara
		if pick < 0.24:
			# hamburguesa gigante (a veces doble), con su cartel de pie al lado
			var name: String = "hb_doble" if s.r.randf() < 0.35 else "hb_burger"
			s._put(name, Scenery.xf(Vector3(sd * s.r.randf_range(10.0, 15.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.6, 3.6)))
		elif pick < 0.42:
			var x: float = sd * s.r.randf_range(10.5, 16.0)
			s._put("hb_batido%d" % s.r.randi_range(0, SHAKES.size() - 1), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.6, 2.1)))
		elif pick < 0.52:
			# cartel pin-up de pie junto a la pista
			var x2: float = sd * s.r.randf_range(9.5, 12.0)
			var t := Scenery.xf(Vector3(x2, LOW, zq), face)
			s._put("hb_caballete", t)
			s._put("hb_cartel%d" % (pi[0] % 4), Scenery.xf(Vector3(x2, LOW + 0.65, zq), face))
			pi[0] += 1
		elif pick < 0.62:
			s._put("hb_patatas", Scenery.xf(Vector3(sd * s.r.randf_range(9.5, 15.0), LOW, zq), s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(2.2, 2.8)))
		elif pick < 0.7:
			var x3: float = sd * s.r.randf_range(9.0, 13.0)
			s._put("hb_ketchup", Scenery.xf(Vector3(x3, LOW, zq), 0.0, Vector3.ONE * 1.8))
			s._put("hb_mostaza", Scenery.xf(Vector3(x3 + sd * 2.2, LOW, zq + s.r.randf_range(-1.5, 1.5)), 0.0, Vector3.ONE * 1.8))
		elif pick < 0.77:
			s._put("hb_refresco", Scenery.xf(Vector3(sd * s.r.randf_range(9.0, 14.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.2, 2.6)))
		elif pick < 0.84:
			s._put("hb_perrito", Scenery.xf(Vector3(sd * s.r.randf_range(9.0, 14.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.6, 2.0)))
		else:
			s._put("hb_disco", Scenery.xf(Vector3(sd * s.r.randf_range(9.0, 15.0), LOW + 0.02, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.3)))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	# segunda fila: reservados, máquinas de discos y batidos enormes
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			if pick2 < 0.4:
				s._put("hb_reservado", Scenery.xf(Vector3(sd * s.r.randf_range(22.0, 26.0), LOW, zq), 0.0))
			elif pick2 < 0.6 and big[0] <= 0:
				s._put("hb_jukebox", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 25.0), LOW, zq), -sd * 0.6, Vector3.ONE * 1.6))
				big[0] = 3
			elif pick2 < 0.85:
				s._put("hb_batidoL%d" % s.r.randi_range(0, SHAKES.size() - 1), Scenery.xf(Vector3(sd * s.r.randf_range(19.0, 27.0), LOW, zq), s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(3.0, 3.8)))
			else:
				s._put("hb_dobleL", Scenery.xf(Vector3(sd * s.r.randf_range(19.0, 27.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(4.2, 5.2)))
			big[0] -= 1
		z -= s.r.randf_range(13.0, 18.0)


## Paredes del local: zócalo de azulejitos rojos y blancos, moldura cromada y pintura crema;
## carteles pin-up enmarcados y letreros de neón en la franja que ve la cámara. Al fondo, la pared
## con los neones grandes.
static func _walls(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var tile := Scenery.tex("azulejo", 1.0 / 8.0, 0.25)
	var paint := Scenery.tex("pintura_diner", 1.0 / 20.0, 0.9)
	var chrome := Scenery.flat_mat(CHROME, 0.12)
	var len: float = total + 260.0
	for sd in [-1.0, 1.0]:
		var lo := BoxMesh.new()
		lo.size = Vector3(1.0, 9.0, len)
		s._mesh(lo, tile, Vector3(sd * WALL_X, LOW + 4.5, zc - 40.0))
		var hi := BoxMesh.new()
		hi.size = Vector3(1.0, 80.0, len)
		s._mesh(hi, paint, Vector3(sd * WALL_X, LOW + 49.0, zc - 40.0))
		var rail := BoxMesh.new()
		rail.size = Vector3(1.4, 0.6, len)
		s._mesh(rail, chrome, Vector3(sd * WALL_X, LOW + 9.0, zc - 40.0))
		var rail2 := BoxMesh.new()
		rail2.size = Vector3(1.4, 0.35, len)
		s._mesh(rail2, Scenery.flat_mat(RED, 0.4), Vector3(sd * WALL_X, LOW + 8.4, zc - 40.0))
	s._type("hb_marco", Scenery.cached("hb_marco", func() -> Mesh: return Scenery.toy([
		T(bx(5.6, 8.0, 0.4), Vector3(0, 0, 0), CHROME)])), null, false)
	for i in 4:
		var rc: Rect2 = _neon_rect(i)
		s._type("hb_neon%d" % i, Scenery.cached("hb_neon%d" % i, func() -> Mesh: return quad(11.0, 3.44, rc)), _neon_mat(), false, 0.0)
	# tablero oscuro detrás de cada neón: sobre la pared clara, la luz sumada se perdía
	s._type("hb_tablero", Scenery.cached("hb_tablero", func() -> Mesh: return Scenery.toy([
		T(bx(11.6, 3.9, 0.3), Vector3(0, 1.72, -0.2), Color("#1B1830"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(11.9, 4.2, 0.2), Vector3(0, 1.72, -0.3), CHROME)])), null, false, 0.0)
	var ni := [0, 2]
	var z: float = 10.0
	while z > -total - 60.0:
		for k in 2:
			var sd: float = -1.0 if k == 0 else 1.0
			var face: float = -sd * PI * 0.5
			var x: float = sd * (WALL_X - 0.55)
			var zz: float = z + (0.0 if k == 0 else 11.0)
			# dos carteles enmarcados y, a continuación, un neón (todo en la franja que se ve)
			for q in 2:
				var zp: float = zz + (q - 0.5) * 7.0
				s._put("hb_marco", Scenery.xf(Vector3(x + sd * 0.15, LOW + 13.0, zp), face))
				s._put("hb_cartel%d" % ((ni[k] + q) % 4), Scenery.xf(Vector3(x - sd * 0.1, LOW + 9.4, zp), face))
			s._put("hb_tablero", Scenery.xf(Vector3(x - sd * 0.2, LOW + 11.2, zz - 13.0), face))
			s._put("hb_neon%d" % (ni[k] % 4), Scenery.xf(Vector3(x - sd * 0.2, LOW + 11.2, zz - 13.0), face))
			ni[k] += 1
		z -= 28.0
	# pared del fondo con los neones grandes
	var back := BoxMesh.new()
	back.size = Vector3(160.0, 90.0, 2.0)
	s._mesh(back, paint, Vector3(0, LOW + 45.0, -total - 52.0))
	var back_lo := BoxMesh.new()
	back_lo.size = Vector3(160.0, 9.0, 2.2)
	s._mesh(back_lo, tile, Vector3(0, LOW + 4.5, -total - 51.0))
	for i in 4:
		var at := Vector3(-36.0 + (i % 2) * 72.0, LOW + 16.0 + (i / 2) * 10.0, -total - 50.6)
		s._put("hb_tablero", Scenery.xf(at, 0.0, Vector3.ONE * 2.2))
		s._put("hb_neon%d" % i, Scenery.xf(at, 0.0, Vector3.ONE * 2.2))
	for i in 4:
		s._put("hb_marco", Scenery.xf(Vector3(-15.0 + i * 10.0, LOW + 13.0, -total - 50.9), 0.0))
		s._put("hb_cartel%d" % i, Scenery.xf(Vector3(-15.0 + i * 10.0, LOW + 9.4, -total - 50.6), 0.0))
