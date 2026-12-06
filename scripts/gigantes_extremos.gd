class_name GigantesExtremos
extends RefCounted
## Gigantes de los lados de la montaña de hielo, la caverna y el fondo marino (6 dic 2026; Pablo:
## «Montaña de hielo y yeti, Caverna, Undersea»): yeti de peluche zombi, murciélago de peluche
## zombi y tiburón de peluche zombi. Mismo esqueleto y estilo que GigantesNuevos (contorno de
## tinta, un ojo de botón cosido y otro que brilla, heridas con relleno): mide ~1,5 de alto, mira
## hacia +Z y los brazos cuelgan hacia -Y desde el hombro (el manotazo los gira en X).


const STUFF := Color("#FFD23F")
const BONE := Color("#F4ECD2")
const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


## Mechones de pelo por la superficie de un elipsoide (pelo largo de peluche que cae hacia abajo)
static func _fur(out: Array, c: Vector3, r: Vector3, n: int, col: Color, col2: Color, y_min: float = -1.0, seed_k: int = 0) -> void:
	for k in n:
		var a: float = float(k) * 2.39996 + float(seed_k)
		var yy: float = lerpf(0.95, y_min, (float(k) + 0.5) / float(n))
		var rr: float = sqrt(maxf(0.0, 1.0 - yy * yy))
		var d := Vector3(cos(a) * rr, yy, sin(a) * rr)
		var p := c + d * r
		var tuft: float = 0.07 + 0.03 * MeshKit.rng_f(k + seed_k * 31)
		out.append(_e(p + Vector3(0, -tuft * 0.5, 0), Vector3(tuft * 0.8, tuft * 1.5, tuft * 0.8), col if k % 3 else col2,
			Vector3(rad_to_deg(d.z) * 0.6, 0, -rad_to_deg(d.x) * 0.6), -1, 10))


# ------------------------------------------------------------ yeti (montaña de hielo)

