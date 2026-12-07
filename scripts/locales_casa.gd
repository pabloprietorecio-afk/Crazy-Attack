extends RefCounted
## Enemigos pequeños propios de los rincones de la casa que ya había (6 dic, Pablo: «más
## personajes pequeños acordes al paisaje»). Módulo de scripts/locales.gd (Locales.MODULES):
## muñecos zombis de dibujos animados en 3D, uno por rincón, con la cara de miedo de la casa
## (cuencas hundidas, pupilas que brillan, dientes) y el objeto de su oficio en la mano derecha.

const KINDS := {
	"arenoso": {"theme": "arenero", "name": "HOMBRE DE ARENA GIGANTE", "shout": "¡HOMBRES DE ARENA!",
		"frame": [288, 384, -0.16, 1.9], "height": 1.6, "sound": "arenosos", "speed": 0.95, "brute": 5.2},
	"obrero": {"theme": "ciudad", "name": "OBRERO GIGANTE", "shout": "¡OBREROS DE BLOQUES!",
		"frame": [288, 384, -0.16, 1.9], "height": 1.6, "sound": "obreros", "speed": 1.0, "brute": 5.0},
	"explorador": {"theme": "selva", "name": "EXPLORADOR GIGANTE", "shout": "¡EXPLORADORES ZOMBIS!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "exploradores", "speed": 1.05, "brute": 5.0},
	"banista": {"theme": "playa", "name": "BAÑISTA GIGANTE", "shout": "¡BAÑISTAS AHOGADOS!",
		"frame": [304, 384, -0.16, 1.9], "height": 1.6, "sound": "banistas", "speed": 0.95, "brute": 5.2},
	"oveja": {"theme": "cojines", "name": "OVEJA GIGANTE", "shout": "¡OVEJAS SIN SUEÑO!",
		"frame": [304, 384, -0.16, 1.9], "height": 1.6, "sound": "ovejas", "speed": 1.1, "brute": 5.4},
	"gnomo": {"theme": "jardin", "name": "GNOMO GIGANTE", "shout": "¡GNOMOS ZOMBIS!",
		"frame": [272, 384, -0.16, 2.0], "height": 1.68, "sound": "gnomos", "speed": 1.0, "brute": 5.2},
	"astronauta": {"theme": "espacio", "name": "ASTRONAUTA GIGANTE", "shout": "¡ASTRONAUTAS ZOMBIS!",
		"frame": [304, 384, -0.16, 1.9], "height": 1.6, "sound": "astronautas", "speed": 0.9, "brute": 5.0},
	"camarera": {"theme": "hamburgueseria", "name": "CAMARERA GIGANTE", "shout": "¡CAMARERAS EN PATINES!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "camareras", "speed": 1.25, "brute": 5.0},
	"bibliotecaria": {"theme": "libreria", "name": "BIBLIOTECARIA GIGANTE", "shout": "¡SILENCIO! ¡BIBLIOTECARIAS!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "bibliotecarias", "speed": 0.95, "brute": 5.2},
	"acomodador": {"theme": "cine", "name": "ACOMODADOR GIGANTE", "shout": "¡ACOMODADORES ZOMBIS!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "acomodadores", "speed": 1.0, "brute": 5.0},
	"oficinista": {"theme": "despacho", "name": "OFICINISTA GIGANTE", "shout": "¡OFICINISTAS ZOMBIS!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "oficinistas", "speed": 0.95, "brute": 5.0},
}

const HIP := 0.43
const NECK := 0.5
const SH := Vector3(0.165, 0.38, 0.0)
const LEG_X := 0.08

static var _cache: Dictionary = {}
static var T_HARD: int = MeshKit.T_HARD
static var T_MATTE: int = MeshKit.T_MATTE
static var T_GLOW: int = MeshKit.T_GLOW
static var T_CLOTH: int = MeshKit.T_CLOTH
static var T_COTTON: int = MeshKit.T_COTTON
const INK2 := Color("#22141E")
const BLOOD := Color("#8E0E22")
const BLOOD_D := Color("#5A0818")


static func rig(kind: String) -> Dictionary:
	if not _cache.has(kind):
		var m: Dictionary = {}
		match kind:
			"arenoso":
				m = _arenoso()
			"obrero":
				m = _obrero()
			"explorador":
				m = _explorador()
			"banista":
				m = _banista()
			"oveja":
				m = _oveja()
			"gnomo":
				m = _gnomo()
			"astronauta":
				m = _astronauta()
			"camarera":
				m = _camarera()
			"bibliotecaria":
				m = _bibliotecaria()
			"acomodador":
				m = _acomodador()
			"oficinista":
				m = _oficinista()
		_cache[kind] = m
	return MeshKit._rig_from(_cache[kind], HIP, NECK, SH, LEG_X, Vector3(0, 0.13, 0.0))


# ------------------------------------------------------------ piezas comunes

static func _ell(p: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, k: int = -1, segs: int = 18) -> Dictionary:
	return MeshKit.ellip(p, r, c, rot, k, segs)


static func _cyl(p: Vector3, r: float, h: float, c: Color, rot: Vector3 = Vector3.ZERO, k: int = -1, segs: int = 18, r_top: float = -1.0) -> Dictionary:
	return MeshKit.part(MeshKit.cylinder(r, h, segs, r_top), p, c, Vector3.ONE, rot, k)


static func _box(p: Vector3, sz: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, k: int = -1) -> Dictionary:
	return MeshKit.part(MeshKit.box(sz), p, c, Vector3.ONE, rot, k)


static func _limb(a: Vector3, b: Vector3, r: float, c: Color, k: int = -1, sq: Vector3 = Vector3.ONE) -> Dictionary:
	return MeshKit.limb(a, b, r, c, k, sq)


## Pieza plana pegada a la superficie de un elipsoide (centro c, radios r) en la dirección d
static func _on(c: Vector3, r: Vector3, d: Vector3, sz: Vector3, col: Color, k: int, lift: float = 0.004, segs: int = 12) -> Dictionary:
	var p: Vector3 = MeshKit._surf(c, r, d, lift)
	var n: Vector3 = MeshKit._surf_n(c, r, d)
	var x: Vector3 = Vector3.UP.cross(n).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var y: Vector3 = n.cross(x).normalized()
	var b := Basis(x, y, n) * Basis.from_scale(sz)
	return {"mesh": MeshKit.sphere(1.0, segs, max(segs / 2, 6)), "xf": Transform3D(b, p), "color": col, "kind": k}


## Cara de juguete zombi sobre la cabeza (centro c, radios r): cuencas hundidas con ojeras, pupilas
## que brillan (la derecha más grande), cejas de enfado y boca abierta con dientes torcidos.
## mouth: 0 boca abierta de gemido, 1 sonrisa ancha de dientes afilados
static func _face(hl: Array, hf: Array, c: Vector3, r: Vector3, eye: Color, mouth: int = 0, eye_y: float = 0.1, sep: float = 0.42) -> void:
	for s in [-1.0, 1.0]:
		var k: float = 1.12 if s > 0 else 0.94
		var d := Vector3(s * sep, eye_y, 1.0)
		hl.append(_on(c, r, d, Vector3(0.078, 0.066, 0.02) * k, Color("#5E3A5E"), T_MATTE, 0.002, 14))
		hl.append(_on(c, r, d, Vector3(0.06, 0.054, 0.02) * k, INK2, T_MATTE, 0.008, 14))
		hf.append(_on(c, r, d + Vector3(0, -0.02, 0), Vector3(0.019, 0.023, 0.01) * k, eye, T_GLOW, 0.02, 10))
		hf.append(_on(c, r, d + Vector3(-0.02, 0.0, 0), Vector3(0.006, 0.007, 0.004), Color("#FFFFFF"), T_GLOW, 0.026, 6))
		var bp: Vector3 = MeshKit._surf(c, r, Vector3(s * sep, eye_y + 0.27, 1.0), 0.008)
		hl.append(MeshKit.part(MeshKit.capsule(0.013, 0.1), bp, INK2, Vector3.ONE, Vector3(-12, s * 20, s * -68), T_MATTE))
	var my: float = eye_y - 0.42
	var pts: Array = []
	for i in 5:
		var u: float = -1.0 + i * 0.5
		var curve: float = (absf(u) * 0.12) if mouth == 1 else (-absf(u) * 0.05)
		pts.append(MeshKit._surf(c, r, Vector3(u * 0.36, my + curve, 1.0), 0.004))
	if mouth == 0:
		hl.append(_on(c, r, Vector3(0, my - 0.03, 1.0), Vector3(0.09, 0.055, 0.02), Color("#2A0610"), T_MATTE, 0.003, 14))
		hl.append(_on(c, r, Vector3(0, my - 0.07, 1.0), Vector3(0.045, 0.02, 0.012), Color("#B0405A"), T_MATTE, 0.008, 10))
	else:
		for i in pts.size() - 1:
			hl.append(_limb(pts[i], pts[i + 1], 0.02, Color("#2A0610"), T_MATTE, Vector3(1, 1, 0.5)))
	for i in 6:
		var u2: float = -0.75 + i * 0.3
		var tp: Vector3 = MeshKit._surf(c, r, Vector3(u2 * 0.3, my + (absf(u2) * 0.09 if mouth == 1 else 0.0) + 0.02, 1.0), 0.01)
		hf.append(MeshKit.cone(tp, 0.013, 0.04 + 0.01 * float(i % 2), Color("#F2ECD2"), Vector3(180 + (i % 3 - 1) * 10, 0, 0), T_HARD))


## Brazo de muñeco (pivote en el hombro, cuelga hacia -Y): manga, antebrazo y mano
static func _arm(a: Array, af: Array, sleeve: Color, skin: Color, hand: Color, cuff: Color = Color.TRANSPARENT, long: bool = false) -> void:
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.07, 0.068, 0.066), sleeve, Vector3.ZERO, -1, 14))
	var se: float = -0.3 if long else -0.13
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, se, 0.0), 0.05 if long else 0.055, sleeve))
	if cuff.a > 0.0:
		af.append(_cyl(Vector3(0, se - 0.01, 0), 0.056, 0.035, cuff))
	if not long:
		a.append(_limb(Vector3(0, -0.15, 0), Vector3(0, -0.33, 0.01), 0.036, skin, T_HARD))
	a.append(_ell(Vector3(0, -0.37, 0.015), Vector3(0.046, 0.052, 0.034), hand, Vector3.ZERO, T_HARD, 12))
	for k in 3:
		af.append(_limb(Vector3(-0.025 + k * 0.025, -0.4, 0.02), Vector3(-0.03 + k * 0.03, -0.46, 0.04), 0.011, hand, T_HARD))


## Pierna (pivote en la cadera): pernera o media y zapato
static func _leg(l: Array, lf: Array, pants: Color, shoe: Color, r: float = 0.048, sole: Color = Color("#3A3036")) -> void:
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.36, 0), r, pants))
	l.append(_ell(Vector3(0, -0.395, 0.035), Vector3(0.058, 0.044, 0.09), shoe, Vector3.ZERO, T_HARD, 14))
	lf.append(_ell(Vector3(0, -0.43, 0.03), Vector3(0.06, 0.014, 0.092), sole, Vector3.ZERO, T_HARD, 14))


static func _pack(t: Array, tf: Array, tl: Array, h: Array, hf: Array, hl: Array, a: Array, af: Array, ar: Array, arf: Array, arl: Array, l: Array, lf: Array, extra: Dictionary = {}) -> Dictionary:
	var line := MeshKit.toon_mat(0.022)
	var fine := MeshKit.toon_mat(0.012)
	var flat := MeshKit.toon_mat(0.0)
	var m := {
		"torso": MeshKit.merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
		"head": MeshKit.merge([[h, T_HARD, line], [hf, T_HARD, fine], [hl, T_MATTE, flat]]),
		"arm": MeshKit.merge([[a, T_CLOTH, line], [af, T_HARD, fine]]),
		"arm_r": MeshKit.merge([[ar, T_CLOTH, line], [arf, T_HARD, fine], [arl if not arl.is_empty() else [_ell(Vector3(0, -0.2, 0), Vector3(0.001, 0.001, 0.001), INK2)], T_MATTE, flat]]),
		"leg": MeshKit.merge([[l, T_CLOTH, line], [lf, T_HARD, fine]]),
	}
	if extra.has("leg_r"):
		m["leg_r"] = MeshKit.merge([[extra["leg_r"][0], T_CLOTH, line], [extra["leg_r"][1], T_HARD, fine]])
	if extra.has("jaw"):
		m["jaw"] = MeshKit.merge([[extra["jaw"][0], T_HARD, line], [extra["jaw"][1], T_HARD, fine]])
	return m


