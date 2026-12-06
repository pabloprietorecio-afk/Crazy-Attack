class_name RinconesOficios
extends RefCounted
## Rincones 10 a 13 (6 dic 2026; Pablo: «Más escenarios: Hospital (botiquines, vendas, jeringas),
## Librería (grandes libros, si pueden ser conocidos de aventura), Cine (grandes rollos de
## película, cámaras, carteles de pelis de dibujos conocidas), Despacho (ordenador, papeles e
## informes)»). Van por turno detrás de la hamburguesería: 10 hospital, 11 librería, 12 cine,
## 13 despacho (y el 14 vuelve al cuarto).
##
## Cada uno tiene su propia pista (nunca una carretera):
##   hospital: una venda de gasa tendida sobre el colchón de una camilla con patas y ruedas
##   librería: lomos de libros gordos tumbados sobre una pila de libros
##   cine:     una tira de película sobre una tarima de terciopelo
##   despacho: las teclas de un teclado gigante sobre un taco de folios y carpetas
## Texturas: tools/gen_rincones5.py. Libros: clásicos de aventuras de dominio público con portada
## propia; películas de dibujos inventadas. Mismo método que hamburgueseria.gd (MultiMesh troceado
## y dado propio de Scenery: no cambia el trazado del nivel).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID
const WALL_X := 36.0

const CHROME := Color("#DCE3EC")
const STEEL := Color("#9AA4B2")
const WHITE := Color("#F8F8F4")
const RED := Color("#E2242F")
const GOLD := Color("#E2B44C")
const INK := Color("#1E1A24")
const BOOKS := [Color("#8E1E2A"), Color("#1F3D6E"), Color("#2E5E34"), Color("#6E3A1E"), Color("#3A2A5E"), Color("#B0702A"), Color("#1E5E5E"), Color("#5E1E4A")]
const PAGES := Color("#F2E6C8")

static var _mats: Dictionary = {}


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 12) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 14, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


static func quad(w: float, h: float, rect: Rect2) -> ArrayMesh:
	return Hamburgueseria.quad(w, h, rect)


## Parte i de un atlas de cols x rows
static func cell(i: int, cols: int, rows: int) -> Rect2:
	var w: float = 1.0 / float(cols)
	var h: float = 1.0 / float(rows)
	return Rect2(float(i % cols) * w + 0.002, float(i / cols) * h + 0.003, w - 0.004, h - 0.006)


## Lámina con textura (carteles, portadas, informes) con un poco de luz propia
static func sheet_mat(name: String, emit: float = 0.2, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%s_%s" % [name, emit, unshaded]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/%s.png" % name)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.6
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif emit > 0.0:
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission_energy_multiplier = emit
		_mats[key] = m
	return _mats[key]


## La pista: tablero de arriba con la textura de lado a lado (8,6 m), cuerpo hasta el suelo y cantos
static func _deck(s: Scenery, top_tex: String, top_rough: float, body: Material, edge: Material, body_h: float = -LOW) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var w: float = HALF * 2 + 0.6
	var top := BoxMesh.new()
	top.size = Vector3(w, 0.3, total)
	s._mesh(top, Scenery.tex(top_tex, 1.0 / w, top_rough, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), Vector3(0, -0.15, zc))
	if body != null:
		var b := BoxMesh.new()
		b.size = Vector3(w - 0.4, body_h, total)
		s._mesh(b, body, Vector3(0, -0.3 - body_h * 0.5, zc))
	if edge != null:
		for sd in [-1.0, 1.0]:
			var e := BoxMesh.new()
			e.size = Vector3(0.3, 0.45, total)
			s._mesh(e, edge, Vector3(sd * (HALF + 0.3), -0.1, zc))


## Paredes de los lados (zócalo, parte de arriba y moldura) y pared del fondo
static func _room(s: Scenery, lo: Material, hi: Material, trim: Material, lo_h: float = 9.0) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var len: float = total + 260.0
	for sd in [-1.0, 1.0]:
		var a := BoxMesh.new()
		a.size = Vector3(1.0, lo_h, len)
		s._mesh(a, lo, Vector3(sd * WALL_X, LOW + lo_h * 0.5, zc - 40.0))
		var b := BoxMesh.new()
		b.size = Vector3(1.0, 90.0 - lo_h, len)
		s._mesh(b, hi, Vector3(sd * WALL_X, LOW + lo_h + (90.0 - lo_h) * 0.5, zc - 40.0))
		var t := BoxMesh.new()
		t.size = Vector3(1.4, 0.6, len)
		s._mesh(t, trim, Vector3(sd * WALL_X, LOW + lo_h, zc - 40.0))
	var back := BoxMesh.new()
	back.size = Vector3(160.0, 90.0, 2.0)
	s._mesh(back, hi, Vector3(0, LOW + 45.0, -total - 52.0))
	var back_lo := BoxMesh.new()
	back_lo.size = Vector3(160.0, lo_h, 2.2)
	s._mesh(back_lo, lo, Vector3(0, LOW + lo_h * 0.5, -total - 51.0))


## Láminas enmarcadas en las paredes de los lados (en la franja que ve la cámara): cada 14 m,
## alternando las `n` láminas del atlas. type_prefix: nombres de los tipos ya creados.
static func _wall_frames(s: Scenery, frame: String, sheet: String, n: int, y: float, step: float = 14.0) -> void:
	var idx := [0, n / 2]
	var z: float = 6.0
	while z > -s.total - 60.0:
		for k in 2:
			var sd: float = -1.0 if k == 0 else 1.0
			var face: float = -sd * PI * 0.5
			var x: float = sd * (WALL_X - 0.55)
			var zz: float = z + (0.0 if k == 0 else step * 0.5)
			s._put(frame, Scenery.xf(Vector3(x + sd * 0.15, LOW + y + 3.6, zz), face))
			s._put("%s%d" % [sheet, idx[k] % n], Scenery.xf(Vector3(x - sd * 0.1, LOW + y, zz), face))
			idx[k] += 1
		z -= step


static func _frame_mesh(w: float, h: float, c: Color) -> ArrayMesh:
	return Scenery.toy([T(bx(w, h, 0.4), Vector3.ZERO, c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


# ============================================================ HOSPITAL

static func hospital(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("linoleo", 1.0 / 14.0, 0.25), 420.0)
	# camilla: venda de gasa por encima, colchón azul acolchado y bastidor de acero con patas
	_deck(s, "gasa", 1.0, null, Scenery.flat_mat(WHITE, 0.9))
	var mattress := BoxMesh.new()
	mattress.size = Vector3(HALF * 2 + 0.2, 2.4, total)
	s._mesh(mattress, Scenery.tex("colchon", 1.0 / 2.4, 0.4, Color.WHITE, 1.0), Vector3(0, -1.5, zc))
	var steel := Scenery.flat_mat(STEEL, 0.25)
	for sd in [-1.0, 1.0]:
		var rail := BoxMesh.new()
		rail.size = Vector3(0.4, 0.5, total)
		s._mesh(rail, steel, Vector3(sd * (HALF + 0.1), -2.9, zc))
	s._type("ho_pata", Scenery.cached("ho_pata", func() -> Mesh: return _bed_leg_mesh()), null, true)
	EscenasNuevas._along(s, 14.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("ho_pata", Scenery.xf(Vector3(sd * (HALF - 0.4), LOW, z), 0.0)), 22.0)
	# barandillas abatidas de la camilla, cada 10 m
	s._type("ho_baranda", Scenery.cached("ho_baranda", func() -> Mesh: return _bed_rail_mesh()), null, false, NEAR)
	EscenasNuevas._along(s, 10.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("ho_baranda", Scenery.xf(Vector3(sd * (HALF + 0.45), 0.0, z), 0.0)), 25.0)
	_hospital_props(s)
	var tile := Scenery.tex("alicatado", 1.0 / 8.0, 0.2)
	_room(s, tile, Scenery.tex("pintura_diner", 1.0 / 20.0, 0.9, Color("#BFEBF2")), Scenery.flat_mat(Color("#5FC2A8"), 0.4), 10.0)
	s._type("ho_marco", Scenery.cached("ho_marco", func() -> Mesh: return _frame_mesh(5.4, 7.8, CHROME)), null, false)
	for i in 4:
		var rc: Rect2 = cell(i, 4, 1)
		s._type("ho_lamina%d" % i, Scenery.cached("ho_lamina%d" % i, func() -> Mesh: return quad(4.8, 7.2, rc)), sheet_mat("carteles_hosp", 0.18), false)
	_wall_frames(s, "ho_marco", "ho_lamina", 4, 9.0)
	# cruces rojas que brillan sobre la pared del fondo y en lo alto de los lados
	s._type("ho_cruz", Scenery.cached("ho_cruz", func() -> Mesh: return Scenery.toy([
		T(bx(6.6, 6.6, 0.5), Vector3(0, 0, -0.3), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.8, 5.4, 0.4), Vector3.ZERO, RED, Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(bx(5.4, 1.8, 0.4), Vector3.ZERO, RED, Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])), null, false, 0.0)
	for i in 3:
		s._put("ho_cruz", Scenery.xf(Vector3(-40.0 + i * 40.0, LOW + 26.0, -total - 50.6), 0.0, Vector3.ONE * (2.0 if i == 1 else 1.4)))
	var z: float = -20.0
	while z > -total - 40.0:
		for sd in [-1.0, 1.0]:
			s._put("ho_cruz", Scenery.xf(Vector3(sd * (WALL_X - 0.8), LOW + 21.0, z + (0.0 if sd < 0 else 21.0)), -sd * PI * 0.5))
		z -= 42.0


## Pata de la camilla: tubo de acero, horquilla y rueda gris
static func _bed_leg_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.32, 4.2, 12), Vector3(0, 2.95, 0), STEEL),
		T(bx(0.9, 0.35, 0.9), Vector3(0, 0.95, 0), STEEL),
		T(cyl(0.6, 0.4, 16), Vector3(0, 0.6, 0), Color("#4A505C"), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(0.25, 0.46, 10), Vector3(0, 0.6, 0), CHROME, Vector3.ONE, Vector3(90, 0, 0))]
	return Scenery.toy(p)


## Barandilla de la camilla: tubo cromado sobre dos postes, por fuera del borde de la pista
static func _bed_rail_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(0.09, 6.0, 8), Vector3(0, 0.75, 0), CHROME, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(0.09, 0.9, 8), Vector3(0, 0.35, 2.8), CHROME),
		T(cyl(0.09, 0.9, 8), Vector3(0, 0.35, -2.8), CHROME)])