## Yeti de peluche zombi: pelo blanco largo y desgreñado, cara, manos y pies azul pizarra, cuernos
## cortos, boca enorme con colmillos, carámbanos colgando del pelo y un piolet clavado en la espalda.
static func yeti_rig() -> Dictionary:
	var key: String = "yeti"
	if not MeshKit._toon_bear_cache.has(key):
		var fur := Color("#F1F5FA")
		var fur_d := Color("#C9D6E6")
		var skin := Color("#5E7FA8")
		var skin_d := Color("#3E5C84")
		var ice := Color("#9BE4FF")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.32, 0), Vector3(0.5, 0.52, 0.4), fur, Vector3.ZERO, -1, 28))
		_fur(tf, Vector3(0, 0.32, 0), Vector3(0.5, 0.52, 0.4), 46, fur, fur_d, -0.7, 1)
		# pecho azul pelado y costura
		t.append(_e(Vector3(0, 0.36, 0.26), Vector3(0.26, 0.3, 0.16), skin, Vector3(6, 0, 0), -1, 20))
		for k in 5:
			tl.append(_p(MeshKit.box(Vector3(0.12, 0.016, 0.02)), Vector3(0.04, 0.2 + k * 0.07, 0.41), THREAD, Vector3.ONE, Vector3(0, 0, 30 if k % 2 == 0 else -30), MeshKit.T_MATTE))
		GigantesNuevos._wound(tf, tl, Vector3(-0.26, 0.2, 0.32), Vector3(0, -30, 10))
		# carámbanos colgando del pelo de la barriga y de los costados
		for k in 7:
			var a: float = -1.2 + k * 0.4
			tl.append(MeshKit.cone(Vector3(sin(a) * 0.46, -0.08 - (k % 2) * 0.03, cos(a) * 0.34), 0.025, 0.14 + (k % 3) * 0.04, ice, Vector3(180, 0, 0), MeshKit.T_HARD))
		# piolet clavado en la espalda
		tl.append(_p(MeshKit.cylinder(0.025, 0.7, 8), Vector3(0.12, 0.55, -0.42), Color("#7A4A2A"), Vector3.ONE, Vector3(-55, 0, 15), MeshKit.T_HARD))
		tl.append(_p(MeshKit.box(Vector3(0.36, 0.05, 0.06)), Vector3(0.18, 0.75, -0.7), Color("#B8C2CE"), Vector3.ONE, Vector3(-55, 0, 15), MeshKit.T_HARD))
		tl.append(_p(MeshKit.box(Vector3(0.12, 0.08, 0.12)), Vector3(0.16, 0.74, -0.68), Color("#E2242F"), Vector3.ONE, Vector3(-55, 0, 15), MeshKit.T_MATTE))
		# cabeza: pelo por arriba, cara azul, cuernos, cejas de enfado
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.22, -0.02), Vector3(0.34, 0.32, 0.3), fur, Vector3.ZERO, -1, 24))
		_fur(hf, Vector3(0, 0.26, -0.04), Vector3(0.34, 0.3, 0.29), 24, fur, fur_d, 0.0, 7)
		h.append(_e(Vector3(0, 0.17, 0.18), Vector3(0.25, 0.22, 0.14), skin, Vector3.ZERO, -1, 20))
		for s in [-1.0, 1.0]:
			h.append(MeshKit.cone(Vector3(s * 0.24, 0.48, -0.04), 0.06, 0.2, BONE, Vector3(-10, 0, -s * 40), MeshKit.T_HARD))
			hl.append(_p(MeshKit.capsule(0.025, 0.17), Vector3(s * 0.11, 0.33, 0.3), skin_d, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
			hf.append(_e(Vector3(s * 0.05, 0.16, 0.32), Vector3(0.03, 0.025, 0.015), INK2, Vector3.ZERO, MeshKit.T_MATTE, 8))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.11, 0.25, 0.29), Vector3(0.11, 0.25, 0.29), 0.065)
		# pelo de la frente que cae sobre los ojos
		for k in 5:
			hf.append(_e(Vector3(-0.16 + k * 0.08, 0.4, 0.22), Vector3(0.05, 0.09, 0.04), fur if k % 2 else fur_d, Vector3(-30, 0, (k - 2) * 12), -1, 10))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.03, 0.1), Vector3(0.22, 0.08, 0.14), skin, Vector3.ZERO, -1, 16))
		jf.append(_e(Vector3(0, 0.02, 0.13), Vector3(0.17, 0.04, 0.1), Color("#3A0A1E"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.03, 0.22, 0.26, 7, 0.11)
		for s in [-1.0, 1.0]:
			jf.append(_e(Vector3(s * 0.17, -0.06, 0.08), Vector3(0.06, 0.05, 0.05), fur, Vector3.ZERO, -1, 10))
		# brazo largo y peludo con mano azul de garras de hielo
		var a2: Array = []
		var af: Array = []
		a2.append(_p(MeshKit.capsule(0.13, 0.5), Vector3(0, -0.22, 0), fur))
		a2.append(_p(MeshKit.capsule(0.12, 0.4), Vector3(0, -0.55, 0.02), fur))
		_fur(af, Vector3(0, -0.35, 0.0), Vector3(0.13, 0.4, 0.13), 14, fur, fur_d, -0.9, 3)
		a2.append(_e(Vector3(0, -0.8, 0.04), Vector3(0.14, 0.12, 0.12), skin, Vector3.ZERO, -1, 16))
		for k in 3:
			af.append(MeshKit.cone(Vector3(-0.07 + k * 0.07, -0.93, 0.09), 0.03, 0.14, ice, Vector3(180, 0, 0), MeshKit.T_HARD))
		af.append(_e(Vector3(0.1, -0.4, 0.09), Vector3(0.04, 0.05, 0.03), STUFF, Vector3.ZERO, -1, 10))
		var l: Array = []
		var lf: Array = []
		l.append(_p(MeshKit.capsule(0.15, 0.3), Vector3(0, -0.1, 0), fur))
		l.append(_e(Vector3(0, -0.24, 0.08), Vector3(0.15, 0.07, 0.21), skin, Vector3.ZERO, -1, 14))
		for k in 3:
			lf.append(MeshKit.cone(Vector3(-0.07 + k * 0.07, -0.25, 0.3), 0.025, 0.08, BONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, lf]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.32, 0.78, Vector3(0.5, 0.56, 0.0), 0.22, Vector3(0, 0.06, 0.2))


# ------------------------------------------------------------ murciélago (caverna)

## Murciélago de peluche zombi: cuerpo morado oscuro de terciopelo, orejas enormes con el
## interior rosa, hocico chato, colmillos largos y alas de fieltro rotas (los brazos: hueso y
## membrana con dedos); sus patitas con garras.
static func murcielago_rig() -> Dictionary:
	var key: String = "murcielago"
	if not MeshKit._toon_bear_cache.has(key):
		var fur := Color("#4A3A64")
		var fur_d := Color("#2E2442")
		var pink := Color("#D77A9E")
		var wing := Color("#3A2A4E")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.34, 0), Vector3(0.4, 0.46, 0.34), fur, Vector3.ZERO, -1, 26))
		t.append(_e(Vector3(0, 0.32, 0.2), Vector3(0.26, 0.32, 0.16), Color("#7A6494"), Vector3.ZERO, -1, 20))
		_fur(tf, Vector3(0, 0.6, 0.0), Vector3(0.36, 0.2, 0.3), 14, fur, fur_d, 0.0, 4)
		GigantesNuevos._wound(tf, tl, Vector3(0.2, 0.3, 0.32), Vector3(0, 25, -10))
		for k in 4:
			tl.append(_p(MeshKit.box(Vector3(0.1, 0.016, 0.02)), Vector3(-0.12, 0.42 + k * 0.06, 0.35), THREAD, Vector3.ONE, Vector3(0, 0, 30 if k % 2 == 0 else -30), MeshKit.T_MATTE))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.2, 0), Vector3(0.3, 0.27, 0.27), fur, Vector3.ZERO, -1, 24))
		for s in [-1.0, 1.0]:
			# orejas enormes, una rota y doblada
			var bent: bool = s > 0
			var tilt: float = -s * (62.0 if bent else 32.0)
			h.append(_e(Vector3(s * 0.26, 0.5, -0.02), Vector3(0.19, 0.25, 0.05), fur, Vector3(0, 0, tilt), -1, 16))
			h.append(MeshKit.cone(Vector3(s * (0.4 if bent else 0.36), 0.73 - (0.12 if bent else 0.0), -0.02), 0.09, 0.2, fur, Vector3(0, 0, tilt), MeshKit.T_CLOTH))
			hf.append(_e(Vector3(s * 0.26, 0.5, 0.03), Vector3(0.13, 0.19, 0.02), pink, Vector3(0, 0, tilt), -1, 12))
			# muescas del borde de la oreja
			hl.append(_e(Vector3(s * (0.34 if bent else 0.38), 0.42, 0.0), Vector3(0.05, 0.04, 0.06), Color("#120A18"), Vector3.ZERO, MeshKit.T_MATTE, 8))
			hl.append(_p(MeshKit.capsule(0.022, 0.15), Vector3(s * 0.11, 0.33, 0.25), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		# hocico chato de cerdito y nariz
		h.append(_e(Vector3(0, 0.14, 0.24), Vector3(0.1, 0.07, 0.06), pink, Vector3.ZERO, -1, 14))
		for s in [-1.0, 1.0]:
			hf.append(_e(Vector3(s * 0.035, 0.15, 0.3), Vector3(0.02, 0.025, 0.01), INK2, Vector3.ZERO, MeshKit.T_MATTE, 8))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.12, 0.25, 0.23), Vector3(0.12, 0.25, 0.23), 0.07)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.08), Vector3(0.17, 0.06, 0.12), fur, Vector3.ZERO, -1, 16))
		jf.append(_e(Vector3(0, 0.02, 0.11), Vector3(0.13, 0.03, 0.08), Color("#5A0A2A"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.03, 0.18, 0.18, 5, 0.06)
		for s in [-1.0, 1.0]:
			jf.append(MeshKit.cone(Vector3(s * 0.08, 0.1, 0.19), 0.025, 0.16, BONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		# ala: hueso del brazo, tres dedos y la membrana entre ellos (algo rota)
		var a2: Array = []
		var af: Array = []
		var al: Array = []
		a2.append(_p(MeshKit.capsule(0.07, 0.5), Vector3(0, -0.24, 0), fur))
		for k in 3:
			var ang: float = 10.0 + k * 22.0
			var dir := Vector3(sin(deg_to_rad(ang)), -cos(deg_to_rad(ang)), 0.0)
			var base := Vector3(0, -0.46, 0)
			a2.append(MeshKit.limb(base, base + dir * (0.55 - k * 0.08), 0.03, fur_d))
			af.append(MeshKit.cone(base + dir * (0.57 - k * 0.08), 0.03, 0.07, BONE, Vector3(0, 0, 180 + ang), MeshKit.T_HARD))
		af.append(_e(Vector3(0.16, -0.62, -0.01), Vector3(0.24, 0.3, 0.02), wing, Vector3(0, 0, 28), -1, 18))
		af.append(_e(Vector3(0.05, -0.35, -0.01), Vector3(0.12, 0.28, 0.02), wing, Vector3(0, 0, 8), -1, 14))
		al.append(_e(Vector3(0.2, -0.7, 0.01), Vector3(0.06, 0.05, 0.02), Color("#120A18"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		al.append(_e(Vector3(0.1, -0.52, 0.01), Vector3(0.04, 0.03, 0.02), Color("#120A18"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		var l: Array = []
		var lf: Array = []
		l.append(_p(MeshKit.capsule(0.1, 0.26), Vector3(0, -0.1, 0), fur))
		l.append(_e(Vector3(0, -0.22, 0.06), Vector3(0.11, 0.06, 0.14), fur_d, Vector3.ZERO, -1, 14))
		for k in 3:
			lf.append(MeshKit.cone(Vector3(-0.05 + k * 0.05, -0.23, 0.2), 0.02, 0.09, BONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af, al], "leg": [l, lf]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.72, Vector3(0.42, 0.52, 0.0), 0.2, Vector3(0, 0.05, 0.2))


# ------------------------------------------------------------ tiburón (fondo marino)

## Tiburón de peluche zombi, de pie sobre la cola: lomo gris azulado, barriga blanca, aleta en la
## espalda con un mordisco, agallas cosidas, morro con la boca enorme llena de dientes, un arpón
## clavado y las aletas del pecho de brazos.
static func tiburon_rig() -> Dictionary:
	var key: String = "tiburon"
	if not MeshKit._toon_bear_cache.has(key):
		var skin := Color("#6F8FAE")
		var skin_d := Color("#4E6E8E")
		var belly := Color("#F2F0EA")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.34, -0.02), Vector3(0.42, 0.52, 0.38), skin, Vector3(6, 0, 0), -1, 28))
		t.append(_e(Vector3(0, 0.3, 0.16), Vector3(0.3, 0.42, 0.24), belly, Vector3(6, 0, 0), -1, 22))
		# aleta de la espalda con mordisco
		t.append(_e(Vector3(0, 0.7, -0.34), Vector3(0.05, 0.3, 0.2), skin_d, Vector3(-35, 0, 0), -1, 16))
		tf.append(_e(Vector3(0, 0.9, -0.36), Vector3(0.06, 0.06, 0.06), Color("#2A1A22"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		# cola por detrás, en el suelo
		t.append(_e(Vector3(0, 0.05, -0.4), Vector3(0.14, 0.1, 0.22), skin, Vector3.ZERO, -1, 14))
		t.append(_e(Vector3(0, 0.18, -0.62), Vector3(0.05, 0.28, 0.12), skin_d, Vector3(-30, 0, 0), -1, 14))
		t.append(_e(Vector3(0, -0.02, -0.6), Vector3(0.05, 0.16, 0.1), skin_d, Vector3(40, 0, 0), -1, 12))
		# agallas cosidas
		for s in [-1.0, 1.0]:
			for k in 3:
				tl.append(_p(MeshKit.box(Vector3(0.015, 0.16, 0.02)), Vector3(s * 0.38, 0.6 - k * 0.02, 0.06 - k * 0.07), THREAD, Vector3.ONE, Vector3(0, 0, s * 12), MeshKit.T_MATTE))
		GigantesNuevos._wound(tf, tl, Vector3(-0.22, 0.22, 0.34), Vector3(0, -30, 10))
		# arpón clavado en el costado, con su cuerda
		tl.append(_p(MeshKit.cylinder(0.02, 0.8, 8), Vector3(0.44, 0.42, 0.1), Color("#8A6A4A"), Vector3.ONE, Vector3(0, 0, 70), MeshKit.T_HARD))
		tl.append(MeshKit.cone(Vector3(0.1, 0.32, 0.1), 0.05, 0.14, Color("#B8C2CE"), Vector3(0, 0, 90), MeshKit.T_HARD))
		tl.append(_p(MeshKit.cylinder(0.012, 0.5, 6), Vector3(0.86, 0.36, 0.1), Color("#E8D8A8"), Vector3.ONE, Vector3(0, 0, 20), MeshKit.T_MATTE))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# la cabeza es el morro: alargado hacia delante
		h.append(_e(Vector3(0, 0.18, 0.06), Vector3(0.34, 0.24, 0.36), skin, Vector3(-6, 0, 0), -1, 24))
		h.append(_e(Vector3(0, 0.08, 0.16), Vector3(0.28, 0.12, 0.28), belly, Vector3(-6, 0, 0), -1, 20))
		for s in [-1.0, 1.0]:
			hf.append(_e(Vector3(s * 0.06, 0.24, 0.4), Vector3(0.02, 0.015, 0.01), INK2, Vector3.ZERO, MeshKit.T_MATTE, 8))
			hl.append(_p(MeshKit.capsule(0.022, 0.16), Vector3(s * 0.17, 0.34, 0.24), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 58), MeshKit.T_MATTE))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.19, 0.26, 0.2), Vector3(0.19, 0.26, 0.2), 0.065)
		# fila de dientes de arriba
		for k in 9:
			var tx: float = -0.2 + k * 0.05
			hf.append(MeshKit.cone(Vector3(tx, 0.02, 0.36 - absf(tx) * 0.45), 0.022, 0.09 if k % 2 == 0 else 0.065, BONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.04, 0.12), Vector3(0.26, 0.07, 0.22), belly, Vector3.ZERO, -1, 18))
		jf.append(_e(Vector3(0, 0.01, 0.13), Vector3(0.21, 0.035, 0.17), Color("#7A0A22"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		GigantesNuevos._teeth(jf, 0.02, 0.3, 0.38, 9, 0.11)
		# aleta del pecho (brazo): ancha, plana y curvada, con costura
		var a2: Array = []
		var af: Array = []
		a2.append(_e(Vector3(0.02, -0.3, 0.0), Vector3(0.1, 0.36, 0.07), skin, Vector3(0, 0, 14), -1, 16))
		a2.append(_e(Vector3(0.08, -0.62, 0.0), Vector3(0.07, 0.18, 0.05), skin_d, Vector3(0, 0, 28), -1, 12))
		af.append(_e(Vector3(-0.02, -0.3, 0.05), Vector3(0.06, 0.28, 0.03), belly, Vector3(0, 0, 14), -1, 12))
		for k in 3:
			af.append(_p(MeshKit.box(Vector3(0.08, 0.014, 0.02)), Vector3(0.06, -0.2 - k * 0.12, 0.07), THREAD, Vector3.ONE, Vector3(0, 0, 30 if k % 2 == 0 else -30), MeshKit.T_MATTE))
		af.append(_e(Vector3(0.1, -0.45, 0.06), Vector3(0.04, 0.05, 0.03), STUFF, Vector3.ZERO, -1, 10))
		# patas: aletas de abajo, como pies
		var l: Array = []
		l.append(_e(Vector3(0, -0.12, 0.04), Vector3(0.11, 0.16, 0.12), skin, Vector3.ZERO, -1, 14))
		l.append(_e(Vector3(0, -0.24, 0.1), Vector3(0.12, 0.05, 0.2), skin_d, Vector3.ZERO, -1, 14))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.78, Vector3(0.42, 0.52, 0.08), 0.2, Vector3(0, 0.08, 0.16))
