class_name GigantesBano
extends RefCounted
## Gigante de los lados del baño (7 dic 2026): el váter zombi. Mismo esqueleto y estilo que los de
## GigantesNuevos y GigantesTanda6 (dibujos animados con contorno de tinta, un ojo de botón cosido
## y otro que brilla, heridas con relleno): mide ~1,5 de alto y mira hacia +Z; los brazos cuelgan
## hacia -Y desde el hombro (el manotazo los gira en X).

const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")
const CHROME := Color("#DCE3EC")
const MOUTH := Color("#4A0A14")
const PORC := Color("#F4F4EE")
const PORC_D := Color("#D8DCD6")
const SLIME := Color("#8EE03A")


static func rig(look: String) -> Dictionary:
	match look:
		"vater":
			return vater_rig()
	return MeshKit.toon_bear_rig(2)


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


static func _box(sz: Vector3) -> BoxMesh:
	return MeshKit.box(sz)


## Váter zombi: la taza de porcelana desconchada es el cuerpo, con churretes de baba verde que
## brilla; la cisterna es la cabeza, con el pulsador cromado de sombrero, un ojo de botón cosido y
## otro que brilla, y una grieta con relleno; la boca es el asiento (sin tapa: se la ha comido), que se abre con
## dientes de porcelana y deja ver el agua verde. Un brazo de tubería con la escobilla y el otro
## con el desatascador. Pies de porcelana.
static func vater_rig() -> Dictionary:
	var key: String = "vater"
	if not MeshKit._toon_bear_cache.has(key):
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		# pie y taza (más ancha arriba)
		t.append(_p(MeshKit.cylinder(0.24, 0.3, 22, 0.3), Vector3(0, 0.0, 0.04), PORC, Vector3(1.0, 1.0, 1.2), Vector3.ZERO, MeshKit.T_HARD))
		t.append(_e(Vector3(0, 0.26, 0.08), Vector3(0.42, 0.26, 0.48), PORC, Vector3.ZERO, MeshKit.T_HARD, 24))
		tf.append(_p(MeshKit.cylinder(0.42, 0.06, 24), Vector3(0, 0.42, 0.08), PORC_D, Vector3(1.0, 1.0, 1.14), Vector3.ZERO, MeshKit.T_HARD))
		# baba verde que rebosa y chorrea por la taza
		for q in 6:
			var a: float = -1.2 + q * 0.48
			var ln: float = 0.08 + float((q * 5) % 3) * 0.05
			tf.append(_e(Vector3(sin(a) * 0.4, 0.38 - ln * 0.5, 0.08 + cos(a) * 0.46), Vector3(0.04, ln, 0.03), SLIME, Vector3(0, rad_to_deg(a), 0), MeshKit.T_GLOW, 10))
			tf.append(_e(Vector3(sin(a) * 0.4, 0.38 - ln, 0.08 + cos(a) * 0.46), Vector3(0.05, 0.05, 0.05), SLIME, Vector3.ZERO, MeshKit.T_GLOW, 10))
		# desconchones y una grieta con relleno
		for v in [Vector3(0.28, 0.24, 0.45), Vector3(-0.32, 0.18, 0.38)]:
			tl.append(_e(v, Vector3(0.07, 0.05, 0.02), Color("#6A6E78"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		GigantesNuevos._wound(tf, tl, Vector3(-0.1, 0.2, 0.55), Vector3(0, 0, 15))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# cisterna (la cabeza): caja de porcelana con tapa, pulsador cromado y cadena rota
		h.append(_p(_box(Vector3(0.78, 0.52, 0.3)), Vector3(0, 0.3, -0.24), PORC, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		h.append(_p(_box(Vector3(0.84, 0.07, 0.36)), Vector3(0, 0.59, -0.24), PORC_D, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.09, 0.06, 16), Vector3(0, 0.65, -0.24), CHROME, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.05, 0.04, 12), Vector3(0, 0.69, -0.24), Color("#9AA4B2"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# Palanca lateral de latón, con eslabones alternos y tirador de porcelana.
		var brass := Color("#BA9359")
		hf.append(MeshKit.limb(Vector3(-0.34, 0.49, -0.15), Vector3(-0.49, 0.48, -0.12), 0.024, brass, MeshKit.T_HARD))
		var link := TorusMesh.new()
		link.inner_radius = 0.015
		link.outer_radius = 0.025
		link.rings = 12
		link.ring_segments = 6
		for i in 6:
			hf.append(_p(link, Vector3(-0.485, 0.455 - i * 0.04, -0.12), brass, Vector3(1, 1, 1.35), Vector3(90, 45 * (i % 2), 0), MeshKit.T_HARD))
		hf.append(_e(Vector3(-0.485, 0.20, -0.12), Vector3(0.034, 0.054, 0.034), PORC, Vector3.ZERO, MeshKit.T_HARD, 18))
		# grieta de la cisterna con agua que gotea
		for q in 4:
			tl.append(_p(_box(Vector3(0.012, 0.07, 0.01)), Vector3(0.22 + q * 0.03, 0.72 - q * 0.06, -0.08), Color("#5A5E66"), Vector3.ONE, Vector3(0, 0, -30 if q % 2 == 0 else 30), MeshKit.T_MATTE))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.17, 0.34, -0.08), Vector3(0.17, 0.34, -0.08), 0.09)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.02, 0.2), Vector3(s * 0.17, 0.48, -0.08), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		# boca: el asiento con la tapa levantada (se abre con la mandíbula), dientes y agua verde
		var j: Array = []
		var jf: Array = []
		j.append(_p(MeshKit.cylinder(0.42, 0.05, 24), Vector3(0, 0.0, 0.32), PORC_D.lightened(0.2), Vector3(1.0, 1.0, 1.1), Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_e(Vector3(0, 0.03, 0.32), Vector3(0.3, 0.02, 0.34), Color("#4AA82A"), Vector3.ZERO, MeshKit.T_GLOW, 16))
		jf.append(_e(Vector3(0, 0.035, 0.32), Vector3(0.18, 0.02, 0.2), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.02, 0.66, 0.56, 8, 0.11)
		# brazos de tubería cromada con codo; escobilla en uno y desatascador en el otro
		var a: Array = []
		var af: Array = []
		var ar: Array = []
		var arf: Array = []
		for arm in [[a, af], [ar, arf]]:
			(arm[0] as Array).append(_p(MeshKit.capsule(0.055, 0.42), Vector3(0, -0.2, 0), CHROME, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
			(arm[1] as Array).append(_e(Vector3(0, -0.02, 0), Vector3(0.08, 0.08, 0.08), CHROME, Vector3.ZERO, MeshKit.T_HARD, 12))
			(arm[1] as Array).append(_p(MeshKit.cylinder(0.07, 0.05, 12), Vector3(0, -0.24, 0), Color("#9AA4B2"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
			(arm[0] as Array).append(_e(Vector3(0, -0.44, 0.02), Vector3(0.09, 0.08, 0.08), Color("#22141E"), Vector3.ZERO, MeshKit.T_HARD, 12))
			(arm[0] as Array).append(_p(MeshKit.capsule(0.03, 0.34), Vector3(0, -0.6, 0.02), Color("#3A7BD5"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# escobilla: cabeza de cerdas
		af.append(_p(MeshKit.cylinder(0.1, 0.18, 14), Vector3(0, -0.82, 0.02), Color("#F2F0EA"), Vector3.ONE, Vector3.ZERO, MeshKit.T_SOFT))
		for q in 8:
			var b: float = q * TAU / 8.0
			af.append(MeshKit.cone(Vector3(cos(b) * 0.1, -0.82, 0.02 + sin(b) * 0.1), 0.02, 0.06, Color("#F2F0EA"), Vector3(0, -rad_to_deg(b), 90), MeshKit.T_SOFT))
		# desatascador: ventosa roja de goma
		ar.append(_p(MeshKit.cylinder(0.08, 0.16, 18, 0.2), Vector3(0, -0.84, 0.02), Color("#D8243A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		arf.append(_p(MeshKit.cylinder(0.205, 0.03, 18), Vector3(0, -0.93, 0.02), Color("#A81A2A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.07, 0.2), Vector3(0, -0.07, 0), PORC_D))
		l.append(_e(Vector3(0, -0.18, 0.06), Vector3(0.13, 0.06, 0.17), PORC, Vector3.ZERO, MeshKit.T_HARD, 14))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.24, 0.42, Vector3(0.5, 0.36, 0.0), 0.2, Vector3(0, 0.0, 0.0))
