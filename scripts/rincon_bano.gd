class_name RinconBano
extends RefCounted
## El baño (7 dic 2026; Pablo: «Intentemos darle a los escenarios un orden. Empezamos en el
## dormitorio cuando nos levantamos. Pasamos al baño (nuevo escenario). De ahí a desayunar a la
## cocina...»). Es la misión 2 del día, entre el dormitorio y la cocina.
##
## La pista es una toalla de rizo tendida a lo largo del borde de una bañera enorme:
##   a la izquierda, el agua de la bañera con islas de espuma, patitos de goma, barquitos, esponjas
##   y botes de champú en el borde de enfrente (el gigante de ese lado sale del agua);
##   a la derecha, el suelo de mosaico con la alfombrilla, zapatillas, el váter, el lavabo con su
##   espejo, el cesto de la ropa, la báscula y los rollos de papel.
## Al fondo, la ventana con el sol de la mañana. Pompas de jabón en el aire (Ambiente).
## Texturas: tools/gen_bano.py. Gigante: el váter zombi (scripts/gigantes_bano.gd). Enemigos
## pequeños: patitos de goma y tubos de pasta de dientes (scripts/enemigos_bano.gd).
## Mismo método que los demás rincones (MultiMesh troceado y dado propio de Scenery: no cambia el
## trazado del nivel).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID
const WALL_X := 36.0
## Altura del agua de la bañera (a la izquierda de la pista)
const WATER_Y := -1.7
## Borde de enfrente de la bañera
const FAR_RIM := -30.0

const CHROME := Color("#DCE3EC")
const WHITE := Color("#F8F8F4")
const ENAMEL := Color("#F6F6F2")
const DUCK := Color("#FFD21E")
const BEAK := Color("#FF7A1A")
const INK := Color("#1E1A24")
const PASTEL := [Color("#FF8FB1"), Color("#7FD8F0"), Color("#B6E86A"), Color("#C9A2F0"), Color("#FFB45A")]


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 14) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 16, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


static func toy(p: Array) -> ArrayMesh:
	return Scenery.toy(p)


static func _ty(s: Scenery, name: String, maker: Callable, shadow: bool = true, range_end: float = MID, mat: Material = null) -> void:
	s._type(name, Scenery.cached(name, maker), mat, shadow, range_end)


static func _solo(s: Scenery, mesh: Mesh, pos: Vector3, yaw: float = 0.0, sc: float = 1.0) -> MeshInstance3D:
	var mi := s._mesh(mesh, null, pos, false)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	return mi


# ============================================================ EL BAÑO