## Cuerpo de muñeco: tronco de camisa (o vestido) y cadera, con el centro del pecho en y 0.27
static func _body(t: Array, top: Color, bottom: Color, skirt: float = 0.0) -> void:
	t.append(_ell(Vector3(0, 0.27, 0), Vector3(0.155, 0.2, 0.12), top, Vector3.ZERO, -1, 20))
	if skirt > 0.0:
		t.append(_cyl(Vector3(0, -0.03, 0), skirt, 0.36, bottom, Vector3.ZERO, -1, 24, 0.15))
	else:
		t.append(_ell(Vector3(0, 0.05, 0), Vector3(0.15, 0.12, 0.115), bottom, Vector3.ZERO, -1, 18))


# ------------------------------------------------------------ arenero: hombre de arena

## Hombrecillo de arena mojada a terrones, con un cubo de playa del revés por casco (los ojos
## brillan por la rendija), conchas y piedrecitas incrustadas, un cangrejito en el hombro y una
## pala de juguete en la mano.
static func _arenoso() -> Dictionary:
	var sand := Color("#D9B26A")
	var sand_d := Color("#B88E4A")
	var sand_w := Color("#9C7440")
	var red := Color("#E8463A")
	var blue := Color("#2E8BEA")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(_ell(Vector3(0, 0.22, 0), Vector3(0.19, 0.26, 0.16), sand, Vector3.ZERO, T_MATTE, 22))
	for k in 14:
		var a: float = float(k) * 2.39996
		var yy: float = -0.05 + float(k) / 14.0 * 0.5
		var d := Vector3(cos(a), (yy - 0.22) * 2.0, sin(a))
		tf.append(_ell(MeshKit._surf(Vector3(0, 0.22, 0), Vector3(0.19, 0.26, 0.16), d, -0.01), Vector3(0.06, 0.05, 0.055) * (0.8 + 0.5 * MeshKit.rng_f(k)), sand if k % 3 else sand_d, Vector3(k * 20, k * 40, 0), T_MATTE, 10))
	# arena mojada que chorrea y conchas y piedras pegadas
	for k in 5:
		var px: float = -0.14 + k * 0.07
		tl.append(_limb(Vector3(px, 0.1 - (k % 2) * 0.06, 0.16 - absf(px) * 0.3), Vector3(px, -0.06 - (k % 3) * 0.04, 0.15 - absf(px) * 0.3), 0.012, sand_w, T_MATTE))
	tf.append(_cyl(Vector3(0.07, 0.3, 0.155), 0.035, 0.015, Color("#F4C8D0"), Vector3(80, 0, 20), T_HARD, 12))
	for k in 5:
		var aa: float = deg_to_rad(-60.0 + k * 30.0)
		tl.append(_limb(Vector3(0.07, 0.3, 0.165), Vector3(0.07 + sin(aa) * 0.032, 0.3 + cos(aa) * 0.032, 0.165), 0.003, Color("#C08090"), T_MATTE))
	tf.append(_ell(Vector3(-0.1, 0.15, 0.14), Vector3(0.022, 0.018, 0.015), Color("#7A7A82"), Vector3.ZERO, T_HARD, 8))
	tf.append(_ell(Vector3(0.12, 0.05, 0.13), Vector3(0.018, 0.015, 0.012), Color("#F2EEE4"), Vector3.ZERO, T_HARD, 8))
	# cangrejito rojo en el hombro izquierdo
	var cb := Vector3(-0.15, 0.44, 0.03)
	tf.append(_ell(cb, Vector3(0.05, 0.025, 0.04), red, Vector3.ZERO, T_HARD, 12))
	for s in [-1.0, 1.0]:
		tf.append(_ell(cb + Vector3(s * 0.055, 0.01, 0.035), Vector3(0.022, 0.016, 0.018), red, Vector3.ZERO, T_HARD, 8))
		tf.append(_limb(cb + Vector3(s * 0.015, 0.02, 0.02), cb + Vector3(s * 0.02, 0.05, 0.03), 0.005, red, T_HARD))
		tf.append(_ell(cb + Vector3(s * 0.02, 0.055, 0.03), Vector3(0.008, 0.008, 0.008), Color("#111111"), Vector3.ZERO, T_HARD, 6))
	# cabeza: bola de arena con el cubo del revés encima
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.23, 0.22, 0.21)
	h.append(_ell(hc, hr, sand, Vector3.ZERO, T_MATTE, 24))
	for k in 8:
		var a2: float = float(k) * 2.39996
		hf.append(_ell(MeshKit._surf(hc, hr, Vector3(cos(a2), -0.4 + MeshKit.rng_f(k + 3) * 0.6, sin(a2)), -0.01), Vector3(0.05, 0.04, 0.045), sand_d if k % 2 else sand, Vector3(0, k * 50, 0), T_MATTE, 10))
	h.append(_cyl(Vector3(0, 0.42, -0.01), 0.24, 0.26, red, Vector3(-8, 0, 0), T_HARD, 26, 0.19))
	hf.append(_cyl(Vector3(0, 0.3, 0.0), 0.245, 0.03, red.darkened(0.2), Vector3(-8, 0, 0), T_HARD, 26))
	hf.append(_cyl(Vector3(0, 0.555, -0.03), 0.19, 0.012, Color("#FFF1A0"), Vector3(-8, 0, 0), T_HARD, 22))
	# asa del cubo, colgando a un lado
	hf.append(_limb(Vector3(-0.235, 0.42, 0.0), Vector3(-0.27, 0.22, -0.04), 0.012, blue, T_HARD))
	hf.append(_limb(Vector3(-0.27, 0.22, -0.04), Vector3(-0.2, 0.12, -0.2), 0.012, blue, T_HARD))
	# estrella de mar pintada en el cubo
	for k in 5:
		var aa2: float = TAU * k / 5.0
		hl.append(_limb(Vector3(0.12, 0.43, 0.2), Vector3(0.12 + sin(aa2) * 0.045, 0.43 + cos(aa2) * 0.045, 0.205), 0.012, Color("#FFC83A"), T_MATTE))
	_face(hl, hf, hc, hr, Color("#FFB020"), 0, 0.12, 0.4)
	# brazos de arena; la pala en la derecha
	var a: Array = []; var af: Array = []
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.07, 0.07, 0.065), sand, Vector3.ZERO, T_MATTE, 12))
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, -0.34, 0.01), 0.048, sand, T_MATTE))
	a.append(_ell(Vector3(0, -0.38, 0.015), Vector3(0.055, 0.055, 0.045), sand_d, Vector3.ZERO, T_MATTE, 12))
	for k in 3:
		af.append(_limb(Vector3(-0.03 + k * 0.03, -0.41, 0.02), Vector3(-0.035 + k * 0.035, -0.47, 0.04), 0.014, sand_d, T_MATTE))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	arf.append(_limb(Vector3(0, -0.3, 0.03), Vector3(0, -0.72, 0.03), 0.016, Color("#FFD23F"), T_HARD))
	ar.append(_box(Vector3(0, -0.82, 0.03), Vector3(0.15, 0.2, 0.025), Color("#FFD23F"), Vector3(-10, 0, 0), T_HARD))
	arl.append(_ell(Vector3(0, -0.86, 0.05), Vector3(0.06, 0.05, 0.01), sand_w, Vector3(-10, 0, 0), T_MATTE, 10))
	arf.append(_box(Vector3(0, -0.29, 0.03), Vector3(0.09, 0.03, 0.03), Color("#FFD23F"), Vector3.ZERO, T_HARD))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.36, 0), 0.055, sand, T_MATTE))
	l.append(_ell(Vector3(0, -0.4, 0.03), Vector3(0.07, 0.05, 0.09), sand_d, Vector3.ZERO, T_MATTE, 12))
	lf.append(_ell(Vector3(0.03, -0.2, 0.05), Vector3(0.02, 0.02, 0.012), sand_w, Vector3.ZERO, T_MATTE, 8))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ ciudad: obrero de bloques

## Obrero zombi hecho de piezas: tronco trapezoidal con tetones, casco amarillo de obra con
## linterna, chaleco naranja con bandas reflectantes, cabeza cilíndrica con un tetón encima, manos
## en pinza y un martillo neumático en la derecha.
static func _obrero() -> Dictionary:
	var yel := Color("#FFC21A")
	var orange := Color("#FF7A1A")
	var refl := Color("#E8F4FF")
	var shirt := Color("#3E6FD0")
	var jeans := Color("#2C4A8A")
	var skin := Color("#C8D86A")   # plástico amarillo verdoso de zombi
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(_cyl(Vector3(0, 0.27, 0), 0.15, 0.4, shirt, Vector3.ZERO, -1, 4, 0.11))
	t[t.size() - 1]["xf"] = Transform3D(Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(1.0, 1.0, 0.62)), Vector3(0, 0.27, 0))
	t.append(_box(Vector3(0, 0.03, 0), Vector3(0.28, 0.1, 0.17), jeans, Vector3.ZERO, T_HARD))
	# chaleco: dos placas naranjas con bandas
	for s in [-1.0, 1.0]:
		tf.append(_box(Vector3(s * 0.07, 0.27, 0.085), Vector3(0.1, 0.36, 0.02), orange, Vector3(-5, 0, s * -4), T_HARD))
		tf.append(_box(Vector3(s * 0.07, 0.2, 0.097), Vector3(0.1, 0.03, 0.006), refl, Vector3(-5, 0, s * -4), T_GLOW))
		tf.append(_box(Vector3(s * 0.07, 0.33, 0.097), Vector3(0.1, 0.03, 0.006), refl, Vector3(-5, 0, s * -4), T_GLOW))
	tf.append(_box(Vector3(0, 0.46, 0), Vector3(0.24, 0.025, 0.13), shirt.darkened(0.15), Vector3.ZERO, T_HARD))
	# cinturón con herramientas: metro amarillo y llave inglesa
	tf.append(_box(Vector3(0, 0.08, 0.0), Vector3(0.29, 0.03, 0.18), Color("#5A3A22"), Vector3.ZERO, T_HARD))
	tf.append(_cyl(Vector3(0.12, 0.04, 0.09), 0.035, 0.03, yel, Vector3(90, 0, 0), T_HARD, 14))
	tf.append(_box(Vector3(-0.12, 0.0, 0.09), Vector3(0.025, 0.12, 0.012), Color("#B8BEC8"), Vector3(0, 0, 12), T_HARD))
	# mancha de pintura y grietas en el plástico
	tl.append(_ell(Vector3(0.05, 0.36, 0.1), Vector3(0.03, 0.025, 0.006), BLOOD, Vector3.ZERO, T_MATTE, 10))
	tl.append(_limb(Vector3(-0.03, 0.14, 0.1), Vector3(-0.06, 0.22, 0.1), 0.005, INK2, T_MATTE))
	# cabeza: cilindro con tetón y casco de obra
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.21, 0.2, 0.2)
	h.append(_cyl(hc, 0.2, 0.36, skin, Vector3.ZERO, T_HARD, 28))
	h.append(_ell(hc + Vector3(0, 0.17, 0), Vector3(0.2, 0.04, 0.2), skin, Vector3.ZERO, T_HARD, 24))
	h.append(_ell(hc + Vector3(0, -0.17, 0), Vector3(0.2, 0.04, 0.2), skin, Vector3.ZERO, T_HARD, 24))
	h.append(_cyl(Vector3(0, 0.45, 0), 0.25, 0.04, yel, Vector3.ZERO, T_HARD, 28))
	h.append(_ell(Vector3(0, 0.47, -0.01), Vector3(0.22, 0.14, 0.22), yel, Vector3.ZERO, T_HARD, 24))
	hf.append(_limb(Vector3(0, 0.6, -0.15), Vector3(0, 0.6, 0.15), 0.02, yel.darkened(0.12), T_HARD))
	hf.append(_cyl(Vector3(0, 0.52, 0.19), 0.04, 0.04, Color("#4A4A52"), Vector3(70, 0, 0), T_HARD, 14))
	hf.append(_cyl(Vector3(0, 0.53, 0.21), 0.03, 0.01, Color("#FFF6C0"), Vector3(70, 0, 0), T_GLOW, 14))
	_face(hl, hf, Vector3(0, 0.22, 0), Vector3(0.205, 0.22, 0.205), Color("#FF3A2A"), 1, 0.12, 0.42)
	# cicatriz de piezas rotas en la mejilla y arañazos
	hl.append(_limb(Vector3(0.15, 0.3, 0.13), Vector3(0.12, 0.18, 0.16), 0.006, INK2, T_MATTE))
	# brazos con manos en pinza
	var a: Array = []; var af: Array = []
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.07, 0.07, 0.065), shirt, Vector3.ZERO, T_HARD, 14))
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, -0.3, 0.01), 0.05, shirt, T_HARD))
	a.append(_cyl(Vector3(0, -0.34, 0.01), 0.025, 0.05, skin, Vector3.ZERO, T_HARD, 12))
	for s in [-1.0, 1.0]:
		af.append(_box(Vector3(s * 0.025, -0.4, 0.015), Vector3(0.02, 0.08, 0.05), skin, Vector3(0, 0, s * 12), T_HARD))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# martillo neumático: cuerpo gris, empuñadura negra y la punta de acero
	ar.append(_cyl(Vector3(0, -0.56, 0.04), 0.05, 0.28, Color("#7A808C"), Vector3.ZERO, T_HARD, 16))
	arf.append(_cyl(Vector3(0, -0.4, 0.04), 0.06, 0.03, Color("#2A2E36"), Vector3.ZERO, T_HARD, 16))
	arf.append(_limb(Vector3(-0.1, -0.42, 0.04), Vector3(0.1, -0.42, 0.04), 0.018, Color("#2A2E36"), T_HARD))
	arf.append(_cyl(Vector3(0, -0.76, 0.04), 0.016, 0.14, Color("#D8DEE6"), Vector3.ZERO, T_HARD, 10, 0.006))
	for k in 3:
		arl.append(_cyl(Vector3(0, -0.5 - k * 0.05, 0.04), 0.052, 0.008, Color("#4A4E58"), Vector3.ZERO, T_MATTE, 16))
	arf.append(_box(Vector3(0, -0.55, 0.095), Vector3(0.05, 0.08, 0.01), yel, Vector3.ZERO, T_HARD))
	var l: Array = []; var lf: Array = []
	l.append(_box(Vector3(0, -0.18, 0), Vector3(0.12, 0.36, 0.13), jeans, Vector3.ZERO, T_HARD))
	l.append(_box(Vector3(0, -0.4, 0.03), Vector3(0.13, 0.08, 0.19), Color("#6A4022"), Vector3.ZERO, T_HARD))
	lf.append(_box(Vector3(0, -0.445, 0.03), Vector3(0.135, 0.02, 0.195), Color("#2A2228"), Vector3.ZERO, T_HARD))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ selva: explorador zombi