## Botiquín: maletín blanco con la cruz roja, asa y cierres
static func _kit_mesh(body: Color = WHITE, mark: Color = RED) -> ArrayMesh:
	var p: Array = [T(bx(3.0, 2.0, 1.3), Vector3(0, 1.0, 0), body),
		T(bx(3.06, 0.14, 1.36), Vector3(0, 1.55, 0), Color("#D8DCE2")),
		T(bx(0.5, 1.4, 0.05), Vector3(0, 1.0, 0.66), mark, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.4, 0.5, 0.05), Vector3(0, 1.0, 0.66), mark, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.1, 1.0, 8), Vector3(0, 2.25, 0), RED, Vector3.ONE, Vector3(0, 0, 90)),
		T(bx(0.12, 0.3, 0.12), Vector3(-0.45, 2.1, 0), RED),
		T(bx(0.12, 0.3, 0.12), Vector3(0.45, 2.1, 0), RED)]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.3, 0.2, 0.1), Vector3(sd * 1.0, 1.55, 0.7), CHROME))
	return Scenery.toy(p)


## Rollo de venda tumbado con la punta suelta por el suelo
static func _roll_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.0, 1.6, 22), Vector3(0, 1.0, 0), WHITE, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.35, 1.62, 12), Vector3(0, 1.0, 0), Color("#E6E0D2"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(bx(1.5, 0.04, 2.8), Vector3(0, 0.03, 2.2), WHITE, Vector3.ONE, Vector3(0, 6, 0), MeshKit.MATTE),
		T(bx(1.5, 0.04, 1.2), Vector3(0, 0.45, 1.1), WHITE, Vector3.ONE, Vector3(-38, 0, 0), MeshKit.MATTE)]
	return Scenery.toy(p)


## Jeringa tumbada: cilindro transparente con líquido, émbolo, aletas, marcas y aguja
static func _syringe_mesh(liquid: Color) -> ArrayMesh:
	var p: Array = [T(cyl(0.6, 5.0, 16), Vector3(0, 0, 0), Color("#E8F6FF"), Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.5, 2.6, 14), Vector3(-1.1, 0, 0), liquid, Vector3.ONE, Vector3(0, 0, 90), MeshKit.GLOW),
		T(cyl(0.45, 0.25, 14), Vector3(0.3, 0, 0), Color("#2A2E38"), Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.12, 2.4, 8), Vector3(1.6, 0, 0), WHITE, Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.65, 0.18, 16), Vector3(2.9, 0, 0), WHITE, Vector3.ONE, Vector3(0, 0, 90)),
		T(bx(0.15, 2.2, 0.5), Vector3(2.4, 0, 0), WHITE),
		T(cyl(0.6, 0.15, 16, 0.2), Vector3(-2.6, 0, 0), WHITE, Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.06, 2.4, 6), Vector3(-3.9, 0, 0), CHROME, Vector3.ONE, Vector3(0, 0, 90))]
	for q in 7:
		p.append(T(bx(0.04, 0.1, 0.5), Vector3(-2.2 + q * 0.5, 0.45, 0.35), Color("#3A6EA8"), Vector3.ONE, Vector3(45, 0, 0), MeshKit.MATTE))
	for i in p.size():
		var d: Dictionary = p[i]
		d["xf"] = Transform3D(Basis.IDENTITY, Vector3(0, 0.65, 0)) * (d["xf"] as Transform3D)
	return Scenery.toy(p)


## Termómetro de cristal con la columna roja
static func _thermo_mesh() -> ArrayMesh:
	return Scenery.toy([T(MeshKit.capsule(0.22, 4.2), Vector3(0, 0.22, 0), Color("#EEF8FF"), Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.08, 2.4, 6), Vector3(-0.3, 0.24, 0), RED, Vector3.ONE, Vector3(0, 0, 90), MeshKit.GLOW),
		E(Vector3(-1.75, 0.22, 0), Vector3(0.28, 0.28, 0.28), RED, Vector3.ZERO, MeshKit.PLASTIC, 10)])


## Bote de pastillas naranja con tapa blanca y pastillas por el suelo
static func _pills_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.8, 2.0, 18), Vector3(0, 1.0, 0), Color("#FF9A2E"), Vector3.ONE, Vector3.ZERO),
		T(cyl(0.84, 0.5, 18), Vector3(0, 2.2, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.82, 0.9, 18), Vector3(0, 1.0, 0), WHITE, Vector3(1.01, 1, 1.01), Vector3.ZERO, MeshKit.MATTE)]
	var cols := [Color("#FFFFFF"), Color("#FF6A8A"), Color("#6AC8FF")]
	for q in 9:
		var a: float = q * 2.3
		var rr: float = 1.3 + float(q % 3) * 0.5
		p.append(T(MeshKit.capsule(0.15, 0.55), Vector3(cos(a) * rr, 0.15, sin(a) * rr), cols[q % 3], Vector3.ONE, Vector3(90, rad_to_deg(a), 0)))
	return Scenery.toy(p)


