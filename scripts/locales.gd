class_name Locales
extends RefCounted
## Enemigos pequeños propios de cada rincón (6 dic, Pablo: «hacen falta más personajes pequeños
## acordes al paisaje: por ejemplo, enfermeras y doctores locos en el hospital»). Son juguetes
## zombis de dibujos animados en 3D, como la muñeca y el cascanueces: piezas con contorno de tinta
## (MeshKit) que se hornean en hojas de sprites (tools/toon/bake3d.gd) para las hordas.
## Mismo esqueleto que los demás (cadera, cuello, mandíbula, hombros y caderas).

## Enemigos propios de cada rincón. Formato común para todos los hilos: cada módulo (este archivo
## u otro, p. ej. scripts/enemigos_tanda6.gd) tiene
##   const KINDS := {tipo: {...}}             (campos abajo)
##   static func rig(tipo) -> Dictionary      (como MeshKit._rig_from: root, hip, neck, jaw, arms, legs, meshes, toon)
##   static func pose(rig, tipo, anim, u)     (anim "walk" o "die"; u de 0 a 1)
## y se apunta en MODULES. Campos de cada tipo:
##   theme   rincón de Scenery.THEMES donde sale (sus tandas de muñecas y cascanueces pasan a ser de los
##           de ese rincón; si hay varios tipos en un rincón, se turnan)
##   name    nombre del bruto gigante de su tanda; shout: aviso la primera vez en la misión
##   frame   hornear: [ancho, alto, borde de abajo, borde de arriba] del fotograma en unidades del modelo
##   height  altura del sprite en el juego (como SPRITE_SETS: la muñeca 1.6, el cascanueces 1.75)
##   sound   sonido al llegar la tanda (clave de Sfx; vacío = gemido de la horda)
##   speed   multiplicador de velocidad (1 = la de un oso); brute: escala del bruto (la muñeca, 5.2)
const KINDS := {
	"muneco_nieve": {"theme": "polo", "name": "MUÑECO DE NIEVE", "shout": "¡MUÑECOS DE NIEVE!",
		"frame": [384, 480, -0.16, 1.94], "height": 1.76, "sound": "", "speed": 0.89, "brute": 4.8},
	"enfermera": {"theme": "hospital", "name": "ENFERMERA GIGANTE", "shout": "¡ENFERMERAS ZOMBIS!",
		"frame": [272, 384, -0.16, 1.9], "height": 1.6, "sound": "enfermeras", "speed": 1.1, "brute": 5.2},
	"doctor": {"theme": "hospital", "name": "DOCTOR LOCO GIGANTE", "shout": "¡DOCTORES LOCOS!",
		"frame": [304, 384, -0.16, 2.0], "height": 1.7, "sound": "doctores", "speed": 0.95, "brute": 5.0},
}
## Módulos de otros hilos (preload del script); se añaden aquí debajo
const MODULES: Array = [
	preload("res://scripts/locales_casa.gd"),
	preload("res://scripts/enemigos_tanda7.gd"),
	preload("res://scripts/locales_extremos.gd"),
	preload("res://scripts/enemigos_tanda6.gd"),
	preload("res://scripts/enemigos_bano.gd"),
]

static var _catalog: Dictionary = {}
static var _cache: Dictionary = {}


## Todos los tipos: {tipo: [módulo o null si es de este archivo, definición]}
static func all() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	var out: Dictionary = {}
	for k in KINDS:
		out[k] = [null, KINDS[k]]
	for m in MODULES:
		var kinds: Dictionary = m.KINDS
		for k in kinds:
			out[k] = [m, kinds[k]]
	out.make_read_only()
	_catalog = out
	return _catalog


static func has(kind: String) -> bool:
	return all().has(kind)


static func def(kind: String) -> Dictionary:
	var a: Dictionary = all()
	return a[kind][1] if a.has(kind) else {}


## Tipos propios de un rincón, en orden
static func for_theme(theme: String) -> Array:
	var out: Array = []
	var a: Dictionary = all()
	for k in a:
		if String(a[k][1].get("theme", "")) == theme:
			out.append(k)
	return out


static func rig(kind: String) -> Dictionary:
	var a: Dictionary = all()
	if not a.has(kind):
		return {}
	if a[kind][0] != null:
		return a[kind][0].rig(kind)
	match kind:
		"muneco_nieve":
			return GigantesTanda7.muneco_nieve_rig()
		"enfermera":
			return nurse_rig()
		"doctor":
			return doctor_rig()
	return {}