## Explorador de juguete perdido en la selva: salacot con cinta, camisa caqui con bolsillos,
## pañuelo rojo, prismáticos colgados, mochila con la cantimplora, lianas y una seta creciéndole en
## el hombro, piel verdosa, y un machete en la mano derecha.
static func _explorador() -> Dictionary:
	var khaki := Color("#C9B27A")
	var khaki_d := Color("#9C8654")
	var skin := Color("#A8C890")
	var leaf := Color("#3FA84A")
	var leaf_d := Color("#2A7A36")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	_body(t, khaki, khaki_d)
	for s in [-1.0, 1.0]:
		tf.append(_box(Vector3(s * 0.07, 0.31, 0.11), Vector3(0.07, 0.07, 0.02), khaki_d, Vector3(-12, s * 18, 0)))
		tf.append(_box(Vector3(s * 0.07, 0.345, 0.115), Vector3(0.075, 0.02, 0.022), khaki_d.darkened(0.1), Vector3(-12, s * 18, 0)))
	tf.append(_ell(Vector3(0, 0.45, 0.04), Vector3(0.13, 0.05, 0.1), Color("#D8302A"), Vector3.ZERO, -1, 14))
	tf.append(_cyl(Vector3(0.02, 0.38, 0.13), 0.025, 0.07, Color("#D8302A"), Vector3(0, 0, 15), -1, 10, 0.012))
	tf.append(_box(Vector3(0, 0.12, 0.0), Vector3(0.3, 0.035, 0.24), Color("#5A3A22"), Vector3.ZERO, T_HARD))
	# prismáticos colgados del cuello
	for s in [-1.0, 1.0]:
		tf.append(_cyl(Vector3(s * 0.03, 0.24, 0.14), 0.026, 0.07, Color("#2A2E36"), Vector3(80, 0, 0), T_HARD, 14))
		tf.append(_cyl(Vector3(s * 0.03, 0.233, 0.176), 0.02, 0.005, Color("#7AC8FF"), Vector3(80, 0, 0), T_GLOW, 12))
		tf.append(_limb(Vector3(s * 0.05, 0.27, 0.13), Vector3(s * 0.1, 0.44, 0.06), 0.005, Color("#3A2A1A"), T_MATTE))
	# mochila con cantimplora
	t.append(_box(Vector3(0, 0.27, -0.15), Vector3(0.22, 0.26, 0.1), Color("#6E7C3C"), Vector3.ZERO))
	tf.append(_cyl(Vector3(0.13, 0.2, -0.13), 0.05, 0.12, Color("#8A9AA8"), Vector3.ZERO, T_HARD, 14))
	# lianas enredadas y una seta en el hombro
	var vine := [Vector3(-0.15, 0.45, 0.05), Vector3(-0.08, 0.33, 0.12), Vector3(0.05, 0.2, 0.125), Vector3(0.14, 0.08, 0.09), Vector3(0.15, -0.05, 0.08)]
	for k in vine.size() - 1:
		tf.append(_limb(vine[k], vine[k + 1], 0.013, leaf_d))
	for k in 4:
		var vp: Vector3 = (vine[k] + vine[k + 1]) * 0.5
		tf.append(_ell(vp + Vector3(0.02, 0.0, 0.02), Vector3(0.035, 0.015, 0.025), leaf, Vector3(0, k * 60, 30), -1, 10))
	tf.append(_cyl(Vector3(0.14, 0.47, 0.0), 0.018, 0.06, Color("#F4EEDC"), Vector3(0, 0, -15), -1, 10))
	tf.append(_ell(Vector3(0.15, 0.51, 0.0), Vector3(0.06, 0.03, 0.06), Color("#E03A3A"), Vector3(0, 0, -15), T_HARD, 14))
	for k in 4:
		tl.append(_ell(Vector3(0.12 + (k % 2) * 0.04, 0.535, -0.025 + (k / 2) * 0.05), Vector3(0.009, 0.004, 0.009), Color("#FFFFFF"), Vector3.ZERO, T_MATTE, 6))
	tl.append(_ell(Vector3(-0.08, 0.05, 0.13), Vector3(0.05, 0.03, 0.01), Color("#5A4A2A"), Vector3(0, -20, 0), T_MATTE, 10))
	_splat_on(tl, Vector3(0.06, 0.28, 0.12), 0.025, BLOOD, 3)
	# cabeza con salacot
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.23, 0)
	var hr := Vector3(0.22, 0.23, 0.21)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 26))
	h.append(_ell(Vector3(0, 0.44, -0.01), Vector3(0.24, 0.16, 0.24), Color("#E8DDB8"), Vector3.ZERO, T_HARD, 24))
	h.append(_ell(Vector3(0, 0.38, -0.01), Vector3(0.33, 0.025, 0.33), Color("#E8DDB8"), Vector3(-6, 0, 0), T_HARD, 26))
	hf.append(_cyl(Vector3(0, 0.41, -0.01), 0.236, 0.04, Color("#5A3A22"), Vector3(-6, 0, 0), T_HARD, 24))
	hf.append(_ell(Vector3(0, 0.6, -0.01), Vector3(0.03, 0.015, 0.03), Color("#E8DDB8"), Vector3.ZERO, T_HARD, 10))
	# barba de tres días y un parche de musgo
	for k in 10:
		var bx: float = -0.12 + k * 0.026
		hl.append(_on(hc, hr, Vector3(bx * 2.4, -0.55 - (k % 3) * 0.06, 1.0), Vector3(0.006, 0.006, 0.004), Color("#4A5A3A"), T_MATTE, 0.004, 6))
	hl.append(_on(hc, hr, Vector3(-0.85, 0.2, 0.6), Vector3(0.05, 0.04, 0.015), Color("#4A8A3A"), T_MATTE, 0.003, 10))
	_face(hl, hf, hc, hr, Color("#C8FF3A"), 0, 0.12, 0.4)
	var a: Array = []; var af: Array = []
	_arm(a, af, khaki, skin, skin)
	af.append(_cyl(Vector3(0, -0.12, 0), 0.058, 0.04, khaki_d))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# machete: mango de madera y hoja ancha curvada
	ar.append(_box(Vector3(0, -0.43, 0.03), Vector3(0.04, 0.12, 0.05), Color("#6A3A1E"), Vector3.ZERO, T_HARD))
	arf.append(_box(Vector3(0, -0.49, 0.03), Vector3(0.09, 0.02, 0.06), Color("#3A2A1A"), Vector3.ZERO, T_HARD))
	arf.append(_box(Vector3(0, -0.66, 0.04), Vector3(0.012, 0.32, 0.09), Color("#D8DEE6"), Vector3(-4, 0, 0), T_HARD))
	arf.append(_ell(Vector3(0, -0.82, 0.05), Vector3(0.007, 0.05, 0.05), Color("#D8DEE6"), Vector3.ZERO, T_HARD, 10))
	arl.append(_ell(Vector3(0.007, -0.7, 0.06), Vector3(0.002, 0.04, 0.025), BLOOD, Vector3.ZERO, T_MATTE, 8))
	arl.append(_ell(Vector3(0.007, -0.6, 0.075), Vector3(0.002, 0.025, 0.012), Color("#3A7A2A"), Vector3.ZERO, T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	_leg(l, lf, khaki_d, Color("#5A3A22"), 0.05)
	l.append(_cyl(Vector3(0, -0.3, 0), 0.055, 0.12, Color("#5A3A22"), Vector3.ZERO, T_HARD, 14))
	lf.append(_limb(Vector3(0.05, -0.28, 0.02), Vector3(0.05, -0.33, 0.02), 0.006, Color("#C8A040"), T_HARD))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


## Salpicadura pequeña (mancha y tres gotas) en el plano xy
static func _splat_on(out: Array, p: Vector3, rad: float, c: Color, seed_k: int) -> void:
	out.append(_ell(p, Vector3(rad, rad * 0.8, 0.01), c, Vector3.ZERO, T_MATTE, 10))
	for k in 3:
		var a: float = float(k + seed_k) * 2.39996
		out.append(_ell(p + Vector3(cos(a), sin(a), 0.0) * rad * 1.5, Vector3(rad, rad, 0.01) * 0.25, c, Vector3.ZERO, T_MATTE, 8))


# ------------------------------------------------------------ playa: bañista ahogado

## Bañista ahogado: piel azulada e hinchada, bañador de rayas, flotador de patito en la cintura,
## gafas de buceo en la frente con el tubo, algas colgando y una estrella de mar pegada, chanclas,
## y una pistola de agua de juguete... rota, que gotea, en la derecha.
static func _banista() -> Dictionary:
	var skin := Color("#9CC4D4")
	var skin_d := Color("#7AA2B4")
	var stripe_a := Color("#E83A4A")
	var stripe_b := Color("#F4F0E6")
	var duck := Color("#FFD23F")
	var weed := Color("#3A8A4A")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(_ell(Vector3(0, 0.26, 0), Vector3(0.17, 0.22, 0.14), skin, Vector3.ZERO, T_HARD, 22))
	# bañador de tirantes a rayas
	for k in 5:
		t.append(_cyl(Vector3(0, 0.03 + k * 0.05, 0), 0.165 - absf(k - 1.5) * 0.008, 0.05, stripe_a if k % 2 == 0 else stripe_b, Vector3.ZERO, -1, 22))
	for s in [-1.0, 1.0]:
		tf.append(_limb(Vector3(s * 0.08, 0.27, 0.12), Vector3(s * 0.1, 0.44, 0.04), 0.018, stripe_a, -1, Vector3(1, 1, 0.5)))
	# flotador de patito
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.28
	ring.rings = 28
	ring.ring_segments = 14
	t.append({"mesh": ring, "xf": Transform3D(Basis.from_scale(Vector3(1, 1.1, 1)), Vector3(0, 0.08, 0)), "color": duck, "kind": T_HARD})
	tf.append(_ell(Vector3(0, 0.15, 0.26), Vector3(0.08, 0.08, 0.075), duck, Vector3.ZERO, T_HARD, 16))
	tf.append(_ell(Vector3(0, 0.13, 0.33), Vector3(0.05, 0.02, 0.04), Color("#FF8A1A"), Vector3.ZERO, T_HARD, 12))
	for s in [-1.0, 1.0]:
		tl.append(_ell(Vector3(s * 0.035, 0.17, 0.322), Vector3(0.012, 0.014, 0.006), INK2, Vector3.ZERO, T_MATTE, 8))
	tl.append(_ell(Vector3(0.2, 0.09, 0.17), Vector3(0.04, 0.025, 0.01), Color("#2A1210"), Vector3(0, 50, 0), T_MATTE, 10))
	tl.append(_limb(Vector3(0.19, 0.09, 0.18), Vector3(0.22, 0.09, 0.15), 0.004, INK2, T_MATTE))
	# algas y estrella de mar pegada en el pecho
	for k in 3:
		var sx: float = -0.12 + k * 0.08
		var top := Vector3(sx, 0.42 - k * 0.03, 0.08)
		tf.append(_limb(top, top + Vector3(0.02, -0.12, 0.05), 0.012, weed))
		tf.append(_limb(top + Vector3(0.02, -0.12, 0.05), top + Vector3(-0.01, -0.2, 0.08), 0.01, weed))
	for k in 5:
		var aa: float = TAU * k / 5.0
		tf.append(_limb(Vector3(-0.07, 0.3, 0.135), Vector3(-0.07 + sin(aa) * 0.05, 0.3 + cos(aa) * 0.05, 0.13), 0.014, Color("#FF7A4A"), T_HARD))
	# cabeza hinchada con pelo mojado, gafas de buceo y tubo
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.23, 0)
	var hr := Vector3(0.24, 0.23, 0.22)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 26))
	h.append(_ell(Vector3(0, 0.33, -0.06), Vector3(0.24, 0.17, 0.2), Color("#3A3020"), Vector3(-20, 0, 0), -1, 20))
	for k in 5:
		var px: float = -0.16 + k * 0.08
		h.append(_limb(Vector3(px, 0.42, 0.06), Vector3(px * 1.2, 0.34, 0.16 - absf(px) * 0.3), 0.025, Color("#3A3020")))
	hf.append(_cyl(Vector3(0, 0.41, 0.0), 0.24, 0.035, Color("#2A2E36"), Vector3(-14, 0, 0), T_HARD, 26))
	hf.append(_ell(Vector3(0, 0.44, 0.17), Vector3(0.15, 0.065, 0.05), Color("#FF8A1A"), Vector3(-30, 0, 0), T_HARD, 18))
	hf.append(_ell(Vector3(0, 0.445, 0.2), Vector3(0.125, 0.048, 0.03), Color("#9AE8FF"), Vector3(-30, 0, 0), T_GLOW, 16))
	hf.append(_limb(Vector3(0.22, 0.35, 0.0), Vector3(0.24, 0.62, -0.02), 0.018, Color("#2EA8E8"), T_HARD))
	hf.append(_ell(Vector3(0.24, 0.64, -0.02), Vector3(0.025, 0.02, 0.025), Color("#FF8A1A"), Vector3.ZERO, T_HARD, 10))
	_face(hl, hf, hc, hr, Color("#7AF0FF"), 0, 0.1, 0.4)
	# moratones y una gota de agua
	hl.append(_on(hc, hr, Vector3(-0.7, -0.15, 0.7), Vector3(0.045, 0.035, 0.012), skin_d.darkened(0.2), T_MATTE, 0.003, 10))
	hf.append(_on(hc, hr, Vector3(0.75, 0.1, 0.65), Vector3(0.015, 0.025, 0.012), Color("#CFF4FF"), T_HARD, 0.01, 8))
	var a: Array = []; var af: Array = []
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.06, 0.06, 0.058), skin, Vector3.ZERO, T_HARD, 14))
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, -0.33, 0.01), 0.042, skin, T_HARD))
	a.append(_ell(Vector3(0, -0.37, 0.015), Vector3(0.05, 0.055, 0.036), skin_d, Vector3.ZERO, T_HARD, 12))
	for k in 3:
		af.append(_limb(Vector3(-0.025 + k * 0.025, -0.4, 0.02), Vector3(-0.03 + k * 0.03, -0.47, 0.04), 0.012, skin_d, T_HARD))
	af.append(_limb(Vector3(0.03, -0.2, 0.03), Vector3(0.0, -0.3, 0.045), 0.01, weed))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# pala de playa con un cangrejo... no: rastrillo de arena, verde, con púas
	arf.append(_limb(Vector3(0, -0.3, 0.03), Vector3(0, -0.74, 0.03), 0.016, Color("#3DDC84"), T_HARD))
	ar.append(_box(Vector3(0, -0.76, 0.03), Vector3(0.2, 0.035, 0.035), Color("#3DDC84"), Vector3.ZERO, T_HARD))
	for k in 6:
		arf.append(MeshKit.cone(Vector3(-0.085 + k * 0.034, -0.8, 0.03), 0.01, 0.06, Color("#3DDC84"), Vector3(180, 0, 0), T_HARD))
	arl.append(_ell(Vector3(0.05, -0.76, 0.05), Vector3(0.025, 0.012, 0.006), Color("#D9B26A"), Vector3.ZERO, T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.38, 0), 0.05, skin, T_HARD))
	l.append(_ell(Vector3(0, -0.425, 0.035), Vector3(0.06, 0.03, 0.095), skin, Vector3.ZERO, T_HARD, 12))
	lf.append(_ell(Vector3(0, -0.45, 0.035), Vector3(0.07, 0.012, 0.11), Color("#2EA8E8"), Vector3.ZERO, T_HARD, 14))
	lf.append(_limb(Vector3(-0.04, -0.45, 0.07), Vector3(0.0, -0.41, 0.08), 0.008, Color("#2EA8E8"), T_HARD))
	lf.append(_limb(Vector3(0.04, -0.45, 0.07), Vector3(0.0, -0.41, 0.08), 0.008, Color("#2EA8E8"), T_HARD))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ cojines: oveja sin sueño