## Tirita gigante tumbada (con la gasa del centro y los agujeritos)
static func _plaster_mesh() -> ArrayMesh:
	var skin := Color("#F2C49A")
	var p: Array = [T(bx(4.6, 0.08, 1.5), Vector3(0, 0.04, 0), skin, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.5, 0.12, 1.2), Vector3(0, 0.08, 0), Color("#FFF4EA"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 6:
		p.append(T(cyl(0.05, 0.1, 6), Vector3(-1.8 + (q % 3) * 0.3, 0.09, -0.3 + (q / 3) * 0.6), skin.darkened(0.25)))
		p.append(T(cyl(0.05, 0.1, 6), Vector3(1.2 + (q % 3) * 0.3, 0.09, -0.3 + (q / 3) * 0.6), skin.darkened(0.25)))
	return Scenery.toy(p)


## Gotero: pie de cinco ruedas, barra cromada, bolsa de suero que brilla y tubo
static func _drip_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.18, 11.0, 10), Vector3(0, 5.8, 0), CHROME)]
	for q in 5:
		var a: float = q * TAU / 5.0
		p.append(T(bx(1.8, 0.2, 0.25), Vector3(cos(a) * 0.9, 0.35, sin(a) * 0.9), CHROME, Vector3.ONE, Vector3(0, -rad_to_deg(a), 0)))
		p.append(E(Vector3(cos(a) * 1.75, 0.2, sin(a) * 1.75), Vector3(0.2, 0.2, 0.2), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(T(cyl(0.08, 2.2, 6), Vector3(0, 11.3, 0), CHROME, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(E(Vector3(0.9, 9.6, 0), Vector3(0.75, 1.3, 0.35), Color("#BDE8FF"), Vector3.ZERO, MeshKit.GLOW, 14))
	p.append(T(bx(0.9, 0.5, 0.05), Vector3(0.9, 9.8, 0.36), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(0.05, 7.0, 6), Vector3(1.5, 5.0, 0.2), Color("#E0F2FF"), Vector3.ONE, Vector3(0, 0, -8)))
	return Scenery.toy(p)


## Monitor de constantes sobre su carro (la pantalla va aparte, con luz propia)
static func _monitor_cart_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(0.2, 6.0, 10), Vector3(0, 3.0, 0), CHROME),
		T(bx(3.0, 0.3, 2.0), Vector3(0, 0.4, 0), Color("#D8DCE2")),
		T(bx(4.2, 2.8, 1.6), Vector3(0, 7.2, -0.2), Color("#E8ECF0")),
		T(bx(4.4, 0.2, 1.7), Vector3(0, 8.65, -0.2), Color("#5FC2A8")),
		E(Vector3(1.75, 6.1, 0.62), Vector3(0.12, 0.12, 0.05), Color("#4CFF7A"), Vector3.ZERO, MeshKit.GLOW, 8)])


## Biombo de tres hojas de tela verde agua con marco cromado
static func _screen_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 3:
		var x: float = (q - 1) * 3.6
		var yaw: float = 20.0 if q != 1 else 0.0
		var z: float = 0.6 if q != 1 else 0.0
		p.append(T(bx(3.4, 7.0, 0.12), Vector3(x, 4.3, z), Color("#A8DCCB"), Vector3.ONE, Vector3(0, yaw * (1 if q == 0 else -1), 0), MeshKit.MATTE))
		for sx in [-1.0, 1.0]:
			p.append(T(cyl(0.1, 8.2, 8), Vector3(x + sx * 1.7, 4.1, z), CHROME))
	return Scenery.toy(p)


## Pila de cajas de guantes y gasas
static func _boxes_mesh() -> ArrayMesh:
	return Scenery.toy([T(bx(2.6, 1.6, 1.8), Vector3(0, 0.8, 0), Color("#7FC4F2"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(2.2, 1.4, 1.6), Vector3(0.2, 2.3, 0.1), WHITE, Vector3.ONE, Vector3(0, 12, 0), MeshKit.MATTE),
		T(bx(1.0, 0.1, 0.5), Vector3(0.2, 3.03, 0.1), Color("#3E7FB8"), Vector3.ONE, Vector3(0, 12, 0), MeshKit.MATTE),
		T(bx(1.8, 1.0, 1.3), Vector3(-0.1, 3.5, 0), Color("#FFB3C8"), Vector3.ONE, Vector3(0, -8, 0), MeshKit.MATTE)])


static func _hospital_props(s: Scenery) -> void:
	s._type("ho_botiquin", Scenery.cached("ho_botiquin", func() -> Mesh: return _kit_mesh()), null, true)
	s._type("ho_botiquinV", Scenery.cached("ho_botiquinV", func() -> Mesh: return _kit_mesh(Color("#1FA866"), WHITE)), null, true)
	s._type("ho_venda", Scenery.cached("ho_venda", func() -> Mesh: return _roll_mesh()), null, true)
	s._type("ho_jeringa0", Scenery.cached("ho_jeringa0", func() -> Mesh: return _syringe_mesh(Color("#62E0FF"))), null, true)
	s._type("ho_jeringa1", Scenery.cached("ho_jeringa1", func() -> Mesh: return _syringe_mesh(Color("#B6FF3B"))), null, true)
	s._type("ho_termo", Scenery.cached("ho_termo", func() -> Mesh: return _thermo_mesh()), null, false, NEAR)
	s._type("ho_pastillas", Scenery.cached("ho_pastillas", func() -> Mesh: return _pills_mesh()), null, true, NEAR)
	s._type("ho_tirita", Scenery.cached("ho_tirita", func() -> Mesh: return _plaster_mesh()), null, false, NEAR)
	s._type("ho_gotero", Scenery.cached("ho_gotero", func() -> Mesh: return _drip_mesh()), null, false)
	s._type("ho_carro", Scenery.cached("ho_carro", func() -> Mesh: return _monitor_cart_mesh()), null, false)
	s._type("ho_pantalla", Scenery.cached("ho_pantalla", func() -> Mesh: return quad(3.6, 1.8, Rect2(0, 0, 1, 1))), sheet_mat("monitor", 0.0, true), false)
	s._type("ho_biombo", Scenery.cached("ho_biombo", func() -> Mesh: return _screen_mesh()), null, false)
	s._type("ho_cajas", Scenery.cached("ho_cajas", func() -> Mesh: return _boxes_mesh()), null, true)
	s._type("ho_botiquinL", Scenery.cached("ho_botiquin", func() -> Mesh: return _kit_mesh()), null, false)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.5, 15.0)
		if pick < 0.2:
			s._put("ho_botiquin" if s.r.randf() < 0.6 else "ho_botiquinV", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.6, 0.6) - sd * 0.4, Vector3.ONE * s.r.randf_range(1.5, 2.0)))
		elif pick < 0.38:
			s._put("ho_venda", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.8, 2.4)))
		elif pick < 0.56:
			s._put("ho_jeringa%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.3, 1.7)))
		elif pick < 0.66:
			s._put("ho_pastillas", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.6, 2.0)))
		elif pick < 0.74:
			s._put("ho_termo", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.6))
		elif pick < 0.84:
			s._put("ho_tirita", Scenery.xf(Vector3(x, LOW + 0.01, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.6)))
		else:
			s._put("ho_cajas", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.4, 1.8)))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	# segunda fila: goteros, monitores de constantes, biombos y botiquines grandes
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			var x2: float = sd * s.r.randf_range(19.0, 26.0)
			if pick2 < 0.3:
				s._put("ho_gotero", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
			elif pick2 < 0.55:
				var face: float = -sd * 0.6
				s._put("ho_carro", Scenery.xf(Vector3(x2, LOW, zq), face, Vector3.ONE * 1.3))
				var off := Vector3(0, 0, 0.62 * 1.3).rotated(Vector3.UP, face)
				s._put("ho_pantalla", Scenery.xf(Vector3(x2, LOW + 7.2 * 1.3 - 1.17, zq) + off, face, Vector3.ONE * 1.3))
			elif pick2 < 0.75:
				s._put("ho_biombo", Scenery.xf(Vector3(sd * s.r.randf_range(25.0, 29.0), LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.3, 0.3)))
			else:
				s._put("ho_botiquinL", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(-0.5, 0.5) - sd * 0.5, Vector3.ONE * s.r.randf_range(2.8, 3.4)))
		z -= s.r.randf_range(13.0, 18.0)


# ============================================================ LIBRERÍA

static func libreria(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("madera", 1.0 / 12.0, 0.45, Color("#C89A6A")), 420.0)
	# alfombra roja larga bajo la pila de libros
	var rug := BoxMesh.new()
	rug.size = Vector3(30.0, 0.1, total + 80.0)
	s._mesh(rug, Scenery.tex("moqueta_cine", 1.0 / 10.0, 0.95, Color("#C8A0A0")), Vector3(0, LOW + 0.03, zc - 20.0))
	_deck(s, "lomos", 0.55, Scenery.tex("cantos", 1.0 / 3.0, 0.8), Scenery.flat_mat(GOLD, 0.35))
	_library_props(s)
	var shelves := Scenery.tex("estante_libros", 1.0 / 18.0, 0.7)
	_room(s, Scenery.tex("escritorio", 1.0 / 10.0, 0.45, Color("#9A6A4A")), shelves, Scenery.flat_mat(Color("#6E4424"), 0.4), 6.0)
	# lámparas verdes de biblioteca colgadas en la pared, cada 20 m
	s._type("li_aplique", Scenery.cached("li_aplique", func() -> Mesh: return Scenery.toy([
		T(bx(0.6, 0.6, 2.0), Vector3(0, 0, -1.0), GOLD),
		T(cyl(1.6, 1.2, 16, 0.4), Vector3(0, -0.4, 0.2), Color("#2E7A4A")),
		E(Vector3(0, -1.0, 0.2), Vector3(1.2, 0.3, 1.2), Color("#FFE9A8"), Vector3.ZERO, MeshKit.GLOW, 12)])), null, false, 0.0)
	var z: float = 0.0
	while z > -total - 40.0:
		for sd in [-1.0, 1.0]:
			s._put("li_aplique", Scenery.xf(Vector3(sd * (WALL_X - 1.6), LOW + 20.0, z + (0.0 if sd < 0 else 10.0)), -sd * PI * 0.5))
		z -= 20.0


## Libro tumbado (cerrado): tapas, hojas y lomo con nervios dorados
static func _book_parts(p: Array, at: Vector3, size: Vector3, c: Color, yaw: float = 0.0) -> void:
	var b := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0))
	var rot := Vector3(0, yaw, 0)
	p.append(T(bx(size.x, size.y, size.z), at, c, Vector3.ONE, rot, MeshKit.MATTE))
	p.append(T(bx(size.x - 0.12, size.y - 0.16, size.z - 0.04), at + b * Vector3(0.08, 0, 0), PAGES, Vector3.ONE, rot, MeshKit.MATTE))
	p.append(T(bx(0.1, size.y + 0.02, size.z + 0.02), at + b * Vector3(-size.x * 0.5, 0, 0), c.darkened(0.15), Vector3.ONE, rot, MeshKit.MATTE))
	for q in 2:
		p.append(T(bx(0.12, size.y + 0.04, 0.08), at + b * Vector3(-size.x * 0.5, 0, (q - 0.5) * size.z * 0.6), GOLD, Vector3.ONE, rot))


