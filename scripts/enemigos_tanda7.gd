extends RefCounted
## Enemigos pequeños propios de los rincones de la tanda 7 (6 dic 2026): esqueletos y fantasmas en
## el castillo, piratas y loros en el barco, crías de dinosaurio en el volcán y duendes en el Polo
## Norte. Juguetes zombis de dibujos animados en 3D como la muñeca y la enfermera (MeshKit, contorno
## de tinta) que se hornean en hojas de sprites (tools/toon/bake3d.gd). Formato común de
## scripts/locales.gd (KINDS, rig, pose); se apunta en Locales.MODULES.

const KINDS := {
	"esqueleto": {"theme": "castillo", "name": "ESQUELETO GIGANTE", "shout": "¡ESQUELETOS!",
		"frame": [288, 384, -0.16, 1.9], "height": 1.6, "sound": "esqueletos", "speed": 1.05, "brute": 5.2},
	"fantasma": {"theme": "castillo", "name": "FANTASMA GIGANTE", "shout": "¡FANTASMAS!",
		"frame": [304, 384, -0.16, 1.95], "height": 1.65, "sound": "fantasmas", "speed": 1.15, "brute": 5.0},
	"pirata": {"theme": "barco", "name": "PIRATA GIGANTE", "shout": "¡AL ABORDAJE!",
		"frame": [304, 384, -0.16, 1.95], "height": 1.65, "sound": "piratas", "speed": 1.0, "brute": 5.2},
	"loro": {"theme": "barco", "name": "LORO GIGANTE", "shout": "¡LOROS ZOMBIS!",
		"frame": [304, 384, -0.16, 1.7], "height": 1.45, "sound": "loros", "speed": 1.25, "brute": 5.4},
	"cria_dino": {"theme": "volcan", "name": "DINOSAURIO GIGANTE", "shout": "¡CRÍAS DE DINOSAURIO!",
		"frame": [320, 384, -0.16, 1.75], "height": 1.5, "sound": "crias", "speed": 1.2, "brute": 5.4},
	"duende": {"theme": "polo", "name": "DUENDE GIGANTE", "shout": "¡DUENDES ZOMBIS!",
		"frame": [272, 384, -0.16, 2.0], "height": 1.6, "sound": "duendes", "speed": 1.15, "brute": 5.2},
}

const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")
const BONE := Color("#F2EAD2")
const STUFF := Color("#FFD23F")

static var _cache: Dictionary = {}


static func rig(kind: String) -> Dictionary:
	match kind:
		"esqueleto":
			return _skeleton()
		"fantasma":
			return _ghost()
		"pirata":
			return _pirate()
		"loro":
			return _parrot()
		"cria_dino":
			return _baby_dino()
		"duende":
			return _elf()
	return {}