## Oveja de peluche de las que se cuentan para dormir, sin sueño y zombi: lana de algodón a
## bolitas, cara negra con un botón cosido con X y un ojo saltón, gorro de dormir con borla,
## cencerro, la lana arrancada con el relleno fuera y una almohada con mordiscos en la mano.
static func _oveja() -> Dictionary:
	var wool := Color("#F2EEE4")
	var face := Color("#2A2430")
	var face_l := Color("#4A4050")
	var cap := Color("#4A6AD8")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	var bc := Vector3(0, 0.2, 0)
	var br := Vector3(0.21, 0.27, 0.18)
	t.append(_ell(bc, br, wool, Vector3.ZERO, T_COTTON, 22))
	for k in 26:
		var a: float = float(k) * 2.39996
		var yy: float = -1.0 + 2.0 * float(k) / 26.0
		var d := Vector3(cos(a) * sqrt(1.0 - yy * yy * 0.8), yy * 0.9, sin(a) * sqrt(1.0 - yy * yy * 0.8))
		tf.append(_ell(MeshKit._surf(bc, br, d, -0.02), Vector3(0.07, 0.065, 0.065) * (0.85 + 0.3 * MeshKit.rng_f(k)), wool, Vector3.ZERO, T_COTTON, 10))
	# roto en la barriga con el relleno fuera y costuras
	MeshKit._tear(tl, MeshKit._surf(bc, br, Vector3(0.3, -0.2, 1.0), 0.04), MeshKit._surf_n(bc, br, Vector3(0.3, -0.2, 1.0)), Vector2(0.06, 0.05), wool.darkened(0.1), 3)
	MeshKit._stuffing(tf, MeshKit._surf(bc, br, Vector3(0.3, -0.2, 1.0), 0.04), MeshKit._surf_n(bc, br, Vector3(0.3, -0.2, 1.0)), 0.06, 7, 2)
	# cencerro
	tf.append(_cyl(Vector3(0, 0.38, 0.17), 0.04, 0.06, Color("#E0B040"), Vector3(-10, 0, 0), T_HARD, 14, 0.028))
	tf.append(_limb(Vector3(-0.12, 0.45, 0.1), Vector3(0.12, 0.45, 0.1), 0.012, Color("#C8303A"), T_HARD))
	tl.append(_ell(Vector3(0, 0.35, 0.19), Vector3(0.012, 0.012, 0.012), INK2, Vector3.ZERO, T_MATTE, 8))
	# cabeza: cara negra alargada, tupé de lana, orejas caídas y gorro de dormir con borla
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.2, 0.04)
	var hr := Vector3(0.17, 0.21, 0.19)
	h.append(_ell(hc, hr, face, Vector3(-10, 0, 0), T_CLOTH, 24))
	h.append(_ell(Vector3(0, 0.12, 0.16), Vector3(0.12, 0.1, 0.1), face_l, Vector3.ZERO, T_CLOTH, 18))
	for k in 7:
		var a2: float = float(k) * 0.9
		hf.append(_ell(Vector3(cos(a2) * 0.1, 0.38 + sin(a2) * 0.02, -0.02 + sin(a2 * 1.7) * 0.06), Vector3(0.07, 0.06, 0.065), wool, Vector3.ZERO, T_COTTON, 10))
	for s in [-1.0, 1.0]:
		h.append(_ell(Vector3(s * 0.2, 0.22, 0.0), Vector3(0.1, 0.035, 0.05), face, Vector3(0, s * 20, s * -35), T_CLOTH, 14))
		hl.append(_ell(Vector3(s * 0.205, 0.215, 0.015), Vector3(0.07, 0.02, 0.03), Color("#E8A0B8"), Vector3(0, s * 20, s * -35), T_MATTE, 12))
	h.append(_cyl(Vector3(-0.02, 0.47, -0.02), 0.17, 0.12, cap, Vector3(-10, 0, 12), -1, 22, 0.12))
	h.append(_limb(Vector3(-0.03, 0.52, -0.03), Vector3(-0.15, 0.66, -0.12), 0.08, cap, -1))
	h.append(_limb(Vector3(-0.15, 0.66, -0.12), Vector3(-0.3, 0.6, -0.16), 0.05, cap, -1))
	hf.append(_ell(Vector3(-0.34, 0.56, -0.16), Vector3(0.055, 0.055, 0.055), Color("#FFFFFF"), Vector3.ZERO, T_COTTON, 12))
	hf.append(_cyl(Vector3(-0.02, 0.42, -0.02), 0.175, 0.03, Color("#FFFFFF"), Vector3(-10, 0, 12), -1, 22))
	for k in 5:
		hl.append(_ell(Vector3(-0.09 + k * 0.04, 0.48 + (k % 2) * 0.03, 0.12), Vector3(0.012, 0.012, 0.005), Color("#FFE04A"), Vector3(-30, 0, 0), T_MATTE, 8))
	# ojos: botón con X a la izquierda, ojo saltón inyectado en sangre a la derecha
	hf.append(_cyl(Vector3(-0.075, 0.26, 0.2), 0.042, 0.02, Color("#C8303A"), Vector3(80, 0, 0), T_HARD, 16))
	for k in 2:
		hl.append(_box(Vector3(-0.075, 0.262, 0.215), Vector3(0.06, 0.008, 0.006), Color("#F4F0E6"), Vector3(80, 0, 45 if k == 0 else -45), T_MATTE))
	hf.append(_ell(Vector3(0.075, 0.27, 0.19), Vector3(0.052, 0.056, 0.04), Color("#FFFFFF"), Vector3.ZERO, T_HARD, 16))
	hf.append(_ell(Vector3(0.078, 0.265, 0.228), Vector3(0.016, 0.018, 0.006), Color("#FF3030"), Vector3.ZERO, T_GLOW, 10))
	for k in 3:
		var aa: float = float(k) * 2.0 + 0.5
		hl.append(_limb(Vector3(0.075 + cos(aa) * 0.045, 0.27 + sin(aa) * 0.045, 0.222), Vector3(0.075 + cos(aa) * 0.02, 0.27 + sin(aa) * 0.02, 0.232), 0.003, Color("#E0303A"), T_MATTE))
	# boca abierta con dientes de oveja (cuadrados) y colmillos
	hl.append(_ell(Vector3(0, 0.07, 0.235), Vector3(0.075, 0.04, 0.02), Color("#3A0614"), Vector3(-10, 0, 0), T_MATTE, 14))
	for k in 4:
		hf.append(_box(Vector3(-0.045 + k * 0.03, 0.095, 0.245), Vector3(0.024, 0.025, 0.012), Color("#F2ECD2"), Vector3(-10, 0, 0), T_HARD))
	for s in [-1.0, 1.0]:
		hf.append(MeshKit.cone(Vector3(s * 0.06, 0.06, 0.24), 0.01, 0.035, Color("#F2ECD2"), Vector3(0, 0, 0), T_HARD))
	MeshKit._seam(hl, hc, hr, Vector3(-0.2, 0.9, 0.4), Vector3(0.6, 0.2, 0.9), 4, Color("#E8E0D0"), 0.04, true, true)
	# brazos de lana con pezuñas negras; la derecha agarra una almohada mordida
	var a: Array = []; var af: Array = []
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.07, 0.07, 0.065), wool, Vector3.ZERO, T_COTTON, 12))
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, -0.3, 0.01), 0.055, wool, T_COTTON))
	a.append(_ell(Vector3(0, -0.36, 0.015), Vector3(0.045, 0.06, 0.04), face, Vector3.ZERO, T_HARD, 12))
	af.append(_box(Vector3(0, -0.4, 0.015), Vector3(0.006, 0.04, 0.05), face_l, Vector3.ZERO, T_HARD))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	ar.append(_ell(Vector3(0, -0.6, 0.05), Vector3(0.06, 0.2, 0.15), Color("#E8F0FF"), Vector3.ZERO, T_CLOTH, 18))
	for k in 4:
		arf.append(_ell(Vector3(0, -0.42 - k * 0.12, 0.11 + (k % 2) * 0.02), Vector3(0.05, 0.02, 0.03), Color("#9AB0F0"), Vector3.ZERO, T_MATTE, 10))
	MeshKit._stuffing(arf, Vector3(0, -0.78, 0.07), Vector3(0, -1, 0.3).normalized(), 0.05, 6, 4)
	arl.append(_ell(Vector3(0.062, -0.55, 0.05), Vector3(0.002, 0.04, 0.03), Color("#3A0614"), Vector3.ZERO, T_MATTE, 10))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.36, 0), 0.05, face_l, T_CLOTH))
	l.append(_ell(Vector3(0, -0.4, 0.02), Vector3(0.06, 0.045, 0.07), face, Vector3.ZERO, T_HARD, 12))
	lf.append(_box(Vector3(0, -0.4, 0.07), Vector3(0.006, 0.07, 0.04), face_l, Vector3.ZERO, T_HARD))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ jardín: gnomo zombi