## Pila de libros gordos, cada uno algo girado
static func _stack_mesh(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p: Array = []
	var y: float = 0.0
	for q in rng.randi_range(4, 7):
		var h: float = rng.randf_range(0.5, 0.9)
		var sz := Vector3(rng.randf_range(2.6, 3.4), h, rng.randf_range(3.6, 4.6))
		_book_parts(p, Vector3(rng.randf_range(-0.3, 0.3), y + h * 0.5, rng.randf_range(-0.3, 0.3)), sz, BOOKS[rng.randi() % BOOKS.size()], rng.randf_range(-20, 20))
		y += h
	return Scenery.toy(p)


## Libro de pie con la portada mirando a +Z: tapa, hojas y lomo (la portada va aparte)
static func _standing_book_mesh(c: Color) -> ArrayMesh:
	var p: Array = [T(bx(6.0, 8.0, 1.6), Vector3(0, 4.0, 0), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(5.8, 7.7, 1.62), Vector3(0.12, 4.0, 0), PAGES, Vector3(1, 1, 0.92), Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.85, 8.02, 12), Vector3(-3.0, 4.0, 0), c.darkened(0.1), Vector3(0.4, 1, 1), Vector3.ZERO, MeshKit.MATTE)]
	for q in 4:
		p.append(T(bx(0.5, 0.18, 1.7), Vector3(-3.05, 1.0 + q * 2.0, 0), GOLD))
	# cantoneras doradas
	for sx in [-1.0, 1.0]:
		for sy in [0.0, 1.0]:
			p.append(T(bx(0.6, 0.6, 1.66), Vector3(sx * 2.75, 0.3 + sy * 7.4, 0), GOLD))
	return Scenery.toy(p)


## Libro abierto de pie, como una V, con las hojas en abanico y una cinta de marcapáginas
static func _open_book_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(4.2, 0.2, 5.6), Vector3(sd * 2.0, 0.9, 0), c, Vector3.ONE, Vector3(0, 0, sd * 16), MeshKit.MATTE))
		for q in 4:
			p.append(T(bx(3.9, 0.08, 5.3), Vector3(sd * (1.95 - q * 0.04), 1.08 + q * 0.12, 0), PAGES.darkened(q * 0.03), Vector3.ONE, Vector3(0, 0, sd * (16 - q * 3)), MeshKit.MATTE))
		# renglones de las páginas
		for q in 7:
			p.append(T(bx(2.8, 0.02, 0.1), Vector3(sd * 2.0, 1.62 + sd * 0.0, -2.0 + q * 0.6), Color("#8A7A66"), Vector3.ONE, Vector3(0, 0, sd * 4), MeshKit.MATTE))
	# hojas que se levantan
	for q in 3:
		p.append(T(bx(3.6, 0.05, 5.2), Vector3(-0.4 + q * 0.4, 2.4 + q * 0.2, 0), PAGES, Vector3.ONE, Vector3(0, 0, 70 - q * 25), MeshKit.MATTE))
	p.append(T(bx(0.35, 0.05, 4.0), Vector3(0.2, 1.05, 3.6), Color("#C8203A"), Vector3.ONE, Vector3(0, 8, 0), MeshKit.MATTE))
	return Scenery.toy(p)


## Globo terráqueo en su pie de madera
static func _globe_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.4, 0.4, 16, 1.1), Vector3(0, 0.2, 0), Color("#6E4424")),
		T(cyl(0.18, 2.0, 8), Vector3(0, 1.2, 0), GOLD),
		E(Vector3(0, 3.8, 0), Vector3(2.0, 2.0, 2.0), Color("#3E8ED8"), Vector3(0, 0, 23), MeshKit.PLASTIC, 20),
		T(cyl(2.25, 0.18, 24), Vector3(0, 3.8, 0), GOLD, Vector3.ONE, Vector3(90, 0, 23))]
	var land := Color("#7CC86A")
	for q in [Vector3(0.8, 4.6, 1.5), Vector3(-1.2, 3.4, 1.3), Vector3(1.4, 3.0, -1.0), Vector3(-0.5, 5.0, -1.4), Vector3(0.2, 2.4, 1.6)]:
		p.append(E(q, Vector3(0.75, 0.55, 0.45), land, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.MATTE, 10))
	return Scenery.toy(p)


## Lámpara de banquero: pie de latón y pantalla verde que brilla por debajo
static func _lamp_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.0, 0.3, 16), Vector3(0, 0.15, 0), GOLD),
		T(cyl(0.12, 4.0, 8), Vector3(0, 2.2, 0), GOLD),
		T(MeshKit.capsule(0.75, 3.6), Vector3(0, 4.3, 0.5), Color("#2E7A4A"), Vector3(1, 0.5, 1), Vector3(0, 0, 90)),
		T(MeshKit.capsule(0.55, 3.2), Vector3(0, 4.05, 0.5), Color("#FFF1B8"), Vector3(1, 0.4, 1), Vector3(0, 0, 90), MeshKit.GLOW)])


## Tintero con la pluma
static func _ink_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.9, 1.2, 14, 0.6), Vector3(0, 0.6, 0), Color("#22304A")),
		T(cyl(0.45, 0.3, 12), Vector3(0, 1.35, 0), GOLD)]
	p.append(T(cyl(0.05, 4.0, 6), Vector3(0.6, 2.8, 0), Color("#F4F0E6"), Vector3.ONE, Vector3(0, 0, -18)))
	p.append(E(Vector3(0.9, 3.8, 0), Vector3(0.35, 1.4, 0.06), Color("#FFFFFF"), Vector3(0, 0, -18), MeshKit.MATTE, 10))
	return Scenery.toy(p)


## Lupa tumbada
static func _magnifier_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.5, 0.3, 24), Vector3(0, 0.2, 0), GOLD),
		T(cyl(1.3, 0.32, 24), Vector3(0, 0.2, 0), Color("#CDEBFF")),
		T(cyl(0.22, 2.6, 10), Vector3(0, 0.25, 2.7), Color("#5A2E1A"), Vector3.ONE, Vector3(90, 0, 0))])


