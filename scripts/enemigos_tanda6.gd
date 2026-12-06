extends RefCounted
## Enemigos pequeños de los rincones 14 a 17 (6 dic 2026; Pablo aprobó los escenarios «con
## enemigos pequeños propios», «máxima definición ... en personajes propios»): huevos y zanahorias
## zombis en la cocina, algodones de azúcar zombis en la feria, murciélagos y momias pequeñas en la
## casa encantada y juguetes a medio montar en la fábrica. Formato común de scripts/locales.gd
## (KINDS, rig, pose); se apunta en Locales.MODULES y se hornea con tools/toon/bake3d.gd.
## Juguetes zombis de dibujos animados en 3D, piezas con contorno de tinta, ojo de botón cosido y
## otro que brilla, como los gigantes (GigantesNuevos).

const KINDS := {
	"huevo": {"theme": "cocina", "name": "HUEVO GIGANTE", "shout": "¡HUEVOS ZOMBIS!",
		"frame": [256, 320, -0.12, 1.34], "height": 1.3, "sound": "", "speed": 1.15, "brute": 5.4},
	"zanahoria": {"theme": "cocina", "name": "ZANAHORIA GIGANTE", "shout": "¡VERDURAS ZOMBIS!",
		"frame": [256, 384, -0.12, 1.75], "height": 1.6, "sound": "", "speed": 0.95, "brute": 5.0},
	"algodon": {"theme": "feria", "name": "ALGODÓN GIGANTE", "shout": "¡ALGODONES ZOMBIS!",
		"frame": [304, 384, -0.12, 1.8], "height": 1.65, "sound": "", "speed": 1.0, "brute": 5.0},
	"murcielago": {"theme": "encantada", "name": "MURCIÉLAGO GIGANTE", "shout": "¡MURCIÉLAGOS!",
		"frame": [384, 352, -0.1, 1.9], "height": 1.6, "sound": "", "speed": 1.3, "brute": 4.6},
	"momiita": {"theme": "encantada", "name": "MOMIA GIGANTE", "shout": "¡MOMIAS!",
		"frame": [272, 384, -0.14, 1.75], "height": 1.6, "sound": "", "speed": 0.85, "brute": 5.2},
	"juguete_roto": {"theme": "fabrica", "name": "JUGUETE GIGANTE", "shout": "¡JUGUETES A MEDIO MONTAR!",
		"frame": [288, 384, -0.14, 1.85], "height": 1.65, "sound": "", "speed": 1.0, "brute": 5.2},
}

const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")
const MOUTH := Color("#4A0A14")
const BONE := Color("#F4ECD2")
const GLOVE := Color("#F6F4EC")

## Altura de la cadera de cada tipo (la pose la necesita)
const HIP := {"huevo": 0.3, "zanahoria": 0.34, "algodon": 0.32, "murcielago": 0.5, "momiita": 0.42, "juguete_roto": 0.42}


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 18) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


static func _box(sz: Vector3) -> BoxMesh:
	return MeshKit.box(sz)


static func rig(kind: String) -> Dictionary:
	match kind:
		"huevo":
			return _huevo()
		"zanahoria":
			return _zanahoria()
		"algodon":
			return _algodon()
		"murcielago":
			return _murcielago()
		"momiita":
			return _momiita()
		"juguete_roto":
			return _juguete()
	return {}


## Ojos: botón cosido y ojo que brilla (como los gigantes) a la escala de los pequeños
static func _eyes(h: Array, hf: Array, hl: Array, l_at: Vector3, r_at: Vector3, size: float) -> void:
	GigantesNuevos._eyes(h, hf, hl, l_at, r_at, size)


## Brazo fino con guante blanco de cuatro dedos (hacia -Y)
static func _glove_arm(a: Array, af: Array, c: Color, ln: float, r: float) -> void:
	a.append(_p(MeshKit.capsule(r, ln), Vector3(0, -ln * 0.45, 0), c))
	a.append(_e(Vector3(0, -ln * 0.92, 0.02), Vector3(r * 1.7, r * 1.4, r * 1.3), GLOVE, Vector3.ZERO, -1, 12))
	for k in 3:
		af.append(MeshKit.limb(Vector3(-r + k * r, -ln * 0.98, r * 0.6), Vector3(-r * 1.2 + k * r * 1.2, -ln * 1.12, r), r * 0.4, GLOVE))


static func _shoe_leg(l: Array, c: Color, shoe: Color, ln: float, r: float) -> void:
	l.append(_p(MeshKit.capsule(r, ln), Vector3(0, -ln * 0.45, 0), c))
	l.append(_e(Vector3(0, -ln * 0.95, r * 1.4), Vector3(r * 1.7, r * 1.0, r * 2.6), shoe, Vector3.ZERO, MeshKit.T_HARD, 12))