static func pose(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	match kind:
		"fantasma":
			_pose_ghost(rig_d, anim, u)
		"loro":
			_pose_parrot(rig_d, anim, u)
		"cria_dino":
			_pose_dino(rig_d, anim, u)
		_:
			_pose_walker(rig_d, kind, anim, u)


static func _e(p: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, k: int = -1, segs: int = 18) -> Dictionary:
	return MeshKit.ellip(p, r, c, rot, k, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, k: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, k)


static func _l(a: Vector3, b: Vector3, r: float, c: Color, k: int = -1) -> Dictionary:
	return MeshKit.limb(a, b, r, c, k)


## Ojo de botón cosido con una X (izquierda) y ojo que brilla (derecha), en la cara que mira a +Z
static func _eyes(h: Array, hf: Array, hl: Array, l_at: Vector3, r_at: Vector3, s: float, glow: Color = Color("#FF2A2A")) -> void:
	hl.append(_p(MeshKit.cylinder(s * 0.9, s * 0.3, 14), l_at, INK2, Vector3.ONE, Vector3(80, 0, 0), MeshKit.T_HARD))
	for s2 in [-1.0, 1.0]:
		hl.append(_p(MeshKit.box(Vector3(s * 1.4, s * 0.18, s * 0.18)), l_at + Vector3(0, 0, s * 0.2), Color("#E8E0D0"), Vector3.ONE, Vector3(0, 0, 45 * s2), MeshKit.T_MATTE))
	h.append(_e(r_at, Vector3(s * 1.1, s * 1.05, s * 0.55), Color("#F4F0E6"), Vector3.ZERO, MeshKit.T_HARD, 14))
	hf.append(_e(r_at + Vector3(0, 0, s * 0.45), Vector3(s * 0.45, s * 0.5, s * 0.2), glow, Vector3.ZERO, MeshKit.T_GLOW, 10))
	hf.append(_e(r_at + Vector3(-s * 0.2, s * 0.25, s * 0.55), Vector3(s * 0.14, s * 0.14, s * 0.06), Color("#FFFFFF"), Vector3.ZERO, MeshKit.T_GLOW, 6))


## Boca abierta con dientes en fila
static func _mouth(jf: Array, y: float, z: float, w: float, n: int, tooth: float = 0.04, inside: Color = Color("#4A0A14")) -> void:
	jf.append(_e(Vector3(0, y, z - 0.03), Vector3(w * 0.55, 0.03, 0.05), inside, Vector3.ZERO, MeshKit.T_MATTE, 12))
	for k in n:
		var x: float = -w * 0.5 + k * w / float(n - 1)
		jf.append(MeshKit.cone(Vector3(x, y + 0.01, z - absf(x) * 0.4), 0.012, tooth * (1.3 if k % 3 == 0 else 1.0), BONE, Vector3.ZERO, MeshKit.T_HARD))


## Herida con relleno amarillo saliendo
static func _wound(tf: Array, tl: Array, at: Vector3, rot: Vector3, s: float = 0.6) -> void:
	tl.append(_e(at, Vector3(0.07, 0.05, 0.02) * s / 0.6, Color("#3A0712"), rot, MeshKit.T_MATTE, 12))
	for k in 6:
		var b: float = float(k) * 2.4
		var rr: float = (0.012 + 0.035 * sqrt(float(k) / 6.0)) * s / 0.6
		tf.append(_e(at + Vector3(cos(b) * rr, sin(b) * rr, 0.02), Vector3.ONE * (0.028 - 0.01 * float(k) / 6.0) * s / 0.6, STUFF, Vector3.ZERO, -1, 8))


static func _pack(key: String, parts: Dictionary, hip_y: float, neck_y: float, sh: Vector3, leg_x: float, jaw: Vector3) -> Dictionary:
	if not _cache.has(key):
		var line := MeshKit.toon_mat(0.022)
		var fine := MeshKit.toon_mat(0.012)
		var flat := MeshKit.toon_mat(0.0)
		var out: Dictionary = {}
		for k in parts:
			var g: Array = parts[k]
			var groups: Array = []
			if not (g[0] as Array).is_empty():
				groups.append([g[0], MeshKit.T_CLOTH, line])
			if g.size() > 1 and not (g[1] as Array).is_empty():
				groups.append([g[1], MeshKit.T_CLOTH, fine])
			if g.size() > 2 and not (g[2] as Array).is_empty():
				groups.append([g[2], MeshKit.T_MATTE, flat])
			out[k] = MeshKit.merge(groups)
		_cache[key] = out
	var r: Dictionary = MeshKit._rig_from(_cache[key], hip_y, neck_y, sh, leg_x, jaw)
	r["hip_y"] = hip_y
	return r


# ------------------------------------------------------------ esqueleto (castillo)

## Esqueleto de osito: calavera redonda de peluche con orejas de hueso, un ojo de botón con X y
## otro que brilla en la cuenca, costillas, columna, pelvis, taparrabos de saco roto, casco de
## hierro abollado, escudo redondo de madera y una espada oxidada.
static func _skeleton() -> Dictionary:
	var bone_d := Color("#C8BC9A")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	# columna, costillas, pelvis y taparrabos
	for k in 6:
		t.append(_e(Vector3(0, 0.05 + k * 0.07, -0.04), Vector3(0.035, 0.03, 0.035), BONE, Vector3.ZERO, MeshKit.T_HARD, 10))
	for k in 4:
		var y: float = 0.36 - k * 0.065
		var w: float = 0.14 - absf(k - 1.2) * 0.015
		tf.append(_p(RinconesTanda7.torus(w, 0.016, 16, 5), Vector3(0, y, 0.0), BONE, Vector3(1, 1, 0.75), Vector3(8, 0, 0), MeshKit.T_HARD))
	tf.append(_p(MeshKit.box(Vector3(0.03, 0.22, 0.02)), Vector3(0, 0.27, 0.11), BONE, Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_HARD))
	t.append(_e(Vector3(0, 0.0, -0.01), Vector3(0.13, 0.06, 0.08), BONE, Vector3.ZERO, MeshKit.T_HARD, 14))
	t.append(_e(Vector3(0, -0.04, 0.02), Vector3(0.15, 0.09, 0.11), Color("#8A6A42"), Vector3.ZERO, MeshKit.T_MATTE, 14))
	for k in 4:
		tf.append(MeshKit.cone(Vector3(-0.1 + k * 0.066, -0.13, 0.06), 0.03, 0.08, Color("#8A6A42"), Vector3(180, 0, (k - 1.5) * 10), MeshKit.T_MATTE))
	tf.append(_e(Vector3(0, 0.44, 0), Vector3(0.16, 0.04, 0.08), BONE, Vector3.ZERO, MeshKit.T_HARD, 14))
	tl.append(_e(Vector3(0.06, 0.26, 0.105), Vector3(0.025, 0.02, 0.01), STUFF, Vector3.ZERO, -1, 8))
	# escudo redondo a la espalda
	tf.append(_p(MeshKit.cylinder(0.17, 0.03, 20), Vector3(0.02, 0.22, -0.13), Color("#8A5A32"), Vector3.ONE, Vector3(80, 0, 10), MeshKit.T_HARD))
	tl.append(_e(Vector3(0.02, 0.22, -0.15), Vector3(0.04, 0.04, 0.02), Color("#8A8E98"), Vector3(80, 0, 0), MeshKit.T_HARD, 10))
	# cabeza: calavera de osito
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.24, 0), Vector3(0.22, 0.22, 0.21), BONE, Vector3.ZERO, MeshKit.T_HARD, 24))
	h.append(_e(Vector3(0, 0.15, 0.13), Vector3(0.12, 0.08, 0.1), BONE, Vector3.ZERO, MeshKit.T_HARD, 16))
	for s in [-1.0, 1.0]:
		h.append(_e(Vector3(s * 0.17, 0.42, -0.02), Vector3(0.07, 0.07, 0.04), BONE, Vector3.ZERO, MeshKit.T_HARD, 14))
		hl.append(_e(Vector3(s * 0.17, 0.42, 0.015), Vector3(0.04, 0.04, 0.015), bone_d, Vector3.ZERO, MeshKit.T_MATTE, 10))
		hl.append(_e(Vector3(s * 0.085, 0.26, 0.17), Vector3(0.07, 0.07, 0.04), INK2, Vector3(0, s * 20, 0), MeshKit.T_MATTE, 14))
	_eyes(h, hf, hl, Vector3(-0.085, 0.26, 0.2), Vector3(0.085, 0.26, 0.19), 0.04)
	hl.append(MeshKit.cone(Vector3(0, 0.17, 0.225), 0.025, 0.04, INK2, Vector3(180, 0, 0), MeshKit.T_MATTE))
	# grietas y casco abollado
	hl.append(_l(Vector3(0.08, 0.44, 0.1), Vector3(0.12, 0.36, 0.15), 0.006, INK2, MeshKit.T_MATTE))
	hf.append(_e(Vector3(0, 0.36, -0.02), Vector3(0.235, 0.14, 0.225), Color("#7E8692"), Vector3(-12, 0, 8), MeshKit.T_HARD, 22))
	hf.append(_p(MeshKit.box(Vector3(0.03, 0.06, 0.16)), Vector3(0, 0.49, 0.02), Color("#6E7682"), Vector3.ONE, Vector3(-12, 0, 8), MeshKit.T_HARD))
	hl.append(_e(Vector3(0.13, 0.42, 0.12), Vector3(0.04, 0.03, 0.015), Color("#8E5A3A"), Vector3(0, 40, 0), MeshKit.T_MATTE, 8))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.1), Vector3(0.11, 0.04, 0.08), BONE, Vector3.ZERO, MeshKit.T_HARD, 14))
	_mouth(jf, 0.0, 0.17, 0.16, 6, 0.035, Color("#2A1A1E"))
	# brazos de hueso; la derecha con la espada oxidada
	var a: Array = []
	var af: Array = []
	a.append(_e(Vector3(0, -0.01, 0), Vector3(0.05, 0.05, 0.05), BONE, Vector3.ZERO, MeshKit.T_HARD, 10))
	a.append(_l(Vector3(0, -0.03, 0), Vector3(0, -0.2, 0.0), 0.022, BONE, MeshKit.T_HARD))
	a.append(_e(Vector3(0, -0.21, 0), Vector3(0.032, 0.032, 0.032), BONE, Vector3.ZERO, MeshKit.T_HARD, 8))
	a.append(_l(Vector3(0, -0.22, 0), Vector3(0, -0.36, 0.02), 0.018, BONE, MeshKit.T_HARD))
	for k in 3:
		af.append(_l(Vector3(-0.02 + k * 0.02, -0.37, 0.02), Vector3(-0.03 + k * 0.03, -0.44, 0.04), 0.009, BONE, MeshKit.T_HARD))
	var ar: Array = a.duplicate()
	var arf: Array = af.duplicate()
	arf.append(_p(MeshKit.cylinder(0.014, 0.1, 8), Vector3(0, -0.4, 0.06), Color("#5A3A1E"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_MATTE))
	arf.append(_p(MeshKit.box(Vector3(0.12, 0.02, 0.02)), Vector3(0, -0.4, 0.11), Color("#8A8E98"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	arf.append(_p(MeshKit.box(Vector3(0.035, 0.012, 0.34)), Vector3(0, -0.4, 0.29), Color("#A8886A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	arf.append(_e(Vector3(0.01, -0.4, 0.3), Vector3(0.02, 0.01, 0.05), Color("#8E5A3A"), Vector3.ZERO, MeshKit.T_MATTE, 8))
	var l: Array = []
	var lf: Array = []
	l.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.2, 0), 0.024, BONE, MeshKit.T_HARD))
	l.append(_e(Vector3(0, -0.21, 0.01), Vector3(0.035, 0.035, 0.035), BONE, Vector3.ZERO, MeshKit.T_HARD, 8))
	l.append(_l(Vector3(0, -0.22, 0), Vector3(0, -0.38, 0), 0.02, BONE, MeshKit.T_HARD))
	l.append(_e(Vector3(0, -0.4, 0.04), Vector3(0.045, 0.025, 0.07), BONE, Vector3.ZERO, MeshKit.T_HARD, 12))
	for k in 3:
		lf.append(_e(Vector3(-0.025 + k * 0.025, -0.41, 0.11), Vector3(0.012, 0.012, 0.02), BONE, Vector3.ZERO, MeshKit.T_HARD, 6))
	return _pack("esqueleto", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, lf]},
		0.42, 0.5, Vector3(0.17, 0.4, 0.0), 0.08, Vector3(0, 0.12, 0.02))


# ------------------------------------------------------------ fantasma (castillo)

## Fantasma de sábana: tela blanca azulada con el bajo hecho jirones (las "piernas" son dos jirones
## largos), agujeros de ojos con uno cosido en X y otro que brilla verde, boca torcida, una cadena
## con grillete y una bola en la muñeca, y remiendos en la sábana.
static func _ghost() -> Dictionary:
	var sheet := Color("#E8F0F8")
	var sheet_d := Color("#B8C8DC")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	t.append(_p(MeshKit.cylinder(0.17, 0.55, 22, 0.26), Vector3(0, 0.15, 0), sheet, Vector3.ONE, Vector3.ZERO, -1))
	t.append(_e(Vector3(0, 0.42, 0), Vector3(0.2, 0.12, 0.19), sheet, Vector3.ZERO, -1, 20))
	for k in 9:
		var a: float = k * TAU / 9.0
		tf.append(MeshKit.cone(Vector3(cos(a) * 0.22, -0.16 - (k % 3) * 0.03, sin(a) * 0.22), 0.07, 0.14 + (k % 3) * 0.05, sheet if k % 2 == 0 else sheet_d, Vector3(180, 0, 0), -1))
	for k in 5:
		tl.append(_p(MeshKit.box(Vector3(0.01, 0.3, 0.004)), Vector3(cos(k * 1.3) * 0.21, 0.1, sin(k * 1.3) * 0.21), sheet_d, Vector3.ONE, Vector3(0, -rad_to_deg(k * 1.3) + 90, 0), MeshKit.T_MATTE))
	# remiendo cosido
	tl.append(_p(MeshKit.box(Vector3(0.09, 0.08, 0.01)), Vector3(-0.1, 0.08, 0.2), Color("#D8C8A8"), Vector3.ONE, Vector3(0, -25, 8), MeshKit.T_MATTE))
	for k in 4:
		tl.append(_p(MeshKit.box(Vector3(0.01, 0.025, 0.012)), Vector3(-0.14 + k * 0.025, 0.125, 0.21), THREAD, Vector3.ONE, Vector3(0, -25, 0), MeshKit.T_MATTE))
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.2, 0), Vector3(0.24, 0.26, 0.23), sheet, Vector3.ZERO, -1, 24))
	# agujeros de los ojos: uno cosido con X y otro con un brillo verde dentro
	hl.append(_e(Vector3(-0.085, 0.24, 0.205), Vector3(0.055, 0.065, 0.02), INK2, Vector3(0, -20, 0), MeshKit.T_MATTE, 12))
	for s2 in [-1.0, 1.0]:
		hl.append(_p(MeshKit.box(Vector3(0.1, 0.012, 0.012)), Vector3(-0.085, 0.24, 0.222), Color("#2A2A3A"), Vector3.ONE, Vector3(0, -20, 45 * s2), MeshKit.T_MATTE))
	hl.append(_e(Vector3(0.09, 0.25, 0.2), Vector3(0.065, 0.08, 0.02), INK2, Vector3(0, 20, 0), MeshKit.T_MATTE, 12))
	hf.append(_e(Vector3(0.09, 0.25, 0.215), Vector3(0.028, 0.034, 0.012), Color("#7CFF5A"), Vector3(0, 20, 0), MeshKit.T_GLOW, 10))
	# cejas de enfado cosidas
	for s in [-1.0, 1.0]:
		hl.append(_p(MeshKit.capsule(0.012, 0.09), Vector3(s * 0.09, 0.33, 0.2), INK2, Vector3.ONE, Vector3(-10, s * 20, s * -65), MeshKit.T_MATTE))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.15), Vector3(0.1, 0.04, 0.06), sheet, Vector3.ZERO, -1, 12))
	jf.append(_e(Vector3(0, 0.0, 0.19), Vector3(0.08, 0.05, 0.02), INK2, Vector3(0, 0, -10), MeshKit.T_MATTE, 12))
	jf.append(_e(Vector3(0.02, -0.01, 0.2), Vector3(0.03, 0.02, 0.01), Color("#3A0712"), Vector3.ZERO, MeshKit.T_MATTE, 8))
	# brazos: mangas de sábana con jirones; en la mano derecha, el grillete con la cadena y la bola
	var a: Array = []
	var af: Array = []
	a.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.3, 0.02), 0.05, sheet))
	for k in 3:
		af.append(MeshKit.cone(Vector3(-0.03 + k * 0.03, -0.36, 0.02), 0.02, 0.08, sheet, Vector3(180, 0, (k - 1) * 15), -1))
	var ar: Array = a.duplicate()
	var arf: Array = af.duplicate()
	arf.append(_p(RinconesTanda7.torus(0.05, 0.012, 12, 4), Vector3(0, -0.26, 0.0), Color("#5A5E68"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	for k in 5:
		arf.append(_p(RinconesTanda7.torus(0.022, 0.007, 8, 4), Vector3(0.02, -0.3 - k * 0.04, 0.02), Color("#5A5E68"), Vector3(1, 1.5, 1), Vector3(0, 90 * (k % 2), 90), MeshKit.T_HARD))
	arf.append(_e(Vector3(0.02, -0.55, 0.02), Vector3(0.07, 0.07, 0.07), Color("#2E3038"), Vector3.ZERO, MeshKit.T_HARD, 12))
	var l: Array = []
	l.append(MeshKit.cone(Vector3(0, -0.2, 0.0), 0.06, 0.3, sheet_d, Vector3(180, 0, 0), -1))
	return _pack("fantasma", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, []]},
		0.5, 0.5, Vector3(0.2, 0.36, 0.0), 0.09, Vector3(0, 0.12, 0.0))


# ------------------------------------------------------------ pirata (barco)

## Pirata zombi de peluche: osito verdoso con pañuelo rojo de lunares, parche en un ojo y el otro
## que brilla, camiseta de rayas rota con relleno, fajín, pendiente de aro, alfanje en la derecha y
## pata de palo en la pierna derecha.
static func _pirate() -> Dictionary:
	var fur := Color("#8E9A6E")
	var fur_d := Color("#5E6A48")
	var stripe_a := Color("#F4F0E6")
	var stripe_b := Color("#2A3A6E")
	var red := Color("#C8202E")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	for k in 6:
		t.append(_p(MeshKit.cylinder(0.17 - absf(k - 2.5) * 0.008, 0.075, 20), Vector3(0, 0.02 + k * 0.07, 0), stripe_a if k % 2 == 0 else stripe_b, Vector3(1, 1, 0.85), Vector3.ZERO, -1))
	t.append(_e(Vector3(0, 0.44, 0), Vector3(0.16, 0.06, 0.13), stripe_a, Vector3.ZERO, -1, 16))
	tf.append(_p(MeshKit.cylinder(0.18, 0.07, 20), Vector3(0, -0.02, 0), red, Vector3(1, 1, 0.86), Vector3.ZERO, MeshKit.T_MATTE))
	tf.append(_p(MeshKit.box(Vector3(0.05, 0.16, 0.02)), Vector3(0.1, -0.1, 0.13), red, Vector3.ONE, Vector3(0, 0, 15), MeshKit.T_MATTE))
	tf.append(_e(Vector3(0, -0.08, 0), Vector3(0.17, 0.08, 0.14), Color("#4A3A2A"), Vector3.ZERO, -1, 16))
	_wound(tf, tl, Vector3(-0.06, 0.24, 0.15), Vector3(0, -15, 0))
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.24, 0), Vector3(0.24, 0.23, 0.22), fur, Vector3.ZERO, -1, 24))
	h.append(_e(Vector3(0, 0.16, 0.16), Vector3(0.11, 0.08, 0.08), Color("#C8C8A4"), Vector3.ZERO, -1, 14))
	hl.append(_e(Vector3(0, 0.2, 0.235), Vector3(0.035, 0.025, 0.02), INK2, Vector3.ZERO, MeshKit.T_HARD, 8))
	for s in [-1.0, 1.0]:
		h.append(_e(Vector3(s * 0.18, 0.42, -0.02), Vector3(0.07, 0.07, 0.04), fur, Vector3.ZERO, -1, 12))
		hf.append(_e(Vector3(s * 0.18, 0.42, 0.01), Vector3(0.035, 0.035, 0.015), fur_d, Vector3.ZERO, -1, 8))
	# parche (izquierda) y ojo que brilla (derecha)
	hl.append(_e(Vector3(-0.085, 0.28, 0.19), Vector3(0.055, 0.05, 0.02), INK2, Vector3(0, -20, 0), MeshKit.T_MATTE, 12))
	hl.append(_p(MeshKit.box(Vector3(0.46, 0.016, 0.012)), Vector3(0, 0.31, 0.17), INK2, Vector3.ONE, Vector3(0, 0, -20), MeshKit.T_MATTE))
	h.append(_e(Vector3(0.085, 0.28, 0.18), Vector3(0.048, 0.046, 0.026), Color("#F4F0E6"), Vector3.ZERO, MeshKit.T_HARD, 12))
	hf.append(_e(Vector3(0.085, 0.28, 0.2), Vector3(0.02, 0.023, 0.01), Color("#FF2A2A"), Vector3.ZERO, MeshKit.T_GLOW, 8))
	# pañuelo rojo de lunares anudado atrás
	hf.append(_e(Vector3(0, 0.33, -0.01), Vector3(0.25, 0.15, 0.235), red, Vector3(-10, 0, 0), -1, 22))
	for k in 7:
		var a2: float = -1.2 + k * 0.4
		hl.append(_e(Vector3(sin(a2) * 0.24, 0.38 - absf(a2) * 0.03, cos(a2) * 0.2), Vector3(0.018, 0.018, 0.008), Color("#F4F0E6"), Vector3(0, rad_to_deg(a2), 0), MeshKit.T_MATTE, 8))
	hf.append(_p(MeshKit.box(Vector3(0.05, 0.12, 0.03)), Vector3(0.05, 0.25, -0.24), red, Vector3.ONE, Vector3(20, 0, -20), -1))
	hf.append(_p(MeshKit.box(Vector3(0.05, 0.12, 0.03)), Vector3(-0.04, 0.24, -0.24), red, Vector3.ONE, Vector3(20, 0, 25), -1))
	hl.append(_p(RinconesTanda7.torus(0.03, 0.007, 10, 4), Vector3(0.235, 0.15, 0.03), Color("#E8B83A"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.12), Vector3(0.12, 0.045, 0.08), fur, Vector3.ZERO, -1, 14))
	_mouth(jf, 0.0, 0.19, 0.16, 5, 0.04)
	jf.append(MeshKit.cone(Vector3(0.03, 0.02, 0.18), 0.012, 0.035, Color("#E8B83A"), Vector3.ZERO, MeshKit.T_HARD))
	var a: Array = []
	var af: Array = []
	a.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.3, 0.02), 0.045, fur))
	a.append(_e(Vector3(0, -0.34, 0.02), Vector3(0.05, 0.05, 0.045), fur, Vector3.ZERO, -1, 12))
	for k in 3:
		af.append(MeshKit.cone(Vector3(-0.025 + k * 0.025, -0.38, 0.05), 0.01, 0.04, BONE, Vector3(160, 0, 0), MeshKit.T_HARD))
	var ar: Array = a.duplicate()
	var arf: Array = af.duplicate()
	arf.append(_p(MeshKit.cylinder(0.014, 0.09, 8), Vector3(0, -0.36, 0.06), Color("#5A3A1E"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_MATTE))
	arf.append(_p(RinconesTanda7.torus(0.04, 0.008, 10, 4), Vector3(0, -0.36, 0.08), Color("#E8B83A"), Vector3.ONE, Vector3(0, 90, 0), MeshKit.T_HARD))
	for k in 5:
		var u: float = float(k) / 4.0
		arf.append(_p(MeshKit.box(Vector3(0.012, 0.05 - u * 0.015, 0.07)), Vector3(0, -0.36 + sin(u * 1.2) * 0.07, 0.12 + u * 0.25), Color("#D8DEE8"), Vector3.ONE, Vector3(-u * 25, 0, 0), MeshKit.T_HARD))
	var l: Array = []
	l.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.32, 0), 0.05, Color("#3A3A4A")))
	l.append(_e(Vector3(0, -0.38, 0.03), Vector3(0.05, 0.04, 0.08), Color("#2A1E1A"), Vector3.ZERO, MeshKit.T_HARD, 12))
	var lr: Array = []
	lr.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.16, 0), 0.05, Color("#3A3A4A")))
	lr.append(_p(MeshKit.cylinder(0.028, 0.24, 10, 0.02), Vector3(0, -0.29, 0), Color("#B08A5A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	lr.append(_p(MeshKit.cylinder(0.04, 0.02, 10), Vector3(0, -0.17, 0), Color("#3A3A42"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	return _pack("pirata", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, []], "leg_r": [lr, []]},
		0.42, 0.5, Vector3(0.19, 0.38, 0.0), 0.09, Vector3(0, 0.1, 0.03))


# ------------------------------------------------------------ loro (barco)

## Loro zombi de peluche: cuerpo verde con la tripa amarilla, cabeza roja con pico curvo grande
## (el pico de abajo es la mandíbula), ojo de botón con X y otro que brilla, cresta despeinada,
## alas que hacen de brazos (con plumas azules y una rota con relleno) y patas de garra.
static func _parrot() -> Dictionary:
	var green := Color("#2EA84A")
	var green_d := Color("#1E7A3A")
	var red := Color("#E2302E")
	var yellow := Color("#FFD23F")
	var blue := Color("#2A6AD8")
	var beak := Color("#3A3A42")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	t.append(_e(Vector3(0, 0.2, 0), Vector3(0.2, 0.3, 0.19), green, Vector3(-15, 0, 0), -1, 22))
	tf.append(_e(Vector3(0, 0.15, 0.1), Vector3(0.13, 0.22, 0.11), yellow, Vector3(-15, 0, 0), -1, 18))
	# cola larga de plumas rojas y azules hacia atrás
	for k in 3:
		tf.append(_p(MeshKit.box(Vector3(0.06, 0.02, 0.4)), Vector3(-0.06 + k * 0.06, -0.08, -0.3), [red, blue, red][k], Vector3.ONE, Vector3(35, (k - 1) * 10, 0), -1))
	_wound(tf, tl, Vector3(0.08, 0.28, 0.16), Vector3(0, 20, 0), 0.5)
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.2, 0), Vector3(0.19, 0.19, 0.19), red, Vector3.ZERO, -1, 22))
	hf.append(_e(Vector3(0, 0.18, 0.12), Vector3(0.12, 0.1, 0.08), Color("#F4F0E6"), Vector3.ZERO, -1, 14))
	_eyes(h, hf, hl, Vector3(-0.08, 0.24, 0.165), Vector3(0.08, 0.24, 0.16), 0.038)
	# pico de arriba curvo
	h.append(_e(Vector3(0, 0.15, 0.19), Vector3(0.07, 0.08, 0.08), beak, Vector3(20, 0, 0), MeshKit.T_HARD, 14))
	h.append(MeshKit.cone(Vector3(0, 0.08, 0.25), 0.04, 0.09, beak, Vector3(160, 0, 0), MeshKit.T_HARD))
	# cresta despeinada
	for k in 5:
		hf.append(_p(MeshKit.box(Vector3(0.03, 0.14, 0.015)), Vector3(0, 0.38, -0.04 - k * 0.03), [red, yellow][k % 2], Vector3.ONE, Vector3(-30 - k * 12, 0, (k - 2) * 8), -1))
	hl.append(_l(Vector3(-0.12, 0.33, 0.1), Vector3(-0.05, 0.31, 0.15), 0.006, THREAD, MeshKit.T_MATTE))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.17), Vector3(0.055, 0.03, 0.06), Color("#5A5A62"), Vector3.ZERO, MeshKit.T_HARD, 12))
	jf.append(_e(Vector3(0, 0.01, 0.17), Vector3(0.035, 0.015, 0.04), Color("#C83A5A"), Vector3.ZERO, MeshKit.T_MATTE, 8))
	# alas: brazos de plumas
	var a: Array = []
	var af: Array = []
	a.append(_e(Vector3(0, -0.15, 0), Vector3(0.05, 0.2, 0.1), green, Vector3.ZERO, -1, 14))
	for k in 4:
		af.append(_p(MeshKit.box(Vector3(0.02, 0.16, 0.05)), Vector3(0.0, -0.32 - k * 0.015, -0.06 + k * 0.035), [blue, green_d, blue, red][k], Vector3.ONE, Vector3(0, 0, -5 + k * 4), -1))
	var ar: Array = a.duplicate()
	var arf: Array = af.duplicate()
	arf.append(_e(Vector3(0.04, -0.15, 0.04), Vector3(0.03, 0.03, 0.02), STUFF, Vector3.ZERO, -1, 8))
	var l: Array = []
	var lf: Array = []
	l.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.3, 0.02), 0.025, Color("#6A6A72"), MeshKit.T_HARD))
	for k in 3:
		lf.append(_l(Vector3(0, -0.3, 0.02), Vector3(-0.05 + k * 0.05, -0.33, 0.1), 0.014, Color("#6A6A72"), MeshKit.T_HARD))
	lf.append(_l(Vector3(0, -0.3, 0.02), Vector3(0, -0.33, -0.07), 0.014, Color("#6A6A72"), MeshKit.T_HARD))
	return _pack("loro", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, lf]},
		0.34, 0.46, Vector3(0.18, 0.32, 0.0), 0.08, Vector3(0, 0.1, 0.02))


