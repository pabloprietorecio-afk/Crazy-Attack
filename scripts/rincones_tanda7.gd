class_name RinconesTanda7
extends RefCounted
## Rincones 18 a 21 (6 dic 2026; Pablo aprobó la lista de escenarios nuevos: «Todos ellos.
## ¡Adelante! Como siempre con máxima definición y resolución en escenarios, objetos y
## personajes propios»). Van por turno detrás de la tanda de la cocina (14-17): 18 castillo
## medieval, 19 barco pirata, 20 volcán de los dinosaurios y 21 Polo Norte navideño.
##
## Cada uno con su pista (nunca una carretera):
##   castillo: el adarve de losas de la muralla, con almenas, antorchas y un foso a cada lado
##   barco:    la cubierta de tablas de un galeón negro, con bordas, cañones y el mar alrededor
##   volcán:   un camino de basalto con grietas al rojo entre dos ríos de lava
##   polo:     un camino de hielo con barandillas de bastón de caramelo y guirnaldas de luces
## Texturas: tools/gen_rincones7.py. Escudos, banderas y mapas inventados. Mismo método que
## rincones_oficios.gd (MultiMesh troceado y el dado propio de Scenery: no cambia el trazado).

const LOW := Scenery.LOW
const HALF := Scenery.HALF
const NEAR := Scenery.NEAR
const MID := Scenery.MID
const WALL_X := 36.0

const STONE := Color("#B4AA98")
const STONE_D := Color("#7E766A")
const WOOD := Color("#8A5A32")
const WOOD_D := Color("#5A3A1E")
const IRON := Color("#3A3A42")
const GOLD := Color("#E8B83A")
const RED := Color("#C8202E")
const WHITE := Color("#F8F8F4")
const INK := Color("#1E1A24")
const FLAME := Color(1.6, 0.8, 0.25)
const FLAME2 := Color(2.0, 1.6, 0.5)

static var _mats: Dictionary = {}


static func T(mesh: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(mesh, pos, c, sc, rot, kind)


static func E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = MeshKit.PLASTIC, segs: int = 12) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func cyl(r: float, h: float, segs: int = 14, r_top: float = -1.0) -> CylinderMesh:
	return MeshKit.cylinder(r, h, segs, r_top)


static func bx(x: float, y: float, z: float) -> BoxMesh:
	return MeshKit.box(Vector3(x, y, z))


## Aro (TorusMesh, en el plano XZ): radio medio r y grosor del tubo
static func torus(r: float, tube: float, segs: int = 16, sides: int = 6) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - tube
	t.outer_radius = r + tube
	t.rings = MeshKit._segs(segs)
	t.ring_segments = sides
	return t


static func quad(w: float, h: float, rect: Rect2) -> ArrayMesh:
	return Hamburgueseria.quad(w, h, rect)