# ------------------------------------------------------------ huevo (cocina)

## Huevo zombi: cáscara blanca con grietas, la parte de arriba rota en zigzag (es la cabeza, que
## se levanta y deja ver la yema), un ojo de botón y otro que brilla, boca de grieta con dientes de
## cáscara; brazos y piernas de palillo con guantes y zapatitos.
static func _huevo() -> Dictionary:
	var key: String = "e6_huevo"
	if not MeshKit._toon_bear_cache.has(key):
		var shell := Color("#F6EEDC")
		var shell_d := Color("#E2D6BE")
		var yolk := Color("#FFB61E")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.24, 0), Vector3(0.3, 0.32, 0.28), shell, Vector3.ZERO, MeshKit.T_HARD, 24))
		# borde roto de la cáscara (dientes en zigzag) y la yema que asoma
		for q in 12:
			var a: float = q * TAU / 12.0
			tf.append(MeshKit.cone(Vector3(cos(a) * 0.27, 0.5, sin(a) * 0.25), 0.05, 0.08 + (q % 2) * 0.06, shell, Vector3(0, -rad_to_deg(a), 0), MeshKit.T_HARD))
		tf.append(_e(Vector3(0, 0.49, 0), Vector3(0.24, 0.06, 0.22), yolk, Vector3.ZERO, MeshKit.T_HARD, 16))
		# grietas oscuras
		for q in 5:
			tl.append(_p(_box(Vector3(0.012, 0.08, 0.01)), Vector3(-0.12 + q * 0.06, 0.3 - (q % 2) * 0.06, 0.27), Color("#6A5A4A"), Vector3.ONE, Vector3(0, 0, -35 if q % 2 == 0 else 35), MeshKit.T_MATTE))
		tl.append(_e(Vector3(0.15, 0.12, 0.24), Vector3(0.05, 0.04, 0.01), Color("#8E0E22"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# tapa de cáscara rota que hace de cabeza (con su borde en zigzag hacia abajo)
		h.append(_e(Vector3(0, 0.12, 0), Vector3(0.27, 0.2, 0.25), shell_d.lightened(0.3), Vector3.ZERO, MeshKit.T_HARD, 22))
		for q in 10:
			var a2: float = q * TAU / 10.0 + 0.3
			hf.append(MeshKit.cone(Vector3(cos(a2) * 0.24, -0.04, sin(a2) * 0.22), 0.045, 0.07 + (q % 2) * 0.05, shell, Vector3(180, -rad_to_deg(a2), 0), MeshKit.T_HARD))
		_eyes(h, hf, hl, Vector3(-0.1, 0.13, 0.22), Vector3(0.1, 0.13, 0.22), 0.055)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.014, 0.1), Vector3(s * 0.1, 0.22, 0.23), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.0, 0.2), Vector3(0.13, 0.035, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.01, 0.24, 0.2, 5, 0.05)
		var a3: Array = []
		var af: Array = []
		_glove_arm(a3, af, Color("#E2D6BE"), 0.3, 0.025)
		var l: Array = []
		_shoe_leg(l, Color("#E2D6BE"), Color("#D8243A"), 0.28, 0.03)
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["huevo"], 0.58, Vector3(0.3, 0.3, 0.0), 0.12, Vector3(0, -0.06, 0.0))


# ------------------------------------------------------------ zanahoria (cocina)