static func bano(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("bano_suelo", 1.0 / 9.0, 0.3, Color.WHITE, 1.0), 420.0)
	# la toalla (la pista) sobre el borde ancho de la bañera, que baja hasta el suelo por la derecha
	var w: float = HALF * 2 + 0.6
	var towel := BoxMesh.new()
	towel.size = Vector3(w, 0.32, total)
	s._mesh(towel, Scenery.tex("bano_toalla", 1.0 / w, 0.95, Color.WHITE, 1.4, Vector3(0.5, 0.0, 0.0)), Vector3(0, -0.16, zc))
	var enamel := Scenery.tex("bano_esmalte", 1.0 / 6.0, 0.12)
	var rim := BoxMesh.new()
	rim.size = Vector3(w + 1.2, 0.9, total)
	s._mesh(rim, enamel, Vector3(-0.3, -0.77, zc))
	var side := BoxMesh.new()
	side.size = Vector3(w - 0.4, -LOW - 1.2, total)
	s._mesh(side, enamel, Vector3(0.2, LOW + (-LOW - 1.2) * 0.5, zc))
	# canto redondeado del borde, a la derecha (cae hacia el suelo) y a la izquierda (al agua)
	for sd in [-1.0, 1.0]:
		var lip := MeshKit.cylinder(0.5, total, 14)
		var lm := s._mesh(lip, enamel, Vector3(sd * (HALF + 0.55), -0.75, zc))
		lm.rotation.x = PI * 0.5
	# flecos de la toalla que cuelgan por los dos lados, cada 0,5 m
	_ty(s, "ba_fleco", func() -> Mesh: return toy([
		T(bx(0.06, 0.55, 0.38), Vector3(0, -0.27, 0), Color("#1E8EA0"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]), false, NEAR)
	EscenasNuevas._along(s, 0.5, func(z: float) -> void:
		for sd2 in [-1.0, 1.0]:
			s._put("ba_fleco", Scenery.xf(Vector3(sd2 * (HALF + 0.32), -0.05, z))), 28.0)
	# zócalo de la bañera junto al suelo y patas de garra doradas
	_ty(s, "ba_pata", func() -> Mesh: return _claw_foot_mesh(), true)
	EscenasNuevas._along(s, 24.0, func(z: float) -> void:
		s._put("ba_pata", Scenery.xf(Vector3(HALF + 0.1, LOW, z), PI * 0.5)), 20.0)
	_agua(s)
	_bano_agua_props(s)
	_bano_suelo_props(s)
	_bano_paredes(s)


## El agua de la bañera: superficie azul clara con islas de espuma que se mueven y destellos;
## el borde de enfrente de la bañera, de esmalte, junto a la pared
static func _agua(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var width: float = -FAR_RIM - HALF - 0.3
	var water := PlaneMesh.new()
	water.size = Vector2(width + 2.0, total + 300.0)
	s._mesh(water, _water_mat(), Vector3(-(HALF + 0.3) - width * 0.5, WATER_Y, zc - 60.0))
	var enamel := Scenery.tex("bano_esmalte", 1.0 / 6.0, 0.12)
	var far := BoxMesh.new()
	far.size = Vector3(3.0, -LOW + 1.2, total + 300.0)
	s._mesh(far, enamel, Vector3(FAR_RIM - 1.5, LOW + (-LOW + 1.2) * 0.5 - 0.7, zc - 60.0))
	var far_lip := MeshKit.cylinder(1.5, total + 300.0, 16)
	var fl := s._mesh(far_lip, enamel, Vector3(FAR_RIM - 1.5, -0.1, zc - 60.0))
	fl.rotation.x = PI * 0.5


static func _water_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh(i), hh(i + vec2(1, 0)), f.x), mix(hh(i + vec2(0, 1)), hh(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 q = wp.xz;
	float n = vn(q * 0.12 + vec2(TIME * 0.05, TIME * 0.02)) * 0.65 + vn(q * 0.45 - vec2(TIME * 0.08, 0.0)) * 0.35;
	// más espuma pegada al borde de la pista (donde cae el agua de los soldados) y lejos, islas sueltas
	float near_rim = 1.0 - smoothstep(0.0, 3.2, -4.3 - wp.x);
	float foam = smoothstep(0.6, 0.68, n + near_rim * 0.35);
	float bub = step(0.82, vn(q * 2.4 + vec2(0.0, TIME * 0.3))) * foam;
	vec3 shallow = vec3(0.62, 0.9, 0.96);
	vec3 deep = vec3(0.36, 0.74, 0.92);
	vec3 c = mix(shallow, deep, smoothstep(2.0, 20.0, -4.3 - wp.x));
	// ondas suaves
	float rip = sin(wp.z * 0.7 + TIME * 1.6 + sin(wp.x * 0.5) * 1.5) * 0.5 + 0.5;
	c += vec3(0.05) * rip;
	vec3 fc = mix(vec3(1.0), vec3(0.86, 0.94, 1.0), bub);
	c = mix(c, fc, foam);
	vec2 g = floor(q * 1.4);
	float sp = step(0.99, hh(g + floor(TIME * 3.0))) * (1.0 - foam);
	ALBEDO = c;
	EMISSION = vec3(sp * 1.2) + c * 0.12;
	ROUGHNESS = mix(0.06, 0.7, foam);
	SPECULAR = 0.6;
}
"""
	m.shader = sh
	return m


# ------------------------------------------------------------ en el agua

static func _duck_mesh(c: Color, big: bool = false) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.7, 0), Vector3(1.3, 0.85, 1.6), c, Vector3.ZERO, MeshKit.PLASTIC, 14),
		E(Vector3(0, 1.0, -1.35), Vector3(0.5, 0.6, 0.4), c, Vector3(-40, 0, 0), MeshKit.PLASTIC, 12),
		E(Vector3(0, 2.0, 0.75), Vector3(0.8, 0.78, 0.78), c, Vector3.ZERO, MeshKit.PLASTIC, 12),
		E(Vector3(0, 1.85, 1.5), Vector3(0.42, 0.16, 0.38), BEAK, Vector3(10, 0, 0), MeshKit.PLASTIC, 12)]
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 0.95, 0.85, 0.1), Vector3(0.25, 0.45, 0.85), c.darkened(0.08), Vector3(0, sd * 10, sd * 20), MeshKit.PLASTIC, 10))
		p.append(E(Vector3(sd * 0.36, 2.22, 1.38), Vector3(0.14, 0.17, 0.08), WHITE, Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(E(Vector3(sd * 0.36, 2.22, 1.45), Vector3(0.08, 0.1, 0.05), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
	if big:
		# pañuelo de marinero al cuello
		p.append(T(cyl(0.72, 0.2, 18), Vector3(0, 1.4, 0.65), Color("#2F6ED8")))
	return toy(p)


static func _foam_mesh(seed_v: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var p: Array = []
	for k in 8:
		var a: float = r.randf() * TAU
		var d: float = r.randf_range(0.0, 2.2)
		var rad: float = r.randf_range(0.6, 1.3) * (1.2 - d * 0.2)
		p.append(E(Vector3(cos(a) * d, rad * 0.45 + r.randf_range(0.0, 0.5), sin(a) * d), Vector3(rad, rad * 0.8, rad), Color(1, 1, 1), Vector3.ZERO, MeshKit.COTTON, 9))
	return toy(p)


static func _boat_mesh() -> ArrayMesh:
	var hull := Color("#E2242F")
	var p: Array = [T(bx(1.8, 0.8, 3.6), Vector3(0, 0.3, 0), hull),
		T(cyl(0.9, 0.8, 3), Vector3(0, 0.3, 1.8), hull, Vector3(1.0, 1.0, 1.2), Vector3(0, 30, 0)),
		T(bx(1.9, 0.15, 3.7), Vector3(0, 0.72, 0), WHITE),
		T(bx(1.2, 0.8, 1.4), Vector3(0, 1.1, -0.5), Color("#F2C21A")),
		T(cyl(0.08, 3.0, 6), Vector3(0, 2.1, 0.5), Color("#8A5A32")),
		T(cyl(1.1, 2.2, 3), Vector3(0, 2.4, 0.9), WHITE, Vector3(0.08, 1.0, 1.0), Vector3(0, 90, 0), MeshKit.MATTE)]
	for q in 3:
		p.append(T(cyl(0.18, 0.12, 10), Vector3(0.96, 0.4, -1.0 + q * 0.9), Color("#9ED8FF"), Vector3.ONE, Vector3(0, 0, 90)))
	return toy(p)


static func _sponge_mesh(c: Color) -> ArrayMesh:
	var p: Array = [T(bx(2.4, 1.0, 1.6), Vector3(0, 0.4, 0), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	# agujeros
	for k in 9:
		p.append(E(Vector3(-0.9 + (k % 3) * 0.9, 0.92, -0.5 + (k / 3) * 0.5), Vector3(0.16, 0.05, 0.12), c.darkened(0.3), Vector3.ZERO, MeshKit.MATTE, 8))
	return toy(p)


static func _bottle_mesh(c: Color, cap: Color, tall: float) -> ArrayMesh:
	var p: Array = [T(cyl(1.0, tall, 18), Vector3(0, tall * 0.5, 0), c, Vector3(1.0, 1.0, 0.65)),
		E(Vector3(0, tall, 0), Vector3(1.0, 0.35, 0.65), c, Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(cyl(0.45, 0.8, 14), Vector3(0, tall + 0.5, 0), cap),
		T(bx(1.4, tall * 0.45, 0.1), Vector3(0, tall * 0.5, 0.64), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.0, 0.25, 0.12), Vector3(0, tall * 0.56, 0.66), cap, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.8, 0.12, 0.12), Vector3(0, tall * 0.44, 0.66), c.darkened(0.3), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	return toy(p)


static func _soap_mesh() -> ArrayMesh:
	return toy([T(bx(2.4, 0.3, 1.6), Vector3(0, 0.15, 0), Color("#9ED8FF")),
		E(Vector3(0, 0.55, 0), Vector3(1.0, 0.35, 0.65), Color("#FFB3C9"), Vector3.ZERO, MeshKit.PLASTIC, 14),
		E(Vector3(0.6, 0.95, 0.2), Vector3(0.35, 0.3, 0.35), Color(1, 1, 1), Vector3.ZERO, MeshKit.COTTON, 10),
		E(Vector3(0.2, 1.05, -0.2), Vector3(0.25, 0.22, 0.25), Color(1, 1, 1), Vector3.ZERO, MeshKit.COTTON, 10)])


static func _bano_agua_props(s: Scenery) -> void:
	_ty(s, "ba_pato", func() -> Mesh: return _duck_mesh(DUCK), true)
	_ty(s, "ba_patoR", func() -> Mesh: return _duck_mesh(Color("#FF6F9A")), true)
	_ty(s, "ba_patoG", func() -> Mesh: return _duck_mesh(DUCK, true), true)
	_ty(s, "ba_barco", func() -> Mesh: return _boat_mesh(), true)
	_ty(s, "ba_esponja", func() -> Mesh: return _sponge_mesh(Color("#FF9ACB")), true, NEAR)
	_ty(s, "ba_esponjaV", func() -> Mesh: return _sponge_mesh(Color("#B6E86A")), true, NEAR)
	for k in 3:
		var sv: int = k
		_ty(s, "ba_espuma%d" % k, func() -> Mesh: return _foam_mesh(sv * 17 + 3), false)
	# junto a la pista: espuma pegada al borde y patitos pequeños
	var z: float = 10.0
	while z > -s.total + 10.0:
		var pick: float = s.r.randf()
		var x: float = -(HALF + 1.6 + s.r.randf_range(0.0, 2.0))
		if pick < 0.5:
			s._put("ba_espuma%d" % (s.r.randi() % 3), Scenery.xf(Vector3(x, WATER_Y - 0.2, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.6, 0.9)))
		elif pick < 0.8:
			s._put("ba_pato" if s.r.randf() < 0.7 else "ba_patoR", Scenery.xf(Vector3(x, WATER_Y - 0.35, z), s.r.randf_range(-1.2, 1.2) + PI * 0.5, Vector3.ONE * 0.6))
		else:
			s._put("ba_esponja" if s.r.randf() < 0.5 else "ba_esponjaV", Scenery.xf(Vector3(x, WATER_Y - 0.3, z), s.r.randf_range(0, TAU), Vector3.ONE * 0.6))
		z -= s.r.randf_range(4.0, 7.0)
	# en medio de la bañera: islas de espuma grandes, patitos, el patito capitán y barquitos
	z = 6.0
	while z > -s.total - 40.0:
		var pick2: float = s.r.randf()
		var x2: float = s.r.randf_range(FAR_RIM + 3.0, -HALF - 6.0)
		if pick2 < 0.4:
			s._put("ba_espuma%d" % (s.r.randi() % 3), Scenery.xf(Vector3(x2, WATER_Y - 0.4, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 2.4)))
		elif pick2 < 0.7:
			s._put("ba_pato" if s.r.randf() < 0.75 else "ba_patoR", Scenery.xf(Vector3(x2, WATER_Y - 0.5, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.7)))
		elif pick2 < 0.82:
			s._put("ba_patoG", Scenery.xf(Vector3(x2, WATER_Y - 0.9, z), s.r.randf_range(0, TAU), Vector3.ONE * 2.6))
		else:
			s._put("ba_barco", Scenery.xf(Vector3(x2, WATER_Y - 0.25, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.3, 1.8), 0.0, s.r.randf_range(-0.08, 0.08)))
		z -= s.r.randf_range(5.0, 9.0)
	# en el borde de enfrente: champús, geles, jabón y velas
	_ty(s, "ba_champu", func() -> Mesh: return _bottle_mesh(Color("#FF7AA8"), WHITE, 4.2), true)
	_ty(s, "ba_gel", func() -> Mesh: return _bottle_mesh(Color("#4AC6E8"), Color("#2F6ED8"), 5.0), true)
	_ty(s, "ba_crema", func() -> Mesh: return _bottle_mesh(Color("#B6E86A"), Color("#F2C21A"), 3.2), true)
	_ty(s, "ba_jabon", func() -> Mesh: return _soap_mesh(), true)
	_ty(s, "ba_vela", func() -> Mesh: return toy([T(cyl(0.8, 1.6, 14), Vector3(0, 0.8, 0), Color("#FFF1D8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 2.0, 0), Vector3(0.18, 0.4, 0.18), Color("#FFB43A"), Vector3.ZERO, MeshKit.GLOW, 8)]), false)
	z = 4.0
	while z > -s.total - 60.0:
		var pick3: float = s.r.randf()
		var at := Vector3(FAR_RIM - 1.5 + s.r.randf_range(-0.6, 0.6), 1.4, z)
		var yaw: float = PI * 0.5 + s.r.randf_range(-0.5, 0.5)
		if pick3 < 0.3:
			s._put("ba_champu", Scenery.xf(at, yaw, Vector3.ONE * 1.3))
			s._put("ba_gel", Scenery.xf(at + Vector3(0, 0, -2.6), yaw, Vector3.ONE * 1.3))
		elif pick3 < 0.5:
			s._put("ba_crema", Scenery.xf(at, yaw, Vector3.ONE * 1.4))
		elif pick3 < 0.7:
			s._put("ba_jabon", Scenery.xf(at, yaw, Vector3.ONE * 1.2))
		else:
			for q in 3:
				s._put("ba_vela", Scenery.xf(at + Vector3(0, 0, -q * 1.8), 0.0, Vector3.ONE * (1.0 + 0.3 * (q % 2))))
		z -= s.r.randf_range(7.0, 11.0)


# ------------------------------------------------------------ en el suelo (a la derecha)

static func _claw_foot_mesh() -> ArrayMesh:
	var gold := Color("#E2B44C")
	var p: Array = [T(cyl(0.9, 2.6, 14, 0.5), Vector3(0, 1.6, 0), gold),
		E(Vector3(0, 0.45, 0.35), Vector3(1.1, 0.55, 1.2), gold, Vector3.ZERO, MeshKit.PLASTIC, 14)]
	for k in 3:
		p.append(E(Vector3(-0.6 + k * 0.6, 0.25, 1.2), Vector3(0.3, 0.25, 0.45), gold.darkened(0.1), Vector3.ZERO, MeshKit.PLASTIC, 10))
	return toy(p)


## Váter: taza, tapa levantada, cisterna con pulsador y un rollo de papel al lado
static func _toilet_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.6, 2.6, 22, 2.2), Vector3(0, 1.3, 0.6), WHITE, Vector3(1.0, 1.0, 1.25)),
		T(cyl(2.4, 1.2, 24), Vector3(0, 3.2, 1.0), WHITE, Vector3(1.0, 1.0, 1.3)),
		T(cyl(1.85, 0.3, 22), Vector3(0, 3.85, 1.0), Color("#7FD8F0"), Vector3(1.0, 1.0, 1.3), Vector3.ZERO, MeshKit.GLOW),
		T(cyl(2.45, 0.35, 24), Vector3(0, 3.95, 1.0), Color("#F2F0EA"), Vector3(1.0, 1.0, 1.3)),
		# tapa levantada contra la cisterna
		T(cyl(2.4, 0.3, 24), Vector3(0, 6.0, -1.5), Color("#F2F0EA"), Vector3(1.0, 1.0, 1.25), Vector3(-80, 0, 0)),
		T(bx(5.2, 5.4, 2.4), Vector3(0, 6.6, -2.8), WHITE),
		T(bx(5.5, 0.5, 2.7), Vector3(0, 9.4, -2.8), Color("#F2F0EA")),
		T(cyl(0.45, 0.3, 14), Vector3(0, 9.75, -2.8), CHROME)]
	return toy(p)


static func _paper_roll_mesh() -> ArrayMesh:
	return toy([T(cyl(1.3, 2.2, 20), Vector3(0, 1.3, 0), WHITE, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.5, 2.25, 14), Vector3(0, 1.3, 0), Color("#C8A27A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(bx(2.0, 0.08, 2.6), Vector3(0, 0.04, 1.6), WHITE, Vector3.ONE, Vector3(-8, 0, 0), MeshKit.MATTE)])


static func _paper_pile_mesh() -> ArrayMesh:
	var p: Array = []
	var at := [Vector3(-1.4, 1.3, 0), Vector3(1.4, 1.3, 0), Vector3(0, 3.9, 0)]
	for v in at:
		p.append(T(cyl(1.3, 2.2, 20), v, WHITE, Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
		p.append(T(cyl(0.5, 2.25, 14), v, Color("#C8A27A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	return toy(p)


static func _slippers_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 1.1, 0.3, 0), Vector3(0.85, 0.35, 1.9), c, Vector3(0, sd * 6, 0), MeshKit.COTTON, 14))
		p.append(E(Vector3(sd * 1.1, 0.55, 0.8), Vector3(0.8, 0.45, 0.9), c.lightened(0.2), Vector3(0, sd * 6, 0), MeshKit.COTTON, 12))
		# orejitas de conejo de las zapatillas
		for q in [-1.0, 1.0]:
			p.append(E(Vector3(sd * 1.1 + q * 0.35, 1.3, 0.9), Vector3(0.2, 0.6, 0.1), c.lightened(0.3), Vector3(-15, 0, q * 15), MeshKit.COTTON, 8))
		p.append(E(Vector3(sd * 1.1, 0.95, 1.6), Vector3(0.15, 0.12, 0.1), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
	return toy(p)


static func _basket_mesh() -> ArrayMesh:
	var wick := Color("#C8965E")
	var p: Array = [T(cyl(2.6, 5.4, 18, 3.0), Vector3(0, 2.7, 0), wick, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for k in 5:
		p.append(T(cyl(2.65 + k * 0.08, 0.18, 18), Vector3(0, 0.6 + k * 1.1, 0), wick.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# ropa que asoma: calcetín a rayas y una camiseta
	p.append(E(Vector3(0.6, 5.6, 0.3), Vector3(1.6, 0.8, 1.4), Color("#7FD8F0"), Vector3(0, 0, 10), MeshKit.COTTON, 12))
	p.append(T(cyl(0.35, 2.6, 10), Vector3(-1.2, 6.0, 0.8), Color("#FF7A9A"), Vector3.ONE, Vector3(0, 0, 50), MeshKit.COTTON))
	p.append(T(cyl(0.37, 0.4, 10), Vector3(-1.5, 6.3, 0.8), WHITE, Vector3.ONE, Vector3(0, 0, 50), MeshKit.COTTON))
	return toy(p)


static func _scale_mesh() -> ArrayMesh:
	return toy([T(bx(4.2, 0.6, 4.2), Vector3(0, 0.3, 0), Color("#F2F0EA")),
		T(bx(3.8, 0.1, 3.8), Vector3(0, 0.62, 0), Color("#BFE6F6"), Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC),
		T(bx(1.4, 0.12, 0.6), Vector3(0, 0.66, -1.4), Color("#1E2A1E"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])


static func _plant_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.5, 2.8, 16, 1.9), Vector3(0, 1.4, 0), WHITE)]
	for k in 7:
		var a: float = k * TAU / 7.0
		p.append(E(Vector3(cos(a) * 0.9, 4.2 + (k % 3) * 0.6, sin(a) * 0.9), Vector3(0.35, 1.8, 0.7), Color("#3FAF4E"), Vector3(sin(a) * 25.0, 0, -cos(a) * 25.0), MeshKit.MATTE, 10))
	return toy(p)


## Lavabo de pie con el espejo encima, vaso con cepillos y pasta, jabón y grifo
static func _sink_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.1, 8.0, 16, 0.8), Vector3(0, 4.0, 0), WHITE),
		T(cyl(3.6, 1.8, 24, 2.6), Vector3(0, 8.6, 0), WHITE, Vector3(1.3, 1.0, 1.0)),
		T(cyl(3.2, 0.2, 24), Vector3(0, 9.55, 0.2), Color("#9ED8FF"), Vector3(1.3, 1.0, 1.0), Vector3.ZERO, MeshKit.GLOW),
		T(cyl(0.35, 2.0, 10), Vector3(0, 10.4, -2.4), CHROME),
		T(cyl(0.3, 1.8, 10), Vector3(0, 11.3, -1.6), CHROME, Vector3.ONE, Vector3(90, 0, 0)),
		# espejo redondo con marco y su brillo
		T(cyl(5.0, 0.5, 28), Vector3(0, 20.0, -3.4), Color("#E2B44C"), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(4.5, 0.55, 28), Vector3(0, 20.0, -3.3), Color("#CFEFFF"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(bx(0.5, 5.0, 0.2), Vector3(-1.6, 21.0, -2.98), WHITE, Vector3.ONE, Vector3(0, 0, -35), MeshKit.GLOW),
		# vaso con dos cepillos de dientes y el tubo de pasta
		T(cyl(0.7, 1.8, 14), Vector3(2.8, 10.4, -1.6), Color("#7FD8F0")),
		T(cyl(0.12, 3.0, 6), Vector3(2.6, 11.8, -1.6), Color("#FF4F7E"), Vector3.ONE, Vector3(0, 0, 12)),
		T(bx(0.35, 0.8, 0.3), Vector3(2.3, 13.2, -1.6), WHITE, Vector3.ONE, Vector3(0, 0, 12)),
		T(cyl(0.12, 3.0, 6), Vector3(3.0, 11.8, -1.6), Color("#3FBF5F"), Vector3.ONE, Vector3(0, 0, -12)),
		T(bx(0.35, 0.8, 0.3), Vector3(3.3, 13.2, -1.6), WHITE, Vector3.ONE, Vector3(0, 0, -12)),
		T(cyl(0.5, 2.6, 12, 0.3), Vector3(-3.0, 9.9, -0.8), WHITE, Vector3(1.0, 1.0, 0.5), Vector3(0, 0, 80)),
		T(cyl(0.3, 0.4, 10), Vector3(-4.4, 10.1, -0.8), Color("#E2242F"), Vector3.ONE, Vector3(0, 0, 80))]
	return toy(p)


## Toallero con dos toallas colgadas
static func _towel_rack_mesh(c1: Color, c2: Color) -> ArrayMesh:
	var p: Array = [T(cyl(0.25, 14.0, 10), Vector3(0, 0, 1.4), CHROME, Vector3.ONE, Vector3(0, 0, 90))]
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.3, 1.6, 10), Vector3(sd * 7.0, 0, 0.6), CHROME, Vector3.ONE, Vector3(90, 0, 0)))
	for q in 2:
		var c: Color = c1 if q == 0 else c2
		var x: float = -3.4 + q * 6.8
		p.append(T(bx(5.6, 9.0, 0.5), Vector3(x, -4.4, 1.7), c, Vector3.ONE, Vector3.ZERO, MeshKit.COTTON))
		p.append(T(bx(5.6, 0.6, 0.55), Vector3(x, -7.4, 1.72), WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.COTTON))
		p.append(T(bx(5.6, 0.3, 0.55), Vector3(x, -6.8, 1.72), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.COTTON))
		p.append(E(Vector3(x, 0.0, 1.4), Vector3(2.9, 0.6, 0.6), c, Vector3.ZERO, MeshKit.COTTON, 12))
	return toy(p)


static func _bano_suelo_props(s: Scenery) -> void:
	_ty(s, "ba_vater", func() -> Mesh: return _toilet_mesh())
	_ty(s, "ba_rollo", func() -> Mesh: return _paper_roll_mesh())
	_ty(s, "ba_rollos", func() -> Mesh: return _paper_pile_mesh())
	_ty(s, "ba_zapatillas", func() -> Mesh: return _slippers_mesh(Color("#FF9ACB")))
	_ty(s, "ba_zapatillasA", func() -> Mesh: return _slippers_mesh(Color("#7FD8F0")))
	_ty(s, "ba_cesto", func() -> Mesh: return _basket_mesh())
	_ty(s, "ba_bascula", func() -> Mesh: return _scale_mesh(), true, NEAR)
	_ty(s, "ba_planta", func() -> Mesh: return _plant_mesh())
	_ty(s, "ba_lavabo", func() -> Mesh: return _sink_mesh())
	_ty(s, "ba_patoS", func() -> Mesh: return _duck_mesh(DUCK, true))
	_ty(s, "ba_alfombra", func() -> Mesh: return toy([T(bx(9.0, 0.3, 6.0), Vector3(0, 0.15, 0), Color.WHITE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]), false, MID,
		Scenery.tex("bano_alfombra", 1.0 / 6.0, 1.0, Color.WHITE, 1.5))
	# cerca de la pista: alfombrillas, zapatillas, básculas, rollos y patitos que se han caído
	var f := func(sd: float, zq: float) -> void:
		if sd < 0.0:
			return
		var pick: float = s.r.randf()
		var x: float = s.r.randf_range(9.0, 15.0)
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.22:
			s._put("ba_alfombra", Scenery.xf(Vector3(x + 1.0, LOW, zq), s.r.randf_range(-0.3, 0.3)))
			s._put("ba_zapatillas" if s.r.randf() < 0.5 else "ba_zapatillasA", Scenery.xf(Vector3(x, LOW + 0.3, zq + 0.5), -PI * 0.5 + s.r.randf_range(-0.4, 0.4), Vector3.ONE * 1.2))
		elif pick < 0.36:
			s._put("ba_bascula", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.4, 0.4), Vector3.ONE * 1.1))
		elif pick < 0.56:
			s._put("ba_rollo", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.2))
		elif pick < 0.7:
			s._put("ba_rollos", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.2))
		elif pick < 0.85:
			s._put("ba_patoS", Scenery.xf(Vector3(x, LOW, zq), -PI * 0.5 + s.r.randf_range(-0.8, 0.8), Vector3.ONE * 1.5))
		else:
			s._put("ba_planta", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * 1.3))
	EscenasNuevas._sides(s, 14.0, 7.0, 10.0, f)
	# más lejos, contra la pared: váteres, lavabos con espejo, cestos y plantas
	var z: float = 0.0
	while z > -s.total - 30.0:
		var pick2: float = s.r.randf()
		var x2: float = WALL_X - 5.0
		if pick2 < 0.32:
			s._put("ba_vater", Scenery.xf(Vector3(x2, LOW, z), -PI * 0.5, Vector3.ONE * 1.5))
			s._put("ba_rollo", Scenery.xf(Vector3(x2 + 1.0, LOW + 6.0, z + 6.0), -PI * 0.5, Vector3.ONE * 0.9, 0.0, PI * 0.5))
		elif pick2 < 0.64:
			s._put("ba_lavabo", Scenery.xf(Vector3(x2 + 1.2, LOW, z), -PI * 0.5, Vector3.ONE * 1.4))
		elif pick2 < 0.84:
			s._put("ba_cesto", Scenery.xf(Vector3(x2 - 2.0, LOW, z), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		else:
			s._put("ba_planta", Scenery.xf(Vector3(x2 - 1.0, LOW, z), s.r.randf_range(0, TAU), Vector3.ONE * 1.8))
		z -= s.r.randf_range(14.0, 19.0)


## Paredes: azulejo verde agua con cenefa hasta media altura y pintura clara arriba; toalleros a
## los dos lados; al fondo, la ventana con el sol de la mañana y la ducha
static func _bano_paredes(s: Scenery) -> void:
	var total: float = s.total
	RinconesOficios._room(s, Scenery.tex("bano_azulejo", 1.0 / 14.0, 0.15, Color.WHITE, 1.0),
		Scenery.tex("pintura_diner", 1.0 / 20.0, 0.9, Color("#FFF6E8")), Scenery.flat_mat(Color("#2A7FB8"), 0.3), 26.0)
	_ty(s, "ba_toallero", func() -> Mesh: return _towel_rack_mesh(Color("#FF8FB1"), Color("#7FD8F0")), false, MID)
	_ty(s, "ba_toalleroB", func() -> Mesh: return _towel_rack_mesh(Color("#FFD23F"), Color("#B6E86A")), false, MID)
	var z: float = -6.0
	var k: int = 0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("ba_toallero" if (k % 2 == 0) == (sd < 0) else "ba_toalleroB", Scenery.xf(Vector3(sd * (WALL_X - 0.6), LOW + 24.0, z + (0.0 if sd < 0 else 13.0)), -sd * PI * 0.5))
		k += 1
		z -= 26.0
	var back: float = -total - 50.8
	_solo(s, _sun_window_mesh(), Vector3(-14.0, LOW + 34.0, back), 0.0, 1.0)
	_solo(s, _shower_mesh(), Vector3(24.0, LOW + 30.0, back), 0.0, 1.0)


## Ventana con el sol de la mañana saliendo y cortinas de lunares
static func _sun_window_mesh() -> ArrayMesh:
	var p: Array = [T(bx(30.0, 24.0, 0.6), Vector3(0, 0, 0.2), WHITE),
		T(bx(26.0, 20.0, 0.7), Vector3(0, 0, 0.25), Color("#FFD9A8"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(bx(26.0, 7.0, 0.72), Vector3(0, 6.5, 0.26), Color("#9ED8FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(cyl(4.0, 0.3, 24), Vector3(3.0, -3.5, 0.45), Color("#FFB43A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(bx(26.0, 4.0, 0.75), Vector3(0, -8.0, 0.3), Color("#8EC46A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.0, 20.0, 0.9), Vector3(0, 0, 0.5), WHITE),
		T(bx(26.0, 1.0, 0.9), Vector3(0, 0, 0.5), WHITE),
		T(bx(32.0, 1.2, 3.0), Vector3(0, -12.4, 1.4), WHITE)]
	for sd in [-1.0, 1.0]:
		p.append(T(bx(6.0, 26.0, 1.0), Vector3(sd * 15.5, -1.0, 1.0), Color("#FF8FB1"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		for q in 6:
			p.append(E(Vector3(sd * 15.5 + ((q % 2) - 0.5) * 2.6, 9.0 - q * 3.6, 1.55), Vector3(0.6, 0.6, 0.1), WHITE, Vector3.ZERO, MeshKit.MATTE, 8))
	# patito y bote en el alféizar
	p.append(T(cyl(1.0, 3.6, 12), Vector3(-8.0, -9.8, 1.8), Color("#4AC6E8")))
	return toy(p)


## Ducha: barra cromada, alcachofa grande y cortina de lunares recogida
static func _shower_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.4, 30.0, 10), Vector3(0, 0, 1.0), CHROME),
		T(cyl(0.4, 8.0, 10), Vector3(0, 15.0, 4.0), CHROME, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(3.2, 1.0, 24, 2.0), Vector3(0, 14.0, 8.0), CHROME, Vector3.ONE, Vector3(-30, 0, 0)),
		T(cyl(2.8, 0.3, 24), Vector3(0, 13.4, 8.4), Color("#9AA4B2"), Vector3.ONE, Vector3(-30, 0, 0)),
		T(cyl(0.3, 26.0, 8), Vector3(-6.0, 18.0, 3.0), CHROME, Vector3.ONE, Vector3(0, 0, 90))]
	for q in 6:
		p.append(T(bx(2.2, 30.0, 0.6), Vector3(-17.0 + q * 1.9, 2.8, 3.0 + (q % 2) * 0.5), [Color("#7FD8F0"), WHITE][q % 2], Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return toy(p)
