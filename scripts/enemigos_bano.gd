extends RefCounted
## Enemigos pequeños del baño (7 dic 2026): patitos de goma zombis y tubos de pasta de dientes
## zombis. Formato común de scripts/locales.gd (KINDS, rig, pose); se apunta en Locales.MODULES y
## se hornea con tools/toon/bake3d.gd. Juguetes zombis de dibujos animados en 3D, piezas con contorno
## de tinta, ojo de botón cosido y otro que brilla, como los gigantes (GigantesNuevos).

const KINDS := {
	"patito": {"theme": "bano", "name": "PATITO GIGANTE", "shout": "¡PATITOS ZOMBIS!",
		"frame": [304, 320, -0.12, 1.3], "height": 1.25, "sound": "", "speed": 1.15, "brute": 5.4},
	"pasta": {"theme": "bano", "name": "PASTA DE DIENTES GIGANTE", "shout": "¡PASTA DE DIENTES ZOMBI!",
		"frame": [256, 384, -0.12, 1.8], "height": 1.6, "sound": "", "speed": 0.95, "brute": 5.0},
}

const THREAD := Color("#2A1A22")
const MOUTH := Color("#4A0A14")
const GLOVE := Color("#F6F4EC")
const DUCK := Color("#FFD21E")
const BEAK := Color("#FF7A1A")

## Altura de la cadera de cada tipo (la pose la necesita)
const HIP := {"patito": 0.26, "pasta": 0.36}


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 18) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


static func _box(sz: Vector3) -> BoxMesh:
	return MeshKit.box(sz)


static func rig(kind: String) -> Dictionary:
	match kind:
		"patito":
			return _patito()
		"pasta":
			return _pasta()
	return {}


# ------------------------------------------------------------ patito de goma