static func pose(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	var a: Dictionary = all()
	if a.has(kind) and a[kind][0] != null:
		a[kind][0].pose(rig_d, kind, anim, u)
		return
	match kind:
		"muneco_nieve":
			var phase := u * TAU
			# Cada pose parte del reposo: el zarpazo y el lanzamiento añaden inclinación.
			(rig_d["hip"] as Node3D).rotation = Vector3(0, 0, 0.09 * sin(phase))
			(rig_d["neck"] as Node3D).rotation = Vector3(0, 0.18 * cos(phase), 0)
			(rig_d["jaw"] as Node3D).rotation = Vector3.ZERO
			for i in 2:
				var stride := sin(phase + PI * i)
				(rig_d["arms"][i] as Node3D).rotation = Vector3(0.46 * stride, 0, 0)
				(rig_d["legs"][i] as Node3D).rotation = Vector3(-0.38 * stride, 0, 0)
		"enfermera":
			_nurse(rig_d, anim, u)
		"doctor":
			_doctor(rig_d, anim, u)


static func _ell(p: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, k: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(p, r, c, rot, k, segs)


## Cruz roja de juguete (dos placas) en el plano que mira a n
static func _cross(out: Array, p: Vector3, sz: float, c: Color, rot: Vector3 = Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot * PI / 180.0)
	out.append({"mesh": MeshKit.box(Vector3(sz, sz * 0.32, 0.012)), "xf": Transform3D(b, p), "color": c, "kind": MeshKit.T_HARD})
	out.append({"mesh": MeshKit.box(Vector3(sz * 0.32, sz, 0.012)), "xf": Transform3D(b, p), "color": c, "kind": MeshKit.T_HARD})


## Salpicadura de sangre: mancha grande y gotitas alrededor, pegadas a la superficie
static func _splat(out: Array, p: Vector3, rad: float, c: Color, seed_k: int, rot: Vector3 = Vector3.ZERO) -> void:
	out.append(_ell(p, Vector3(rad, rad * 0.8, 0.012), c, rot, MeshKit.T_MATTE, 12))
	var b := Basis.from_euler(rot * PI / 180.0)
	for k in 5:
		var a: float = float(k + seed_k) * 2.39996
		var d: float = rad * (1.25 + 0.5 * MeshKit.rng_f(k * 5 + seed_k))
		var q: Vector3 = p + b * Vector3(cos(a) * d, sin(a) * d * 0.8, 0.002)
		var s: float = rad * (0.16 + 0.16 * MeshKit.rng_f(k * 3 + seed_k))
		out.append(_ell(q, Vector3(s, s, 0.01), c, rot, MeshKit.T_MATTE, 8))
	# chorreón hacia abajo
	out.append(MeshKit.limb(p + b * Vector3(rad * 0.3, -rad * 0.5, 0.0), p + b * Vector3(rad * 0.38, -rad * 1.7, 0.0), rad * 0.13, c, MeshKit.T_MATTE, Vector3(1, 1, 0.35)))


# ------------------------------------------------------------ enfermera zombi

## Muñeca enfermera zombi: porcelana gris verdosa, ojos hundidos con pupilas rojas que brillan,
## sonrisa cosida de oreja a oreja, cofia con la cruz roja, moño deshecho, mascarilla colgando de
## una oreja, delantal manchado de sangre, medias rotas, una pierna vendada y una jeringuilla
## gigante con líquido verde en la mano derecha.
static func nurse_rig() -> Dictionary:
	var key: String = "enfermera"
	if not _cache.has(key):
		var dress := Color("#CFE6DE")      # uniforme verde de hospital, muy claro
		var dress_d := Color("#9CC2B6")
		var white := Color("#F6F4EC")
		var red := Color("#D8243A")
		var skin := Color("#D9DFC8")       # porcelana gris verdosa
		var hair := Color("#2A1E24")
		var ink2 := Color("#22141E")
		var blood := Color("#8E0E22")
		var blood_d := Color("#5A0818")
		var mask := Color("#8CC8E8")
		var glove := Color("#9FD3F0")
		var line := MeshKit.toon_mat(0.022)
		var fine := MeshKit.toon_mat(0.012)
		var flat := MeshKit.toon_mat(0.0)
		var T_HARD: int = MeshKit.T_HARD
		var T_MATTE: int = MeshKit.T_MATTE
		var T_GLOW: int = MeshKit.T_GLOW
		# --- tronco: corpiño, falda recta hasta la rodilla, delantal con bolsillo, cinturón rojo,
		# cuello blanco y manchas
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ell(Vector3(0, 0.27, 0), Vector3(0.15, 0.2, 0.115), dress, Vector3.ZERO, -1, 20))
		t.append(MeshKit.part(MeshKit.cylinder(0.215, 0.38, 24, 0.15), Vector3(0, -0.03, 0), dress))
		t.append(MeshKit.part(MeshKit.cylinder(0.22, 0.035, 24), Vector3(0, -0.215, 0), dress_d))
		t.append(MeshKit.part(MeshKit.cylinder(0.152, 0.05, 22), Vector3(0, 0.14, 0), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		t.append(_ell(Vector3(0, 0.46, 0), Vector3(0.14, 0.04, 0.11), white, Vector3.ZERO, -1, 16))
		for s in [-1.0, 1.0]:
			tf.append(_ell(Vector3(s * 0.06, 0.45, 0.085), Vector3(0.06, 0.03, 0.02), white, Vector3(0, s * 20, s * -25), -1, 12))
			tf.append(_ell(Vector3(s * 0.095, 0.43, 0.075), Vector3(0.012, 0.012, 0.008), red, Vector3.ZERO, T_HARD, 8))
		# delantal: peto y falda blancos por delante, tirantes
		t.append(_ell(Vector3(0, 0.27, 0.07), Vector3(0.11, 0.14, 0.06), white, Vector3(-6, 0, 0), -1, 16))
		t.append(_ell(Vector3(0, -0.04, 0.12), Vector3(0.16, 0.19, 0.08), white, Vector3(-10, 0, 0), -1, 18))
		for s in [-1.0, 1.0]:
			tf.append(MeshKit.limb(Vector3(s * 0.09, 0.4, 0.07), Vector3(s * 0.1, 0.16, 0.11), 0.017, white, -1, Vector3(1, 1, 0.5)))
		# bolsillo con un termómetro y unas tijeras asomando
		tf.append(MeshKit.part(MeshKit.box(Vector3(0.1, 0.07, 0.02)), Vector3(0.06, 0.02, 0.2), white, Vector3.ONE, Vector3(-12, 0, 0)))
		_cross(tf, Vector3(0.06, 0.02, 0.212), 0.045, red, Vector3(-12, 0, 0))
		tf.append(MeshKit.limb(Vector3(0.035, 0.05, 0.2), Vector3(0.03, 0.12, 0.185), 0.008, Color("#E8F4FF"), T_HARD))
		tf.append(_ell(Vector3(0.03, 0.125, 0.185), Vector3(0.012, 0.014, 0.012), red, Vector3.ZERO, T_HARD, 8))
		tf.append(MeshKit.limb(Vector3(0.08, 0.05, 0.2), Vector3(0.09, 0.1, 0.19), 0.007, Color("#B8BEC8"), T_HARD))
		tf.append(_ell(Vector3(0.095, 0.11, 0.188), Vector3(0.016, 0.016, 0.006), Color("#FF5A7A"), Vector3.ZERO, T_HARD, 8))
		# sangre: salpicaduras en el delantal y en el peto, y la falda sucia
		_splat(tl, Vector3(-0.07, -0.08, 0.193), 0.045, blood, 1, Vector3(-10, -15, 0))
		_splat(tl, Vector3(0.05, 0.31, 0.128), 0.03, blood, 7, Vector3(-6, 10, 0))
		_splat(tl, Vector3(0.1, -0.15, 0.17), 0.025, blood_d, 13, Vector3(-10, 30, 0))
		tl.append(_ell(Vector3(-0.16, -0.12, 0.12), Vector3(0.05, 0.04, 0.015), Color("#6A7A62"), Vector3(0, -50, 0), T_MATTE, 10))
		# remiendo cosido en la falda por detrás
		MeshKit._seam(tl, Vector3(0, -0.03, 0), Vector3(0.19, 0.2, 0.19), Vector3(0.6, 0.3, -1.0), Vector3(0.7, -0.6, -1.0), 4, ink2, 0.045, true, true)
		# --- cabeza de porcelana
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ell(Vector3(0, 0.25, 0), Vector3(0.24, 0.26, 0.23), skin, Vector3.ZERO, T_HARD, 28))
		# pelo negro con raya, moño deshecho y mechones sueltos
		h.append(_ell(Vector3(0, 0.33, -0.05), Vector3(0.255, 0.215, 0.24), hair, Vector3(-18, 0, 0), -1, 24))
		h.append(_ell(Vector3(0.03, 0.34, -0.24), Vector3(0.12, 0.11, 0.1), hair, Vector3(10, 20, 0), -1, 16))
		for k in 5:
			var a: float = float(k) * 1.3
			var o := Vector3(0.03 + cos(a) * 0.08, 0.36 + sin(a) * 0.06, -0.3)
			h.append(MeshKit.limb(o, o + Vector3(cos(a) * 0.09, sin(a) * 0.07 - 0.04, -0.03), 0.016, hair))
		for s in [-1.0, 1.0]:
			h.append(MeshKit.limb(Vector3(s * 0.2, 0.32, 0.06), Vector3(s * 0.245, 0.05, 0.1), 0.026, hair))
			h.append(MeshKit.limb(Vector3(s * 0.23, 0.1, 0.0), Vector3(s * 0.25, -0.08, -0.04), 0.022, hair))
		h.append(MeshKit.limb(Vector3(-0.05, 0.47, 0.13), Vector3(-0.13, 0.33, 0.21), 0.02, hair))
		h.append(MeshKit.limb(Vector3(-0.13, 0.33, 0.21), Vector3(-0.1, 0.22, 0.24), 0.016, hair))
		# cofia blanca doblada, ladeada, con la cruz roja
		hf.append(MeshKit.part(MeshKit.box(Vector3(0.27, 0.11, 0.06)), Vector3(0.02, 0.5, 0.07), white, Vector3.ONE, Vector3(-28, 0, 8), T_HARD))
		hf.append(MeshKit.part(MeshKit.box(Vector3(0.29, 0.03, 0.08)), Vector3(0.02, 0.455, 0.09), white, Vector3.ONE, Vector3(-28, 0, 8), T_HARD))
		_cross(hf, Vector3(0.02, 0.51, 0.103), 0.06, red, Vector3(-28, 0, 8))
		# cuencas hundidas con ojeras moradas y pupilas rojas que brillan (la derecha más grande)
		for s in [-1.0, 1.0]:
			var big: float = 1.15 if s > 0 else 0.95
			hl.append(_ell(Vector3(s * 0.095, 0.27, 0.19), Vector3(0.085, 0.07, 0.03) * big, Color("#5E3A5E"), Vector3(0, s * 22, s * 8), T_MATTE, 14))
			hl.append(_ell(Vector3(s * 0.095, 0.275, 0.2), Vector3(0.065, 0.058, 0.03) * big, ink2, Vector3(0, s * 22, 0), T_MATTE, 14))
			hf.append(_ell(Vector3(s * 0.093, 0.272, 0.226), Vector3(0.02, 0.024, 0.01) * big, Color("#FF3030"), Vector3(0, s * 22, 0), T_GLOW, 10))
			hf.append(_ell(Vector3(s * 0.088, 0.282, 0.232), Vector3(0.007, 0.008, 0.004), Color("#FFE0E0"), Vector3.ZERO, T_GLOW, 6))
			# cejas de enfado
			hl.append(MeshKit.part(MeshKit.capsule(0.013, 0.1), Vector3(s * 0.09, 0.36, 0.2), ink2, Vector3.ONE, Vector3(-12, s * 20, s * -70), T_MATTE))
		# nariz pequeña y mejillas con un rubor enfermizo
		hf.append(_ell(Vector3(0, 0.2, 0.232), Vector3(0.022, 0.03, 0.02), skin.darkened(0.08), Vector3.ZERO, T_HARD, 10))
		# sonrisa cosida de oreja a oreja: boca negra larga, dientes y puntadas en X por encima
		var mouth := [Vector3(-0.17, 0.17, 0.155), Vector3(-0.08, 0.125, 0.212), Vector3(0.0, 0.115, 0.226), Vector3(0.08, 0.125, 0.212), Vector3(0.17, 0.17, 0.155)]
		for k in mouth.size() - 1:
			hl.append(MeshKit.limb(mouth[k], mouth[k + 1], 0.017, Color("#2A0610"), T_MATTE, Vector3(1, 1, 0.5)))
			var mid: Vector3 = (mouth[k] + mouth[k + 1]) * 0.5
			var nn: Vector3 = Vector3(mid.x * 0.8, 0.0, 0.23).normalized()
			MeshKit._stitch(hl, mid + nn * 0.01, nn, (mouth[k + 1] - mouth[k]).normalized(), 0.06, Color("#3A2A2A"), true)
		for k in 6:
			var ux: float = -0.075 + k * 0.03
			hf.append(MeshKit.cone(Vector3(ux, 0.128 + absf(ux) * 0.1, 0.222 - absf(ux) * 0.12), 0.009, 0.026, Color("#F2ECD2"), Vector3(180, 0, 0), T_HARD))
		# grietas en la porcelana y un trozo saltado en la frente
		var crack := [Vector3(0.1, 0.47, 0.15), Vector3(0.13, 0.4, 0.18), Vector3(0.11, 0.35, 0.2), Vector3(0.15, 0.3, 0.19)]
		for k in crack.size() - 1:
			hl.append(MeshKit.limb(crack[k], crack[k + 1], 0.007, ink2, T_MATTE))
		var crack2 := [Vector3(-0.2, 0.2, 0.13), Vector3(-0.16, 0.13, 0.16), Vector3(-0.18, 0.07, 0.15)]
		for k in crack2.size() - 1:
			hl.append(MeshKit.limb(crack2[k], crack2[k + 1], 0.006, ink2, T_MATTE))
		hl.append(_ell(Vector3(-0.08, 0.42, 0.17), Vector3(0.04, 0.025, 0.02), Color("#3A3036"), Vector3(-30, -20, 0), T_MATTE, 10))
		# mascarilla azul colgando de la oreja izquierda, con su goma
		hf.append(MeshKit.part(MeshKit.box(Vector3(0.12, 0.08, 0.015)), Vector3(-0.2, 0.02, 0.13), mask, Vector3.ONE, Vector3(10, -50, 25)))
		for k in 3:
			hl.append(MeshKit.limb(Vector3(-0.17 - k * 0.006, 0.045 - k * 0.022, 0.175), Vector3(-0.245 - k * 0.006, 0.02 - k * 0.022, 0.09), 0.003, mask.darkened(0.3), T_MATTE))
		hl.append(MeshKit.limb(Vector3(-0.23, 0.22, 0.02), Vector3(-0.24, 0.055, 0.1), 0.006, Color("#E8F0F4"), T_MATTE))
		# --- brazo izquierdo (y base del derecho): manguita blanca, porcelana y guante azul de goma
		var a: Array = []
		var af: Array = []
		a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.072, 0.07, 0.068), white, Vector3.ZERO, -1, 14))
		af.append(MeshKit.part(MeshKit.cylinder(0.06, 0.018, 14), Vector3(0, -0.075, 0), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		a.append(MeshKit.limb(Vector3(0, -0.08, 0), Vector3(0, -0.24, 0.0), 0.036, skin, T_HARD))
		a.append(MeshKit.limb(Vector3(0, -0.24, 0), Vector3(0, -0.33, 0.01), 0.041, glove, T_HARD))
		a.append(_ell(Vector3(0, -0.37, 0.015), Vector3(0.046, 0.052, 0.032), glove, Vector3.ZERO, T_HARD, 12))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.025 + k * 0.025, -0.4, 0.02), Vector3(-0.03 + k * 0.03, -0.46, 0.04), 0.011, glove, T_HARD))
		var ar: Array = a.duplicate()
		var arf: Array = af.duplicate()
		var arl: Array = []
		# jeringuilla gigante en la mano derecha (la aguja sigue al brazo: al alzarlo, apunta)
		var gl := Color("#EAF6FF")
		ar.append(MeshKit.part(MeshKit.cylinder(0.048, 0.27, 18), Vector3(0, -0.52, 0.03), gl, Vector3.ONE, Vector3.ZERO, T_HARD))
		arf.append(MeshKit.part(MeshKit.cylinder(0.04, 0.2, 16), Vector3(0, -0.55, 0.03), Color("#7CFF4A"), Vector3.ONE, Vector3.ZERO, T_GLOW))
		arf.append(MeshKit.part(MeshKit.cylinder(0.05, 0.03, 18), Vector3(0, -0.43, 0.03), Color("#C8D0DA"), Vector3.ONE, Vector3.ZERO, T_HARD))
		arf.append(MeshKit.part(MeshKit.box(Vector3(0.16, 0.02, 0.05)), Vector3(0, -0.395, 0.03), Color("#C8D0DA"), Vector3.ONE, Vector3.ZERO, T_HARD))
		arf.append(MeshKit.part(MeshKit.cylinder(0.014, 0.2, 8), Vector3(0, -0.3, 0.03), Color("#C8D0DA"), Vector3.ONE, Vector3.ZERO, T_HARD))
		arf.append(MeshKit.part(MeshKit.cylinder(0.04, 0.02, 14), Vector3(0, -0.2, 0.03), red, Vector3.ONE, Vector3.ZERO, T_HARD))
		arf.append(MeshKit.part(MeshKit.cylinder(0.022, 0.04, 12, 0.012), Vector3(0, -0.675, 0.03), Color("#C8D0DA"), Vector3.ONE, Vector3(180, 0, 0), T_HARD))
		arf.append(MeshKit.part(MeshKit.cylinder(0.005, 0.2, 6, 0.002), Vector3(0, -0.79, 0.03), Color("#E8ECF2"), Vector3.ONE, Vector3(180, 0, 0), T_HARD))
		for k in 5:
			arl.append(MeshKit.part(MeshKit.box(Vector3(0.012, 0.004, 0.006)), Vector3(0.03, -0.45 - k * 0.04, 0.072), Color("#40506A"), Vector3.ONE, Vector3.ZERO, T_MATTE))
		arl.append(_ell(Vector3(0, -0.905, 0.03), Vector3(0.012, 0.016, 0.012), Color("#7CFF4A"), Vector3.ZERO, T_GLOW, 8))
		# --- pierna: media blanca con carreras, zapato blanco de enfermera; la derecha vendada
		var l: Array = []
		var lf: Array = []
		var ll: Array = []
		l.append(MeshKit.limb(Vector3(0, 0.0, 0), Vector3(0, -0.36, 0), 0.044, Color("#EEEAE0")))
		l.append(_ell(Vector3(0, -0.395, 0.035), Vector3(0.056, 0.042, 0.088), white, Vector3.ZERO, T_HARD, 14))
		lf.append(_ell(Vector3(0, -0.43, 0.03), Vector3(0.058, 0.014, 0.09), Color("#C8C4BA"), Vector3.ZERO, T_HARD, 14))
		ll.append(_ell(Vector3(0.02, -0.18, 0.043), Vector3(0.016, 0.04, 0.006), Color("#B8A8A0"), Vector3(0, 30, 0), T_MATTE, 8))
		ll.append(MeshKit.limb(Vector3(0.025, -0.13, 0.04), Vector3(0.03, -0.25, 0.036), 0.004, Color("#9A8A84"), T_MATTE))
		var lr: Array = l.duplicate()
		var lrf: Array = lf.duplicate()
		var lrl: Array = []
		for k in 5:
			var yy: float = -0.12 - k * 0.045
			lrf.append(MeshKit.part(MeshKit.cylinder(0.05, 0.034, 14), Vector3(0, yy, 0), Color("#F2EEDC"), Vector3.ONE, Vector3(0, 0, 9 if k % 2 == 0 else -9)))
		lrf.append(MeshKit.limb(Vector3(0.04, -0.14, 0.03), Vector3(0.07, -0.27, 0.05), 0.012, Color("#F2EEDC"), -1, Vector3(1, 1, 0.4)))
		lrl.append(_ell(Vector3(0.0, -0.2, 0.05), Vector3(0.022, 0.018, 0.006), blood, Vector3.ZERO, T_MATTE, 8))
		_cache[key] = {
			"torso": MeshKit.merge([[t, MeshKit.T_CLOTH, line], [tf, MeshKit.T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": MeshKit.merge([[h, T_HARD, line], [hf, T_HARD, fine], [hl, T_MATTE, flat]]),
			"arm": MeshKit.merge([[a, MeshKit.T_CLOTH, line], [af, MeshKit.T_CLOTH, fine]]),
			"arm_r": MeshKit.merge([[ar, MeshKit.T_CLOTH, line], [arf, T_HARD, fine], [arl, T_MATTE, flat]]),
			"leg": MeshKit.merge([[l, MeshKit.T_CLOTH, line], [lf, T_HARD, fine], [ll, T_MATTE, flat]]),
			"leg_r": MeshKit.merge([[lr, MeshKit.T_CLOTH, line], [lrf, MeshKit.T_CLOTH, fine], [lrl, T_MATTE, flat]]),
		}
	return MeshKit._rig_from(_cache[key], 0.43, 0.5, Vector3(0.165, 0.38, 0.0), 0.08)


# ------------------------------------------------------------ doctor loco

## Doctor loco de juguete: calvo con dos matas de pelo blanco de punta, espejo de otorrino en la
## frente, gafas redondas de culo de vaso con los ojos enormes y desiguales, cejas disparadas,
## sonrisa de oreja a oreja con la mascarilla bajada, costurones en la cabeza, bata blanca abierta
## y manchada sobre el pijama verde, estetoscopio, bolígrafos, guantes amarillos de goma, zuecos y
## una sierra de huesos en la mano derecha.
static func doctor_rig() -> Dictionary:
	var key: String = "doctor"
	if not _cache.has(key):
		var coat := Color("#F2F2EA")
		var coat_d := Color("#C9CCC4")
		var scrub := Color("#4FA88E")
		var scrub_d := Color("#367A66")
		var skin := Color("#D6D9B2")      # plástico de muñeco amarillento y enfermizo
		var hairc := Color("#F4F4F8")
		var ink2 := Color("#22141E")
		var blood := Color("#8E0E22")
		var blood_d := Color("#5A0818")
		var glove := Color("#F2CF3A")
		var steel := Color("#B8BEC8")
		var mask := Color("#8CC8E8")
		var line := MeshKit.toon_mat(0.022)
		var fine := MeshKit.toon_mat(0.012)
		var flat := MeshKit.toon_mat(0.0)
		var T_HARD: int = MeshKit.T_HARD
		var T_MATTE: int = MeshKit.T_MATTE
		var T_GLOW: int = MeshKit.T_GLOW
		var T_CLOTH: int = MeshKit.T_CLOTH
		# --- tronco: pijama verde por delante, bata blanca abierta con faldones, solapas, bolsillos
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ell(Vector3(0, 0.3, 0.0), Vector3(0.19, 0.25, 0.15), coat, Vector3.ZERO, -1, 22))
		t.append(_ell(Vector3(0, 0.3, 0.045), Vector3(0.12, 0.22, 0.125), scrub, Vector3.ZERO, -1, 18))
		t.append(MeshKit.part(MeshKit.cylinder(0.235, 0.42, 24, 0.185), Vector3(0, -0.06, -0.01), coat))
		# hueco de la bata por delante: tira de pijama hasta la cadera
		t.append(_ell(Vector3(0, 0.03, 0.15), Vector3(0.085, 0.2, 0.06), scrub_d, Vector3(-4, 0, 0), -1, 14))
		t.append(_ell(Vector3(0, 0.5, 0.02), Vector3(0.12, 0.04, 0.1), scrub, Vector3.ZERO, -1, 14))
		for s in [-1.0, 1.0]:
			# solapas y borde de la bata a cada lado del hueco
			tf.append(MeshKit.part(MeshKit.box(Vector3(0.06, 0.2, 0.02)), Vector3(s * 0.1, 0.4, 0.13), coat, Vector3.ONE, Vector3(-18, s * -12, s * 22)))
			tf.append(MeshKit.limb(Vector3(s * 0.095, 0.28, 0.155), Vector3(s * 0.1, -0.26, 0.205), 0.018, coat_d, -1, Vector3(1, 1, 0.5)))
			tf.append(MeshKit.part(MeshKit.box(Vector3(0.1, 0.09, 0.02)), Vector3(s * 0.155, -0.08, 0.19), coat, Vector3.ONE, Vector3(-8, s * 18, 0)))
		# bolígrafos en el bolsillo del pecho y tarjeta con su nombre
		tf.append(MeshKit.part(MeshKit.box(Vector3(0.075, 0.06, 0.02)), Vector3(-0.12, 0.33, 0.135), coat, Vector3.ONE, Vector3(-10, -25, 0)))
		for k in 3:
			var pc: Color = [Color("#2E5BD8"), Color("#D8243A"), Color("#1E1A22")][k]
			tf.append(MeshKit.limb(Vector3(-0.145 + k * 0.022, 0.34, 0.14), Vector3(-0.145 + k * 0.022, 0.4, 0.13), 0.008, pc, T_HARD))
		tf.append(MeshKit.part(MeshKit.box(Vector3(0.07, 0.04, 0.008)), Vector3(0.13, 0.36, 0.13), Color("#FFFFFF"), Vector3.ONE, Vector3(-10, 25, 0), T_HARD))
		tl.append(MeshKit.part(MeshKit.box(Vector3(0.05, 0.008, 0.004)), Vector3(0.13, 0.365, 0.136), Color("#2E5BD8"), Vector3.ONE, Vector3(-10, 25, 0), T_MATTE))
		# estetoscopio colgado del cuello: dos tubos que bajan al pecho y la campana de acero
		var tube := Color("#2A2E36")
		var sl := [Vector3(-0.1, 0.52, 0.06), Vector3(-0.11, 0.44, 0.125), Vector3(-0.05, 0.3, 0.165), Vector3(0.0, 0.22, 0.17)]
		var sr := [Vector3(0.1, 0.52, 0.06), Vector3(0.11, 0.44, 0.125), Vector3(0.06, 0.32, 0.165), Vector3(0.0, 0.22, 0.17)]
		for k in sl.size() - 1:
			tf.append(MeshKit.limb(sl[k], sl[k + 1], 0.011, tube, T_HARD))
			tf.append(MeshKit.limb(sr[k], sr[k + 1], 0.011, tube, T_HARD))
		tf.append(MeshKit.limb(Vector3(0.0, 0.22, 0.17), Vector3(0.02, 0.1, 0.17), 0.011, tube, T_HARD))
		tf.append(MeshKit.part(MeshKit.cylinder(0.04, 0.02, 18), Vector3(0.02, 0.07, 0.175), steel, Vector3.ONE, Vector3(80, 0, 0), T_HARD))
		tf.append(MeshKit.part(MeshKit.cylinder(0.028, 0.006, 16), Vector3(0.02, 0.07, 0.188), Color("#E8ECF2"), Vector3.ONE, Vector3(80, 0, 0), T_HARD))
		# sangre en la bata y en el pijama
		_splat(tl, Vector3(-0.155, -0.15, 0.17), 0.045, blood, 3, Vector3(-5, -30, 0))
		_splat(tl, Vector3(0.03, 0.05, 0.208), 0.03, blood_d, 9, Vector3(-4, 0, 0))
		_splat(tl, Vector3(0.16, 0.22, 0.1), 0.03, blood, 17, Vector3(0, 45, 0))
		tl.append(_ell(Vector3(0.12, -0.25, 0.17), Vector3(0.05, 0.03, 0.012), Color("#8A8A70"), Vector3(0, 25, 0), T_MATTE, 10))
		# --- cabeza grande de muñeco
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ell(Vector3(0, 0.27, 0.0), Vector3(0.22, 0.27, 0.22), skin, Vector3.ZERO, T_HARD, 28))
		h.append(_ell(Vector3(0, 0.12, 0.05), Vector3(0.19, 0.12, 0.17), skin, Vector3.ZERO, T_HARD, 20))
		# orejas de soplillo
		for s in [-1.0, 1.0]:
			h.append(_ell(Vector3(s * 0.22, 0.25, -0.01), Vector3(0.035, 0.07, 0.05), skin, Vector3(0, s * 20, 0), T_HARD, 12))
			# matas de pelo blanco de punta encima de las orejas
			for k in 6:
				var ang: float = deg_to_rad(-30.0 + k * 22.0)
				var base := Vector3(s * 0.2, 0.34 + k * 0.012, -0.08 + k * 0.025)
				var tip: Vector3 = base + Vector3(s * cos(ang) * 0.17, sin(ang) * 0.12 + 0.05, -0.04 + MeshKit.rng_f(k) * 0.06)
				hf.append(MeshKit.cone(Vector3.ZERO, 0.04, 0.17, hairc, Vector3.ZERO, -1))
				var y: Vector3 = (tip - base).normalized()
				var x: Vector3 = y.cross(Vector3.FORWARD).normalized()
				hf[hf.size() - 1]["xf"] = Transform3D(Basis(x, y, x.cross(y)), (base + tip) * 0.5)
			h.append(_ell(Vector3(s * 0.2, 0.32, -0.08), Vector3(0.07, 0.08, 0.1), hairc, Vector3.ZERO, -1, 14))
		h.append(_ell(Vector3(0, 0.25, -0.17), Vector3(0.17, 0.1, 0.07), hairc, Vector3.ZERO, -1, 14))
		# costurón de oreja a oreja por la calva
		MeshKit._seam(hl, Vector3(0, 0.27, 0), Vector3(0.22, 0.27, 0.22), Vector3(-0.6, 0.75, 0.2), Vector3(0.55, 0.8, -0.1), 7, ink2, 0.05, false, true)
		# espejo frontal de otorrino con su cinta
		hf.append(MeshKit.part(MeshKit.cylinder(0.226, 0.03, 26), Vector3(0, 0.43, 0.0), Color("#3A3F4A"), Vector3.ONE, Vector3(-14, 0, 0), T_HARD))
		hf.append(MeshKit.part(MeshKit.cylinder(0.088, 0.02, 26), Vector3(0.05, 0.47, 0.2), steel, Vector3.ONE, Vector3(72, 12, 0), T_HARD))
		hf.append(MeshKit.part(MeshKit.cylinder(0.074, 0.006, 26), Vector3(0.05, 0.474, 0.211), Color("#DFF4FF"), Vector3.ONE, Vector3(72, 12, 0), T_GLOW))
		hl.append(MeshKit.part(MeshKit.cylinder(0.016, 0.012, 10), Vector3(0.05, 0.474, 0.216), Color("#1A1A22"), Vector3.ONE, Vector3(72, 12, 0), T_MATTE))
		# gafas de culo de vaso: aros negros, cristal y ojos enormes, el izquierdo más grande
		for s in [-1.0, 1.0]:
			var eb: float = 1.22 if s < 0 else 0.92
			var c := Vector3(s * 0.085, 0.3, 0.2)
			hf.append(MeshKit.part(MeshKit.cylinder(0.072 * eb, 0.03, 24), c, Color("#1E1A22"), Vector3.ONE, Vector3(90, s * -14, 0), T_HARD))
			hf.append(MeshKit.part(MeshKit.cylinder(0.06 * eb, 0.034, 24), c + Vector3(0, 0, 0.002), Color("#FFFFFF"), Vector3.ONE, Vector3(90, s * -14, 0), T_HARD))
			hl.append(MeshKit.part(MeshKit.cylinder(0.022 * eb, 0.01, 14), c + Vector3(s * -0.008, -0.005, 0.02), Color("#D8202E"), Vector3.ONE, Vector3(90, s * -14, 0), T_MATTE))
			hl.append(MeshKit.part(MeshKit.cylinder(0.007 * eb, 0.01, 10), c + Vector3(s * -0.008, -0.005, 0.024), ink2, Vector3.ONE, Vector3(90, s * -14, 0), T_MATTE))
			# ojeras moradas asomando bajo las gafas
			hl.append(_ell(c + Vector3(0, -0.06 * eb, -0.012), Vector3(0.06 * eb, 0.025, 0.015), Color("#6A4A72"), Vector3(0, s * -14, 0), T_MATTE, 12))
			# venitas rojas en el blanco del ojo
			for k in 3:
				var aa: float = float(k) * 2.1 + (0.4 if s > 0 else 1.2)
				var p0: Vector3 = c + Vector3(cos(aa) * 0.055 * eb, sin(aa) * 0.055 * eb, 0.021)
				hl.append(MeshKit.limb(p0, p0.lerp(c + Vector3(0, 0, 0.021), 0.5), 0.0035, Color("#E0303A"), T_MATTE))
			hf.append(_ell(c + Vector3(-0.025, 0.025, 0.022), Vector3(0.016, 0.011, 0.004), Color("#FFFFFF"), Vector3(0, 0, 30), T_GLOW, 8))
			# patilla hasta la oreja
			hf.append(MeshKit.limb(c + Vector3(s * 0.065 * eb, 0.0, -0.02), Vector3(s * 0.215, 0.29, 0.02), 0.009, Color("#1E1A22"), T_HARD))
			# cejas disparadas hacia arriba, enmarañadas
			hf.append(MeshKit.part(MeshKit.capsule(0.022, 0.13), Vector3(s * 0.09, 0.405, 0.175), hairc, Vector3.ONE, Vector3(-20, s * 18, s * (55 if s < 0 else 75)), -1))
		hf.append(MeshKit.limb(Vector3(-0.025, 0.31, 0.215), Vector3(0.025, 0.31, 0.215), 0.01, Color("#1E1A22"), T_HARD))
		# narizota roja de muñeco
		hf.append(_ell(Vector3(0, 0.21, 0.24), Vector3(0.05, 0.06, 0.055), Color("#E89880"), Vector3(10, 0, 0), T_HARD, 14))
		# boca de arriba: sonrisa enorme, encías y dientes torcidos
		hl.append(_ell(Vector3(0, 0.11, 0.17), Vector3(0.16, 0.06, 0.07), Color("#3A0614"), Vector3(-10, 0, 0), T_MATTE, 16))
		for k in 9:
			var ux: float = -0.12 + k * 0.03
			hf.append(MeshKit.cone(Vector3(ux, 0.135 - absf(ux) * 0.15 + absf(ux) * absf(ux) * 1.2, 0.238 - absf(ux) * 0.42), 0.014, 0.05, Color("#F4EAC0"), Vector3(180 - (k % 3 - 1) * 8, 0, (k % 2) * 8 - 4), T_HARD))
		hl.append(_ell(Vector3(0, 0.155, 0.205), Vector3(0.14, 0.014, 0.03), Color("#B0405A"), Vector3(-10, 0, 0), T_MATTE, 12))
		for s in [-1.0, 1.0]:
			hl.append(MeshKit.limb(Vector3(s * 0.13, 0.135, 0.15), Vector3(s * 0.165, 0.18, 0.12), 0.01, ink2, T_MATTE))
		# --- mandíbula (se abre al reír): dientes de abajo, mascarilla bajada a la barbilla
		var j: Array = []
		var jf: Array = []
		var jl: Array = []
		j.append(_ell(Vector3(0, -0.035, 0.1), Vector3(0.16, 0.06, 0.12), skin, Vector3.ZERO, T_HARD, 18))
		jl.append(_ell(Vector3(0, 0.012, 0.1), Vector3(0.12, 0.016, 0.09), Color("#7A1020"), Vector3.ZERO, T_MATTE, 12))
		for k in 6:
			var jx: float = -0.075 + k * 0.03
			jf.append(MeshKit.cone(Vector3(jx, 0.03, 0.215 - absf(jx) * 0.38), 0.013, 0.045, Color("#F4EAC0"), Vector3((k % 2) * 10 - 5, 0, 0), T_HARD))
		jf.append(_ell(Vector3(0, -0.085, 0.13), Vector3(0.13, 0.045, 0.07), mask, Vector3(-10, 0, 0), T_CLOTH, 16))
		jf.append(_ell(Vector3(0, -0.02, 0.17), Vector3(0.05, 0.02, 0.05), Color("#D8506A"), Vector3(-10, 0, 0), T_CLOTH, 12))
		for k in 3:
			jl.append(MeshKit.limb(Vector3(-0.08, -0.07 - k * 0.016, 0.196), Vector3(0.08, -0.07 - k * 0.016, 0.196), 0.003, mask.darkened(0.3), T_MATTE))
		for s in [-1.0, 1.0]:
			jl.append(MeshKit.limb(Vector3(s * 0.15, -0.06, 0.12), Vector3(s * 0.21, 0.12, 0.02), 0.005, Color("#E8F0F4"), T_MATTE))
		# --- brazo: manga de la bata con el puño vuelto, guante amarillo de goma y dedos largos
		var a: Array = []
		var af: Array = []
		a.append(_ell(Vector3(0, -0.02, 0), Vector3(0.08, 0.08, 0.08), coat, Vector3.ZERO, -1, 14))
		a.append(MeshKit.limb(Vector3(0, -0.04, 0), Vector3(0, -0.3, 0.01), 0.058, coat))
		af.append(MeshKit.part(MeshKit.cylinder(0.066, 0.05, 16), Vector3(0, -0.32, 0.01), coat_d, Vector3.ONE, Vector3.ZERO))
		a.append(_ell(Vector3(0, -0.39, 0.015), Vector3(0.05, 0.058, 0.04), glove, Vector3.ZERO, T_HARD, 12))
		for k in 4:
			var fx: float = -0.03 + k * 0.02
			af.append(MeshKit.limb(Vector3(fx, -0.42, 0.02), Vector3(fx * 1.4, -0.5, 0.05 + (k % 2) * 0.01), 0.011, glove, T_HARD))
		af.append(MeshKit.limb(Vector3(-0.04, -0.38, 0.03), Vector3(-0.07, -0.43, 0.06), 0.012, glove, T_HARD))
		var ar: Array = a.duplicate()
		var arf: Array = af.duplicate()
		var arl: Array = []
		# serrucho de cirujano: mango de madera con agujero, hoja ancha que sigue al brazo (al
		# alzarlo apunta al pelotón), dientes grandes y sangre
		var wood := Color("#7A4A2A")
		ar.append(MeshKit.part(MeshKit.box(Vector3(0.05, 0.13, 0.1)), Vector3(0, -0.43, 0.035), wood, Vector3.ONE, Vector3.ZERO, T_HARD))
		arl.append(MeshKit.part(MeshKit.box(Vector3(0.052, 0.05, 0.04)), Vector3(0, -0.43, 0.06), Color("#2A1810"), Vector3.ONE, Vector3.ZERO, T_MATTE))
		arf.append(MeshKit.part(MeshKit.box(Vector3(0.014, 0.46, 0.13)), Vector3(0, -0.72, 0.03), Color("#D8DEE6"), Vector3.ONE, Vector3(3, 0, 0), T_HARD))
		arf.append(MeshKit.part(MeshKit.box(Vector3(0.016, 0.46, 0.02)), Vector3(0, -0.72, -0.035), Color("#9AA2AE"), Vector3.ONE, Vector3(3, 0, 0), T_HARD))
		for k in 9:
			arf.append(MeshKit.cone(Vector3(0, -0.53 - k * 0.048, 0.1 + k * 0.0025), 0.02, 0.05, Color("#C8D0DA"), Vector3(90, 0, 0), T_HARD))
		for k in 2:
			arf.append(MeshKit.part(MeshKit.cylinder(0.012, 0.06, 8), Vector3(0, -0.4 - k * 0.06, 0.035), steel, Vector3.ONE, Vector3(0, 0, 90), T_HARD))
		_splat(arl, Vector3(0.009, -0.8, 0.05), 0.035, blood, 21, Vector3(0, 90, 0))
		_splat(arl, Vector3(-0.009, -0.66, 0.06), 0.028, blood_d, 5, Vector3(0, -90, 0))
		_splat(arl, Vector3(0.009, -0.6, 0.0), 0.02, blood_d, 11, Vector3(0, 90, 0))
		# --- pierna: pantalón verde de quirófano y zueco blanco con agujeros
		var l: Array = []
		var lf: Array = []
		l.append(MeshKit.limb(Vector3(0, 0.0, 0), Vector3(0, -0.38, 0), 0.062, scrub))
		l.append(MeshKit.part(MeshKit.cylinder(0.068, 0.04, 14), Vector3(0, -0.4, 0.0), scrub_d))
		l.append(_ell(Vector3(0, -0.45, 0.04), Vector3(0.07, 0.05, 0.11), Color("#F4F4F0"), Vector3.ZERO, T_HARD, 14))
		lf.append(_ell(Vector3(0, -0.49, 0.04), Vector3(0.072, 0.014, 0.112), Color("#B8BCC4"), Vector3.ZERO, T_HARD, 14))
		for k in 4:
			lf.append(_ell(Vector3(-0.03 + (k % 2) * 0.06, -0.42, 0.08 + (k / 2) * 0.035), Vector3(0.009, 0.004, 0.009), Color("#8A9098"), Vector3.ZERO, T_MATTE, 6))
		_cache[key] = {
			"torso": MeshKit.merge([[t, T_CLOTH, line], [tf, T_CLOTH, fine], [tl, T_MATTE, flat]]),
			"head": MeshKit.merge([[h, T_HARD, line], [hf, T_HARD, fine], [hl, T_MATTE, flat]]),
			"jaw": MeshKit.merge([[j, T_HARD, line], [jf, T_HARD, fine], [jl, T_MATTE, flat]]),
			"arm": MeshKit.merge([[a, T_CLOTH, line], [af, T_HARD, fine]]),
			"arm_r": MeshKit.merge([[ar, T_CLOTH, line], [arf, T_HARD, fine], [arl, T_MATTE, flat]]),
			"leg": MeshKit.merge([[l, T_CLOTH, line], [lf, T_HARD, fine]]),
		}
	return MeshKit._rig_from(_cache[key], 0.52, 0.58, Vector3(0.21, 0.46, 0.0), 0.1, Vector3(0, 0.12, 0.0))


# ------------------------------------------------------------ poses

static func _base(rig: Dictionary, hip_y: float) -> void:
	var hip: Node3D = rig["hip"]
	hip.position = Vector3(0, hip_y, 0)
	hip.rotation = Vector3.ZERO
	(rig["neck"] as Node3D).rotation = Vector3.ZERO
	(rig["jaw"] as Node3D).rotation = Vector3.ZERO
	for a in rig["arms"]:
		(a as Node3D).rotation = Vector3.ZERO
	for l in rig["legs"]:
		(l as Node3D).rotation = Vector3.ZERO


## Enfermera: pasitos rápidos y rígidos de muñeca, el brazo izquierdo por delante para agarrar y
## la jeringuilla en alto que baja de golpe dos veces por ciclo; la cabeza se tuerce a tirones
static func _nurse(rig: Dictionary, anim: String, u: float) -> void:
	_base(rig, 0.43)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var w: float = TAU * u
	if anim == "walk":
		(legs[0] as Node3D).rotation.x = sin(w) * 0.42
		(legs[1] as Node3D).rotation.x = -sin(w) * 0.42
		hip.position.y = 0.43 + absf(sin(w)) * 0.03
		hip.rotation = Vector3(0.1, sin(w) * 0.08, sin(w) * 0.12)
		var la: Node3D = arms[0]
		la.rotation = Vector3(-1.5 + sin(w * 2.0) * 0.1, 0.0, -0.15)
		# puñalada con la jeringuilla: se alza despacio y baja de golpe
		var k: float = fmod(u * 2.0, 1.0)
		var stab: float = 1.0 - pow(1.0 - minf(k / 0.75, 1.0), 2.0) if k < 0.75 else 1.0 - (k - 0.75) / 0.25
		var ra: Node3D = arms[1]
		ra.rotation = Vector3(-1.2 - 1.5 * stab, 0.0, 0.2 + 0.15 * stab)
		var snap: float = 1.0 if fmod(u * 2.0, 1.0) > 0.5 else -1.0
		neck.rotation = Vector3(0.08, snap * 0.1, 0.28 + snap * 0.08 - sin(w) * 0.12)
	else:
		ToonPoses._collapse(rig, u, 0.43)


## Doctor loco: encorvado, a zancadas largas de puntillas, una mano de garra por delante, la
## sierra que va y viene y la mandíbula que se abre y cierra de risa
static func _doctor(rig: Dictionary, anim: String, u: float) -> void:
	_base(rig, 0.52)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var jaw: Node3D = rig["jaw"]
	var w: float = TAU * u
	if anim == "walk":
		var st: float = sin(w) * 0.55
		(legs[0] as Node3D).rotation.x = st
		(legs[1] as Node3D).rotation.x = -st
		hip.position.y = 0.52 * cos(st * 0.6) + absf(cos(w)) * 0.03
		hip.rotation = Vector3(0.32, sin(w) * 0.14, sin(w) * 0.06)
		(arms[0] as Node3D).rotation = Vector3(-1.75 + sin(w + 1.0) * 0.25, 0.0, -0.3)
		# serrucho: la sierra va y viene delante del cuerpo
		(arms[1] as Node3D).rotation = Vector3(-2.15 + sin(w * 3.0) * 0.35, 0.15, 0.3)
		neck.rotation = Vector3(-0.38, -sin(w) * 0.1, sin(w * 2.0) * 0.1)
		jaw.rotation.x = 0.3 + 0.25 * absf(sin(w * 4.0))
	else:
		var e: float = clampf(u / 0.7, 0.0, 1.0)
		var back: float = minf(e * e * 1.5, 1.45)
		if u > 0.7:
			back -= sin((u - 0.7) / 0.3 * PI) * 0.12
		hip.rotation.x = -back
		hip.position = Vector3(0, 0.52 * cos(back), -0.52 * sin(back))
		for i in 2:
			var arm: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			arm.rotation.x = -0.9 * e
			arm.rotation.z = side * (0.1 + 0.6 * e)
		neck.rotation.x = -0.3 * e
		jaw.rotation.x = 0.35 * e
