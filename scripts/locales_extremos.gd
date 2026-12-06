extends RefCounted
## Enemigos pequeños de los rincones extremos (6 dic; los rincones los hace otro hilo):
## esquiador congelado (montaña de hielo), minero (caverna) y buzo de escafandra (fondo marino).
## Módulo de scripts/locales.gd; usa las piezas comunes de scripts/locales_casa.gd. Si el rincón
## aún no existe en Scenery.THEMES, simplemente no salen.

const C = preload("res://scripts/locales_casa.gd")

const KINDS := {
	"esquiador": {"theme": "hielo", "name": "ESQUIADOR GIGANTE", "shout": "¡ESQUIADORES CONGELADOS!",
		"frame": [320, 384, -0.16, 1.95], "height": 1.62, "sound": "esquiadores", "speed": 1.15, "brute": 5.0},
	"minero": {"theme": "caverna", "name": "MINERO GIGANTE", "shout": "¡MINEROS ZOMBIS!",
		"frame": [288, 384, -0.16, 1.95], "height": 1.62, "sound": "mineros", "speed": 1.0, "brute": 5.2},
	"buzo": {"theme": "fondo_marino", "name": "BUZO GIGANTE", "shout": "¡BUZOS AHOGADOS!",
		"frame": [304, 384, -0.16, 1.95], "height": 1.66, "sound": "buzos", "speed": 0.85, "brute": 5.0},
}

static var _cache: Dictionary = {}


static func rig(kind: String) -> Dictionary:
	if not _cache.has(kind):
		var m: Dictionary = {}
		match kind:
			"esquiador":
				m = _esquiador()
			"minero":
				m = _minero()
			"buzo":
				m = _buzo()
		_cache[kind] = m
	return MeshKit._rig_from(_cache[kind], C.HIP, C.NECK, C.SH, C.LEG_X, Vector3(0, 0.13, 0.0))


static func pose(rig_d: Dictionary, kind: String, anim: String, u: float) -> void:
	C.pose(rig_d, kind, anim, u)
	if anim != "walk":
		return
	var w: float = TAU * u
	var legs: Array = rig_d["legs"]
	var arms: Array = rig_d["arms"]
	match kind:
		"esquiador":
			# patina con los esquís: piernas que se abren en cuña y el bastón que pincha
			(legs[0] as Node3D).rotation = Vector3(sin(w) * 0.15, 0.25, -0.12 - maxf(sin(w), 0.0) * 0.2)
			(legs[1] as Node3D).rotation = Vector3(-sin(w) * 0.15, -0.25, 0.12 + maxf(-sin(w), 0.0) * 0.2)
			(arms[1] as Node3D).rotation = Vector3(-2.2 + absf(sin(w)) * 0.6, 0.0, 0.25)
		"minero":
			# picotazo: el pico sube y cae de golpe
			var k: float = fmod(u * 2.0, 1.0)
			var swing: float = -2.9 + (2.0 * pow(maxf(k - 0.6, 0.0) / 0.4, 2.0) if k > 0.6 else k / 0.6 * 0.0)
			(arms[1] as Node3D).rotation = Vector3(swing, 0.0, 0.2)
		"buzo":
			# paso lento de botas de plomo y el arpón por delante
			(legs[0] as Node3D).rotation.x = sin(w) * 0.25
			(legs[1] as Node3D).rotation.x = -sin(w) * 0.25
			(arms[1] as Node3D).rotation = Vector3(-1.55 + sin(w) * 0.08, 0.0, 0.15)


# ------------------------------------------------------------ montaña de hielo: esquiador