## Gnomo de jardín de cerámica, rajado y zombi: gorro rojo altísimo y doblado, barba blanca
## larga con manchas, narizota, mofletes, camisa azul y cinturón, pantalón marrón, botas, y un
## rastrillo; le asoma una lombriz por la grieta de la cabeza.
static func _gnomo() -> Dictionary:
	var hat := Color("#D8302A")
	var beard := Color("#F4F0E6")
	var shirt := Color("#2E6AD8")
	var pants := Color("#6A4A2A")
	var skin := Color("#E8C0A0")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(_ell(Vector3(0, 0.22, 0), Vector3(0.19, 0.25, 0.16), shirt, Vector3.ZERO, T_HARD, 22))
	t.append(_ell(Vector3(0, 0.04, 0), Vector3(0.18, 0.12, 0.15), pants, Vector3.ZERO, T_HARD, 18))
	tf.append(_cyl(Vector3(0, 0.1, 0), 0.185, 0.045, Color("#2A2228"), Vector3.ZERO, T_HARD, 22))
	tf.append(_box(Vector3(0, 0.1, 0.18), Vector3(0.08, 0.06, 0.02), Color("#F2C230"), Vector3.ZERO, T_HARD))
	tl.append(_box(Vector3(0, 0.1, 0.19), Vector3(0.05, 0.03, 0.01), Color("#2A2228"), Vector3.ZERO, T_MATTE))
	# barba larga por delante del pecho, con mechones
	t.append(_ell(Vector3(0, 0.3, 0.12), Vector3(0.15, 0.2, 0.08), beard, Vector3(-8, 0, 0), T_HARD, 18))
	for k in 5:
		var bx: float = -0.1 + k * 0.05
		tf.append(MeshKit.cone(Vector3(bx, 0.12 - (k % 2) * 0.03, 0.15), 0.035, 0.1, beard, Vector3(180, 0, (k - 2) * 8), T_HARD))
	tl.append(_ell(Vector3(0.04, 0.22, 0.2), Vector3(0.035, 0.03, 0.008), BLOOD, Vector3(-8, 0, 0), T_MATTE, 10))
	tl.append(_ell(Vector3(-0.06, 0.32, 0.195), Vector3(0.025, 0.02, 0.008), Color("#5A6A3A"), Vector3(-8, 0, 0), T_MATTE, 10))
	# grietas de cerámica en la tripa
	var cr := [Vector3(0.12, 0.3, 0.1), Vector3(0.15, 0.22, 0.08), Vector3(0.13, 0.14, 0.1)]
	for k in cr.size() - 1:
		tl.append(_limb(cr[k], cr[k + 1], 0.006, INK2, T_MATTE))
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.18, 0)
	var hr := Vector3(0.2, 0.19, 0.19)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 24))
	# gorro cónico muy alto, doblado hacia atrás
	h.append(_cyl(Vector3(0, 0.38, -0.02), 0.22, 0.26, hat, Vector3(-10, 0, 0), T_HARD, 24, 0.13))
	h.append(_cyl(Vector3(0, 0.6, -0.1), 0.13, 0.24, hat, Vector3(-28, 0, 6), T_HARD, 20, 0.05))
	h.append(MeshKit.cone(Vector3(-0.02, 0.76, -0.22), 0.05, 0.16, hat, Vector3(-70, 0, 20), T_HARD))
	hf.append(_cyl(Vector3(0, 0.27, -0.01), 0.222, 0.03, hat.darkened(0.25), Vector3(-10, 0, 0), T_HARD, 24))
	# mofletes, narizota y bigote sobre la barba
	for s in [-1.0, 1.0]:
		hf.append(_ell(Vector3(s * 0.12, 0.13, 0.13), Vector3(0.06, 0.05, 0.05), Color("#F09080"), Vector3.ZERO, T_HARD, 12))
		hf.append(_ell(Vector3(s * 0.07, 0.07, 0.17), Vector3(0.08, 0.035, 0.04), beard, Vector3(0, s * 15, s * -20), T_HARD, 12))
		hf.append(_ell(Vector3(s * 0.08, 0.27, 0.15), Vector3(0.05, 0.02, 0.025), beard, Vector3(0, s * 15, s * -30), T_HARD, 10))
	hf.append(_ell(Vector3(0, 0.15, 0.2), Vector3(0.055, 0.05, 0.05), Color("#E8806A"), Vector3.ZERO, T_HARD, 14))
	for s in [-1.0, 1.0]:
		var k: float = 1.15 if s > 0 else 0.95
		hl.append(_on(hc, hr, Vector3(s * 0.38, 0.38, 1.0), Vector3(0.055, 0.045, 0.02) * k, INK2, T_MATTE, 0.004, 12))
		hf.append(_on(hc, hr, Vector3(s * 0.38, 0.36, 1.0), Vector3(0.017, 0.02, 0.008) * k, Color("#FF3030"), T_GLOW, 0.016, 8))
	# boca entre el bigote y la barba, con dientes
	hl.append(_ell(Vector3(0, 0.035, 0.17), Vector3(0.07, 0.03, 0.02), Color("#3A0614"), Vector3.ZERO, T_MATTE, 12))
	for k in 4:
		hf.append(MeshKit.cone(Vector3(-0.045 + k * 0.03, 0.05, 0.18), 0.009, 0.03, Color("#F2ECD2"), Vector3(180, 0, 0), T_HARD))
	# grieta en la cabeza con una lombriz asomando
	var cr2 := [Vector3(-0.15, 0.3, 0.06), Vector3(-0.12, 0.22, 0.12), Vector3(-0.16, 0.16, 0.12)]
	for k in cr2.size() - 1:
		hl.append(_limb(cr2[k], cr2[k + 1], 0.008, INK2, T_MATTE))
	hf.append(_limb(Vector3(-0.16, 0.24, 0.1), Vector3(-0.24, 0.27, 0.12), 0.013, Color("#E88AA0"), T_HARD))
	hf.append(_limb(Vector3(-0.24, 0.27, 0.12), Vector3(-0.27, 0.22, 0.15), 0.012, Color("#E88AA0"), T_HARD))
	var a: Array = []; var af: Array = []
	_arm(a, af, shirt, skin, skin, Color.TRANSPARENT, true)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# rastrillo: palo de madera y peine de púas de metal
	arf.append(_limb(Vector3(0, -0.25, 0.03), Vector3(0, -0.8, 0.03), 0.016, Color("#B07A40"), T_HARD))
	ar.append(_box(Vector3(0, -0.82, 0.03), Vector3(0.2, 0.03, 0.03), Color("#8A929C"), Vector3.ZERO, T_HARD))
	for k in 7:
		arf.append(_limb(Vector3(-0.09 + k * 0.03, -0.83, 0.03), Vector3(-0.09 + k * 0.03, -0.9, 0.06), 0.006, Color("#B8BEC8"), T_HARD))
	arl.append(_ell(Vector3(0.03, -0.86, 0.05), Vector3(0.03, 0.015, 0.006), BLOOD, Vector3.ZERO, T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.3, 0), 0.06, pants, T_HARD))
	l.append(_cyl(Vector3(0, -0.34, 0.0), 0.062, 0.1, Color("#3A2A1E"), Vector3.ZERO, T_HARD, 14))
	l.append(_ell(Vector3(0, -0.4, 0.04), Vector3(0.068, 0.045, 0.1), Color("#3A2A1E"), Vector3.ZERO, T_HARD, 12))
	lf.append(_ell(Vector3(0, -0.435, 0.04), Vector3(0.07, 0.012, 0.102), Color("#1E1610"), Vector3.ZERO, T_HARD, 12))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ espacio: astronauta zombi

## Astronauta de juguete zombi: traje blanco acolchado con parches de colores, mochila de
## oxígeno con lucecitas, casco redondo con el visor dorado rajado por el que brillan los ojos y
## se ven los dientes, tubos, y una pistola de rayos de hojalata en la derecha.
static func _astronauta() -> Dictionary:
	var suit := Color("#F0F0F4")
	var suit_d := Color("#C8CCD8")
	var orange := Color("#FF7A1A")
	var visor := Color("#3A2A4A")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(_ell(Vector3(0, 0.26, 0), Vector3(0.18, 0.22, 0.15), suit, Vector3.ZERO, -1, 22))
	t.append(_ell(Vector3(0, 0.05, 0), Vector3(0.17, 0.12, 0.14), suit, Vector3.ZERO, -1, 18))
	tf.append(_cyl(Vector3(0, 0.12, 0), 0.172, 0.04, suit_d, Vector3.ZERO, T_HARD, 22))
	# panel de mandos en el pecho
	tf.append(_box(Vector3(0, 0.28, 0.14), Vector3(0.14, 0.1, 0.03), Color("#8A929C"), Vector3(-10, 0, 0), T_HARD))
	var lights := [Color("#FF3030"), Color("#3AFF6A"), Color("#FFD23F")]
	for k in 3:
		tf.append(_ell(Vector3(-0.04 + k * 0.04, 0.3, 0.158), Vector3(0.013, 0.013, 0.008), lights[k], Vector3.ZERO, T_GLOW, 8))
	tf.append(_box(Vector3(0, 0.255, 0.158), Vector3(0.1, 0.015, 0.006), Color("#2A2E36"), Vector3(-10, 0, 0), T_HARD))
	tf.append(_box(Vector3(-0.1, 0.38, 0.11), Vector3(0.06, 0.04, 0.01), Color("#2E6AD8"), Vector3(-10, -25, 0), T_HARD))
	tf.append(_box(Vector3(0.1, 0.38, 0.11), Vector3(0.05, 0.05, 0.01), orange, Vector3(-10, 25, 0), T_HARD))
	# mochila de oxígeno y tubos al casco
	t.append(_box(Vector3(0, 0.28, -0.16), Vector3(0.26, 0.3, 0.1), suit_d, Vector3.ZERO, T_HARD))
	for s in [-1.0, 1.0]:
		tf.append(_cyl(Vector3(s * 0.07, 0.3, -0.22), 0.045, 0.26, Color("#E8E8EC"), Vector3.ZERO, T_HARD, 14))
		tf.append(_limb(Vector3(s * 0.12, 0.42, -0.12), Vector3(s * 0.1, 0.48, 0.02), 0.014, Color("#4A6AD8"), T_HARD))
	tl.append(_ell(Vector3(0.08, 0.1, 0.13), Vector3(0.04, 0.03, 0.01), Color("#6A5A4A"), Vector3(0, 20, 0), T_MATTE, 10))
	_splat_on(tl, Vector3(-0.06, 0.16, 0.14), 0.025, Color("#6AE84A"), 5)
	# casco: bola blanca, visor oscuro con reflejo, grieta, ojos que brillan y dientes dentro
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.25, 0.25, 0.24)
	h.append(_ell(hc, hr, suit, Vector3.ZERO, T_HARD, 28))
	hf.append(_on(hc, hr, Vector3(0, 0.0, 1.0), Vector3(0.19, 0.15, 0.06), visor, T_HARD, -0.01, 20))
	hf.append(_on(hc, hr, Vector3(-0.35, 0.3, 1.0), Vector3(0.06, 0.03, 0.01), Color("#FFE8A0"), T_GLOW, 0.025, 10))
	hf.append(_cyl(Vector3(0, 0.0, 0), 0.17, 0.06, suit_d, Vector3.ZERO, T_HARD, 24))
	for s in [-1.0, 1.0]:
		hf.append(_on(hc, hr, Vector3(s * 0.3, 0.05, 1.0), Vector3(0.028, 0.034, 0.01), Color("#7AFF3A"), T_GLOW, 0.03, 10))
		hf.append(_cyl(Vector3(s * 0.245, 0.24, 0.0), 0.05, 0.03, suit_d, Vector3(0, 0, 90), T_HARD, 16))
	for k in 5:
		hf.append(MeshKit.cone(MeshKit._surf(hc, hr, Vector3(-0.2 + k * 0.1, -0.3, 1.0), 0.035), 0.012, 0.035, Color("#E8E2C8"), Vector3(180, 0, 0), T_HARD))
	var crk := [Vector3(0.05, -0.1, 1.0), Vector3(0.15, 0.05, 1.0), Vector3(0.1, 0.18, 1.0), Vector3(0.22, 0.3, 1.0)]
	for k in crk.size() - 1:
		hl.append(_limb(MeshKit._surf(hc, hr, crk[k], 0.045), MeshKit._surf(hc, hr, crk[k + 1], 0.045), 0.006, Color("#F4F4FF"), T_MATTE))
	# antena
	hf.append(_limb(Vector3(0.12, 0.42, -0.05), Vector3(0.16, 0.56, -0.08), 0.008, Color("#8A929C"), T_HARD))
	hf.append(_ell(Vector3(0.165, 0.575, -0.08), Vector3(0.02, 0.02, 0.02), Color("#FF3030"), Vector3.ZERO, T_GLOW, 8))
	var a: Array = []; var af: Array = []
	a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.07, 0.07, 0.07), suit, Vector3.ZERO, -1, 14))
	a.append(_limb(Vector3(0, -0.04, 0), Vector3(0, -0.3, 0.01), 0.055, suit))
	for k in 2:
		af.append(_cyl(Vector3(0, -0.12 - k * 0.1, 0.0), 0.058, 0.02, suit_d))
	a.append(_cyl(Vector3(0, -0.33, 0.01), 0.06, 0.04, orange, Vector3.ZERO, T_HARD, 14))
	a.append(_ell(Vector3(0, -0.38, 0.015), Vector3(0.05, 0.055, 0.04), suit_d, Vector3.ZERO, T_HARD, 12))
	for k in 3:
		af.append(_limb(Vector3(-0.025 + k * 0.025, -0.41, 0.02), Vector3(-0.03 + k * 0.03, -0.47, 0.04), 0.012, suit_d, T_HARD))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# pistola de rayos de hojalata: culata, depósito y anillos, punta que brilla
	ar.append(_box(Vector3(0, -0.42, 0.05), Vector3(0.04, 0.1, 0.06), Color("#D8302A"), Vector3.ZERO, T_HARD))
	ar.append(_cyl(Vector3(0, -0.58, 0.05), 0.04, 0.22, Color("#C8D0DA"), Vector3.ZERO, T_HARD, 16, 0.025))
	for k in 3:
		arf.append(_cyl(Vector3(0, -0.52 - k * 0.05, 0.05), 0.052 - k * 0.006, 0.014, Color("#FFD23F"), Vector3.ZERO, T_HARD, 16))
	arf.append(_ell(Vector3(0, -0.71, 0.05), Vector3(0.022, 0.022, 0.022), Color("#7AFF3A"), Vector3.ZERO, T_GLOW, 10))
	arf.append(_ell(Vector3(0, -0.47, 0.1), Vector3(0.03, 0.03, 0.03), Color("#7AFF3A"), Vector3.ZERO, T_GLOW, 10))
	arl.append(_cyl(Vector3(0, -0.47, 0.13), 0.025, 0.004, INK2, Vector3(90, 0, 0), T_MATTE, 10))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.34, 0), 0.058, suit))
	lf.append(_cyl(Vector3(0, -0.18, 0.0), 0.062, 0.02, suit_d))
	l.append(_ell(Vector3(0, -0.4, 0.035), Vector3(0.07, 0.055, 0.1), suit_d, Vector3.ZERO, T_HARD, 14))
	lf.append(_ell(Vector3(0, -0.445, 0.035), Vector3(0.072, 0.015, 0.102), Color("#4A4E58"), Vector3.ZERO, T_HARD, 14))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ hamburguesería: camarera en patines

