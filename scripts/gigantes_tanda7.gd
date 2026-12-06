class_name GigantesTanda7
extends RefCounted
## Gigantes de los lados de los rincones de la tanda 7 (6 dic 2026): caballero de armadura en el
## castillo, capitán pirata en el barco, T-rex de juguete en el volcán y muñeco de nieve en el Polo
## Norte. Todos zombis y de peluche o juguete, con el estilo de GigantesNuevos (contorno de tinta,
## un ojo de botón cosido con una X y otro que brilla, heridas con relleno amarillo, costuras): miden
## ~1,5 de alto, miran hacia +Z y los brazos cuelgan hacia -Y desde el hombro (el manotazo los gira
## en X). El dragón ya lo tiene la montaña de cojines y el pulpo la playa: aquí no se repiten.

const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")


static func rig(look: String) -> Dictionary:
	match look:
		"caballero":
			return caballero_rig()
		"capitan":
			return capitan_rig()
		"trex":
			return trex_rig()
		"muneco_nieve":
			return muneco_nieve_rig()
	return MeshKit.toon_bear_rig(2)


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


## Puntadas en fila (costura) entre a y b
static func _stitch(out: Array, a: Vector3, b: Vector3, n: int, c: Color = THREAD) -> void:
	var d: Vector3 = b - a
	var yaw: float = rad_to_deg(atan2(d.y, d.x))
	for k in n:
		var at: Vector3 = a + d * (float(k) + 0.5) / float(n)
		out.append(_p(MeshKit.box(Vector3(0.016, 0.07, 0.016)), at, c, Vector3.ONE, Vector3(0, 0, yaw + 90 + (15 if k % 2 == 0 else -15)), MeshKit.T_MATTE))


# ------------------------------------------------------------ caballero (castillo)