static func sheet_mat(name: String, emit: float = 0.2, unshaded: bool = false, cut: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%s_%s_%s" % [name, emit, unshaded, cut]
	if not _mats.has(key):
		var m := RinconesOficios.sheet_mat(name, emit, unshaded).duplicate() as StandardMaterial3D
		if cut:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## Llama de antorcha o de farol: tres gotas que brillan, de mayor a menor
static func _flame(p: Array, at: Vector3, s: float = 1.0) -> void:
	p.append(E(at + Vector3(0, 0.25 * s, 0), Vector3(0.24, 0.42, 0.24) * s, FLAME, Vector3.ZERO, MeshKit.GLOW, 10))
	p.append(E(at + Vector3(0.03 * s, 0.5 * s, 0), Vector3(0.13, 0.3, 0.13) * s, FLAME2, Vector3(0, 0, 8), MeshKit.GLOW, 8))
	p.append(E(at + Vector3(0, 0.18 * s, 0.05 * s), Vector3(0.12, 0.18, 0.12) * s, Color(2.2, 2.0, 1.2), Vector3.ZERO, MeshKit.GLOW, 8))


## Agua de foso o de mar: ondas, brillos y color según la profundidad (sin orilla)
static func _water_mat(shallow: Color, deep: Color, scale: float = 1.0, foam: float = 0.0) -> ShaderMaterial:
	var key: String = "agua_%s_%s_%s_%s" % [shallow.to_html(), deep.to_html(), scale, foam]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 shallow;
uniform vec3 deep;
uniform float sc = 1.0;
uniform float foam = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hh(i), hh(i + vec2(1, 0)), f.x), mix(hh(i + vec2(0, 1)), hh(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 q = wp.xz * 0.12 / sc;
	float n1 = vn(q + vec2(TIME * 0.12, TIME * 0.05));
	float n2 = vn(q * 2.3 - vec2(TIME * 0.09, -TIME * 0.11));
	float d = clamp(n1 * 0.6 + n2 * 0.4, 0.0, 1.0);
	vec3 c = mix(shallow, deep, smoothstep(0.25, 0.85, d));
	float crest = smoothstep(0.9, 0.97, fract(n1 * 3.0 + n2 - TIME * 0.15)) * foam;
	c = mix(c, vec3(1.0), crest * 0.45);
	vec2 g = floor(wp.xz * 1.3);
	float sp = step(0.99, hh(g + floor(TIME * 3.0))) * 0.8;
	ALBEDO = c;
	EMISSION = vec3(sp) + c * 0.08;
	ROUGHNESS = 0.1;
	SPECULAR = 0.7;
	vec3 wn = vec3((n1 - 0.5) * 0.35, 1.0, (n2 - 0.5) * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz);
}
"""
	m.shader = sh
	m.set_shader_parameter("shallow", Vector3(shallow.r, shallow.g, shallow.b))
	m.set_shader_parameter("deep", Vector3(deep.r, deep.g, deep.b))
	m.set_shader_parameter("sc", scale)
	m.set_shader_parameter("foam", foam)
	_mats[key] = m
	return m


## Nieve que cae o ceniza y chispas que suben: partículas que siguen a la cámara
static func _weather(s: Scenery, kind: String) -> void:
	var p := Tiempo.new()
	p.kind = kind
	s.root.add_child(p)


# ============================================================ CASTILLO MEDIEVAL

## El pelotón avanza por el adarve de la muralla de un castillo de juguete: losas de piedra entre
## almenas con antorchas; abajo, un foso verde a cada lado y, más allá, el patio de armas con
## tiendas de torneo, catapultas, armeros, dianas, balas de paja y torres con tejados de colores.
## Al fondo, la torre del homenaje con un gran tapiz. Cada tanto, un tramo de puente levadizo.
static func castillo(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("cesped", 1.0 / 10.0, 0.95, Color("#B8D890")), 420.0)
	# foso de agua verde a los dos lados de la muralla (con sus orillas de piedra)
	var moat := PlaneMesh.new()
	moat.size = Vector2(9.0, total + 300.0)
	for sd in [-1.0, 1.0]:
		s._mesh(moat, _water_mat(Color("#2E7A5A"), Color("#123A30"), 0.6), Vector3(sd * 8.9, LOW + 0.6, zc - 40.0))
		var bank := BoxMesh.new()
		bank.size = Vector3(1.0, 1.4, total + 300.0)
		s._mesh(bank, Scenery.tex("castillo_muro", 1.0 / 6.0, 0.9, Color("#C8C0B0")), Vector3(sd * 13.6, LOW + 0.5, zc - 40.0))
	# la muralla: adarve de losas arriba y lienzo de sillares hasta el agua
	RinconesOficios._deck(s, "castillo_adarve", 0.9, Scenery.tex("castillo_muro", 1.0 / 7.0, 0.9), null)
	var plinth := BoxMesh.new()
	plinth.size = Vector3(HALF * 2 + 1.6, 1.6, total)
	s._mesh(plinth, Scenery.tex("castillo_muro", 1.0 / 7.0, 0.9, Color("#A8A090")), Vector3(0, LOW + 0.8, zc))
	var wall_mat := Scenery.tex("castillo_muro", 1.0 / 7.0, 0.9)
	# almenas: merlones con su albardilla a cada lado (hueco cada 1,7 m)
	s._type("ca_merlon", Scenery.cached("ca_merlon", func() -> Mesh: return MeshKit.box(Vector3(0.7, 1.15, 1.05))), wall_mat, true, MID)
	s._type("ca_albardilla", Scenery.cached("ca_albardilla", func() -> Mesh: return Scenery.toy([
		T(bx(0.84, 0.14, 1.2), Vector3.ZERO, Color("#C9C0AE"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)])), null, false, NEAR)
	s._type("ca_antorcha", Scenery.cached("ca_antorcha", func() -> Mesh: return _torch_mesh()), null, false, NEAR)
	s._type("ca_cadena", Scenery.cached("ca_cadena", func() -> Mesh: return _chain_mesh(9.0)), null, false, NEAR)
	s._type("ca_puente", Scenery.cached("ca_puente", func() -> Mesh: return MeshKit.box(Vector3(HALF * 2 + 0.3, 0.12, 7.0))), Scenery.tex("tablas", 1.0 / 4.2, 0.85, Color("#C89A6A")), false, MID)
	s._type("ca_herraje", Scenery.cached("ca_herraje", func() -> Mesh: return _bridge_irons_mesh()), null, false, NEAR)
	s._type("ca_garita", Scenery.cached("ca_garita", func() -> Mesh: return _gate_post_mesh()), null, true)
	var k := [0]   # contador (las lambdas copian los enteros en cada llamada)
	EscenasNuevas._along(s, 1.7, func(z: float) -> void:
		var bridge: bool = (k[0] % 52) >= 47
		if not bridge:
			for sd in [-1.0, 1.0]:
				s._put("ca_merlon", Scenery.xf(Vector3(sd * (HALF + 0.55), 0.42, z)))
				s._put("ca_albardilla", Scenery.xf(Vector3(sd * (HALF + 0.55), 1.06, z)))
			if k[0] % 7 == 3:
				var sd2: float = -1.0 if (k[0] / 7) % 2 == 0 else 1.0
				s._put("ca_antorcha", Scenery.xf(Vector3(sd2 * (HALF + 0.55), 1.12, z), 0.0))
		elif (k[0] % 52) == 49:
			# tramo de puente levadizo: tablas con herrajes, cadenas que suben a dos garitas
			s._put("ca_puente", Scenery.xf(Vector3(0, 0.07, z)))
			s._put("ca_herraje", Scenery.xf(Vector3(0, 0.13, z)))
			for sd in [-1.0, 1.0]:
				s._put("ca_garita", Scenery.xf(Vector3(sd * (HALF + 1.2), LOW, z - 3.4), 0.0))
				s._put("ca_cadena", Scenery.xf(Vector3(sd * (HALF + 0.3), 0.15, z + 2.8), 0.0, Vector3.ONE, 0.0, -sd * 0.62))
		k[0] += 1, 24.0)
	_castle_props(s)
	_castle_walls(s)


## Antorcha de hierro con su llama
static func _torch_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.07, 0.8, 8, 0.1), Vector3(0, 0.4, 0), IRON),
		T(cyl(0.16, 0.24, 10, 0.12), Vector3(0, 0.86, 0), IRON),
		T(cyl(0.12, 0.12, 10), Vector3(0, 0.96, 0), Color("#6A3A1A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	_flame(p, Vector3(0, 0.98, 0), 0.75)
	return Scenery.toy(p)


## Cadena del puente levadizo: eslabones alternos (sube en Y desde el origen)
static func _chain_mesh(length: float) -> ArrayMesh:
	var p: Array = []
	var n: int = int(length / 0.32)
	for q in n:
		p.append(T(torus(0.13, 0.04, 10, 6), Vector3(0, q * 0.32, 0), IRON, Vector3(1, 1.6, 1), Vector3(0, 90 * (q % 2), 90)))
	return Scenery.toy(p)


static func _bridge_irons_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 3:
		p.append(T(bx(HALF * 2 + 0.3, 0.05, 0.3), Vector3(0, 0, -2.6 + q * 2.6), IRON, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		for sx in [-3.0, -1.0, 1.0, 3.0]:
			p.append(T(cyl(0.07, 0.06, 8), Vector3(sx, 0.03, -2.6 + q * 2.6), Color("#8A8A92")))
	return Scenery.toy(p)


## Garita del puente: torrecilla de piedra con almenas y tejadillo de pizarra (desde el suelo)
static func _gate_post_mesh() -> ArrayMesh:
	var p: Array = [T(bx(1.4, 9.4, 1.4), Vector3(0, 4.7, 0), STONE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(1.7, 0.3, 1.7), Vector3(0, 9.5, 0), STONE_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 4:
		var a: float = q * PI * 0.5
		p.append(T(bx(0.5, 0.6, 0.5), Vector3(cos(a) * 0.6, 9.95, sin(a) * 0.6), STONE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(1.15, 2.2, 4, 0.0), Vector3(0, 11.3, 0), Color("#3A4A6A"), Vector3.ONE, Vector3(0, 45, 0)))
	p.append(T(cyl(0.05, 1.0, 6), Vector3(0, 12.8, 0), IRON))
	p.append(T(bx(0.7, 0.4, 0.04), Vector3(0.36, 13.0, 0), RED, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# polea de la cadena
	p.append(T(cyl(0.35, 0.3, 14), Vector3(0, 8.6, 0.75), IRON, Vector3.ONE, Vector3(90, 0, 0)))
	return Scenery.toy(p)


## Torre redonda de juguete: cuerpo de sillares, matacán, almenas y tejado cónico de color
static func _tower_mesh(roof: Color) -> ArrayMesh:
	var p: Array = [T(cyl(3.0, 17.0, 28), Vector3(0, 8.5, 0), STONE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(3.5, 1.2, 28), Vector3(0, 17.4, 0), STONE_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(3.2, 0.5, 28), Vector3(0, 0.25, 0), STONE_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 12:
		var a: float = q * TAU / 12.0
		p.append(T(bx(1.1, 1.1, 0.7), Vector3(cos(a) * 3.2, 18.55, sin(a) * 3.2), STONE, Vector3.ONE, Vector3(0, -rad_to_deg(a) + 90, 0), MeshKit.MATTE))
		# hiladas marcadas
	for q in 6:
		p.append(T(cyl(3.03, 0.08, 28), Vector3(0, 2.4 + q * 2.6, 0), STONE_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(3.7, 6.5, 28, 0.0), Vector3(0, 22.3, 0), roof))
	p.append(T(cyl(3.75, 0.3, 28), Vector3(0, 19.2, 0), roof.darkened(0.3)))
	p.append(T(cyl(0.07, 2.4, 6), Vector3(0, 26.4, 0), IRON))
	p.append(T(bx(1.6, 0.9, 0.05), Vector3(0.82, 27.1, 0), GOLD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# saeteras con luz y una ventana ojival
	for q in 3:
		var a2: float = 1.2 + q * 1.1
		p.append(T(bx(0.3, 1.6, 0.2), Vector3(cos(a2) * 2.98, 6.0 + q * 3.5, sin(a2) * 2.98), INK, Vector3.ONE, Vector3(0, -rad_to_deg(a2) + 90, 0), MeshKit.MATTE))
	p.append(T(bx(1.0, 1.8, 0.2), Vector3(0, 14.0, 2.98), Color("#FFD27A"), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	p.append(T(cyl(0.5, 0.2, 12), Vector3(0, 14.9, 2.98), Color("#FFD27A"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW))
	return Scenery.toy(p)


## Tienda de torneo: pabellón redondo a gajos de dos colores, faldón de picos y banderola
static func _tent_mesh(a: Color, b: Color) -> ArrayMesh:
	var p: Array = []
	var n: int = 12
	for q in n:
		var ang: float = q * TAU / n
		var c: Color = a if q % 2 == 0 else b
		p.append(T(bx(1.65, 4.2, 0.08), Vector3(cos(ang) * 3.0, 2.1, sin(ang) * 3.0), c, Vector3.ONE, Vector3(0, -rad_to_deg(ang) + 90, 0), MeshKit.MATTE))
		p.append(T(cyl(0.45, 0.8, 3, 0.0), Vector3(cos(ang) * 3.1, 3.9, sin(ang) * 3.1), b if q % 2 == 0 else a, Vector3(1, 1, 0.2), Vector3(180, -rad_to_deg(ang) + 90, 0), MeshKit.MATTE))
	p.append(T(cyl(3.5, 3.4, n, 0.12), Vector3(0, 5.9, 0), a, Vector3.ONE, Vector3(0, 15, 0), MeshKit.MATTE))
	p.append(T(cyl(3.55, 0.3, n), Vector3(0, 4.3, 0), GOLD, Vector3.ONE, Vector3.ZERO))
	p.append(T(cyl(0.08, 2.2, 6), Vector3(0, 8.3, 0), WOOD_D))
	p.append(E(Vector3(0, 9.4, 0), Vector3(0.2, 0.2, 0.2), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 10))
	p.append(T(bx(1.8, 0.6, 0.04), Vector3(0.95, 9.0, 0), b, Vector3.ONE, Vector3(0, 0, -6), MeshKit.MATTE))
	# entrada abierta (cortina recogida y hueco oscuro)
	p.append(T(bx(1.6, 3.4, 0.1), Vector3(0, 1.7, 3.02), Color("#2A1E22"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Catapulta de madera con su cuchara cargada con una bala de piedra
static func _catapult_mesh() -> ArrayMesh:
	var p: Array = []
	for sx in [-1.0, 1.0]:
		p.append(T(bx(0.35, 0.35, 5.0), Vector3(sx * 1.2, 0.9, 0), WOOD))
		p.append(T(bx(0.3, 2.8, 0.3), Vector3(sx * 1.2, 2.3, 0.4), WOOD, Vector3.ONE, Vector3(-12, 0, 0)))
		for sz in [-1.0, 1.0]:
			p.append(T(cyl(0.75, 0.25, 16), Vector3(sx * 1.45, 0.75, sz * 1.8), WOOD_D, Vector3.ONE, Vector3(0, 0, 90)))
			p.append(T(cyl(0.2, 0.3, 8), Vector3(sx * 1.5, 0.75, sz * 1.8), IRON, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(bx(2.7, 0.3, 0.3), Vector3(0, 0.9, 1.8), WOOD))
	p.append(T(bx(2.7, 0.3, 0.3), Vector3(0, 0.9, -1.8), WOOD))
	p.append(T(bx(2.8, 0.3, 0.3), Vector3(0, 3.5, 0.9), WOOD))
	p.append(T(cyl(0.35, 2.4, 12), Vector3(0, 1.4, -0.4), Color("#C8A878"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.MATTE))
	p.append(T(bx(0.3, 0.3, 4.6), Vector3(0, 2.4, -1.4), WOOD, Vector3.ONE, Vector3(-30, 0, 0)))
	p.append(T(cyl(0.6, 0.35, 12, 0.75), Vector3(0, 3.6, -3.4), WOOD_D, Vector3.ONE, Vector3(-30, 0, 0)))
	p.append(E(Vector3(0, 4.0, -3.5), Vector3(0.55, 0.5, 0.55), Color("#8E8E86"), Vector3.ZERO, MeshKit.MATTE, 12))
	return Scenery.toy(p)


## Armero: caballete con lanzas de punta de hierro y dos escudos apoyados
static func _rack_mesh() -> ArrayMesh:
	var p: Array = [T(bx(4.0, 0.25, 0.3), Vector3(0, 2.4, 0), WOOD), T(bx(4.0, 0.25, 0.3), Vector3(0, 0.9, 0), WOOD)]
	for sx in [-1.8, 1.8]:
		p.append(T(bx(0.3, 2.8, 0.3), Vector3(sx, 1.4, 0), WOOD_D))
	for q in 6:
		var x: float = -1.5 + q * 0.6
		p.append(T(cyl(0.06, 4.6, 6), Vector3(x, 2.3, 0.18), Color("#B08A5A"), Vector3.ONE, Vector3(-6, 0, 0)))
		p.append(T(cyl(0.12, 0.6, 4, 0.0), Vector3(x, 4.85, 0.42), Color("#C8CCD4"), Vector3.ONE, Vector3(-6, 45, 0)))
	var cols := [RED, Color("#2A5AA8")]
	for q in 2:
		var x2: float = -1.0 + q * 2.0
		p.append(T(cyl(0.85, 0.12, 20), Vector3(x2, 1.0, 0.55), cols[q], Vector3(1, 1, 1.15), Vector3(78, 0, 0)))
		p.append(T(cyl(0.88, 0.08, 20), Vector3(x2, 1.0, 0.5), GOLD, Vector3(1, 1, 1.15), Vector3(78, 0, 0)))
		p.append(E(Vector3(x2, 1.02, 0.66), Vector3(0.2, 0.2, 0.1), GOLD, Vector3(-12, 0, 0), MeshKit.PLASTIC, 10))
	return Scenery.toy(p)


## Diana de tiro con arco sobre su caballete, con dos flechas clavadas
static func _target_mesh() -> ArrayMesh:
	var p: Array = []
	var rings := [Color("#F4ECD8"), INK, Color("#2A7AD8"), RED, GOLD]
	for q in rings.size():
		p.append(T(cyl(1.3 - q * 0.25, 0.3 + q * 0.02, 24), Vector3(0, 2.4, 0), rings[q], Vector3.ONE, Vector3(80, 0, 0), MeshKit.MATTE))
	p.append(T(cyl(1.38, 0.28, 24), Vector3(0, 2.4, -0.05), Color("#D8C090"), Vector3.ONE, Vector3(80, 0, 0), MeshKit.MATTE))
	for sx in [-0.7, 0.7]:
		p.append(T(bx(0.18, 3.4, 0.18), Vector3(sx, 1.5, -0.4), WOOD, Vector3.ONE, Vector3(15, 0, sx * 10)))
	p.append(T(bx(0.18, 3.2, 0.18), Vector3(0, 1.4, -1.1), WOOD, Vector3.ONE, Vector3(-25, 0, 0)))
	for q in 2:
		var at := Vector3(-0.3 + q * 0.5, 2.5 + q * 0.3, 0.4)
		p.append(T(cyl(0.04, 1.4, 6), at + Vector3(0, 0, 0.65), Color("#B08A5A"), Vector3.ONE, Vector3(90 - 10 + q * 15, 0, 0)))
		p.append(T(bx(0.02, 0.2, 0.3), at + Vector3(0, 0, 1.25), RED, Vector3.ONE, Vector3(0, 0, 0), MeshKit.MATTE))
	return Scenery.toy(p)


## Bala de paja con dos cuerdas
static func _hay_mesh() -> ArrayMesh:
	var hay := Color("#E8C860")
	return Scenery.toy([T(bx(3.0, 1.6, 1.8), Vector3(0, 0.8, 0), hay, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.04, 1.62, 0.12), Vector3(0, 0.8, -0.5), Color("#B08A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.04, 1.62, 0.12), Vector3(0, 0.8, 0.5), Color("#B08A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(2.6, 1.2, 1.4), Vector3(0.6, 2.2, 0.0), hay.darkened(0.05), Vector3.ONE, Vector3(0, 20, 0), MeshKit.MATTE)])


## Barril con aros de hierro
static func _barrel_mesh(c: Color = WOOD) -> ArrayMesh:
	var p: Array = [T(cyl(0.8, 2.0, 18, 0.8), Vector3(0, 1.0, 0), c, Vector3(1.1, 1, 1.1), Vector3.ZERO, MeshKit.MATTE)]
	p.append(T(cyl(0.95, 1.2, 18), Vector3(0, 1.0, 0), c.lightened(0.05), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for y in [0.25, 0.8, 1.2, 1.75]:
		p.append(T(cyl(0.93 if y > 0.5 and y < 1.5 else 0.9, 0.1, 18), Vector3(0, y, 0), IRON))
	p.append(T(cyl(0.82, 0.04, 18), Vector3(0, 2.0, 0), c.darkened(0.25), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Pila de balas de cañón
static func _balls_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 6:
		var row: int = 0 if q < 3 else (1 if q < 5 else 2)
		var i: int = q if q < 3 else (q - 3 if q < 5 else 0)
		var nrow: int = 3 - row
		p.append(E(Vector3((i - (nrow - 1) * 0.5) * 0.9, 0.45 + row * 0.75, 0), Vector3(0.45, 0.45, 0.45), Color("#2E2E34"), Vector3.ZERO, MeshKit.PLASTIC, 12))
	return Scenery.toy(p)


## Caballo de madera de entrenamiento (de juguete): tronco, cabeza y gualdrapa a cuadros
static func _horse_mesh(c: Color) -> ArrayMesh:
	var p: Array = [E(Vector3(0, 2.4, 0), Vector3(0.9, 0.75, 1.7), Color("#E8DCC8"), Vector3.ZERO, MeshKit.MATTE, 16)]
	for sx in [-0.55, 0.55]:
		for sz in [-1.1, 1.1]:
			p.append(T(cyl(0.2, 2.0, 10, 0.16), Vector3(sx, 1.0, sz), Color("#E8DCC8"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
			p.append(T(cyl(0.22, 0.25, 10), Vector3(sx, 0.12, sz), INK))
	p.append(T(cyl(0.38, 1.8, 12, 0.3), Vector3(0, 3.4, 1.6), Color("#E8DCC8"), Vector3.ONE, Vector3(-30, 0, 0), MeshKit.MATTE))
	p.append(E(Vector3(0, 4.2, 2.3), Vector3(0.35, 0.4, 0.75), Color("#E8DCC8"), Vector3(25, 0, 0), MeshKit.MATTE, 14))
	p.append(E(Vector3(0, 4.25, 1.9), Vector3(0.1, 0.5, 0.5), INK, Vector3(-10, 0, 0), MeshKit.MATTE, 10))
	for sx in [-0.2, 0.2]:
		p.append(E(Vector3(sx * 1.4, 4.4, 2.5), Vector3(0.07, 0.07, 0.07), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(T(cyl(0.08, 0.4, 6, 0.0), Vector3(sx, 4.75, 2.05), Color("#E8DCC8")))
	# gualdrapa de dos colores con borde dorado
	p.append(E(Vector3(0, 2.3, 0), Vector3(0.95, 0.65, 1.55), c, Vector3.ZERO, MeshKit.MATTE, 16))
	p.append(T(bx(1.95, 0.08, 3.1), Vector3(0, 1.9, 0), GOLD, Vector3.ONE, Vector3.ZERO))
	p.append(T(bx(1.2, 0.3, 1.0), Vector3(0, 3.15, -0.1), Color("#6A3A1A")))
	return Scenery.toy(p)


## Pozo de piedra con tejadillo, cubo y manivela
static func _well_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(1.6, 1.6, 20), Vector3(0, 0.8, 0), STONE, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(1.2, 1.62, 20), Vector3(0, 0.82, 0), Color("#1E3A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(1.7, 0.2, 20), Vector3(0, 1.65, 0), STONE_D, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for sx in [-1.4, 1.4]:
		p.append(T(bx(0.22, 2.8, 0.22), Vector3(sx, 3.0, 0), WOOD))
	p.append(T(cyl(0.12, 3.0, 8), Vector3(0, 3.6, 0), WOOD_D, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(cyl(0.03, 1.4, 6), Vector3(0, 2.9, 0), Color("#C8B080")))
	p.append(T(cyl(0.28, 0.45, 10, 0.34), Vector3(0, 2.1, 0), WOOD))
	p.append(T(cyl(2.4, 1.3, 4, 0.05), Vector3(0, 5.0, 0), Color("#A8382E"), Vector3(1, 1, 0.7), Vector3(0, 45, 0)))
	return Scenery.toy(p)


static func _castle_props(s: Scenery) -> void:
	s._type("ca_tienda0", Scenery.cached("ca_tienda0", func() -> Mesh: return _tent_mesh(Color("#E8343E"), Color("#F8F0DC"))), null, true)
	s._type("ca_tienda1", Scenery.cached("ca_tienda1", func() -> Mesh: return _tent_mesh(Color("#2A6AD8"), Color("#FFD23F"))), null, true)
	s._type("ca_tienda2", Scenery.cached("ca_tienda2", func() -> Mesh: return _tent_mesh(Color("#3FA84A"), Color("#F8F0DC"))), null, true)
	s._type("ca_catapulta", Scenery.cached("ca_catapulta", func() -> Mesh: return _catapult_mesh()), null, true)
	s._type("ca_armero", Scenery.cached("ca_armero", func() -> Mesh: return _rack_mesh()), null, true)
	s._type("ca_diana", Scenery.cached("ca_diana", func() -> Mesh: return _target_mesh()), null, true)
	s._type("ca_paja", Scenery.cached("ca_paja", func() -> Mesh: return _hay_mesh()), null, true)
	s._type("ca_barril", Scenery.cached("ca_barril", func() -> Mesh: return _barrel_mesh()), null, true, NEAR)
	s._type("ca_balas", Scenery.cached("ca_balas", func() -> Mesh: return _balls_mesh()), null, true, NEAR)
	s._type("ca_caballo0", Scenery.cached("ca_caballo0", func() -> Mesh: return _horse_mesh(Color("#C8202E"))), null, true)
	s._type("ca_caballo1", Scenery.cached("ca_caballo1", func() -> Mesh: return _horse_mesh(Color("#2A5AA8"))), null, true)
	s._type("ca_pozo", Scenery.cached("ca_pozo", func() -> Mesh: return _well_mesh()), null, true)
	s._type("ca_torre0", Scenery.cached("ca_torre0", func() -> Mesh: return _tower_mesh(Color("#C8202E"))), Scenery.tex("castillo_muro", 1.0 / 6.0, 0.9), true, 0.0)
	s._type("ca_torre1", Scenery.cached("ca_torre1", func() -> Mesh: return _tower_mesh(Color("#2A5AA8"))), null, true, 0.0)
	# primera fila, junto al foso: barriles, balas, paja, dianas y armeros
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(15.5, 19.0)
		if pick < 0.2:
			s._put("ca_barril", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.1, 1.4)))
			s._put("ca_barril", Scenery.xf(Vector3(x + sd * 1.9, LOW, zq + 1.2), s.r.randf_range(0, TAU), Vector3.ONE * 1.2))
		elif pick < 0.35:
			s._put("ca_balas", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		elif pick < 0.55:
			s._put("ca_paja", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
		elif pick < 0.72:
			s._put("ca_diana", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.3, 0.3), Vector3.ONE * 1.3))
		else:
			s._put("ca_armero", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.2, 0.2), Vector3.ONE * 1.2))
	EscenasNuevas._sides(s, 10.0, 8.0, 12.0, f)
	# segunda fila: tiendas de torneo, catapultas, caballos de madera y el pozo
	var z: float = 4.0
	var n := [0]
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-4.0, 4.0)
			var pick2: float = s.r.randf()
			var x2: float = sd * s.r.randf_range(23.0, 28.0)
			if pick2 < 0.4:
				s._put("ca_tienda%d" % (n[0] % 3), Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.15, 1.35)))
				n[0] += 1
			elif pick2 < 0.62:
				s._put("ca_catapulta", Scenery.xf(Vector3(x2, LOW, zq), -sd * 0.3 + s.r.randf_range(-0.3, 0.3) + PI, Vector3.ONE * 1.3))
			elif pick2 < 0.85:
				s._put("ca_caballo%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(-0.5, 0.5) + (PI if s.r.randf() < 0.5 else 0.0), Vector3.ONE * 1.3))
			else:
				s._put("ca_pozo", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		z -= s.r.randf_range(16.0, 22.0)
	# torres a lo largo del patio (alternando el color del tejado)
	z = -10.0
	var q := 0
	while z > -s.total - 30.0:
		for sd in [-1.0, 1.0]:
			s._put("ca_torre%d" % ((q + (1 if sd > 0 else 0)) % 2), Scenery.xf(Vector3(sd * 31.0, LOW, z + (0.0 if sd < 0 else 30.0)), s.r.randf_range(0, TAU)))
		q += 1
		z -= 60.0


## Murallas exteriores del patio (a los lados, con almenas y estandartes) y la torre del
## homenaje al fondo, con el gran tapiz y dos torres con tejado
static func _castle_walls(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var len: float = total + 260.0
	var wall := Scenery.tex("castillo_muro", 1.0 / 7.0, 0.9)
	for sd in [-1.0, 1.0]:
		var w := BoxMesh.new()
		w.size = Vector3(3.0, 22.0, len)
		s._mesh(w, wall, Vector3(sd * (WALL_X + 1.0), LOW + 11.0, zc - 40.0))
		var cap := BoxMesh.new()
		cap.size = Vector3(3.6, 0.6, len)
		s._mesh(cap, Scenery.flat_mat(Color("#9A9284"), 0.9), Vector3(sd * (WALL_X + 1.0), LOW + 22.3, zc - 40.0))
	s._type("ca_merlon_ext", Scenery.cached("ca_merlon_ext", func() -> Mesh: return MeshKit.box(Vector3(3.2, 2.2, 1.8))), wall, false, 0.0)
	var z: float = 30.0
	while z > -total - 200.0:
		for sd in [-1.0, 1.0]:
			s._put("ca_merlon_ext", Scenery.xf(Vector3(sd * (WALL_X + 1.0), LOW + 23.7, z)))
		z -= 3.6
	# estandartes colgados de la muralla
	for i in 4:
		var rc: Rect2 = RinconesOficios.cell(i, 4, 1)
		s._type("ca_estandarte%d" % i, Scenery.cached("ca_estandarte%d" % i, func() -> Mesh: return quad(5.0, 10.0, rc)), sheet_mat("castillo_estandartes", 0.12, false, true), false)
	s._type("ca_barra", Scenery.cached("ca_barra", func() -> Mesh: return Scenery.toy([
		T(cyl(0.15, 6.0, 8), Vector3.ZERO, WOOD_D, Vector3.ONE, Vector3(0, 0, 90)),
		E(Vector3(-3.1, 0, 0), Vector3(0.28, 0.28, 0.28), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 10),
		E(Vector3(3.1, 0, 0), Vector3(0.28, 0.28, 0.28), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 10)])), null, false, 0.0)
	var idx := [0, 2]
	z = 0.0
	while z > -total - 40.0:
		for k in 2:
			var sd2: float = -1.0 if k == 0 else 1.0
			var face: float = -sd2 * PI * 0.5
			var zz: float = z + (0.0 if k == 0 else 9.0)
			s._put("ca_estandarte%d" % (idx[k] % 4), Scenery.xf(Vector3(sd2 * (WALL_X - 0.6), LOW + 8.0, zz), face))
			s._put("ca_barra", Scenery.xf(Vector3(sd2 * (WALL_X - 0.7), LOW + 18.1, zz), face))
			idx[k] += 1
		z -= 18.0
	# torre del homenaje al fondo
	var keep := BoxMesh.new()
	keep.size = Vector3(110.0, 60.0, 8.0)
	s._mesh(keep, wall, Vector3(0, LOW + 30.0, -total - 56.0))
	var tap := MeshInstance3D.new()
	tap.mesh = quad(44.0, 27.5, Rect2(0, 0, 1, 1))
	tap.material_override = sheet_mat("castillo_tapiz", 0.15)
	s.root.add_child(tap)
	tap.position = Vector3(0, LOW + 22.0, -total - 51.9)
	s._type("ca_merlon_homenaje", Scenery.cached("ca_merlon_ext", func() -> Mesh: return MeshKit.box(Vector3(3.2, 2.2, 1.8))), wall, false, 0.0)
	for q in 15:
		s._put("ca_merlon_homenaje", Scenery.xf(Vector3(-52.0 + q * 7.4, LOW + 61.1, -total - 53.0)))
	for sd in [-1.0, 1.0]:
		s._put("ca_torre%d" % (0 if sd < 0 else 1), Scenery.xf(Vector3(sd * 48.0, LOW, -total - 50.0), 0.0, Vector3(2.0, 2.6, 2.0)))
	# puerta grande con rastrillo bajo el tapiz
	var gate := MeshInstance3D.new()
	gate.mesh = Scenery.toy(_portcullis_parts())
	s.root.add_child(gate)
	gate.position = Vector3(0, LOW, -total - 51.8)


static func _portcullis_parts() -> Array:
	var p: Array = [T(bx(14.0, 11.0, 0.3), Vector3(0, 5.5, 0), Color("#1A1418"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(7.0, 0.3, 24), Vector3(0, 11.0, 0), Color("#1A1418"), Vector3(1, 1, 0.5), Vector3(90, 0, 0), MeshKit.MATTE)]
	for q in 9:
		p.append(T(bx(0.35, 16.0, 0.35), Vector3(-6.0 + q * 1.5, 8.0, 0.3), IRON))
	for q in 6:
		p.append(T(bx(14.0, 0.3, 0.35), Vector3(0, 1.5 + q * 2.5, 0.35), IRON))
	return p


# ============================================================ BARCO PIRATA

## La pista es la cubierta de un galeón negro de franjas amarillas y rojas que navega entre
## islas: bordas con cañones asomando, faroles, cabos, rejillas de escotilla y salvavidas.
## Alrededor, mar abierto con otros barcos piratas de velas con la calavera de osito, islotes con
## palmeras y cofres, rocas, barriles flotando y tentáculos que asoman. Al fondo, la isla calavera.
static func barco(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	var sea := PlaneMesh.new()
	sea.size = Vector2(420.0, total + 520.0)
	s._mesh(sea, _water_mat(Color("#2EB8C8"), Color("#0A4E9A"), 1.4, 1.0), Vector3(0, LOW + 0.5, zc - 100.0))
	# casco: cubierta de tablas, costados negros a franjas y regala de madera clara
	var w: float = HALF * 2 + 0.6
	var top := BoxMesh.new()
	top.size = Vector3(w, 0.3, total)
	s._mesh(top, Scenery.tex("barco_cubierta", 1.0 / w, 0.75, Color.WHITE, 1.0, Vector3(0.5, 0.0, 0.0)), Vector3(0, -0.15, zc))
	var hull := Scenery.prism(w + 0.6, 3.0, 5.0, total)
	s._mesh(hull, Scenery.tex("barco_casco", 1.0 / 7.0, 0.6), Vector3(0, -4.4, zc))
	var body := BoxMesh.new()
	body.size = Vector3(w + 0.6, 4.2, total)
	s._mesh(body, Scenery.tex("barco_casco", 1.0 / 7.0, 0.6), Vector3(0, -2.3, zc))
	for sd in [-1.0, 1.0]:
		var rail := BoxMesh.new()
		rail.size = Vector3(0.45, 0.2, total)
		s._mesh(rail, Scenery.flat_mat(Color("#C89A5E"), 0.5), Vector3(sd * (HALF + 0.5), 1.0, zc))
		var plank := BoxMesh.new()
		plank.size = Vector3(0.18, 0.95, total)
		s._mesh(plank, Scenery.tex("barco_casco", 1.0 / 7.0, 0.6), Vector3(sd * (HALF + 0.56), 0.45, zc))
	s._type("ba_poste", Scenery.cached("ba_poste", func() -> Mesh: return Scenery.toy([
		T(bx(0.28, 1.05, 0.28), Vector3(0, 0.52, 0), Color("#C89A5E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 1.12, 0), Vector3(0.18, 0.12, 0.18), Color("#A87A3E"), Vector3.ZERO, MeshKit.MATTE, 6)])), null, false, NEAR)
	s._type("ba_canon", Scenery.cached("ba_canon", func() -> Mesh: return _cannon_mesh()), null, true, MID)
	s._type("ba_farol", Scenery.cached("ba_farol", func() -> Mesh: return _lantern_mesh()), null, false, NEAR)
	s._type("ba_rejilla", Scenery.cached("ba_rejilla", func() -> Mesh: return _grate_mesh()), null, false, NEAR)
	s._type("ba_salvavidas", Scenery.cached("ba_salvavidas", func() -> Mesh: return EscenasNuevas._lifebuoy_mesh()), null, false, NEAR)
	s._type("ba_cabo", Scenery.cached("ba_cabo", func() -> Mesh: return _rope_coil_mesh()), null, false, NEAR)
	s._type("ba_obenque", Scenery.cached("ba_obenque", func() -> Mesh: return _shroud_mesh()), null, false, MID)
	var k := [0]
	EscenasNuevas._along(s, 2.2, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("ba_poste", Scenery.xf(Vector3(sd * (HALF + 0.5), 0.0, z)))
		if k[0] % 4 == 1:
			for sd in [-1.0, 1.0]:
				s._put("ba_canon", Scenery.xf(Vector3(sd * (HALF + 1.05), 0.0, z - 1.1), -sd * PI * 0.5))
		if k[0] % 9 == 5:
			var sd2: float = -1.0 if (k[0] / 9) % 2 == 0 else 1.0
			s._put("ba_farol", Scenery.xf(Vector3(sd2 * (HALF + 0.5), 1.1, z - 1.1)))
		if k[0] % 15 == 8:
			s._put("ba_rejilla", Scenery.xf(Vector3(0, 0.01, z)))
		if k[0] % 23 == 12:
			var sd3: float = -1.0 if (k[0] / 23) % 2 == 0 else 1.0
			s._put("ba_salvavidas", Scenery.xf(Vector3(sd3 * (HALF + 0.72), 0.55, z - 1.1), PI * 0.5 * sd3, Vector3.ONE * 0.9))
		if k[0] % 23 == 3:
			var sd4: float = 1.0 if (k[0] / 23) % 2 == 0 else -1.0
			s._put("ba_cabo", Scenery.xf(Vector3(sd4 * (HALF - 0.1), 0.0, z), s.r.randf_range(0, TAU), Vector3.ONE * 0.8))
		if k[0] % 18 == 0:
			for sd in [-1.0, 1.0]:
				s._put("ba_obenque", Scenery.xf(Vector3(sd * (HALF + 0.9), -0.4, z), 0.0 if sd > 0 else PI))
		k[0] += 1, 26.0)
	_sea_props(s)


## Cañón de bronce sobre cureña de madera con ruedas, apuntando hacia +Z
static func _cannon_mesh() -> ArrayMesh:
	var bronze := Color("#2E2A2E")
	var p: Array = [T(bx(0.9, 0.35, 1.2), Vector3(0, 0.32, 0), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.7, 0.3, 0.9), Vector3(0, 0.6, -0.1), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for sx in [-0.5, 0.5]:
		for sz in [-0.4, 0.45]:
			p.append(T(cyl(0.22, 0.12, 14), Vector3(sx, 0.22, sz), WOOD_D, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(cyl(0.25, 1.8, 12, 0.19), Vector3(0, 0.82, 0.6), bronze, Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(0.24, 0.12, 16), Vector3(0, 0.82, 1.5), bronze, Vector3.ONE, Vector3(90, 0, 0)))
	p.append(T(cyl(0.15, 0.13, 14), Vector3(0, 0.82, 1.52), Color("#0A0A0C"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE))
	p.append(E(Vector3(0, 0.82, -0.35), Vector3(0.26, 0.26, 0.2), bronze, Vector3.ZERO, MeshKit.PLASTIC, 12))
	p.append(E(Vector3(0, 0.82, -0.6), Vector3(0.08, 0.08, 0.08), bronze, Vector3.ZERO, MeshKit.PLASTIC, 8))
	for q in 2:
		p.append(T(cyl(0.27, 0.06, 16), Vector3(0, 0.82, 0.1 + q * 0.6), GOLD, Vector3.ONE, Vector3(90, 0, 0)))
	return Scenery.toy(p)


## Farol de barco con la llama dentro
static func _lantern_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.22, 0.08, 8), Vector3(0, 0.04, 0), IRON),
		T(cyl(0.2, 0.5, 8), Vector3(0, 0.33, 0), Color(1.6, 1.1, 0.45), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		T(cyl(0.25, 0.25, 8, 0.05), Vector3(0, 0.7, 0), IRON),
		T(torus(0.1, 0.025, 8, 5), Vector3(0, 0.9, 0), IRON, Vector3.ONE, Vector3(90, 0, 0))]
	for q in 4:
		var a: float = q * PI * 0.5 + PI * 0.25
		p.append(T(bx(0.04, 0.52, 0.04), Vector3(cos(a) * 0.2, 0.33, sin(a) * 0.2), IRON))
	return Scenery.toy(p)


## Rejilla de escotilla sobre la cubierta
static func _grate_mesh() -> ArrayMesh:
	var p: Array = [T(bx(3.0, 0.06, 2.6), Vector3(0, 0.0, 0), Color("#1A1210"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.3, 0.14, 0.2), Vector3(0, 0.05, 1.35), Color("#A87A4A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(3.3, 0.14, 0.2), Vector3(0, 0.05, -1.35), Color("#A87A4A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.2, 0.14, 2.9), Vector3(1.55, 0.05, 0), Color("#A87A4A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(bx(0.2, 0.14, 2.9), Vector3(-1.55, 0.05, 0), Color("#A87A4A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 7:
		p.append(T(bx(0.09, 0.08, 2.6), Vector3(-1.2 + q * 0.4, 0.04, 0), Color("#C89A5E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for q in 6:
		p.append(T(bx(3.0, 0.07, 0.09), Vector3(0, 0.035, -1.0 + q * 0.4), Color("#B08A52"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Cabo adujado en espiral sobre la cubierta
static func _rope_coil_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 4:
		p.append(T(torus(0.65 - q * 0.12, 0.09, 18, 6), Vector3(0, 0.09 + (0.1 if q == 3 else 0.0), 0), Color("#D8C08A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(cyl(0.08, 1.2, 6), Vector3(0.9, 0.08, 0.3), Color("#D8C08A"), Vector3.ONE, Vector3(90, 30, 0), MeshKit.MATTE))
	return Scenery.toy(p)


## Obenques: escalas de cuerda que bajan del aparejo a la borda (hacia +X: hacia fuera)
static func _shroud_mesh() -> ArrayMesh:
	var rope := Color("#5A4632")
	var p: Array = [T(bx(0.3, 0.3, 4.0), Vector3(0.2, 0.9, 0), WOOD, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	for q in 4:
		var z: float = -1.5 + q * 1.0
		p.append(T(cyl(0.04, 9.0, 5), Vector3(1.6, 5.0, z), rope, Vector3.ONE, Vector3(0, 0, 18)))
	for q in 12:
		var y: float = 1.4 + q * 0.65
		var x: float = 0.35 + (y - 0.9) * tan(deg_to_rad(18.0))
		p.append(T(cyl(0.025, 3.0, 4), Vector3(x, y, 0), rope, Vector3.ONE, Vector3(90, 0, 0)))
	return Scenery.toy(p)


## Barco pirata de juguete (de lado): casco con castillo de popa, dos mástiles con velas de la
## calavera (las velas van aparte, con su textura), bandera y portas de cañón
static func _ship_mesh(hull_c: Color, band: Color) -> ArrayMesh:
	var p: Array = []
	for q in 7:
		var z: float = -9.0 + q * 3.0
		var w: float = 3.0 - absf(q - 3) * 0.32
		p.append(T(bx(w * 2.0, 3.4, 3.1), Vector3(0, 1.7, z), hull_c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		p.append(T(bx(w * 2.04, 0.45, 3.1), Vector3(0, 2.6, z), band, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
		for sx in [-1.0, 1.0]:
			if q > 0 and q < 6:
				p.append(T(bx(0.1, 0.5, 0.6), Vector3(sx * w, 1.7, z), INK, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
				p.append(T(cyl(0.14, 0.7, 8), Vector3(sx * (w + 0.25), 1.7, z), Color("#2E2A2E"), Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(cyl(2.2, 2.4, 3, 0.0), Vector3(0, 1.7, 11.0), hull_c, Vector3(1.05, 1, 1.6), Vector3(90, 0, 0)))
	p.append(T(cyl(0.12, 7.0, 6), Vector3(0, 3.6, 13.2), WOOD_D, Vector3.ONE, Vector3(70, 0, 0)))
	p.append(T(bx(5.4, 3.2, 6.0), Vector3(0, 4.9, -7.2), hull_c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(T(bx(5.6, 0.35, 6.2), Vector3(0, 6.6, -7.2), band, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for q in 3:
		p.append(T(bx(0.9, 1.0, 0.1), Vector3(-1.6 + q * 1.6, 4.9, -10.25), Color(1.5, 1.1, 0.5), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	p.append(T(bx(5.0, 0.2, 21.0), Vector3(0, 3.45, 0), Color("#C89A5E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	for mz in [4.5, -2.5]:
		p.append(T(cyl(0.3, 19.0, 10, 0.2), Vector3(0, 12.4, mz), WOOD))
		for y in [8.0, 15.5]:
			p.append(T(cyl(0.13, 8.4, 6), Vector3(0, y, mz), WOOD_D, Vector3.ONE, Vector3(0, 0, 90)))
		p.append(T(cyl(0.9, 0.5, 10, 1.0), Vector3(0, 17.0, mz), WOOD_D))
	p.append(T(bx(0.06, 1.2, 2.0), Vector3(0, 22.5, 4.5 - 1.0), INK, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(0, 22.6, 3.1), Vector3(0.1, 0.3, 0.3), WHITE, Vector3.ZERO, MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Isla: montículo de arena con palmeras, un cofre del tesoro abierto y una calavera en la arena
static func _island_mesh() -> ArrayMesh:
	var sand := Color("#F2D8A0")
	var p: Array = [E(Vector3(0, -0.5, 0), Vector3(9.0, 2.2, 7.0), sand, Vector3.ZERO, MeshKit.MATTE, 24),
		E(Vector3(2.0, 0.2, -1.0), Vector3(4.0, 2.0, 3.6), sand.darkened(0.05), Vector3.ZERO, MeshKit.MATTE, 18),
		E(Vector3(-5.0, 0.0, 2.6), Vector3(1.6, 1.2, 1.4), Color("#8E8A82"), Vector3(20, 0, 10), MeshKit.MATTE, 10),
		E(Vector3(-6.2, -0.2, 1.0), Vector3(1.0, 0.8, 1.0), Color("#7E7A72"), Vector3.ZERO, MeshKit.MATTE, 10)]
	_chest_parts(p, Vector3(-2.0, 1.2, 1.5), 0.25)
	return Scenery.toy(p)


## Cofre del tesoro abierto con monedas y joyas
static func _chest_parts(p: Array, at: Vector3, yaw: float) -> void:
	var b := Basis.from_euler(Vector3(0, yaw, 0))
	var r := Vector3(0, rad_to_deg(yaw), 0)
	p.append(T(bx(2.4, 1.3, 1.5), at + b * Vector3(0, 0.65, 0), Color("#8A4A22"), Vector3.ONE, r, MeshKit.MATTE))
	for sx in [-1.0, 0.0, 1.0]:
		p.append(T(bx(0.16, 1.34, 1.54), at + b * Vector3(sx * 1.0, 0.65, 0), GOLD, Vector3.ONE, r))
	p.append(T(bx(2.4, 0.2, 1.5), at + b * Vector3(0, 1.75, -0.95), Color("#8A4A22"), Vector3.ONE, r + Vector3(-70, 0, 0), MeshKit.MATTE))
	p.append(E(at + b * Vector3(0, 1.3, 0), Vector3(1.1, 0.35, 0.65), GOLD, Vector3.ZERO, MeshKit.GLOW, 14))
	for q in 7:
		var a: float = q * 2.4
		p.append(T(cyl(0.16, 0.05, 12), at + b * Vector3(cos(a) * (1.5 + q * 0.12), 0.03, sin(a) * 1.3 + 1.0), GOLD, Vector3.ONE, Vector3(randf_range_k(q) * 30.0, 0, 0)))
	p.append(E(at + b * Vector3(0.4, 1.5, 0.2), Vector3(0.15, 0.15, 0.15), Color(0.3, 1.6, 0.6), Vector3.ZERO, MeshKit.GLOW, 8))
	p.append(E(at + b * Vector3(-0.5, 1.5, -0.1), Vector3(0.16, 0.16, 0.16), Color(1.8, 0.2, 0.4), Vector3.ZERO, MeshKit.GLOW, 8))


static func randf_range_k(k: int) -> float:
	return MeshKit.rng_f(k * 7 + 3) * 2.0 - 1.0


## Tentáculo de pulpo gigante que asoma del agua (curva de bolas cada vez más finas, ventosas)
static func _tentacle_mesh(c: Color) -> ArrayMesh:
	var p: Array = []
	var n: int = 16
	for q in n:
		var u: float = float(q) / float(n - 1)
		var a: float = u * 2.6
		var pos := Vector3(sin(a) * 3.2 * u, u * 9.0 - sin(a * 1.2) * 1.5 * u * u, 0)
		var r: float = lerpf(1.1, 0.18, u)
		p.append(E(pos, Vector3(r, r, r), c, Vector3.ZERO, MeshKit.MATTE, 9))
		if q % 2 == 0 and q < n - 2:
			p.append(E(pos + Vector3(-r * 0.6, 0, r * 0.75), Vector3(r * 0.3, r * 0.3, r * 0.12), Color("#FFC6CF"), Vector3(0, -40, 0), MeshKit.MATTE, 8))
	return Scenery.toy(p)


## Roca del mar con espuma alrededor
static func _sea_rock_mesh() -> ArrayMesh:
	return Scenery.toy([E(Vector3(0, 0.6, 0), Vector3(2.6, 2.4, 2.2), Color("#6E6A66"), Vector3(10, 0, 8), MeshKit.MATTE, 10),
		E(Vector3(1.6, 0.2, 1.0), Vector3(1.4, 1.3, 1.2), Color("#5E5A56"), Vector3.ZERO, MeshKit.MATTE, 8),
		E(Vector3(0, 0.05, 0), Vector3(3.6, 0.15, 3.2), Color("#F4FAFF"), Vector3.ZERO, MeshKit.MATTE, 16)])


## Barril que flota (tumbado) y caja de madera
static func _float_barrel_mesh() -> ArrayMesh:
	var p: Array = [T(cyl(0.8, 2.0, 16, 0.8), Vector3(0, 0.3, 0), WOOD, Vector3(1.1, 1, 1.1), Vector3(0, 0, 90), MeshKit.MATTE)]
	for x in [-0.7, 0.7]:
		p.append(T(cyl(0.93, 0.1, 16), Vector3(x, 0.3, 0), IRON, Vector3.ONE, Vector3(0, 0, 90)))
	p.append(T(bx(1.6, 1.4, 1.6), Vector3(2.4, 0.3, 0.8), Color("#B08A5A"), Vector3.ONE, Vector3(8, 25, 6), MeshKit.MATTE))
	p.append(T(bx(1.64, 0.16, 1.64), Vector3(2.4, 0.95, 0.8), Color("#7A5A32"), Vector3.ONE, Vector3(8, 25, 6), MeshKit.MATTE))
	return Scenery.toy(p)


static func _sea_props(s: Scenery) -> void:
	var total: float = s.total
	s._type("ba_barco0", Scenery.cached("ba_barco0", func() -> Mesh: return _ship_mesh(Color("#3A2A22"), Color("#C8202E"))), null, true, 0.0)
	s._type("ba_barco1", Scenery.cached("ba_barco1", func() -> Mesh: return _ship_mesh(Color("#5A2E1A"), Color("#E8B43A"))), null, true, 0.0)
	s._type("ba_vela", Scenery.cached("ba_vela", func() -> Mesh: return quad(7.6, 6.6, Rect2(0, 0, 1, 1))), sheet_mat("barco_vela", 0.1, false, true), false, 0.0)
	s._type("ba_isla", Scenery.cached("ba_isla", func() -> Mesh: return _island_mesh()), null, true, 0.0)
	s._type("ba_palmera0", Scenery.cached("pl_palmera0", func() -> Mesh: return EscenasNuevas._palm_mesh(1.2)), null, true)
	s._type("ba_palmera1", Scenery.cached("pl_palmera1", func() -> Mesh: return EscenasNuevas._palm_mesh(-1.6)), null, true)
	s._type("ba_tentaculo0", Scenery.cached("ba_tentaculo0", func() -> Mesh: return _tentacle_mesh(Color("#7A3A8E"))), null, true)
	s._type("ba_tentaculo1", Scenery.cached("ba_tentaculo1", func() -> Mesh: return _tentacle_mesh(Color("#5A2A7A"))), null, true)
	s._type("ba_roca", Scenery.cached("ba_roca", func() -> Mesh: return _sea_rock_mesh()), null, true)
	s._type("ba_flota", Scenery.cached("ba_flota", func() -> Mesh: return _float_barrel_mesh()), null, false, NEAR)
	var sea_y: float = LOW + 0.5
	# cerca: barriles y cajas flotando, rocas y algún tentáculo
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.0, 15.0)
		if pick < 0.45:
			s._put("ba_flota", Scenery.xf(Vector3(x, sea_y - 0.2, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		elif pick < 0.75:
			s._put("ba_roca", Scenery.xf(Vector3(x - sd * 1.0, sea_y - 0.4, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.8, 1.3)))
		else:
			s._put("ba_tentaculo%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x + sd * 2.0, sea_y - 1.0, zq), (0.0 if sd > 0 else PI) + s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(0.9, 1.2)))
	EscenasNuevas._sides(s, 8.0, 12.0, 18.0, f)
	# lejos: barcos piratas con sus velas e islas con palmeras y cofres
	var z: float = -6.0
	var q := 0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-6.0, 6.0) + (0.0 if sd < 0 else 28.0)
			if (q + (1 if sd > 0 else 0)) % 2 == 0:
				var x: float = sd * s.r.randf_range(26.0, 32.0)
				var yaw: float = s.r.randf_range(-0.25, 0.25) + (0.0 if s.r.randf() < 0.5 else PI)
				var sc: float = 1.05
				s._put("ba_barco%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, sea_y - 1.2, zq), yaw, Vector3.ONE * sc))
				for mz in [4.5, -2.5]:
					for row in 2:
						var pos := Vector3(0, 8.3 + row * 7.5, mz + 0.25)
						var off: Vector3 = Basis.from_euler(Vector3(0, yaw, 0)) * (pos * sc)
						var big: float = 1.0 if row == 0 else 0.85
						s._put("ba_vela", Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(big, big, 1.0) * sc), Vector3(x, sea_y - 1.2, zq) + off))
						s._put("ba_vela", Transform3D(Basis.from_euler(Vector3(0, yaw + PI, 0)) * Basis.from_scale(Vector3(big, big, 1.0) * sc), Vector3(x, sea_y - 1.2, zq) + off - Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, 0, 0.1)))
			else:
				var x2: float = sd * s.r.randf_range(24.0, 30.0)
				s._put("ba_isla", Scenery.xf(Vector3(x2, sea_y, zq), s.r.randf_range(0, TAU)))
				s._put("ba_palmera%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x2 + 2.5, sea_y + 0.8, zq - 1.0), s.r.randf_range(0, TAU), Vector3.ONE * 0.9))
				s._put("ba_palmera%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x2 - 1.5, sea_y + 0.6, zq + 2.0), s.r.randf_range(0, TAU), Vector3.ONE * 0.75))
		q += 1
		z -= s.r.randf_range(48.0, 62.0)
	# al fondo: la isla de la calavera (roca grande con cuevas por ojos) y dos barcos
	var skull := MeshInstance3D.new()
	skull.mesh = _skull_island_mesh()
	s.root.add_child(skull)
	skull.position = Vector3(0, sea_y, -total - 70.0)
	for sd in [-1.0, 1.0]:
		s._put("ba_barco%d" % (0 if sd < 0 else 1), Scenery.xf(Vector3(sd * 40.0, sea_y - 1.2, -total - 30.0), sd * 0.6, Vector3.ONE * 1.4))


## Isla calavera del fondo: una roca enorme con forma de cabeza de osito (orejas, cuencas
## de cueva con luz verde dentro y boca con dientes de roca)
static func _skull_island_mesh() -> ArrayMesh:
	var rock := Color("#8E867C")
	var p: Array = [E(Vector3(0, 14.0, 0), Vector3(28.0, 24.0, 16.0), rock, Vector3.ZERO, MeshKit.MATTE, 28),
		E(Vector3(0, 1.0, 0), Vector3(48.0, 5.0, 26.0), Color("#F2D8A0"), Vector3.ZERO, MeshKit.MATTE, 28)]
	for sx in [-1.0, 1.0]:
		p.append(E(Vector3(sx * 22.0, 34.0, -2.0), Vector3(8.0, 8.0, 6.0), rock, Vector3.ZERO, MeshKit.MATTE, 16))
		p.append(E(Vector3(sx * 10.0, 20.0, 13.5), Vector3(5.5, 6.0, 3.5), Color("#141A16"), Vector3.ZERO, MeshKit.MATTE, 16))
		p.append(E(Vector3(sx * 10.0, 20.0, 16.6), Vector3(1.6, 1.8, 0.6), Color(0.6, 2.0, 0.8), Vector3.ZERO, MeshKit.GLOW, 10))
	p.append(E(Vector3(0, 8.0, 13.0), Vector3(12.0, 4.0, 3.0), Color("#141A16"), Vector3.ZERO, MeshKit.MATTE, 16))
	for q in 6:
		p.append(T(cyl(1.2, 3.0, 6, 0.3), Vector3(-7.5 + q * 3.0, 10.5, 14.5), Color("#C8C0B0"), Vector3.ONE, Vector3(180, 0, 0)))
	for q in 5:
		p.append(E(Vector3(-18.0 + q * 9.0, 2.5, 16.0 + (q % 2) * 2.0), Vector3(3.0, 2.0, 2.0), Color("#6E6A66"), Vector3.ZERO, MeshKit.MATTE, 10))
	return Scenery.toy(p)


# ============================================================ VOLCÁN DE LOS DINOSAURIOS

## Camino de basalto con grietas al rojo entre dos ríos de lava que corren hacia el fondo; a los
## lados, rocas, fumarolas, helechos y cícadas prehistóricas, huesos y nidos de huevos de
## dinosaurio y volcanes de juguete humeando. Al fondo, el gran volcán en erupción. Ceniza y
## chispas que suben por el aire.
static func volcan(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("volcan_ceniza", 1.0 / 9.0, 0.95), 420.0)
	var w: float = HALF * 2 + 0.6
	var top := BoxMesh.new()
	top.size = Vector3(w, 0.3, total)
	s._mesh(top, _rock_mat(1.0 / w, true), Vector3(0, -0.15, zc))
	# la pista va sobre una loma de roca (más ancha abajo)
	var ridge := Scenery.prism(w, w + 6.0, -LOW, total)
	s._mesh(ridge, _rock_mat(1.0 / 6.0, false), Vector3(0, -0.3, zc))
	for sd in [-1.0, 1.0]:
		var lava := PlaneMesh.new()
		lava.size = Vector2(7.0, total + 300.0)
		s._mesh(lava, _lava_mat(), Vector3(sd * 10.6, LOW + 0.35, zc - 40.0))
		var bank := Scenery.prism(1.2, 3.2, 1.6, total + 300.0)
		s._mesh(bank, _rock_mat(1.0 / 5.0, false), Vector3(sd * 14.6, LOW + 1.4, zc - 40.0))
	s._type("vo_canto", Scenery.cached("vo_canto", func() -> Mesh: return _edge_rocks_mesh()), null, true, NEAR)
	s._type("vo_brasa", Scenery.cached("vo_brasa", func() -> Mesh: return Scenery.toy([
		E(Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.35), Color(2.0, 0.7, 0.15), Vector3.ZERO, MeshKit.GLOW, 8),
		E(Vector3(0.6, 0.04, 0.2), Vector3(0.25, 0.08, 0.2), Color(2.2, 1.2, 0.3), Vector3.ZERO, MeshKit.GLOW, 8)])), null, false, NEAR)
	var k := [0]
	EscenasNuevas._along(s, 2.4, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("vo_canto", Scenery.xf(Vector3(sd * (HALF + 0.5), -0.1, z), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.8, 1.2)))
		if k[0] % 5 == 2:
			var sd2: float = -1.0 if s.r.randf() < 0.5 else 1.0
			s._put("vo_brasa", Scenery.xf(Vector3(sd2 * (HALF - 0.4), 0.02, z), s.r.randf_range(0, TAU)))
		k[0] += 1, 26.0)
	_volcano_props(s)
	_weather(s, "ceniza")


## Roca de la pista con las grietas que brillan (textura emisiva aparte)
static func _rock_mat(per_m: float, glow: bool) -> StandardMaterial3D:
	var key: String = "roca_%s_%s" % [per_m, glow]
	if _mats.has(key):
		return _mats[key]
	var m := Scenery.tex("volcan_roca", per_m, 0.8, Color.WHITE if glow else Color(0.8, 0.75, 0.75), 1.0, Vector3(0.5, 0.0, 0.0) if glow else Vector3.ZERO).duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission_texture = load("res://assets/tex/volcan_roca_glow.png")
	m.emission = Color.BLACK   # se suma a la textura: solo brillan las grietas
	m.emission_energy_multiplier = 1.6 if glow else 0.8
	_mats[key] = m
	return m


## Lava que corre hacia la cámara con costras que flotan y bordes más brillantes
static func _lava_mat() -> ShaderMaterial:
	if _mats.has("lava"):
		return _mats["lava"]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = vec2(wp.x * 0.09, wp.z * 0.06 - TIME * 0.05);
	vec4 a = texture(tex, uv);
	vec4 b = texture(tex, uv * 1.7 + vec2(0.31, -TIME * 0.03));
	float crust = clamp(a.a * 0.7 + b.a * 0.5 - 0.15, 0.0, 1.0);
	vec3 hot = mix(a.rgb, b.rgb, 0.4);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0 + wp.z * 0.2);
	ALBEDO = mix(hot * 0.6, vec3(0.12, 0.08, 0.08), crust);
	EMISSION = hot * (1.0 - crust) * 2.2 * pulse;
	ROUGHNESS = mix(0.35, 0.95, crust);
}
"""
	m.shader = sh
	m.set_shader_parameter("tex", load("res://assets/tex/volcan_lava.png"))
	_mats["lava"] = m
	return m


## Piedras sueltas del borde del camino, oscuras y con un filo al rojo
static func _edge_rocks_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0.25, 0), Vector3(0.55, 0.45, 0.6), Color("#3A3236"), Vector3(10, 30, 0), MeshKit.MATTE, 7),
		E(Vector3(0.4, 0.15, 0.5), Vector3(0.35, 0.3, 0.35), Color("#4A3E40"), Vector3(0, 70, 15), MeshKit.MATTE, 6),
		E(Vector3(-0.1, 0.05, 0.1), Vector3(0.5, 0.06, 0.5), Color(1.6, 0.5, 0.1), Vector3.ZERO, MeshKit.GLOW, 8)]
	return Scenery.toy(p)