## Camarera de los años 60 en patines, zombi: vestido rosa de cuadros con delantal blanco,
## gorrito de papel, coleta alta con lazo, chapa con su nombre, patines de cuatro ruedas y una
## bandeja en alto con una hamburguesa con dientes y un batido.
static func _camarera() -> Dictionary:
	var pink := Color("#FF7AA8")
	var pink_d := Color("#D8508A")
	var white := Color("#F6F4EC")
	var skin := Color("#D8D4C0")
	var hair := Color("#E8C040")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	_body(t, pink, pink, 0.23)
	# cuadros del vestido
	for k in 6:
		var aa: float = -0.8 + k * 0.32
		tl.append(_limb(Vector3(sin(aa) * 0.2, -0.2, cos(aa) * 0.2), Vector3(sin(aa) * 0.15, 0.14, cos(aa) * 0.15), 0.006, pink_d, T_MATTE))
	for k in 3:
		tl.append(_cyl(Vector3(0, -0.15 + k * 0.1, 0), 0.208 - k * 0.022, 0.012, pink_d, Vector3.ZERO, T_MATTE, 24))
	t.append(_ell(Vector3(0, -0.05, 0.13), Vector3(0.14, 0.15, 0.08), white, Vector3(-10, 0, 0), -1, 16))
	for k in 7:
		tf.append(_ell(Vector3(-0.12 + k * 0.04, -0.19, 0.17 - absf(-0.12 + k * 0.04) * 0.25), Vector3(0.025, 0.018, 0.015), white, Vector3.ZERO, -1, 8))
	tf.append(_ell(Vector3(0, 0.46, 0), Vector3(0.13, 0.04, 0.1), white, Vector3.ZERO, -1, 16))
	tf.append(_cyl(Vector3(0.08, 0.33, 0.115), 0.035, 0.01, Color("#FFD23F"), Vector3(78, 0, 0), T_HARD, 16))
	tl.append(_box(Vector3(0.08, 0.333, 0.122), Vector3(0.04, 0.006, 0.003), Color("#D8302A"), Vector3(78, 0, 0), T_MATTE))
	_splat_on(tl, Vector3(-0.06, 0.0, 0.21), 0.03, Color("#D8302A"), 4)
	_splat_on(tl, Vector3(0.07, -0.1, 0.2), 0.022, Color("#FFC21A"), 8)
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.24, 0)
	var hr := Vector3(0.23, 0.24, 0.22)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 26))
	h.append(_ell(Vector3(0, 0.34, -0.04), Vector3(0.245, 0.2, 0.23), hair, Vector3(-15, 0, 0), -1, 22))
	# flequillo cardado y coleta alta
	h.append(_ell(Vector3(0, 0.42, 0.12), Vector3(0.18, 0.08, 0.08), hair, Vector3(20, 0, 0), -1, 18))
	h.append(_ell(Vector3(0.0, 0.48, -0.3), Vector3(0.08, 0.16, 0.08), hair, Vector3(-40, 0, 0), -1, 16))
	h.append(_ell(Vector3(0.0, 0.33, -0.36), Vector3(0.06, 0.1, 0.06), hair, Vector3(-10, 0, 0), -1, 14))
	hf.append(_ell(Vector3(0, 0.55, -0.22), Vector3(0.05, 0.045, 0.04), Color("#3ACBE8"), Vector3.ZERO, -1, 12))
	for s in [-1.0, 1.0]:
		hf.append(_ell(Vector3(s * 0.08, 0.56, -0.22), Vector3(0.07, 0.045, 0.025), Color("#3ACBE8"), Vector3(0, 0, s * 25), -1, 12))
	# gorrito de papel
	hf.append(_box(Vector3(0, 0.49, 0.05), Vector3(0.24, 0.07, 0.1), white, Vector3(-20, 0, 0), T_HARD))
	hf.append(_box(Vector3(0, 0.47, 0.1), Vector3(0.245, 0.02, 0.012), Color("#D8302A"), Vector3(-20, 0, 0), T_HARD))
	_face(hl, hf, hc, hr, Color("#FF3A8A"), 1, 0.1, 0.4)
	# pestañas postizas y lunar
	for s in [-1.0, 1.0]:
		for k in 3:
			hl.append(_limb(MeshKit._surf(hc, hr, Vector3(s * (0.32 + k * 0.08), 0.24, 1.0), 0.005), MeshKit._surf(hc, hr, Vector3(s * (0.36 + k * 0.1), 0.34, 1.0), 0.02), 0.004, INK2, T_MATTE))
	hl.append(_on(hc, hr, Vector3(0.45, -0.22, 1.0), Vector3(0.01, 0.01, 0.004), INK2, T_MATTE, 0.005, 6))
	var a: Array = []; var af: Array = []
	_arm(a, af, pink, skin, skin, white)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# bandeja en la palma: con el brazo en alto (-Y del brazo = arriba) queda horizontal, y lo que
	# lleva encima va hacia -Y
	var tr := Vector3(0, -0.47, 0.0)
	ar.append(_cyl(tr, 0.17, 0.02, Color("#C8D0DA"), Vector3.ZERO, T_HARD, 26))
	arf.append(_cyl(tr + Vector3(0, 0.012, 0), 0.175, 0.012, Color("#9AA2AE"), Vector3.ZERO, T_HARD, 26))
	# hamburguesa con dientes y ojos
	var bg: Vector3 = tr + Vector3(0.05, -0.07, 0.03)
	arf.append(_ell(bg + Vector3(0, 0.035, 0), Vector3(0.08, 0.02, 0.08), Color("#D89040"), Vector3.ZERO, T_HARD, 14))
	arf.append(_cyl(bg + Vector3(0, 0.01, 0), 0.085, 0.025, Color("#5A2A1A"), Vector3.ZERO, T_HARD, 18))
	arf.append(_cyl(bg + Vector3(0, -0.008, 0), 0.088, 0.01, Color("#5AD83A"), Vector3.ZERO, T_HARD, 18))
	arf.append(_cyl(bg + Vector3(0, -0.016, 0), 0.082, 0.008, Color("#FFC21A"), Vector3(0, 45, 0), T_HARD, 4))
	ar.append(_ell(bg + Vector3(0, -0.05, 0), Vector3(0.085, 0.045, 0.085), Color("#E8A050"), Vector3.ZERO, T_HARD, 18))
	for k in 5:
		arf.append(MeshKit.cone(bg + Vector3(-0.05 + k * 0.025, -0.02, 0.08), 0.008, 0.03, Color("#F4ECD2"), Vector3(90, 0, 0), T_HARD))
	for sx in [-1.0, 1.0]:
		arl.append(_ell(bg + Vector3(sx * 0.03, -0.07, 0.065), Vector3(0.012, 0.012, 0.006), Color("#FF3030"), Vector3.ZERO, T_GLOW, 8))
	# batido rosa con pajita y cereza
	var ms: Vector3 = tr + Vector3(-0.08, -0.08, -0.03)
	ar.append(_cyl(ms, 0.035, 0.14, Color("#F0F4FF"), Vector3(180, 0, 0), T_HARD, 14, 0.045))
	arf.append(_ell(ms + Vector3(0, -0.075, 0), Vector3(0.045, 0.03, 0.045), Color("#FFB0D0"), Vector3.ZERO, T_HARD, 12))
	arf.append(_ell(ms + Vector3(0, -0.11, 0), Vector3(0.015, 0.015, 0.015), Color("#D8102A"), Vector3.ZERO, T_HARD, 8))
	arf.append(_limb(ms + Vector3(0.01, -0.06, 0), ms + Vector3(0.04, -0.17, 0.02), 0.006, Color("#FF3A5A"), T_HARD))
	var l: Array = []; var lf: Array = []
	l.append(_limb(Vector3(0, 0.0, 0), Vector3(0, -0.33, 0), 0.042, skin, T_HARD))
	l.append(_cyl(Vector3(0, -0.29, 0.0), 0.048, 0.06, white, Vector3.ZERO, -1, 12))
	# patín blanco de bota alta con cuatro ruedas de colores
	l.append(_cyl(Vector3(0, -0.36, 0.0), 0.055, 0.1, white, Vector3.ZERO, T_HARD, 14))
	l.append(_ell(Vector3(0, -0.4, 0.035), Vector3(0.058, 0.045, 0.09), white, Vector3.ZERO, T_HARD, 14))
	lf.append(_box(Vector3(0, -0.445, 0.035), Vector3(0.07, 0.02, 0.19), Color("#9AA2AE"), Vector3.ZERO, T_HARD))
	for z in [-0.04, 0.11]:
		for s in [-1.0, 1.0]:
			lf.append(_cyl(Vector3(s * 0.04, -0.47, z), 0.028, 0.025, Color("#3ACBE8") if s < 0 else Color("#FF7AA8"), Vector3(0, 0, 90), T_HARD, 14))
	lf.append(_ell(Vector3(0, -0.41, 0.13), Vector3(0.025, 0.022, 0.02), Color("#FF3A5A"), Vector3.ZERO, T_HARD, 10))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ librería: bibliotecaria

