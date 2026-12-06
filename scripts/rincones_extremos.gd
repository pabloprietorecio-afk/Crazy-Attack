class_name RinconesExtremos
extends RefCounted
## Montaña de hielo, caverna y fondo marino (6 dic 2026; Pablo: «Más escenarios. Ya que no habrá
## límite de número de misiones necesitamos más escenarios y personajes: Montaña de hielo y yeti,
## Caverna, Undersea»). Van por turno detrás de los demás rincones; cada uno con su gigante
## (GigantesExtremos: yeti, murciélago y tiburón) y su ambiente (Ambiente: nevada, motas que
## brillan, burbujas).
##
## Cada uno tiene su propia pista (nunca una carretera):
##   hielo:   una cresta de glaciar con hielo azul agrietado y nieve en los bordes, carámbanos
##   caverna: la vía de las vagonetas de una mina, sobre una cresta de roca y con pasillo de tablas
##   fondo:   la cubierta de un barco hundido (tablas con algas y percebes) sobre un arrecife
## Texturas: tools/gen_extremos.py. Mismo método que rincones_oficios.gd (MultiMesh troceado y el
## dado propio de Scenery: no cambia el trazado del nivel).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID

const SNOW := Color("#F4F8FF")
const SNOW_D := Color("#CFDDF0")
const ICE := Color("#9BDDFF")
const PINE := Color("#2E6B4A")
const PINE_D := Color("#1E4E36")
const BARK := Color("#6A4428")
const WOOD := Color("#9A6A40")
const WOOD_D := Color("#5E3E24")
const IRON := Color("#5A5E66")
const GOLD := Color("#FFC83A")
const ROCK := Color("#6E6478")
const ROCK_D := Color("#4A4256")

static var _mats: Dictionary = {}


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 12) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 12, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


static func cone(pos: Vector3, r: float, h: float, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 10) -> Dictionary:
	return T(cyl(r, h, segs, 0.0), pos, c, Vector3.ONE, rot, kind)


## Material de juguete que se mece con la corriente (algas, medusas, peces)
static func sway_mat(amp: float, speed: float = 1.1, bob: float = 0.0) -> ShaderMaterial:
	var key: String = "sway_%s_%s_%s" % [amp, speed, bob]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/toy_sway.gdshader")
		m.set_shader_parameter("sway_amp", amp)
		m.set_shader_parameter("sway_speed", speed)
		m.set_shader_parameter("bob", bob)
		_mats[key] = m
	return _mats[key]


## La pista: tablero de arriba con la textura de lado a lado, cuerpo hasta el suelo y cantos
static func _deck(s: Scenery, top: Material, body: Material, edge: Material, w: float = HALF * 2 + 0.6) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var t := BoxMesh.new()
	t.size = Vector3(w, 0.3, total)
	s._mesh(t, top, Vector3(0, -0.15, zc))
	if body != null:
		var b := BoxMesh.new()
		b.size = Vector3(w - 0.4, -LOW, total)
		s._mesh(b, body, Vector3(0, -0.3 + LOW * 0.5, zc))
	if edge != null:
		for sd in [-1.0, 1.0]:
			var e := BoxMesh.new()
			e.size = Vector3(0.3, 0.45, total)
			s._mesh(e, edge, Vector3(sd * (w * 0.5), -0.1, zc))


static func _top(name: String, rough: float, w: float = HALF * 2 + 0.6) -> StandardMaterial3D:
	return Scenery.tex(name, 1.0 / w, rough, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0))