## Esquiador congelado: anorak naranja con franjas, bufanda que ondea, gorro de lana con pompón,
## gafas de ventisca rajadas, piel azulada con escarcha y carámbanos, esquís de verdad en los
## pies y un bastón afilado en la derecha.
static func _esquiador() -> Dictionary:
	var jacket := Color("#FF6A1A")
	var jacket_d := Color("#C84A10")
	var pants := Color("#2A3A6A")
	var skin := Color("#A8C8E0")
	var ice := Color("#DFF6FF")
	var wool := Color("#2EA8E8")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	C._body(t, jacket, pants)
	for k in 2:
		tf.append(C._cyl(Vector3(0, 0.2 + k * 0.08, 0), 0.157 - k * 0.003, 0.025, Color("#F4F4F8"), Vector3.ZERO, -1, 22))
	tf.append(C._limb(Vector3(0, 0.46, 0.11), Vector3(0, 0.08, 0.14), 0.008, Color("#C8CCD8"), MeshKit.T_HARD))
	# bufanda de rayas con la punta ondeando
	tf.append(C._cyl(Vector3(0, 0.45, 0), 0.13, 0.06, wool, Vector3.ZERO, -1, 18))
	tf.append(C._limb(Vector3(0.08, 0.43, 0.08), Vector3(0.2, 0.36, -0.12), 0.03, wool, -1, Vector3(1, 1, 0.4)))
	tf.append(C._limb(Vector3(0.2, 0.36, -0.12), Vector3(0.3, 0.38, -0.3), 0.028, Color("#F4F4F8"), -1, Vector3(1, 1, 0.4)))
	# escarcha y carámbanos colgando del anorak
	for k in 6:
		var x: float = -0.12 + k * 0.05
		tf.append(MeshKit.cone(Vector3(x, -0.06, 0.12 - absf(x) * 0.3), 0.012, 0.05 + (k % 3) * 0.02, ice, Vector3(180, 0, 0), MeshKit.T_HARD))
	tl.append(C._ell(Vector3(-0.07, 0.33, 0.12), Vector3(0.05, 0.04, 0.008), ice, Vector3.ZERO, MeshKit.T_MATTE, 12))
	tl.append(C._ell(Vector3(0.1, 0.15, 0.12), Vector3(0.04, 0.03, 0.008), ice, Vector3.ZERO, MeshKit.T_MATTE, 12))
	tf.append(C._box(Vector3(0.08, 0.36, 0.115), Vector3(0.05, 0.035, 0.01), Color("#F2C230"), Vector3(-10, 0, 0), MeshKit.T_HARD))
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.22, 0.23, 0.21)
	h.append(C._ell(hc, hr, skin, Vector3.ZERO, MeshKit.T_HARD, 26))
	# gorro de lana con pompón y orejeras
	h.append(C._ell(Vector3(0, 0.33, -0.01), Vector3(0.235, 0.17, 0.225), wool, Vector3.ZERO, -1, 22))
	for k in 3:
		hf.append(C._cyl(Vector3(0, 0.27 + k * 0.05, -0.01), 0.236 - k * 0.02, 0.012, Color("#F4F4F8"), Vector3.ZERO, -1, 22))
	hf.append(C._ell(Vector3(0, 0.52, -0.02), Vector3(0.07, 0.07, 0.07), Color("#F4F4F8"), Vector3.ZERO, MeshKit.T_COTTON, 14))
	# gafas de ventisca en la frente, una lente rajada
	hf.append(C._cyl(Vector3(0, 0.33, 0.0), 0.24, 0.035, Color("#1E1A22"), Vector3(-10, 0, 0), MeshKit.T_HARD, 24))
	hf.append(C._ell(Vector3(0, 0.34, 0.2), Vector3(0.14, 0.05, 0.05), Color("#1E1A22"), Vector3(-15, 0, 0), MeshKit.T_HARD, 16))
	hf.append(C._ell(Vector3(0, 0.345, 0.225), Vector3(0.12, 0.038, 0.03), Color("#FF9A3A"), Vector3(-15, 0, 0), MeshKit.T_GLOW, 16))
	hl.append(C._limb(Vector3(0.04, 0.37, 0.25), Vector3(0.08, 0.32, 0.25), 0.004, Color("#FFFFFF"), MeshKit.T_MATTE))
	C._face(hl, hf, hc, hr, Color("#7AF0FF"), 0, 0.08, 0.4)
	# carámbanos de la nariz y escarcha en las cejas
	hf.append(MeshKit.cone(MeshKit._surf(hc, hr, Vector3(0, -0.12, 1.0), 0.0), 0.012, 0.06, ice, Vector3(180, 0, 0), MeshKit.T_HARD))
	for s in [-1.0, 1.0]:
		hf.append(C._on(hc, hr, Vector3(s * 0.4, 0.38, 1.0), Vector3(0.06, 0.018, 0.012), ice, MeshKit.T_HARD, 0.015, 10))
	var a: Array = []; var af: Array = []
	C._arm(a, af, jacket, jacket, Color("#2A3A6A"), Color("#F4F4F8"), true)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# bastón de esquí con la arandela y la punta afilada
	arf.append(C._limb(Vector3(0, -0.3, 0.03), Vector3(0, -0.95, 0.03), 0.012, Color("#D8DEE6"), MeshKit.T_HARD))
	ar.append(C._cyl(Vector3(0, -0.36, 0.03), 0.022, 0.12, Color("#1E1A22"), Vector3.ZERO, MeshKit.T_HARD, 12))
	arf.append(C._cyl(Vector3(0, -0.85, 0.03), 0.055, 0.01, Color("#FF6A1A"), Vector3.ZERO, MeshKit.T_HARD, 16))
	arf.append(C._cyl(Vector3(0, -0.99, 0.03), 0.012, 0.08, Color("#B8BEC8"), Vector3(180, 0, 0), MeshKit.T_HARD, 8, 0.002))
	arl.append(C._ell(Vector3(0.012, -0.7, 0.03), Vector3(0.006, 0.03, 0.012), C.BLOOD, Vector3.ZERO, MeshKit.T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	C._leg(l, lf, pants, Color("#E8E8F0"), 0.052)
	l.append(C._cyl(Vector3(0, -0.36, 0.01), 0.062, 0.12, Color("#E8E8F0"), Vector3.ZERO, MeshKit.T_HARD, 14))
	# esquí largo con la punta doblada
	lf.append(C._box(Vector3(0, -0.45, 0.1), Vector3(0.07, 0.016, 0.55), Color("#E8343A"), Vector3.ZERO, MeshKit.T_HARD))
	lf.append(C._box(Vector3(0, -0.425, 0.39), Vector3(0.07, 0.016, 0.08), Color("#E8343A"), Vector3(-40, 0, 0), MeshKit.T_HARD))
	lf.append(C._box(Vector3(0, -0.44, 0.1), Vector3(0.02, 0.006, 0.5), Color("#F4F4F8"), Vector3.ZERO, MeshKit.T_HARD))
	return C._pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ caverna: minero

## Minero zombi: casco con la lámpara encendida, cara tiznada de carbón con los ojos que brillan
## en la oscuridad, barba, peto vaquero sobre camisa de cuadros, tirantes, cinturón con un farol,
## botas, y un pico en la derecha.
static func _minero() -> Dictionary:
	var shirt := Color("#C8302A")
	var denim := Color("#3A5A9A")
	var skin := Color("#B8B09A")
	var soot := Color("#3A3236")
	var helmet := Color("#F2C230")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	C._body(t, shirt, denim)
	for k in 4:
		tl.append(C._cyl(Vector3(0, 0.12 + k * 0.09, 0), 0.157 - absf(k - 1.5) * 0.006, 0.012, Color("#7A1A18"), Vector3.ZERO, MeshKit.T_MATTE, 22))
	t.append(C._ell(Vector3(0, 0.2, 0.065), Vector3(0.12, 0.14, 0.07), denim, Vector3(-6, 0, 0), -1, 16))
	tf.append(C._box(Vector3(0, 0.22, 0.13), Vector3(0.07, 0.06, 0.015), denim.darkened(0.15), Vector3(-6, 0, 0)))
	for s in [-1.0, 1.0]:
		tf.append(C._limb(Vector3(s * 0.08, 0.3, 0.11), Vector3(s * 0.1, 0.45, 0.02), 0.016, denim, -1, Vector3(1, 1, 0.5)))
		tf.append(C._ell(Vector3(s * 0.08, 0.3, 0.12), Vector3(0.016, 0.016, 0.01), Color("#C8A040"), Vector3.ZERO, MeshKit.T_HARD, 8))
	tf.append(C._box(Vector3(0, 0.07, 0.0), Vector3(0.3, 0.035, 0.24), Color("#4A2E1A"), Vector3.ZERO, MeshKit.T_HARD))
	# farolillo colgado del cinturón, encendido
	tf.append(C._cyl(Vector3(0.15, 0.0, 0.08), 0.035, 0.07, Color("#2A2E36"), Vector3.ZERO, MeshKit.T_HARD, 12))
	tf.append(C._cyl(Vector3(0.15, 0.0, 0.08), 0.028, 0.05, Color("#FFC84A"), Vector3.ZERO, MeshKit.T_GLOW, 12))
	# tizne de carbón
	tl.append(C._ell(Vector3(-0.06, 0.12, 0.13), Vector3(0.05, 0.04, 0.008), soot, Vector3.ZERO, MeshKit.T_MATTE, 10))
	tl.append(C._ell(Vector3(0.08, 0.3, 0.12), Vector3(0.04, 0.03, 0.008), soot, Vector3.ZERO, MeshKit.T_MATTE, 10))
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.22, 0.23, 0.21)
	h.append(C._ell(hc, hr, skin, Vector3.ZERO, MeshKit.T_HARD, 26))
	h.append(C._ell(Vector3(0, 0.38, -0.01), Vector3(0.235, 0.15, 0.235), helmet, Vector3.ZERO, MeshKit.T_HARD, 24))
	h.append(C._cyl(Vector3(0, 0.33, 0.0), 0.27, 0.025, helmet, Vector3(-6, 0, 0), MeshKit.T_HARD, 26))
	hf.append(C._limb(Vector3(0, 0.53, -0.18), Vector3(0, 0.53, 0.14), 0.02, helmet.darkened(0.15), MeshKit.T_HARD))
	hf.append(C._cyl(Vector3(0, 0.42, 0.22), 0.055, 0.06, Color("#8A929C"), Vector3(75, 0, 0), MeshKit.T_HARD, 16))
	hf.append(C._cyl(Vector3(0, 0.43, 0.25), 0.045, 0.01, Color("#FFF6C0"), Vector3(75, 0, 0), MeshKit.T_GLOW, 16))
	# barba tiznada y cara sucia
	h.append(C._ell(Vector3(0, 0.08, 0.12), Vector3(0.17, 0.12, 0.1), Color("#4A3A30"), Vector3.ZERO, -1, 18))
	for k in 5:
		hf.append(MeshKit.cone(Vector3(-0.1 + k * 0.05, 0.0, 0.14), 0.03, 0.07, Color("#4A3A30"), Vector3(180, 0, (k - 2) * 10), -1))
	hl.append(C._on(hc, hr, Vector3(-0.5, 0.2, 0.9), Vector3(0.06, 0.04, 0.01), soot, MeshKit.T_MATTE, 0.003, 10))
	hl.append(C._on(hc, hr, Vector3(0.55, 0.35, 0.8), Vector3(0.05, 0.03, 0.01), soot, MeshKit.T_MATTE, 0.003, 10))
	C._face(hl, hf, hc, hr, Color("#FFE84A"), 1, 0.15, 0.4)
	var a: Array = []; var af: Array = []
	C._arm(a, af, shirt, skin, Color("#6A4A2A"))
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# pico: mango de madera y cabeza de hierro curvada con dos puntas
	arf.append(C._limb(Vector3(0, -0.3, 0.03), Vector3(0, -0.85, 0.03), 0.02, Color("#9A6A3A"), MeshKit.T_HARD))
	var pk := Vector3(0, -0.85, 0.03)
	ar.append(C._limb(pk, pk + Vector3(0, 0.06, 0.2), 0.03, Color("#6A707A"), MeshKit.T_HARD))
	ar.append(C._limb(pk, pk + Vector3(0, 0.06, -0.2), 0.03, Color("#6A707A"), MeshKit.T_HARD))
	arf.append(MeshKit.cone(pk + Vector3(0, 0.08, 0.26), 0.026, 0.08, Color("#B8BEC8"), Vector3(70, 0, 0), MeshKit.T_HARD))
	arf.append(MeshKit.cone(pk + Vector3(0, 0.08, -0.26), 0.026, 0.08, Color("#B8BEC8"), Vector3(-70, 0, 0), MeshKit.T_HARD))
	arl.append(C._ell(pk + Vector3(0.03, 0.06, 0.2), Vector3(0.006, 0.02, 0.03), C.BLOOD, Vector3.ZERO, MeshKit.T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	C._leg(l, lf, denim, Color("#4A2E1A"), 0.052)
	l.append(C._cyl(Vector3(0, -0.35, 0.0), 0.06, 0.1, Color("#4A2E1A"), Vector3.ZERO, MeshKit.T_HARD, 14))
	return C._pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)


# ------------------------------------------------------------ fondo marino: buzo de escafandra

## Buzo de escafandra antigua, ahogado: casco de latón redondo con tres ventanillas (dentro
## brillan los ojos), tornillos, tubo de aire roto, traje de lona con percebes y algas, guantes,
## botas de plomo, y un arpón en la derecha.
static func _buzo() -> Dictionary:
	var canvas := Color("#B8A888")
	var canvas_d := Color("#8A7A60")
	var brass := Color("#D8A040")
	var brass_d := Color("#A8742A")
	var weed := Color("#3A8A4A")
	var t: Array = []; var tf: Array = []; var tl: Array = []
	t.append(C._ell(Vector3(0, 0.26, 0), Vector3(0.18, 0.22, 0.15), canvas, Vector3.ZERO, -1, 22))
	t.append(C._ell(Vector3(0, 0.05, 0), Vector3(0.17, 0.12, 0.14), canvas, Vector3.ZERO, -1, 18))
	# coraza de latón sobre los hombros con tornillos
	tf.append(C._ell(Vector3(0, 0.42, 0), Vector3(0.21, 0.08, 0.17), brass, Vector3.ZERO, MeshKit.T_HARD, 22))
	for k in 8:
		var a: float = TAU * k / 8.0
		tf.append(C._ell(Vector3(cos(a) * 0.19, 0.44, sin(a) * 0.15), Vector3(0.016, 0.012, 0.016), brass_d, Vector3.ZERO, MeshKit.T_HARD, 8))
	tf.append(C._box(Vector3(0, 0.12, 0.0), Vector3(0.3, 0.04, 0.24), Color("#4A3A2A"), Vector3.ZERO, MeshKit.T_HARD))
	tf.append(C._box(Vector3(0, 0.12, 0.125), Vector3(0.06, 0.05, 0.02), Color("#8A929C"), Vector3.ZERO, MeshKit.T_HARD))
	# percebes, estrella y algas pegadas al traje
	for k in 6:
		var px: float = -0.12 + k * 0.05
		tf.append(C._cyl(Vector3(px, 0.2 + (k % 2) * 0.1, 0.13 - absf(px) * 0.2), 0.016, 0.02, Color("#E8E0D0"), Vector3(80, 0, 0), MeshKit.T_HARD, 8, 0.008))
	for k in 3:
		var top := Vector3(-0.1 + k * 0.1, 0.38, 0.12)
		tf.append(C._limb(top, top + Vector3(0.02, -0.15, 0.04), 0.012, weed))
		tf.append(C._limb(top + Vector3(0.02, -0.15, 0.04), top + Vector3(-0.02, -0.26, 0.05), 0.01, weed))
	# tubo de aire roto colgando por detrás
	tf.append(C._limb(Vector3(0.1, 0.45, -0.12), Vector3(0.18, 0.2, -0.2), 0.025, Color("#2A2E36"), MeshKit.T_HARD))
	tf.append(C._limb(Vector3(0.18, 0.2, -0.2), Vector3(0.15, -0.05, -0.18), 0.025, Color("#2A2E36"), MeshKit.T_HARD))
	tl.append(C._ell(Vector3(0.05, 0.05, 0.14), Vector3(0.04, 0.03, 0.008), Color("#5A4A3A"), Vector3.ZERO, MeshKit.T_MATTE, 10))
	# casco de latón: bola con ventanilla grande delante y dos a los lados, rejilla y tornillos
	var h: Array = []; var hf: Array = []; var hl: Array = []
	var hc := Vector3(0, 0.22, 0)
	var hr := Vector3(0.25, 0.25, 0.24)
	h.append(C._ell(hc, hr, brass, Vector3.ZERO, MeshKit.T_HARD, 28))
	hf.append(C._cyl(Vector3(0, 0.22, 0.225), 0.13, 0.05, brass_d, Vector3(90, 0, 0), MeshKit.T_HARD, 24))
	hf.append(C._cyl(Vector3(0, 0.22, 0.24), 0.105, 0.03, Color("#1A2A3A"), Vector3(90, 0, 0), MeshKit.T_HARD, 24))
	for k in 3:
		hf.append(C._box(Vector3(0, 0.17 + k * 0.05, 0.258), Vector3(0.2, 0.012, 0.01), brass_d, Vector3.ZERO, MeshKit.T_HARD))
	for s in [-1.0, 1.0]:
		hf.append(C._ell(Vector3(s * 0.045, 0.24, 0.252), Vector3(0.022, 0.026, 0.008), Color("#7AFF9A"), Vector3.ZERO, MeshKit.T_GLOW, 10))
		hf.append(C._cyl(Vector3(s * 0.235, 0.24, 0.02), 0.07, 0.04, brass_d, Vector3(0, 0, 90), MeshKit.T_HARD, 18))
		hf.append(C._cyl(Vector3(s * 0.255, 0.24, 0.02), 0.055, 0.01, Color("#1A2A3A"), Vector3(0, 0, 90), MeshKit.T_HARD, 18))
	for k in 4:
		hf.append(MeshKit.cone(Vector3(-0.045 + k * 0.03, 0.17, 0.255), 0.009, 0.03, Color("#E8E2C8"), Vector3(90, 0, 0), MeshKit.T_HARD))
	for k in 6:
		var a2: float = TAU * k / 6.0
		hf.append(C._ell(Vector3(cos(a2) * 0.125, 0.22 + sin(a2) * 0.125, 0.25), Vector3(0.013, 0.013, 0.01), brass_d.darkened(0.2), Vector3.ZERO, MeshKit.T_HARD, 8))
	hf.append(C._cyl(Vector3(0, 0.47, -0.02), 0.04, 0.05, brass_d, Vector3.ZERO, MeshKit.T_HARD, 14))
	hl.append(C._on(hc, hr, Vector3(-0.6, 0.6, 0.5), Vector3(0.05, 0.035, 0.01), Color("#4A8A6A"), MeshKit.T_MATTE, 0.004, 10))
	hl.append(C._on(hc, hr, Vector3(0.5, -0.5, 0.6), Vector3(0.04, 0.03, 0.01), Color("#4A8A6A"), MeshKit.T_MATTE, 0.004, 10))
	hf.append(C._limb(Vector3(-0.15, 0.4, 0.1), Vector3(-0.2, 0.15, 0.17), 0.01, weed))
	var a: Array = []; var af: Array = []
	C._arm(a, af, canvas, canvas, Color("#4A4E58"), canvas_d, true)
	var ar: Array = a.duplicate(); var arf: Array = af.duplicate(); var arl: Array = []
	# arpón: varilla, punta de flecha y gomas
	arf.append(C._limb(Vector3(0, -0.3, 0.03), Vector3(0, -1.0, 0.03), 0.013, Color("#B8BEC8"), MeshKit.T_HARD))
	ar.append(C._box(Vector3(0, -0.42, 0.06), Vector3(0.04, 0.16, 0.07), Color("#3A2A1E"), Vector3.ZERO, MeshKit.T_HARD))
	arf.append(MeshKit.cone(Vector3(0, -1.05, 0.03), 0.04, 0.1, Color("#D8DEE6"), Vector3(180, 0, 0), MeshKit.T_HARD))
	for s in [-1.0, 1.0]:
		arf.append(C._limb(Vector3(s * 0.03, -0.98, 0.03), Vector3(s * 0.06, -0.94, 0.03), 0.008, Color("#D8DEE6"), MeshKit.T_HARD))
	arl.append(C._ell(Vector3(0.0, -0.9, 0.05), Vector3(0.015, 0.03, 0.006), C.BLOOD, Vector3.ZERO, MeshKit.T_MATTE, 8))
	var l: Array = []; var lf: Array = []
	l.append(C._limb(Vector3(0, 0.0, 0), Vector3(0, -0.32, 0), 0.058, canvas))
	l.append(C._cyl(Vector3(0, -0.37, 0.01), 0.07, 0.1, Color("#4A4E58"), Vector3.ZERO, MeshKit.T_HARD, 14))
	lf.append(C._box(Vector3(0, -0.43, 0.04), Vector3(0.12, 0.05, 0.19), Color("#3A3E48"), Vector3.ZERO, MeshKit.T_HARD))
	lf.append(C._box(Vector3(0, -0.405, 0.04), Vector3(0.125, 0.012, 0.195), brass, Vector3.ZERO, MeshKit.T_HARD))
	return C._pack(t, tf, tl, h, hf, hl, a, af, ar, arf, arl, l, lf)