## Roca grande de lava enfriada (facetada), con alguna grieta encendida
static func _boulder_mesh(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p: Array = []
	for q in rng.randi_range(3, 5):
		var at := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.4, 1.6), rng.randf_range(-1.2, 1.2))
		p.append(E(at, Vector3(rng.randf_range(1.0, 2.0), rng.randf_range(0.9, 1.8), rng.randf_range(1.0, 1.8)), Color("#3E3438").lerp(Color("#5A4A44"), rng.randf()), Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 360), rng.randf_range(-20, 20)), MeshKit.MATTE, 6))
	p.append(T(bx(0.12, 1.8, 0.1), Vector3(0.3, 1.0, 1.2), Color(1.8, 0.6, 0.12), Vector3.ONE, Vector3(0, 20, 25), MeshKit.GLOW))
	return Scenery.toy(p)


## Cícada (palmera prehistórica): tronco escamoso y corona de hojas tiesas
static func _cycad_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 6:
		p.append(T(cyl(0.7 - q * 0.04, 0.6, 10, 0.62 - q * 0.04), Vector3(0, 0.3 + q * 0.58, 0), Color("#6E5432") if q % 2 == 0 else Color("#5A4428"), Vector3.ONE, Vector3(0, q * 18, 0), MeshKit.MATTE))
	var top := Vector3(0, 3.6, 0)
	var tris: Array = []
	for i in 11:
		var a: float = TAU * float(i) / 11.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var c: Color = Color("#2E7A2E") if i % 2 == 0 else Color("#3E9A36")
		var lift: float = 0.6 + 0.3 * sin(a * 3.0)
		var tip: Vector3 = top + dir * 4.0 + Vector3(0, 2.0 * lift - 0.6, 0)
		var mid: Vector3 = top + dir * 2.0 + Vector3(0, 1.6 * lift, 0)
		for q in 6:
			var u: float = float(q) / 6.0
			var a3: Vector3 = top.lerp(mid, u * 2.0) if u < 0.5 else mid.lerp(tip, (u - 0.5) * 2.0)
			var u2: float = float(q + 1) / 6.0
			var b3: Vector3 = top.lerp(mid, u2 * 2.0) if u2 < 0.5 else mid.lerp(tip, (u2 - 0.5) * 2.0)
			for sd in [-1.0, 1.0]:
				var leaf: Vector3 = (a3 + b3) * 0.5 + side * 0.55 * (1.0 - u) * sd + Vector3(0, -0.25, 0)
				tris.append([a3, b3, leaf, c])
				tris.append([a3, leaf, b3, c.darkened(0.25)])
	var am := Scenery.toy(p)
	var lm := Scenery.tri_mesh(tris)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lm.surface_get_arrays(0))
	am.surface_set_material(am.get_surface_count() - 1, MeshKit.toy_mat())
	return am