## Suelo de más hasta el fondo del nivel (el de Scenery._ground se acaba unos metros antes)
static func _back_floor(s: Scenery, mat: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(460.0, 120.0)
	s._mesh(pm, mat, Vector3(0, LOW - 0.03, -s.total - 60.0))


# ============================================================ MONTAÑA DE HIELO

static func hielo(s: Scenery) -> void:
	var total: float = s.total
	s._ground(Scenery.tex("nieve", 1.0 / 16.0, 0.75), 460.0)
	# cresta del glaciar: hielo azul por arriba, nieve apretada por los lados
	_deck(s, _top("hielo_pista", 0.12), Scenery.tex("nieve", 1.0 / 9.0, 0.8, Color("#E4EEFA")), null)
	# montones de nieve redondeados a lo largo de los bordes y carámbanos colgando
	s._type("hi_borde", Scenery.cached("hi_borde", func() -> Mesh: return Scenery.toy([
		E(Vector3(0, 0.0, 0), Vector3(0.55, 0.32, 1.25), SNOW, Vector3.ZERO, MeshKit.MATTE, 9),
		E(Vector3(0.15, 0.1, 0.8), Vector3(0.35, 0.22, 0.55), SNOW_D, Vector3.ZERO, MeshKit.MATTE, 7)])), null, false, NEAR)
	s._type("hi_carambano", Scenery.cached("hi_carambano", func() -> Mesh: return Scenery.toy([
		cone(Vector3(0, -0.6, 0), 0.16, 1.2, ICE, Vector3(180, 0, 0), MeshKit.PLASTIC, 8),
		cone(Vector3(0.0, -0.45, 0.35), 0.11, 0.9, Color("#C8F0FF"), Vector3(180, 0, 0), MeshKit.PLASTIC, 8),
		cone(Vector3(0.0, -0.3, -0.32), 0.08, 0.6, ICE, Vector3(180, 0, 0), MeshKit.PLASTIC, 8)])), null, false, NEAR)
	var k := [0]
	EscenasNuevas._along(s, 2.1, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("hi_borde", Scenery.xf(Vector3(sd * (HALF + 0.35), 0.02, z), s.r.randf_range(-0.2, 0.2), Vector3(1.0, s.r.randf_range(0.8, 1.3), 1.0)))
			if (k[0] + int(sd)) % 2 == 0:
				s._put("hi_carambano", Scenery.xf(Vector3(sd * (HALF + 0.12), -0.3, z + s.r.randf_range(-0.5, 0.5)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.8, 1.5)))
		k[0] += 1, 32.0)
	_ice_props(s)
	_mountains(s)
	_chairlift(s)


## Abeto nevado: tronco y cuatro pisos de ramas con nieve encima
static func _fir_mesh(snowy: float) -> ArrayMesh:
	var p: Array = [T(cyl(0.35, 2.4, 6), Vector3(0, 1.2, 0), BARK, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 4:
		var y: float = 1.6 + q * 1.55
		var r: float = 2.6 - q * 0.55
		p.append(cone(Vector3(0, y + 1.0, 0), r, 2.4, PINE if q % 2 == 0 else PINE_D, Vector3.ZERO, MeshKit.MATTE, 9))
		p.append(T(cyl(r * 0.82, 0.5, 9, r * 0.45), Vector3(0, y + 0.55 + snowy * 0.2, 0), SNOW, Vector3.ONE, Vector3(0, 15 * q, 0), MeshKit.MATTE))
	p.append(cone(Vector3(0, 8.9, 0), 0.5, 1.2, SNOW, Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Muñeco de nieve de juguete: tres bolas, bufanda, nariz de zanahoria, botones y gorro
static func _snowman_mesh(scarf: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 1.1, 0), Vector3(1.2, 1.1, 1.2), SNOW, Vector3.ZERO, MeshKit.MATTE, 14),
		E(Vector3(0, 2.75, 0), Vector3(0.85, 0.8, 0.85), SNOW, Vector3.ZERO, MeshKit.MATTE, 14),
		E(Vector3(0, 3.95, 0), Vector3(0.6, 0.58, 0.6), SNOW, Vector3.ZERO, MeshKit.MATTE, 14),
		T(cyl(0.68, 0.35, 14), Vector3(0, 3.42, 0), scarf, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.3, 0.9, 0.1), Vector3(0.35, 3.0, 0.6), scarf, Vector3.ONE, Vector3(10, 0, 10), MeshKit.MATTE),
		cone(Vector3(0, 3.95, 0.8), 0.1, 0.55, Color("#FF8A1F"), Vector3(90, 0, 0), MeshKit.PLASTIC, 8),
		T(cyl(0.45, 0.1, 14), Vector3(0, 4.45, 0), Color("#22222A"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(cyl(0.32, 0.6, 14), Vector3(0, 4.75, 0), Color("#22222A"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(cyl(0.33, 0.12, 14), Vector3(0, 4.55, 0), Color("#E2242F"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)]
	for s in [-1.0, 1.0]:
		p.append(E(Vector3(s * 0.2, 4.08, 0.52), Vector3(0.07, 0.07, 0.04), Color("#1A1A22"), Vector3.ZERO, MeshKit.PLASTIC, 6))
		p.append(T(cyl(0.05, 1.5, 6), Vector3(s * 1.2, 3.0, 0), BARK, Vector3.ONE, Vector3(0, 0, s * 60), MeshKit.MATTE))
	for q in 3:
		p.append(E(Vector3(0, 2.4 + q * 0.32, 0.8 - absf(q - 1) * 0.05), Vector3(0.08, 0.08, 0.05), Color("#1A1A22"), Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


## Refugio de montaña: troncos, tejado nevado, chimenea y ventanas encendidas
static func _hut_mesh() -> ArrayMesh:
	var p: Array = [T(bx(7.0, 4.4, 6.0), Vector3(0, 2.2, 0), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 6:
		p.append(T(cyl(0.38, 7.4, 8), Vector3(0, 0.4 + q * 0.72, 3.0), Color("#B07848") if q % 2 else WOOD, Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	for sd in [-1.0, 1.0]:
		p.append(T(bx(4.6, 0.35, 7.2), Vector3(sd * 2.0, 5.8, 0), WOOD_D, Vector3.ONE, Vector3(0, 0, -sd * 34), MeshKit.MATTE))
		p.append(T(bx(4.6, 0.5, 7.4), Vector3(sd * 2.0, 6.15, 0), SNOW, Vector3.ONE, Vector3(0, 0, -sd * 34), MeshKit.MATTE))
		p.append(T(bx(1.3, 1.1, 0.1), Vector3(sd * 2.0, 2.4, 3.42), Color("#FFC24A"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
		p.append(T(bx(1.5, 0.12, 0.2), Vector3(sd * 2.0, 1.8, 3.5), SNOW, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.3, 2.6, 0.15), Vector3(0, 1.3, 3.42), WOOD_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(0.9, 2.4, 0.9), Vector3(2.0, 7.2, -1.4), Color("#8A7A70"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.0, 0.3, 1.0), Vector3(2.0, 8.4, -1.4), SNOW, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(7.6, 0.4, 6.6), Vector3(0, 0.0, 0), SNOW, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Trineo de madera con patines rojos
static func _sled_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 4:
		p.append(T(bx(1.6, 0.12, 0.5), Vector3(0, 0.75, -1.1 + q * 0.62), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.12, 0.12, 3.2), Vector3(sd * 0.7, 0.08, 0), Color("#E2242F"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(T(bx(0.12, 0.7, 0.12), Vector3(sd * 0.7, 0.42, 1.0), Color("#E2242F"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(T(bx(0.12, 0.7, 0.12), Vector3(sd * 0.7, 0.42, -1.0), Color("#E2242F"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
		p.append(T(cyl(0.2, 0.12, 10), Vector3(sd * 0.7, 0.3, 1.65), Color("#E2242F"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC))
	return Scenery.toy(p)


## Esquís clavados en la nieve con los bastones
static func _skis_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(0.4, 5.0, 0.1), Vector3(sd * 0.3, 2.2, 0), c, Vector3.ONE, Vector3(0, 0, sd * 8), MeshKit.PLASTIC))
		p.append(E(Vector3(sd * 0.66, 4.65, 0), Vector3(0.22, 0.25, 0.08), c, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(T(cyl(0.05, 4.0, 6), Vector3(sd * 1.1, 1.8, 0.3), Color("#C8CCD6"), Vector3.ONE, Vector3(0, 0, -sd * 12), MeshKit.PLASTIC))
		p.append(T(cyl(0.3, 0.06, 10), Vector3(sd * 1.0, 0.5, 0.3), Color("#22222A"), Vector3.ONE, Vector3(0, 0, -sd * 12), MeshKit.PLASTIC))
	p.append(E(Vector3(0, 0.0, 0), Vector3(1.4, 0.4, 0.8), SNOW, Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


## Roca con nieve encima
static func _snow_rock_mesh() -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.6, 0), Vector3(2.0, 1.4, 1.6), Color("#7A8292"), Vector3(0, 0, 8), MeshKit.MATTE, 8),
		E(Vector3(0.6, 0.4, 0.9), Vector3(1.1, 0.9, 1.0), Color("#6A7282"), Vector3(0, 30, 0), MeshKit.MATTE, 8),
		E(Vector3(0, 1.55, 0), Vector3(1.6, 0.5, 1.3), SNOW, Vector3(0, 0, 6), MeshKit.MATTE, 10)])


## Grupo de cristales de hielo que brillan un poco
static func _crystal_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for q in 5:
		var a: float = q * 1.4
		var tilt := Vector3(cos(a) * 22.0, 0, sin(a) * 22.0) if q > 0 else Vector3.ZERO
		var h: float = 3.2 if q == 0 else 1.6 + float(q % 3) * 0.5
		var r: float = 0.5 if q == 0 else 0.32
		var base := Vector3(cos(a) * 0.5, 0, sin(a) * 0.5) if q > 0 else Vector3.ZERO
		p.append(T(cyl(r, h, 6), base + Vector3(0, h * 0.45, 0), c, Vector3.ONE, Vector3(tilt.x, 0, tilt.z), MeshKit.PLASTIC))
		p.append(T(cyl(r, h * 0.35, 6, 0.0), base + Vector3(0, h * 0.95, 0), c.lightened(0.3), Vector3.ONE, Vector3(tilt.x, 0, tilt.z), MeshKit.GLOW))
	return Scenery.toy(p)


## Tienda de campaña de expedición, naranja, con vientos
static func _tent_mesh() -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(T(bx(2.4, 0.1, 3.6), Vector3(sd * 0.95, 1.2, 0), Color("#FF7A1F"), Vector3.ONE, Vector3(0, 0, -sd * 52), MeshKit.MATTE))
		p.append(T(cyl(0.03, 3.0, 4), Vector3(sd * 2.2, 1.0, 1.9), Color("#E8E8E8"), Vector3.ONE, Vector3(40, 0, sd * 40), MeshKit.MATTE))
	p.append(T(bx(0.1, 2.0, 0.1), Vector3(0, 1.0, 1.8), Color("#C8CCD6"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	p.append(T(bx(1.2, 1.4, 0.08), Vector3(0, 0.7, 1.75), Color("#2A1A12"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(3.4, 0.25, 4.0), Vector3(0, 2.2, 0), SNOW, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Huella del yeti en la nieve (pisada enorme hundida)
static func _footprint_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.02, 0), Vector3(1.1, 0.06, 1.9), Color("#A8C0E0"), Vector3.ZERO, MeshKit.MATTE, 10)]
	for q in 4:
		p.append(E(Vector3(-0.66 + q * 0.44, 0.02, 2.0), Vector3(0.22, 0.05, 0.35), Color("#A8C0E0"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


static func _ice_props(s: Scenery) -> void:
	for i in 2:
		var sn: float = float(i)
		s._type("hi_abeto%d" % i, Scenery.cached("hi_abeto%d" % i, func() -> Mesh: return _fir_mesh(sn)), null, true)
	var scarves := [Color("#E2242F"), Color("#2FA8FF"), Color("#3FBF3F")]
	for i in scarves.size():
		var sc: Color = scarves[i]
		s._type("hi_munyeco%d" % i, Scenery.cached("hi_munyeco%d" % i, func() -> Mesh: return _snowman_mesh(sc)), null, true, NEAR)
	s._type("hi_refugio", Scenery.cached("hi_refugio", func() -> Mesh: return _hut_mesh()), null, true)
	s._type("hi_trineo", Scenery.cached("hi_trineo", func() -> Mesh: return _sled_mesh()), null, true, NEAR)
	s._type("hi_esquis0", Scenery.cached("hi_esquis0", func() -> Mesh: return _skis_mesh(Color("#FFC21A"))), null, false, NEAR)
	s._type("hi_esquis1", Scenery.cached("hi_esquis1", func() -> Mesh: return _skis_mesh(Color("#E2242F"))), null, false, NEAR)
	s._type("hi_roca", Scenery.cached("hi_roca", func() -> Mesh: return _snow_rock_mesh()), null, true)
	s._type("hi_cristal0", Scenery.cached("hi_cristal0", func() -> Mesh: return _crystal_mesh(Color("#8FE0FF"))), null, false, NEAR)
	s._type("hi_cristal1", Scenery.cached("hi_cristal1", func() -> Mesh: return _crystal_mesh(Color("#B9C8FF"))), null, false, NEAR)
	s._type("hi_tienda", Scenery.cached("hi_tienda", func() -> Mesh: return _tent_mesh()), null, true, NEAR)
	s._type("hi_huella", Scenery.cached("hi_huella", func() -> Mesh: return _footprint_mesh()), null, false, NEAR)
	s._type("hi_monton", Scenery.cached("hi_monton", func() -> Mesh: return Scenery.toy([
		E(Vector3(0, 0, 0), Vector3(2.4, 0.9, 1.8), SNOW, Vector3.ZERO, MeshKit.MATTE, 8),
		E(Vector3(1.4, 0, 0.6), Vector3(1.4, 0.6, 1.2), SNOW_D, Vector3.ZERO, MeshKit.MATTE, 6)])), null, false)
	s._type("hi_abeto_lejos", Scenery.cached("hi_abeto1", func() -> Mesh: return _fir_mesh(1.0)), null, false)
	var hut := [0]
	var f := func(sd: float, zq: float) -> void:
		var x: float = sd * s.r.randf_range(8.5, 28.0)
		var pick: float = s.r.randf()
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.34:
			# bosquecillo de abetos
			for q in s.r.randi_range(2, 4):
				var sc: float = s.r.randf_range(0.9, 1.6)
				var xx: float = x + s.r.randf_range(-4.0, 4.0)
				if absf(xx) < 8.0:
					xx = sd * 8.0
				s._put("hi_abeto%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(xx, LOW, zq + s.r.randf_range(-4, 4)), s.r.randf_range(0, TAU), Vector3.ONE * sc))
		elif pick < 0.44 and hut[0] <= 0:
			var xh: float = sd * s.r.randf_range(17.0, 25.0)
			s._put("hi_refugio", Scenery.xf(Vector3(xh, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.5))
			s._put("hi_trineo", Scenery.xf(Vector3(xh - sd * 7.0, LOW, zq + 4.0), s.r.randf_range(0, TAU), Vector3.ONE * 1.2))
			hut[0] = 5
		elif pick < 0.54:
			s._put("hi_munyeco%d" % s.r.randi_range(0, 2), Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		elif pick < 0.64:
			s._put("hi_roca", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.0, 2.2)))
			if s.r.randf() < 0.5:
				s._put("hi_cristal%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + 2.5, LOW, zq + 1.5), yaw, Vector3.ONE * s.r.randf_range(0.9, 1.4)))
		elif pick < 0.72:
			s._put("hi_cristal%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.2, 2.0)))
		elif pick < 0.79:
			s._put("hi_esquis%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5, Vector3.ONE * 1.1))
		elif pick < 0.86:
			s._put("hi_tienda", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.5, 0.5), Vector3.ONE * 1.3))
		elif pick < 0.93:
			# pisadas del yeti que cruzan la nieve
			for q in 4:
				s._put("hi_huella", Scenery.xf(Vector3(x + q * sd * 2.2, LOW + 0.03, zq + q * 3.2 + (q % 2) * 1.5), 0.25 * sd, Vector3.ONE * 1.1))
		else:
			s._put("hi_trineo", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.2))
		hut[0] -= 1
	EscenasNuevas._sides(s, 18.0, 6.0, 9.5, f)
	# montones de nieve y abetos sueltos también lejos, para que el valle se vea poblado
	var z: float = 30.0
	while z > -s.total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("hi_monton", Scenery.xf(Vector3(sd * s.r.randf_range(30.0, 70.0), LOW, z + s.r.randf_range(-6, 6)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.5, 3.0)))
			if s.r.randf() < 0.6:
				s._put("hi_abeto_lejos", Scenery.xf(Vector3(sd * s.r.randf_range(34.0, 80.0), LOW, z + s.r.randf_range(-6, 6)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 2.4)))
		z -= 13.0


## Cumbres nevadas a los dos lados y al fondo: conos de roca con la nieve por arriba
static func _peak_mesh() -> ArrayMesh:
	var p: Array = [cone(Vector3(0, 0.5, 0), 1.0, 1.0, Color("#7E889A"), Vector3.ZERO, MeshKit.MATTE, 9),
		cone(Vector3(0.0, 0.83, 0.0), 0.38, 0.36, SNOW, Vector3.ZERO, MeshKit.MATTE, 9),
		cone(Vector3(0.25, 0.4, 0.2), 0.6, 0.8, Color("#6E7888"), Vector3(0, 20, 0), MeshKit.MATTE, 7),
		cone(Vector3(0.36, 0.66, 0.28), 0.22, 0.27, SNOW, Vector3(0, 20, 0), MeshKit.MATTE, 7)]
	return Scenery.toy(p)


static func _mountains(s: Scenery) -> void:
	s._type("hi_cumbre", Scenery.cached("hi_cumbre", func() -> Mesh: return _peak_mesh()), null, false, 0.0)
	var z: float = 20.0
	while z > -s.total - 80.0:
		for sd in [-1.0, 1.0]:
			var h: float = s.r.randf_range(50.0, 90.0)
			var w: float = h * s.r.randf_range(0.5, 0.7)
			s._put("hi_cumbre", Scenery.xf(Vector3(sd * s.r.randf_range(120.0, 170.0), LOW - 2.0, z), s.r.randf_range(0, TAU), Vector3(w, h, w)))
		z -= s.r.randf_range(40.0, 60.0)
	for i in 9:
		var h2: float = s.r.randf_range(120.0, 190.0)
		s._put("hi_cumbre", Scenery.xf(Vector3(-240.0 + i * 60.0 + s.r.randf_range(-12, 12), LOW - 2.0, -s.total - 280.0 - s.r.randf_range(0, 60)), s.r.randf_range(0, TAU), Vector3(h2 * 0.55, h2, h2 * 0.55)))


## Telesilla por un lado: torres de acero cada 34 m, el cable y sillas colgando
static func _chairlift(s: Scenery) -> void:
	var sd: float = -1.0 if s.r.randf() < 0.5 else 1.0
	var x: float = sd * 19.0
	var top: float = LOW + 26.0
	s._type("hi_torre", Scenery.cached("hi_torre", func() -> Mesh: return Scenery.toy([
		T(cyl(0.5, 1.0, 10), Vector3(0, 0.5, 0), Color("#9AA4B2"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)])), null, true)
	s._type("hi_cruceta", Scenery.cached("hi_cruceta", func() -> Mesh: return Scenery.toy([
		T(bx(5.0, 0.5, 0.6), Vector3(0, 0, 0), Color("#FFC21A"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(cyl(0.45, 0.4, 12), Vector3(-2.3, -0.3, 0), Color("#22222A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.PLASTIC),
		T(cyl(0.45, 0.4, 12), Vector3(2.3, -0.3, 0), Color("#22222A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.PLASTIC)])), null, false)
	s._type("hi_cable", Scenery.cached("hi_cable", func() -> Mesh: return Scenery.toy([
		T(cyl(0.06, 1.0, 5), Vector3(0, 0, 0), Color("#2A2A30"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE)])), null, false)
	var cols := [Color("#E2242F"), Color("#2FA8FF"), Color("#FFC21A")]
	for i in cols.size():
		var c: Color = cols[i]
		s._type("hi_silla%d" % i, Scenery.cached("hi_silla%d" % i, func() -> Mesh: return Scenery.toy([
			T(cyl(0.06, 3.2, 6), Vector3(0, -1.6, 0), Color("#C8CCD6"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
			T(bx(2.4, 0.25, 1.0), Vector3(0, -3.2, 0.2), c, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
			T(bx(2.4, 1.1, 0.2), Vector3(0, -2.7, -0.3), c, Vector3.ONE, Vector3(-10, 0, 0), MeshKit.PLASTIC),
			T(cyl(0.05, 2.4, 6), Vector3(0, -2.3, 0.75), Color("#C8CCD6"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC),
			T(bx(2.5, 0.12, 1.1), Vector3(0, -3.03, 0.2), SNOW, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false)
	var z: float = 20.0
	var span: float = 34.0
	while z > -s.total - 20.0:
		s._put("hi_torre", Scenery.xf(Vector3(x, LOW, z), 0.0, Vector3(1.0, top - LOW, 1.0)))
		s._put("hi_cruceta", Scenery.xf(Vector3(x, top, z)))
		for cx in [-2.3, 2.3]:
			s._put("hi_cable", Scenery.xf(Vector3(x + cx, top - 0.75, z - span * 0.5), 0.0, Vector3(1.0, 1.0, span)))
		z -= span
	# sillas: subida por un cable y bajada por el otro
	z = 14.0
	while z > -s.total - 10.0:
		s._put("hi_silla%d" % s.r.randi_range(0, 2), Scenery.xf(Vector3(x - 2.3, top - 0.75, z), 0.0))
		s._put("hi_silla%d" % s.r.randi_range(0, 2), Scenery.xf(Vector3(x + 2.3, top - 0.75, z - 6.0), PI))
		z -= 12.0


# ============================================================ CAVERNA

const CAVE_WALL := 34.0


static func caverna(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("suelo_cueva", 1.0 / 12.0, 0.8), 420.0)
	# vía de vagonetas sobre una cresta de roca, con viga de madera en los bordes
	_deck(s, _top("vias_mina", 0.7), Scenery.tex("roca_cueva", 1.0 / 9.0, 0.85), Scenery.flat_mat(WOOD_D, 0.8))
	# postes de la mina junto a la pista con farol encendido, y pies de roca
	s._type("ca_poste", Scenery.cached("ca_poste", func() -> Mesh: return _mine_post_mesh()), null, true, NEAR)
	s._type("ca_farol", Scenery.cached("ca_farol", func() -> Mesh: return _lantern_mesh()), null, false, MID)
	var k := [0]
	EscenasNuevas._along(s, 13.0, func(z: float) -> void:
		var sd: float = -1.0 if k[0] % 2 == 0 else 1.0
		s._put("ca_poste", Scenery.xf(Vector3(sd * (HALF + 0.9), LOW, z), 0.0))
		s._put("ca_farol", Scenery.xf(Vector3(sd * (HALF + 0.9) - sd * 0.55, 3.4, z), 0.0))
		k[0] += 1, 24.0)
	# paredes de roca con pinturas rupestres y estalactitas
	var rock := Scenery.tex("roca_cueva", 1.0 / 14.0, 0.85)
	var len: float = total + 260.0
	for sd in [-1.0, 1.0]:
		var w := BoxMesh.new()
		w.size = Vector3(2.0, 90.0, len)
		s._mesh(w, rock, Vector3(sd * CAVE_WALL, LOW + 45.0, zc - 40.0))
	var back := BoxMesh.new()
	back.size = Vector3(160.0, 90.0, 2.0)
	s._mesh(back, rock, Vector3(0, LOW + 45.0, -total - 52.0))
	_back_floor(s, Scenery.tex("suelo_cueva", 1.0 / 12.0, 0.8))
	_cave_paintings(s)
	_cave_props(s)


## Poste de la mina: madero con riostra y piedras al pie
static func _mine_post_mesh() -> ArrayMesh:
	return Scenery.toy([T(bx(0.55, 11.4, 0.55), Vector3(0, 5.7, 0), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.35, 3.0, 0.35), Vector3(0, 8.8, 0.9), WOOD_D, Vector3.ONE, Vector3(-35, 0, 0), MeshKit.MATTE),
		T(bx(1.4, 0.35, 0.5), Vector3(0, 10.2, 0), WOOD_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0.4, 0.3, 0.3), Vector3(0.7, 0.5, 0.6), ROCK, Vector3.ZERO, MeshKit.MATTE, 8),
		E(Vector3(-0.5, 0.2, -0.3), Vector3(0.5, 0.35, 0.5), ROCK_D, Vector3.ZERO, MeshKit.MATTE, 8)])


## Farol de minero colgando: armazón de hierro y llama que brilla
static func _lantern_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.3, 0.12, 10), Vector3(0, 0.7, 0), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(cyl(0.34, 0.12, 10), Vector3(0, -0.1, 0), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		E(Vector3(0, 0.3, 0), Vector3(0.24, 0.34, 0.24), Color("#FFB84A"), Vector3.ZERO, MeshKit.GLOW, 10),
		T(cyl(0.04, 0.5, 6), Vector3(0, 1.0, 0), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)]
	for q in 4:
		var a: float = q * PI * 0.5 + PI * 0.25
		p.append(T(cyl(0.025, 0.8, 4), Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.3), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	return Scenery.toy(p)


## Estalagmita: cono de roca con anillos y otra pequeña al lado
static func _stalagmite_mesh() -> ArrayMesh:
	return Scenery.toy([cone(Vector3(0, 2.5, 0), 1.2, 5.0, ROCK, Vector3.ZERO, MeshKit.MATTE, 9),
		T(cyl(1.0, 0.4, 9), Vector3(0, 1.2, 0), Color("#857A8E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.6, 0.3, 9), Vector3(0, 2.8, 0), Color("#857A8E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		cone(Vector3(1.3, 1.1, 0.4), 0.6, 2.2, ROCK_D, Vector3(0, 0, -8), MeshKit.MATTE, 8),
		cone(Vector3(-0.9, 0.7, -0.6), 0.45, 1.4, ROCK, Vector3(0, 0, 10), MeshKit.MATTE, 7)])


## Estalactita colgando (apunta hacia abajo desde el origen)
static func _stalactite_mesh() -> ArrayMesh:
	return Scenery.toy([cone(Vector3(0, -4.0, 0), 1.3, 8.0, ROCK, Vector3(180, 0, 0), MeshKit.MATTE, 8),
		cone(Vector3(1.6, -2.4, 0.5), 0.7, 4.8, ROCK_D, Vector3(180, 0, 0), MeshKit.MATTE, 7),
		E(Vector3(0, -8.1, 0), Vector3(0.12, 0.18, 0.12), Color("#9AE8FF"), Vector3.ZERO, MeshKit.GLOW, 6)])


## Racimo de cristales que brillan (amatista, aguamarina, esmeralda)
static func _cave_crystal_mesh(c: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.2, 0), Vector3(1.4, 0.6, 1.2), ROCK_D, Vector3.ZERO, MeshKit.MATTE, 8)]
	for q in 7:
		var a: float = q * 0.9
		var big: bool = q == 0
		var h: float = 4.2 if big else 1.6 + float(q % 3) * 0.7
		var r: float = 0.55 if big else 0.3
		var base := Vector3.ZERO if big else Vector3(cos(a) * 0.8, 0.2, sin(a) * 0.7)
		var rot := Vector3.ZERO if big else Vector3(sin(a) * 30.0, 0, -cos(a) * 30.0)
		p.append(T(cyl(r, h, 6), base + Vector3(0, h * 0.45, 0), c, Vector3.ONE, rot, MeshKit.PLASTIC))
		p.append(T(cyl(r, h * 0.3, 6, 0.0), base + Vector3(0, h * 0.95, 0), c.lightened(0.35), Vector3.ONE, rot, MeshKit.GLOW))
		p.append(T(cyl(r * 0.5, h * 0.8, 6), base + Vector3(0, h * 0.45, 0), c.lightened(0.2), Vector3.ONE, rot, MeshKit.GLOW))
	return Scenery.toy(p)


## Setas que brillan en la oscuridad
static func _glow_shroom_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for q in 4:
		var a: float = q * 1.7
		var h: float = 0.8 + float(q % 3) * 0.5
		var at := Vector3(cos(a) * 0.6 * float(q > 0), 0, sin(a) * 0.6 * float(q > 0))
		p.append(T(cyl(0.12, h, 8), at + Vector3(0, h * 0.5, 0), Color("#E8E2D0"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(E(at + Vector3(0, h, 0), Vector3(0.45 - q * 0.05, 0.22, 0.45 - q * 0.05), c, Vector3.ZERO, MeshKit.GLOW, 10))
	return Scenery.toy(p)


## Vagoneta de mina cargada de pepitas de oro, sobre un tramo de vía
static func _cart_mesh(gold: bool) -> ArrayMesh:
	var p: Array = [T(bx(2.4, 1.6, 3.4), Vector3(0, 1.5, 0), Color("#7A5A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(2.6, 0.2, 3.6), Vector3(0, 2.3, 0), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(2.5, 0.2, 3.5), Vector3(0, 0.75, 0), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)]
	for sd in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.append(T(cyl(0.4, 0.2, 12), Vector3(sd * 1.2, 0.45, sz * 1.1), Color("#2A2A30"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC))
		p.append(T(bx(0.15, 0.15, 6.0), Vector3(sd * 1.2, 0.07, 0), Color("#8A8E96"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	for q in 5:
		p.append(T(bx(3.0, 0.12, 0.4), Vector3(0, 0.02, -2.4 + q * 1.2), WOOD_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	if gold:
		for q in 9:
			var a: float = q * 2.1
			p.append(E(Vector3(cos(a) * 0.7 * float(q % 3) * 0.5, 2.45 + float(q % 2) * 0.2, sin(a) * 1.1 * float(q % 3) * 0.5), Vector3(0.38, 0.3, 0.34), GOLD, Vector3(q * 20, q * 40, 0), MeshKit.PLASTIC, 6))
	else:
		p.append(E(Vector3(0, 2.4, 0), Vector3(1.1, 0.5, 1.6), Color("#3A3440"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Caja de dinamita de juguete con los cartuchos rojos y la mecha
static func _tnt_mesh() -> ArrayMesh:
	var p: Array = [T(bx(2.2, 1.3, 1.5), Vector3(0, 0.65, 0), Color("#B07848"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.4, 0.5, 0.05), Vector3(0, 0.75, 0.77), Color("#E2242F"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 4:
		p.append(T(cyl(0.18, 1.6, 10), Vector3(-0.6 + q * 0.4, 1.4, 0), Color("#E2242F"), Vector3.ONE, Vector3(70, 0, 0), MeshKit.PLASTIC))
	p.append(T(cyl(0.03, 1.2, 4), Vector3(0.9, 1.6, 0.6), Color("#2A2A30"), Vector3.ONE, Vector3(0, 0, 50), MeshKit.MATTE))
	return Scenery.toy(p)


## Pico y pala apoyados en una roca, y un casco de minero con su luz
static func _tools_mesh() -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.5, 0), Vector3(1.3, 0.8, 1.0), ROCK, Vector3.ZERO, MeshKit.MATTE, 8),
		T(cyl(0.08, 3.0, 6), Vector3(0.8, 1.2, 0.5), WOOD, Vector3.ONE, Vector3(0, 0, 30), MeshKit.MATTE),
		T(bx(1.6, 0.18, 0.18), Vector3(0.05, 2.45, 0.5), IRON, Vector3.ONE, Vector3(0, 0, 30 - 90 + 10), MeshKit.PLASTIC),
		T(cyl(0.07, 2.6, 6), Vector3(-0.9, 1.1, 0.4), WOOD, Vector3.ONE, Vector3(0, 0, -25), MeshKit.MATTE),
		T(bx(0.7, 0.9, 0.08), Vector3(-1.4, 0.2, 0.4), IRON, Vector3.ONE, Vector3(0, 0, -25), MeshKit.PLASTIC),
		E(Vector3(1.6, 0.35, -0.6), Vector3(0.6, 0.4, 0.65), Color("#FFC21A"), Vector3.ZERO, MeshKit.PLASTIC, 10),
		E(Vector3(1.6, 0.45, -0.02), Vector3(0.16, 0.16, 0.08), Color("#FFF4C8"), Vector3.ZERO, MeshKit.GLOW, 8)])


## Esqueleto de dinosaurio de juguete medio enterrado (costillas, columna y calavera)
static func _fossil_mesh() -> ArrayMesh:
	var bone := Color("#E8DEC4")
	var p: Array = []
	for q in 9:
		var z: float = -3.0 + q * 0.75
		p.append(E(Vector3(0, 0.3 + sin(q * 0.4) * 0.3, z), Vector3(0.3, 0.25, 0.3), bone, Vector3.ZERO, MeshKit.MATTE, 8))
		if q > 1 and q < 7:
			for sd in [-1.0, 1.0]:
				p.append(T(MeshKit.capsule(0.08, 1.9), Vector3(sd * 0.7, 0.2, z), bone, Vector3.ONE, Vector3(0, 0, sd * 55), MeshKit.MATTE))
	p.append(E(Vector3(0, 0.6, 4.0), Vector3(0.7, 0.55, 1.1), bone, Vector3(10, 0, 0), MeshKit.MATTE, 10))
	p.append(E(Vector3(0.3, 0.8, 4.4), Vector3(0.18, 0.18, 0.1), Color("#2A2026"), Vector3.ZERO, MeshKit.MATTE, 8))
	p.append(E(Vector3(-0.3, 0.8, 4.4), Vector3(0.18, 0.18, 0.1), Color("#2A2026"), Vector3.ZERO, MeshKit.MATTE, 8))
	for q in 5:
		p.append(cone(Vector3(-0.4 + q * 0.2, 0.25, 4.9), 0.06, 0.25, bone, Vector3(180, 0, 0), MeshKit.MATTE, 6))
	p.append(E(Vector3(0, -0.1, 0), Vector3(2.4, 0.4, 4.4), Color("#4A4050"), Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


## Murciélago de juguete colgando cabeza abajo con las alas plegadas
static func _hanging_bat_mesh() -> ArrayMesh:
	var c := Color("#2E2442")
	return Scenery.toy([T(cyl(0.03, 0.6, 4), Vector3(0, -0.3, 0), Color("#1A1420"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, -1.1, 0), Vector3(0.35, 0.6, 0.3), c, Vector3.ZERO, MeshKit.PLASTIC, 10),
		E(Vector3(0, -1.8, 0.05), Vector3(0.28, 0.25, 0.26), c, Vector3.ZERO, MeshKit.PLASTIC, 10),
		cone(Vector3(0.16, -2.1, 0), 0.08, 0.25, c, Vector3(180, 0, 0), MeshKit.PLASTIC, 6),
		cone(Vector3(-0.16, -2.1, 0), 0.08, 0.25, c, Vector3(180, 0, 0), MeshKit.PLASTIC, 6),
		E(Vector3(0.1, -1.75, 0.26), Vector3(0.06, 0.06, 0.03), Color("#FF3A3A"), Vector3.ZERO, MeshKit.GLOW, 6),
		E(Vector3(-0.1, -1.75, 0.26), Vector3(0.06, 0.06, 0.03), Color("#FF3A3A"), Vector3.ZERO, MeshKit.GLOW, 6)])


## Charca subterránea que brilla (agua turquesa con ondas)
static func _pool_mat() -> ShaderMaterial:
	if _mats.has("charca"):
		return _mats["charca"]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float edge = smoothstep(0.82, 1.0, r);
	float ring = 0.5 + 0.5 * sin(r * 28.0 - TIME * 2.2 + wp.x * 0.3);
	vec3 deep = vec3(0.02, 0.22, 0.32);
	vec3 glow = vec3(0.15, 0.85, 0.95);
	vec3 col = mix(glow, deep, smoothstep(0.0, 0.9, r));
	col += ring * 0.08 * (1.0 - edge);
	ALBEDO = mix(col, vec3(0.3, 0.27, 0.34), edge);
	EMISSION = col * (1.0 - edge) * 0.55;
	ROUGHNESS = mix(0.05, 0.9, edge);
	SPECULAR = 0.8;
}
"""
	m.shader = sh
	_mats["charca"] = m
	return m


static func _cave_paintings(s: Scenery) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/pinturas_cueva.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.95
	for i in 4:
		var rc := Rect2(float(i) * 0.25 + 0.002, 0.003, 0.246, 0.994)
		s._type("ca_pintura%d" % i, Scenery.cached("ca_pintura%d" % i, func() -> Mesh: return Hamburgueseria.quad(12.0, 12.0, rc)), m, false)
	var z: float = 0.0
	var i2 := 0
	while z > -s.total - 40.0:
		for sd in [-1.0, 1.0]:
			s._put("ca_pintura%d" % (i2 % 4), Scenery.xf(Vector3(sd * (CAVE_WALL - 1.05), LOW + 7.0, z + (0.0 if sd < 0 else 15.0)), -sd * PI * 0.5))
			i2 += 1
		z -= 30.0


static func _cave_props(s: Scenery) -> void:
	s._type("ca_estalagmita", Scenery.cached("ca_estalagmita", func() -> Mesh: return _stalagmite_mesh()), null, true)
	s._type("ca_estalactita", Scenery.cached("ca_estalactita", func() -> Mesh: return _stalactite_mesh()), null, false)
	var cc := [Color("#B06EFF"), Color("#4FE0FF"), Color("#5CFF9A"), Color("#FF6EC8")]
	for i in cc.size():
		var c: Color = cc[i]
		s._type("ca_cristal%d" % i, Scenery.cached("ca_cristal%d" % i, func() -> Mesh: return _cave_crystal_mesh(c)), null, false)
	s._type("ca_seta0", Scenery.cached("ca_seta0", func() -> Mesh: return _glow_shroom_mesh(Color("#4FE0FF"))), null, false, NEAR)
	s._type("ca_seta1", Scenery.cached("ca_seta1", func() -> Mesh: return _glow_shroom_mesh(Color("#B6FF3B"))), null, false, NEAR)
	s._type("ca_vagoneta0", Scenery.cached("ca_vagoneta0", func() -> Mesh: return _cart_mesh(true)), null, true, NEAR)
	s._type("ca_vagoneta1", Scenery.cached("ca_vagoneta1", func() -> Mesh: return _cart_mesh(false)), null, true, NEAR)
	s._type("ca_tnt", Scenery.cached("ca_tnt", func() -> Mesh: return _tnt_mesh()), null, true, NEAR)
	s._type("ca_herramientas", Scenery.cached("ca_herramientas", func() -> Mesh: return _tools_mesh()), null, true, NEAR)
	s._type("ca_fosil", Scenery.cached("ca_fosil", func() -> Mesh: return _fossil_mesh()), null, false, NEAR)
	s._type("ca_murcielago", Scenery.cached("ca_murcielago", func() -> Mesh: return _hanging_bat_mesh()), null, false, NEAR)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.1
	disc.radial_segments = 24
	disc.rings = 1
	s._type("ca_charca", disc, _pool_mat(), false)
	var f := func(sd: float, zq: float) -> void:
		var x: float = sd * s.r.randf_range(8.0, 27.0)
		var pick: float = s.r.randf()
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.24:
			for q in s.r.randi_range(1, 3):
				s._put("ca_estalagmita", Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3(1.0, s.r.randf_range(0.7, 1.8), 1.0) * s.r.randf_range(0.9, 1.6)))
		elif pick < 0.42:
			s._put("ca_cristal%d" % s.r.randi_range(0, 3), Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.0, 2.1)))
		elif pick < 0.52:
			s._put("ca_seta%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.2, 2.0)))
			s._put("ca_seta%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + 2.0, LOW, zq - 1.5), yaw, Vector3.ONE * s.r.randf_range(0.8, 1.3)))
		elif pick < 0.62:
			s._put("ca_vagoneta%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.2))
		elif pick < 0.69:
			s._put("ca_tnt", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.1))
		elif pick < 0.77:
			s._put("ca_herramientas", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.2))
		elif pick < 0.84:
			s._put("ca_fosil", Scenery.xf(Vector3(sd * maxf(absf(x), 13.0), LOW, zq), s.r.randf_range(-0.5, 0.5), Vector3.ONE * 1.4))
		else:
			var r2: float = s.r.randf_range(3.0, 6.0)
			s._put("ca_charca", Scenery.xf(Vector3(sd * maxf(absf(x), 9.0 + r2), LOW + 0.03, zq), 0.0, Vector3(r2 * 1.4, 1.0, r2)))
			s._put("ca_cristal%d" % s.r.randi_range(0, 3), Scenery.xf(Vector3(sd * (maxf(absf(x), 9.0 + r2) + r2), LOW, zq + 1.0), yaw, Vector3.ONE * 1.2))
	EscenasNuevas._sides(s, 18.0, 5.5, 9.0, f)
	# estalactitas colgando del techo cerca de las paredes, con murciélagos
	var z: float = 20.0
	while z > -s.total - 40.0:
		for sd in [-1.0, 1.0]:
			var xs: float = sd * s.r.randf_range(16.0, 31.0)
			var y0: float = LOW + s.r.randf_range(26.0, 34.0)
			var sc: float = s.r.randf_range(0.9, 1.8)
			s._put("ca_estalactita", Scenery.xf(Vector3(xs, y0, z + s.r.randf_range(-5, 5)), s.r.randf_range(0, TAU), Vector3(1.0, s.r.randf_range(1.0, 1.8), 1.0) * sc))
			if s.r.randf() < 0.4:
				s._put("ca_murcielago", Scenery.xf(Vector3(xs + s.r.randf_range(-3, 3), y0 - 2.0, z + s.r.randf_range(-4, 4)), s.r.randf_range(0, TAU), Vector3.ONE * 1.5))
			# cristales grandes contra la pared
			if s.r.randf() < 0.35:
				s._put("ca_cristal%d" % s.r.randi_range(0, 3), Scenery.xf(Vector3(sd * s.r.randf_range(28.0, 32.0), LOW, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.2, 3.4)))
		z -= 12.0


# ============================================================ FONDO MARINO

const SAND := Color("#E8D4A0")


## Arena o tablas con la red de luz del sol que baila en el fondo (cáusticas): la textura se
## proyecta en el plano XZ del mundo y encima se suman las cáusticas, que se mueven solas.
static func caustic_mat(name: String, scale: Vector2, offset: Vector2, tint: Color = Color.WHITE, strength: float = 0.55) -> ShaderMaterial:
	var key: String = "caus_%s_%s_%s" % [name, scale, offset]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ntex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 scale = vec2(0.1);
uniform vec2 offset = vec2(0.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.55;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float cell(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = fract(sin(vec2(dot(i + g, vec2(127.1, 311.7)), dot(i + g, vec2(269.5, 183.3)))) * 43758.5453);
			o = 0.5 + 0.45 * sin(TIME * 0.9 + 6.2831 * o);
			d = min(d, length(g + o - f));
		}
	}
	return d;
}
void fragment() {
	vec2 uv = wp.xz * scale + offset;
	vec3 c = texture(tex, uv).rgb * tint;
	vec2 q = wp.xz * 0.32;
	float a = cell(q + vec2(TIME * 0.05, 0.0));
	float b = cell(q * 1.35 + vec2(0.0, TIME * 0.07) + 3.1);
	float net = pow(1.0 - min(a, b), 6.0);
	ALBEDO = c;
	NORMAL_MAP = texture(ntex, uv).rgb;
	ROUGHNESS = 0.85;
	EMISSION = vec3(0.55, 0.9, 1.0) * net * strength + c * 0.06;
}
"""
	m.shader = sh
	m.set_shader_parameter("tex", load("res://assets/tex/%s.png" % name))
	if ResourceLoader.exists("res://assets/tex/%s_n.png" % name):
		m.set_shader_parameter("ntex", load("res://assets/tex/%s_n.png" % name))
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("offset", offset)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("strength", strength)
	_mats[key] = m
	return m


## Rayo de luz que baja desde la superficie: lámina vertical que se ve más en el centro y arriba
static func _ray_mat() -> ShaderMaterial:
	if _mats.has("rayo"):
		return _mats["rayo"]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float fall = mix(0.15, 1.0, 1.0 - UV.y);
	float wav = 0.75 + 0.25 * sin(TIME * 0.7 + wp.x * 0.2 + wp.z * 0.05);
	ALBEDO = vec3(0.55, 0.85, 1.0) * pow(side, 1.6) * fall * wav * 0.22;
}
"""
	m.shader = sh
	_mats["rayo"] = m
	return m


static func fondo_marino(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var w: float = HALF * 2 + 0.6
	# arena con la luz que baila
	var pm := PlaneMesh.new()
	pm.size = Vector2(460.0, total + 260.0)
	s._mesh(pm, caustic_mat("arena_mar", Vector2(1.0 / 12.0, 1.0 / 12.0), Vector2.ZERO), Vector3(0, LOW - 0.02, -total * 0.5 - 20.0))
	# cubierta del barco hundido sobre el arrecife; regala de madera a los lados
	var top := BoxMesh.new()
	top.size = Vector3(w, 0.3, total)
	s._mesh(top, caustic_mat("cubierta", Vector2(1.0 / w, 1.0 / w), Vector2(0.5, 0.0), Color.WHITE, 0.4), Vector3(0, -0.15, zc))
	var body := BoxMesh.new()
	body.size = Vector3(w - 0.4, -LOW, total)
	s._mesh(body, Scenery.tex("coral_roca", 1.0 / 7.0, 0.9, Color("#D8C8C0")), Vector3(0, -0.3 + LOW * 0.5, zc))
	for sd in [-1.0, 1.0]:
		var e := BoxMesh.new()
		e.size = Vector3(0.35, 0.55, total)
		s._mesh(e, Scenery.tex("madera_refugio", 1.0 / 3.0, 0.8, Color("#6E5A4A")), Vector3(sd * (w * 0.5), -0.05, zc))
	s._type("fm_poste", Scenery.cached("fm_poste", func() -> Mesh: return Scenery.toy([
		T(cyl(0.14, 1.1, 6), Vector3(0, 0.55, 0), Color("#6E5440"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 1.12, 0), Vector3(0.2, 0.12, 0.2), Color("#6E5440"), Vector3.ZERO, MeshKit.MATTE, 6),
		E(Vector3(0.1, 0.2, 0.08), Vector3(0.18, 0.14, 0.16), Color("#5C9A4A"), Vector3.ZERO, MeshKit.MATTE, 6)])), null, false, NEAR)
	s._type("fm_coral_borde", Scenery.cached("fm_coral_borde", func() -> Mesh: return _branch_coral_mesh(Color("#FF7E8E"), 0.5)), sway_mat(0.05, 1.3), false, NEAR)
	var k := [0]
	EscenasNuevas._along(s, 3.6, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("fm_poste", Scenery.xf(Vector3(sd * (w * 0.5), 0.2, z)))
		if k[0] % 5 == 2:
			var sd2: float = -1.0 if (k[0] / 5) % 2 == 0 else 1.0
			s._put("fm_coral_borde", Scenery.xf(Vector3(sd2 * (w * 0.5 + 0.3), 0.15, z - 1.2), s.r.randf_range(0, TAU), Vector3.ONE * 0.8))
		k[0] += 1, 30.0)
	_sea_props(s)
	_light_rays(s)


## Coral ramificado: tronco y ramas que se abren, con las puntas más claras
static func _branch_coral_mesh(c: Color, sc: float = 1.0) -> ArrayMesh:
	var p: Array = []
	var tip := c.lightened(0.35)
	for q in 7:
		var a: float = q * 0.9
		var lean: float = 15.0 + float(q % 3) * 14.0
		var h: float = (2.2 + float(q % 4) * 0.6) * sc
		var base := Vector3(cos(a) * 0.3, 0, sin(a) * 0.3) * sc
		var rot := Vector3(sin(a) * lean, 0, -cos(a) * lean)
		var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(rot.x), 0, deg_to_rad(rot.z))) * Vector3.UP
		p.append(T(cyl(0.16 * sc, h, 7, 0.1 * sc), base + dir * h * 0.5, c, Vector3.ONE, rot, MeshKit.PLASTIC))
		p.append(E(base + dir * h, Vector3.ONE * 0.16 * sc, tip, Vector3.ZERO, MeshKit.PLASTIC, 6))
		# ramita lateral
		var mid: Vector3 = base + dir * h * 0.55
		var rot2 := rot + Vector3(cos(a) * 40.0, 0, sin(a) * 40.0)
		var dir2: Vector3 = Basis.from_euler(Vector3(deg_to_rad(rot2.x), 0, deg_to_rad(rot2.z))) * Vector3.UP
		p.append(T(cyl(0.1 * sc, h * 0.45, 6, 0.07 * sc), mid + dir2 * h * 0.22, c, Vector3.ONE, rot2, MeshKit.PLASTIC))
		p.append(E(mid + dir2 * h * 0.45, Vector3.ONE * 0.11 * sc, tip, Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


## Coral cerebro: bola achatada con surcos
static func _brain_coral_mesh(c: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.6, 0), Vector3(1.6, 1.1, 1.5), c, Vector3.ZERO, MeshKit.MATTE, 14)]
	for q in 6:
		var a: float = q * 0.55
		p.append(E(Vector3(0, 0.62, 0), Vector3(1.63, 1.12, 0.06), c.darkened(0.3), Vector3(0, rad_to_deg(a), 18.0 * sin(q * 1.7)), MeshKit.MATTE, 14))
	return Scenery.toy(p)


## Abanico de mar: lámina morada de varillas, sobre un pie
static func _fan_mesh(c: Color) -> ArrayMesh:
	var p: Array = [T(cyl(0.12, 1.0, 6), Vector3(0, 0.5, 0), c.darkened(0.3), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 2.6, 0), Vector3(2.2, 1.9, 0.06), c, Vector3.ZERO, MeshKit.MATTE, 14)]
	for q in 7:
		var a: float = -60.0 + q * 20.0
		p.append(T(cyl(0.05, 2.2, 4), Vector3(sin(deg_to_rad(a)) * 1.0, 1.0 + cos(deg_to_rad(a)) * 1.0, 0.06), c.darkened(0.25), Vector3.ONE, Vector3(0, 0, -a), MeshKit.MATTE))
	return Scenery.toy(p)


## Anémona: pie y corona de tentáculos con la punta que brilla
static func _anemone_mesh(c: Color) -> ArrayMesh:
	var p: Array = [T(cyl(0.6, 1.0, 12, 0.75), Vector3(0, 0.5, 0), Color("#E8C8A8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 14:
		var a: float = q * TAU / 14.0
		var rr: float = 0.45 if q % 2 == 0 else 0.25
		var lean: float = 30.0 if q % 2 == 0 else 12.0
		var rot := Vector3(sin(a) * lean, 0, -cos(a) * lean)
		var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(rot.x), 0, deg_to_rad(rot.z))) * Vector3.UP
		var base := Vector3(cos(a) * rr, 1.0, sin(a) * rr)
		p.append(T(MeshKit.capsule(0.09, 1.3), base + dir * 0.6, c, Vector3.ONE, rot, MeshKit.PLASTIC))
		p.append(E(base + dir * 1.25, Vector3.ONE * 0.1, c.lightened(0.5), Vector3.ZERO, MeshKit.GLOW, 6))
	return Scenery.toy(p)


## Alga larga: tallo que sube haciendo eses con hojas a los lados (se mece con la corriente)
static func _kelp_mesh(c: Color, h: float) -> ArrayMesh:
	var p: Array = []
	var n: int = int(h / 1.2)
	for q in n:
		var y: float = q * 1.2
		var x: float = sin(q * 0.8) * 0.25
		p.append(T(cyl(0.1, 1.3, 4), Vector3(x, y + 0.6, 0), c.darkened(0.15), Vector3.ONE, Vector3(0, 0, sin(q * 0.8 + 0.4) * 12.0), MeshKit.MATTE))
		var sd: float = 1.0 if q % 2 == 0 else -1.0
		p.append(E(Vector3(x + sd * 0.55, y + 0.8, 0), Vector3(0.6, 0.18, 0.05), c if q % 3 else c.lightened(0.15), Vector3(0, 0, sd * 35), MeshKit.MATTE, 6))
	p.append(E(Vector3(0, 0.3, 0), Vector3(0.45, 0.3, 0.45), Color("#6A5E50"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Cofre del tesoro abierto lleno de monedas que brillan, con perlas
static func _chest_mesh() -> ArrayMesh:
	var p: Array = [T(bx(3.0, 1.6, 2.0), Vector3(0, 0.8, 0), Color("#7A4A26"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.1, 0.22, 2.1), Vector3(0, 0.3, 0), GOLD.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(3.1, 0.22, 2.1), Vector3(0, 1.4, 0), GOLD.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(3.0, 0.3, 1.6), Vector3(0, 2.2, -1.35), Color("#7A4A26"), Vector3.ONE, Vector3(-70, 0, 0), MeshKit.MATTE),
		T(bx(3.0, 0.9, 0.15), Vector3(0, 2.45, -1.3), Color("#6A3E1E"), Vector3.ONE, Vector3(-70, 0, 0), MeshKit.MATTE),
		E(Vector3(0, 1.62, 0), Vector3(1.4, 0.4, 0.9), GOLD, Vector3.ZERO, MeshKit.GLOW, 10),
		T(bx(0.4, 0.5, 0.1), Vector3(0, 1.0, 1.05), GOLD.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)]
	for q in 8:
		var a: float = q * 0.8
		p.append(T(cyl(0.25, 0.06, 12), Vector3(1.8 + cos(a) * 0.6, 0.05 + float(q % 3) * 0.06, 0.6 + sin(a) * 0.7), GOLD, Vector3.ONE, Vector3(float(q % 2) * 20, 0, 0), MeshKit.GLOW))
	for q in 5:
		p.append(E(Vector3(-1.0 + q * 0.4, 1.95, 0.5), Vector3.ONE * 0.14, Color("#FFF4F8"), Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


## Ancla oxidada con su cadena por el suelo
static func _anchor_mesh() -> ArrayMesh:
	var c := Color("#5A4E4A")
	var p: Array = [T(cyl(0.22, 5.0, 8), Vector3(0, 2.5, 0), c, Vector3.ONE, Vector3(0, 0, 0), MeshKit.PLASTIC),
		T(cyl(0.18, 2.6, 8), Vector3(0, 4.4, 0), c, Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC),
		E(Vector3(0, 5.3, 0), Vector3(0.45, 0.45, 0.12), c, Vector3.ZERO, MeshKit.PLASTIC, 10)]
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.2, 2.2, 8), Vector3(sd * 0.95, 0.55, 0), c, Vector3.ONE, Vector3(0, 0, sd * 60), MeshKit.PLASTIC))
		p.append(cone(Vector3(sd * 1.95, 1.2, 0), 0.4, 0.8, c, Vector3(0, 0, -sd * 20), MeshKit.PLASTIC, 6))
	for q in 8:
		p.append(E(Vector3(0.4 + q * 0.55, 0.12, 0.6 + sin(q * 0.9) * 0.4), Vector3(0.3, 0.12, 0.2), Color("#6A5A52"), Vector3(0, q * 50, 90 * (q % 2)), MeshKit.PLASTIC, 6))
	p.append(E(Vector3(0.2, 0.1, 0.4), Vector3(0.6, 0.3, 0.5), Color("#4E8A44"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Submarino de juguete amarillo varado en la arena
static func _sub_mesh() -> ArrayMesh:
	var y := Color("#FFC21A")
	var p: Array = [E(Vector3(0, 1.4, 0), Vector3(1.4, 1.3, 3.6), y, Vector3.ZERO, MeshKit.PLASTIC, 16),
		T(bx(1.2, 1.4, 1.8), Vector3(0, 2.8, 0.4), y, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(cyl(0.12, 1.4, 8), Vector3(0, 4.1, 0.9), Color("#9AA4B2"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(0.2, 0.2, 0.6), Vector3(0, 4.8, 1.1), Color("#9AA4B2"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		cone(Vector3(0, 1.4, -3.9), 0.5, 0.7, Color("#E2242F"), Vector3(-90, 0, 0), MeshKit.PLASTIC, 8)]
	for q in 3:
		for sd in [-1.0, 1.0]:
			p.append(T(cyl(0.38, 0.12, 14), Vector3(sd * 1.33, 1.6, 1.4 - q * 1.4), Color("#9AA4B2"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC))
			p.append(T(cyl(0.28, 0.14, 14), Vector3(sd * 1.36, 1.6, 1.4 - q * 1.4), Color("#7FE6FF"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.GLOW))
	for q in 3:
		var a: float = q * TAU / 3.0
		p.append(T(bx(0.15, 0.9, 0.3), Vector3(cos(a) * 0.45, 1.4 + sin(a) * 0.45, -4.3), Color("#E2242F"), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)), MeshKit.PLASTIC))
	for sd in [-1.0, 1.0]:
		p.append(T(bx(1.4, 0.12, 0.8), Vector3(sd * 1.8, 1.0, -2.6), y, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	return Scenery.toy(p)


## Escafandra de buzo de latón con tres mirillas y los tornillos
static func _helmet_mesh() -> ArrayMesh:
	var brass := Color("#C8923A")
	var p: Array = [E(Vector3(0, 1.4, 0), Vector3(1.3, 1.3, 1.3), brass, Vector3.ZERO, MeshKit.PLASTIC, 16),
		T(cyl(1.4, 0.5, 16), Vector3(0, 0.25, 0), brass.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC)]
	for a in [0.0, 80.0, -80.0]:
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		p.append(T(cyl(0.55, 0.2, 14), Vector3(0, 1.4, 0) + d * 1.2, brass.lightened(0.2), Vector3.ONE, Vector3(90, a, 0), MeshKit.PLASTIC))
		p.append(T(cyl(0.42, 0.22, 14), Vector3(0, 1.4, 0) + d * 1.24, Color("#1E3A4A"), Vector3.ONE, Vector3(90, a, 0), MeshKit.PLASTIC))
	p.append(E(Vector3(0.6, 2.4, -0.5), Vector3(0.3, 0.2, 0.3), Color("#4E8A44"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Barco de juguete hundido, escorado y medio enterrado, con el mástil roto
static func _wreck_mesh() -> ArrayMesh:
	var hull := Color("#8A5A3A")
	var p: Array = [E(Vector3(0, 0.8, 0), Vector3(2.2, 1.4, 5.0), hull, Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(bx(3.6, 0.2, 7.6), Vector3(0, 1.9, 0), Color("#B08458"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.2, 4.0, 8), Vector3(0, 3.9, 0.6), Color("#6A4428"), Vector3.ONE, Vector3(0, 0, 8), MeshKit.MATTE),
		T(cyl(0.18, 3.0, 8), Vector3(1.6, 0.5, 3.6), Color("#6A4428"), Vector3.ONE, Vector3(80, 30, 0), MeshKit.MATTE),
		T(bx(2.6, 2.0, 0.06), Vector3(0.4, 4.2, 0.6), Color("#E8DEC4"), Vector3.ONE, Vector3(0, 0, 20), MeshKit.MATTE),
		E(Vector3(0, -0.2, 0), Vector3(3.6, 0.6, 6.0), SAND, Vector3.ZERO, MeshKit.MATTE, 10)]
	for q in 4:
		p.append(T(cyl(0.3, 0.12, 12), Vector3(2.0, 1.1, -2.4 + q * 1.5), Color("#2A2A30"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.PLASTIC))
	p.append(E(Vector3(-1.2, 1.4, -1.6), Vector3(0.6, 0.5, 0.6), Color("#5C9A4A"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Medusa que brilla: campana translúcida y tentáculos que cuelgan
static func _jelly_mesh(c: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 2.4, 0), Vector3(1.1, 0.75, 1.1), c, Vector3.ZERO, MeshKit.GLOW, 14),
		E(Vector3(0, 2.1, 0), Vector3(0.95, 0.3, 0.95), c.lightened(0.4), Vector3.ZERO, MeshKit.PLASTIC, 12)]
	for q in 8:
		var a: float = q * TAU / 8.0
		p.append(T(cyl(0.05, 2.2, 4), Vector3(cos(a) * 0.6, 0.9, sin(a) * 0.6), c.lightened(0.2), Vector3.ONE, Vector3(sin(a) * 8.0, 0, cos(a) * 8.0), MeshKit.PLASTIC))
	for q in 4:
		var a2: float = q * TAU / 4.0 + 0.4
		p.append(T(bx(0.2, 1.6, 0.05), Vector3(cos(a2) * 0.25, 1.2, sin(a2) * 0.25), c, Vector3.ONE, Vector3(0, rad_to_deg(a2), 6), MeshKit.GLOW))
	return Scenery.toy(p)


## Banco de peces de juguete (varios en formación, todos mirando al mismo lado)
static func _fish_school_mesh(a: Color, b: Color) -> ArrayMesh:
	var p: Array = []
	for q in 9:
		var at := Vector3(sin(q * 2.3) * 2.2, cos(q * 1.7) * 1.2, (q % 3) * 1.3 - 1.3)
		var c: Color = a if q % 2 else b
		p.append(E(at, Vector3(0.22, 0.42, 0.75), c, Vector3.ZERO, MeshKit.PLASTIC, 7))
		p.append(cone(at + Vector3(0, 0, -0.85), 0.36, 0.5, c.darkened(0.2), Vector3(90, 0, 0), MeshKit.PLASTIC, 6))
		p.append(E(at + Vector3(0.18, 0.08, 0.45), Vector3(0.08, 0.1, 0.1), Color("#1A1A22"), Vector3.ZERO, MeshKit.PLASTIC, 4))
		p.append(E(at + Vector3(-0.18, 0.08, 0.45), Vector3(0.08, 0.1, 0.1), Color("#1A1A22"), Vector3.ZERO, MeshKit.PLASTIC, 4))
	return Scenery.toy(p)


## Erizo de mar: bola oscura llena de púas
static func _urchin_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.45, 0), Vector3(0.6, 0.5, 0.6), Color("#3A2A4E"), Vector3.ZERO, MeshKit.MATTE, 10)]
	for q in 22:
		var y: float = 1.0 - (float(q) + 0.5) / 22.0 * 1.4
		var rr: float = sqrt(maxf(0.0, 1.0 - y * y))
		var a: float = q * 2.39996
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		var rot: Vector3 = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).get_euler() * 57.2958 + Vector3(-90, 0, 0)
		p.append(cone(Vector3(0, 0.45, 0) + d * 0.9, 0.05, 0.9, Color("#5A3A7A"), rot, MeshKit.PLASTIC, 4))
	return Scenery.toy(p)


## Estrella de mar y concha juntas
static func _star_shell_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for q in 5:
		var a: float = q * TAU / 5.0
		p.append(E(Vector3(cos(a) * 0.55, 0.1, sin(a) * 0.55), Vector3(0.55, 0.12, 0.2), c, Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 8))
	p.append(E(Vector3(0, 0.12, 0), Vector3(0.3, 0.14, 0.3), c, Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(E(Vector3(1.6, 0.25, 0.6), Vector3(0.6, 0.28, 0.5), Color("#FFE8F0"), Vector3(0, 30, 0), MeshKit.PLASTIC, 10))
	for q in 5:
		p.append(T(bx(0.05, 0.06, 0.9), Vector3(1.4 + q * 0.1, 0.42, 0.6), Color("#E8B8C8"), Vector3.ONE, Vector3(0, 30 + (q - 2) * 12, 0), MeshKit.MATTE))
	return Scenery.toy(p)


## Roca de arrecife con coral pegado
static func _reef_rock_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.8, 0), Vector3(2.4, 1.6, 2.0), Color("#8A7A8A"), Vector3(0, 0, 6), MeshKit.MATTE, 8),
		E(Vector3(1.2, 0.5, 1.0), Vector3(1.3, 1.0, 1.1), Color("#7A6A7A"), Vector3(0, 30, 0), MeshKit.MATTE, 8),
		E(Vector3(-0.5, 2.2, 0.4), Vector3(0.8, 0.4, 0.7), Color("#FF9E4A"), Vector3.ZERO, MeshKit.MATTE, 10),
		E(Vector3(0.8, 1.9, -0.6), Vector3(0.5, 0.35, 0.5), Color("#A06ED8"), Vector3.ZERO, MeshKit.MATTE, 10),
		E(Vector3(-1.4, 1.2, 1.2), Vector3(0.45, 0.3, 0.4), Color("#FFE04A"), Vector3.ZERO, MeshKit.MATTE, 8)]
	return Scenery.toy(p)


static func _sea_props(s: Scenery) -> void:
	var corals := [Color("#FF7E8E"), Color("#FF9E4A"), Color("#B07CFF"), Color("#FFE04A")]
	for i in corals.size():
		var c: Color = corals[i]
		s._type("fm_coral%d" % i, Scenery.cached("fm_coral%d" % i, func() -> Mesh: return _branch_coral_mesh(c)), sway_mat(0.02, 1.2), false)
	s._type("fm_cerebro0", Scenery.cached("fm_cerebro0", func() -> Mesh: return _brain_coral_mesh(Color("#E8A86E"))), null, true)
	s._type("fm_cerebro1", Scenery.cached("fm_cerebro1", func() -> Mesh: return _brain_coral_mesh(Color("#9ACD6E"))), null, true)
	s._type("fm_abanico0", Scenery.cached("fm_abanico0", func() -> Mesh: return _fan_mesh(Color("#B05ED8"))), sway_mat(0.015, 0.9), false)
	s._type("fm_abanico1", Scenery.cached("fm_abanico1", func() -> Mesh: return _fan_mesh(Color("#FF5E7E"))), sway_mat(0.015, 0.9), false)
	s._type("fm_anemona0", Scenery.cached("fm_anemona0", func() -> Mesh: return _anemone_mesh(Color("#FF6EC8"))), sway_mat(0.06, 1.6), false, NEAR)
	s._type("fm_anemona1", Scenery.cached("fm_anemona1", func() -> Mesh: return _anemone_mesh(Color("#6EFFC8"))), sway_mat(0.06, 1.6), false, NEAR)
	s._type("fm_alga0", Scenery.cached("fm_alga0", func() -> Mesh: return _kelp_mesh(Color("#3E9A4A"), 12.0)), sway_mat(0.004, 0.8), false)
	s._type("fm_alga1", Scenery.cached("fm_alga1", func() -> Mesh: return _kelp_mesh(Color("#7AA83A"), 8.0)), sway_mat(0.007, 0.9), false)
	s._type("fm_cofre", Scenery.cached("fm_cofre", func() -> Mesh: return _chest_mesh()), null, true, NEAR)
	s._type("fm_ancla", Scenery.cached("fm_ancla", func() -> Mesh: return _anchor_mesh()), null, true, NEAR)
	s._type("fm_submarino", Scenery.cached("fm_submarino", func() -> Mesh: return _sub_mesh()), null, true)
	s._type("fm_escafandra", Scenery.cached("fm_escafandra", func() -> Mesh: return _helmet_mesh()), null, true, NEAR)
	s._type("fm_barco", Scenery.cached("fm_barco", func() -> Mesh: return _wreck_mesh()), null, true)
	s._type("fm_medusa0", Scenery.cached("fm_medusa0", func() -> Mesh: return _jelly_mesh(Color("#FF7EC8"))), sway_mat(0.0, 1.0, 0.6), false)
	s._type("fm_medusa1", Scenery.cached("fm_medusa1", func() -> Mesh: return _jelly_mesh(Color("#9A8EFF"))), sway_mat(0.0, 1.0, 0.6), false)
	s._type("fm_peces0", Scenery.cached("fm_peces0", func() -> Mesh: return _fish_school_mesh(Color("#FF8A1F"), Color("#FFFFFF"))), sway_mat(0.01, 2.0, 0.35), false)
	s._type("fm_peces1", Scenery.cached("fm_peces1", func() -> Mesh: return _fish_school_mesh(Color("#2FA8FF"), Color("#FFE04A"))), sway_mat(0.01, 2.0, 0.35), false)
	s._type("fm_erizo", Scenery.cached("fm_erizo", func() -> Mesh: return _urchin_mesh()), null, false, NEAR)
	s._type("fm_estrella0", Scenery.cached("fm_estrella0", func() -> Mesh: return _star_shell_mesh(Color("#FF6E4A"))), null, false, NEAR)
	s._type("fm_estrella1", Scenery.cached("fm_estrella1", func() -> Mesh: return _star_shell_mesh(Color("#FFC21A"))), null, false, NEAR)
	s._type("fm_roca", Scenery.cached("fm_roca", func() -> Mesh: return _reef_rock_mesh()), null, true)
	s._type("fm_roca_lejos", Scenery.cached("fm_roca", func() -> Mesh: return _reef_rock_mesh()), null, false)
	s._type("fm_alga_lejos", Scenery.cached("fm_alga0", func() -> Mesh: return _kelp_mesh(Color("#3E9A4A"), 12.0)), sway_mat(0.004, 0.8), false)
	var big := [0]
	var f := func(sd: float, zq: float) -> void:
		var x: float = sd * s.r.randf_range(8.0, 27.0)
		var pick: float = s.r.randf()
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.2:
			# jardín de coral
			for q in s.r.randi_range(2, 4):
				var xx: float = x + s.r.randf_range(-3.5, 3.5)
				if absf(xx) < 7.5:
					xx = sd * 7.5
				s._put("fm_coral%d" % s.r.randi_range(0, 3), Scenery.xf(Vector3(xx, LOW, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.9)))
			s._put("fm_cerebro%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + sd * 2.0, LOW, zq + 2.0), yaw, Vector3.ONE * s.r.randf_range(0.8, 1.4)))
		elif pick < 0.32:
			for q in s.r.randi_range(2, 5):
				s._put("fm_alga%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.5)))
		elif pick < 0.4:
			s._put("fm_abanico%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.0, 1.6)))
			s._put("fm_anemona%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + sd * 2.5, LOW, zq + 1.5), yaw, Vector3.ONE * s.r.randf_range(0.9, 1.3)))
		elif pick < 0.47:
			s._put("fm_cofre", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.5, 0.5), Vector3.ONE * 1.2))
		elif pick < 0.53:
			s._put("fm_ancla", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.2, 0.0, s.r.randf_range(-0.3, 0.3)))
		elif pick < 0.6 and big[0] <= 0:
			var xb: float = sd * maxf(absf(x), 14.0)
			if s.r.randf() < 0.5:
				s._put("fm_submarino", Scenery.xf(Vector3(xb, LOW, zq), s.r.randf_range(-0.5, 0.5), Vector3.ONE * 1.3, 0.0, s.r.randf_range(-0.15, 0.15)))
			else:
				s._put("fm_barco", Scenery.xf(Vector3(xb, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.5, 0.0, sd * 0.35))
			big[0] = 4
		elif pick < 0.66:
			s._put("fm_escafandra", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.1, 0.0, 0.25))
		elif pick < 0.74:
			s._put("fm_erizo", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(0.9, 1.4)))
			s._put("fm_estrella%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + 2.0, LOW + 0.02, zq - 1.0), yaw, Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		elif pick < 0.86:
			s._put("fm_roca", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(0.9, 1.8)))
		else:
			s._put("fm_estrella%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW + 0.02, zq), yaw, Vector3.ONE * s.r.randf_range(1.0, 1.5)))
		big[0] -= 1
	EscenasNuevas._sides(s, 18.0, 5.5, 9.0, f)
	# lo que flota: medusas y bancos de peces a media agua, a los lados de la pista
	var z: float = 10.0
	while z > -s.total - 40.0:
		var sd2: float = -1.0 if s.r.randf() < 0.5 else 1.0
		if s.r.randf() < 0.5:
			s._put("fm_medusa%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(sd2 * s.r.randf_range(9.0, 24.0), LOW + s.r.randf_range(6.0, 14.0), z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.5), s.r.randf_range(-0.2, 0.2)))
		else:
			var yaw2: float = 0.0 if s.r.randf() < 0.5 else PI
			s._put("fm_peces%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(sd2 * s.r.randf_range(10.0, 24.0), LOW + s.r.randf_range(4.0, 11.0), z), yaw2 + s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		z -= s.r.randf_range(9.0, 15.0)
	# bosque de algas y rocas lejos, para que el fondo no se vea vacío
	z = 30.0
	while z > -s.total - 60.0:
		for sd3 in [-1.0, 1.0]:
			if s.r.randf() < 0.6:
				s._put("fm_alga_lejos", Scenery.xf(Vector3(sd3 * s.r.randf_range(30.0, 70.0), LOW, z + s.r.randf_range(-6, 6)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 2.4)))
			if s.r.randf() < 0.6:
				s._put("fm_roca_lejos", Scenery.xf(Vector3(sd3 * s.r.randf_range(32.0, 80.0), LOW, z + s.r.randf_range(-6, 6)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(2.0, 4.0)))
		z -= 12.0


static func _light_rays(s: Scenery) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.center_offset = Vector3(0, -0.5, 0)
	s._type("fm_rayo", q, _ray_mat(), false, 0.0)
	var z: float = 20.0
	while z > -s.total - 60.0:
		var sd: float = -1.0 if s.r.randf() < 0.5 else 1.0
		var w: float = s.r.randf_range(3.0, 7.0)
		var t := Transform3D(Basis.from_euler(Vector3(0, s.r.randf_range(-0.6, 0.6), sd * 0.35)) * Basis.from_scale(Vector3(w, 60.0, 1.0)), Vector3(sd * s.r.randf_range(8.0, 40.0), LOW + 52.0, z))
		s._put("fm_rayo", t)
		z -= s.r.randf_range(8.0, 16.0)