## Escalera de biblioteca apoyada (dos largueros y peldaños)
static func _ladder_mesh() -> ArrayMesh:
	var wood := Color("#8A5A32")
	var p: Array = []
	for sx in [-1.0, 1.0]:
		p.append(T(bx(0.35, 16.0, 0.35), Vector3(sx * 1.3, 7.8, 0), wood, Vector3.ONE, Vector3(-12, 0, 0), MeshKit.MATTE))
	for q in 9:
		var y: float = 1.0 + q * 1.7
		p.append(T(cyl(0.12, 2.6, 8), Vector3(0, y, -y * tan(deg_to_rad(12))), wood.lightened(0.1), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	return Scenery.toy(p)


static func _library_props(s: Scenery) -> void:
	for i in 3:
		var sv: int = 100 + i
		s._type("li_pila%d" % i, Scenery.cached("li_pila%d" % i, func() -> Mesh: return _stack_mesh(sv)), null, true)
	for i in 4:
		var c: Color = BOOKS[i * 2]
		s._type("li_depie%d" % i, Scenery.cached("li_depie%d" % i, func() -> Mesh: return _standing_book_mesh(c)), null, true)
	for i in 8:
		var rc: Rect2 = cell(i, 4, 2)
		s._type("li_portada%d" % i, Scenery.cached("li_portada%d" % i, func() -> Mesh: return quad(5.4, 7.4, rc)), sheet_mat("portadas", 0.15), false)
	s._type("li_abierto0", Scenery.cached("li_abierto0", func() -> Mesh: return _open_book_mesh(BOOKS[0])), null, true)
	s._type("li_abierto1", Scenery.cached("li_abierto1", func() -> Mesh: return _open_book_mesh(BOOKS[1])), null, true)
	s._type("li_globo", Scenery.cached("li_globo", func() -> Mesh: return _globe_mesh()), null, true)
	s._type("li_lampara", Scenery.cached("li_lampara", func() -> Mesh: return _lamp_mesh()), null, false)
	s._type("li_tintero", Scenery.cached("li_tintero", func() -> Mesh: return _ink_mesh()), null, true, NEAR)
	s._type("li_lupa", Scenery.cached("li_lupa", func() -> Mesh: return _magnifier_mesh()), null, false, NEAR)
	s._type("li_escalera", Scenery.cached("li_escalera", func() -> Mesh: return _ladder_mesh()), null, false)
	s._type("li_pilaL", Scenery.cached("li_pila0", func() -> Mesh: return _stack_mesh(100)), null, false)
	var cov := [s.r.randi() % 8]
	# libro de pie con su portada (un clásico de aventuras) mirando a la pista y a la cámara
	var put_book := func(x: float, zq: float, face: float, sc: float) -> void:
		var k: int = cov[0] % 8
		cov[0] += 1
		s._put("li_depie%d" % (k % 4), Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * sc))
		var off := Vector3(0.3, 0.3, 0.82).rotated(Vector3.UP, face) * sc
		s._put("li_portada%d" % k, Scenery.xf(Vector3(x, LOW + 0.3 * sc, zq) + off, face, Vector3.ONE * sc))
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.5, 15.0)
		var face: float = -sd * 0.55
		if pick < 0.24:
			put_book.call(sd * s.r.randf_range(10.0, 13.0), zq, face, s.r.randf_range(0.9, 1.1))
		elif pick < 0.44:
			s._put("li_pila%d" % (s.r.randi() % 3), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.6)))
		elif pick < 0.58:
			s._put("li_abierto%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.1, 1.4)))
		elif pick < 0.68:
			s._put("li_globo", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		elif pick < 0.78:
			s._put("li_tintero", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
		elif pick < 0.88:
			s._put("li_lupa", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		else:
			s._put("li_lampara", Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * 1.4))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			if pick2 < 0.45:
				put_book.call(sd * s.r.randf_range(20.0, 26.0), zq, -sd * 0.45, s.r.randf_range(1.6, 2.0))
			elif pick2 < 0.7:
				s._put("li_pilaL", Scenery.xf(Vector3(sd * s.r.randf_range(19.0, 27.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.2, 2.8)))
			elif pick2 < 0.85:
				s._put("li_escalera", Scenery.xf(Vector3(sd * (WALL_X - 3.2), LOW, zq), sd * PI * 0.5, Vector3.ONE * 1.6))
			else:
				s._put("li_globo", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 26.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 2.4))
		z -= s.r.randf_range(13.0, 18.0)


# ============================================================ CINE

static func cine(s: Scenery) -> void:
	var total: float = s.total
	s._ground(Scenery.tex("moqueta_cine", 1.0 / 9.0, 0.95), 420.0)
	_deck(s, "pelicula", 0.5, Scenery.tex("terciopelo", 1.0 / 6.0, 0.8), Scenery.flat_mat(GOLD, 0.3))
	_cinema_props(s)
	var curtain := Scenery.tex("terciopelo", 1.0 / 9.0, 0.8)
	_room(s, Scenery.flat_mat(Color("#2A1018"), 0.6), curtain, Scenery.flat_mat(GOLD, 0.3), 5.0)
	# fila de bombillas de marquesina a lo largo de la moldura
	s._type("ci_bombillas", Scenery.cached("ci_bombillas", func() -> Mesh: return _bulbs_mesh(20.0, 14)), null, false, MID)
	var z: float = 10.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("ci_bombillas", Scenery.xf(Vector3(sd * (WALL_X - 0.7), LOW + 18.5, z), PI * 0.5))
		z -= 20.0
	# carteles enmarcados con bombillas en las paredes
	s._type("ci_marco", Scenery.cached("ci_marco", func() -> Mesh: return Scenery.toy([
		T(bx(6.2, 8.6, 0.4), Vector3.ZERO, GOLD, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(5.6, 8.0, 0.42), Vector3.ZERO, INK, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false)
	_wall_frames(s, "ci_marco", "ci_cartel", 4, 8.0, 16.0)
	# pantalla grande al fondo con la película (luz propia) y telón recogido a los lados
	var scr := quad(120.0, 60.0, Rect2(0, 0, 1, 1))
	var mi := s._mesh(scr, sheet_mat("pantalla_cine", 0.0, true), Vector3(0, LOW + 12.0, -total - 50.8))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sd in [-1.0, 1.0]:
		var drape := BoxMesh.new()
		drape.size = Vector3(22.0, 80.0, 3.0)
		s._mesh(drape, curtain, Vector3(sd * 68.0, LOW + 40.0, -total - 49.5))
	var pel := BoxMesh.new()
	pel.size = Vector3(160.0, 10.0, 3.0)
	s._mesh(pel, curtain, Vector3(0, LOW + 76.0, -total - 49.5))


static func _bulbs_mesh(length: float, n: int) -> ArrayMesh:
	var p: Array = [T(bx(length, 0.8, 0.3), Vector3(0, 0, -0.2), GOLD)]
	for q in n:
		p.append(E(Vector3(-length * 0.5 + (q + 0.5) * length / n, 0, 0.1), Vector3(0.3, 0.3, 0.3), Color("#FFF0B0"), Vector3.ZERO, MeshKit.GLOW, 8))
	return Scenery.toy(p)


## Bobina de película: dos discos de metal con agujeros, la película enrollada y un trozo suelto
static func _reel_mesh() -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(3.0, 0.18, 28), Vector3(0, 3.1, sd * 0.55), STEEL, Vector3.ONE, Vector3(90, 0, 0)))
		for q in 5:
			var a: float = q * TAU / 5.0 + 0.3
			p.append(T(cyl(0.55, 0.2, 12), Vector3(cos(a) * 1.7, 3.1 + sin(a) * 1.7, sd * 0.56), Color("#2A2A30"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(2.4, 0.95, 28), Vector3(0, 3.1, 0), Color("#2A1E18"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(0.6, 1.4, 12), Vector3(0, 3.1, 0), CHROME, Vector3.ONE, Vector3(90, 0, 0)))
	# película que se escapa por el suelo
	p.append(T(bx(0.9, 0.04, 5.0), Vector3(1.0, 0.03, 2.4), Color("#2A1E18"), Vector3.ONE, Vector3(0, 25, 0)))
	p.append(T(bx(0.9, 0.04, 3.2), Vector3(2.2, 0.03, 5.6), Color("#5A3A2A"), Vector3.ONE, Vector3(0, -15, 0)))
	return Scenery.toy(p)


## Cámara de cine antigua sobre trípode: cuerpo, dos bobinas encima, objetivo y manivela
static func _camera_mesh() -> ArrayMesh:
	var body := Color("#2A2A30")
	var p: Array = []
	for q in 3:
		var a: float = q * TAU / 3.0
		p.append(T(cyl(0.18, 9.0, 8), Vector3(cos(a) * 1.5, 4.2, sin(a) * 1.5), Color("#8A5A32"), Vector3.ONE, Vector3(-sin(a) * 10, 0, cos(a) * 10), MeshKit.MATTE))
	p.append(T(bx(2.6, 2.6, 4.0), Vector3(0, 9.6, 0), body))
	p.append(T(cyl(0.9, 1.4, 16), Vector3(0, 9.6, 2.6), Color("#14141A"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(1.05, 0.3, 18), Vector3(0, 9.6, 3.35), CHROME, Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(0.75, 0.32, 16), Vector3(0, 9.6, 3.4), Color("#5AA8E8"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	for q in 2:
		p.append(T(cyl(1.5, 0.5, 24), Vector3(0, 12.4, -1.2 + q * 2.2), Color("#3A3A44"), Vector3.ONE, Vector3(0, 0, 90)))
		p.append(T(cyl(0.3, 0.6, 8), Vector3(0, 12.4, -1.2 + q * 2.2), CHROME, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(cyl(0.08, 1.4, 6), Vector3(1.7, 9.4, 0), CHROME, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(bx(0.15, 1.0, 0.15), Vector3(2.4, 9.0, 0), CHROME))
	return Scenery.toy(p)


## Cubo de palomitas a rayas rojas y blancas, rebosante
static func _popcorn_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.6, 3.6, 20, 2.1), Vector3(0, 1.8, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 8:
		var a: float = q * TAU / 8.0
		p.append(T(bx(0.7, 3.62, 0.1), Vector3(cos(a) * 1.86, 1.8, sin(a) * 1.86), RED, Vector3.ONE, Vector3(sin(a) * 7.6, -rad_to_deg(a) + 90, -cos(a) * 7.6), MeshKit.MATTE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for q in 34:
		var a2: float = rng.randf() * TAU
		var rr: float = sqrt(rng.randf()) * 1.9
		var y: float = 3.7 + (1.9 - rr) * 0.5 + rng.randf() * 0.4
		p.append(E(Vector3(cos(a2) * rr, y, sin(a2) * rr), Vector3.ONE * rng.randf_range(0.32, 0.45), Color("#FFF4D2").darkened(rng.randf() * 0.1), Vector3(rng.randf() * 90, 0, 0), MeshKit.MATTE, 7))
	for q in 6:
		var a3: float = q * 1.1
		p.append(E(Vector3(cos(a3) * (2.4 + q * 0.3), 0.3, sin(a3) * (2.4 + q * 0.3)), Vector3.ONE * 0.38, Color("#FFF0C8"), Vector3.ZERO, MeshKit.MATTE, 7))
	return Scenery.toy(p)


## Claqueta abierta
static func _clapper_mesh() -> ArrayMesh:
	var p: Array = [T(bx(4.0, 3.0, 0.25), Vector3(0, 1.5, 0), INK),
		T(bx(4.0, 0.6, 0.27), Vector3(0, 3.2, 0), INK)]
	for q in 5:
		p.append(T(bx(0.4, 0.62, 0.29), Vector3(-1.6 + q * 0.8, 3.2, 0), WHITE, Vector3.ONE, Vector3(0, 0, 30)))
	p.append(T(bx(4.0, 0.6, 0.25), Vector3(0.1, 4.0, 0), INK, Vector3.ONE, Vector3(0, 0, 18)))
	for q in 3:
		p.append(T(bx(3.4, 0.06, 0.27), Vector3(0, 0.7 + q * 0.7, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	var m := Scenery.toy(p)
	return m


## Foco de rodaje sobre pie, con la luz encendida
static func _spot_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(0.15, 8.0, 8), Vector3(0, 4.0, 0), Color("#3A3A44")),
		T(cyl(1.6, 0.3, 14), Vector3(0, 0.15, 0), Color("#3A3A44")),
		T(cyl(1.4, 2.2, 18, 1.0), Vector3(0, 8.6, 0.5), INK, Vector3.ONE, Vector3(70, 0, 0)),
		T(cyl(1.3, 0.2, 18), Vector3(0, 8.2, 1.55), Color("#FFF6C8"), Vector3.ONE, Vector3(70, 0, 0), MeshKit.GLOW)])


## Fila de butacas de cine rojas (3 asientos)
static func _seats_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 3:
		var x: float = (q - 1) * 2.8
		p.append(T(bx(2.4, 0.8, 2.2), Vector3(x, 2.0, 0.2), Color("#B0122A"), Vector3.ONE, Vector3(-6, 0, 0), MeshKit.PLASTIC))
		p.append(T(bx(2.4, 3.4, 0.7), Vector3(x, 3.6, -1.0), Color("#B0122A"), Vector3.ONE, Vector3(-10, 0, 0), MeshKit.PLASTIC))
		p.append(E(Vector3(x, 5.2, -1.2), Vector3(1.2, 0.35, 0.4), Color("#C81E36"), Vector3(-10, 0, 0), MeshKit.PLASTIC, 12))
	for q in 4:
		var x2: float = -4.2 + q * 2.8
		p.append(T(bx(0.35, 3.0, 2.6), Vector3(x2, 1.5, 0), Color("#3A2A30")))
		p.append(T(bx(0.4, 0.2, 2.4), Vector3(x2, 3.05, 0.1), GOLD))
	return Scenery.toy(p)


## Entrada de cine tirada (dos colores)
static func _ticket_mesh() -> ArrayMesh:
	return Scenery.toy([T(bx(2.4, 0.04, 1.1), Vector3(0, 0.02, 0), Color("#FFC94A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.6, 0.05, 1.1), Vector3(1.1, 0.025, 0), Color("#E85A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


static func _cinema_props(s: Scenery) -> void:
	for i in 4:
		var rc: Rect2 = cell(i, 4, 1)
		s._type("ci_cartel%d" % i, Scenery.cached("ci_cartel%d" % i, func() -> Mesh: return quad(4.8, 7.2, rc)), sheet_mat("carteles_cine", 0.3), false)
	s._type("ci_bobina", Scenery.cached("ci_bobina", func() -> Mesh: return _reel_mesh()), null, true)
	s._type("ci_camara", Scenery.cached("ci_camara", func() -> Mesh: return _camera_mesh()), null, true)
	s._type("ci_palomitas", Scenery.cached("ci_palomitas", func() -> Mesh: return _popcorn_mesh()), null, true)
	s._type("ci_claqueta", Scenery.cached("ci_claqueta", func() -> Mesh: return _clapper_mesh()), null, true)
	s._type("ci_refresco", Scenery.cached("hb_refresco", func() -> Mesh: return Hamburgueseria._soda_mesh()), null, true, NEAR)
	s._type("ci_entrada", Scenery.cached("ci_entrada", func() -> Mesh: return _ticket_mesh()), null, false, NEAR)
	s._type("ci_foco", Scenery.cached("ci_foco", func() -> Mesh: return _spot_mesh()), null, false)
	s._type("ci_butacas", Scenery.cached("ci_butacas", func() -> Mesh: return _seats_mesh()), null, false)
	s._type("ci_caballete", Scenery.cached("hb_caballete", func() -> Mesh: return Hamburgueseria._poster_stand_mesh()), null, true)
	s._type("ci_bobinaL", Scenery.cached("ci_bobina", func() -> Mesh: return _reel_mesh()), null, false)
	var pi := [s.r.randi() % 4]
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.5, 15.0)
		var face: float = -sd * 0.5
		if pick < 0.24:
			s._put("ci_bobina", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.8, 0.8) + PI * 0.5, Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		elif pick < 0.4:
			s._put("ci_palomitas", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 1.8)))
		elif pick < 0.52:
			var x2: float = sd * s.r.randf_range(9.5, 12.0)
			s._put("ci_caballete", Scenery.xf(Vector3(x2, LOW, zq), face))
			s._put("ci_cartel%d" % (pi[0] % 4), Scenery.xf(Vector3(x2, LOW + 0.65, zq), face))
			pi[0] += 1
		elif pick < 0.64:
			s._put("ci_claqueta", Scenery.xf(Vector3(x, LOW, zq), face + s.r.randf_range(-0.3, 0.3), Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		elif pick < 0.76:
			s._put("ci_refresco", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.0, 2.4)))
		elif pick < 0.86:
			s._put("ci_camara", Scenery.xf(Vector3(sd * s.r.randf_range(11.0, 15.0), LOW, zq), -sd * 1.2, Vector3.ONE * 0.8))
		else:
			for q in 3:
				s._put("ci_entrada", Scenery.xf(Vector3(x + s.r.randf_range(-2, 2), LOW + 0.01 + q * 0.005, zq + s.r.randf_range(-2, 2)), s.r.randf_range(0, TAU), Vector3.ONE * 1.4))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			if pick2 < 0.35:
				s._put("ci_butacas", Scenery.xf(Vector3(sd * s.r.randf_range(22.0, 27.0), LOW, zq), -sd * PI * 0.5 + PI, Vector3.ONE * 1.4))
			elif pick2 < 0.6:
				s._put("ci_camara", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 26.0), LOW, zq), -sd * 1.0, Vector3.ONE * 1.35))
			elif pick2 < 0.8:
				s._put("ci_foco", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 26.0), LOW, zq), -sd * PI * 0.5 + PI, Vector3.ONE * 1.5))
			else:
				s._put("ci_bobinaL", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 27.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.0, 2.4)))
		z -= s.r.randf_range(13.0, 18.0)


# ============================================================ DESPACHO

static func despacho(s: Scenery) -> void:
	var total: float = s.total
	s._ground(Scenery.tex("escritorio", 1.0 / 16.0, 0.35), 420.0)
	_deck(s, "teclado", 0.5, Scenery.tex("folios", 1.0 / 3.0, 0.85), Scenery.flat_mat(Color("#2E3038"), 0.4))
	_office_props(s)
	var panel := Scenery.tex("escritorio", 1.0 / 10.0, 0.45, Color("#B88A64"))
	_room(s, panel, Scenery.tex("pintura_diner", 1.0 / 20.0, 0.9, Color("#D6E6FA")), Scenery.flat_mat(Color("#5A3A24"), 0.4), 8.0)
	# tablones de corcho con informes clavados en las paredes
	s._type("de_corcho", Scenery.cached("de_corcho", func() -> Mesh: return _frame_mesh(12.0, 8.0, Color("#6E4424"))), null, false)
	s._type("de_corcho_t", Scenery.cached("de_corcho_t", func() -> Mesh: return quad(11.2, 7.2, Rect2(0, 0, 1.5, 1.0))), Scenery.tex("corcho", 1.0, 0.95), false)
	for i in 4:
		var rc: Rect2 = cell(i, 4, 1)
		s._type("de_hoja%d" % i, Scenery.cached("de_hoja%d" % i, func() -> Mesh: return quad(3.0, 4.2, rc)), sheet_mat("informes", 0.12), false)
	s._type("de_chincheta", Scenery.cached("de_chincheta", func() -> Mesh: return Scenery.toy([
		E(Vector3.ZERO, Vector3(0.22, 0.22, 0.15), RED, Vector3.ZERO, MeshKit.PLASTIC, 8)])), null, false, NEAR)
	var z: float = 6.0
	var k := 0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			var face: float = -sd * PI * 0.5
			var zz: float = z + (0.0 if sd < 0 else 9.0)
			var x: float = sd * (WALL_X - 0.6)
			s._put("de_corcho", Scenery.xf(Vector3(x + sd * 0.1, LOW + 15.0, zz), face))
			var corkm := Scenery.xf(Vector3(x - sd * 0.12, LOW + 11.4, zz), face)
			s._put("de_corcho_t", corkm)
			for q in 2:
				var at := Vector3(x - sd * 0.18, LOW + 12.6 + (q % 2) * 0.6, zz + (q - 0.5) * 6.0 * (-sd))
				s._put("de_hoja%d" % ((k + q) % 4), Scenery.xf(at, face, Vector3.ONE, 0.0, (q - 0.5) * 0.12))
				s._put("de_chincheta", Scenery.xf(at + Vector3(-sd * 0.15, 3.9, 0), face))
			k += 1
		z -= 18.0
	# ventanas grandes con cielo y persiana a medio bajar, por encima de los corchos
	s._type("de_cielo", Scenery.cached("de_cielo", func() -> Mesh: return quad(14.0, 12.0, Rect2(0, 0.05, 1, 0.6))), sheet_mat("ventana_cielo", 0.0, true), false, 0.0)
	s._type("de_ventana", Scenery.cached("de_ventana", func() -> Mesh: return _window_mesh()), null, false, 0.0)
	z = -8.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			var face2: float = -sd * PI * 0.5
			var zz2: float = z + (0.0 if sd < 0 else 18.0)
			s._put("de_cielo", Scenery.xf(Vector3(sd * (WALL_X - 0.52), LOW + 22.0, zz2), face2))
			s._put("de_ventana", Scenery.xf(Vector3(sd * (WALL_X - 0.6), LOW + 22.0, zz2), face2))
		z -= 36.0
	# pared del fondo: pizarra blanca con la gráfica de la invasión y un reloj
	s._type("de_pizarra", Scenery.cached("de_pizarra", func() -> Mesh: return Scenery.toy([
		T(bx(44.0, 26.0, 0.6), Vector3(0, 13.0, -0.4), Color("#B8BEC8")),
		T(bx(42.0, 24.0, 0.62), Vector3(0, 13.0, -0.38), Color("#FBFBF8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(20.0, 0.8, 1.6), Vector3(0, 0.4, 0.6), Color("#B8BEC8"))])), null, false, 0.0)
	s._type("de_grafica", Scenery.cached("de_grafica", func() -> Mesh: return quad(15.0, 21.0, cell(2, 4, 1))), sheet_mat("informes", 0.15), false, 0.0)
	s._type("de_reloj", Scenery.cached("de_reloj", func() -> Mesh: return Scenery.toy([
		T(cyl(4.0, 0.6, 32), Vector3.ZERO, Color("#2E3038"), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(3.5, 0.65, 32), Vector3(0, 0, 0.05), WHITE, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(bx(0.3, 2.4, 0.1), Vector3(0, 1.0, 0.4), INK),
		T(bx(0.3, 1.8, 0.1), Vector3(0.7, -0.3, 0.42), INK, Vector3.ONE, Vector3(0, 0, 60)),
		T(bx(0.1, 3.0, 0.1), Vector3(-0.6, -0.7, 0.44), RED, Vector3.ONE, Vector3(0, 0, -40))])), null, false, 0.0)
	var bz: float = -total - 50.8
	s._put("de_pizarra", Scenery.xf(Vector3(-14.0, LOW + 8.0, bz), 0.0))
	s._put("de_grafica", Scenery.xf(Vector3(-24.0, LOW + 9.5, bz + 0.1), 0.0))
	s._put("de_grafica", Scenery.xf(Vector3(-4.0, LOW + 9.5, bz + 0.1), 0.0, Vector3.ONE, 0.0, 0.05))
	s._put("de_reloj", Scenery.xf(Vector3(30.0, LOW + 30.0, bz + 0.3), 0.0))


## Marco de ventana blanco con cruceta y persiana de lamas a medio bajar (encima del cielo)
static func _window_mesh() -> ArrayMesh:
	var p: Array = []
	var fr := Color("#F4F4F0")
	for sx in [-1.0, 1.0]:
		p.append(T(bx(0.8, 13.0, 0.6), Vector3(sx * 7.2, 6.0, 0), fr))
	p.append(T(bx(15.2, 0.8, 0.6), Vector3(0, -0.3, 0), fr))
	p.append(T(bx(15.2, 0.8, 0.6), Vector3(0, 12.3, 0), fr))
	p.append(T(bx(0.4, 12.0, 0.4), Vector3(0, 6.0, 0), fr))
	p.append(T(bx(16.0, 0.4, 1.4), Vector3(0, -0.6, 0.5), fr))
	for q in 9:
		p.append(T(bx(14.2, 0.5, 0.12), Vector3(0, 11.7 - q * 0.55, 0.35), Color("#E8E4D8"), Vector3.ONE, Vector3(-25, 0, 0), MeshKit.MATTE))
	p.append(T(cyl(0.05, 7.0, 6), Vector3(5.0, 8.5, 0.45), Color("#C8C4B8")))
	return Scenery.toy(p)


## Monitor plano sobre su pie (la pantalla va aparte, con luz propia)
static func _monitor_mesh() -> ArrayMesh:
	return Scenery.toy([T(bx(4.0, 0.3, 2.4), Vector3(0, 0.15, 0), Color("#2E3038")),
		T(bx(0.8, 4.0, 0.5), Vector3(0, 2.2, -0.4), Color("#3A3C46")),
		T(bx(11.0, 6.8, 0.5), Vector3(0, 6.6, 0), Color("#22242C")),
		T(bx(1.0, 0.3, 0.1), Vector3(0, 3.4, 0.28), Color("#4A4C56"))])


## Taza de café con su asa y el café dentro
static func _mug_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([T(cyl(1.1, 2.4, 18), Vector3(0, 1.2, 0), c),
		T(cyl(0.95, 0.1, 16), Vector3(0, 2.35, 0), Color("#4A2A18"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.7, 0.3, 14), Vector3(1.25, 1.3, 0), c, Vector3(1, 1, 1), Vector3(90, 0, 0)),
		T(cyl(0.45, 0.32, 12), Vector3(1.25, 1.3, 0), Color("#2A2A30"), Vector3(1, 1, 1), Vector3(90, 0, 0))])


## Bote de lápices con lápices de colores y una regla
static func _pencils_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.0, 2.6, 16), Vector3(0, 1.3, 0), Color("#3A7BD5"))]
	var cols := [Color("#FFC21A"), Color("#E2242F"), Color("#3FBF3F"), Color("#B07CFF"), Color("#FF9A1F")]
	for q in 5:
		var a: float = q * TAU / 5.0
		var tilt := Vector3(sin(a) * 10, 0, -cos(a) * 10)
		var base := Vector3(cos(a) * 0.5, 3.4, sin(a) * 0.5)
		p.append(T(cyl(0.14, 4.0, 6), base, cols[q], Vector3.ONE, tilt))
		p.append(MeshKit.cone(base + Vector3(cos(a) * 0.37, 2.2, sin(a) * 0.37), 0.14, 0.5, Color("#F2D2A0"), tilt))
	p.append(T(bx(0.5, 5.6, 0.06), Vector3(-0.3, 3.8, -0.4), Color("#E8E2C8"), Vector3.ONE, Vector3(8, 0, 6), MeshKit.MATTE))
	return Scenery.toy(p)


## Grapadora (abierta un poco)
static func _stapler_mesh() -> ArrayMesh:
	return Scenery.toy([T(bx(1.2, 0.4, 5.0), Vector3(0, 0.2, 0), Color("#2E3038")),
		T(bx(1.0, 0.5, 4.6), Vector3(0, 0.75, -0.2), Color("#C81E36"), Vector3.ONE, Vector3(-6, 0, 0)),
		T(bx(1.02, 0.2, 3.0), Vector3(0, 1.05, -0.6), CHROME, Vector3.ONE, Vector3(-6, 0, 0)),
		T(cyl(0.3, 1.1, 10), Vector3(0, 0.6, -2.4), Color("#2E3038"), Vector3.ONE, Vector3(0, 0, 90))])


## Pila de papeles e informes desordenados con una carpeta encima
static func _papers_mesh(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p: Array = []
	var y: float = 0.0
	for q in rng.randi_range(5, 9):
		var thick: float = rng.randf_range(0.15, 0.4)
		var folder: bool = rng.randf() < 0.3
		var c: Color = [Color("#3A7BD5"), Color("#E8B23A"), Color("#D84A4A"), Color("#4AAE6A")][rng.randi() % 4] if folder else Color("#F6F4EE")
		p.append(T(bx(3.0, thick, 4.2), Vector3(rng.randf_range(-0.3, 0.3), y + thick * 0.5, rng.randf_range(-0.3, 0.3)), c, Vector3.ONE, Vector3(0, rng.randf_range(-14, 14), 0), MeshKit.MATTE))
		y += thick
	return Scenery.toy(p)


## Archivador de palanca de pie (con su etiqueta del lomo y el agujero)
static func _binder_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([T(bx(1.2, 5.0, 4.0), Vector3(0, 2.5, 0), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.22, 1.4, 2.6), Vector3(0, 3.4, 0), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.35, 1.24, 12), Vector3(0, 1.3, 0), Color("#22242C"), Vector3.ONE, Vector3(0, 0, 90))])


## Calculadora con teclas y pantallita verde
static func _calc_mesh() -> ArrayMesh:
	var p: Array = [T(bx(2.6, 0.4, 3.8), Vector3(0, 0.2, 0), Color("#3A3C46")),
		T(bx(2.0, 0.1, 0.8), Vector3(0, 0.42, -1.2), Color("#9ADF7A"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)]
	for q in 16:
		p.append(T(bx(0.38, 0.14, 0.38), Vector3(-0.75 + (q % 4) * 0.5, 0.45, -0.35 + (q / 4) * 0.55), Color("#E8E8EE") if q % 4 != 3 else Color("#FF9A1F")))
	return Scenery.toy(p)


## Ratón con cable
static func _mouse_mesh() -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.35, 0), Vector3(0.8, 0.45, 1.3), Color("#E8E8EE"), Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(bx(0.05, 0.1, 0.8), Vector3(0, 0.78, -0.6), Color("#8A8E9A")),
		T(cyl(0.08, 4.0, 6), Vector3(0, 0.08, -3.2), Color("#2E3038"), Vector3.ONE, Vector3(90, 0, 0))])


## Flexo: base, brazo articulado y foco encendido
static func _desk_lamp_mesh() -> ArrayMesh:
	var c := Color("#2E7AD8")
	return Scenery.toy([T(cyl(1.4, 0.4, 16), Vector3(0, 0.2, 0), c),
		MeshKit.limb(Vector3(0, 0.4, 0), Vector3(0, 5.0, -1.6), 0.18, c),
		MeshKit.limb(Vector3(0, 5.0, -1.6), Vector3(0, 7.4, 1.6), 0.18, c),
		E(Vector3(0, 5.0, -1.6), Vector3(0.35, 0.35, 0.35), CHROME, Vector3.ZERO, MeshKit.PLASTIC, 8),
		T(cyl(0.6, 1.8, 16, 1.4), Vector3(0, 6.8, 2.2), c, Vector3.ONE, Vector3(-40, 0, 0)),
		T(cyl(1.2, 0.1, 16), Vector3(0, 6.2, 2.8), Color("#FFF6C8"), Vector3.ONE, Vector3(-40, 0, 0), MeshKit.GLOW)])


## Papelera de rejilla con bolas de papel dentro y por fuera
static func _bin_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.8, 4.0, 18, 2.2), Vector3(0, 2.0, 0), Color("#3A3C46"))]
	for q in 5:
		var a: float = q * 1.6
		p.append(E(Vector3(cos(a) * 0.9, 4.1 + (q % 2) * 0.4, sin(a) * 0.9), Vector3.ONE * 0.7, Color("#F6F4EE"), Vector3(q * 40, q * 20, 0), MeshKit.MATTE, 7))
	for q in 3:
		p.append(E(Vector3(2.8 + q * 0.9, 0.55, -1.0 + q * 1.3), Vector3.ONE * 0.6, Color("#F6F4EE"), Vector3(q * 40, 0, 0), MeshKit.MATTE, 7))
	return Scenery.toy(p)


## Notas adhesivas de colores en el suelo
static func _postit_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([T(bx(1.6, 0.05, 1.6), Vector3(0, 0.03, 0), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.6, 0.05, 1.6), Vector3(0.5, 0.06, 0.4), c.lightened(0.15), Vector3.ONE, Vector3(0, 25, 0), MeshKit.MATTE)])


## Teléfono de mesa con el auricular
static func _phone_mesh() -> ArrayMesh:
	var p: Array = [T(bx(3.0, 1.2, 2.6), Vector3(0, 0.6, 0), Color("#2E3038")),
		T(MeshKit.capsule(0.4, 3.4), Vector3(0, 1.6, -0.3), Color("#2E3038"), Vector3.ONE, Vector3(0, 0, 90)),
		T(bx(1.4, 0.1, 1.0), Vector3(0, 1.22, 0.7), Color("#9ADF7A"), Vector3.ONE, Vector3(-20, 0, 0), MeshKit.GLOW)]
	for q in 9:
		p.append(T(bx(0.3, 0.1, 0.25), Vector3(-0.4 + (q % 3) * 0.4, 1.2, 0.0 + (q / 3) * 0.0), Color("#E8E8EE")))
	return Scenery.toy(p)


static func _office_props(s: Scenery) -> void:
	s._type("de_monitor", Scenery.cached("de_monitor", func() -> Mesh: return _monitor_mesh()), null, true)
	for i in 2:
		var rc := Rect2(0.0, float(i) * 0.5, 1.0, 0.5)
		s._type("de_pantalla%d" % i, Scenery.cached("de_pantalla%d" % i, func() -> Mesh: return quad(10.2, 6.0, rc)), sheet_mat("pantallas", 0.0, true), false)
	s._type("de_taza0", Scenery.cached("de_taza0", func() -> Mesh: return _mug_mesh(Color("#FFFFFF"))), null, true, NEAR)
	s._type("de_taza1", Scenery.cached("de_taza1", func() -> Mesh: return _mug_mesh(Color("#E2242F"))), null, true, NEAR)
	s._type("de_lapices", Scenery.cached("de_lapices", func() -> Mesh: return _pencils_mesh()), null, true)
	s._type("de_grapadora", Scenery.cached("de_grapadora", func() -> Mesh: return _stapler_mesh()), null, true, NEAR)
	for i in 3:
		var sv: int = 300 + i
		s._type("de_papeles%d" % i, Scenery.cached("de_papeles%d" % i, func() -> Mesh: return _papers_mesh(sv)), null, true)
	for i in 4:
		var c: Color = [Color("#3A7BD5"), Color("#E8B23A"), Color("#D84A4A"), Color("#4AAE6A")][i]
		s._type("de_archivador%d" % i, Scenery.cached("de_archivador%d" % i, func() -> Mesh: return _binder_mesh(c)), null, true)
	s._type("de_calc", Scenery.cached("de_calc", func() -> Mesh: return _calc_mesh()), null, false, NEAR)
	s._type("de_raton", Scenery.cached("de_raton", func() -> Mesh: return _mouse_mesh()), null, false, NEAR)
	s._type("de_flexo", Scenery.cached("de_flexo", func() -> Mesh: return _desk_lamp_mesh()), null, false)
	s._type("de_papelera", Scenery.cached("de_papelera", func() -> Mesh: return _bin_mesh()), null, true)
	s._type("de_postit0", Scenery.cached("de_postit0", func() -> Mesh: return _postit_mesh(Color("#FFE84A"))), null, false, NEAR)
	s._type("de_postit1", Scenery.cached("de_postit1", func() -> Mesh: return _postit_mesh(Color("#FF8AC0"))), null, false, NEAR)
	s._type("de_telefono", Scenery.cached("de_telefono", func() -> Mesh: return _phone_mesh()), null, true, NEAR)
	for i in 4:
		var rc2: Rect2 = cell(i, 4, 1)
		s._type("de_informe%d" % i, Scenery.cached("de_informe%d" % i, func() -> Mesh: return quad(3.0, 4.2, rc2)), sheet_mat("informes", 0.1), false, NEAR)
	s._type("de_monitorL", Scenery.cached("de_monitor", func() -> Mesh: return _monitor_mesh()), null, false)
	s._type("de_papelesL", Scenery.cached("de_papeles0", func() -> Mesh: return _papers_mesh(300)), null, false)
	var put_monitor := func(x: float, zq: float, face: float, sc: float, big: bool) -> void:
		s._put("de_monitorL" if big else "de_monitor", Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * sc))
		var off := Vector3(0, 0, 0.27 * sc).rotated(Vector3.UP, face)
		s._put("de_pantalla%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW + 3.6 * sc, zq) + off, face, Vector3.ONE * sc))
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.5, 15.0)
		var face: float = -sd * 0.5
		if pick < 0.14:
			put_monitor.call(sd * s.r.randf_range(11.0, 14.0), zq, face, 0.85, false)
		elif pick < 0.3:
			s._put("de_papeles%d" % (s.r.randi() % 3), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 1.8)))
		elif pick < 0.42:
			# informes sueltos por el escritorio
			for q in 2:
				s._put("de_informe%d" % (s.r.randi() % 4), Scenery.xf(Vector3(x + s.r.randf_range(-1.5, 1.5), LOW + 0.02 + q * 0.01, zq + s.r.randf_range(-1.5, 1.5)), s.r.randf_range(0, TAU), Vector3.ONE * 1.3, -PI * 0.5))
		elif pick < 0.5:
			s._put("de_taza%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
		elif pick < 0.58:
			s._put("de_lapices", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.64:
			s._put("de_grapadora", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.72:
			s._put("de_archivador%d" % (s.r.randi() % 4), Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * 1.3))
		elif pick < 0.78:
			s._put("de_calc", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.6, 0.6), Vector3.ONE * 1.4))
		elif pick < 0.84:
			s._put("de_raton", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.4))
		elif pick < 0.9:
			s._put("de_postit%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW + 0.01, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.95:
			s._put("de_telefono", Scenery.xf(Vector3(x, LOW, zq), face, Vector3.ONE * 1.3))
		else:
			s._put("de_papelera", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	var z: float = 6.0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-3.0, 3.0)
			var pick2: float = s.r.randf()
			if pick2 < 0.4:
				put_monitor.call(sd * s.r.randf_range(21.0, 26.0), zq, -sd * 0.5, 1.6, true)
			elif pick2 < 0.6:
				s._put("de_flexo", Scenery.xf(Vector3(sd * s.r.randf_range(20.0, 26.0), LOW, zq), -sd * PI * 0.5, Vector3.ONE * 1.8))
			else:
				s._put("de_papelesL", Scenery.xf(Vector3(sd * s.r.randf_range(19.0, 27.0), LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.4, 3.0)))
		z -= s.r.randf_range(13.0, 18.0)