## Helecho gigante: abanico de frondas en arco
static func _fern_mesh() -> ArrayMesh:
	var tris: Array = []
	for i in 9:
		var a: float = TAU * float(i) / 9.0 + 0.3
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var c: Color = Color("#4E9A2E") if i % 2 == 0 else Color("#3E8A2A")
		var pts: Array = []
		for q in 9:
			var u: float = float(q) / 8.0
			pts.append(dir * 3.4 * u + Vector3(0, 2.6 * sin(u * 2.4), 0))
		for q in 8:
			var u3: float = float(q) / 8.0
			var w: float = 0.7 * sin(PI * (u3 * 0.9 + 0.08))
			for sd in [-1.0, 1.0]:
				var a3: Vector3 = pts[q]
				var b3: Vector3 = pts[q + 1]
				var tip: Vector3 = (a3 + b3) * 0.5 + side * w * sd + Vector3(0, -0.3 * w, 0) + dir * 0.25
				tris.append([a3, b3, tip, c])
				tris.append([a3, tip, b3, c.darkened(0.25)])
	return Scenery.tri_mesh(tris)


## Esqueleto de dinosaurio medio enterrado: columna, costillas en arco y un cráneo con dientes
static func _bones_mesh() -> ArrayMesh:
	var bone := Color("#EDE2C4")
	var p: Array = []
	for q in 14:
		var z: float = -6.0 + q * 0.85
		var y: float = 1.6 + sin(float(q) / 13.0 * PI) * 0.9 - (0.0 if q < 10 else (q - 10) * 0.25)
		p.append(E(Vector3(0, y, z), Vector3(0.32, 0.28, 0.4), bone, Vector3.ZERO, MeshKit.MATTE, 8))
		if q > 2 and q < 10:
			p.append(T(torus(1.5 - absf(q - 6) * 0.12, 0.12, 14, 5), Vector3(0, y - 1.2, z), bone, Vector3(0.75, 1.0, 1.0), Vector3(90, 0, 0)))
	p.append(E(Vector3(0, 1.6, 6.6), Vector3(0.9, 0.8, 1.5), bone, Vector3(-10, 0, 0), MeshKit.MATTE, 12))
	p.append(E(Vector3(0.45, 1.8, 6.5), Vector3(0.25, 0.25, 0.2), INK, Vector3.ZERO, MeshKit.MATTE, 8))
	p.append(E(Vector3(-0.45, 1.8, 6.5), Vector3(0.25, 0.25, 0.2), INK, Vector3.ZERO, MeshKit.MATTE, 8))
	for q in 6:
		p.append(MeshKit.cone(Vector3(-0.4 + q * 0.16, 1.0, 7.4 - absf(q - 2.5) * 0.12), 0.07, 0.35, Color("#FFF8E8"), Vector3(180, 0, 0), MeshKit.T_HARD))
	p.append(E(Vector3(0, 0.0, 0), Vector3(3.0, 0.4, 7.4), Color("#4E4446"), Vector3.ZERO, MeshKit.MATTE, 14))
	return Scenery.toy(p)


