class_name EscenasNuevas
extends RefCounted
## Rincones nuevos (tanda 4, 4 dic 2026; Pablo: «vamos con los escenarios… otro espacio, con
## planetas, estrellas»). Van por turno según la misión, detrás de los cuatro de antes:
## 5 la playa, 6 la montaña de cojines, 7 el jardín, 8 el espacio (y vuelta a empezar).
##
## Mismo método que scripts/scenery.gd (se usa su instancia `s`: MultiMesh troceado, dado propio
## y texturas con relieve de tools/gen_escenarios2.py). La pista va siempre a y = 0 con 8 m de
## ancho; el suelo del rincón queda 7 m más abajo (Scenery.LOW), como en los demás.

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 12) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 12, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


## Tira de postes a lo largo de la pista (cb(z) cada `step` m)
static func _along(s: Scenery, step: float, cb: Callable, z0: float = 30.0) -> void:
	var z: float = z0
	while z > -s.total + 30.0:
		cb.call(z)
		z -= step


## Pasa por los dos lados cada pocos metros: cb(signo, z)
static func _sides(s: Scenery, z_from: float, step_min: float, step_max: float, cb: Callable) -> void:
	var z: float = z_from
	while z > -s.total - 20.0:
		for sd in [-1.0, 1.0]:
			cb.call(sd, z + s.r.randf_range(-2.5, 2.5))
		z -= s.r.randf_range(step_min, step_max)


# ============================================================ LA PLAYA

## Orilla: a la izquierda de la pista empieza el mar (el gigante de ese lado sale del agua)
const SHORE := -4.6