## Zanahoria zombi: cuerpo de zanahoria con anillos y raicillas, mordisco con la pulpa clara,
## penacho de hojas por pelo, cara con ojo de botón y ojo que brilla, boca de dientes torcidos;
## brazos y piernas de raíz.
static func _zanahoria() -> Dictionary:
	var key: String = "e6_zanahoria"
	if not MeshKit._toon_bear_cache.has(key):
		var orange := Color("#FF7A1A")
		var orange_d := Color("#D85E10")
		var leaf := Color("#4AAE3A")
		var root := Color("#C98A4A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_p(MeshKit.cylinder(0.22, 0.62, 20, 0.05), Vector3(0, 0.24, 0), orange, Vector3.ONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		for k in 5:
			tl.append(_p(MeshKit.cylinder(0.2 - k * 0.025, 0.012, 16), Vector3(0, 0.45 - k * 0.1, 0), orange_d, Vector3.ONE, Vector3(0, 0, (k % 2) * 6), MeshKit.T_MATTE))
		# mordisco con la pulpa clara
		tf.append(_e(Vector3(0.17, 0.32, 0.08), Vector3(0.08, 0.1, 0.08), Color("#FFC07A"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		for k in 3:
			tl.append(MeshKit.limb(Vector3(-0.12 + k * 0.1, 0.05 + k * 0.08, 0.13), Vector3(-0.2 + k * 0.1, 0.0 + k * 0.08, 0.17), 0.008, root, MeshKit.T_MATTE))
		GigantesNuevos._wound(tf, tl, Vector3(-0.1, 0.38, 0.2), Vector3(0, -20, 0), 6)
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.16, 0), Vector3(0.25, 0.24, 0.23), orange, Vector3.ZERO, MeshKit.T_HARD, 22))
		for k in 7:
			var a: float = -0.9 + k * 0.3
			hf.append(_e(Vector3(sin(a) * 0.1, 0.5 + cos(a) * 0.08, -0.02), Vector3(0.05, 0.2, 0.025), leaf.darkened(0.08 * (k % 2)), Vector3(0, 0, -rad_to_deg(a) * 0.8), MeshKit.T_CLOTH, 10))
		hf.append(_p(MeshKit.cylinder(0.06, 0.1, 10), Vector3(0, 0.38, 0), leaf.darkened(0.2), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		_eyes(h, hf, hl, Vector3(-0.09, 0.2, 0.2), Vector3(0.09, 0.2, 0.2), 0.05)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.013, 0.1), Vector3(s * 0.09, 0.28, 0.21), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.0, 0.14), Vector3(0.14, 0.05, 0.08), orange_d, Vector3.ZERO, -1, 12))
		jf.append(_e(Vector3(0, 0.02, 0.18), Vector3(0.11, 0.03, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._teeth(jf, 0.03, 0.21, 0.17, 5, 0.05)
		var a3: Array = []
		var af: Array = []
		a3.append(MeshKit.limb(Vector3.ZERO, Vector3(0.02, -0.28, 0.02), 0.025, root, MeshKit.T_MATTE))
		for k in 3:
			af.append(MeshKit.limb(Vector3(0.02, -0.28, 0.02), Vector3(-0.04 + k * 0.04, -0.36, 0.05), 0.012, root, MeshKit.T_MATTE))
		var l: Array = []
		l.append(MeshKit.limb(Vector3.ZERO, Vector3(0, -0.3, 0.02), 0.028, root, MeshKit.T_MATTE))
		l.append(_e(Vector3(0, -0.32, 0.05), Vector3(0.05, 0.025, 0.08), root.darkened(0.2), Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["zanahoria"], 0.58, Vector3(0.2, 0.36, 0.0), 0.09, Vector3(0, 0.02, 0.06))


# ------------------------------------------------------------ algodón de azúcar (feria)

## Algodón de azúcar zombi: nube rosa enorme de algodón (la cabeza) con un ojo de botón y otro que
## brilla y una boca de dientes de caramelo, sobre el cucurucho de papel a rayas (el cuerpo); brazos
## de jirones de algodón y patitas de palo. Va dejando hebras.
static func _algodon() -> Dictionary:
	var key: String = "e6_algodon"
	if not MeshKit._toon_bear_cache.has(key):
		var pink := Color("#FF9ACB")
		var pink_d := Color("#E86AA8")
		var paper := Color("#F6F4EC")
		var stripe := Color("#4AB8F0")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_p(MeshKit.cylinder(0.2, 0.56, 18, 0.04), Vector3(0, 0.22, 0), paper, Vector3.ONE, Vector3(180, 0, 0), MeshKit.T_MATTE))
		for k in 4:
			tf.append(_p(MeshKit.cylinder(0.205 - k * 0.04, 0.05, 18, 0.195 - k * 0.04), Vector3(0, 0.44 - k * 0.12, 0), stripe, Vector3.ONE, Vector3(180, 0, 0), MeshKit.T_MATTE))
		# algodón que rebosa por el borde del cucurucho
		for q in 8:
			var a: float = q * TAU / 8.0
			tf.append(_e(Vector3(cos(a) * 0.2, 0.52, sin(a) * 0.18), Vector3.ONE * 0.1, pink, Vector3.ZERO, MeshKit.T_COTTON, 12))
		tl.append(_e(Vector3(0.12, 0.25, 0.14), Vector3(0.04, 0.05, 0.01), Color("#8E0E22"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.26, 0), Vector3(0.36, 0.32, 0.32), pink, Vector3.ZERO, MeshKit.T_COTTON, 24))
		for q in 9:
			var a2: float = q * 2.39996
			var rr: float = 0.25 + 0.06 * sin(q * 1.7)
			hf.append(_e(Vector3(cos(a2) * rr, 0.26 + sin(q * 2.3) * 0.2, sin(a2) * rr * 0.8 - 0.04), Vector3.ONE * (0.13 + 0.03 * (q % 3)), pink if q % 3 else pink_d, Vector3.ZERO, MeshKit.T_COTTON, 12))
		# hueco oscuro alrededor de los ojos y la boca (algodón rasgado)
		hl.append(_e(Vector3(0, 0.3, 0.27), Vector3(0.22, 0.09, 0.05), Color("#5A1A3A"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		_eyes(h, hf, hl, Vector3(-0.1, 0.3, 0.3), Vector3(0.1, 0.3, 0.3), 0.06)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.02, 0.2), Vector3(0.17, 0.06, 0.08), pink_d, Vector3.ZERO, MeshKit.T_COTTON, 12))
		jf.append(_e(Vector3(0, 0.05, 0.24), Vector3(0.14, 0.04, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.05, 0.28, 0.24, 6, 0.06)
		var a3: Array = []
		var af: Array = []
		for k in 4:
			a3.append(_e(Vector3(sin(k * 1.4) * 0.02, -0.06 - k * 0.08, 0), Vector3.ONE * (0.07 - k * 0.008), pink, Vector3.ZERO, MeshKit.T_COTTON, 10))
		for k in 3:
			af.append(MeshKit.limb(Vector3(0, -0.32, 0.0), Vector3(-0.05 + k * 0.05, -0.42, 0.04), 0.014, pink_d, MeshKit.T_COTTON))
		var l: Array = []
		l.append(_p(MeshKit.cylinder(0.018, 0.3, 8), Vector3(0, -0.15, 0), Color("#F2E6C8"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		l.append(_e(Vector3(0, -0.3, 0.03), Vector3(0.045, 0.025, 0.06), pink_d, Vector3.ZERO, MeshKit.T_COTTON, 10))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["algodon"], 0.5, Vector3(0.24, 0.42, 0.0), 0.07, Vector3(0, 0.0, 0.04))


# ------------------------------------------------------------ murciélago (casa encantada)

## Murciélago de peluche zombi: cuerpo morado oscuro, orejas grandes, colmillos, ojo de botón y ojo
## rojo que brilla; las alas son los brazos (dedos huesudos con la membrana) y aletean; patitas
## con garras que cuelgan. Vuela: la pose lo sube del suelo.
static func _murcielago() -> Dictionary:
	var key: String = "e6_murcielago"
	if not MeshKit._toon_bear_cache.has(key):
		var fur := Color("#4A2E5E")
		var fur_d := Color("#2E1A3E")
		var wing := Color("#6E3A7E")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.18, 0), Vector3(0.2, 0.26, 0.18), fur, Vector3.ZERO, MeshKit.T_CLOTH, 20))
		tf.append(_e(Vector3(0, 0.15, 0.12), Vector3(0.13, 0.17, 0.08), Color("#8A6A9A"), Vector3.ZERO, MeshKit.T_CLOTH, 14))
		GigantesNuevos._wound(tf, tl, Vector3(0.08, 0.12, 0.17), Vector3(0, 20, 0), 6)
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.14, 0), Vector3(0.2, 0.18, 0.18), fur, Vector3.ZERO, MeshKit.T_CLOTH, 20))
		for s in [-1.0, 1.0]:
			h.append(_p(MeshKit.cylinder(0.08, 0.26, 10, 0.0), Vector3(s * 0.12, 0.36, -0.02), fur, Vector3(1, 1, 0.5), Vector3(0, 0, -s * 18), MeshKit.T_CLOTH))
			hf.append(_p(MeshKit.cylinder(0.05, 0.2, 10, 0.0), Vector3(s * 0.12, 0.35, 0.01), Color("#C88AB0"), Vector3(1, 1, 0.3), Vector3(0, 0, -s * 18), MeshKit.T_CLOTH))
		hf.append(_e(Vector3(0, 0.1, 0.16), Vector3(0.06, 0.045, 0.04), fur_d, Vector3.ZERO, MeshKit.T_CLOTH, 10))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.08, 0.18, 0.15), Vector3(0.08, 0.18, 0.15), 0.045)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.0, 0.12), Vector3(0.09, 0.03, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		for s2 in [-1.0, 1.0]:
			jf.append(MeshKit.cone(Vector3(s2 * 0.04, -0.02, 0.15), 0.014, 0.06, BONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		# ala: hueso del brazo y tres dedos con la membrana entre ellos (se abre hacia fuera, +X)
		var a3: Array = []
		var af: Array = []
		a3.append(MeshKit.limb(Vector3.ZERO, Vector3(0.22, -0.08, 0), 0.022, fur_d, MeshKit.T_HARD))
		for k in 3:
			var tip := Vector3(0.22 + 0.24 - k * 0.06, -0.08 - 0.08 - k * 0.12, -0.01)
			af.append(MeshKit.limb(Vector3(0.22, -0.08, 0), tip, 0.012, fur_d, MeshKit.T_HARD))
			var nxt := Vector3(0.22 + 0.24 - (k + 1) * 0.06, -0.08 - 0.08 - (k + 1) * 0.12, -0.01) if k < 2 else Vector3(0.04, -0.3, 0)
			a3.append(_e((Vector3(0.22, -0.08, 0) + tip + nxt) / 3.0, Vector3(maxf((tip - nxt).length() * 0.55, 0.06), 0.11, 0.012), wing, Vector3(0, 0, rad_to_deg(atan2(nxt.y - tip.y, nxt.x - tip.x))), MeshKit.T_CLOTH, 12))
		af.append(MeshKit.cone(Vector3(0.22, -0.06, 0), 0.015, 0.06, BONE, Vector3(0, 0, -30), MeshKit.T_HARD))
		var l: Array = []
		l.append(MeshKit.limb(Vector3.ZERO, Vector3(0, -0.16, 0), 0.02, fur_d, MeshKit.T_CLOTH))
		for k in 3:
			l.append(MeshKit.cone(Vector3(-0.02 + k * 0.02, -0.18, 0.02), 0.008, 0.05, BONE, Vector3(150, 0, 0), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["murcielago"], 0.42, Vector3(0.17, 0.3, 0.0), 0.07, Vector3(0, 0.08, 0.04))


# ------------------------------------------------------------ momia pequeña (casa encantada)

## Momia de trapo zombi: muñeco envuelto en vendas sucias con tiras sueltas, un ojo de botón y otro
## verde que brilla entre las vendas, boca rasgada con dientes, brazos rígidos por delante.
static func _momiita() -> Dictionary:
	var key: String = "e6_momiita"
	if not MeshKit._toon_bear_cache.has(key):
		var band := Color("#E8E0CC")
		var band_d := Color("#C9BC9C")
		var stain := Color("#A8884E")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.24, 0), Vector3(0.19, 0.27, 0.15), band, Vector3.ZERO, MeshKit.T_CLOTH, 20))
		for k in 6:
			var y: float = 0.04 + k * 0.08
			var rr: float = 0.19 * sqrt(maxf(0.05, 1.0 - pow((y - 0.24) / 0.3, 2)))
			tf.append(_e(Vector3(0, y, 0), Vector3(rr + 0.012, 0.022, rr * 0.8 + 0.012), band_d if k % 2 else band, Vector3(0, 0, -12 + (k % 3) * 10), MeshKit.T_CLOTH, 16))
		tl.append(_e(Vector3(0.08, 0.3, 0.15), Vector3(0.04, 0.03, 0.01), stain, Vector3.ZERO, MeshKit.T_MATTE, 8))
		tf.append(_p(_box(Vector3(0.05, 0.3, 0.01)), Vector3(0.14, 0.02, 0.1), band, Vector3.ONE, Vector3(10, 30, 12), MeshKit.T_CLOTH))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.15, 0), Vector3(0.17, 0.18, 0.16), band, Vector3.ZERO, MeshKit.T_CLOTH, 20))
		for k in 4:
			hf.append(_e(Vector3(0, 0.03 + k * 0.08, 0), Vector3(0.18 - absf(k - 1.5) * 0.02, 0.02, 0.17 - absf(k - 1.5) * 0.02), band_d if k % 2 else band, Vector3(0, 0, -15 + k * 10), MeshKit.T_CLOTH, 16))
		hf.append(_p(_box(Vector3(0.04, 0.22, 0.01)), Vector3(-0.15, 0.2, -0.08), band_d, Vector3.ONE, Vector3(0, 0, 30), MeshKit.T_CLOTH))
		hl.append(_e(Vector3(0, 0.18, 0.13), Vector3(0.13, 0.04, 0.04), Color("#2A1A22"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.06, 0.18, 0.15), Vector3(0.06, 0.18, 0.15), 0.035)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.0, 0.11), Vector3(0.08, 0.03, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._teeth(jf, 0.01, 0.14, 0.12, 5, 0.04)
		var a3: Array = []
		var af: Array = []
		a3.append(_p(MeshKit.capsule(0.05, 0.34), Vector3(0, -0.16, 0), band, Vector3.ONE, Vector3.ZERO, MeshKit.T_CLOTH))
		for k in 3:
			af.append(_e(Vector3(0, -0.06 - k * 0.09, 0), Vector3(0.056, 0.016, 0.056), band_d, Vector3(0, 0, 15 - k * 12), MeshKit.T_CLOTH, 10))
		af.append(_p(_box(Vector3(0.035, 0.2, 0.008)), Vector3(0.03, -0.38, 0.03), band, Vector3.ONE, Vector3(0, 0, 12), MeshKit.T_CLOTH))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.06, 0.4), Vector3(0, -0.2, 0), band, Vector3.ONE, Vector3.ZERO, MeshKit.T_CLOTH))
		l.append(_e(Vector3(0, -0.4, 0.04), Vector3(0.06, 0.03, 0.08), band_d, Vector3.ZERO, MeshKit.T_CLOTH, 10))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["momiita"], 0.52, Vector3(0.21, 0.42, 0.0), 0.09, Vector3(0, 0.02, 0.06))