## Nido de ramas con huevos moteados (uno roto, con una cría asomando un ojo)
static func _nest_mesh() -> ArrayMesh:
	var p: Array = [T(torus(1.4, 0.45, 18, 8), Vector3(0, 0.35, 0), Color("#7A5A32"), Vector3(1, 0.7, 1), Vector3.ZERO, MeshKit.MATTE),
		E(Vector3(0, 0.15, 0), Vector3(1.3, 0.2, 1.3), Color("#5A4026"), Vector3.ZERO, MeshKit.MATTE, 14)]
	for q in 8:
		var a: float = q * 0.8
		p.append(T(cyl(0.05, 1.6, 4), Vector3(cos(a) * 1.4, 0.5, sin(a) * 1.4), Color("#8A6A42"), Vector3.ONE, Vector3(90, rad_to_deg(a) + 60, 20)))
	var egg_c := [Color("#D8F0C8"), Color("#F4E6C8"), Color("#C8E4F4")]
	for q in 3:
		var a2: float = q * TAU / 3.0
		p.append(E(Vector3(cos(a2) * 0.55, 0.75, sin(a2) * 0.55), Vector3(0.42, 0.6, 0.42), egg_c[q], Vector3(cos(a2) * 15, 0, sin(a2) * 15), MeshKit.PLASTIC, 14))
		for d in 4:
			var b: float = d * 1.6 + q
			p.append(E(Vector3(cos(a2) * 0.55 + cos(b) * 0.36, 0.75 + sin(b * 1.3) * 0.3, sin(a2) * 0.55 + sin(b) * 0.36), Vector3(0.07, 0.07, 0.03), Color("#6E8E4A"), Vector3(0, rad_to_deg(-b) + 90, 0), MeshKit.MATTE, 6))
	# huevo roto con un ojo amarillo que brilla dentro
	p.append(E(Vector3(0, 0.6, 0), Vector3(0.45, 0.4, 0.45), Color("#E8D8B8"), Vector3.ZERO, MeshKit.PLASTIC, 14))
	p.append(E(Vector3(0, 0.85, 0.1), Vector3(0.36, 0.08, 0.36), Color("#2A1A12"), Vector3.ZERO, MeshKit.MATTE, 12))
	p.append(E(Vector3(0.1, 0.9, 0.2), Vector3(0.09, 0.09, 0.05), Color(2.0, 1.6, 0.2), Vector3.ZERO, MeshKit.GLOW, 8))
	return Scenery.toy(p)


