class_name GigantesTanda6
extends RefCounted
## Gigantes de los lados de los rincones 14 a 17 (6 dic 2026): tostadora zombi en la cocina,
## payaso de feria en la feria nocturna, calabaza gigante en la casa encantada y grúa de gancho en
## la fábrica de juguetes. Mismo esqueleto y estilo que los de GigantesNuevos (dibujos animados con
## contorno de tinta, un ojo de botón cosido y otro que brilla, heridas con relleno): miden ~1,5
## de alto y miran hacia +Z; los brazos cuelgan hacia -Y desde el hombro (el manotazo los gira en X).


const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")
const CHROME := Color("#DCE3EC")
const MOUTH := Color("#4A0A14")


static func rig(look: String) -> Dictionary:
	match look:
		"tostadora":
			return tostadora_rig()
		"payaso_feria":
			return payaso_rig()
		"calabaza":
			return calabaza_rig()
		"grua":
			return grua_rig()
	return MeshKit.toon_bear_rig(2)


static func _e(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _p(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


static func _box(sz: Vector3) -> BoxMesh:
	return MeshKit.box(sz)


## Guante de horno acolchado (rojo a cuadros) al final de un brazo
static func _mitt(a: Array, af: Array, y: float, c: Color) -> void:
	a.append(_e(Vector3(0, y, 0.02), Vector3(0.14, 0.16, 0.1), c, Vector3.ZERO, -1, 16))
	a.append(_e(Vector3(0.1, y + 0.06, 0.04), Vector3(0.05, 0.08, 0.05), c, Vector3(0, 0, -30), -1, 10))
	for k in 3:
		af.append(_p(_box(Vector3(0.24, 0.012, 0.012)), Vector3(0, y - 0.08 + k * 0.08, 0.1), c.darkened(0.35), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
	af.append(_p(_box(Vector3(0.22, 0.05, 0.15)), Vector3(0, y + 0.17, 0.02), Color("#F4F0E6"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))


# ------------------------------------------------------------ tostadora (cocina)

## Tostadora zombi: cuerpo cromado y abollado con franjas rojas de los años 50, palanca a un lado
## y rueda del tostado; la cabeza es la parte de arriba con las dos ranuras de las que asoman dos
## tostadas quemadas; la boca es la bandeja de las migas, que se abre con dientes de corteza.
## Brazos de cable enrollado con manoplas de horno y pies de goma. Escupe tostadas (main.gd).
static func tostadora_rig() -> Dictionary:
	var key: String = "tostadora"
	if not MeshKit._toon_bear_cache.has(key):
		var red := Color("#D8243A")
		var chrome := CHROME
		var dark := Color("#2E3038")
		var toast := Color("#C98A44")
		var burnt := Color("#4A2A16")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_p(_box(Vector3(0.86, 0.6, 0.56)), Vector3(0, 0.3, 0), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for sx in [-1.0, 1.0]:
			t.append(_p(MeshKit.cylinder(0.28, 0.6, 18), Vector3(sx * 0.43, 0.3, 0), chrome, Vector3(0.35, 1, 1), Vector3.ZERO, MeshKit.T_HARD))
		tf.append(_p(_box(Vector3(0.9, 0.08, 0.6)), Vector3(0, 0.12, 0), red, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tf.append(_p(_box(Vector3(0.9, 0.03, 0.6)), Vector3(0, 0.2, 0), red, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# abolladuras y quemaduras
		for q in [Vector3(0.25, 0.42, 0.285), Vector3(-0.3, 0.28, 0.285)]:
			tl.append(_e(q, Vector3(0.08, 0.06, 0.02), Color("#3A2A22"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		tl.append(_e(Vector3(0.05, 0.35, 0.29), Vector3(0.06, 0.05, 0.015), Color("#9AA4B2"), Vector3.ZERO, MeshKit.T_HARD, 10))
		# rueda del tostado y palanca (a la derecha)
		tf.append(_p(MeshKit.cylinder(0.07, 0.05, 16), Vector3(0.6, 0.22, 0.1), dark, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		tf.append(_p(_box(Vector3(0.04, 0.32, 0.04)), Vector3(0.62, 0.4, -0.1), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tf.append(_p(_box(Vector3(0.1, 0.06, 0.14)), Vector3(0.66, 0.42, -0.1), red, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		GigantesNuevos._wound(tf, tl, Vector3(-0.18, 0.12, 0.29), Vector3(0, 0, 10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# parte de arriba: tapa redondeada con dos ranuras y dos tostadas quemadas asomando
		h.append(_p(_box(Vector3(0.86, 0.22, 0.56)), Vector3(0, 0.08, 0), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for sx2 in [-1.0, 1.0]:
			h.append(_p(MeshKit.cylinder(0.28, 0.22, 18), Vector3(sx2 * 0.43, 0.08, 0), chrome, Vector3(0.35, 1, 1), Vector3.ZERO, MeshKit.T_HARD))
		h.append(_p(MeshKit.cylinder(0.28, 0.86, 22), Vector3(0, 0.19, 0), chrome, Vector3(1, 1, 1), Vector3(0, 0, 90), MeshKit.T_HARD))
		for q in 2:
			var z: float = -0.1 + q * 0.2
			hl.append(_p(_box(Vector3(0.6, 0.06, 0.07)), Vector3(0, 0.46, z), INK2, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
			hf.append(_p(_box(Vector3(0.3, 0.34, 0.05)), Vector3(-0.17 + q * 0.34, 0.6 - q * 0.06, z), toast, Vector3.ONE, Vector3(0, 0, -6 + q * 10), MeshKit.T_MATTE))
			hf.append(_e(Vector3(-0.17 + q * 0.34, 0.77 - q * 0.06, z), Vector3(0.16, 0.06, 0.03), burnt, Vector3(0, 0, -6 + q * 10), MeshKit.T_MATTE, 12))
		# humo negro de quemado
		for q in 3:
			hf.append(_e(Vector3(-0.1 + q * 0.12, 0.92 + q * 0.08, -0.05), Vector3.ONE * (0.07 + q * 0.025), Color("#3A3A40"), Vector3.ZERO, MeshKit.T_COTTON, 10))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.18, 0.12, 0.29), Vector3(0.18, 0.12, 0.29), 0.085)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.02, 0.18), Vector3(s * 0.18, 0.26, 0.3), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		# boca: la bandeja de las migas, con dientes de corteza y migas
		var j: Array = []
		var jf: Array = []
		j.append(_p(_box(Vector3(0.6, 0.06, 0.2)), Vector3(0, -0.04, 0.12), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_e(Vector3(0, 0.0, 0.1), Vector3(0.26, 0.04, 0.08), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.0, 0.2, 0.5, 7, 0.09)
		for q in 5:
			jf.append(_e(Vector3(-0.2 + q * 0.1, 0.0, 0.2), Vector3(0.03, 0.02, 0.03), toast, Vector3.ZERO, MeshKit.T_MATTE, 6))
		# brazos de cable negro enrollado con manopla de horno
		var a: Array = []
		var af: Array = []
		for k in 6:
			a.append(_e(Vector3(0, -0.05 - k * 0.085, 0), Vector3(0.06, 0.05, 0.06), Color("#1E1E24"), Vector3(0, 0, 15 if k % 2 == 0 else -15), MeshKit.T_HARD, 10))
		_mitt(a, af, -0.66, Color("#D8243A"))
		var l: Array = []
		l.append(_p(MeshKit.capsule(0.07, 0.22), Vector3(0, -0.08, 0), Color("#1E1E24")))
		l.append(_e(Vector3(0, -0.2, 0.06), Vector3(0.14, 0.06, 0.18), Color("#2E3038"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.26, 0.6, Vector3(0.5, 0.42, 0.0), 0.22, Vector3(0, -0.06, 0.2))


# ------------------------------------------------------------ payaso de feria (feria nocturna)

## Payaso de feria de trapo zombi: barriga a rombos de colores con botones gordos, gorguera
## blanca, cara de maquillaje blanco cuarteado, nariz roja, pelo verde de lana a mechones y
## bombín pequeño; boca enorme pintada de rojo con dientes afilados. Mangas a rayas con guantes
## blancos (uno con un globo deshinchado atado) y zapatones.
static func payaso_rig() -> Dictionary:
	var key: String = "payaso_feria"
	if not MeshKit._toon_bear_cache.has(key):
		var suit := [Color("#E8344E"), Color("#FFD23F"), Color("#2F8EE8"), Color("#3FBF5F")]
		var white := Color("#F4F0E6")
		var face := Color("#F2EEE4")
		var hair := Color("#3FD86A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_e(Vector3(0, 0.3, 0), Vector3(0.42, 0.46, 0.36), suit[0], Vector3.ZERO, MeshKit.T_CLOTH, 26))
		# rombos de colores sobre la barriga
		for q in 9:
			var a: float = -0.9 + (q % 3) * 0.9
			var y: float = 0.08 + (q / 3) * 0.2
			var c: Color = suit[1 + (q % 3)]
			tf.append(_p(_box(Vector3(0.12, 0.12, 0.02)), Vector3(sin(a * 0.6) * 0.37, y, cos(a * 0.6) * 0.31 + 0.02), c, Vector3.ONE, Vector3(0, rad_to_deg(a * 0.6), 45), MeshKit.T_MATTE))
		for q in 3:
			tl.append(_e(Vector3(0, 0.15 + q * 0.17, 0.36 - absf(q - 1) * 0.02), Vector3(0.06, 0.06, 0.03), [suit[1], suit[2], suit[3]][q], Vector3.ZERO, MeshKit.T_HARD, 12))
		# gorguera de volantes
		for q in 12:
			var a2: float = q * TAU / 12.0
			tf.append(_e(Vector3(cos(a2) * 0.26, 0.7, sin(a2) * 0.22), Vector3(0.11, 0.06, 0.09), white, Vector3(0, -rad_to_deg(a2), 25), MeshKit.T_CLOTH, 10))
		GigantesNuevos._wound(tf, tl, Vector3(0.2, 0.2, 0.32), Vector3(0, 30, 10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_e(Vector3(0, 0.22, 0), Vector3(0.3, 0.32, 0.28), face, Vector3.ZERO, -1, 26))
		# grietas del maquillaje
		for q in 4:
			hl.append(_p(_box(Vector3(0.012, 0.09, 0.01)), Vector3(-0.2 + q * 0.13, 0.38 - (q % 2) * 0.1, 0.25 - absf(q - 1.5) * 0.03), Color("#8A7A70"), Vector3.ONE, Vector3(0, 0, -30 + q * 20), MeshKit.T_MATTE))
		# nariz roja gorda que brilla un poco
		hf.append(_e(Vector3(0, 0.2, 0.3), Vector3(0.08, 0.075, 0.07), Color("#FF1E2E"), Vector3.ZERO, MeshKit.T_HARD, 16))
		# pelo de lana verde a mechones a los lados y bombín
		for sx in [-1.0, 1.0]:
			for k in 5:
				h.append(_e(Vector3(sx * (0.26 + (k % 2) * 0.06), 0.2 + k * 0.07, -0.05 + (k % 3) * 0.04), Vector3(0.1, 0.08, 0.1), hair.darkened(0.08 * (k % 2)), Vector3.ZERO, MeshKit.T_CLOTH, 12))
		hf.append(_p(MeshKit.cylinder(0.2, 0.03, 22), Vector3(0.04, 0.5, -0.02), INK2, Vector3.ONE, Vector3(0, 0, 10), MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.12, 0.14, 18, 0.11), Vector3(0.05, 0.58, -0.02), INK2, Vector3.ONE, Vector3(0, 0, 10), MeshKit.T_HARD))
		hl.append(_p(MeshKit.cylinder(0.122, 0.035, 18), Vector3(0.048, 0.53, -0.02), Color("#E8344E"), Vector3.ONE, Vector3(0, 0, 10), MeshKit.T_MATTE))
		hl.append(_e(Vector3(0.14, 0.58, 0.04), Vector3(0.04, 0.05, 0.02), Color("#FFD23F"), Vector3.ZERO, MeshKit.T_MATTE, 8))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.12, 0.3, 0.24), Vector3(0.12, 0.3, 0.24), 0.06)
		# rombos pintados sobre los ojos (azul) y cejas
		for sx2 in [-1.0, 1.0]:
			hl.append(_p(_box(Vector3(0.05, 0.05, 0.01)), Vector3(sx2 * 0.12, 0.41, 0.25), Color("#2F8EE8"), Vector3.ONE, Vector3(-10, 0, 45), MeshKit.T_MATTE))
			hl.append(_p(_box(Vector3(0.05, 0.05, 0.01)), Vector3(sx2 * 0.12, 0.2, 0.26), Color("#2F8EE8"), Vector3.ONE, Vector3(10, 0, 45), MeshKit.T_MATTE))
			hl.append(_p(MeshKit.capsule(0.015, 0.14), Vector3(sx2 * 0.12, 0.45, 0.24), THREAD, Vector3.ONE, Vector3(-10, 0, -sx2 * 70), MeshKit.T_MATTE))
		# labio de arriba pintado
		hf.append(_e(Vector3(0, 0.1, 0.24), Vector3(0.22, 0.05, 0.06), Color("#D81E2E"), Vector3.ZERO, MeshKit.T_MATTE, 16))
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.06), Vector3(0.22, 0.08, 0.14), face, Vector3.ZERO, -1, 16))
		jf.append(_e(Vector3(0, 0.02, 0.1), Vector3(0.2, 0.05, 0.1), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 14))
		jf.append(_e(Vector3(0, -0.02, 0.14), Vector3(0.22, 0.04, 0.06), Color("#D81E2E"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		GigantesNuevos._teeth(jf, 0.03, 0.17, 0.34, 8, 0.08)
		var a3: Array = []
		var af: Array = []
		for k in 4:
			a3.append(_p(MeshKit.cylinder(0.085, 0.13, 14), Vector3(0, -0.07 - k * 0.13, 0), [suit[2], white][k % 2], Vector3.ONE, Vector3.ZERO, MeshKit.T_CLOTH))
		a3.append(_e(Vector3(0, -0.62, 0.02), Vector3(0.13, 0.11, 0.1), white, Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.68, 0.05), Vector3(-0.08 + k * 0.08, -0.82, 0.08), 0.03, white))
		af.append(_e(Vector3(0, -0.54, 0.02), Vector3(0.12, 0.04, 0.11), white.darkened(0.08), Vector3.ZERO, MeshKit.T_CLOTH, 12))
		# globo deshinchado colgando del guante
		af.append(MeshKit.limb(Vector3(0.06, -0.7, 0.06), Vector3(0.12, -0.9, 0.1), 0.006, Color("#F4F0E6"), MeshKit.T_MATTE))
		af.append(_e(Vector3(0.13, -0.98, 0.1), Vector3(0.06, 0.09, 0.05), Color("#E8344E"), Vector3(0, 0, 25), MeshKit.T_HARD, 10))
		var l: Array = []
		l.append(_p(MeshKit.cylinder(0.12, 0.24, 14, 0.09), Vector3(0, -0.08, 0), suit[3], Vector3.ONE, Vector3.ZERO, MeshKit.T_CLOTH))
		l.append(_e(Vector3(0, -0.22, 0.12), Vector3(0.13, 0.08, 0.26), Color("#E8344E"), Vector3.ZERO, MeshKit.T_HARD, 16))
		l.append(_e(Vector3(0, -0.2, 0.3), Vector3(0.05, 0.03, 0.03), white, Vector3.ZERO, MeshKit.T_HARD, 8))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.74, Vector3(0.44, 0.52, 0.0), 0.2, Vector3(0, 0.08, 0.2))


# ------------------------------------------------------------ calabaza (casa encantada)

## Calabaza gigante de Halloween: cabeza de calabaza tallada con gajos, ojos triangulares y la
## boca que brillan por dentro (vela), tallo retorcido y sombrero de bruja torcido; el cuerpo es
## otra calabaza más pequeña con enredaderas, los brazos son sarmientos retorcidos con hojas y
## dedos de raíz, y las piernas, raíces.
static func calabaza_rig() -> Dictionary:
	var key: String = "calabaza"
	if not MeshKit._toon_bear_cache.has(key):
		var orange := Color("#FF7A1A")
		var orange_d := Color("#D85A10")
		var vine := Color("#3E6A2A")
		var glow := Color("#FFB020")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		for q in 8:
			var a: float = q * TAU / 8.0
			t.append(_e(Vector3(cos(a) * 0.14, 0.28, sin(a) * 0.12), Vector3(0.24, 0.3, 0.22), orange if q % 2 == 0 else orange_d, Vector3(0, -rad_to_deg(a), 0), -1, 16))
		# enredadera que lo rodea
		for k in 10:
			var a2: float = k * 0.7
			tf.append(_e(Vector3(cos(a2) * 0.35, 0.05 + k * 0.06, sin(a2) * 0.3), Vector3(0.04, 0.04, 0.04), vine, Vector3.ZERO, MeshKit.T_MATTE, 8))
			if k % 3 == 0:
				tf.append(_e(Vector3(cos(a2) * 0.4, 0.08 + k * 0.06, sin(a2) * 0.35), Vector3(0.1, 0.02, 0.07), Color("#5E9A3A"), Vector3(0, -rad_to_deg(a2), 30), MeshKit.T_MATTE, 10))
		GigantesNuevos._wound(tf, tl, Vector3(-0.18, 0.3, 0.3), Vector3(0, -20, 10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		for q in 10:
			var a3: float = q * TAU / 10.0
			h.append(_e(Vector3(cos(a3) * 0.22, 0.24, sin(a3) * 0.18), Vector3(0.3, 0.32, 0.27), orange if q % 2 == 0 else orange_d, Vector3(0, -rad_to_deg(a3), 0), -1, 18))
		hf.append(_p(MeshKit.cylinder(0.05, 0.2, 10, 0.03), Vector3(0.03, 0.6, 0), Color("#4A6A2A"), Vector3.ONE, Vector3(0, 0, -20), MeshKit.T_MATTE))
		hf.append(_p(MeshKit.capsule(0.025, 0.2), Vector3(0.12, 0.62, 0.02), vine, Vector3.ONE, Vector3(0, 0, -70), MeshKit.T_MATTE))
		# ojos triangulares que brillan (uno más grande y torcido) y nariz
		for sx in [-1.0, 1.0]:
			hl.append(_p(MeshKit.cylinder(0.12 if sx < 0 else 0.1, 0.05, 3), Vector3(sx * 0.15, 0.32, 0.425), Color("#3A1A08"), Vector3.ONE, Vector3(90, 0, 0 if sx < 0 else 15), MeshKit.T_MATTE))
			hl.append(_p(MeshKit.cylinder(0.1 if sx < 0 else 0.08, 0.05, 3), Vector3(sx * 0.15, 0.32, 0.44), glow, Vector3.ONE, Vector3(90, 0, 0 if sx < 0 else 15), MeshKit.T_GLOW))
			hl.append(_e(Vector3(sx * 0.15, 0.31, 0.465), Vector3(0.03, 0.03, 0.01), Color("#FF1E2E"), Vector3.ZERO, MeshKit.T_GLOW, 8))
		hl.append(_p(MeshKit.cylinder(0.05, 0.05, 3), Vector3(0, 0.19, 0.46), glow, Vector3.ONE, Vector3(90, 0, 180), MeshKit.T_GLOW))
		# sombrero de bruja torcido
		hf.append(_p(MeshKit.cylinder(0.3, 0.025, 22), Vector3(-0.05, 0.62, -0.04), Color("#2A1A3A"), Vector3.ONE, Vector3(0, 0, 14), MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.16, 0.42, 16, 0.01), Vector3(-0.1, 0.84, -0.04), Color("#2A1A3A"), Vector3.ONE, Vector3(0, 0, 28), MeshKit.T_HARD))
		hl.append(_p(MeshKit.cylinder(0.162, 0.05, 16), Vector3(-0.06, 0.66, -0.04), Color("#8A3AE0"), Vector3.ONE, Vector3(0, 0, 14), MeshKit.T_MATTE))
		# boca de arriba tallada (dientes que cuelgan)
		var j: Array = []
		var jf: Array = []
		j.append(_e(Vector3(0, -0.02, 0.08), Vector3(0.3, 0.1, 0.2), orange_d, Vector3.ZERO, -1, 16))
		jf.append(_e(Vector3(0, 0.03, 0.18), Vector3(0.26, 0.06, 0.08), glow, Vector3.ZERO, MeshKit.T_GLOW, 14))
		for k in 4:
			jf.append(_p(_box(Vector3(0.07, 0.07, 0.05)), Vector3(-0.15 + k * 0.1, 0.02 + (k % 2) * 0.03, 0.23), orange, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# brazos de sarmiento retorcido con hojas y dedos de raíz
		var a4: Array = []
		var af: Array = []
		var prev := Vector3.ZERO
		for k in 6:
			var at := Vector3(sin(k * 1.3) * 0.04, -0.1 - k * 0.1, cos(k * 1.3) * 0.03)
			a4.append(MeshKit.limb(prev, at, 0.05 - k * 0.003, vine, MeshKit.T_MATTE))
			prev = at
		af.append(_e(Vector3(0.06, -0.25, 0.04), Vector3(0.11, 0.025, 0.08), Color("#5E9A3A"), Vector3(0, 0, 30), MeshKit.T_MATTE, 10))
		af.append(_e(Vector3(-0.06, -0.45, 0.03), Vector3(0.1, 0.025, 0.07), Color("#5E9A3A"), Vector3(0, 0, -30), MeshKit.T_MATTE, 10))
		for k in 4:
			var a5: float = -0.6 + k * 0.4
			af.append(MeshKit.limb(prev, prev + Vector3(sin(a5) * 0.1, -0.16, 0.04 + cos(a5) * 0.03), 0.022, Color("#5A3A22"), MeshKit.T_MATTE))
		var l: Array = []
		l.append(MeshKit.limb(Vector3.ZERO, Vector3(0.02, -0.2, 0.03), 0.06, vine, MeshKit.T_MATTE))
		for k in 3:
			l.append(MeshKit.limb(Vector3(0.02, -0.2, 0.03), Vector3(-0.1 + k * 0.1, -0.27, 0.12), 0.03, Color("#5A3A22"), MeshKit.T_MATTE))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a4, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.62, Vector3(0.36, 0.46, 0.0), 0.16, Vector3(0, 0.08, 0.18))


# ------------------------------------------------------------ grúa de gancho (fábrica)

## Máquina de gancho zombi: armario de chapa amarilla con la vitrina llena de peluches atrapados,
## y bombillas; la cabeza es el letrero luminoso de arriba, con un ojo de botón y otro que brilla;
## la boca es la trampilla de los premios, que se abre con dientes de chapa. Los brazos son dos
## grúas articuladas que acaban en garras de tres dedos; pies con ruedas.
static func grua_rig() -> Dictionary:
	var key: String = "grua"
	if not MeshKit._toon_bear_cache.has(key):
		var yellow := Color("#F2B21A")
		var dark := Color("#2E3038")
		var glass := Color("#BFE6FF")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_p(_box(Vector3(0.8, 0.74, 0.6)), Vector3(0, 0.3, 0), yellow, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# vitrina con peluches dentro
		tf.append(_p(_box(Vector3(0.62, 0.44, 0.04)), Vector3(0, 0.42, 0.3), glass, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		var plush := [Color("#FF8AC4"), Color("#7AE0FF"), Color("#B6FF7A"), Color("#C9935A")]
		for q in 4:
			var at := Vector3(-0.21 + q * 0.14, 0.3 + (q % 2) * 0.06, 0.24)
			tf.append(_e(at, Vector3(0.07, 0.07, 0.05), plush[q], Vector3.ZERO, MeshKit.T_CLOTH, 10))
			tl.append(_e(at + Vector3(-0.025, 0.02, 0.05), Vector3.ONE * 0.012, INK2, Vector3.ZERO, MeshKit.T_HARD, 6))
			tl.append(_e(at + Vector3(0.025, 0.02, 0.05), Vector3.ONE * 0.012, INK2, Vector3.ZERO, MeshKit.T_HARD, 6))
		for k in 4:
			tl.append(_p(_box(Vector3(0.012, 0.44, 0.012)), Vector3(-0.24 + k * 0.16, 0.42, 0.325), CHROME, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# bombillas del marco y la ranura de las monedas
		for k in 8:
			tl.append(_e(Vector3(-0.36 + k * 0.103, 0.68, 0.31), Vector3.ONE * 0.025, [Color("#FFE89A"), Color("#FF7A9A"), Color("#7AE0FF")][k % 3], Vector3.ZERO, MeshKit.T_GLOW, 6))
		tf.append(_p(_box(Vector3(0.14, 0.12, 0.02)), Vector3(0.24, 0.1, 0.31), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tl.append(_p(_box(Vector3(0.06, 0.014, 0.01)), Vector3(0.24, 0.1, 0.322), Color("#FFD23F"), Vector3.ONE, Vector3.ZERO, MeshKit.T_GLOW))
		# palanca de mando (joystick) con bola roja
		tf.append(_p(MeshKit.cylinder(0.015, 0.12, 8), Vector3(-0.2, 0.12, 0.34), dark, Vector3.ONE, Vector3(30, 0, 0), MeshKit.T_HARD))
		tf.append(_e(Vector3(-0.2, 0.18, 0.37), Vector3.ONE * 0.04, Color("#E8344E"), Vector3.ZERO, MeshKit.T_HARD, 10))
		GigantesNuevos._wound(tf, tl, Vector3(0.3, 0.55, 0.3), Vector3(0, 20, 0))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# letrero luminoso de arriba con su visera
		h.append(_p(_box(Vector3(0.86, 0.32, 0.6)), Vector3(0, 0.16, 0), yellow, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(_box(Vector3(0.9, 0.05, 0.66)), Vector3(0, 0.34, 0.02), Color("#E8344E"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(_box(Vector3(0.76, 0.22, 0.02)), Vector3(0, 0.17, 0.3), Color("#1E2450"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for k in 7:
			hl.append(_e(Vector3(-0.3 + k * 0.1, 0.06, 0.315), Vector3.ONE * 0.018, Color("#FFE89A"), Vector3.ZERO, MeshKit.T_GLOW, 6))
		# la grúa de dentro asomando por arriba: carro y cable
		hf.append(_p(_box(Vector3(0.12, 0.06, 0.12)), Vector3(0.18, 0.4, -0.05), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_p(MeshKit.cylinder(0.008, 0.2, 6), Vector3(0.18, 0.5, -0.05), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		hf.append(_e(Vector3(0.18, 0.62, -0.05), Vector3.ONE * 0.04, Color("#FF8A1A"), Vector3.ZERO, MeshKit.T_GLOW, 10))
		GigantesNuevos._eyes(h, hf, hl, Vector3(-0.16, 0.19, 0.31), Vector3(0.16, 0.19, 0.31), 0.075)
		for s in [-1.0, 1.0]:
			hl.append(_p(MeshKit.capsule(0.018, 0.16), Vector3(s * 0.16, 0.3, 0.31), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 62), MeshKit.T_MATTE))
		# trampilla de premios: boca con dientes de chapa
		var j: Array = []
		var jf: Array = []
		j.append(_p(_box(Vector3(0.46, 0.06, 0.16)), Vector3(0, -0.03, 0.08), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_e(Vector3(0, 0.01, 0.08), Vector3(0.2, 0.035, 0.07), MOUTH, Vector3.ZERO, MeshKit.T_MATTE, 12))
		GigantesNuevos._teeth(jf, 0.0, 0.15, 0.4, 7, 0.08)
		# brazos de grúa articulada con garra de tres dedos
		var a: Array = []
		var af: Array = []
		a.append(_p(MeshKit.cylinder(0.08, 0.1, 14), Vector3.ZERO, dark, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		a.append(_p(_box(Vector3(0.1, 0.36, 0.1)), Vector3(0, -0.2, 0), yellow, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		a.append(_p(MeshKit.cylinder(0.06, 0.12, 12), Vector3(0, -0.4, 0), dark, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		a.append(_p(_box(Vector3(0.08, 0.2, 0.08)), Vector3(0, -0.52, 0.02), yellow, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		af.append(_p(MeshKit.cylinder(0.008, 0.36, 6), Vector3(0.05, -0.36, -0.05), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		a.append(_e(Vector3(0, -0.64, 0.02), Vector3(0.08, 0.05, 0.08), CHROME, Vector3.ZERO, MeshKit.T_HARD, 12))
		for q in 3:
			var a2: float = q * TAU / 3.0
			var root := Vector3(cos(a2) * 0.05, -0.66, 0.02 + sin(a2) * 0.05)
			var knee := Vector3(cos(a2) * 0.14, -0.74, 0.02 + sin(a2) * 0.14)
			af.append(MeshKit.limb(root, knee, 0.018, CHROME, MeshKit.T_HARD))
			af.append(MeshKit.limb(knee, Vector3(cos(a2) * 0.08, -0.86, 0.02 + sin(a2) * 0.08), 0.016, CHROME, MeshKit.T_HARD))
		var l: Array = []
		l.append(_p(_box(Vector3(0.14, 0.2, 0.18)), Vector3(0, -0.08, 0), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		l.append(_p(MeshKit.cylinder(0.07, 0.08, 14), Vector3(0, -0.2, 0.06), Color("#1E1E24"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		l.append(_p(MeshKit.cylinder(0.07, 0.08, 14), Vector3(0, -0.2, -0.07), Color("#1E1E24"), Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		GigantesNuevos._pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.68, Vector3(0.48, 0.5, 0.0), 0.22, Vector3(0, 0.0, 0.24))