# ------------------------------------------------------------ cría de dinosaurio (volcán)

## Cría de dinosaurio zombi: peluche naranja con la tripa clara, cabezota con media cáscara de
## huevo de casco, ojos grandes (uno de botón con X y otro que brilla), boca con dientecitos, cresta
## de pinchos, cola gorda, bracitos con garras y un remiendo con relleno.
static func _baby_dino() -> Dictionary:
	var skin := Color("#F08A2E")
	var skin_d := Color("#B85A1A")
	var belly := Color("#FFE2A8")
	var shell := Color("#F4ECD2")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	t.append(_e(Vector3(0, 0.18, -0.02), Vector3(0.2, 0.26, 0.21), skin, Vector3(-10, 0, 0), -1, 22))
	tf.append(_e(Vector3(0, 0.13, 0.11), Vector3(0.14, 0.2, 0.11), belly, Vector3(-10, 0, 0), -1, 18))
	for k in 5:
		var u: float = float(k) / 4.0
		tf.append(_e(Vector3(0, 0.0 - u * 0.12, -0.2 - u * 0.25), Vector3(0.14 - u * 0.1, 0.12 - u * 0.08, 0.1), skin, Vector3(15, 0, 0), -1, 12))
		tl.append(MeshKit.cone(Vector3(0, 0.12 - u * 0.15, -0.21 - u * 0.25), 0.03 - u * 0.01, 0.07 - u * 0.03, Color("#7A3AC8"), Vector3(-25, 0, 0), MeshKit.T_HARD))
	for k in 3:
		tl.append(MeshKit.cone(Vector3(0, 0.42 - k * 0.08, -0.15 - k * 0.04), 0.035, 0.08, Color("#7A3AC8"), Vector3(-30, 0, 0), MeshKit.T_HARD))
	_wound(tf, tl, Vector3(-0.1, 0.25, 0.17), Vector3(0, -25, 0), 0.5)
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.2, 0.04), Vector3(0.23, 0.21, 0.26), skin, Vector3.ZERO, -1, 24))
	hf.append(_e(Vector3(0, 0.13, 0.25), Vector3(0.15, 0.09, 0.08), skin, Vector3.ZERO, -1, 14))
	for s in [-1.0, 1.0]:
		hl.append(_e(Vector3(s * 0.05, 0.17, 0.32), Vector3(0.015, 0.012, 0.01), INK2, Vector3.ZERO, MeshKit.T_MATTE, 6))
	_eyes(h, hf, hl, Vector3(-0.1, 0.27, 0.22), Vector3(0.1, 0.27, 0.22), 0.052, Color("#FFD23F"))
	# media cáscara de huevo de casco, con picos
	hf.append(_e(Vector3(0, 0.33, -0.01), Vector3(0.22, 0.13, 0.24), shell, Vector3(-10, 0, 0), MeshKit.T_HARD, 22))
	for k in 8:
		var a2: float = k * TAU / 8.0
		hf.append(MeshKit.cone(Vector3(cos(a2) * 0.21, 0.27, sin(a2) * 0.22 - 0.01), 0.03, 0.06, shell, Vector3(180, 0, 0), MeshKit.T_HARD))
	for k in 4:
		hl.append(_e(Vector3(-0.1 + k * 0.07, 0.42 - (k % 2) * 0.03, 0.04 + (k % 2) * 0.08), Vector3(0.022, 0.022, 0.01), Color("#6EA84A"), Vector3(-60, 0, 0), MeshKit.T_MATTE, 8))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.16), Vector3(0.13, 0.04, 0.1), skin_d, Vector3.ZERO, -1, 14))
	_mouth(jf, 0.0, 0.24, 0.18, 6, 0.035)
	# bracitos con tres garras
	var a: Array = []
	var af: Array = []
	a.append(_l(Vector3(0, 0.0, 0.02), Vector3(0, -0.16, 0.08), 0.04, skin))
	for k in 3:
		af.append(MeshKit.cone(Vector3(-0.02 + k * 0.02, -0.19, 0.11), 0.01, 0.04, BONE, Vector3(150, 0, 0), MeshKit.T_HARD))
	var l: Array = []
	var lf: Array = []
	l.append(_e(Vector3(0, -0.12, 0), Vector3(0.08, 0.15, 0.09), skin, Vector3.ZERO, -1, 14))
	l.append(_e(Vector3(0, -0.29, 0.05), Vector3(0.07, 0.04, 0.11), skin_d, Vector3.ZERO, -1, 12))
	for k in 3:
		lf.append(MeshKit.cone(Vector3(-0.04 + k * 0.04, -0.3, 0.16), 0.012, 0.04, BONE, Vector3(90, 0, 0), MeshKit.T_HARD))
	return _pack("cria_dino", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, lf]},
		0.33, 0.42, Vector3(0.17, 0.3, 0.06), 0.1, Vector3(0, 0.1, 0.04))