## Fumarola: charco de roca con lava burbujeando
static func _vent_mesh() -> ArrayMesh:
	return Scenery.toy([T(cyl(1.6, 0.8, 12, 1.1), Vector3(0, 0.4, 0), Color("#3A3236"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(1.0, 0.1, 14), Vector3(0, 0.78, 0), Color(2.0, 0.6, 0.1), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW),
		E(Vector3(0.3, 0.86, 0.2), Vector3(0.25, 0.18, 0.25), Color(2.4, 1.4, 0.3), Vector3.ZERO, MeshKit.GLOW, 8),
		E(Vector3(-0.35, 0.84, -0.1), Vector3(0.18, 0.12, 0.18), Color(2.4, 1.4, 0.3), Vector3.ZERO, MeshKit.GLOW, 8)])


## Volcán de juguete: cono de roca a franjas, cráter que brilla y coladas de lava por la ladera
static func _volcano_mesh(h: float, r: float) -> ArrayMesh:
	# el cono va aparte (_volcano_cone, con la roca de grietas encendidas); aquí el cráter y la lava
	var p: Array = [T(cyl(r * 0.3, h * 0.08, 24, r * 0.38), Vector3(0, h * 0.97, 0), Color("#3A2E2E"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE),
		T(cyl(r * 0.24, 0.2, 20), Vector3(0, h * 1.01, 0), Color(2.2, 0.8, 0.15), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW)]
	# coladas de lava que bajan serpenteando por la ladera, más finas y oscuras abajo
	for q in 5:
		var a: float = q * TAU / 5.0 + 0.4
		var prev := Vector3.ZERO
		for seg in 8:
			var u: float = float(seg) / 7.0
			var aa: float = a + sin(u * 5.0 + q) * 0.12
			var rr: float = lerpf(r * 0.27, r * (0.75 + 0.25 * float(q % 2)), u)
			var y: float = h * (1.0 - u * (0.75 + 0.25 * float(q % 2)))
			var rr_s: float = lerpf(r * 0.28, r, 1.0 - y / h) + 0.12
			var pt := Vector3(cos(aa) * rr_s, y, sin(aa) * rr_s)
			if seg > 0:
				var hot: float = 1.0 - u
				p.append(MeshKit.limb(prev, pt, lerpf(0.75, 0.3, u), Color(2.2, 0.45 + 0.6 * hot * hot, 0.08 + 0.2 * hot * hot), MeshKit.GLOW, Vector3(1, 1, 0.45)))
			prev = pt
	return Scenery.toy(p)


## Dinosaurio de juguete de plástico (de los de siempre) mirando el camino, como decoración
static func _toy_dino_mesh(c: Color, long_neck: bool) -> ArrayMesh:
	var dark := c.darkened(0.3)
	var p: Array = [E(Vector3(0, 2.2, 0), Vector3(1.2, 1.1, 2.0), c, Vector3.ZERO, MeshKit.PLASTIC, 16)]
	for sx in [-0.7, 0.7]:
		for sz in [-1.1, 1.1]:
			p.append(T(cyl(0.38, 2.0, 12, 0.3), Vector3(sx, 1.0, sz), c))
	if long_neck:
		for q in 6:
			p.append(E(Vector3(0, 3.0 + q * 0.7, 1.8 + q * 0.35), Vector3(0.45 - q * 0.03, 0.5, 0.45 - q * 0.03), c, Vector3.ZERO, MeshKit.PLASTIC, 10))
		p.append(E(Vector3(0, 7.2, 4.0), Vector3(0.45, 0.4, 0.8), c, Vector3.ZERO, MeshKit.PLASTIC, 12))
		p.append(E(Vector3(0.3, 7.35, 4.3), Vector3(0.08, 0.08, 0.08), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(-0.3, 7.35, 4.3), Vector3(0.08, 0.08, 0.08), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
	else:
		# triceratops: gola, tres cuernos y pico
		p.append(E(Vector3(0, 2.6, 2.4), Vector3(0.8, 0.8, 1.0), c, Vector3.ZERO, MeshKit.PLASTIC, 14))
		p.append(T(cyl(1.5, 0.2, 18), Vector3(0, 3.3, 1.9), dark, Vector3.ONE, Vector3(70, 0, 0)))
		for sx in [-0.45, 0.45]:
			p.append(MeshKit.cone(Vector3(sx, 3.1, 2.9), 0.15, 1.3, Color("#F4ECD2"), Vector3(70, 0, 0), MeshKit.T_HARD))
		p.append(MeshKit.cone(Vector3(0, 2.6, 3.3), 0.13, 0.6, Color("#F4ECD2"), Vector3(80, 0, 0), MeshKit.T_HARD))
		p.append(E(Vector3(0.45, 2.9, 2.8), Vector3(0.1, 0.1, 0.1), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(-0.45, 2.9, 2.8), Vector3(0.1, 0.1, 0.1), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
	for q in 5:
		p.append(E(Vector3(0, 2.0 - q * 0.12, -2.0 - q * 0.7), Vector3(0.5 - q * 0.08, 0.5 - q * 0.08, 0.6), c, Vector3.ZERO, MeshKit.PLASTIC, 10))
	for q in 5:
		p.append(E(Vector3(0, 3.2, -1.2 + q * 0.6), Vector3(0.12, 0.25, 0.2), dark, Vector3.ZERO, MeshKit.PLASTIC, 8))
	return Scenery.toy(p)


static func _volcano_props(s: Scenery) -> void:
	var total: float = s.total
	s._type("vo_roca0", Scenery.cached("vo_roca0", func() -> Mesh: return _boulder_mesh(3)), null, true)
	s._type("vo_roca1", Scenery.cached("vo_roca1", func() -> Mesh: return _boulder_mesh(11)), null, true)
	s._type("vo_cicada", Scenery.cached("vo_cicada", func() -> Mesh: return _cycad_mesh()), null, true)
	s._type("vo_helecho", Scenery.cached("vo_helecho", func() -> Mesh: return _fern_mesh()), null, false, NEAR)
	s._type("vo_huesos", Scenery.cached("vo_huesos", func() -> Mesh: return _bones_mesh()), null, true)
	s._type("vo_nido", Scenery.cached("vo_nido", func() -> Mesh: return _nest_mesh()), null, true, NEAR)
	s._type("vo_fumarola", Scenery.cached("vo_fumarola", func() -> Mesh: return _vent_mesh()), null, false, NEAR)
	s._type("vo_volcan", Scenery.cached("vo_volcan", func() -> Mesh: return _volcano_mesh(26.0, 14.0)), null, true, 0.0)
	s._type("vo_cono", Scenery.cached("vo_cono", func() -> Mesh: return MeshKit.cylinder(14.0 * 0.28, 26.0, 28, 14.0)), _rock_mat(1.0 / 7.0, false), true, 0.0)
	s._type("vo_dino0", Scenery.cached("vo_dino0", func() -> Mesh: return _toy_dino_mesh(Color("#5AB04A"), true)), null, true)
	s._type("vo_dino1", Scenery.cached("vo_dino1", func() -> Mesh: return _toy_dino_mesh(Color("#E8823A"), false)), null, true)
	s._type("vo_dino2", Scenery.cached("vo_dino2", func() -> Mesh: return _toy_dino_mesh(Color("#8A5AC8"), false)), null, true)
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(16.0, 21.0)
		if pick < 0.2:
			s._put("vo_roca%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.9, 1.5)))
		elif pick < 0.36:
			s._put("vo_cicada", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.4)))
		elif pick < 0.52:
			s._put("vo_helecho", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.4)))
			s._put("vo_helecho", Scenery.xf(Vector3(x + sd * 2.4, LOW, zq + 1.5), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.7, 1.0)))
		elif pick < 0.64:
			s._put("vo_nido", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.4))
		elif pick < 0.78:
			s._put("vo_fumarola", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * 1.3))
		else:
			s._put("vo_huesos", Scenery.xf(Vector3(x - sd * 1.0, LOW, zq), s.r.randf_range(-0.6, 0.6), Vector3.ONE * 0.9))
	EscenasNuevas._sides(s, 10.0, 7.0, 11.0, f)
	# segunda fila: dinosaurios de juguete y cícadas grandes
	var z: float = 2.0
	while z > -total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-4.0, 4.0)
			var x2: float = sd * s.r.randf_range(24.0, 29.0)
			if s.r.randf() < 0.55:
				s._put("vo_dino%d" % (s.r.randi() % 3), Scenery.xf(Vector3(x2, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(1.2, 1.5)))
			else:
				s._put("vo_cicada", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.6, 2.0)))
				s._put("vo_roca%d" % (s.r.randi() % 2), Scenery.xf(Vector3(x2 + sd * 3.0, LOW, zq + 3.0), s.r.randf_range(0, TAU), Vector3.ONE * 1.2))
		z -= s.r.randf_range(15.0, 21.0)
	# volcanes humeantes a los lados y el gran volcán del fondo
	z = -40.0
	var q := 0
	while z > -total - 30.0:
		var sd3: float = -1.0 if q % 2 == 0 else 1.0
		var at := Vector3(sd3 * s.r.randf_range(44.0, 52.0), LOW, z)
		var sc: float = s.r.randf_range(0.9, 1.3)
		var yaw: float = s.r.randf_range(0, TAU)
		s._put("vo_volcan", Scenery.xf(at, yaw, Vector3.ONE * sc))
		s._put("vo_cono", Transform3D(Basis.from_euler(Vector3(PI, yaw, 0)) * Basis.from_scale(Vector3.ONE * sc), at + Vector3(0, 13.0 * sc, 0)))
		_smoke_column(s, at + Vector3(0, 26.0 * sc + 1.0, 0), 1.0 * sc)
		q += 1
		z -= s.r.randf_range(70.0, 90.0)
	var big := Vector3(0, LOW - 2.0, -total - 90.0)
	s._put("vo_volcan", Scenery.xf(big, 0.3, Vector3(3.6, 2.6, 3.6)))
	s._put("vo_cono", Transform3D(Basis.from_euler(Vector3(PI, 0.3, 0)) * Basis.from_scale(Vector3(3.6, 2.6, 3.6)), big + Vector3(0, 13.0 * 2.6, 0)))
	_smoke_column(s, big + Vector3(0, 26.0 * 2.6 + 2.0, 0), 3.0)
	# laderas rocosas a los lados, al fondo
	for sd in [-1.0, 1.0]:
		var cliff := Scenery.prism(8.0, 40.0, 30.0, total + 300.0)
		s._mesh(cliff, _rock_mat(1.0 / 9.0, false), Vector3(sd * 62.0, LOW + 28.0, -total * 0.5 - 20.0))


## Columna de humo y chispas de un volcán (partículas)
static func _smoke_column(s: Scenery, at: Vector3, sc: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.visibility_aabb = AABB(Vector3(-30, -5, -30) * sc, Vector3(60, 80, 60) * sc)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.15, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 4.0 * sc
	pm.initial_velocity_max = 6.5 * sc
	pm.gravity = Vector3(0.6, 0.4, 0)
	pm.damping_min = 0.4
	pm.damping_max = 0.6
	pm.scale_min = 1.0
	pm.scale_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.55, 0.5, 0.5, 0.0))
	grad.set_color(1, Color(0.3, 0.28, 0.3, 0.0))
	grad.add_point(0.1, Color(0.6, 0.55, 0.55, 0.85))
	grad.add_point(0.7, Color(0.4, 0.38, 0.4, 0.6))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 6.0) * sc
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _puff_tex()
	q.material = m
	p.draw_pass_1 = q
	s.root.add_child(p)
	p.position = at


static func _puff_tex() -> Texture2D:
	if _mats.has("puff"):
		return _mats["puff"]
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx: float = (x - n * 0.5 + 0.5) / (n * 0.5)
			var dy: float = (y - n * 0.5 + 0.5) / (n * 0.5)
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			var lum: float = 0.85 + 0.15 * (1.0 - dy) * 0.5
			img.set_pixel(x, y, Color(lum, lum, lum, a))
	var t := ImageTexture.create_from_image(img)
	_mats["puff"] = t
	return t


# ============================================================ POLO NORTE NAVIDEÑO

## Camino de hielo con rodadas de trineo entre barandillas de bastón de caramelo y guirnaldas de
## luces de colores. A los lados, el pueblo de los duendes: talleres de madera roja con tejados
## nevados y ventanas encendidas, abetos con luces y estrella, montones de regalos, trineos con
## sacos de juguetes, renos de juguete, pingüinos, osos polares de peluche, iglús y muñequitos de
## nieve. Al fondo, el gran taller con su reloj. Noche con aurora boreal y nieve que cae.
static func polo(s: Scenery) -> void:
	var total: float = s.total
	var zc: float = -total * 0.5 + 30.0
	s._ground(Scenery.tex("polo_nieve", 1.0 / 9.0, 0.7), 420.0)
	RinconesOficios._deck(s, "polo_hielo", 0.15, Scenery.tex("polo_nieve", 1.0 / 6.0, 0.7, Color("#E8F2FF")), null)
	# montón de nieve a los lados del camino (bordes redondeados)
	for sd in [-1.0, 1.0]:
		var drift := MeshKit.cylinder(1.0, total, 12)
		var dm := s._mesh(drift, Scenery.tex("polo_nieve", 1.0 / 5.0, 0.7), Vector3(sd * (HALF + 0.55), -0.25, zc))
		dm.rotation.x = PI * 0.5
		dm.scale = Vector3(0.75, 1.0, 0.55)
	s._type("po_baston", Scenery.cached("po_baston", func() -> Mesh: return _cane_mesh(1.5)), null, false, NEAR)
	s._type("po_guirnalda", Scenery.cached("po_guirnalda", func() -> Mesh: return _garland_mesh(3.0)), null, false, NEAR)
	s._type("po_farola", Scenery.cached("po_farola", func() -> Mesh: return _cane_lamp_mesh()), null, true)
	var k := [0]
	EscenasNuevas._along(s, 3.0, func(z: float) -> void:
		for sd in [-1.0, 1.0]:
			s._put("po_baston", Scenery.xf(Vector3(sd * (HALF + 0.55), 0.15, z), -sd * PI * 0.5))
			s._put("po_guirnalda", Scenery.xf(Vector3(sd * (HALF + 0.55), 1.3, z)))
		if k[0] % 8 == 4:
			var sd2: float = -1.0 if (k[0] / 8) % 2 == 0 else 1.0
			s._put("po_farola", Scenery.xf(Vector3(sd2 * (HALF + 1.4), LOW, z), -sd2 * PI * 0.5))
		k[0] += 1, 26.0)
	_pole_props(s)
	_weather(s, "nieve")


## Bastón de caramelo a rayas (curvado hacia +X)
static func _cane_mesh(h: float) -> ArrayMesh:
	var p: Array = []
	var n: int = int(h / 0.25)
	for q in n:
		p.append(T(cyl(0.1, 0.26, 7), Vector3(0, q * 0.25 + 0.125, 0), RED if q % 2 == 0 else WHITE, Vector3.ONE, Vector3(0, 0, 0), MeshKit.PLASTIC))
	for q in 5:
		var a: float = float(q) / 4.0 * PI
		p.append(T(cyl(0.1, 0.26, 7), Vector3(0.3 - cos(a) * 0.3, h + sin(a) * 0.3, 0), RED if q % 2 == 0 else WHITE, Vector3.ONE, Vector3(0, 0, -rad_to_deg(a) + 90)))
	return Scenery.toy(p)


## Guirnalda de luces que cuelga entre bastones (a lo largo de Z, en `len` m)
static func _garland_mesh(len: float) -> ArrayMesh:
	var p: Array = []
	var cols := [Color(2.0, 0.3, 0.3), Color(0.3, 2.0, 0.5), Color(2.0, 1.6, 0.3), Color(0.4, 0.8, 2.2), Color(1.8, 0.4, 1.8)]
	var n: int = 8
	for q in n:
		var u: float = (float(q) + 0.5) / float(n)
		var sag: float = -sin(u * PI) * 0.4
		p.append(T(cyl(0.025, len / n + 0.02, 4), Vector3(0, sag, -len * 0.5 + u * len), Color("#1E5A2A"), Vector3.ONE, Vector3(90, 0, 0)))
		p.append(E(Vector3(0, sag - 0.1, -len * 0.5 + u * len), Vector3(0.07, 0.11, 0.07), cols[q % cols.size()], Vector3.ZERO, MeshKit.GLOW, 8))
	return Scenery.toy(p)