## Caballero zombi: un osito de peluche dentro de una armadura abollada y oxidada. Peto con
## sobreveste roja rota (escudo de la torre dorada), yelmo con la visera levantada y la cara de
## peluche dentro (ojo de botón con X, ojo que brilla, costuras), orejas que asoman por agujeros
## del yelmo, penacho rojo deshilachado, guanteletes y una espada mellada en la mano derecha.
static func caballero_rig() -> Dictionary:
	var key: String = "caballero"
	if not MeshKit._toon_bear_cache.has(key):
		var steel := Color("#A8B0BC")
		var steel_d := Color("#6E7684")
		var rust := Color("#8E5A3A")
		var fur := Color("#8A5E3E")
		var fur_d := Color("#5E3E26")
		var tabard := Color("#B01E2C")
		var gold := Color("#E2B44C")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.3, 0), Vector3(0.45, 0.5, 0.37), steel, Vector3.ZERO, MeshKit.T_HARD, 26))
		# sobreveste roja por delante con el borde roto y el escudo de la torre
		tf.append(_e(Vector3(0, 0.2, 0.1), Vector3(0.38, 0.5, 0.3), tabard, Vector3.ZERO, MeshKit.T_MATTE, 22))
		for k in 5:
			tf.append(MeshKit.cone(Vector3(-0.28 + k * 0.14, -0.26, 0.26), 0.07, 0.12, tabard, Vector3(180 - 15, 0, (k - 2) * 8), MeshKit.T_MATTE))
		tl.append(_p(MeshKit.box(Vector3(0.14, 0.2, 0.02)), Vector3(0, 0.36, 0.395), gold, Vector3.ONE, Vector3(-12, 0, 0), MeshKit.T_HARD))
		for k in 3:
			tl.append(_p(MeshKit.box(Vector3(0.035, 0.05, 0.02)), Vector3(-0.05 + k * 0.05, 0.48, 0.38), gold, Vector3.ONE, Vector3(-12, 0, 0), MeshKit.T_HARD))
		tl.append(_p(MeshKit.box(Vector3(0.04, 0.07, 0.02)), Vector3(0, 0.31, 0.405), INK2, Vector3.ONE, Vector3(-12, 0, 0), MeshKit.T_MATTE))
		# cinturón con hebilla y gola de acero sobre los hombros
		tf.append(_p(MeshKit.cylinder(0.43, 0.07, 26), Vector3(0, 0.04, 0), Color("#3A2A1E"), Vector3(1, 1, 0.86), Vector3.ZERO, MeshKit.T_MATTE))
		tl.append(_p(MeshKit.box(Vector3(0.1, 0.08, 0.03)), Vector3(0, 0.04, 0.37), gold, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tf.append(_e(Vector3(0, 0.72, 0), Vector3(0.34, 0.1, 0.28), steel_d, Vector3.ZERO, MeshKit.T_HARD, 20))
		for s in [-1.0, 1.0]:
			tf.append(_e(Vector3(s * 0.4, 0.6, 0), Vector3(0.2, 0.14, 0.2), steel, Vector3(0, 0, s * -25), MeshKit.T_HARD, 16))
			tl.append(_e(Vector3(s * 0.44, 0.66, 0.05), Vector3(0.03, 0.03, 0.03), steel_d, Vector3.ZERO, MeshKit.T_HARD, 8))
		# abolladuras y óxido en el peto; un agujero con relleno
		for q in [Vector3(-0.3, 0.45, 0.2), Vector3(0.32, 0.18, 0.2), Vector3(0.15, -0.05, 0.3)]:
			tl.append(_e(q, Vector3(0.07, 0.05, 0.02), rust, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.T_MATTE, 10))
		GigantesNuevos._wound(tf, tl, Vector3(-0.2, 0.05, 0.33), Vector3(0, -20, 10))
		# cabeza: el yelmo con la visera subida y la cara de peluche asomando
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_p(MeshKit.cylinder(0.31, 0.46, 24, 0.29), Vector3(0, 0.2, 0), steel, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		h.append(_e(Vector3(0, 0.43, 0), Vector3(0.29, 0.12, 0.29), steel, Vector3.ZERO, MeshKit.T_HARD, 22))
		# hueco de la cara (peluche marrón dentro del yelmo)
		hf.append(_e(Vector3(0, 0.2, 0.2), Vector3(0.22, 0.17, 0.13), fur, Vector3.ZERO, -1, 18))
		hf.append(_e(Vector3(0, 0.13, 0.3), Vector3(0.1, 0.07, 0.06), Color("#C89A70"), Vector3.ZERO, -1, 12))
		hl.append(_e(Vector3(0, 0.17, 0.355), Vector3(0.04, 0.03, 0.02), INK2, Vector3.ZERO, MeshKit.T_HARD, 8))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.09, 0.25, 0.3), Vector3(0.09, 0.25, 0.3), 0.055)
		# marco de la cara y visera levantada con rendijas
		hf.append(_p(MeshKit.box(Vector3(0.5, 0.05, 0.08)), Vector3(0, 0.36, 0.28), steel_d, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(MeshKit.box(Vector3(0.52, 0.16, 0.06)), Vector3(0, 0.46, 0.25), steel, Vector3.ONE, Vector3(-55, 0, 0), MeshKit.T_HARD))
		for k in 2:
			hl.append(_p(MeshKit.box(Vector3(0.36, 0.015, 0.02)), Vector3(0, 0.45 + k * 0.04, 0.29 - k * 0.025), INK2, Vector3.ONE, Vector3(-55, 0, 0), MeshKit.T_MATTE))
		for s in [-1.0, 1.0]:
			hl.append(_e(Vector3(s * 0.28, 0.35, 0.18), Vector3(0.025, 0.025, 0.025), steel_d, Vector3.ZERO, MeshKit.T_HARD, 8))
			# orejas de peluche que salen por agujeros del yelmo
			h.append(_e(Vector3(s * 0.25, 0.5, 0.0), Vector3(0.1, 0.1, 0.06), fur, Vector3(0, 0, s * -20), -1, 14))
			hf.append(_e(Vector3(s * 0.25, 0.5, 0.04), Vector3(0.05, 0.05, 0.03), fur_d, Vector3(0, 0, s * -20), -1, 10))
			hl.append(_p(RinconesTanda7.torus(0.09, 0.015, 12, 4), Vector3(s * 0.23, 0.43, 0.0), steel_d, Vector3.ONE, Vector3(0, 0, s * -20), MeshKit.T_HARD))
		_stitch(hl, Vector3(-0.17, 0.33, 0.29), Vector3(-0.05, 0.31, 0.32), 3)
		# penacho rojo deshilachado y una abolladura en el yelmo
		for k in 7:
			hf.append(_e(Vector3(0, 0.55 + sin(k * 0.45) * 0.08, -0.06 - k * 0.05), Vector3(0.05, 0.07, 0.05), Color("#D8243A").darkened(k * 0.03), Vector3(-k * 12, 0, 0), -1, 10))
		hl.append(_e(Vector3(0.2, 0.3, 0.22), Vector3(0.05, 0.04, 0.02), rust, Vector3(0, 40, 0), MeshKit.T_MATTE, 8))
		# mandíbula: el morro de peluche con dientes, bajo el barboquejo
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.12), Vector3(0.16, 0.06, 0.1), fur, Vector3.ZERO, -1, 14))
		jf.append(_e(Vector3(0, 0.02, 0.16), Vector3(0.12, 0.03, 0.07), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.02, 0.21, 0.18, 5, 0.07)
		jf.append(_p(MeshKit.box(Vector3(0.36, 0.05, 0.06)), Vector3(0, -0.07, 0.12), steel_d, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# brazos: guardabrazo, codera y guantelete; la derecha con la espada mellada
		var a: Array = []
		var af: Array = []
		a.append(_p(MeshKit.capsule(0.1, 0.6), Vector3(0, -0.28, 0), steel, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		af.append(_e(Vector3(0, -0.32, 0.02), Vector3(0.12, 0.08, 0.12), steel_d, Vector3.ZERO, MeshKit.T_HARD, 14))
		a.append(_e(Vector3(0, -0.62, 0.02), Vector3(0.12, 0.1, 0.1), steel_d, Vector3.ZERO, MeshKit.T_HARD, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.68, 0.05), Vector3(-0.08 + k * 0.08, -0.8, 0.09), 0.03, steel, MeshKit.T_HARD))
		var ar: Array = a.duplicate()
		var arf: Array = af.duplicate()
		# espada: empuñadura, guarda, hoja con mellas y una gota de relleno pegada
		arf.append(_p(MeshKit.cylinder(0.025, 0.18, 10), Vector3(0, -0.66, 0.1), Color("#3A2A1E"), Vector3.ONE, Vector3(90, 0, 0), MeshKit.T_MATTE))
		arf.append(_p(MeshKit.box(Vector3(0.24, 0.04, 0.04)), Vector3(0, -0.66, 0.2), Color("#E2B44C"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		arf.append(_p(MeshKit.box(Vector3(0.07, 0.02, 0.62)), Vector3(0, -0.66, 0.52), Color("#DCE3EC"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		arf.append(MeshKit.cone(Vector3(0, -0.66, 0.86), 0.035, 0.08, Color("#DCE3EC"), Vector3(90, 0, 0), MeshKit.T_HARD))
		for k in 2:
			arf.append(_e(Vector3(0.035, -0.66, 0.4 + k * 0.2), Vector3(0.02, 0.025, 0.03), INK2, Vector3.ZERO, MeshKit.T_MATTE, 6))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.12, 0.28), Vector3(0, -0.1, 0), steel, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		l.append(_e(Vector3(0, -0.22, 0.06), Vector3(0.13, 0.07, 0.17), steel_d, Vector3.ZERO, MeshKit.T_HARD, 14))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.72, Vector3(0.48, 0.54, 0.0), 0.2, Vector3(0, 0.06, 0.18))


# ------------------------------------------------------------ capitán pirata (barco)

## Capitán pirata zombi: osito gris verdoso con casaca roja de botones dorados y chorrera blanca,
## tricornio negro con ribete dorado y la calavera de osito, parche en un ojo (el otro brilla),
## barba de algas, diente de oro, garfio en la mano derecha y pata de palo.
static func capitan_rig() -> Dictionary:
	var key: String = "capitan"
	if not MeshKit._toon_bear_cache.has(key):
		var fur := Color("#7E8E6E")
		var fur_d := Color("#56664A")
		var coat := Color("#A81E2A")
		var coat_d := Color("#6E1220")
		var gold := Color("#E8B83A")
		var white := Color("#F2EDE0")
		var hat := Color("#1E1A22")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.3, 0), Vector3(0.46, 0.5, 0.38), coat, Vector3.ZERO, -1, 26))
		# barriga de peluche asomando entre las solapas
		tf.append(_e(Vector3(0, 0.2, 0.18), Vector3(0.22, 0.34, 0.22), fur, Vector3.ZERO, -1, 18))
		for s in [-1.0, 1.0]:
			tf.append(_p(MeshKit.box(Vector3(0.1, 0.7, 0.04)), Vector3(s * 0.2, 0.28, 0.36), coat_d, Vector3.ONE, Vector3(-8, s * -20, 0), MeshKit.T_MATTE))
			for k in 4:
				tl.append(_e(Vector3(s * 0.27, 0.48 - k * 0.15, 0.33), Vector3(0.035, 0.035, 0.02), gold, Vector3(0, s * -25, 0), MeshKit.T_HARD, 10))
		# chorrera blanca y faja con hebilla de oro
		for k in 3:
			tf.append(_e(Vector3(0, 0.62 - k * 0.07, 0.3), Vector3(0.1 - k * 0.015, 0.04, 0.05), white, Vector3(-10, 0, 0), -1, 12))
		tf.append(_p(MeshKit.cylinder(0.44, 0.1, 26), Vector3(0, -0.02, 0), Color("#2A1E1A"), Vector3(1, 1, 0.88), Vector3.ZERO, MeshKit.T_MATTE))
		tl.append(_p(MeshKit.box(Vector3(0.13, 0.1, 0.03)), Vector3(0, -0.02, 0.39), gold, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# pistola de chispa en la faja
		tl.append(_p(MeshKit.box(Vector3(0.05, 0.16, 0.05)), Vector3(0.24, -0.04, 0.34), Color("#5A3A1E"), Vector3.ONE, Vector3(0, 0, 30), MeshKit.T_HARD))
		tl.append(_p(MeshKit.cylinder(0.02, 0.2, 8), Vector3(0.3, 0.06, 0.35), Color("#3A3A42"), Vector3.ONE, Vector3(0, 0, -60), MeshKit.T_HARD))
		GigantesNuevos._wound(tf, tl, Vector3(-0.14, 0.12, 0.38), Vector3(0, -15, 0))
		# algas y una estrella de mar pegadas a la casaca
		for k in 3:
			tl.append(_e(Vector3(-0.35 + k * 0.04, 0.0 - k * 0.08, 0.2), Vector3(0.03, 0.08, 0.02), Color("#3E7A3A"), Vector3(0, -50, 20 - k * 15), MeshKit.T_MATTE, 8))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.2, 0), Vector3(0.33, 0.3, 0.3), fur, Vector3.ZERO, -1, 24))
		hf.append(_e(Vector3(0, 0.12, 0.25), Vector3(0.14, 0.1, 0.09), Color("#B8C4A4"), Vector3.ZERO, -1, 14))
		hl.append(_e(Vector3(0, 0.17, 0.33), Vector3(0.045, 0.035, 0.025), INK2, Vector3.ZERO, MeshKit.T_HARD, 8))
		for s in [-1.0, 1.0]:
			h.append(_e(Vector3(s * 0.25, 0.42, -0.02), Vector3(0.1, 0.1, 0.06), fur, Vector3.ZERO, -1, 14))
			hf.append(_e(Vector3(s * 0.25, 0.42, 0.02), Vector3(0.05, 0.05, 0.03), fur_d, Vector3.ZERO, -1, 10))
		# ojo derecho que brilla; el izquierdo, bajo el parche (con la cinta en diagonal)
		h.append(_e(Vector3(0.11, 0.26, 0.26), Vector3(0.066, 0.063, 0.036), Color("#F4F0E6"), Vector3.ZERO, MeshKit.T_HARD, 16))
		hf.append(_e(Vector3(0.11, 0.26, 0.29), Vector3(0.026, 0.03, 0.012), Color("#FF1E2E"), Vector3.ZERO, MeshKit.T_GLOW, 10))
		hl.append(_e(Vector3(-0.11, 0.26, 0.27), Vector3(0.075, 0.07, 0.03), hat, Vector3.ZERO, MeshKit.T_MATTE, 14))
		hl.append(_p(MeshKit.box(Vector3(0.66, 0.025, 0.02)), Vector3(0.0, 0.3, 0.24), hat, Vector3.ONE, Vector3(0, 0, -18), MeshKit.T_MATTE))
		hl.append(_p(MeshKit.capsule(0.018, 0.14), Vector3(0.11, 0.36, 0.27), THREAD, Vector3.ONE, Vector3(-10, 0, -60), MeshKit.T_MATTE))
		_stitch(hl, Vector3(-0.05, 0.08, 0.3), Vector3(0.17, 0.12, 0.27), 4)
		# barba de algas
		for k in 6:
			hf.append(_e(Vector3(-0.15 + k * 0.06, -0.02 - absf(k - 2.5) * 0.01, 0.2), Vector3(0.03, 0.08, 0.03), Color("#3E7A3A").lightened((k % 2) * 0.1), Vector3(10, 0, (k - 2.5) * 8), -1, 8))
		# tricornio
		hf.append(_p(MeshKit.cylinder(0.42, 0.06, 3), Vector3(0, 0.42, 0.0), hat, Vector3(1, 1, 1), Vector3(0, 30, 0), MeshKit.T_MATTE))
		hf.append(_e(Vector3(0, 0.5, 0), Vector3(0.25, 0.13, 0.23), hat, Vector3.ZERO, MeshKit.T_MATTE, 18))
		for q in 3:
			var ang: float = deg_to_rad(30 + q * 120)
			hl.append(_p(MeshKit.box(Vector3(0.5, 0.03, 0.03)), Vector3(sin(ang + PI / 3.0) * 0.21, 0.455, cos(ang + PI / 3.0) * 0.21), gold, Vector3.ONE, Vector3(0, rad_to_deg(ang + PI / 3.0) + 90, 0), MeshKit.T_HARD))
		# calavera de osito en el ala delantera
		hl.append(_e(Vector3(0, 0.5, 0.25), Vector3(0.05, 0.05, 0.02), white, Vector3.ZERO, MeshKit.T_MATTE, 10))
		for s in [-1.0, 1.0]:
			hl.append(_e(Vector3(s * 0.04, 0.545, 0.245), Vector3(0.018, 0.018, 0.01), white, Vector3.ZERO, MeshKit.T_MATTE, 8))
			hl.append(_p(MeshKit.box(Vector3(0.12, 0.014, 0.01)), Vector3(0, 0.46, 0.255), white, Vector3.ONE, Vector3(0, 0, s * 30), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.1), Vector3(0.17, 0.06, 0.11), fur, Vector3.ZERO, -1, 14))
		jf.append(_e(Vector3(0, 0.02, 0.15), Vector3(0.13, 0.03, 0.07), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.02, 0.2, 0.2, 5, 0.07)
		jf.append(MeshKit.cone(Vector3(0.05, 0.05, 0.19), 0.022, 0.06, gold, Vector3.ZERO, MeshKit.T_HARD))
		# brazos: manga roja con puño blanco; la mano izquierda de peluche y la derecha, un garfio
		var a: Array = []
		var af: Array = []
		a.append(_p(MeshKit.capsule(0.1, 0.58), Vector3(0, -0.27, 0), coat))
		af.append(_p(MeshKit.cylinder(0.12, 0.1, 16), Vector3(0, -0.5, 0.0), white, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		for k in 2:
			af.append(_e(Vector3(0, -0.53, 0.11), Vector3(0.025, 0.025, 0.015), gold, Vector3.ZERO, MeshKit.T_HARD, 8))
		var ar: Array = a.duplicate()
		var arf: Array = af.duplicate()
		a.append(_e(Vector3(0, -0.62, 0.02), Vector3(0.12, 0.1, 0.1), fur, Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.68, 0.05), Vector3(-0.08 + k * 0.08, -0.8, 0.08), 0.03, Color("#F4ECD2"), MeshKit.T_HARD))
		arf.append(_p(MeshKit.cylinder(0.08, 0.1, 14, 0.1), Vector3(0, -0.6, 0), Color("#5A3A1E"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		arf.append(MeshKit.limb(Vector3(0, -0.64, 0), Vector3(0, -0.78, 0.0), 0.025, Color("#C8CCD4"), MeshKit.T_HARD))
		arf.append(_p(RinconesTanda7.torus(0.09, 0.025, 16, 6), Vector3(0, -0.86, 0.08), Color("#C8CCD4"), Vector3.ONE, Vector3(0, 90, 0), MeshKit.T_HARD))
		arf.append(MeshKit.cone(Vector3(0, -0.8, 0.17), 0.02, 0.06, Color("#C8CCD4"), Vector3(-30, 0, 0), MeshKit.T_HARD))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.12, 0.28), Vector3(0, -0.1, 0), Color("#2A1E1A")))
		l.append(_e(Vector3(0, -0.22, 0.06), Vector3(0.13, 0.07, 0.17), Color("#1A1418"), Vector3.ZERO, MeshKit.T_HARD, 14))
		l.append(_p(MeshKit.box(Vector3(0.09, 0.06, 0.03)), Vector3(0, -0.2, 0.2), gold, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		var lr: Array = []
		lr.append(_p(MeshKit.capsule(0.12, 0.16), Vector3(0, -0.02, 0), Color("#2A1E1A")))
		lr.append(_p(MeshKit.cylinder(0.05, 0.22, 10, 0.035), Vector3(0, -0.18, 0.02), Color("#B08A5A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		lr.append(_p(MeshKit.cylinder(0.065, 0.03, 10), Vector3(0, -0.08, 0.02), Color("#3A3A42"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "arm_r": [ar, arf], "leg": [l, []], "leg_r": [lr, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.72, Vector3(0.46, 0.52, 0.0), 0.2, Vector3(0, 0.05, 0.16))


# ------------------------------------------------------------ T-rex (volcán)

## T-rex de peluche zombi: verde con la tripa amarilla, cabezota con un ojo de botón con X y otro
## que brilla bajo una ceja de pinchos, mandíbula enorme con dos filas de dientes, crestas en el
## lomo, cola gorda hacia atrás, brazos cortos con tres garras y costuras con relleno.
static func trex_rig() -> Dictionary:
	var key: String = "trex"
	if not MeshKit._toon_bear_cache.has(key):
		var skin := Color("#4E9A3A")
		var skin_d := Color("#2E6A2A")
		var belly := Color("#E8D88A")
		var spike := Color("#E2742A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.3, -0.05), Vector3(0.44, 0.52, 0.42), skin, Vector3(-8, 0, 0), -1, 26))
		tf.append(_e(Vector3(0, 0.22, 0.2), Vector3(0.3, 0.42, 0.22), belly, Vector3(-8, 0, 0), -1, 20))
		for k in 5:
			tl.append(_p(MeshKit.box(Vector3(0.26 - absf(k - 2) * 0.03, 0.015, 0.02)), Vector3(0, 0.0 + k * 0.11, 0.4 - absf(k - 2) * 0.01), Color("#B8A860"), Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_MATTE))
		# cola gorda hacia atrás y crestas por el lomo y la cola
		for k in 6:
			var u: float = float(k) / 5.0
			tf.append(_e(Vector3(0, 0.05 - u * 0.12, -0.4 - u * 0.55), Vector3(0.28 - u * 0.2, 0.26 - u * 0.18, 0.2), skin, Vector3(10, 0, 0), -1, 16))
			tl.append(MeshKit.cone(Vector3(0, 0.3 - u * 0.25, -0.42 - u * 0.55), 0.05 - u * 0.02, 0.12 - u * 0.05, spike, Vector3(-20, 0, 0), MeshKit.T_HARD))
		for k in 4:
			tl.append(MeshKit.cone(Vector3(0, 0.8 - k * 0.12, -0.25 - k * 0.07), 0.06, 0.15, spike, Vector3(-30 - k * 10, 0, 0), MeshKit.T_HARD))
		GigantesNuevos._wound(tf, tl, Vector3(0.2, 0.32, 0.34), Vector3(0, 25, -10))
		_stitch(tl, Vector3(-0.3, 0.45, 0.25), Vector3(-0.1, 0.62, 0.32), 4)
		for q in [Vector3(-0.32, 0.15, 0.26), Vector3(0.36, 0.5, 0.1)]:
			tl.append(_e(q, Vector3(0.05, 0.04, 0.02), skin_d, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.T_MATTE, 10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# cabezota alargada hacia delante, con el morro y las narices
		h.append(_e(Vector3(0, 0.22, 0.12), Vector3(0.3, 0.24, 0.42), skin, Vector3(-5, 0, 0), -1, 24))
		hf.append(_e(Vector3(0, 0.17, 0.45), Vector3(0.22, 0.14, 0.16), skin, Vector3.ZERO, -1, 18))
		for s in [-1.0, 1.0]:
			hl.append(_e(Vector3(s * 0.07, 0.24, 0.58), Vector3(0.025, 0.02, 0.015), INK2, Vector3.ZERO, MeshKit.T_MATTE, 8))
			# ceja de pinchos sobre cada ojo
			for k in 3:
				hl.append(MeshKit.cone(Vector3(s * (0.12 + k * 0.04), 0.4 - k * 0.01, 0.2 - k * 0.04), 0.022, 0.07, spike, Vector3(-40, 0, -s * 20), MeshKit.T_HARD))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.16, 0.32, 0.27), Vector3(0.16, 0.32, 0.27), 0.065)
		# dientes de arriba, grandes y desiguales
		for k in 9:
			var x: float = -0.18 + k * 0.045
			var big: float = 0.1 if k % 3 == 0 else 0.065
			hf.append(MeshKit.cone(Vector3(x, 0.04, 0.5 - absf(x) * 0.6), 0.022, big, Color("#F4ECD2"), Vector3(180, 0, 0), MeshKit.T_HARD))
		_stitch(hl, Vector3(-0.2, 0.42, 0.05), Vector3(0.18, 0.44, 0.08), 6)
		GigantesNuevos._wound(hf, hl, Vector3(0.22, 0.2, 0.33), Vector3(0, 40, 0), 6)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.04, 0.26), Vector3(0.24, 0.07, 0.32), skin, Vector3.ZERO, -1, 18))
		jf.append(_e(Vector3(0, 0.0, 0.3), Vector3(0.18, 0.035, 0.24), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		jf.append(_e(Vector3(0, 0.0, 0.25), Vector3(0.08, 0.03, 0.14), Color("#C83A5A"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		for k in 8:
			var x2: float = -0.16 + k * 0.045
			jf.append(MeshKit.cone(Vector3(x2, 0.03, 0.52 - absf(x2) * 0.7), 0.02, 0.07, Color("#F4ECD2"), Vector3.ZERO, MeshKit.T_HARD))
		# baba verde colgando
		jf.append(MeshKit.limb(Vector3(0.08, 0.0, 0.5), Vector3(0.09, -0.14, 0.52), 0.015, Color("#B6FF3B"), MeshKit.T_GLOW))
		# brazos cortos con tres garras (los del manotazo)
		var a: Array = []
		var af: Array = []
		a.append(_p(MeshKit.capsule(0.085, 0.46), Vector3(0, -0.2, 0.02), skin))
		a.append(_e(Vector3(0, -0.46, 0.04), Vector3(0.1, 0.08, 0.09), skin, Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.cone(Vector3(-0.05 + k * 0.05, -0.55, 0.07), 0.022, 0.1, Color("#F4ECD2"), Vector3(160, 0, (k - 1) * 12), MeshKit.T_HARD))
		af.append(_e(Vector3(0.06, -0.22, 0.08), Vector3(0.04, 0.05, 0.02), skin_d, Vector3.ZERO, MeshKit.T_MATTE, 8))
		var l: Array = []
		var lf: Array = []
		l.append(_e(Vector3(0, -0.02, 0), Vector3(0.15, 0.2, 0.17), skin, Vector3.ZERO, -1, 16))
		l.append(_e(Vector3(0, -0.22, 0.08), Vector3(0.14, 0.07, 0.2), skin_d, Vector3.ZERO, -1, 14))
		for k in 3:
			lf.append(MeshKit.cone(Vector3(-0.07 + k * 0.07, -0.24, 0.28), 0.025, 0.08, Color("#F4ECD2"), Vector3(90, 0, 0), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, lf]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.74, Vector3(0.4, 0.5, 0.18), 0.22, Vector3(0, 0.06, 0.06))


# ------------------------------------------------------------ muñeco de nieve (Polo Norte)

## Muñeco de nieve zombi: bolas de nieve sucias y agrietadas, sombrero de copa abollado con una
## ramita de acebo, bufanda de rayas rota, ojo de carbón con una X cosida y otro de hielo rojo que
## brilla, zanahoria podrida torcida, boca de carbones afilados, brazos de rama con dedos de ramita y
## nieve sucia que gotea. Las piernas son dos bolas de nieve.
static func muneco_nieve_rig() -> Dictionary:
	var key: String = "muneco_nieve"
	if not MeshKit._toon_bear_cache.has(key):
		var snow := Color("#EEF4FA")
		var snow_d := Color("#B8C8D8")
		var dirt := Color("#8A8478")
		var coal := Color("#1E1C22")
		var twig := Color("#6A4A2A")
		var scarf := Color("#2E8A3A")
		var scarf2 := Color("#D8243A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.22, 0), Vector3(0.48, 0.44, 0.44), snow, Vector3.ZERO, MeshKit.T_SOFT, 26))
		t.append(_e(Vector3(0, 0.7, 0), Vector3(0.36, 0.32, 0.34), snow, Vector3.ZERO, MeshKit.T_SOFT, 24))
		# botones de carbón y grietas con nieve sucia
		for k in 3:
			tl.append(_e(Vector3(0, 0.5 + k * 0.13 - 0.3 * float(k == 0), 0.32 + float(k == 0) * 0.1), Vector3(0.05, 0.05, 0.03), coal, Vector3.ZERO, MeshKit.T_HARD, 10))
		for q in [Vector3(-0.3, 0.1, 0.3), Vector3(0.28, 0.32, 0.32), Vector3(0.1, 0.0, 0.43)]:
			tl.append(_e(q, Vector3(0.09, 0.06, 0.02), dirt, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.T_MATTE, 10))
		for k in 5:
			tl.append(_p(MeshKit.box(Vector3(0.02, 0.1, 0.02)), Vector3(0.2 + k * 0.03, 0.15 - k * 0.07, 0.38 - k * 0.02), Color("#7A8898"), Vector3.ONE, Vector3(0, 0, 25 * (1 if k % 2 == 0 else -1)), MeshKit.T_MATTE))
		# carámbanos sucios colgando de la bola de arriba
		for k in 5:
			tf.append(MeshKit.cone(Vector3(-0.22 + k * 0.11, 0.42, 0.24 - absf(k - 2) * 0.03), 0.025, 0.08 + (k % 2) * 0.05, Color("#CFE6F4"), Vector3(180, 0, 0), MeshKit.T_HARD))
		# bufanda rota a rayas
		tf.append(_p(RinconesTanda7.torus(0.3, 0.07, 22, 8), Vector3(0, 0.98, 0), scarf, Vector3(1, 1, 0.95), Vector3.ZERO, MeshKit.T_CLOTH))
		for k in 4:
			tl.append(_p(MeshKit.box(Vector3(0.05, 0.13, 0.17)), Vector3(cos(k * 1.6) * 0.3, 0.98, sin(k * 1.6) * 0.3), scarf2, Vector3.ONE, Vector3(0, -rad_to_deg(k * 1.6), 0), MeshKit.T_MATTE))
		tf.append(_p(MeshKit.box(Vector3(0.12, 0.36, 0.04)), Vector3(0.2, 0.8, 0.3), scarf, Vector3.ONE, Vector3(-10, 0, 12), MeshKit.T_CLOTH))
		for k in 3:
			tl.append(_p(MeshKit.box(Vector3(0.025, 0.06, 0.04)), Vector3(0.155 + k * 0.03, 0.6, 0.33), scarf2, Vector3.ONE, Vector3(0, 0, 12), MeshKit.T_MATTE))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.2, 0), Vector3(0.28, 0.26, 0.27), snow, Vector3.ZERO, MeshKit.T_SOFT, 24))
		# ojo de carbón con X cosida (izquierda) y ojo de hielo rojo que brilla (derecha)
		hl.append(_e(Vector3(-0.1, 0.27, 0.24), Vector3(0.06, 0.06, 0.03), coal, Vector3.ZERO, MeshKit.T_HARD, 12))
		for s2 in [-1.0, 1.0]:
			hl.append(_p(MeshKit.box(Vector3(0.09, 0.012, 0.012)), Vector3(-0.1, 0.27, 0.27), Color("#E8E0D0"), Vector3.ONE, Vector3(0, 0, 45 * s2), MeshKit.T_MATTE))
		h.append(_e(Vector3(0.1, 0.28, 0.22), Vector3(0.07, 0.065, 0.04), Color("#DDF2FF"), Vector3.ZERO, MeshKit.T_HARD, 14))
		hf.append(_e(Vector3(0.1, 0.28, 0.255), Vector3(0.03, 0.035, 0.012), Color("#FF1E2E"), Vector3.ZERO, MeshKit.T_GLOW, 10))
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.018, 0.12), Vector3(s * 0.1, 0.37, 0.24), coal, Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		# zanahoria torcida y podrida (con manchas)
		hf.append(MeshKit.limb(Vector3(0, 0.19, 0.25), Vector3(0.04, 0.15, 0.48), 0.04, Color("#E8742A"), -1, Vector3.ONE))
		hl.append(_e(Vector3(0.02, 0.17, 0.38), Vector3(0.03, 0.02, 0.02), Color("#6A4A2A"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		for k in 3:
			hl.append(_p(MeshKit.box(Vector3(0.03, 0.005, 0.005)), Vector3(0.02, 0.19, 0.3 + k * 0.05), Color("#A8501A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		# grieta con nieve sucia en la frente
		_stitch(hl, Vector3(-0.08, 0.42, 0.18), Vector3(0.08, 0.38, 0.22), 4)
		# sombrero de copa abollado con acebo
		hf.append(_p(MeshKit.cylinder(0.32, 0.03, 22), Vector3(0, 0.41, -0.02), coal, Vector3.ONE, Vector3(-8, 0, 6), MeshKit.T_MATTE))
		hf.append(_p(MeshKit.cylinder(0.2, 0.34, 20, 0.22), Vector3(0.02, 0.58, -0.04), coal, Vector3.ONE, Vector3(-8, 0, 10), MeshKit.T_MATTE))
		hl.append(_p(MeshKit.cylinder(0.205, 0.06, 20), Vector3(0.0, 0.47, -0.03), scarf2, Vector3.ONE, Vector3(-8, 0, 8), MeshKit.T_MATTE))
		for s in [-1.0, 1.0]:
			hl.append(_e(Vector3(0.12 + s * 0.05, 0.49, 0.14), Vector3(0.05, 0.02, 0.03), scarf, Vector3(0, 0, s * 30), MeshKit.T_MATTE, 8))
		hl.append(_e(Vector3(0.12, 0.5, 0.16), Vector3(0.022, 0.022, 0.022), scarf2, Vector3.ZERO, MeshKit.T_HARD, 8))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.12), Vector3(0.17, 0.07, 0.11), snow, Vector3.ZERO, MeshKit.T_SOFT, 14))
		jf.append(_e(Vector3(0, 0.02, 0.16), Vector3(0.13, 0.03, 0.07), Color("#2A1A2A"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		# dientes de carbón afilados
		for k in 6:
			var x: float = -0.12 + k * 0.048
			jf.append(MeshKit.cone(Vector3(x, 0.03, 0.21 - absf(x) * 0.4), 0.022, 0.06 + (k % 2) * 0.03, coal, Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_e(Vector3(0.05, -0.08, 0.2), Vector3(0.02, 0.05, 0.02), Color("#A8C8E0"), Vector3.ZERO, MeshKit.T_HARD, 8))
		# brazos de rama con dedos de ramita y nieve pegada
		var a: Array = []
		var af: Array = []
		a.append(MeshKit.limb(Vector3(0, 0, 0), Vector3(0.02, -0.62, 0.04), 0.045, twig, MeshKit.T_MATTE))
		af.append(MeshKit.limb(Vector3(0.01, -0.3, 0.02), Vector3(0.12, -0.42, 0.04), 0.025, twig, MeshKit.T_MATTE))
		for k in 3:
			af.append(MeshKit.limb(Vector3(0.02, -0.62, 0.04), Vector3(-0.07 + k * 0.07, -0.8, 0.09), 0.02, twig, MeshKit.T_MATTE))
		af.append(_e(Vector3(0.0, -0.2, 0.03), Vector3(0.06, 0.04, 0.05), snow, Vector3.ZERO, MeshKit.T_SOFT, 10))
		var l: Array = []
		l.append(_e(Vector3(0, -0.12, 0.02), Vector3(0.16, 0.14, 0.18), snow_d, Vector3.ZERO, MeshKit.T_SOFT, 16))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 1.12, Vector3(0.36, 0.78, 0.0), 0.2, Vector3(0, 0.06, 0.16))