# ------------------------------------------------------------ duende (Polo Norte)

## Duende zombi: muñeco de trapo con casaca verde de botones rojos, cuello de picos, gorro largo
## a rayas con cascabel, orejas puntiagudas, cara pálida con un ojo de botón con X y otro que
## brilla, sonrisa de dientes afilados, medias de rayas, zapatos de punta enroscada y un martillo de
## juguete en la mano derecha.
static func _elf() -> Dictionary:
	var green := Color("#2E8A3A")
	var green_d := Color("#1E5A2A")
	var red := Color("#D8243A")
	var white := Color("#F4F0E6")
	var skin := Color("#D8E0C8")
	var gold := Color("#E8B83A")
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	t.append(_e(Vector3(0, 0.2, 0), Vector3(0.16, 0.25, 0.14), green, Vector3.ZERO, -1, 20))
	t.append(_p(MeshKit.cylinder(0.12, 0.2, 18, 0.2), Vector3(0, -0.02, 0), green, Vector3(1, 1, 0.85), Vector3.ZERO, -1))
	for k in 7:
		var a: float = k * TAU / 7.0
		tf.append(MeshKit.cone(Vector3(cos(a) * 0.19, -0.13, sin(a) * 0.17), 0.05, 0.08, green_d, Vector3(180, 0, 0), -1))
	tf.append(_p(MeshKit.cylinder(0.165, 0.05, 18), Vector3(0, 0.1, 0), Color("#3A2A1E"), Vector3(1, 1, 0.88), Vector3.ZERO, MeshKit.T_MATTE))
	tl.append(_p(MeshKit.box(Vector3(0.06, 0.05, 0.02)), Vector3(0, 0.1, 0.145), gold, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
	for k in 3:
		tl.append(_e(Vector3(0, 0.38 - k * 0.08, 0.135), Vector3(0.018, 0.018, 0.012), red, Vector3.ZERO, MeshKit.T_HARD, 8))
	# cuello de picos
	for k in 8:
		var a2: float = k * TAU / 8.0
		tf.append(MeshKit.cone(Vector3(cos(a2) * 0.12, 0.43, sin(a2) * 0.11), 0.04, 0.07, red if k % 2 == 0 else white, Vector3(90 + 50, -rad_to_deg(a2) + 90, 0), -1))
	_wound(tf, tl, Vector3(-0.07, 0.24, 0.13), Vector3(0, -15, 0), 0.45)
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(_e(Vector3(0, 0.2, 0), Vector3(0.2, 0.21, 0.19), skin, Vector3.ZERO, -1, 22))
	for s in [-1.0, 1.0]:
		h.append(MeshKit.cone(Vector3(s * 0.22, 0.24, 0.0), 0.05, 0.16, skin, Vector3(0, 0, -s * 70), -1))
		hl.append(_e(Vector3(s * 0.11, 0.14, 0.16), Vector3(0.035, 0.022, 0.01), Color("#E88A9A"), Vector3(0, s * 30, 0), MeshKit.T_MATTE, 8))
	_eyes(h, hf, hl, Vector3(-0.075, 0.24, 0.17), Vector3(0.075, 0.24, 0.165), 0.04)
	hf.append(_e(Vector3(0, 0.18, 0.2), Vector3(0.03, 0.035, 0.03), Color("#E85A6A"), Vector3.ZERO, -1, 10))
	# gorro largo de rayas que cae hacia atrás, con borde blanco y cascabel
	hf.append(_p(MeshKit.cylinder(0.205, 0.06, 20), Vector3(0, 0.33, -0.01), white, Vector3.ONE, Vector3(-10, 0, 0), -1))
	var prev := Vector3(0, 0.36, -0.02)
	for k in 6:
		var u: float = float(k + 1) / 6.0
		var at := Vector3(sin(u * 1.4) * 0.05, 0.36 + sin(u * 2.4) * 0.22, -0.02 - u * 0.25)
		hf.append(_l(prev, at, 0.18 * (1.0 - u * 0.85), red if k % 2 == 0 else white, -1))
		prev = at
	hl.append(_e(prev + Vector3(0, -0.03, -0.01), Vector3(0.035, 0.035, 0.035), gold, Vector3.ZERO, MeshKit.T_HARD, 10))
	var j: Array = []
	var jf: Array = []
	j.append(_e(Vector3(0, -0.02, 0.1), Vector3(0.11, 0.04, 0.08), skin, Vector3.ZERO, -1, 14))
	_mouth(jf, 0.0, 0.17, 0.16, 6, 0.035)
	var a3: Array = []
	var af: Array = []
	a3.append(_l(Vector3(0, 0.0, 0), Vector3(0, -0.26, 0.02), 0.04, green))
	af.append(_p(MeshKit.cylinder(0.045, 0.04, 14), Vector3(0, -0.27, 0.02), white, Vector3.ONE, Vector3.ZERO, -1))
	af.append(_e(Vector3(0, -0.32, 0.02), Vector3(0.04, 0.045, 0.035), skin, Vector3.ZERO, -1, 12))
	var ar: Array = a3.duplicate()
	var arf: Array = af.duplicate()
	# martillo de juguete (mango de bastón de caramelo y cabeza roja)
	for k in 4:
		arf.append(_p(MeshKit.cylinder(0.014, 0.05, 8), Vector3(0, -0.34, 0.05 + k * 0.05), red if k % 2 == 0 else white, Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_HARD))
	arf.append(_p(MeshKit.cylinder(0.045, 0.14, 14), Vector3(0, -0.34, 0.26), red, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
	arf.append(_p(MeshKit.cylinder(0.048, 0.02, 14), Vector3(0.07, -0.34, 0.26), gold, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
	var l: Array = []
	var lf: Array = []
	for k in 5:
		l.append(_p(MeshKit.cylinder(0.035, 0.06, 10), Vector3(0, -0.04 - k * 0.06, 0), red if k % 2 == 0 else white, Vector3.ONE, Vector3.ZERO, -1))
	l.append(_e(Vector3(0, -0.34, 0.04), Vector3(0.045, 0.035, 0.08), green_d, Vector3.ZERO, MeshKit.T_HARD, 12))
	lf.append(_l(Vector3(0, -0.33, 0.11), Vector3(0, -0.27, 0.16), 0.016, green_d, MeshKit.T_HARD))
	lf.append(_e(Vector3(0, -0.26, 0.16), Vector3(0.015, 0.015, 0.015), gold, Vector3.ZERO, MeshKit.T_HARD, 8))
	return _pack("duende", {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "arm_r": [ar, arf], "leg": [l, lf]},
		0.4, 0.5, Vector3(0.16, 0.36, 0.0), 0.07, Vector3(0, 0.1, 0.02))


# ------------------------------------------------------------ poses

static func _base(rig_d: Dictionary) -> float:
	var hy: float = float(rig_d.get("hip_y", 0.42))
	var hip: Node3D = rig_d["hip"]
	hip.position = Vector3(0, hy, 0)
	hip.rotation = Vector3.ZERO
	(rig_d["neck"] as Node3D).rotation = Vector3.ZERO
	(rig_d["jaw"] as Node3D).rotation = Vector3.ZERO
	for a in rig_d["arms"]:
		(a as Node3D).rotation = Vector3.ZERO
	for l in rig_d["legs"]:
		(l as Node3D).rotation = Vector3.ZERO
	return hy


## Andar de zombi: brazos por delante, zancadas, cabeza que se tuerce y mandíbula que muerde.
## El esqueleto va a trompicones, el pirata cojea con la pata de palo y el duende da saltitos.
static func _pose_walker(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	var hy: float = _base(rig_d)
	if anim != "walk":
		ToonPoses._collapse(rig_d, u, hy)
		return
	var hip: Node3D = rig_d["hip"]
	var legs: Array = rig_d["legs"]
	var arms: Array = rig_d["arms"]
	var neck: Node3D = rig_d["neck"]
	var jaw: Node3D = rig_d["jaw"]
	var w: float = TAU * u
	var stride: float = 0.5
	var bob: float = 0.03
	match kind:
		"esqueleto":
			stride = 0.45
			hip.rotation = Vector3(0.12, sin(w) * 0.12, sin(w * 2.0) * 0.05)
			neck.rotation = Vector3(0.1, sin(w * 3.0) * 0.12, 0.2 * sin(w))
		"pirata":
			stride = 0.42
			hip.rotation = Vector3(0.1, sin(w) * 0.1, sin(w) * 0.16)
			neck.rotation = Vector3(0.05, sin(w) * 0.1, -sin(w) * 0.12)
		"duende":
			stride = 0.55
			bob = 0.07
			hip.rotation = Vector3(0.16, sin(w) * 0.1, sin(w) * 0.08)
			neck.rotation = Vector3(-0.05, 0.0, sin(w * 2.0) * 0.18)
	(legs[0] as Node3D).rotation.x = sin(w) * stride
	(legs[1] as Node3D).rotation.x = -sin(w) * stride
	hip.position.y = hy + absf(sin(w)) * bob
	(arms[0] as Node3D).rotation = Vector3(-1.4 + sin(w + 0.6) * 0.18, 0.0, -0.12)
	(arms[1] as Node3D).rotation = Vector3(-1.2 - sin(w * 2.0) * 0.35, 0.0, 0.12)
	jaw.rotation.x = 0.1 + 0.22 * absf(sin(w * 2.0))


## Fantasma: flota sin andar, se mece y estira los brazos; al morir se deshincha hacia el suelo
static func _pose_ghost(rig_d: Dictionary, anim: String, u: float) -> void:
	var hy: float = _base(rig_d)
	var hip: Node3D = rig_d["hip"]
	var arms: Array = rig_d["arms"]
	var legs: Array = rig_d["legs"]
	var w: float = TAU * u
	if anim == "walk":
		hip.position.y = hy + 0.05 + sin(w) * 0.04
		hip.rotation = Vector3(0.18, sin(w) * 0.1, sin(w) * 0.1)
		(arms[0] as Node3D).rotation = Vector3(-1.5 + sin(w) * 0.2, 0.0, -0.2)
		(arms[1] as Node3D).rotation = Vector3(-1.5 - sin(w) * 0.2, 0.0, 0.2)
		(legs[0] as Node3D).rotation = Vector3(0.3 + sin(w) * 0.2, 0, 0)
		(legs[1] as Node3D).rotation = Vector3(0.3 - sin(w) * 0.2, 0, 0)
		(rig_d["neck"] as Node3D).rotation = Vector3(0.1, sin(w * 2.0) * 0.15, 0)
		(rig_d["jaw"] as Node3D).rotation.x = 0.15 + 0.15 * sin(w * 2.0)
	else:
		var e: float = ease(u, 0.5)
		hip.position.y = lerp(hy + 0.05, 0.08, e)
		hip.scale = Vector3(1.0 + 0.3 * e, 1.0 - 0.6 * e, 1.0 + 0.3 * e)
		hip.rotation = Vector3(0.3 * e, 0, 0.3 * e)
		for i in arms.size():
			(arms[i] as Node3D).rotation = Vector3(-0.3 * e, 0, (-1.0 if i == 0 else 1.0) * 1.2 * e)
		(rig_d["jaw"] as Node3D).rotation.x = 0.5 * e


## Loro: anda a saltitos de pájaro, aleteando, y abre el pico
static func _pose_parrot(rig_d: Dictionary, anim: String, u: float) -> void:
	var hy: float = _base(rig_d)
	var hip: Node3D = rig_d["hip"]
	if anim != "walk":
		ToonPoses._collapse(rig_d, u, hy)
		return
	var w: float = TAU * u
	var hop: float = absf(sin(w * 2.0))
	hip.position.y = hy + hop * 0.08
	hip.rotation = Vector3(0.25, sin(w) * 0.15, 0)
	(rig_d["legs"][0] as Node3D).rotation.x = sin(w * 2.0) * 0.4
	(rig_d["legs"][1] as Node3D).rotation.x = -sin(w * 2.0) * 0.4
	(rig_d["arms"][0] as Node3D).rotation = Vector3(-0.3, 0, -0.4 - 0.9 * absf(sin(w * 4.0)))
	(rig_d["arms"][1] as Node3D).rotation = Vector3(-0.3, 0, 0.4 + 0.9 * absf(sin(w * 4.0)))
	(rig_d["neck"] as Node3D).rotation = Vector3(-0.2 + sin(w * 2.0) * 0.25, sin(w) * 0.3, 0)
	(rig_d["jaw"] as Node3D).rotation.x = 0.1 + 0.35 * absf(sin(w * 3.0))


## Cría de dinosaurio: trote corto y torpe, la cola de lado a lado y mordiscos al aire
static func _pose_dino(rig_d: Dictionary, anim: String, u: float) -> void:
	var hy: float = _base(rig_d)
	var hip: Node3D = rig_d["hip"]
	if anim != "walk":
		ToonPoses._collapse(rig_d, u, hy)
		return
	var w: float = TAU * u
	(rig_d["legs"][0] as Node3D).rotation.x = sin(w) * 0.6
	(rig_d["legs"][1] as Node3D).rotation.x = -sin(w) * 0.6
	hip.position.y = hy + absf(sin(w)) * 0.05
	hip.rotation = Vector3(0.22, sin(w) * 0.2, sin(w) * 0.1)
	(rig_d["arms"][0] as Node3D).rotation = Vector3(-0.9 + sin(w * 2.0) * 0.3, 0, -0.2)
	(rig_d["arms"][1] as Node3D).rotation = Vector3(-0.9 - sin(w * 2.0) * 0.3, 0, 0.2)
	(rig_d["neck"] as Node3D).rotation = Vector3(-0.15 + sin(w * 2.0) * 0.1, -sin(w) * 0.15, 0)
	(rig_d["jaw"] as Node3D).rotation.x = 0.05 + 0.4 * pow(absf(sin(w * 2.0)), 3.0)