## Farola de bastón de caramelo con farolillo encendido y lazo
static func _cane_lamp_mesh() -> ArrayMesh:
	var p: Array = []
	for q in 30:
		p.append(T(cyl(0.18, 0.31, 10), Vector3(0, q * 0.3 + 0.15, 0), RED if q % 2 == 0 else WHITE))
	for q in 9:
		var a: float = float(q) / 8.0 * PI
		p.append(T(cyl(0.18, 0.32, 10), Vector3(0.9 - cos(a) * 0.9, 9.0 + sin(a) * 0.9, 0), RED if q % 2 == 0 else WHITE, Vector3.ONE, Vector3(0, 0, -rad_to_deg(a) + 90)))
	p.append(T(cyl(0.05, 0.6, 6), Vector3(1.8, 8.7, 0), IRON))
	p.append(T(cyl(0.38, 0.9, 6), Vector3(1.8, 8.0, 0), Color(2.0, 1.6, 0.7), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
	p.append(T(cyl(0.5, 0.35, 6, 0.1), Vector3(1.8, 8.6, 0), Color("#1E5A2A")))
	p.append(E(Vector3(0.0, 6.5, 0.2), Vector3(0.45, 0.3, 0.12), Color("#2E9A3E"), Vector3(0, 0, 20), MeshKit.PLASTIC, 10))
	p.append(E(Vector3(0.0, 6.5, 0.2), Vector3(0.45, 0.3, 0.12), Color("#2E9A3E"), Vector3(0, 0, -20), MeshKit.PLASTIC, 10))
	p.append(E(Vector3(0.0, 6.5, 0.28), Vector3(0.14, 0.14, 0.1), Color("#C8202E"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(E(Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), Color("#F4F9FF"), Vector3.ZERO, MeshKit.MATTE, 12))
	return Scenery.toy(p)


## Taller de los duendes: casita de tablas rojas, tejado a dos aguas cargado de nieve con
## carámbanos, ventanas encendidas con cuarterones, puerta verde con corona y chimenea
static func _workshop_mesh() -> ArrayMesh:
	var p: Array = []
	p.append(T(bx(9.0, 0.6, 7.0), Vector3(0, 0.3, 0), Color("#8A8E9A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	# el cuerpo va aparte (con la textura de tablas): aquí tejado, ventanas, puerta y adornos
	for sd in [-1.0, 1.0]:
		p.append(T(bx(10.2, 0.5, 4.9), Vector3(0, 9.3, sd * 2.0), Color("#5A3A2A"), Vector3.ONE, Vector3(sd * 38, 0, 0), MeshKit.MATTE))
		p.append(T(bx(10.4, 0.7, 4.9), Vector3(0, 9.75, sd * 2.0), Color("#F8FCFF"), Vector3.ONE, Vector3(sd * 38, 0, 0), MeshKit.MATTE))
		for q in 9:
			p.append(MeshKit.cone(Vector3(-4.6 + q * 1.15, 7.5, sd * 3.95), 0.12, 0.5 + (q % 3) * 0.25, Color("#DDF2FF"), Vector3(180, 0, 0), MeshKit.T_HARD))
	p.append(E(Vector3(0, 11.1, 0), Vector3(5.3, 0.4, 0.6), Color("#F8FCFF"), Vector3.ZERO, MeshKit.MATTE, 12))
	p.append(T(bx(1.2, 3.6, 1.2), Vector3(2.6, 11.4, -1.4), Color("#8E3A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(2.6, 13.25, -1.4), Vector3(0.8, 0.3, 0.8), Color("#F8FCFF"), Vector3.ZERO, MeshKit.MATTE, 10))
	# frente (mira a +Z): puerta, dos ventanas encendidas y corona
	p.append(T(bx(2.0, 3.6, 0.2), Vector3(0, 2.4, 3.55), Color("#1E7A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(0.7, 2.4, 3.7), Vector3(0.12, 0.12, 0.08), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 8))
	p.append(T(torus(0.55, 0.18, 14, 6), Vector3(0, 3.5, 3.72), Color("#2E8A3A"), Vector3.ONE, Vector3(90, 0, 0)))
	p.append(E(Vector3(0, 3.0, 3.8), Vector3(0.22, 0.16, 0.1), RED, Vector3.ZERO, MeshKit.PLASTIC, 8))
	for sx in [-3.0, 3.0]:
		p.append(T(bx(2.0, 2.0, 0.2), Vector3(sx, 3.6, 3.55), Color(2.0, 1.5, 0.6), Vector3.ONE, Vector3.ZERO, MeshKit.GLOW))
		p.append(T(bx(2.3, 0.18, 0.3), Vector3(sx, 4.65, 3.6), WHITE))
		p.append(T(bx(2.3, 0.18, 0.3), Vector3(sx, 2.55, 3.6), WHITE))
		p.append(T(bx(0.12, 2.0, 0.26), Vector3(sx, 3.6, 3.62), WHITE))
		p.append(T(bx(2.0, 0.12, 0.26), Vector3(sx, 3.6, 3.62), WHITE))
		p.append(E(Vector3(sx, 4.8, 3.7), Vector3(1.2, 0.25, 0.3), Color("#F8FCFF"), Vector3.ZERO, MeshKit.MATTE, 10))
	# guirnalda de luces bajo el alero
	var cols := [Color(2.0, 0.3, 0.3), Color(0.3, 2.0, 0.5), Color(2.0, 1.6, 0.3), Color(0.4, 0.8, 2.2)]
	for q in 12:
		p.append(E(Vector3(-4.4 + q * 0.8, 6.6 - sin(float(q % 4) / 3.0 * PI) * 0.25, 3.7), Vector3(0.1, 0.14, 0.1), cols[q % 4], Vector3.ZERO, MeshKit.GLOW, 6))
	return Scenery.toy(p)


## Abeto nevado con bolas, luces y estrella
static func _fir_mesh(lit: bool) -> ArrayMesh:
	var p: Array = [T(cyl(0.45, 2.0, 10), Vector3(0, 1.0, 0), Color("#6A4A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE)]
	var green := Color("#1E6A3A")
	for q in 4:
		var y: float = 2.0 + q * 2.4
		var r: float = 4.0 - q * 0.85
		p.append(T(cyl(0.4, 3.4, 11, r), Vector3(0, y + 1.5, 0), green.lightened(q * 0.04), Vector3.ONE, Vector3(180, 0, 0), MeshKit.MATTE))
		p.append(T(cyl(r * 0.45, 0.6, 11, r * 0.92), Vector3(0, y + 0.55, 0), Color("#F4F9FF"), Vector3.ONE, Vector3(180, 0, 0), MeshKit.MATTE))
		if lit:
			var cols := [Color(2.0, 0.3, 0.3), Color(2.0, 1.6, 0.3), Color(0.4, 0.8, 2.2), Color(1.8, 0.4, 1.8)]
			for b in 7:
				var a: float = b * TAU / 7.0 + q
				p.append(E(Vector3(cos(a) * r * 0.78, y + 0.4, sin(a) * r * 0.78), Vector3(0.22, 0.22, 0.22), cols[(b + q) % 4], Vector3.ZERO, MeshKit.GLOW if b % 2 == 0 else MeshKit.PLASTIC, 6))
	if lit:
		var pts: Array = []
		for q in 10:
			var a: float = -PI / 2 + q * PI / 5
			var rr: float = 1.0 if q % 2 == 0 else 0.45
			pts.append(Vector2(cos(a) * rr, -sin(a) * rr))
		var tris: Array = []
		var c := Color(2.4, 2.0, 0.6)
		var at := Vector3(0, 13.0, 0)
		for q in 10:
			var a2: Vector2 = pts[q]
			var b2: Vector2 = pts[(q + 1) % 10]
			tris.append([at, at + Vector3(a2.x, a2.y, 0.15), at + Vector3(b2.x, b2.y, 0.15), c])
			tris.append([at, at + Vector3(b2.x, b2.y, -0.15), at + Vector3(a2.x, a2.y, -0.15), c])
		var am := Scenery.toy(p)
		var lm := Scenery.tri_mesh(tris, MeshKit.GLOW)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lm.surface_get_arrays(0))
		am.surface_set_material(am.get_surface_count() - 1, MeshKit.toy_mat())
		return am
	return Scenery.toy(p)


## Regalo: caja con cinta cruzada y lazo (el papel va con textura aparte)
static func _bow_mesh(c: Color) -> ArrayMesh:
	return Scenery.toy([T(bx(2.06, 2.06, 0.3), Vector3(0, 1.0, 0), c), T(bx(0.3, 2.06, 2.06), Vector3(0, 1.0, 0), c),
		E(Vector3(0.4, 2.15, 0), Vector3(0.45, 0.25, 0.2), c, Vector3(0, 0, -25), MeshKit.PLASTIC, 10),
		E(Vector3(-0.4, 2.15, 0), Vector3(0.45, 0.25, 0.2), c, Vector3(0, 0, 25), MeshKit.PLASTIC, 10),
		E(Vector3(0, 2.12, 0), Vector3(0.16, 0.16, 0.16), c.darkened(0.15), Vector3.ZERO, MeshKit.PLASTIC, 8)])


## Trineo de madera roja con patines dorados y un saco de juguetes
static func _sleigh_mesh() -> ArrayMesh:
	var p: Array = []
	for sx in [-1.0, 1.0]:
		p.append(T(bx(0.2, 0.2, 6.0), Vector3(sx * 1.3, 0.15, 0), GOLD))
		p.append(T(torus(0.7, 0.1, 14, 5), Vector3(sx * 1.3, 0.85, 3.0), GOLD, Vector3.ONE, Vector3(0, 0, 90)))
		for sz in [-1.8, 0.0, 1.8]:
			p.append(T(cyl(0.08, 1.0, 6), Vector3(sx * 1.3, 0.7, sz), GOLD))
	p.append(T(bx(3.0, 1.6, 4.4), Vector3(0, 1.9, -0.4), RED))
	p.append(T(bx(3.1, 0.2, 4.5), Vector3(0, 2.75, -0.4), GOLD))
	p.append(T(bx(3.0, 2.2, 0.4), Vector3(0, 3.0, -2.6), RED, Vector3.ONE, Vector3(-12, 0, 0)))
	p.append(T(bx(2.6, 0.6, 1.6), Vector3(0, 2.8, 0.2), Color("#2E7A3A"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	p.append(E(Vector3(0, 4.0, -1.3), Vector3(1.3, 1.5, 1.2), Color("#A87A4A"), Vector3(-10, 0, 0), MeshKit.MATTE, 14))
	p.append(E(Vector3(0, 5.5, -1.5), Vector3(0.5, 0.3, 0.5), Color("#A87A4A"), Vector3.ZERO, MeshKit.MATTE, 10))
	p.append(T(bx(0.7, 0.7, 0.7), Vector3(0.5, 5.4, -1.0), Color("#2A6AD8"), Vector3.ONE, Vector3(10, 30, 0)))
	p.append(E(Vector3(-0.5, 5.6, -1.4), Vector3(0.35, 0.35, 0.35), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 10))
	return Scenery.toy(p)


## Reno de juguete de madera: cuerpo, patas, cuello, cornamenta y nariz roja que brilla
static func _reindeer_mesh() -> ArrayMesh:
	var c := Color("#9A6A3E")
	var p: Array = [E(Vector3(0, 2.6, 0), Vector3(0.8, 0.75, 1.6), c, Vector3.ZERO, MeshKit.MATTE, 14)]
	for sx in [-0.45, 0.45]:
		for sz in [-1.0, 1.0]:
			p.append(T(cyl(0.16, 2.2, 8, 0.12), Vector3(sx, 1.1, sz), c, Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
			p.append(T(cyl(0.18, 0.25, 8), Vector3(sx, 0.12, sz), Color("#3A2A1A")))
	p.append(T(cyl(0.3, 1.4, 10, 0.25), Vector3(0, 3.5, 1.4), c, Vector3.ONE, Vector3(-30, 0, 0), MeshKit.MATTE))
	p.append(E(Vector3(0, 4.2, 1.9), Vector3(0.35, 0.38, 0.65), c, Vector3(15, 0, 0), MeshKit.MATTE, 12))
	p.append(E(Vector3(0, 4.05, 2.55), Vector3(0.16, 0.16, 0.16), Color(2.4, 0.2, 0.2), Vector3.ZERO, MeshKit.GLOW, 8))
	for sx in [-1.0, 1.0]:
		p.append(E(Vector3(sx * 0.2, 4.4, 2.2), Vector3(0.06, 0.06, 0.06), INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
		p.append(T(cyl(0.06, 1.2, 6), Vector3(sx * 0.35, 5.0, 1.8), Color("#E8D8B0"), Vector3.ONE, Vector3(0, 0, -sx * 25)))
		p.append(T(cyl(0.05, 0.7, 6), Vector3(sx * 0.75, 5.3, 1.8), Color("#E8D8B0"), Vector3.ONE, Vector3(0, 0, -sx * 70)))
		p.append(T(cyl(0.05, 0.6, 6), Vector3(sx * 0.5, 5.6, 1.6), Color("#E8D8B0"), Vector3.ONE, Vector3(-30, 0, -sx * 10)))
	p.append(T(bx(1.7, 0.25, 0.3), Vector3(0, 3.3, 0.9), RED, Vector3.ONE, Vector3(-30, 0, 0)))
	p.append(E(Vector3(0, 3.0, 1.2), Vector3(0.18, 0.18, 0.18), GOLD, Vector3.ZERO, MeshKit.PLASTIC, 8))
	return Scenery.toy(p)


## Pingüino de juguete
static func _penguin_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 1.2, 0), Vector3(0.75, 1.15, 0.65), Color("#1E2230"), Vector3.ZERO, MeshKit.PLASTIC, 14),
		E(Vector3(0, 1.1, 0.25), Vector3(0.55, 0.9, 0.45), WHITE, Vector3.ZERO, MeshKit.PLASTIC, 14),
		E(Vector3(0, 2.5, 0.05), Vector3(0.5, 0.5, 0.48), Color("#1E2230"), Vector3.ZERO, MeshKit.PLASTIC, 14),
		MeshKit.cone(Vector3(0, 2.45, 0.6), 0.12, 0.35, Color("#FF9A1F"), Vector3(90, 0, 0), MeshKit.T_HARD)]
	for sx in [-1.0, 1.0]:
		p.append(E(Vector3(sx * 0.2, 2.62, 0.42), Vector3(0.1, 0.12, 0.06), WHITE, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(sx * 0.2, 2.62, 0.47), Vector3(0.05, 0.06, 0.04), INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
		p.append(E(Vector3(sx * 0.72, 1.3, 0), Vector3(0.15, 0.6, 0.35), Color("#1E2230"), Vector3(0, 0, sx * 20), MeshKit.PLASTIC, 10))
		p.append(E(Vector3(sx * 0.3, 0.08, 0.3), Vector3(0.25, 0.08, 0.35), Color("#FF9A1F"), Vector3.ZERO, MeshKit.PLASTIC, 8))
	# bufanda de rayas
	p.append(T(torus(0.48, 0.1, 14, 6), Vector3(0, 2.05, 0.02), RED))
	p.append(T(bx(0.22, 0.6, 0.08), Vector3(0.3, 1.75, 0.5), RED, Vector3.ONE, Vector3(0, 0, 10)))
	return Scenery.toy(p)


## Oso polar de peluche sentado con gorro de Navidad
static func _polar_bear_mesh() -> ArrayMesh:
	var c := Color("#F4F2EA")
	var p: Array = [E(Vector3(0, 1.6, 0), Vector3(1.4, 1.6, 1.2), c, Vector3.ZERO, MeshKit.PLUSH, 16),
		E(Vector3(0, 3.6, 0.2), Vector3(0.95, 0.85, 0.85), c, Vector3.ZERO, MeshKit.PLUSH, 16),
		E(Vector3(0, 3.4, 0.95), Vector3(0.42, 0.35, 0.35), c, Vector3.ZERO, MeshKit.PLUSH, 12),
		E(Vector3(0, 3.5, 1.27), Vector3(0.14, 0.1, 0.08), INK, Vector3.ZERO, MeshKit.PLASTIC, 8)]
	for sx in [-1.0, 1.0]:
		p.append(E(Vector3(sx * 0.7, 4.3, 0.1), Vector3(0.3, 0.3, 0.2), c, Vector3.ZERO, MeshKit.PLUSH, 10))
		p.append(E(Vector3(sx * 0.32, 3.85, 0.85), Vector3(0.1, 0.1, 0.06), INK, Vector3.ZERO, MeshKit.PLASTIC, 8))
		p.append(E(Vector3(sx * 0.9, 0.5, 0.9), Vector3(0.5, 0.45, 0.7), c, Vector3.ZERO, MeshKit.PLUSH, 12))
		p.append(E(Vector3(sx * 1.2, 1.8, 0.6), Vector3(0.4, 0.9, 0.4), c, Vector3(20, 0, sx * 20), MeshKit.PLUSH, 12))
	p.append(T(cyl(0.95, 0.35, 16), Vector3(0, 4.35, 0.15), WHITE, Vector3.ONE, Vector3(-10, 0, 0), MeshKit.PLUSH))
	p.append(T(cyl(0.85, 1.6, 16, 0.12), Vector3(0.2, 5.2, 0.0), RED, Vector3.ONE, Vector3(0, 0, -25), MeshKit.PLUSH))
	p.append(E(Vector3(0.75, 5.85, 0.0), Vector3(0.25, 0.25, 0.25), WHITE, Vector3.ZERO, MeshKit.PLUSH, 10))
	return Scenery.toy(p)


## Iglú de bloques de hielo con su túnel de entrada
static func _igloo_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 0, 0), Vector3(3.6, 3.2, 3.6), Color("#EEF6FF"), Vector3.ZERO, MeshKit.MATTE, 22),
		T(cyl(1.2, 2.0, 16), Vector3(0, 1.0, 3.4), Color("#EEF6FF"), Vector3(1, 1, 1), Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.85, 2.1, 16), Vector3(0, 1.0, 3.45), Color("#1A2A44"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.MATTE),
		T(cyl(0.7, 0.1, 16), Vector3(0, 1.0, 4.4), Color(1.6, 1.2, 0.6), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW)]
	for q in 4:
		var y: float = 0.6 + q * 0.75
		var rr: float = 3.62 * sqrt(maxf(0.0, 1.0 - pow(y / 3.2, 2)))
		p.append(T(torus(rr, 0.03, 26, 3), Vector3(0, y, 0), Color("#BFD8EE"), Vector3.ONE, Vector3.ZERO, MeshKit.MATTE))
	return Scenery.toy(p)


## Muñequito de nieve (decoración, sonriente: el zombi es el gigante)
static func _small_snowman_mesh() -> ArrayMesh:
	var p: Array = [E(Vector3(0, 1.0, 0), Vector3(1.1, 1.0, 1.1), WHITE, Vector3.ZERO, MeshKit.MATTE, 14),
		E(Vector3(0, 2.5, 0), Vector3(0.8, 0.75, 0.8), WHITE, Vector3.ZERO, MeshKit.MATTE, 14),
		E(Vector3(0, 3.7, 0), Vector3(0.55, 0.55, 0.55), WHITE, Vector3.ZERO, MeshKit.MATTE, 14),
		MeshKit.cone(Vector3(0, 3.7, 0.5), 0.1, 0.55, Color("#FF8A1F"), Vector3(90, 0, 0), MeshKit.T_HARD),
		T(cyl(0.45, 0.8, 14), Vector3(0, 4.55, 0), INK), T(cyl(0.7, 0.08, 14), Vector3(0, 4.18, 0), INK),
		T(torus(0.6, 0.12, 14, 6), Vector3(0, 3.2, 0), Color("#2E8A3A"))]
	for sx in [-1.0, 1.0]:
		p.append(E(Vector3(sx * 0.2, 3.85, 0.48), Vector3(0.06, 0.06, 0.05), INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
		p.append(T(cyl(0.05, 1.6, 5), Vector3(sx * 1.2, 2.8, 0), Color("#6A4A2A"), Vector3.ONE, Vector3(0, 0, sx * 60)))
	for q in 3:
		p.append(E(Vector3(0, 2.2 + q * 0.4, 0.78 - absf(q - 1) * 0.05), Vector3(0.07, 0.07, 0.05), INK, Vector3.ZERO, MeshKit.PLASTIC, 6))
	return Scenery.toy(p)


## Cristal de hielo que brilla (aguja hexagonal)
static func _crystal_mesh() -> ArrayMesh:
	var c := Color(0.75, 1.3, 1.9)
	return Scenery.toy([T(cyl(0.5, 3.0, 6, 0.0), Vector3(0, 1.5, 0), c, Vector3.ONE, Vector3(8, 0, 4), MeshKit.GLOW),
		T(cyl(0.35, 2.0, 6, 0.0), Vector3(0.6, 1.0, 0.2), c, Vector3.ONE, Vector3(0, 0, -25), MeshKit.GLOW),
		T(cyl(0.3, 1.6, 6, 0.0), Vector3(-0.5, 0.8, -0.2), c, Vector3.ONE, Vector3(15, 0, 28), MeshKit.GLOW),
		E(Vector3(0, 0.05, 0), Vector3(1.3, 0.25, 1.3), WHITE, Vector3.ZERO, MeshKit.MATTE, 12)])


static func _pole_props(s: Scenery) -> void:
	var total: float = s.total
	var wood_mat := Scenery.tex("polo_taller", 1.0 / 6.0, 0.7)
	s._type("po_casa_cuerpo", Scenery.cached("po_casa_cuerpo", func() -> Mesh: return Scenery.prism(0.01, 9.0, 3.6, 7.0)), wood_mat, true)
	s._type("po_casa_muro", Scenery.cached("po_casa_muro", func() -> Mesh: return MeshKit.box(Vector3(9.0, 6.6, 7.0))), wood_mat, true)
	s._type("po_casa", Scenery.cached("po_casa", func() -> Mesh: return _workshop_mesh()), null, true)
	s._type("po_abeto0", Scenery.cached("po_abeto0", func() -> Mesh: return _fir_mesh(true)), null, true)
	s._type("po_abeto1", Scenery.cached("po_abeto1", func() -> Mesh: return _fir_mesh(false)), null, true)
	for i in 4:
		s._type("po_regalo%d" % i, Scenery.cached("po_caja", func() -> Mesh: return MeshKit.box(Vector3(2.0, 2.0, 2.0))), Scenery.tex("polo_regalo%d" % i, 1.0 / 2.0, 0.5), true, NEAR)
	var bows := [Color("#FFD23F"), Color("#C8202E"), Color("#F8F8F4"), Color("#2E9A3E")]
	for i in 4:
		var bc: Color = bows[i]
		s._type("po_lazo%d" % i, Scenery.cached("po_lazo%d" % i, func() -> Mesh: return _bow_mesh(bc)), null, false, NEAR)
	s._type("po_trineo", Scenery.cached("po_trineo", func() -> Mesh: return _sleigh_mesh()), null, true)
	s._type("po_reno", Scenery.cached("po_reno", func() -> Mesh: return _reindeer_mesh()), null, true)
	s._type("po_pinguino", Scenery.cached("po_pinguino", func() -> Mesh: return _penguin_mesh()), null, true, NEAR)
	s._type("po_osopolar", Scenery.cached("po_osopolar", func() -> Mesh: return _polar_bear_mesh()), null, true)
	s._type("po_iglu", Scenery.cached("po_iglu", func() -> Mesh: return _igloo_mesh()), null, true)
	s._type("po_munequito", Scenery.cached("po_munequito", func() -> Mesh: return _small_snowman_mesh()), null, true, NEAR)
	s._type("po_cristal", Scenery.cached("po_cristal", func() -> Mesh: return _crystal_mesh()), null, false, NEAR)
	var gift := func(at: Vector3, sc: float, yaw: float) -> void:
		var i: int = s.r.randi() % 4
		s._put("po_regalo%d" % i, Scenery.xf(at + Vector3(0, sc, 0), yaw, Vector3.ONE * sc))
		s._put("po_lazo%d" % ((i + 1) % 4), Scenery.xf(at + Vector3(0, -0.0, 0), yaw, Vector3.ONE * sc))
	var f := func(sd: float, zq: float) -> void:
		var pick: float = s.r.randf()
		var x: float = sd * s.r.randf_range(9.0, 15.0)
		if pick < 0.3:
			var at := Vector3(x, LOW, zq)
			gift.call(at, s.r.randf_range(0.8, 1.1), s.r.randf_range(0, TAU))
			gift.call(at + Vector3(sd * 2.2, 0, 0.6), s.r.randf_range(0.5, 0.7), s.r.randf_range(0, TAU))
			gift.call(at + Vector3(sd * 0.5, 2.0, 0.2), s.r.randf_range(0.45, 0.6), s.r.randf_range(0, TAU))
		elif pick < 0.48:
			s._put("po_pinguino", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.6, 0.6), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
			s._put("po_pinguino", Scenery.xf(Vector3(x + sd * 1.6, LOW, zq + 1.2), -sd * PI * 0.5 + s.r.randf_range(-0.6, 0.6), Vector3.ONE * 0.8))
		elif pick < 0.62:
			s._put("po_munequito", Scenery.xf(Vector3(x, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
		elif pick < 0.76:
			s._put("po_cristal", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.6)))
		else:
			s._put("po_abeto1", Scenery.xf(Vector3(x, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(0.6, 0.8)))
	EscenasNuevas._sides(s, 10.0, 7.0, 10.0, f)
	# segunda fila: talleres, abetos con luces, trineos con renos, osos polares e iglús
	var z: float = 4.0
	while z > -total - 30.0:
		for sd in [-1.0, 1.0]:
			var zq: float = z + s.r.randf_range(-4.0, 4.0)
			var pick2: float = s.r.randf()
			var x2: float = sd * s.r.randf_range(21.0, 26.0)
			if pick2 < 0.32:
				var yaw: float = -sd * PI * 0.5 + s.r.randf_range(-0.25, 0.25)
				var at2 := Vector3(sd * s.r.randf_range(24.0, 28.0), LOW, zq)
				s._put("po_casa_muro", Scenery.xf(at2 + Vector3(0, 3.9, 0), yaw))
				s._put("po_casa_cuerpo", Transform3D(Basis.from_euler(Vector3(0, yaw + PI * 0.5, 0)), at2 + Vector3(0, 10.8, 0)))
				s._put("po_casa", Scenery.xf(at2, yaw))
			elif pick2 < 0.55:
				s._put("po_abeto0", Scenery.xf(Vector3(x2, LOW, zq), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
			elif pick2 < 0.7:
				var yaw2: float = s.r.randf_range(-0.4, 0.4) + (0.0 if s.r.randf() < 0.5 else PI)
				var b := Basis.from_euler(Vector3(0, yaw2, 0))
				var at3 := Vector3(x2, LOW, zq)
				s._put("po_trineo", Scenery.xf(at3, yaw2, Vector3.ONE * 1.2))
				s._put("po_reno", Scenery.xf(at3 + b * Vector3(-1.2, 0, 6.5), yaw2, Vector3.ONE * 1.1))
				s._put("po_reno", Scenery.xf(at3 + b * Vector3(1.2, 0, 6.5), yaw2, Vector3.ONE * 1.1))
			elif pick2 < 0.85:
				s._put("po_osopolar", Scenery.xf(Vector3(x2, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.2, 1.5)))
			else:
				s._put("po_iglu", Scenery.xf(Vector3(x2, LOW, zq), -sd * PI * 0.5 + s.r.randf_range(-0.4, 0.4), Vector3.ONE * s.r.randf_range(1.0, 1.3)))
		z -= s.r.randf_range(14.0, 19.0)
	# bosque de abetos al fondo de los lados y el gran taller al final del camino
	z = 0.0
	while z > -total - 60.0:
		for sd in [-1.0, 1.0]:
			s._put("po_abeto%d" % (1 if s.r.randf() < 0.7 else 0), Scenery.xf(Vector3(sd * s.r.randf_range(33.0, 40.0), LOW, z + s.r.randf_range(-3.0, 3.0)), s.r.randf_range(0, TAU), Vector3.ONE * s.r.randf_range(1.5, 2.1)))
		z -= s.r.randf_range(9.0, 13.0)
	var back := Vector3(0, LOW, -total - 62.0)
	s._put("po_casa_muro", Transform3D(Basis.from_scale(Vector3(6.0, 4.0, 2.0)), back + Vector3(0, 13.2, 0)))
	s._put("po_casa_cuerpo", Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)) * Basis.from_scale(Vector3(2.0, 4.0, 6.0)), back + Vector3(0, 40.0, 0)))
	s._put("po_casa", Transform3D(Basis.from_scale(Vector3(6.0, 4.0, 2.0)), back))
	var clock := MeshInstance3D.new()
	clock.mesh = Scenery.toy(_clock_parts())
	s.root.add_child(clock)
	clock.position = back + Vector3(0, 33.0, 7.4)


static func _clock_parts() -> Array:
	var p: Array = [T(cyl(5.0, 0.6, 32), Vector3.ZERO, GOLD, Vector3.ONE, Vector3(90, 0, 0)),
		T(cyl(4.4, 0.7, 32), Vector3(0, 0, 0.05), Color("#FFF8E0"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.GLOW),
		T(bx(0.3, 3.2, 0.2), Vector3(0, 1.4, 0.5), INK), T(bx(0.3, 2.3, 0.2), Vector3(0.9, -0.6, 0.55), INK, Vector3.ONE, Vector3(0, 0, 60))]
	for q in 12:
		var a: float = q * TAU / 12.0
		p.append(T(bx(0.25, 0.7, 0.2), Vector3(sin(a) * 3.7, cos(a) * 3.7, 0.45), INK, Vector3.ONE, Vector3(0, 0, -rad_to_deg(a))))
	p.append(T(torus(5.4, 0.5, 32, 8), Vector3.ZERO, Color("#2E8A3A"), Vector3.ONE, Vector3(90, 0, 0)))
	for q in 8:
		var a2: float = q * TAU / 8.0
		p.append(E(Vector3(sin(a2) * 5.4, cos(a2) * 5.4, 0.5), Vector3(0.4, 0.4, 0.4), RED, Vector3.ZERO, MeshKit.PLASTIC, 10))
	return p