## Bibliotecaria zombi: moño gris con un lápiz clavado, gafas de media luna con cadenita, rebeca
## morada con botones sobre blusa con lazo, falda larga marrón, medias y zapatos planos; con un
## dedo en la boca pidiendo silencio y un libro abierto con dientes y lengua en la derecha.
static func _bibliotecaria() -> Dictionary:
	var cardi := Color("#7A4AA8")
	var cardi_d := Color("#5A3480")
	var blouse := Color("#F4EEDC")
	var skirt := Color("#6A4A3A")
	var skin := Color("#C4D2A8")
	var hair := Color("#8A8494")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	_body(t, cardi, skirt, 0.2)
	t.append(_cyl(Vector3(0, -0.2, 0), 0.21, 0.12, skirt, Vector3.ZERO, -1, 24, 0.2))
	t.append(_ell(Vector3(0, 0.3, 0.07), Vector3(0.07, 0.16, 0.06), blouse, Vector3(-8, 0, 0), -1, 14))
	for s in [-1.0, 1.0]:
		tf.append(_limb(Vector3(s * 0.06, 0.45, 0.08), Vector3(s * 0.07, 0.12, 0.125), 0.02, cardi_d, -1, Vector3(1, 1, 0.5)))
		tf.append(_ell(Vector3(s * 0.04, 0.44, 0.1), Vector3(0.05, 0.025, 0.02), blouse, Vector3(0, 0, s * 30), -1, 10))
	for k in 4:
		tf.append(_ell(Vector3(0.075, 0.38 - k * 0.07, 0.13), Vector3(0.014, 0.014, 0.008), Color("#E8D8A0"), Vector3.ZERO, T_HARD, 8))
	# bolsillo con fichas de préstamo y un sello
	tf.append(_box(Vector3(-0.08, 0.13, 0.13), Vector3(0.07, 0.06, 0.015), cardi_d, Vector3(-10, 0, 0)))
	tf.append(_box(Vector3(-0.085, 0.17, 0.125), Vector3(0.05, 0.05, 0.006), Color("#F4F0E0"), Vector3(-10, 0, 5), T_HARD))
	tl.append(_box(Vector3(-0.08, 0.05, 0.2), Vector3(0.05, 0.03, 0.005), Color("#D8302A"), Vector3(-10, 0, 12), T_MATTE))
	tl.append(_ell(Vector3(0.1, 0.22, 0.12), Vector3(0.03, 0.025, 0.008), BLOOD, Vector3(0, 30, 0), T_MATTE, 10))
	MeshKit._seam(tl, Vector3(0, 0.27, 0), Vector3(0.155, 0.2, 0.12), Vector3(-0.9, 0.3, 0.5), Vector3(-0.9, -0.3, 0.5), 3, INK2, 0.04, true, true)
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.24, 0)
	var hr := Vector3(0.23, 0.25, 0.22)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 26))
	h.append(_ell(Vector3(0, 0.33, -0.08), Vector3(0.24, 0.19, 0.2), hair, Vector3(-30, 0, 0), -1, 22))
	h.append(_ell(Vector3(0, 0.5, -0.12), Vector3(0.13, 0.1, 0.12), hair, Vector3(-20, 0, 0), -1, 18))
	for k in 4:
		var aa: float = float(k) * 1.6
		h.append(_limb(Vector3(cos(aa) * 0.1, 0.52, -0.12 + sin(aa) * 0.08), Vector3(cos(aa) * 0.18, 0.56 + sin(aa) * 0.04, -0.14 + sin(aa) * 0.12), 0.012, hair))
	hf.append(_limb(Vector3(-0.08, 0.46, -0.05), Vector3(0.12, 0.62, -0.2), 0.012, Color("#FFC21A"), T_HARD))
	# torre de libros en equilibrio sobre el moño (desde la cámara de arriba es lo que se ve)
	var cols := [Color("#D8302A"), Color("#2E6AD8"), Color("#3AA84A"), Color("#F2C230")]
	for k in 4:
		var by: float = 0.6 + k * 0.055
		h.append(_box(Vector3(0.01 * (k % 2), by, -0.06), Vector3(0.26 - k * 0.02, 0.05, 0.19 - k * 0.01), cols[k], Vector3(0, k * 17 - 20, 0), T_HARD))
		hf.append(_box(Vector3(0.01 * (k % 2), by, -0.06), Vector3(0.24 - k * 0.02, 0.04, 0.2 - k * 0.01), Color("#F4ECD2"), Vector3(0, k * 17 - 20, 0), T_HARD))
	hf.append(MeshKit.cone(Vector3(-0.09, 0.45, -0.04), 0.012, 0.03, Color("#E8C8A0"), Vector3(0, 0, 130), T_HARD))
	_face(hl, hf, hc, hr, Color("#FFE04A"), 0, 0.1, 0.4)
	# gafas de media luna en la punta de la nariz, con cadenita
	hf.append(_ell(Vector3(0, 0.18, 0.225), Vector3(0.03, 0.035, 0.03), skin.darkened(0.08), Vector3.ZERO, T_HARD, 10))
	for s in [-1.0, 1.0]:
		hf.append(_box(Vector3(s * 0.07, 0.19, 0.225), Vector3(0.08, 0.008, 0.008), Color("#C8A030"), Vector3(0, s * -18, 0), T_HARD))
		hf.append(_ell(Vector3(s * 0.07, 0.175, 0.226), Vector3(0.04, 0.02, 0.004), Color("#DFF4FF"), Vector3(0, s * -18, 0), T_GLOW, 10))
		hl.append(_limb(Vector3(s * 0.11, 0.19, 0.2), Vector3(s * 0.2, -0.05, 0.08), 0.003, Color("#C8A030"), T_MATTE))
	var a: Array = []; var af: Array = []
	_arm(a, af, cardi, skin, skin, cardi_d, true)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# libro abierto que muerde: tapas rojas, hojas, dientes y lengua
	var bk := Vector3(0, -0.52, 0.04)
	for s in [-1.0, 1.0]:
		ar.append(_box(bk + Vector3(s * 0.07, 0, 0), Vector3(0.13, 0.18, 0.02), Color("#A8202A"), Vector3(0, s * -25, 0), T_HARD))
		arf.append(_box(bk + Vector3(s * 0.065, 0, 0.015), Vector3(0.12, 0.165, 0.02), Color("#F4ECD2"), Vector3(0, s * -25, 0), T_HARD))
		for k in 4:
			arf.append(MeshKit.cone(bk + Vector3(s * (0.03 + k * 0.03), 0.075, 0.03 + k * 0.012), 0.01, 0.03, Color("#F8F4E8"), Vector3(180, 0, 0), T_HARD))
			arf.append(MeshKit.cone(bk + Vector3(s * (0.03 + k * 0.03), -0.075, 0.03 + k * 0.012), 0.01, 0.03, Color("#F8F4E8"), Vector3(0, 0, 0), T_HARD))
	arl.append(_ell(bk + Vector3(0, -0.02, 0.04), Vector3(0.03, 0.07, 0.015), Color("#D8506A"), Vector3(20, 0, 0), T_MATTE, 10))
	arf.append(_box(bk + Vector3(0.07, 0.05, -0.012), Vector3(0.06, 0.01, 0.004), Color("#FFC21A"), Vector3(0, -25, 0), T_HARD))
	arf.append(_ell(bk + Vector3(-0.04, 0.04, 0.035), Vector3(0.012, 0.012, 0.006), Color("#FF3030"), Vector3.ZERO, T_GLOW, 8))
	arf.append(_ell(bk + Vector3(0.04, 0.04, 0.035), Vector3(0.012, 0.012, 0.006), Color("#FF3030"), Vector3.ZERO, T_GLOW, 8))
	var l: Array = []; var lf: Array = []
	_leg(l, lf, Color("#8A7A6A"), Color("#3A2A2A"), 0.042)
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ cine: acomodador

## Acomodador de cine zombi: chaqueta roja con galones y botones dorados, pajarita, gorrito
## redondo con barboquejo, pantalón negro con franja, guantes blancos, una linterna encendida
## en la derecha y entradas rotas en el bolsillo.
static func _acomodador() -> Dictionary:
	var red := Color("#C8202E")
	var red_d := Color("#8A1420")
	var gold := Color("#F2C230")
	var black := Color("#1E1A22")
	var skin := Color("#B8C8A8")
	var white := Color("#F6F4EC")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	_body(t, red, black)
	t.append(_cyl(Vector3(0, 0.1, 0), 0.158, 0.12, red, Vector3.ZERO, -1, 22, 0.15))
	for k in 4:
		for s in [-1.0, 1.0]:
			tf.append(_ell(Vector3(s * 0.045, 0.36 - k * 0.075, 0.123 - k * 0.004), Vector3(0.014, 0.014, 0.008), gold, Vector3.ZERO, T_HARD, 8))
	for s in [-1.0, 1.0]:
		tf.append(_limb(Vector3(s * 0.045, 0.39, 0.12), Vector3(s * 0.045, 0.06, 0.15), 0.006, gold, T_HARD))
		tf.append(_ell(Vector3(s * 0.17, 0.43, 0.0), Vector3(0.07, 0.022, 0.06), gold, Vector3(0, 0, s * -15), T_HARD, 12))
	tf.append(_ell(Vector3(0, 0.46, 0), Vector3(0.12, 0.04, 0.1), white, Vector3.ZERO, -1, 14))
	for s in [-1.0, 1.0]:
		tf.append(_ell(Vector3(s * 0.04, 0.45, 0.1), Vector3(0.04, 0.025, 0.018), black, Vector3(0, 0, s * 15), T_HARD, 10))
	tf.append(_ell(Vector3(0, 0.45, 0.11), Vector3(0.014, 0.014, 0.012), black, Vector3.ZERO, T_HARD, 8))
	# entradas rotas en el bolsillo y una mancha de refresco
	tf.append(_box(Vector3(-0.08, 0.27, 0.115), Vector3(0.05, 0.08, 0.006), Color("#FFD86A"), Vector3(-10, 0, 14), T_HARD))
	tf.append(_box(Vector3(-0.06, 0.28, 0.118), Vector3(0.04, 0.07, 0.006), Color("#FF9AB8"), Vector3(-10, 0, -10), T_HARD))
	tl.append(_ell(Vector3(0.08, 0.15, 0.14), Vector3(0.035, 0.03, 0.008), Color("#3A1A10"), Vector3.ZERO, T_MATTE, 10))
	_splat_on(tl, Vector3(-0.05, 0.08, 0.15), 0.02, BLOOD, 6)
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.23, 0)
	var hr := Vector3(0.22, 0.23, 0.21)
	h.append(_ell(hc, hr, skin, Vector3.ZERO, T_HARD, 26))
	h.append(_ell(Vector3(0, 0.34, -0.06), Vector3(0.23, 0.16, 0.2), Color("#2A1E1A"), Vector3(-20, 0, 0), -1, 20))
	h.append(_cyl(Vector3(0.03, 0.48, 0.0), 0.12, 0.09, red, Vector3(0, 0, 10), T_HARD, 22))
	hf.append(_cyl(Vector3(0.03, 0.445, 0.0), 0.125, 0.02, gold, Vector3(0, 0, 10), T_HARD, 22))
	hf.append(_cyl(Vector3(0.04, 0.527, 0.0), 0.115, 0.012, gold, Vector3(0, 0, 10), T_HARD, 22))
	hf.append(_limb(Vector3(-0.2, 0.3, 0.02), Vector3(0.0, 0.02, 0.16), 0.006, black, T_HARD))
	# orejas y ojeras de no dormir
	for s in [-1.0, 1.0]:
		h.append(_ell(Vector3(s * 0.215, 0.22, 0.0), Vector3(0.03, 0.055, 0.04), skin, Vector3.ZERO, T_HARD, 10))
	_face(hl, hf, hc, hr, Color("#FFF06A"), 0, 0.12, 0.42)
	hl.append(_on(hc, hr, Vector3(-0.5, 0.5, 0.8), Vector3(0.04, 0.012, 0.006), INK2, T_MATTE, 0.006, 8))
	var a: Array = []; var af: Array = []
	_arm(a, af, red, white, white, gold, true)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# linterna: cuerpo negro, cabezal ancho y foco encendido con un haz corto
	ar.append(_cyl(Vector3(0, -0.5, 0.04), 0.03, 0.22, black, Vector3.ZERO, T_HARD, 14))
	ar.append(_cyl(Vector3(0, -0.64, 0.04), 0.05, 0.07, Color("#8A929C"), Vector3.ZERO, T_HARD, 16, 0.035))
	arf.append(_cyl(Vector3(0, -0.68, 0.04), 0.046, 0.006, Color("#FFF6C0"), Vector3.ZERO, T_GLOW, 16))
	arf.append(_cyl(Vector3(0, -0.78, 0.04), 0.09, 0.18, Color("#FFF2A0"), Vector3(180, 0, 0), T_GLOW, 16, 0.045))
	arf.append(_box(Vector3(0, -0.46, 0.075), Vector3(0.02, 0.03, 0.01), Color("#D8302A"), Vector3.ZERO, T_HARD))
	var l: Array = []; var lf: Array = []
	_leg(l, lf, black, black, 0.05)
	lf.append(_limb(Vector3(0.05, -0.02, 0.0), Vector3(0.05, -0.35, 0.0), 0.006, gold, T_HARD))
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ despacho: oficinista