## Patito de goma zombi: cuerpo amarillo de goma con un mordisco y relleno de espuma, cola
## levantada, cabeza redonda con un ojo de botón cosido y otro que brilla, pico naranja que se abre
## con dientes y alas cortas a los lados; patas palmeadas naranjas.
static func _patito() -> Dictionary:
	var key: String = "eb_patito"
	if not MeshKit._toon_bear_cache.has(key):
		var duck_d := Color("#E8B000")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.2, -0.02), Vector3(0.32, 0.24, 0.36), DUCK, Vector3.ZERO, MeshKit.T_HARD, 22))
		t.append(_e(Vector3(0, 0.32, -0.32), Vector3(0.14, 0.16, 0.1), DUCK, Vector3(-40, 0, 0), MeshKit.T_HARD, 12))
		# mordisco con espuma blanca y un churrete de agua sucia
		tf.append(_e(Vector3(0.22, 0.24, 0.16), Vector3(0.1, 0.08, 0.06), Color("#F4F0E6"), Vector3(0, 40, 0), MeshKit.T_COTTON, 12))
		tl.append(_e(Vector3(-0.18, 0.1, 0.26), Vector3(0.06, 0.04, 0.015), Color("#7A8A3A"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.14, 0.02), Vector3(0.2, 0.19, 0.19), DUCK, Vector3.ZERO, MeshKit.T_HARD, 20))
		# Gorra de marinero ladeada: corona de lona, cinta azul y bordado frontal.
		var navy := Color("#203C59")
		var brass := Color("#EBB956")
		h.append(_e(Vector3(-0.027, 0.337, -0.013), Vector3(0.168, 0.069, 0.141), GLOVE, Vector3(0, 0, 9), MeshKit.T_CLOTH, 28))
		hf.append(_e(Vector3(-0.023, 0.313, 0.006), Vector3(0.157, 0.036, 0.14), navy, Vector3(0, 0, 9), MeshKit.T_CLOTH, 24))
		hf.append(_e(Vector3(-0.016, 0.306, 0.097), Vector3(0.14, 0.016, 0.093), navy, Vector3(8, 0, 9), MeshKit.T_HARD, 24))
		var badge := Vector3(-0.025, 0.326, 0.142)
		hl.append(MeshKit.limb(badge + Vector3.UP * 0.023, badge - Vector3.UP * 0.016, 0.005, brass, MeshKit.T_HARD))
		for side in [-1.0, 1.0]:
			hl.append(MeshKit.limb(badge - Vector3.UP * 0.016, badge + Vector3(side * 0.022, -0.002, 0), 0.005, brass, MeshKit.T_HARD))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.08, 0.18, 0.17), Vector3(0.08, 0.18, 0.17), 0.045)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.012, 0.08), Vector3(s * 0.08, 0.25, 0.18), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		# pico de arriba (con la cabeza)
		h.append(_e(Vector3(0, 0.1, 0.23), Vector3(0.15, 0.045, 0.13), BEAK, Vector3.ZERO, MeshKit.T_HARD, 12))
		for side in [-1.0, 1.0]:
			hl.append(_e(Vector3(side * 0.054, 0.14, 0.244), Vector3(0.012, 0.005, 0.019), Color("#934424"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		var j: Array = []
		var jf: Array = []
		# pico de abajo (la mandíbula) con dientes
		j.append(_e(Vector3(0, -0.01, 0.21), Vector3(0.14, 0.04, 0.12), BEAK.darkened(0.15), Vector3.ZERO, MeshKit.T_HARD, 12))
		jf.append(_e(Vector3(0, 0.015, 0.19), Vector3(0.1, 0.02, 0.08), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._teeth(jf, 0.02, 0.3, 0.22, 7, 0.06)
		# alas (los brazos): cortas, de goma
		var a: Array = []
		var af: Array = []
		a.append(_e(Vector3(0, -0.1, 0.0), Vector3(0.05, 0.13, 0.1), DUCK, Vector3(0, 0, 8), MeshKit.T_HARD, 12))
		af.append(_e(Vector3(0, -0.2, 0.02), Vector3(0.04, 0.04, 0.07), duck_d, Vector3.ZERO, MeshKit.T_HARD, 8))
		# patas palmeadas
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.025, 0.24), Vector3(0, -0.11, 0), BEAK))
		l.append(_e(Vector3(0, -0.23, 0.06), Vector3(0.08, 0.02, 0.1), BEAK, Vector3.ZERO, MeshKit.T_HARD, 10))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["patito"], 0.3, Vector3(0.3, 0.24, 0.0), 0.12, Vector3(0, 0.07, 0.02))


# ------------------------------------------------------------ tubo de pasta de dientes

## Tubo de pasta de dientes zombi: tubo blanco con franjas azul y roja, estrujado y doblado por
## abajo; el tapón es la cabeza (con un ojo de botón y otro que brilla) y por la boca le rebosa la
## pasta a rayas como baba. Brazos finos con guantes y zapatillas.
static func _pasta() -> Dictionary:
	var key: String = "eb_pasta"
	if not MeshKit._toon_bear_cache.has(key):
		var tube := Color("#F6F6F2")
		var blue := Color("#2F6ED8")
		var red := Color("#E2242F")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		# tubo: más ancho y aplastado abajo (el pliegue), estrecho arriba
		t.append(_p(MeshKit.cylinder(0.25, 0.62, 18, 0.15), Vector3(0, 0.36, 0), tube, Vector3(1.0, 1.0, 0.6), Vector3.ZERO, MeshKit.T_HARD))
		t.append(_p(_box(Vector3(0.5, 0.08, 0.06)), Vector3(0, 0.03, 0), tube.darkened(0.08), Vector3.ONE, Vector3(0, 0, 0), MeshKit.T_HARD))
		for q in 3:
			tl.append(_p(_box(Vector3(0.46, 0.012, 0.01)), Vector3(0, 0.035 + (q - 1) * 0.02, 0.035), Color("#B4B4AE"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		tf.append(_p(_box(Vector3(0.34, 0.1, 0.02)), Vector3(0, 0.3, 0.13), blue, Vector3.ONE, Vector3(-4, 0, 0), MeshKit.T_MATTE))
		tf.append(_p(_box(Vector3(0.28, 0.05, 0.02)), Vector3(0, 0.42, 0.115), red, Vector3.ONE, Vector3(-4, 0, 0), MeshKit.T_MATTE))
		# Sello impreso, legible aun cuando el tubo se agacha para embestir.
		var seal := Vector3(0, 0.307, 0.149)
		tf.append(_e(seal, Vector3(0.092, 0.085, 0.013), Color("#114976"), Vector3.ZERO, MeshKit.T_MATTE, 24))
		for side in [-1.0, 1.0]:
			tf.append(_e(seal + Vector3(side * 0.021, 0.018, 0.015), Vector3(0.034, 0.031, 0.006), GLOVE, Vector3.ZERO, MeshKit.T_HARD, 18))
			tf.append(_e(seal + Vector3(side * 0.024, -0.013, 0.017), Vector3(0.018, 0.036, 0.005), GLOVE, Vector3(0, 0, side * -12), MeshKit.T_HARD, 16))
		# estrujones (pliegues oscuros) y una raja con pasta asomando
		for q in 3:
			tl.append(_p(_box(Vector3(0.16, 0.012, 0.01)), Vector3(-0.08 + q * 0.08, 0.18 + q * 0.03, 0.11), Color("#A8A8A2"), Vector3.ONE, Vector3(0, 0, -25 + q * 25), MeshKit.T_MATTE))
		tf.append(_e(Vector3(0.1, 0.5, 0.08), Vector3(0.04, 0.03, 0.02), Color("#7FD8F0"), Vector3.ZERO, MeshKit.T_HARD, 8))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# tapón (la cabeza): cilindro azul con estrías
		h.append(_p(MeshKit.cylinder(0.15, 0.26, 18), Vector3(0, 0.15, 0), blue, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		h.append(_p(MeshKit.cylinder(0.155, 0.04, 18), Vector3(0, 0.29, 0), blue.lightened(0.15), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for q in 8:
			var b: float = q * TAU / 8.0
			hl.append(_p(_box(Vector3(0.012, 0.22, 0.012)), Vector3(cos(b) * 0.152, 0.15, sin(b) * 0.152), blue.darkened(0.3), Vector3.ONE, Vector3(0, -rad_to_deg(b), 0), MeshKit.T_MATTE))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.065, 0.18, 0.14), Vector3(0.065, 0.18, 0.14), 0.045)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.012, 0.08), Vector3(s * 0.065, 0.25, 0.15), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		# boca: la pasta a rayas que rebosa y chorrea como baba
		j.append(_e(Vector3(0, 0.0, 0.13), Vector3(0.09, 0.03, 0.04), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._teeth(jf, 0.0, 0.16, 0.13, 5, 0.035)
		for q in 3:
			var x: float = -0.05 + q * 0.05
			jf.append(_e(Vector3(x, -0.05 - (q % 2) * 0.03, 0.15), Vector3(0.025, 0.06 + (q % 2) * 0.03, 0.025), [Color("#F6F6F2"), Color("#E2242F"), Color("#7FD8F0")][q], Vector3.ZERO, MeshKit.T_HARD, 8))
		var a: Array = []
		var af: Array = []
		a.append(_p(MeshKit.capsule(0.022, 0.28), Vector3(0, -0.13, 0), tube.darkened(0.05)))
		a.append(_e(Vector3(0, -0.28, 0.02), Vector3(0.04, 0.035, 0.03), GLOVE, Vector3.ZERO, -1, 12))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.02 + k * 0.02, -0.3, 0.015), Vector3(-0.025 + k * 0.025, -0.34, 0.025), 0.01, GLOVE))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.028, 0.34), Vector3(0, -0.16, 0), tube.darkened(0.05)))
		l.append(_e(Vector3(0, -0.33, 0.04), Vector3(0.05, 0.03, 0.08), red, Vector3.ZERO, MeshKit.T_HARD, 12))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], HIP["pasta"], 0.68, Vector3(0.2, 0.5, 0.0), 0.09, Vector3(0, 0.06, 0.02))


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
		ToonPoses._collapse(rig_d, u, hy)
		return
	match kind:
		"patito":
			# anadea a saltitos de lado a lado, aletea y el pico chasquea
			(legs[0] as Node3D).rotation.x = sin(w) * 0.7
			(legs[1] as Node3D).rotation.x = -sin(w) * 0.7
			hip.position.y = hy + absf(sin(w)) * 0.05
			hip.rotation = Vector3(0.08, 0.0, sin(w) * 0.25)
			(arms[0] as Node3D).rotation = Vector3(0.0, 0.0, -0.3 - absf(sin(w * 2.0)) * 0.7)
			(arms[1] as Node3D).rotation = Vector3(0.0, 0.0, 0.3 + absf(sin(w * 2.0)) * 0.7)
			neck.rotation = Vector3(0.1 + 0.1 * sin(w * 2.0), 0.0, -sin(w) * 0.2)
			jaw.rotation.x = 0.2 + 0.35 * absf(sin(w * 2.0))
		"pasta":
			# se arrastra estrujándose: el tubo se dobla adelante y atrás y la pasta gotea
			var st: float = sin(w) * 0.5
			(legs[0] as Node3D).rotation.x = st
			(legs[1] as Node3D).rotation.x = -st
			hip.position.y = hy + absf(cos(w)) * 0.03
			hip.rotation = Vector3(0.15 + sin(w * 2.0) * 0.08, sin(w) * 0.1, sin(w) * 0.06)
			(arms[0] as Node3D).rotation = Vector3(-1.4 + sin(w + 1.0) * 0.3, 0.0, -0.25)
			(arms[1] as Node3D).rotation = Vector3(-1.4 - sin(w + 1.0) * 0.3, 0.0, 0.25)
			neck.rotation = Vector3(-0.1, sin(w) * 0.15, sin(w * 2.0) * 0.12)
			jaw.rotation.x = 0.2 + 0.3 * absf(sin(w * 2.0))