static func playa(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("arena_playa", 1.0 / 8.0, 0.95), 420.0)
	# arena mojada y mar con olas que suben y bajan por la orilla
	var wet := PlaneMesh.new()
	wet.size = Vector2(14.0, total + 420.0)
	s._mesh(wet, Scenery.tex("arena_playa", 1.0 / 6.0, 0.55, Color("#CDB48A")), Vector3(SHORE - 4.0, LOW + 0.02, zc - 60.0))
	var sea := PlaneMesh.new()
	sea.size = Vector2(340.0, total + 440.0)
	s._mesh(sea, _sea_mat(), Vector3(SHORE - 170.0 + 1.5, LOW + 0.5, zc - 80.0))
	# pasarela de tablas sobre pilotes, con barandilla blanca
	var deck := BoxMesh.new()
	deck.size = Vector3(HALF * 2 + 0.8, 0.3, total)
	s._mesh(deck, Scenery.tex("tablas", 1.0 / 5.4, 0.8), Vector3(0, -0.13, zc))
	var beam := BoxMesh.new()
	beam.size = Vector3(0.5, 0.7, total)
	for sd in [-1.0, 1.0]:
		s._mesh(beam, Scenery.tex("tablas", 1.0 / 4.0, 0.85, Color("#B08A5A")), Vector3(sd * (HALF + 0.1), -0.6, zc))
		var rail := MeshKit.cylinder(0.09, total, 8)
		var rm := s._mesh(rail, Scenery.flat_mat(Color("#F7F4EC"), 0.5), Vector3(sd * (HALF + 0.3), 0.9, zc))
		rm.rotation.x = PI * 0.5
	s._type("pl_poste", Scenery.cached("pl_poste", func() -> Mesh: return Scenery.toy([
		T(cyl(0.11, 0.95, 8), Vector3(0, 0.47, 0), Color("#F7F4EC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(MeshKit.sphere(0.14, 8, 5), Vector3(0, 0.97, 0), Color("#F7F4EC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, NEAR)
	s._type("pl_pilote", Scenery.cached("pl_pilote", func() -> Mesh: return Scenery.toy([
		T(cyl(0.38, 1.0, 10), Vector3(0, 0.5, 0), Color("#9C7448"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, true)
	s._type("pl_salvavidas", Scenery.cached("pl_salvavidas", func() -> Mesh: return _lifebuoy_mesh()), null, false, NEAR)
	var k := [0]   # contador (las lambdas copian los enteros en cada llamada)
	_along(s, 2.6, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("pl_poste", Scenery.xf(Vector3(sd * (HALF + 0.3), 0.0, z)))
		if k[0] % 2 == 0:
			for sd in [-1.0, 1.0]:
				s._put("pl_pilote", Scenery.xf(Vector3(sd * (HALF - 0.4), LOW, z), 0.0, Vector3(1.0, -LOW - 0.4, 1.0)))
		if k[0] % 13 == 6:
			var sd2: float = -1.0 if (k[0] / 13) % 2 == 0 else 1.0
			s._put("pl_salvavidas", Scenery.xf(Vector3(sd2 * (HALF + 0.42), 0.45, z - 1.3), PI * 0.5 * sd2, Vector3.ONE * 0.9))
		k[0] += 1)
	_beach_props(s)
	_sea_props(s)


static func _sea_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float shore = -4.6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float d = shore - wp.x;
	// el agua sube y baja por la arena
	float lap = 1.4 + 0.9 * sin(wp.z * 0.09 + TIME * 0.9) + 0.5 * sin(wp.z * 0.23 - TIME * 1.3);
	if (d < lap - 2.2) { discard; }
	vec3 shallow = vec3(0.22, 0.86, 0.84);
	vec3 deep = vec3(0.06, 0.4, 0.86);
	vec3 c = mix(shallow, deep, smoothstep(3.0, 55.0, d));
	float edge = 1.0 - smoothstep(0.0, 1.4, d - (lap - 2.2));
	float crest = smoothstep(0.88, 0.97, fract(d * 0.06 - TIME * 0.11 + sin(wp.z * 0.05) * 0.2)) * (1.0 - smoothstep(12.0, 70.0, d));
	c = mix(c, vec3(1.0), clamp(edge * 0.95 + crest * 0.75, 0.0, 1.0));
	vec2 g = floor(wp.xz * 1.3);
	float sp = step(0.988, hh(g + floor(TIME * 3.0))) * (1.0 - smoothstep(20.0, 120.0, d));
	ALBEDO = c;
	EMISSION = vec3(sp * 1.4) + c * 0.1;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	vec3 wn = vec3(sin(wp.x * 0.8 + TIME * 1.1) * 0.07, 1.0, cos(wp.z * 0.7 + TIME * 0.9) * 0.07);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
}
"""
	m.shader = sh
	m.set_shader_parameter("shore", SHORE)
	return m


static func _lifebuoy_mesh() -> ArrayMesh:
	var p: Array = []
	for i in 8:
		var a: float = TAU * (float(i) + 0.5) / 8.0
		p.append(E(Vector3(cos(a) * 0.55, sin(a) * 0.55, 0), Vector3(0.22, 0.26, 0.2), Color("#FF3B3B") if i % 2 == 0 else Color("#FFFFFF"), Vector3(0, 0, rad_to_deg(a)), MeshKit.PLASTIC, 10))
	return Scenery.toy(p)


static func _palm_mesh(lean: float) -> ArrayMesh:
	var trunk := Color("#B98A54")
	var ring := Color("#8E6436")
	var p: Array = []
	var top := Vector3.ZERO
	for i in 9:
		var u: float = float(i) / 8.0
		var pos := Vector3(sin(u * 1.2) * lean, u * 12.0, 0.0)
		p.append(T(cyl(lerpf(0.62, 0.42, u), 1.5, 10, lerpf(0.55, 0.36, u)), pos + Vector3(0, 0.7, 0), trunk, Vector3.ONE, Vector3(0, 0, -rad_to_deg(cos(u * 1.2) * lean * 0.1)), MeshKit.MATTE))
		p.append(T(cyl(lerpf(0.66, 0.46, u), 0.22, 10), pos + Vector3(0, 1.4, 0), ring, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		top = pos + Vector3(0, 1.4, 0)
	for i in 3:
		var a: float = TAU * float(i) / 3.0
		p.append(E(top + Vector3(cos(a) * 0.45, -0.35, sin(a) * 0.45), Vector3(0.42, 0.45, 0.42), Color("#6B4A2A"), Vector3.ZERO, MeshKit.MATTE, 10))
	var am := Scenery.toy(p)
	# hojas: siete palmas dentadas que caen
	var tris: Array = []
	for i in 7:
		var a2: float = TAU * float(i) / 7.0 + 0.2
		var dir := Vector3(cos(a2), 0.0, sin(a2))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var c: Color = Color("#3FAE3A") if i % 2 == 0 else Color("#58C24A")
		var pts: Array = []
		var n: int = 9
		for q in n + 1:
			var u2: float = float(q) / float(n)
			pts.append(top + dir * 7.0 * u2 + Vector3(0, 1.2 * sin(u2 * 2.2) - 3.6 * u2 * u2, 0))
		for q in n:
			var u3: float = float(q) / float(n)
			var w: float = 1.4 * sin(PI * (u3 * 0.85 + 0.12))
			for sd in [-1.0, 1.0]:
				var a3: Vector3 = pts[q]
				var b3: Vector3 = pts[q + 1]
				var tip: Vector3 = (a3 + b3) * 0.5 + side * w * sd + Vector3(0, -0.35 * w, 0) + dir * 0.4
				tris.append([a3, b3, tip, c])
				tris.append([a3, tip, b3, c.darkened(0.2)])
	var lm := Scenery.tri_mesh(tris)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lm.surface_get_arrays(0))
	am.surface_set_material(am.get_surface_count() - 1, MeshKit.toy_mat())
	return am


static func _towel_mesh(a: Color, b: Color) -> ArrayMesh:
	var p: Array = []
	for i in 6:
		p.append(T(bx(3.2, 0.08, 1.0), Vector3(0, 0.04, -2.5 + i * 1.0), a if i % 2 == 0 else b, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for sd in [-1.0, 1.0]:
		for q in 8:
			p.append(T(bx(0.08, 0.04, 0.35), Vector3(-1.4 + q * 0.4, 0.03, sd * 3.15), Color("#F7F4EC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


static func _float_ring_mesh(c: Color) -> ArrayMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 1.25
	tm.rings = 20
	tm.ring_segments = 10
	return Scenery.toy([T(tm, Vector3(0, 0.35, 0), c),
		E(Vector3(0.9, 0.7, 0.0), Vector3(0.12, 0.12, 0.12), Color("#FFFFFF"))])


static func _surfboard_mesh(c: Color, stripe: Color) -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 3.2, 0), Vector3(0.95, 3.3, 0.16), c, Vector3.ZERO, MeshKit.PLASTIC, 16),
		E(Vector3(0, 3.2, 0.06), Vector3(0.22, 3.15, 0.12), stripe, Vector3.ZERO, MeshKit.PLASTIC, 10),
		MeshKit.cone(Vector3(0, 0.6, -0.25), 0.3, 0.7, stripe, Vector3(-90, 0, 0))])


static func _tower_mesh() -> ArrayMesh:
	var w := Color("#F7F4EC")
	var red := Color("#FF3B3B")
	var p: Array = []
	for i in 4:
		var x: float = -1.4 if i % 2 == 0 else 1.4
		var z: float = -1.4 if i < 2 else 1.4
		p.append(T(cyl(0.16, 9.0, 8), Vector3(x * 0.85, 4.5, z * 0.85), w, Vector3.ONE, Vector3(z * 3.0, 0, -x * 3.0), MeshKit.MATTE))
	p.append(T(bx(3.6, 0.3, 3.6), Vector3(0, 6.2, 0), Color("#C9A26E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(3.6, 1.0, 0.15), Vector3(0, 6.9, 1.75), red, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.6, 0.25, 1.2), Vector3(0, 7.2, -0.6), w, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(1.6, 1.4, 0.2), Vector3(0, 7.9, -1.2), red, Vector3.ONE, Vector3(-10, 0, 0), MeshKit.MATTE))
	for i in 7:
		p.append(T(bx(1.3, 0.12, 0.25), Vector3(0, 0.5 + i * 0.85, 2.0 + i * 0.12), w, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(0.07, 4.0, 6), Vector3(1.6, 8.6, 1.6), w))
	p.append(T(bx(0.05, 0.9, 1.4), Vector3(1.6, 10.1, 2.3), red))
	# tejadillo de lona a rayas
	for i in 4:
		p.append(T(bx(0.9, 0.12, 3.8), Vector3(-1.35 + i * 0.9, 10.0, 0), red if i % 2 == 0 else w, Vector3.ONE, Vector3(0, 0, 0)))
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.08, 2.6, 6), Vector3(sd * 1.6, 8.7, -1.6), w))
		p.append(T(cyl(0.08, 2.6, 6), Vector3(sd * 1.6, 8.7, 1.6), w))
	return Scenery.toy(p)


static func _starfish_mesh(c: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.18, 0), Vector3(0.55, 0.22, 0.55), c, Vector3.ZERO, MeshKit.PLASTIC, 10)]
	for i in 5:
		var a: float = TAU * float(i) / 5.0
		p.append(E(Vector3(cos(a) * 0.85, 0.14, sin(a) * 0.85), Vector3(0.8, 0.16, 0.3), c, Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 9))
		p.append(E(Vector3(cos(a) * 0.7, 0.3, sin(a) * 0.7), Vector3(0.07, 0.05, 0.07), c.lightened(0.4), Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


static func _duck_mesh() -> ArrayMesh:
	var y := Color("#FFD21F")
	return Scenery.toy([E(Vector3(0, 0.6, 0), Vector3(1.2, 0.75, 1.5), y, Vector3.ZERO, MeshKit.PLASTIC, 16),
		E(Vector3(0, 0.95, -1.3), Vector3(0.5, 0.45, 0.35), y, Vector3(-40, 0, 0), MeshKit.PLASTIC, 10),
		E(Vector3(0, 1.75, 0.85), Vector3(0.72, 0.72, 0.72), y, Vector3.ZERO, MeshKit.PLASTIC, 16),
		E(Vector3(0, 1.6, 1.62), Vector3(0.4, 0.14, 0.32), Color("#FF8A1F"), Vector3.ZERO, MeshKit.PLASTIC, 10),
		E(Vector3(-0.32, 1.95, 1.4), Vector3(0.12, 0.14, 0.08), Color("#1A1420"), Vector3.ZERO, MeshKit.PLASTIC, 8),
		E(Vector3(0.32, 1.95, 1.4), Vector3(0.12, 0.14, 0.08), Color("#1A1420"), Vector3.ZERO, MeshKit.PLASTIC, 8),
		E(Vector3(0.95, 0.85, 0.0), Vector3(0.25, 0.4, 0.8), y.darkened(0.08), Vector3(0, 0, 20), MeshKit.PLASTIC, 10),
		E(Vector3(-0.95, 0.85, 0.0), Vector3(0.25, 0.4, 0.8), y.darkened(0.08), Vector3(0, 0, -20), MeshKit.PLASTIC, 10)])


static func _boat_mesh(hull: Color, sail: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.5, 0), Vector3(1.0, 0.6, 2.6), hull, Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(bx(1.7, 0.12, 4.2), Vector3(0, 0.95, 0), Color("#F7F4EC")),
		T(cyl(0.08, 6.5, 6), Vector3(0, 4.2, 0.2), Color("#C9A26E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	var am := Scenery.toy(p)
	var tris: Array = []
	var a := Vector3(0, 7.2, 0.3)
	var b := Vector3(0, 1.3, 0.3)
	var c := Vector3(0, 1.4, -2.3)
	tris.append([a, b, c, sail])
	tris.append([a, c, b, sail.darkened(0.15)])
	var a2 := Vector3(0, 6.0, 0.45)
	var c2 := Vector3(0, 1.4, 2.4)
	tris.append([a2, c2, b + Vector3(0, 0, 0.15), sail.lightened(0.3)])
	tris.append([a2, b + Vector3(0, 0, 0.15), c2, sail])
	var sm := Scenery.tri_mesh(tris)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.surface_get_arrays(0))
	am.surface_set_material(am.get_surface_count() - 1, MeshKit.toy_mat())
	return am


static func _buoy_mesh() -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.6, 0), Vector3(1.0, 0.9, 1.0), Color("#FF3B3B"), Vector3.ZERO, MeshKit.PLASTIC, 14),
		T(cyl(0.98, 0.4, 14), Vector3(0, 0.65, 0), Color("#FFFFFF")),
		T(cyl(0.1, 1.6, 6), Vector3(0, 1.9, 0), Color("#E8E8E8")),
		E(Vector3(0, 2.8, 0), Vector3(0.22, 0.22, 0.22), Color("#FFE14A"), Vector3.ZERO, MeshKit.GLOW, 8)])


static func _grass_tuft_mesh() -> ArrayMesh:
	var p: Array = []
	for i in 9:
		var a: float = TAU * float(i) / 9.0
		p.append(MeshKit.cone(Vector3(cos(a) * 0.3, 1.1, sin(a) * 0.3), 0.09, 2.4, Color("#B7C46A") if i % 2 == 0 else Color("#8FAE4E"), Vector3(sin(a) * 18.0, 0, -cos(a) * 18.0), MeshKit.MATTE))
	return Scenery.toy(p)


static func _beach_props(s: Scenery) -> void:
	var sand := Scenery.tex("arena_playa", 1.0 / 8.0, 0.95)
	s._type("pl_duna", Scenery.cached("pl_duna", func() -> Mesh: return MeshKit.sphere(1.0, 14, 7)), sand)
	s._type("pl_mata", Scenery.cached("pl_mata", func() -> Mesh: return _grass_tuft_mesh()), null, false, NEAR)
	for i in 3:
		var lean: float = [0.8, 1.6, 2.4][i]
		s._type("pl_palmera%d" % i, Scenery.cached("pl_palmera%d" % i, func() -> Mesh: return _palm_mesh(lean)), null, true)
	var duo := [[Color("#FF4F5E"), Color("#FFFFFF")], [Color("#2FA8FF"), Color("#FFF4C2")], [Color("#FFC21A"), Color("#FF7A1A")], [Color("#3FBF3F"), Color("#FFFFFF")]]
	for i in duo.size():
		var c: Array = duo[i]
		s._type("pl_sombrilla%d" % i, Scenery.cached("sombrilla%d" % i, func() -> Mesh: return Scenery._parasol_mesh(c[0], c[1])), null, true)
		s._type("pl_toalla%d" % i, Scenery.cached("pl_toalla%d" % i, func() -> Mesh: return _towel_mesh(c[0], c[1])), null, false, NEAR)
		s._type("pl_flotador%d" % i, Scenery.cached("pl_flotador%d" % i, func() -> Mesh: return _float_ring_mesh(c[0])), null, false, NEAR)
		s._type("pl_tabla%d" % i, Scenery.cached("pl_tabla%d" % i, func() -> Mesh: return _surfboard_mesh(c[0], c[1])), null, true, NEAR)
		s._type("pl_cubo%d" % i, Scenery.cached("cubo%d" % i, func() -> Mesh: return Scenery._bucket_mesh(c[0])), null, false, NEAR)
	s._type("pl_torre", Scenery.cached("pl_torre", func() -> Mesh: return _tower_mesh()), null, true)
	s._type("pl_balon", MeshKit.beach_ball(), null, true, NEAR)
	s._type("pl_castillo", Scenery.cached("castillo", func() -> Mesh: return Scenery._castle_mesh()), Scenery.tex("arena_playa", 1.0 / 3.0, 0.9, Color("#E6CFA2"), 1.2), true)
	s._type("pl_concha", Scenery.cached("concha", func() -> Mesh: return Scenery._shell_mesh()), null, false, NEAR)
	s._type("pl_estrella0", Scenery.cached("pl_estrella0", func() -> Mesh: return _starfish_mesh(Color("#FF8A3B"))), null, false, NEAR)
	s._type("pl_estrella1", Scenery.cached("pl_estrella1", func() -> Mesh: return _starfish_mesh(Color("#FF5F8A"))), null, false, NEAR)
	# dunas al fondo de la playa, con matas de hierba
	var z: float = 30.0
	while z > -s.total - 40.0:
		var x: float = s.r.randf_range(34.0, 60.0)
		s._put("pl_duna", Scenery.xf(Vector3(x, LOW - 0.5, z), s.r.randf_range(0, PI), Vector3(s.r.randf_range(9.0, 15.0), s.r.randf_range(2.5, 5.0), s.r.randf_range(9.0, 16.0))))
		for q in 3:
			s._put("pl_mata", Scenery.xf(Vector3(x + s.r.randf_range(-9, 9), LOW + s.r.randf_range(0.0, 2.0), z + s.r.randf_range(-8, 8)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.5)))
		z -= s.r.randf_range(12.0, 18.0)
	# palmeras: una fila a la derecha, bastante apartadas de la pista
	z = 10.0
	while z > -s.total - 20.0:
		var x2: float = s.r.randf_range(15.0, 28.0)
		s._put("pl_palmera%d" % s.r.randi_range(0, 2), Scenery.xf(Vector3(x2, LOW, z), s.r.randf_range(PI * 0.6, PI * 1.4), Vector3.ONE * s.r.randf_range(0.95, 1.25)))
		z -= s.r.randf_range(16.0, 26.0)
	# cosas de playa en la arena de la derecha
	var lt := [0]   # contador (las lambdas copian los enteros en cada llamada)
	var f := func(zq: float) -> void:
		var x: float = s.r.randf_range(8.0, 24.0)
		var pick: float = s.r.randf()
		var ci: int = s.r.randi_range(0, 3)
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.2:
			s._put("pl_sombrilla%d" % ci, Scenery.xf(Vector3(x, LOW - 0.4, zq), yaw, Vector3.ONE * s.r.randf_range(1.5, 1.9), 0.0, s.r.randf_range(-0.12, 0.12)))
			s._put("pl_toalla%d" % ((ci + 1) % 4), Scenery.xf(Vector3(x + s.r.randf_range(-2.0, 2.0), LOW + 0.01, zq + s.r.randf_range(3.0, 5.0)), s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.3, 1.6)))
		elif pick < 0.32:
			s._put("pl_flotador%d" % ci, Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.6, 2.2), s.r.randf_range(-0.2, 0.2)))
		elif pick < 0.42:
			s._put("pl_tabla%d" % ci, Scenery.xf(Vector3(x, LOW - 0.6, zq), yaw, Vector3.ONE * s.r.randf_range(1.3, 1.6), s.r.randf_range(-0.15, 0.15), s.r.randf_range(-0.15, 0.15)))
		elif pick < 0.54:
			var sc: float = s.r.randf_range(1.6, 2.3)
			s._put("pl_balon", Scenery.xf(Vector3(x, LOW + sc * 0.9, zq), yaw, Vector3.ONE * sc, s.r.randf_range(-0.6, 0.6)))
		elif pick < 0.66:
			var sc2: float = s.r.randf_range(1.5, 2.1)
			s._put("pl_castillo", Scenery.xf(Vector3(x, LOW - 0.1, zq), yaw, Vector3.ONE * sc2))
			s._put("pl_cubo%d" % ci, Scenery.xf(Vector3(x + 4.0, LOW + 1.6, zq + 2.0), yaw, Vector3.ONE * 1.8, PI * 0.5 - 0.05))
		elif pick < 0.74 and lt[0] <= 0:
			s._put("pl_torre", Scenery.xf(Vector3(maxf(x, 13.0), LOW, zq), -PI * 0.5 + s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.35))
			lt[0] = 6
		elif pick < 0.88:
			for q in s.r.randi_range(2, 4):
				s._put("pl_estrella%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW + 0.02, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.6)))
		else:
			for q in s.r.randi_range(2, 4):
				s._put("pl_concha", Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW + 0.05, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.5)))
		lt[0] -= 1
	z = 18.0
	while z > -s.total - 10.0:
		f.call(z)
		z -= s.r.randf_range(6.0, 9.0)


static func _sea_props(s: Scenery) -> void:
	s._type("pl_pato", Scenery.cached("pl_pato", func() -> Mesh: return _duck_mesh()), null, false)
	s._type("pl_barco0", Scenery.cached("pl_barco0", func() -> Mesh: return _boat_mesh(Color("#FF3B4E"), Color("#FFFFFF"))), null, false)
	s._type("pl_barco1", Scenery.cached("pl_barco1", func() -> Mesh: return _boat_mesh(Color("#2FA8FF"), Color("#FFD23F"))), null, false)
	s._type("pl_boya", Scenery.cached("pl_boya", func() -> Mesh: return _buoy_mesh()), null, false)
	var z: float = 10.0
	while z > -s.total - 60.0:
		var pick: float = s.r.randf()
		var x: float = -s.r.randf_range(14.0, 46.0)
		var y: float = LOW + 0.3
		if pick < 0.4:
			s._put("pl_pato", Scenery.xf(Vector3(x, y, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.6, 2.4)))
		elif pick < 0.65:
			s._put("pl_barco%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x - 6.0, y, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.4, 1.9), 0.0, s.r.randf_range(-0.08, 0.08)))
		else:
			s._put("pl_boya", Scenery.xf(Vector3(-s.r.randf_range(9.0, 16.0), y - 0.2, z), 0.0, Vector3.ONE * 1.1))
		z -= s.r.randf_range(10.0, 18.0)


# ============================================================ EL ESPACIO

static func espacio(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("alfombra_espacio", 1.0 / 26.0, 0.95), 420.0)
	# pasarela de la estación: chapas de metal, bordes amarillos y negros y lucecitas
	var deck := BoxMesh.new()
	deck.size = Vector3(HALF * 2 + 0.4, 0.35, total)
	s._mesh(deck, Scenery.tex("panel", 1.0 / 4.0, 0.4), Vector3(0, -0.16, zc))
	var trim := BoxMesh.new()
	trim.size = Vector3(0.55, 0.45, total)
	for sd in [-1.0, 1.0]:
		s._mesh(trim, Scenery.flat_mat(Color("#FFC21A"), 0.45), Vector3(sd * (HALF + 0.42), -0.12, zc))
	s._type("es_raya", Scenery.cached("es_raya", func() -> Mesh: return Scenery.toy([
		T(bx(0.57, 0.47, 0.45), Vector3.ZERO, Color("#1E1E26"), Vector3.ONE, Vector3(0, 0, 0), MeshKit.MATTE)])), null, false, NEAR)
	s._type("es_luz", Scenery.cached("es_luz", func() -> Mesh: return Scenery.toy([
		T(bx(0.22, 0.14, 0.4), Vector3(0, 0.0, 0), Color("#5FF2FF"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)])), null, false, NEAR)
	s._type("es_pilar", Scenery.cached("es_pilar", func() -> Mesh: return Scenery.toy([
		T(cyl(0.3, 1.0, 10), Vector3(0, 0.5, 0), Color("#8E98AA")),
		T(cyl(0.4, 0.06, 10), Vector3(0, 0.95, 0), Color("#5A6274"))])), null, true)
	s._type("es_cruz", Scenery.cached("es_cruz", func() -> Mesh: return Scenery.toy([
		T(bx(0.16, 0.16, 8.6), Vector3.ZERO, Color("#A9B3C4"), Vector3.ONE, Vector3(0, 0, 0))])), null, false)
	var k := [0]   # contador (las lambdas copian los enteros en cada llamada)
	_along(s, 1.0, func(z: float) -> void:
		if k[0] % 2 == 0:
			for sd in [-1.0, 1.0]:
				s._put("es_raya", Scenery.xf(Vector3(sd * (HALF + 0.42), -0.12, z), 0.0, Vector3.ONE, 0.0, 0.0))
		if k[0] % 3 == 0:
			for sd in [-1.0, 1.0]:
				s._put("es_luz", Scenery.xf(Vector3(sd * (HALF + 0.42), 0.15, z - 0.5)))
		if k[0] % 12 == 0:
			for sd in [-1.0, 1.0]:
				s._put("es_pilar", Scenery.xf(Vector3(sd * (HALF - 0.6), LOW, z), 0.0, Vector3(1.0, -LOW - 0.3, 1.0)))
			s._put("es_cruz", Scenery.xf(Vector3(0, -3.6, z), PI * 0.5, Vector3(1, 1, 1), 0.0, 0.62))
		k[0] += 1)
	_space_props(s)


static func _rocket_mesh(body: Color, accent: Color) -> ArrayMesh:
	var w := Color("#F4F4F8")
	var p: Array = []
	p.append(T(cyl(1.0, 6.0, 18), Vector3(0, 4.0, 0), w))
	p.append(T(cyl(1.02, 0.9, 18), Vector3(0, 5.6, 0), body))
	p.append(T(cyl(1.02, 0.5, 18), Vector3(0, 2.0, 0), body))
	p.append(T(cyl(1.0, 2.8, 18, 0.05), Vector3(0, 8.4, 0), body))
	p.append(E(Vector3(0, 9.9, 0), Vector3(0.12, 0.12, 0.12), accent, Vector3.ZERO, MeshKit.GLOW, 8))
	# ventanillas redondas
	for i in 2:
		p.append(T(cyl(0.38, 0.12, 14), Vector3(0, 4.8 - i * 1.2, 0.96), Color("#A9B3C4"), Vector3.ONE, Vector3(90, 0, 0)))
		p.append(T(cyl(0.28, 0.14, 14), Vector3(0, 4.8 - i * 1.2, 0.98), Color("#5FD8FF"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	# aletas y tobera
	for i in 4:
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		p.append(T(bx(0.16, 2.2, 1.3), Vector3(cos(a) * 1.35, 1.6, sin(a) * 1.35), accent, Vector3.ONE, Vector3(0, -rad_to_deg(a), 0)))
	p.append(T(cyl(0.55, 0.9, 14, 0.75), Vector3(0, 0.55, 0), Color("#6B7385")))
	p.append(MeshKit.cone(Vector3(0, -0.2, 0), 0.55, 0.9, Color("#FF9A2E"), Vector3(180, 0, 0), MeshKit.GLOW))
	return Scenery.toy(p)


static func _pad_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(2.6, 0.5, 18), Vector3(0, 0.25, 0), Color("#7A8496")),
		T(cyl(2.2, 0.08, 18), Vector3(0, 0.52, 0), Color("#FFC21A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for i in 3:
		var a: float = TAU * float(i) / 3.0
		p.append(T(bx(0.3, 3.2, 0.3), Vector3(cos(a) * 2.2, 1.9, sin(a) * 2.2), Color("#A9B3C4"), Vector3.ONE, Vector3(sin(a) * 6.0, 0, -cos(a) * 6.0)))
		p.append(E(Vector3(cos(a) * 2.2, 3.6, sin(a) * 2.2), Vector3(0.16, 0.16, 0.16), Color("#FF3B4E"), Vector3.ZERO, MeshKit.GLOW, 8))
	return Scenery.toy(p)


static func _planet_mesh(a: Color, b: Color, ring: bool) -> ArrayMesh:
	var p: Array = [E(Vector3.ZERO, Vector3.ONE, a, Vector3.ZERO, MeshKit.PLASTIC, 22)]
	for i in 3:
		p.append(E(Vector3(0, -0.5 + i * 0.5, 0), Vector3(1.012, 0.14, 1.012), b, Vector3.ZERO, MeshKit.PLASTIC, 22))
	if ring:
		var tm := TorusMesh.new()
		tm.inner_radius = 1.35
		tm.outer_radius = 1.9
		tm.rings = 28
		tm.ring_segments = 6
		p.append(T(tm, Vector3.ZERO, Color("#F4E8C8"), Vector3(1, 0.12, 1), Vector3(0, 0, 0)))
	return Scenery.toy(p)


static func _stand_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.0, 0.3, 16), Vector3(0, 0.15, 0), Color("#5A6274")),
		T(cyl(0.12, 2.4, 8), Vector3(0, 1.4, 0), Color("#C9D2E0"))])


static func _glow_star_mesh() -> ArrayMesh:
	# estrella de cinco puntas de las que brillan en la oscuridad (plana y gordita)
	var tris: Array = []
	var c := Color("#E8FF9A")
	var top: Array = []
	for i in 10:
		var a: float = TAU * float(i) / 10.0 - PI * 0.5
		var rr: float = 1.0 if i % 2 == 0 else 0.45
		top.append(Vector3(cos(a) * rr, 0.0, sin(a) * rr))
	var up := Vector3(0, 0.22, 0)
	for i in 10:
		var a0: Vector3 = top[i]
		var a1: Vector3 = top[(i + 1) % 10]
		tris.append([up, a1 + Vector3(0, 0.08, 0), a0 + Vector3(0, 0.08, 0), c])
		tris.append([a0, a1, a1 + Vector3(0, 0.08, 0), c])
		tris.append([a0, a1 + Vector3(0, 0.08, 0), a0 + Vector3(0, 0.08, 0), c])
	return Scenery.tri_mesh(tris, MeshKit.GLOW)


static func _astronaut_mesh(flag: bool) -> ArrayMesh:
	var w := Color("#F4F4F8")
	var g := Color("#B9C2D0")
	var p: Array = []
	p.append(E(Vector3(0, 1.6, 0), Vector3(0.62, 0.72, 0.5), w, Vector3.ZERO, MeshKit.PLASTIC, 16))
	p.append(T(bx(0.9, 1.0, 0.45), Vector3(0, 1.75, -0.55), g))
	p.append(E(Vector3(0, 2.75, 0), Vector3(0.58, 0.55, 0.55), w, Vector3.ZERO, MeshKit.PLASTIC, 18))
	p.append(E(Vector3(0, 2.75, 0.3), Vector3(0.42, 0.33, 0.3), Color("#FFC24A"), Vector3.ZERO, MeshKit.GLOW, 14))
	p.append(T(bx(0.4, 0.3, 0.06), Vector3(0, 1.75, 0.5), Color("#2FA8FF")))
	for sd in [-1.0, 1.0]:
		p.append(T(MeshKit.capsule(0.2, 1.1), Vector3(sd * 0.25, 0.55, 0), w))
		p.append(E(Vector3(sd * 0.25, 0.08, 0.08), Vector3(0.24, 0.14, 0.32), g, Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(T(MeshKit.capsule(0.17, 0.95), Vector3(sd * 0.75, 1.65, 0.05), w, Vector3.ONE, Vector3(0, 0, sd * (60 if (flag and sd > 0) else 18))))
	if flag:
		p.append(T(cyl(0.05, 4.0, 6), Vector3(1.25, 2.4, 0.1), Color("#D9DEE8")))
		p.append(T(bx(0.05, 1.0, 1.5), Vector3(1.25, 3.9, 0.85), Color("#3FBF3F")))
	return Scenery.toy(p)


static func _rock_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0, 0), Vector3(1.0, 0.7, 0.9), Color("#9A9AB0"), Vector3.ZERO, MeshKit.MATTE, 10),
		E(Vector3(0.6, 0.1, 0.3), Vector3(0.6, 0.5, 0.6), Color("#8A8AA2"), Vector3.ZERO, MeshKit.MATTE, 8)]
	for q in [Vector3(-0.3, 0.55, 0.3), Vector3(0.3, 0.45, -0.35), Vector3(0.8, 0.45, 0.4)]:
		p.append(E(q, Vector3(0.22, 0.08, 0.22), Color("#6E6E86"), Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


static func _ufo_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0, 0), Vector3(2.6, 0.55, 2.6), Color("#A9B3C4"), Vector3.ZERO, MeshKit.PLASTIC, 22),
		E(Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 1.2), Color("#7FE8FF"), Vector3.ZERO, MeshKit.PLASTIC, 16),
		E(Vector3(0, -0.4, 0), Vector3(1.0, 0.25, 1.0), Color("#6B7385"), Vector3.ZERO, MeshKit.PLASTIC, 14)]
	for i in 10:
		var a: float = TAU * float(i) / 10.0
		p.append(E(Vector3(cos(a) * 2.35, 0.0, sin(a) * 2.35), Vector3(0.18, 0.14, 0.18), [Color("#FF3B4E"), Color("#FFD23F"), Color("#3FE0FF")][i % 3], Vector3.ZERO, MeshKit.GLOW, 8))
	return Scenery.toy(p)


static func _rover_mesh() -> ArrayMesh:
	var p: Array = [T(bx(2.6, 0.8, 3.6), Vector3(0, 1.2, 0), Color("#F4F4F8")),
		T(bx(2.0, 0.6, 1.4), Vector3(0, 1.9, -0.6), Color("#FFC21A")),
		T(cyl(0.06, 1.6, 6), Vector3(0.8, 2.6, 1.0), Color("#C9D2E0")),
		T(cyl(0.05, 0.12, 14, 0.6), Vector3(0.8, 3.45, 1.0), Color("#F4F4F8"), Vector3.ONE, Vector3(30, 0, 0))]
	for i in 3:
		for sd in [-1.0, 1.0]:
			p.append(T(cyl(0.55, 0.4, 14), Vector3(sd * 1.5, 0.55, -1.3 + i * 1.3), Color("#3A3F4C"), Vector3.ONE, Vector3(0, 0, 90)))
			p.append(T(cyl(0.25, 0.44, 10), Vector3(sd * 1.5, 0.55, -1.3 + i * 1.3), Color("#C9D2E0"), Vector3.ONE, Vector3(0, 0, 90)))
	return Scenery.toy(p)


static func _space_props(s: Scenery) -> void:
	var rk := [[Color("#FF3B4E"), Color("#2FA8FF")], [Color("#2FA8FF"), Color("#FFC21A")], [Color("#8E5BE0"), Color("#3FE07A")]]
	for i in rk.size():
		var c: Array = rk[i]
		s._type("es_cohete%d" % i, Scenery.cached("es_cohete%d" % i, func() -> Mesh: return _rocket_mesh(c[0], c[1])), null, true)
	s._type("es_rampa", Scenery.cached("es_rampa", func() -> Mesh: return _pad_mesh()), null, false)
	var pls := [[Color("#FF8A4C"), Color("#FFD08A"), true], [Color("#5FD0FF"), Color("#2E7BD8"), false], [Color("#C98CFF"), Color("#8E5BE0"), true], [Color("#7CE08A"), Color("#2FA860"), false], [Color("#FF6F8E"), Color("#FFD0DC"), false]]
	for i in pls.size():
		var pc: Array = pls[i]
		s._type("es_planeta%d" % i, Scenery.cached("es_planeta%d" % i, func() -> Mesh: return _planet_mesh(pc[0], pc[1], pc[2])), null, false)
	s._type("es_soporte", Scenery.cached("es_soporte", func() -> Mesh: return _stand_mesh()), null, false, NEAR)
	s._type("es_hilo", Scenery.cached("es_hilo", func() -> Mesh: return Scenery.toy([T(cyl(0.04, 1.0, 4), Vector3(0, 0.5, 0), Color("#E8E8F0"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false)
	s._type("es_estrella", Scenery.cached("es_estrella", func() -> Mesh: return _glow_star_mesh()), null, false, NEAR)
	s._type("es_astronauta0", Scenery.cached("es_astronauta0", func() -> Mesh: return _astronaut_mesh(false)), null, true, NEAR)
	s._type("es_astronauta1", Scenery.cached("es_astronauta1", func() -> Mesh: return _astronaut_mesh(true)), null, true, NEAR)
	s._type("es_roca", Scenery.cached("es_roca", func() -> Mesh: return _rock_mesh()), null, false, NEAR)
	s._type("es_ovni", Scenery.cached("es_ovni", func() -> Mesh: return _ufo_mesh()), null, false)
	s._type("es_rover", Scenery.cached("es_rover", func() -> Mesh: return _rover_mesh()), null, true, NEAR)
	var lr := [0]   # contador (las lambdas copian los enteros en cada llamada)
	var f := func(sd: float, zq: float) -> void:
		var x: float = sd * s.r.randf_range(9.0, 26.0)
		var pick: float = s.r.randf()
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.17 and lr[0] <= 0:
			var sc: float = s.r.randf_range(1.2, 1.6)
			var xx: float = sd * maxf(absf(x), 13.0)
			s._put("es_rampa", Scenery.xf(Vector3(xx, LOW, zq), yaw, Vector3.ONE * sc))
			s._put("es_cohete%d" % s.r.randi_range(0, 2), Scenery.xf(Vector3(xx, LOW + 0.55 * sc + 0.9 * sc, zq), yaw, Vector3.ONE * sc))
			lr[0] = 2
		elif pick < 0.34:
			var sc2: float = s.r.randf_range(1.8, 3.0)
			s._put("es_soporte", Scenery.xf(Vector3(x, LOW, zq), 0.0, Vector3(1.0, sc2 * 0.9, 1.0)))
			s._put("es_planeta%d" % s.r.randi_range(0, 4), Scenery.xf(Vector3(x, LOW + sc2 * 2.4 + sc2, zq), yaw, Vector3.ONE * sc2, s.r.randf_range(-0.4, 0.4)))
		elif pick < 0.48:
			# planeta del móvil colgando del techo (el hilo se pierde hacia arriba)
			var sc3: float = s.r.randf_range(1.6, 2.6)
			var hy: float = LOW + s.r.randf_range(11.0, 17.0)
			var xh: float = sd * s.r.randf_range(12.0, 26.0)
			s._put("es_planeta%d" % s.r.randi_range(0, 4), Scenery.xf(Vector3(xh, hy, zq), yaw, Vector3.ONE * sc3, s.r.randf_range(-0.5, 0.5)))
			s._put("es_hilo", Scenery.xf(Vector3(xh, hy + sc3, zq), 0.0, Vector3(1.0, 60.0, 1.0)))
		elif pick < 0.64:
			for q in s.r.randi_range(2, 4):
				s._put("es_estrella", Scenery.xf(Vector3(x + s.r.randf_range(-4, 4), LOW + 0.03, zq + s.r.randf_range(-4, 4)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 2.2)))
		elif pick < 0.74:
			s._put("es_astronauta%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), (PI * 0.5 if sd > 0 else -PI * 0.5) + s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(1.5, 2.0)))
		elif pick < 0.86:
			for q in s.r.randi_range(2, 3):
				var sc4: float = s.r.randf_range(1.0, 2.2)
				s._put("es_roca", Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW + sc4 * 0.2, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * sc4))
		elif pick < 0.93:
			s._put("es_ovni", Scenery.xf(Vector3(sd * s.r.randf_range(14.0, 26.0), LOW + s.r.randf_range(8.0, 12.0), zq), yaw, Vector3.ONE * s.r.randf_range(1.3, 1.8), s.r.randf_range(-0.15, 0.15)))
		else:
			s._put("es_rover", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.3, 1.6)))
		lr[0] -= 1
	_sides(s, 18.0, 6.5, 10.0, f)
	# estrellas que brillan pegadas por todo el suelo, también lejos
	var z: float = 30.0
	while z > -s.total - 60.0:
		for q in 3:
			var xs: float = s.r.randf_range(30.0, 90.0) * (-1.0 if s.r.randf() < 0.5 else 1.0)
			s._put("es_estrella", Scenery.xf(Vector3(xs, LOW + 0.03, z + s.r.randf_range(-5, 5)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.5, 3.0)))
		z -= 9.0


# ============================================================ LA MONTAÑA DE COJINES

static func cojines(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("colcha", 1.0 / 16.0, 0.95), 420.0)
	# el camino es una bufanda de lana a rayas sobre una manta enrollada
	var roll := MeshKit.cylinder(4.4, total + 30.0, 28)
	var rm := s._mesh(roll, Scenery.tex("punto", 1.0 / 1.6, 0.95, Color("#B9A2E8"), 1.2), Vector3(0, -4.65, zc - 15.0))
	rm.rotation.x = PI * 0.5
	var scarf_cols := [Color("#FF5F6E"), Color("#FFF1D8"), Color("#3FB8C8")]
	for i in scarf_cols.size():
		var sc: Color = scarf_cols[i]
		s._type("co_bufanda%d" % i, Scenery.cached("co_bufanda", func() -> Mesh: return MeshKit.box(Vector3(HALF * 2 + 0.6, 0.3, 2.0))), Scenery.tex("punto", 1.0 / 1.2, 0.95, sc, 1.3), false, 0.0)
	var k := [0]   # contador (las lambdas copian los enteros en cada llamada)
	_along(s, 2.0, func(z: float) -> void:
		s._put("co_bufanda%d" % (k[0] % 3), Scenery.xf(Vector3(0, -0.13, z - 1.0)))
		k[0] += 1, 32.0)
	# borlas en los bordes de la bufanda de vez en cuando
	s._type("co_borla", Scenery.cached("co_borla", func() -> Mesh: return Scenery.toy([
		E(Vector3(0, 0, 0), Vector3(0.35, 0.35, 0.35), Color("#FF5F6E"), Vector3.ZERO, MeshKit.PLUSH, 10)])), null, false, NEAR)
	k[0] = 0
	_along(s, 6.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("co_borla", Scenery.xf(Vector3(sd * (HALF + 0.42), -0.2, z)))
		k[0] += 1)
	_cushion_props(s)
	_bedroom(s)


static func _cushion_mesh(c: Color, trim: Color, plush: bool) -> ArrayMesh:
	# cojín de verdad: cuadrado de esquinas redondeadas, abombado en el centro y fino en los
	# bordes (una esfera llevada a «cuadrado redondo»), con borlas en las esquinas y un botón.
	# ~480 triángulos (el primero tenía 1.768 y llenaba la escena de palitos)
	var kind: int = MeshKit.PLUSH if plush else MeshKit.MATTE
	var sm: SphereMesh = MeshKit.sphere(1.0, 16, 10)
	var arr: Array = sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var col := c
	col.a = kind / 10.0
	for q in v.size():
		var w: Vector3 = v[q]
		var a: Vector3 = w.abs()
		var d: float = pow(a.x * a.x * a.x * a.x + a.y * a.y * a.y * a.y + a.z * a.z * a.z * a.z, 0.25)
		var u: Vector3 = w / maxf(d, 0.0001)
		var edge: float = maxf(absf(u.x), absf(u.z))
		var puff: float = 1.0 - 0.55 * edge * edge * edge
		verts.append(Vector3(u.x * 1.0, u.y * 0.42 * puff, u.z * 1.0))
		var n := Vector3(u.x * u.x * u.x, u.y * u.y * u.y / 0.42, u.z * u.z * u.z)
		norms.append(n.normalized() if n.length() > 0.0001 else Vector3.UP)
		cols.append(col)
	var parts: Array = []
	for i in 4:
		var b: float = PI * 0.25 + PI * 0.5 * float(i)
		parts.append(E(Vector3(cos(b) * 1.3, 0.0, sin(b) * 1.3), Vector3(0.16, 0.16, 0.16), trim, Vector3.ZERO, MeshKit.PLUSH, 6))
	parts.append(T(cyl(0.13, 0.1, 8), Vector3(0, 0.43, 0), trim, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	parts.append(T(cyl(0.13, 0.1, 8), Vector3(0, -0.43, 0), trim, Vector3.ONE, Vector3.ZERO, MeshKit.PLASTIC))
	var extra: Array = MeshKit._arrays_for(parts, MeshKit.PLASTIC)
	var idx := PackedInt32Array(arr[Mesh.ARRAY_INDEX])
	var base: int = verts.size()
	verts.append_array(extra[Mesh.ARRAY_VERTEX])
	norms.append_array(extra[Mesh.ARRAY_NORMAL])
	cols.append_array(extra[Mesh.ARRAY_COLOR])
	for i in (extra[Mesh.ARRAY_INDEX] as PackedInt32Array):
		idx.append(base + i)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	am.surface_set_material(0, MeshKit.toy_mat())
	return am


static func _pillow_mesh() -> ArrayMesh:
	var w := Color("#FBF7F0")
	return Scenery.toy([E(Vector3(0, 0, 0), Vector3(1.6, 0.42, 0.95), w, Vector3.ZERO, MeshKit.MATTE, 18),
		T(bx(3.4, 0.06, 2.1), Vector3(0, 0, 0), Color("#F2E6F4"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])


static func _lamp_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(2.4, 0.6, 18), Vector3(0, 0.3, 0), Color("#C9A26E")),
		E(Vector3(0, 2.2, 0), Vector3(1.6, 2.0, 1.6), Color("#7FD0E8"), Vector3.ZERO, MeshKit.PLASTIC, 18),
		T(cyl(0.18, 6.0, 8), Vector3(0, 6.5, 0), Color("#C9A26E")),
		T(cyl(2.0, 4.0, 22, 3.6), Vector3(0, 10.4, 0), Color("#FFE9B0"), Vector3.ONE, Vector3(180, 0, 0), MeshKit.GLOW),
		E(Vector3(0, 9.2, 0), Vector3(0.7, 0.9, 0.7), Color("#FFF6C8"), Vector3.ZERO, MeshKit.GLOW, 12)]
	return Scenery.toy(p)


static func _clock_mesh() -> ArrayMesh:
	var r := Color("#FF5F6E")
	var p: Array = [T(cyl(1.4, 0.9, 20), Vector3(0, 1.6, 0), r, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(1.15, 0.95, 20), Vector3(0, 1.6, 0.02), Color("#FFFBEA"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(bx(0.1, 0.8, 0.1), Vector3(0, 1.95, 0.5), Color("#1A1420")),
		T(bx(0.6, 0.1, 0.1), Vector3(0.25, 1.6, 0.5), Color("#1A1420"))]
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 0.85, 3.05, 0), Vector3(0.55, 0.45, 0.55), Color("#FFD23F"), Vector3(0, 0, sd * 25), MeshKit.PLASTIC, 12))
		p.append(T(cyl(0.08, 0.6, 6), Vector3(sd * 0.9, 0.3, 0.3), Color("#C9C9C9")))
	return Scenery.toy(p)


static func _slipper_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.45, 0), Vector3(1.0, 0.55, 2.0), c, Vector3.ZERO, MeshKit.PLUSH, 16),
		E(Vector3(0, 0.2, 0), Vector3(1.08, 0.2, 2.1), Color("#FBF7F0"), Vector3.ZERO, MeshKit.MATTE, 14),
		E(Vector3(-0.4, 1.6, 1.3), Vector3(0.25, 0.9, 0.12), c, Vector3(-10, 0, 12), MeshKit.PLUSH, 10),
		E(Vector3(0.4, 1.6, 1.3), Vector3(0.25, 0.9, 0.12), c, Vector3(-10, 0, -12), MeshKit.PLUSH, 10),
		E(Vector3(-0.3, 0.95, 1.7), Vector3(0.12, 0.12, 0.08), Color("#1A1420"), Vector3.ZERO, MeshKit.PLASTIC, 8),
		E(Vector3(0.3, 0.95, 1.7), Vector3(0.12, 0.12, 0.08), Color("#1A1420"), Vector3.ZERO, MeshKit.PLASTIC, 8),
		E(Vector3(0, 0.8, 1.95), Vector3(0.14, 0.1, 0.08), Color("#FF8FB0"), Vector3.ZERO, MeshKit.PLASTIC, 8)])


static func _books_mesh() -> ArrayMesh:
	var p: Array = []
	var cols := [Color("#E8344E"), Color("#2FA8FF"), Color("#FFD23F"), Color("#3FBF3F"), Color("#8E5BE0")]
	var y: float = 0.0
	for i in 5:
		var h: float = 0.5 + 0.12 * float(i % 3)
		p.append(T(bx(3.4 - i * 0.15, h, 2.4), Vector3(0, y + h * 0.5, 0), cols[i], Vector3.ONE, Vector3(0, (i % 3 - 1) * 8.0, 0), MeshKit.MATTE))
		p.append(T(bx(3.3 - i * 0.15, h * 0.8, 2.42), Vector3(0.06, y + h * 0.5, 0), Color("#FBF7F0"), Vector3.ONE, Vector3(0, (i % 3 - 1) * 8.0, 0), MeshKit.MATTE))
		y += h
	return Scenery.toy(p)


static func _cushion_props(s: Scenery) -> void:
	var cc := [[Color("#FF8FA3"), Color("#FFFFFF"), true], [Color("#7CC8FF"), Color("#FFD45C"), false], [Color("#FFD45C"), Color("#FF7A1A"), true],
		[Color("#8EE08A"), Color("#FFFFFF"), false], [Color("#C9A2FF"), Color("#FFE14A"), true], [Color("#FFB070"), Color("#8E5BE0"), false]]
	for i in cc.size():
		var c: Array = cc[i]
		s._type("co_cojin%d" % i, Scenery.cached("co_cojin%d" % i, func() -> Mesh: return _cushion_mesh(c[0], c[1], c[2])), null, true)
		# los enormes del fondo, sin sombra (ahorran la mitad de sus triángulos)
		s._type("co_lejos%d" % i, Scenery.cached("co_cojin%d" % i, func() -> Mesh: return _cushion_mesh(c[0], c[1], c[2])), null, false)
	var blankets := [Color("#FF8FA3"), Color("#7CC8FF"), Color("#FFE08A"), Color("#B8E6A0")]
	for i in blankets.size():
		var bc: Color = blankets[i]
		s._type("co_manta%d" % i, Scenery.cached("co_manta", func() -> Mesh: return MeshKit.box(Vector3(7.0, 0.7, 4.6))), Scenery.tex("punto", 1.0 / 1.4, 0.95, bc, 1.3), true)
	s._type("co_almohada", Scenery.cached("co_almohada", func() -> Mesh: return _pillow_mesh()), null, true)
	s._type("co_lampara", Scenery.cached("co_lampara", func() -> Mesh: return _lamp_mesh()), null, true)
	s._type("co_reloj", Scenery.cached("co_reloj", func() -> Mesh: return _clock_mesh()), null, true, NEAR)
	s._type("co_zapatilla0", Scenery.cached("co_zapatilla0", func() -> Mesh: return _slipper_mesh(Color("#FFB7CE"))), null, true, NEAR)
	s._type("co_zapatilla1", Scenery.cached("co_zapatilla1", func() -> Mesh: return _slipper_mesh(Color("#B7E4FF"))), null, true, NEAR)
	s._type("co_libros", Scenery.cached("co_libros", func() -> Mesh: return _books_mesh()), null, true, NEAR)
	var ll := [0]   # contador (las lambdas copian los enteros en cada llamada)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.0, 24.0)
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.42:
			# montaña de cojines apilados de cualquier manera
			var y: float = LOW + 0.3
			var n: int = s.r.randi_range(2, 5)
			var sc: float = s.r.randf_range(3.2, 4.6)
			for q in n:
				var scq: float = sc * s.r.randf_range(0.8, 1.05)
				s._put("co_cojin%d" % s.r.randi_range(0, 5), Scenery.xf(Vector3(x + s.r.randf_range(-1.5, 1.5), y + 0.45 * scq, zq + s.r.randf_range(-1.5, 1.5)), s.r.randf_range(0, TAU), Vector3.ONE * scq, s.r.randf_range(-0.35, 0.35), s.r.randf_range(-0.35, 0.35)))
				y += 0.85 * scq
		elif pick < 0.6:
			var y2: float = LOW
			for q in s.r.randi_range(2, 4):
				s._put("co_manta%d" % s.r.randi_range(0, 3), Scenery.xf(Vector3(x, y2 + 0.35, zq), yaw + s.r.randf_range(-0.2, 0.2)))
				y2 += 0.7
		elif pick < 0.7:
			s._put("co_almohada", Scenery.xf(Vector3(x, LOW + 1.5, zq), yaw, Vector3.ONE * s.r.randf_range(2.6, 3.2), s.r.randf_range(-0.15, 0.15)))
		elif pick < 0.8:
			s._put("co_zapatilla%d" % s.r.randi_range(0, 1), Scenery.xf(Vector3(x, LOW, zq), (PI * 0.5 if sd < 0 else -PI * 0.5) + s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(1.6, 2.0)))
		elif pick < 0.88:
			s._put("co_libros", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		elif pick < 0.94 and ll[0] <= 0:
			s._put("co_lampara", Scenery.xf(Vector3(sd * s.r.randf_range(22.0, 30.0), LOW, zq), 0.0, Vector3.ONE * s.r.randf_range(1.3, 1.6)))
			ll[0] = 5
		else:
			s._put("co_reloj", Scenery.xf(Vector3(x, LOW, zq), (PI * 0.5 if sd < 0 else -PI * 0.5) + s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.3, 1.6)))
		ll[0] -= 1
	_sides(s, 16.0, 6.0, 9.0, f)
	# lomas de cojines enormes al fondo, a los lados
	var z: float = 20.0
	while z > -s.total - 40.0:
		for sd in [-1.0, 1.0]:
			var scb: float = s.r.randf_range(7.0, 10.0)
			s._put("co_lejos%d" % s.r.randi_range(0, 5), Scenery.xf(Vector3(sd * s.r.randf_range(32.0, 46.0), LOW + 0.4 * scb, z), s.r.randf_range(0, TAU), Vector3.ONE * scb, s.r.randf_range(-0.3, 0.3), s.r.randf_range(-0.3, 0.3)))
		z -= s.r.randf_range(14.0, 20.0)


## Paredes del dormitorio a lo lejos y cabecero de madera al fondo, con corazones y estrellas
static func _bedroom(s: Scenery) -> void:
	var zc: float = -s.total * 0.5 + 30.0
	var wall := Scenery.tex("papel_pared", 1.0 / 18.0, 0.9, Color("#F4D9EC"))
	for sd in [-1.0, 1.0]:
		var w := BoxMesh.new()
		w.size = Vector3(1.0, 90.0, s.total + 260.0)
		s._mesh(w, wall, Vector3(sd * 62.0, LOW + 43.0, zc - 40.0))
	var head := BoxMesh.new()
	head.size = Vector3(130.0, 40.0, 3.0)
	s._mesh(head, Scenery.tex("madera", 1.0 / 12.0, 0.55, Color("#E9C08E")), Vector3(0, LOW + 18.0, -s.total - 50.0), true)
	s._type("co_corazon", Scenery.cached("co_corazon", func() -> Mesh: return Scenery.toy([
		E(Vector3(-0.55, 0.3, 0), Vector3(0.75, 0.75, 0.3), Color("#FF5F7E")), E(Vector3(0.55, 0.3, 0), Vector3(0.75, 0.75, 0.3), Color("#FF5F7E")),
		MeshKit.cone(Vector3(0, -0.6, 0), 1.05, 1.4, Color("#FF5F7E"), Vector3(180, 0, 0))])), null, false, 0.0)
	for i in 7:
		s._put("co_corazon", Scenery.xf(Vector3(-48.0 + i * 16.0, LOW + 28.0, -s.total - 48.2), 0.0, Vector3.ONE * 3.0))
	var top := BoxMesh.new()
	top.size = Vector3(134.0, 3.0, 5.0)
	s._mesh(top, Scenery.tex("madera", 1.0 / 12.0, 0.5, Color("#D9A974")), Vector3(0, LOW + 38.5, -s.total - 50.0))


# ============================================================ EL JARDÍN

static func jardin(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("cesped", 1.0 / 6.0, 0.95), 420.0)
	# camino de losas sobre un caballón de tierra con el borde de césped
	var path := BoxMesh.new()
	path.size = Vector3(HALF * 2 + 0.8, 0.12, total)
	s._mesh(path, Scenery.tex("piedras", 1.0 / 6.5, 0.9), Vector3(0, -0.03, zc))
	s._mesh(Scenery.prism(HALF * 2 + 1.2, HALF * 2 + 18.0, -LOW + 0.5, total), Scenery.tex("tierra", 1.0 / 6.0, 0.95, Color.WHITE, 1.2), Vector3(0, -0.06, zc))
	s._type("ja_borde", Scenery.cached("ja_borde", func() -> Mesh: return Scenery.toy([E(Vector3.ZERO, Vector3(0.42, 0.3, 0.5), Color("#B8B0A4"), Vector3.ZERO, MeshKit.MATTE, 6)])), null, false, 100.0)
	_along(s, 1.1, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("ja_borde", Scenery.xf(Vector3(sd * (HALF + 0.5), 0.02, z + s.r.randf_range(-0.15, 0.15)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.85, 1.15))))
	_garden_props(s)
	_garden_fence(s)


static func _lettuce_mesh() -> ArrayMesh:
	var p: Array = []
	for i in 7:
		var a: float = TAU * float(i) / 7.0
		p.append(E(Vector3(cos(a) * 0.7, 0.55, sin(a) * 0.7), Vector3(0.8, 0.55, 0.38), Color("#8FD65A") if i % 2 == 0 else Color("#6FBF45"), Vector3(-30, -rad_to_deg(a) + 90, 0), MeshKit.PLASTIC, 8))
	p.append(E(Vector3(0, 0.75, 0), Vector3(0.65, 0.6, 0.65), Color("#C6EE8A"), Vector3.ZERO, MeshKit.PLASTIC, 10))
	return Scenery.toy(p)


static func _carrot_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.45, 0.9, 10, 0.5), Vector3(0, 0.3, 0), Color("#FF8A1F"))]
	for i in 5:
		var a: float = TAU * float(i) / 5.0
		p.append(T(cyl(0.08, 2.2, 5), Vector3(cos(a) * 0.25, 1.6, sin(a) * 0.25), Color("#4FB83A"), Vector3.ONE, Vector3(sin(a) * 22.0, 0, -cos(a) * 22.0)))
		p.append(E(Vector3(cos(a) * 0.55, 2.6, sin(a) * 0.55), Vector3(0.35, 0.22, 0.35), Color("#6FD04A"), Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


static func _tomato_mesh() -> ArrayMesh:
	var p: Array = [T(bx(0.14, 6.0, 0.14), Vector3(0, 3.0, 0), Color("#B9864E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in [Vector3(0.5, 2.0, 0.2), Vector3(-0.6, 3.0, -0.1), Vector3(0.4, 4.0, -0.3), Vector3(-0.3, 4.8, 0.3), Vector3(0, 1.2, -0.4)]:
		p.append(E(q, Vector3(1.0, 0.75, 0.9), Color("#4FA83A"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	for q in [Vector3(0.9, 1.6, 0.6), Vector3(-0.9, 2.6, 0.5), Vector3(0.8, 3.6, 0.5), Vector3(-0.4, 4.2, 0.8), Vector3(0.2, 2.4, 0.95)]:
		p.append(E(q, Vector3(0.42, 0.4, 0.42), Color("#FF3B2E"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	return Scenery.toy(p)


static func _sunflower_mesh() -> ArrayMesh:
	var g := Color("#3E9B3A")
	var p: Array = [T(cyl(0.3, 16.0, 8), Vector3(0, 8.0, 0), g)]
	for i in 4:
		var sd: float = -1.0 if i % 2 == 0 else 1.0
		p.append(E(Vector3(sd * 1.4, 4.0 + i * 2.5, 0), Vector3(1.5, 0.25, 0.9), Color("#4FAE45"), Vector3(0, 0, sd * -25), MeshKit.PLASTIC, 8))
	var head := Vector3(0, 16.4, 0.4)
	for i in 12:
		var a: float = TAU * float(i) / 12.0
		p.append(E(head + Vector3(cos(a) * 2.1, sin(a) * 2.1, -0.05), Vector3(1.25, 0.5, 0.12), Color("#FFC21A") if i % 2 == 0 else Color("#FFD84A"), Vector3(0, 0, rad_to_deg(a)), MeshKit.PLASTIC, 6))
	p.append(T(cyl(1.5, 0.5, 16), head, Color("#6B4220"), Vector3.ONE, Vector3(80, 0, 0), MeshKit.MATTE))
	p.append(E(head + Vector3(0, 0, 0.2), Vector3(1.25, 1.25, 0.25), Color("#4A2C14"), Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


static func _pumpkin_mesh() -> ArrayMesh:
	var o := Color("#FF8A1F")
	var p: Array = []
	for i in 7:
		var a: float = TAU * float(i) / 7.0
		p.append(E(Vector3(cos(a) * 0.55, 0.9, sin(a) * 0.55), Vector3(0.75, 0.9, 0.75), o if i % 2 == 0 else o.darkened(0.08), Vector3(0, -rad_to_deg(a), 0), MeshKit.PLASTIC, 12))
	p.append(T(cyl(0.16, 0.6, 8), Vector3(0, 1.95, 0), Color("#6B8A2E"), Vector3.ONE, Vector3(0, 0, 12)))
	p.append(E(Vector3(0.6, 1.8, 0.3), Vector3(0.6, 0.12, 0.45), Color("#4FA83A"), Vector3(0, 30, -15), MeshKit.PLASTIC, 8))
	return Scenery.toy(p)


static func _gnome_mesh() -> ArrayMesh:
	var p: Array = []
	p.append(T(cyl(0.85, 1.6, 14, 0.6), Vector3(0, 1.0, 0), Color("#2E6FD8")))
	p.append(T(bx(1.7, 0.2, 0.3), Vector3(0, 1.2, 0.0), Color("#4A2C14")))
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 0.4, 0.15, 0.25), Vector3(0.35, 0.2, 0.5), Color("#4A2C14"), Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(T(MeshKit.capsule(0.2, 1.0), Vector3(sd * 0.8, 1.5, 0.2), Color("#2E6FD8"), Vector3.ONE, Vector3(-30, 0, sd * 25)))
		p.append(E(Vector3(sd * 0.95, 1.1, 0.55), Vector3(0.2, 0.2, 0.2), Color("#F2C8A8"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(E(Vector3(0, 2.3, 0), Vector3(0.62, 0.6, 0.6), Color("#F2C8A8"), Vector3.ZERO, MeshKit.PLASTIC, 14))
	p.append(E(Vector3(0, 2.3, 0.6), Vector3(0.2, 0.18, 0.2), Color("#FF8F8F"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(MeshKit.cone(Vector3(0, 1.75, 0.35), 0.6, 1.4, Color("#FBF7F0"), Vector3(180, 0, 0)))
	p.append(MeshKit.cone(Vector3(0, 3.6, -0.1), 0.7, 2.6, Color("#E8344E"), Vector3(-10, 0, 0)))
	for sd in [-1.0, 1.0]:
		p.append(E(Vector3(sd * 0.22, 2.5, 0.52), Vector3(0.08, 0.1, 0.05), Color("#1A1420"), Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


static func _barrow_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.6, 1.2, 4, 2.2), Vector3(0, 2.1, 0), Color("#3FBF3F"), Vector3(1.0, 1.0, 1.4), Vector3(0, 45, 0)),
		T(cyl(0.9, 0.35, 16), Vector3(0, 0.9, 2.4), Color("#2A2A30"), Vector3.ONE, Vector3(0, 0, 90)),
		T(cyl(0.35, 0.4, 10), Vector3(0, 0.9, 2.4), Color("#FFC21A"), Vector3.ONE, Vector3(0, 0, 90))]
	for sd in [-1.0, 1.0]:
		p.append(T(cyl(0.1, 4.5, 6), Vector3(sd * 0.9, 1.7, -1.4), Color("#B9864E"), Vector3.ONE, Vector3(70, 0, 0), MeshKit.MATTE))
		p.append(T(cyl(0.08, 1.4, 6), Vector3(sd * 0.9, 0.7, -0.6), Color("#8A8A96")))
	p.append(E(Vector3(0, 2.6, 0), Vector3(1.4, 0.4, 1.8), Color("#6B4A2E"), Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


static func _birdhouse_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(0.14, 9.0, 6), Vector3(0, 4.5, 0), Color("#B9864E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.6, 1.6, 1.6), Vector3(0, 9.8, 0), Color("#FFD45C")),
		T(cyl(1.4, 1.2, 4, 0.02), Vector3(0, 11.2, 0), Color("#E8344E"), Vector3(1.0, 1.0, 1.0), Vector3(0, 45, 0)),
		T(cyl(0.32, 0.1, 12), Vector3(0, 10.0, 0.82), Color("#2A1A22"), Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(0.05, 0.5, 6), Vector3(0, 9.4, 0.95), Color("#B9864E"), Vector3.ONE, Vector3(90, 0, 0))])


static func _garden_props(s: Scenery) -> void:
	var soil := Scenery.tex("tierra", 1.0 / 5.0, 0.95, Color("#C9A07A"), 1.3)
	s._type("ja_bancal", Scenery.cached("ja_bancal", func() -> Mesh: return MeshKit.box(Vector3(5.0, 0.8, 14.0))), soil)
	s._type("ja_lechuga", Scenery.cached("ja_lechuga", func() -> Mesh: return _lettuce_mesh()), null, false, NEAR)
	s._type("ja_zanahoria", Scenery.cached("ja_zanahoria", func() -> Mesh: return _carrot_mesh()), null, false, NEAR)
	s._type("ja_tomatera", Scenery.cached("ja_tomatera", func() -> Mesh: return _tomato_mesh()), null, false, NEAR)
	s._type("ja_girasol", Scenery.cached("ja_girasol", func() -> Mesh: return _sunflower_mesh()), null, false)
	s._type("ja_calabaza", Scenery.cached("ja_calabaza", func() -> Mesh: return _pumpkin_mesh()), null, true, NEAR)
	s._type("ja_gnomo", Scenery.cached("ja_gnomo", func() -> Mesh: return _gnome_mesh()), null, false, NEAR)
	s._type("ja_carretilla", Scenery.cached("ja_carretilla", func() -> Mesh: return _barrow_mesh()), null, true, NEAR)
	s._type("ja_pajarera", Scenery.cached("ja_pajarera", func() -> Mesh: return _birdhouse_mesh()), null, true)
	s._type("ja_regadera", Scenery.cached("regadera", func() -> Mesh: return Scenery._watering_can_mesh()), null, true, NEAR)
	s._type("ja_caracol", Scenery.cached("caracol", func() -> Mesh: return Scenery._snail_mesh()), null, false, NEAR)
	s._type("ja_mariquita", Scenery.cached("mariquita", func() -> Mesh: return Scenery._ladybug_mesh()), null, false, NEAR)
	var fl := [Color("#FF4F6E"), Color("#FFD23F"), Color("#FF8BC2"), Color("#B07CFF")]
	for i in fl.size():
		var c: Color = fl[i]
		s._type("ja_tulipan%d" % i, Scenery.cached("tulipan%d" % i, func() -> Mesh: return Scenery._tulip_mesh(c)), null, false)
	s._type("ja_margarita", Scenery.cached("margarita", func() -> Mesh: return Scenery._daisy_mesh()), null, false)
	# bancales del huerto a los dos lados, cada uno con su hilera de hortalizas
	var z: float = 16.0
	while z > -s.total - 10.0:
		for sd in [-1.0, 1.0]:
			var x: float = sd * s.r.randf_range(11.0, 14.0)
			var crop: int = s.r.randi_range(0, 3)
			s._put("ja_bancal", Scenery.xf(Vector3(x, LOW + 0.4, z), 0.0))
			for q in 3:
				var zq: float = z - 4.8 + q * 4.8
				for cx in [-1.2, 1.2]:
					match crop:
						0:
							s._put("ja_lechuga", Scenery.xf(Vector3(x + cx, LOW + 0.8, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
						1:
							s._put("ja_zanahoria", Scenery.xf(Vector3(x + cx, LOW + 0.7, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.2)))
						2:
							if q % 2 == 0:
								s._put("ja_tomatera", Scenery.xf(Vector3(x + cx, LOW + 0.8, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.1)))
						_:
							if q % 2 == 1 and cx > 0:
								s._put("ja_calabaza", Scenery.xf(Vector3(x, LOW + 0.8, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.2, 1.6)))
		z -= 17.0
	# girasoles altos más afuera y otras cosas del jardín entre medias
	var lb := [0]   # contador (las lambdas copian los enteros en cada llamada)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(18.0, 30.0)
		var yaw: float = s.r.randf_range(0, TAU)
		if pick < 0.24:
			for q in s.r.randi_range(1, 2):
				s._put("ja_girasol", Scenery.xf(Vector3(x + s.r.randf_range(-2, 2), LOW, zq + s.r.randf_range(-3, 3)), s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(0.8, 1.1)))
		elif pick < 0.42:
			s._put("ja_gnomo", Scenery.xf(Vector3(sd * s.r.randf_range(8.5, 18.0), LOW, zq), (PI * 0.5 if sd < 0 else -PI * 0.5) + s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.3, 1.7)))
		elif pick < 0.52:
			s._put("ja_carretilla", Scenery.xf(Vector3(x, LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.2, 1.5)))
		elif pick < 0.6 and lb[0] <= 0:
			s._put("ja_pajarera", Scenery.xf(Vector3(x, LOW, zq), (PI * 0.5 if sd < 0 else -PI * 0.5), Vector3.ONE * 1.2))
			lb[0] = 4
		elif pick < 0.68:
			s._put("ja_regadera", Scenery.xf(Vector3(sd * s.r.randf_range(8.5, 16.0), LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.0, 1.3)))
		elif pick < 0.78:
			s._put("ja_caracol" if s.r.randf() < 0.5 else "ja_mariquita", Scenery.xf(Vector3(sd * s.r.randf_range(8.5, 16.0), LOW, zq), yaw, Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		else:
			for q in s.r.randi_range(2, 4):
				var pk: String = "ja_margarita" if s.r.randf() < 0.35 else "ja_tulipan%d" % s.r.randi_range(0, 3)
				s._put(pk, Scenery.xf(Vector3(x + s.r.randf_range(-3, 3), LOW, zq + s.r.randf_range(-3, 3)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.6, 0.9), s.r.randf_range(-0.1, 0.1)))
		lb[0] -= 1
	_sides(s, 12.0, 6.0, 9.0, f)


## Valla blanca de estacas a lo lejos y un seto al fondo
static func _garden_fence(s: Scenery) -> void:
	s._type("ja_estaca", Scenery.cached("ja_estaca", func() -> Mesh: return Scenery.toy([
		T(bx(1.0, 9.0, 0.3), Vector3(0, 4.5, 0), Color("#F7F4EC"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(0.72, 0.3, 4, 0.0), Vector3(0, 9.3, 0), Color("#F7F4EC"), Vector3(1.0, 1.4, 0.42), Vector3(0, 45, 0), MeshKit.MATTE)])), null, false,MID)
	s._type("ja_larguero", Scenery.cached("ja_larguero", func() -> Mesh: return Scenery.toy([
		T(bx(0.3, 0.7, 8.0), Vector3(0, 2.5, 0), Color("#ECE6D8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.3, 0.7, 8.0), Vector3(0, 6.5, 0), Color("#ECE6D8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, 0.0)
	var z: float = 40.0
	var k: int = 0
	while z > -s.total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("ja_estaca", Scenery.xf(Vector3(sd * 40.0, LOW, z), PI * 0.5))
			if k % 5 == 0:
				s._put("ja_larguero", Scenery.xf(Vector3(sd * 39.7, LOW, z - 4.0)))
		z -= 1.6
		k += 1
	var leaves := Scenery.tex("cesped", 1.0 / 5.0, 1.0, Color("#3E7F3A"))
	var hedge := BoxMesh.new()
	hedge.size = Vector3(240.0, 12.0, 9.0)
	s._mesh(hedge, leaves, Vector3(0, LOW + 6.0, -s.total - 70.0))
	s._type("ja_seto", Scenery.cached("seto_copa", func() -> Mesh: return MeshKit.sphere(1.0, 14, 8)), leaves, false, 0.0)
	var hx: float = -120.0
	while hx < 120.0:
		var rr: float = s.r.randf_range(4.2, 6.0)
		s._put("ja_seto", Scenery.xf(Vector3(hx, LOW + 11.0 + s.r.randf_range(-0.5, 0.8), -s.total - 70.0 + s.r.randf_range(-1.0, 1.0)), s.r.randf_range(0, TAU), Vector3(rr * 1.3, rr, rr)))
		hx += rr * 1.6