# ------------------------------------------------------------ juguete a medio montar (fábrica)

## Juguete a medio montar zombi: cuerpo de robot de hojalata sin tapa (se ven el muelle y los
## engranajes), cabeza de muñeca de plástico sin pelo con un ojo de botón y otro que brilla y el
## tornillo de la nuca; el brazo izquierdo es de muñeca y el derecho, un muelle con una pinza; una
## pierna de robot y la otra una rueda.
static func _juguete() -> Dictionary:
	var key: String = "e6_juguete"
	if not MeshKit._toon_bear_cache.has(key):
		var tin := Color("#7AA8D8")
		var tin_d := Color("#4A6A9A")
		var skin := Color("#F2C8B0")
		var chrome := Color("#DCE3EC")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_p(_box(Vector3(0.36, 0.42, 0.26)), Vector3(0, 0.24, 0), tin, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# hueco del pecho sin tapa: fondo oscuro, engranaje y muelle
		tf.append(_p(_box(Vector3(0.24, 0.24, 0.02)), Vector3(0, 0.26, 0.125), Color("#1E1E24"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		tl.append(_p(MeshKit.cylinder(0.07, 0.02, 12), Vector3(-0.04, 0.3, 0.14), Color("#E2B44C"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		for k in 6:
			var a: float = k * TAU / 6.0
			tl.append(_p(_box(Vector3(0.03, 0.03, 0.02)), Vector3(-0.04 + cos(a) * 0.08, 0.3 + sin(a) * 0.08, 0.14), Color("#E2B44C"), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)), MeshKit.T_HARD))
		for k in 5:
			tl.append(_p(MeshKit.cylinder(0.035, 0.012, 10), Vector3(0.07, 0.17 + k * 0.035, 0.14), chrome, Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		# tornillos de las esquinas, uno suelto, y una pegatina de control rota
		for sx in [-1.0, 1.0]:
			for sy in [0.08, 0.42]:
				tf.append(_e(Vector3(sx * 0.15, sy, 0.13), Vector3.ONE * 0.015, chrome, Vector3.ZERO, MeshKit.T_HARD, 8))
		tf.append(_p(_box(Vector3(0.08, 0.05, 0.01)), Vector3(0.1, 0.06, 0.13), Color("#3FBF5F"), Vector3.ONE, Vector3(0, 0, 15), MeshKit.T_MATTE))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# cabeza de muñeca calva de plástico, con marca del molde y tornillo detrás
		h.append(_e(Vector3(0, 0.16, 0), Vector3(0.16, 0.17, 0.15), skin, Vector3.ZERO, MeshKit.T_HARD, 20))
		hf.append(_p(MeshKit.cylinder(0.04, 0.05, 10), Vector3(0, -0.02, 0), tin_d, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.03, 0.06, 6), Vector3(0, 0.16, -0.16), chrome, Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		hl.append(_p(_box(Vector3(0.008, 0.3, 0.008)), Vector3(0, 0.18, 0.0), Color("#D8A890"), Vector3(1, 1, 18), Vector3.ZERO, MeshKit.T_MATTE))
		hf.append(_e(Vector3(-0.1, 0.14, 0.1), Vector3(0.04, 0.03, 0.02), Color("#FF8A9A"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.06, 0.18, 0.13), Vector3(0.06, 0.18, 0.13), 0.04)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, 0.0, 0.1), Vector3(0.07, 0.025, 0.05), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._teeth(jf, 0.01, 0.13, 0.11, 5, 0.035)
		# brazo de muñeca (izquierdo) y muelle con pinza (derecho)
		var a3: Array = []
		var af: Array = []
		a3.append(_p(MeshKit.capsule(0.035, 0.3), Vector3(0, -0.14, 0), skin, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		a3.append(_e(Vector3(0, -0.3, 0.01), Vector3(0.04, 0.04, 0.035), skin, Vector3.ZERO, MeshKit.T_HARD, 10))
		var ar: Array = []
		var arf: Array = []
		for k in 9:
			ar.append(_p(MeshKit.cylinder(0.035, 0.012, 10), Vector3(sin(k * 1.2) * 0.005, -0.03 - k * 0.032, 0), chrome, Vector3.ONE, Vector3(0, 0, (k % 2) * 8 - 4), MeshKit.T_HARD))
		for s in [-1.0, 1.0]:
			arf.append(MeshKit.cone(Vector3(s * 0.02, -0.34, 0.0), 0.014, 0.08, Color("#E8344E"), Vector3(180, 0, s * 18), MeshKit.T_HARD))
		var l: Array = []
		l.append(_p(_box(Vector3(0.09, 0.3, 0.09)), Vector3(0, -0.16, 0), tin_d, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		l.append(_p(_box(Vector3(0.12, 0.05, 0.16)), Vector3(0, -0.36, 0.03), Color("#2E3038"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		var lr: Array = []
		lr.append(_p(_box(Vector3(0.05, 0.22, 0.05)), Vector3(0, -0.12, 0), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		lr.append(_p(MeshKit.cylinder(0.08, 0.05, 16), Vector3(0, -0.3, 0), Color("#1E1E24"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		lr.append(_p(MeshKit.cylinder(0.04, 0.055, 12), Vector3(0, -0.3, 0), Color("#E8344E"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "arm_r": [ar, arf], "leg": [l, []], "leg_r": [lr, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["juguete_roto"], 0.48, Vector3(0.21, 0.4, 0.0), 0.1, Vector3(0, 0.02, 0.06))


# ------------------------------------------------------------ poses

static func _base(rig_d: Dictionary, hip_y: float) -> void:
	var hip: Node3D = rig_d["hip"]
	hip.position = Vector3(0, hip_y, 0)
	hip.rotation = Vector3.ZERO
	(rig_d["neck"] as Node3D).rotation = Vector3.ZERO
	(rig_d["jaw"] as Node3D).rotation = Vector3.ZERO
	for a in rig_d["arms"]:
		(a as Node3D).rotation = Vector3.ZERO
	for l in rig_d["legs"]:
		(l as Node3D).rotation = Vector3.ZERO


static func pose(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	var hy: float = HIP.get(kind, 0.4)
	_base(rig_d, hy)
	var hip: Node3D = rig_d["hip"]
	var legs: Array = rig_d["legs"]
	var arms: Array = rig_d["arms"]
	var neck: Node3D = rig_d["neck"]
	var jaw: Node3D = rig_d["jaw"]
	var w: float = TAU * u
	if anim != "walk":
		if kind == "murcielago":
			# cae dando vueltas con las alas plegadas
			var e: float = ease(u, 0.5)
			hip.position.y = lerp(hy + 0.5, 0.12, e)
			hip.rotation = Vector3(0.5 * e, 0.0, 1.4 * e)
			for i in 2:
				(arms[i] as Node3D).rotation = Vector3(0, 0, (-1.0 if i == 0 else 1.0) * lerp(0.2, -1.1, e))
			jaw.rotation.x = 0.4 * e
		else:
			ToonPoses._collapse(rig_d, u, hy)
		return
	match kind:
		"huevo":
			# anadeo de lado a lado, la tapa de la cabeza se levanta y cae (chasquea)
			(legs[0] as Node3D).rotation.x = sin(w) * 0.6
			(legs[1] as Node3D).rotation.x = -sin(w) * 0.6
			hip.position.y = hy + absf(sin(w)) * 0.04
			hip.rotation = Vector3(0.05, 0.0, sin(w) * 0.22)
			(arms[0] as Node3D).rotation = Vector3(-1.3 + sin(w) * 0.3, 0.0, -0.3)
			(arms[1] as Node3D).rotation = Vector3(-1.3 - sin(w) * 0.3, 0.0, 0.3)
			neck.position.y = 0.58 + 0.06 * maxf(sin(w * 2.0), 0.0)
			neck.rotation = Vector3(-0.15 * maxf(sin(w * 2.0), 0.0), 0.0, -sin(w) * 0.15)
			jaw.rotation.x = 0.25 + 0.2 * absf(sin(w * 2.0))
		"zanahoria":
			# zancadas de raíz arrastrando, tronco inclinado y hojas que se mueven
			var st: float = sin(w) * 0.5
			(legs[0] as Node3D).rotation.x = st
			(legs[1] as Node3D).rotation.x = -st
			hip.position.y = hy + absf(cos(w)) * 0.025
			hip.rotation = Vector3(0.2, sin(w) * 0.1, sin(w) * 0.06)
			(arms[0] as Node3D).rotation = Vector3(-1.5 + sin(w + 1.0) * 0.2, 0.0, -0.2)
			(arms[1] as Node3D).rotation = Vector3(-1.5 - sin(w + 1.0) * 0.2, 0.0, 0.2)
			neck.rotation = Vector3(-0.1, sin(w) * 0.12, sin(w * 2.0) * 0.1)
			jaw.rotation.x = 0.15 + 0.25 * absf(sin(w * 2.0))
		"algodon":
			# flota a saltitos, la nube se balancea y los jirones se agitan
			(legs[0] as Node3D).rotation.x = sin(w) * 0.5
			(legs[1] as Node3D).rotation.x = -sin(w) * 0.5
			hip.position.y = hy + absf(sin(w)) * 0.08
			hip.rotation = Vector3(0.08, 0.0, sin(w) * 0.1)
			(arms[0] as Node3D).rotation = Vector3(-1.2 + sin(w * 2.0) * 0.35, 0.0, -0.35)
			(arms[1] as Node3D).rotation = Vector3(-1.2 - sin(w * 2.0) * 0.35, 0.0, 0.35)
			neck.rotation = Vector3(0.0, sin(w) * 0.15, -sin(w) * 0.12)
			jaw.rotation.x = 0.2 + 0.3 * absf(sin(w * 2.0))
		"murcielago":
			# vuela: sube del suelo, aletea dos veces por ciclo y las patas cuelgan
			var flap: float = sin(w * 2.0)
			hip.position.y = hy + 0.5 + sin(w * 2.0 + 1.2) * 0.06
			hip.rotation = Vector3(0.25, 0.0, sin(w) * 0.1)
			(arms[0] as Node3D).rotation = Vector3(-0.2, 0.0, 0.1 + flap * 0.9)
			(arms[1] as Node3D).rotation = Vector3(-0.2, 0.0, -0.1 - flap * 0.9)
			(legs[0] as Node3D).rotation.x = 0.4 + sin(w) * 0.1
			(legs[1] as Node3D).rotation.x = 0.4 - sin(w) * 0.1
			neck.rotation = Vector3(-0.2, sin(w) * 0.1, 0.0)
			jaw.rotation.x = 0.3 + 0.2 * absf(sin(w * 2.0))
		"momiita":
			# andar rígido arrastrando un pie, brazos estirados por delante
			var st2: float = sin(w) * 0.35
			(legs[0] as Node3D).rotation.x = st2
			(legs[1] as Node3D).rotation.x = -st2 * 0.6
			hip.position.y = hy + absf(sin(w)) * 0.02
			hip.rotation = Vector3(0.05, sin(w) * 0.12, sin(w) * 0.08)
			(arms[0] as Node3D).rotation = Vector3(-1.55 + sin(w) * 0.06, 0.0, -0.08)
			(arms[1] as Node3D).rotation = Vector3(-1.55 - sin(w) * 0.06, 0.0, 0.08)
			neck.rotation = Vector3(0.05, 0.0, 0.25 + sin(w) * 0.05)
			jaw.rotation.x = 0.2 + 0.15 * absf(sin(w))
		"juguete_roto":
			# cojea: la pierna de robot a zancadas y la rueda rodando; el muelle rebota
			(legs[0] as Node3D).rotation.x = sin(w) * 0.55
			(legs[1] as Node3D).rotation.x = -sin(w) * 0.2
			hip.position.y = hy + maxf(sin(w), 0.0) * 0.05
			hip.rotation = Vector3(0.08, sin(w) * 0.1, -0.12 + sin(w) * 0.1)
			(arms[0] as Node3D).rotation = Vector3(-1.4 + sin(w) * 0.25, 0.0, -0.2)
			(arms[1] as Node3D).rotation = Vector3(-1.0 + sin(w * 3.0) * 0.4, 0.0, 0.35)
			# la cabeza mal enroscada gira a tirones
			var snap: float = floorf(u * 4.0) / 4.0
			neck.rotation = Vector3(0.1, sin(snap * TAU) * 0.5, 0.2)
			jaw.rotation.x = 0.1 + 0.3 * absf(sin(w * 3.0))