## Oficinista zombi con un monitor viejo por cabeza (6 dic, Pablo no los reconocía desde la cámara
## de arriba): monitor de tubo beis con rejillas y un pósit encima, pantalla verde con una cara de
## terror (ojos enormes y boca gritando) y rayas de barrido, cables colgando; camisa azul claro
## con corbata roja ondeando, tirantes y tarjeta de empleado, pantalón gris, y una taza de café
## humeante en la derecha. Se le escapan folios.
static func _oficinista() -> Dictionary:
	var shirt := Color("#9CC8F0")
	var tie := Color("#E8202E")
	var gray := Color("#4A505E")
	var skin := Color("#C0C8B0")
	var beige := Color("#E4D8B8")
	var beige_d := Color("#B8AC8C")
	var screen := Color("#0E3A2A")
	var glow := Color("#7AFFB0")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	_body(t, shirt, gray)
	# corbata larga que ondea hacia delante (se ve desde arriba)
	tf.append(_ell(Vector3(0.0, 0.44, 0.11), Vector3(0.035, 0.03, 0.025), tie, Vector3.ZERO, T_HARD, 10))
	tf.append(_box(Vector3(0.0, 0.34, 0.15), Vector3(0.07, 0.2, 0.015), tie, Vector3(-25, 0, 6), -1))
	tf.append(_box(Vector3(0.02, 0.2, 0.22), Vector3(0.075, 0.14, 0.015), tie, Vector3(-50, 0, 12), -1))
	tf.append(MeshKit.cone(Vector3(0.035, 0.12, 0.28), 0.045, 0.06, tie, Vector3(-140, 0, 12), -1))
	for k in 3:
		tl.append(_box(Vector3(0.0, 0.38 - k * 0.07, 0.16 + k * 0.03), Vector3(0.07, 0.012, 0.004), Color("#FFD23F"), Vector3(-25 - k * 12, 0, 6), T_MATTE))
	# cuello de camisa, tirantes y tarjeta de empleado
	for s in [-1.0, 1.0]:
		tf.append(_limb(Vector3(s * 0.08, 0.44, 0.06), Vector3(s * 0.09, 0.1, 0.12), 0.013, Color("#2E3A6A"), -1, Vector3(1, 1, 0.5)))
		tf.append(_ell(Vector3(s * 0.05, 0.45, 0.09), Vector3(0.05, 0.022, 0.03), Color("#F4F4F8"), Vector3(0, 0, s * 25), -1, 10))
	tf.append(_box(Vector3(-0.1, 0.24, 0.12), Vector3(0.07, 0.09, 0.006), Color("#FFFFFF"), Vector3(-10, 0, 0), T_HARD))
	tl.append(_box(Vector3(-0.1, 0.25, 0.125), Vector3(0.035, 0.035, 0.003), Color("#3A7AD8"), Vector3(-10, 0, 0), T_MATTE))
	tf.append(_limb(Vector3(-0.08, 0.45, 0.07), Vector3(-0.1, 0.29, 0.12), 0.004, Color("#3A7AD8"), T_HARD))
	# folios pegados y manchas de café
	tf.append(_box(Vector3(0.13, 0.05, 0.1), Vector3(0.09, 0.12, 0.004), Color("#FFFFFF"), Vector3(-5, 25, -18), T_HARD))
	for k in 4:
		tl.append(_box(Vector3(0.13, 0.08 - k * 0.022, 0.104), Vector3(0.06, 0.004, 0.002), Color("#8A929C"), Vector3(-5, 25, -18), T_MATTE))
	_splat_on(tl, Vector3(-0.05, 0.12, 0.125), 0.03, Color("#5A3A22"), 2)
	# cabeza: monitor de tubo beis, grande, con la pantalla hacia delante
	var h: Array = []; var hf: Array = []; var hl: Array = []
	h.append(_cyl(Vector3(0, 0.02, 0), 0.06, 0.06, beige_d, Vector3.ZERO, T_HARD, 12))
	h.append(_box(Vector3(0, 0.08, -0.02), Vector3(0.22, 0.03, 0.2), beige_d, Vector3.ZERO, T_HARD))
	h.append(_box(Vector3(0, 0.27, 0.03), Vector3(0.46, 0.38, 0.3), beige, Vector3.ZERO, T_HARD))
	h.append(_box(Vector3(0, 0.26, -0.18), Vector3(0.34, 0.28, 0.16), beige, Vector3.ZERO, T_HARD))
	# rejillas encima y detrás, pósit amarillo y una grieta
	for k in 5:
		hl.append(_box(Vector3(-0.12 + k * 0.06, 0.461, -0.04), Vector3(0.035, 0.004, 0.16), beige_d.darkened(0.35), Vector3.ZERO, T_MATTE))
	hf.append(_box(Vector3(0.12, 0.463, 0.1), Vector3(0.09, 0.006, 0.09), Color("#FFE84A"), Vector3(0, 18, 0), T_HARD))
	hl.append(_box(Vector3(0.12, 0.467, 0.1), Vector3(0.05, 0.002, 0.006), Color("#D8302A"), Vector3(0, 18, 0), T_MATTE))
	hl.append(_limb(Vector3(-0.18, 0.462, 0.14), Vector3(-0.08, 0.462, 0.05), 0.005, INK2, T_MATTE))
	hl.append(_limb(Vector3(-0.08, 0.462, 0.05), Vector3(-0.1, 0.462, -0.05), 0.005, INK2, T_MATTE))
	# marco de la pantalla, cristal verde oscuro y la cara de terror que brilla
	hf.append(_box(Vector3(0, 0.28, 0.182), Vector3(0.38, 0.3, 0.012), beige_d, Vector3.ZERO, T_HARD))
	hf.append(_box(Vector3(0, 0.28, 0.19), Vector3(0.34, 0.26, 0.012), screen, Vector3.ZERO, T_HARD))
	for s in [-1.0, 1.0]:
		var e := Vector3(s * 0.07, 0.31, 0.2)
		hf.append(_ell(e, Vector3(0.05, 0.06, 0.006), glow, Vector3.ZERO, T_GLOW, 16))
		hl.append(_ell(e + Vector3(s * -0.01, -0.01, 0.004), Vector3(0.012, 0.014, 0.003), screen, Vector3.ZERO, T_MATTE, 8))
		hf.append(_box(e + Vector3(0, 0.085, 0.002), Vector3(0.07, 0.014, 0.004), glow, Vector3(0, 0, s * 22), T_GLOW))
	hf.append(_ell(Vector3(0, 0.2, 0.2), Vector3(0.06, 0.05, 0.006), glow, Vector3.ZERO, T_GLOW, 16))
	hl.append(_ell(Vector3(0, 0.197, 0.204), Vector3(0.045, 0.036, 0.004), screen, Vector3.ZERO, T_MATTE, 14))
	for k in 6:
		hl.append(_box(Vector3(0, 0.17 + k * 0.045, 0.2065), Vector3(0.33, 0.004, 0.002), Color("#0A2418"), Vector3.ZERO, T_MATTE))
	# botones, piloto rojo y marca bajo la pantalla
	for k in 3:
		hf.append(_cyl(Vector3(0.1 + k * 0.035, 0.11, 0.19), 0.01, 0.012, beige_d.darkened(0.2), Vector3(90, 0, 0), T_HARD, 10))
	hf.append(_ell(Vector3(-0.14, 0.11, 0.19), Vector3(0.01, 0.01, 0.006), Color("#FF3030"), Vector3.ZERO, T_GLOW, 8))
	# cables arrancados colgando por detrás
	hf.append(_limb(Vector3(-0.08, 0.2, -0.26), Vector3(-0.12, 0.0, -0.3), 0.012, Color("#2A2E36"), T_HARD))
	hf.append(_limb(Vector3(-0.12, 0.0, -0.3), Vector3(-0.08, -0.12, -0.26), 0.012, Color("#2A2E36"), T_HARD))
	hf.append(_limb(Vector3(0.06, 0.2, -0.26), Vector3(0.1, 0.05, -0.32), 0.01, Color("#2A2E36"), T_HARD))
	hf.append(_box(Vector3(0.1, 0.03, -0.33), Vector3(0.03, 0.04, 0.02), Color("#8A929C"), Vector3.ZERO, T_HARD))
	var a: Array = []; var af: Array = []
	_arm(a, af, shirt, skin, skin, Color("#F4F4F8"))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# taza de café grande con vapor verde
	var cup := Vector3(0, -0.5, 0.05)
	ar.append(_cyl(cup, 0.075, 0.15, Color("#F4F4F8"), Vector3.ZERO, T_HARD, 18, 0.08))
	arf.append(_cyl(cup + Vector3(0, 0.07, 0), 0.07, 0.012, Color("#3A2010"), Vector3.ZERO, T_HARD, 16))
	arf.append(_limb(cup + Vector3(0.075, 0.035, 0), cup + Vector3(0.11, -0.04, 0), 0.014, Color("#F4F4F8"), T_HARD))
	arl.append(_on(cup, Vector3(0.078, 0.075, 0.078), Vector3(0, 0, 1), Vector3(0.03, 0.03, 0.004), Color("#D8302A"), T_MATTE, 0.004, 8))
	for k in 3:
		arf.append(_ell(cup + Vector3(-0.02 + k * 0.02, 0.12 + k * 0.06, 0.0), Vector3(0.03, 0.035, 0.03) * (1.0 - k * 0.2), Color("#9AF06A"), Vector3.ZERO, T_GLOW, 10))
	var l: Array = []; var lf: Array = []
	_leg(l, lf, gray, Color("#1E1A22"), 0.05)
	return _pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ poses

## Andar de juguete zombi: pasitos con contoneo, el brazo izquierdo por delante para agarrar y el
## objeto en alto en la derecha; cada uno con su toque (los patines se deslizan, la oveja bota,
## el astronauta flota a cámara lenta)
static func pose(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	Locales._base(rig_d, HIP)
	var hip: Node3D = rig_d["hip"]
	var legs: Array = rig_d["legs"]
	var arms: Array = rig_d["arms"]
	var neck: Node3D = rig_d["neck"]
	var w: float = TAU * u
	if anim != "walk":
		ToonPoses._collapse(rig_d, u, HIP)
		return
	var step: float = 0.42
	var bob: float = 0.03
	var lean: float = 0.1
	var raise: float = -2.0
	match kind:
		"camarera":
			# se desliza: patinazo largo a cada lado, el cuerpo se balancea
			(legs[0] as Node3D).rotation = Vector3(sin(w) * 0.2, 0.0, -0.1 - maxf(sin(w), 0.0) * 0.25)
			(legs[1] as Node3D).rotation = Vector3(-sin(w) * 0.2, 0.0, 0.1 + maxf(-sin(w), 0.0) * 0.25)
			hip.position.y = HIP - 0.01
			hip.rotation = Vector3(0.18, sin(w) * 0.2, sin(w) * 0.16)
			(arms[0] as Node3D).rotation = Vector3(-1.4 + sin(w) * 0.2, 0.0, -0.4)
			(arms[1] as Node3D).rotation = Vector3(-PI + 0.15 + sin(w * 2.0) * 0.05, 0.0, 0.1)
			neck.rotation = Vector3(0.0, -sin(w) * 0.15, 0.25 + sin(w) * 0.1)
			return
		"oveja":
			step = 0.6
			bob = 0.08
		"astronauta":
			step = 0.3
			bob = 0.06
			lean = 0.04
		"gnomo":
			step = 0.55
			bob = 0.04
			raise = -2.4
		"obrero":
			raise = -1.6
		"acomodador":
			raise = -1.65
		"oficinista":
			raise = -1.5
			lean = 0.2
		"bibliotecaria":
			raise = -1.7
		"banista":
			lean = 0.15
	(legs[0] as Node3D).rotation.x = sin(w) * step
	(legs[1] as Node3D).rotation.x = -sin(w) * step
	hip.position.y = HIP + absf(sin(w)) * bob
	hip.rotation = Vector3(lean, sin(w) * 0.1, sin(w) * 0.12)
	(arms[0] as Node3D).rotation = Vector3(-1.45 + sin(w * 2.0 + 0.5) * 0.12, 0.0, -0.15)
	var k: float = fmod(u * 2.0, 1.0)
	var hit: float = sin(k * PI) if kind != "obrero" else absf(sin(w * 6.0)) * 0.3
	(arms[1] as Node3D).rotation = Vector3(raise + hit * 0.35, 0.0, 0.22)
	if kind == "bibliotecaria":
		# el dedo en la boca: el brazo izquierdo sube a la cara a ratos
		var shh: float = smoothstep(0.3, 0.45, u) * (1.0 - smoothstep(0.75, 0.9, u))
		(arms[0] as Node3D).rotation = (arms[0] as Node3D).rotation.lerp(Vector3(-2.5, 0.0, 0.55), shh)
	var snap: float = 1.0 if fmod(u * 2.0, 1.0) > 0.5 else -1.0
	neck.rotation = Vector3(0.06, snap * 0.08, 0.2 + snap * 0.06 - sin(w) * 0.1)
