class_name GigantesNuevos
extends RefCounted
## Gigantes de los lados de los rincones nuevos (tanda 4, 4 dic 2026): pulpo de peluche en la
## playa, dragón de peluche en la montaña de cojines, topo minero en el jardín y marciano en el
## espacio. Mismo esqueleto y estilo que los de MeshKit (dibujos animados con contorno de tinta,
## un ojo de botón cosido y otro que brilla, heridas con relleno amarillo): mide ~1,5 de alto y
## mira hacia +Z; los brazos cuelgan hacia -Y desde el hombro (el manotazo los gira en X).

const STUFF := Color("#FFD23F")
const BONE := Color("#F4ECD2")
const INK2 := Color("#22141E")
const THREAD := Color("#2A1A22")
const WOUND := Color("#3A0712")


static func _ellip(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, kind: int = -1, segs: int = 20) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, kind, segs)


static func _part(m: PrimitiveMesh, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, kind: int = -1) -> Dictionary:
	return MeshKit.part(m, pos, c, sc, rot, kind)


## Herida con relleno saliendo (en espiral de bolitas) y costura al lado
static func _wound(tf: Array, tl: Array, at: Vector3, rot: Vector3, n: int = 8) -> void:
	tf.append(_ellip(at, Vector3(0.12, 0.09, 0.04), WOUND, rot, MeshKit.T_MATTE, 14))
	for k in n:
		var b: float = float(k) * 2.4
		var rr: float = 0.02 + 0.06 * sqrt(float(k) / float(n))
		tf.append(_ellip(at + Vector3(cos(b) * rr * 1.2, sin(b) * rr, 0.03), Vector3.ONE * (0.045 - 0.018 * float(k) / float(n)), STUFF, Vector3.ZERO, -1, 10))
	for k in 4:
		tl.append(_part(MeshKit.box(Vector3(0.1, 0.016, 0.02)), at + Vector3(0.16, -0.1 + k * 0.07, 0.0), THREAD, Vector3.ONE, Vector3(0, 0, 30 if k % 2 == 0 else -30), MeshKit.T_MATTE))


## Ojo de botón cosido (izquierda) y ojo enfermo que brilla (derecha)
static func _eyes(h: Array, hf: Array, hl: Array, l_at: Vector3, r_at: Vector3, size: float, white: Color = Color("#F4F0E6")) -> void:
	h.append(_ellip(l_at + Vector3(0, 0, -0.01), Vector3(size * 1.15, size * 1.1, size * 0.5), Color("#2A1830"), Vector3.ZERO, MeshKit.T_MATTE, 14))
	hl.append(_part(MeshKit.cylinder(size * 0.85, size * 0.35, 16), l_at + Vector3(0, 0, size * 0.25), INK2, Vector3.ONE, Vector3(80, 0, 0), MeshKit.T_HARD))
	for s2 in [-1.0, 1.0]:
		hl.append(_part(MeshKit.box(Vector3(size * 1.3, size * 0.16, size * 0.16)), l_at + Vector3(0, 0, size * 0.5), THREAD, Vector3.ONE, Vector3(0, 0, 45 * s2), MeshKit.T_MATTE))
	h.append(_ellip(r_at, Vector3(size * 1.1, size * 1.05, size * 0.6), white, Vector3.ZERO, MeshKit.T_HARD, 16))
	hf.append(_ellip(r_at + Vector3(0, 0, size * 0.45), Vector3(size * 0.42, size * 0.48, size * 0.2), Color("#FF1E2E"), Vector3.ZERO, MeshKit.T_GLOW, 10))


## Dientes en fila sobre la mandíbula
static func _teeth(jf: Array, y: float, z: float, w: float, n: int, big: float = 0.1) -> void:
	for k in n:
		var x2: float = -w * 0.5 + k * w / float(n - 1)
		var ln2: float = big if k == 0 or k == n - 1 else big * 0.55
		jf.append(MeshKit.cone(Vector3(x2, y + ln2 * 0.5, z - absf(x2) * 0.35), 0.02, ln2, BONE, Vector3.ZERO, MeshKit.T_HARD))


static func _pack(key: String, parts: Dictionary) -> void:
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
	MeshKit._toon_bear_cache[key] = out


# ------------------------------------------------------------ pulpo (playa)

## Pulpo de peluche zombi: manto grande, ojos saltones (botón y ojo que brilla), pico con dientes
## y tentáculos con ventosas; dos tentáculos hacen de brazos (el manotazo) y dos de patas.
static func pulpo_rig() -> Dictionary:
	var key: String = "pulpo"
	if not MeshKit._toon_bear_cache.has(key):
		var skin := Color("#E2506E")
		var skin_d := Color("#A8304E")
		var pale := Color("#FFC6CF")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.2, 0), Vector3(0.44, 0.26, 0.4), skin, Vector3.ZERO, -1, 26))
		# arranque de los tentáculos de atrás, enroscados en el suelo
		for k in 4:
			var a: float = lerpf(-2.4, -0.7, float(k) / 3.0)
			var p := Vector3(cos(a) * 0.42, 0.06, sin(a) * 0.36)
			t.append(_ellip(p, Vector3(0.12, 0.09, 0.16), skin, Vector3(0, rad_to_deg(-a), 0), -1, 14))
			t.append(_ellip(p * 1.45 + Vector3(0, -0.02, 0), Vector3(0.08, 0.07, 0.12), skin, Vector3(0, rad_to_deg(-a) + 30, 0), -1, 12))
			tf.append(_ellip(p * 1.75 + Vector3(0, 0.02, 0), Vector3(0.06, 0.06, 0.06), skin_d, Vector3.ZERO, -1, 10))
		_wound(tf, tl, Vector3(0.18, 0.22, 0.36), Vector3(0, 20, -20))
		# cabeza: el manto, alto y algo echado hacia atrás, con manchas
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.38, -0.08), Vector3(0.4, 0.5, 0.4), skin, Vector3(-12, 0, 0), -1, 28))
		for q in [Vector3(-0.22, 0.62, 0.12), Vector3(0.18, 0.75, 0.0), Vector3(0.28, 0.4, 0.2), Vector3(-0.1, 0.82, -0.12)]:
			hf.append(_ellip(q, Vector3(0.07, 0.06, 0.03), skin_d, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), -1, 10))
		_eyes(h, hf, hl, Vector3(-0.15, 0.2, 0.32), Vector3(0.15, 0.2, 0.32), 0.1)
		# cejas de enfado y costura del manto
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.022, 0.18), Vector3(s * 0.15, 0.33, 0.33), THREAD, Vector3.ONE, Vector3(-15, 0, -s * 62), MeshKit.T_MATTE))
		for k in 5:
			hl.append(_part(MeshKit.box(Vector3(0.012, 0.08, 0.012)), Vector3(-0.05 + k * 0.0, 0.55 + k * 0.08, 0.31 - k * 0.04), THREAD, Vector3.ONE, Vector3(-20, 0, 90), MeshKit.T_MATTE))
		# mandíbula: pico abierto con dientes
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.08), Vector3(0.16, 0.07, 0.1), pale, Vector3.ZERO, -1, 16))
		jf.append(_ellip(Vector3(0, 0.02, 0.1), Vector3(0.12, 0.035, 0.07), Color("#5A0A1E"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		_teeth(jf, 0.03, 0.16, 0.2, 6, 0.08)
		# brazo: tentáculo que cuelga y se enrosca en la punta, con ventosas por delante
		var a2: Array = []
		var af: Array = []
		var segs: int = 7
		for k in segs:
			var u: float = float(k) / float(segs - 1)
			var p := Vector3(sin(u * 2.2) * 0.12 * u, -0.08 - u * 0.78, 0.04 + u * u * 0.12)
			var rr: float = lerpf(0.13, 0.05, u)
			a2.append(_ellip(p, Vector3(rr, 0.1, rr), skin, Vector3.ZERO, -1, 14))
			af.append(_ellip(p + Vector3(0, 0, rr * 0.9), Vector3(rr * 0.42, rr * 0.42, rr * 0.2), pale, Vector3.ZERO, -1, 10))
		af.append(_ellip(Vector3(0.1, -0.3, 0.05), Vector3(0.04, 0.05, 0.03), STUFF, Vector3.ZERO, -1, 10))
		# patas: tentáculos cortos abiertos hacia fuera
		var l: Array = []
		var lf: Array = []
		for k in 4:
			var u2: float = float(k) / 3.0
			var p2 := Vector3(0.08 + u2 * 0.28, -0.12 - u2 * 0.06, 0.08 + u2 * 0.12)
			l.append(_ellip(p2, Vector3(lerpf(0.11, 0.06, u2), 0.07, lerpf(0.11, 0.06, u2)), skin, Vector3.ZERO, -1, 12))
			lf.append(_ellip(p2 + Vector3(0, -0.06, 0), Vector3(0.04, 0.02, 0.04), pale, Vector3.ZERO, -1, 8))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, lf]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.22, 0.3, Vector3(0.36, 0.2, 0.12), 0.24, Vector3(0, 0.06, 0.28))


# ------------------------------------------------------------ dragón (montaña de cojines)

## Dragón de peluche zombi: verde con barriga de bandas, cuernos, crestas moradas, alitas de
## fieltro, hocico largo con dientes y garras blancas.
static func dragon_rig() -> Dictionary:
	var key: String = "dragon"
	if not MeshKit._toon_bear_cache.has(key):
		var skin := Color("#4FB85A")
		var skin_d := Color("#2E8A44")
		var belly := Color("#F4E2A0")
		var spike := Color("#9B5BE0")
		var wing := Color("#7FD0E8")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.28, 0), Vector3(0.42, 0.42, 0.36), skin, Vector3(8, 0, 0), -1, 28))
		t.append(_ellip(Vector3(0, 0.26, 0.18), Vector3(0.28, 0.34, 0.2), belly, Vector3(8, 0, 0), -1, 22))
		for k in 4:
			tl.append(_part(MeshKit.box(Vector3(0.36 - absf(k - 1.5) * 0.05, 0.014, 0.02)), Vector3(0, 0.1 + k * 0.11, 0.37 - absf(k - 1.5) * 0.02), Color("#C9B070"), Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_MATTE))
		# crestas por la espalda y cola que da la vuelta
		for k in 5:
			var y: float = 0.62 - k * 0.12
			t.append(MeshKit.cone(Vector3(0, y, -0.3 - k * 0.02), 0.07, 0.16, spike, Vector3(-60, 0, 0)))
		var tail_pts: Array = [Vector3(0, 0.12, -0.3), Vector3(0.2, 0.06, -0.52), Vector3(0.45, 0.06, -0.5), Vector3(0.6, 0.1, -0.3)]
		for k in tail_pts.size() - 1:
			t.append(MeshKit.limb(tail_pts[k], tail_pts[k + 1], lerpf(0.12, 0.06, float(k) / 3.0), skin))
		t.append(MeshKit.cone(Vector3(0.64, 0.12, -0.26), 0.07, 0.16, spike, Vector3(0, 0, -60)))
		# alitas de fieltro
		for s in [-1.0, 1.0]:
			t.append(_ellip(Vector3(s * 0.38, 0.55, -0.26), Vector3(0.26, 0.2, 0.03), wing, Vector3(0, s * 30, s * 25), -1, 14))
			tl.append(_part(MeshKit.capsule(0.02, 0.32), Vector3(s * 0.38, 0.55, -0.24), skin_d, Vector3.ONE, Vector3(0, s * 30, s * -40), MeshKit.T_MATTE))
		_wound(tf, tl, Vector3(-0.2, 0.36, 0.3), Vector3(0, -20, 15))
		# cabeza: hocico, cuernos, crestas
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.22, 0.0), Vector3(0.28, 0.26, 0.26), skin, Vector3.ZERO, -1, 24))
		h.append(_ellip(Vector3(0, 0.16, 0.24), Vector3(0.2, 0.13, 0.2), skin, Vector3.ZERO, -1, 20))
		for s in [-1.0, 1.0]:
			h.append(MeshKit.cone(Vector3(s * 0.15, 0.44, -0.04), 0.06, 0.22, BONE, Vector3(-25, 0, -s * 25), MeshKit.T_HARD))
			hf.append(_ellip(Vector3(s * 0.07, 0.22, 0.43), Vector3(0.025, 0.02, 0.01), INK2, Vector3.ZERO, MeshKit.T_MATTE, 8))
		for k in 3:
			h.append(MeshKit.cone(Vector3(0, 0.48 - k * 0.04, -0.1 - k * 0.1), 0.05, 0.12, spike, Vector3(-40 - k * 15, 0, 0)))
		_eyes(h, hf, hl, Vector3(-0.13, 0.32, 0.2), Vector3(0.13, 0.32, 0.2), 0.075)
		for s2 in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.02, 0.15), Vector3(s2 * 0.13, 0.42, 0.21), THREAD, Vector3.ONE, Vector3(-10, 0, -s2 * 60), MeshKit.T_MATTE))
		# mandíbula: la de abajo del hocico, con colmillos
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.14), Vector3(0.17, 0.06, 0.17), belly, Vector3.ZERO, -1, 16))
		jf.append(_ellip(Vector3(0, 0.02, 0.16), Vector3(0.13, 0.03, 0.12), Color("#C2264A"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		_teeth(jf, 0.03, 0.29, 0.22, 7, 0.09)
		# brazo con garras
		var a: Array = []
		var af: Array = []
		a.append(_part(MeshKit.capsule(0.1, 0.36), Vector3(0, -0.16, 0), skin))
		a.append(_part(MeshKit.capsule(0.09, 0.32), Vector3(0, -0.42, 0.02), skin))
		a.append(_ellip(Vector3(0, -0.62, 0.03), Vector3(0.12, 0.11, 0.12), skin, Vector3.ZERO, -1, 16))
		for k in 3:
			af.append(MeshKit.cone(Vector3(-0.06 + k * 0.06, -0.74, 0.07), 0.025, 0.12, BONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		af.append(_ellip(Vector3(0.09, -0.3, 0.08), Vector3(0.04, 0.05, 0.03), STUFF, Vector3.ZERO, -1, 10))
		var l: Array = []
		var lf: Array = []
		l.append(_part(MeshKit.capsule(0.13, 0.28), Vector3(0, -0.1, 0), skin))
		l.append(_ellip(Vector3(0, -0.22, 0.07), Vector3(0.13, 0.07, 0.17), skin, Vector3.ZERO, -1, 14))
		for k in 3:
			lf.append(MeshKit.cone(Vector3(-0.06 + k * 0.06, -0.24, 0.24), 0.022, 0.08, BONE, Vector3(90, 0, 0), MeshKit.T_HARD))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a, af], "leg": [l, lf]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.64, Vector3(0.4, 0.5, 0.04), 0.2, Vector3(0, 0.12, 0.12))


# ------------------------------------------------------------ topo (jardín)

## Topo minero de peluche zombi: terciopelo gris, hocico rosa enorme, garras de pala, casco de
## minero abollado con la lámpara encendida y terrones de tierra pegados.
static func topo_rig() -> Dictionary:
	var key: String = "topo"
	if not MeshKit._toon_bear_cache.has(key):
		var fur := Color("#5A5068")
		var fur_l := Color("#8A809A")
		var pink := Color("#FF9DB8")
		var dirt := Color("#6B4A2E")
		var helmet := Color("#FFC21A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.3, 0), Vector3(0.46, 0.46, 0.38), fur, Vector3(6, 0, 0), -1, 28))
		t.append(_ellip(Vector3(0, 0.26, 0.2), Vector3(0.3, 0.32, 0.18), fur_l, Vector3(6, 0, 0), -1, 22))
		for q in [Vector3(0.3, 0.12, 0.25), Vector3(-0.32, 0.45, 0.18), Vector3(0.1, 0.05, 0.34), Vector3(-0.15, 0.15, 0.33)]:
			tf.append(_ellip(q, Vector3(0.08, 0.06, 0.06), dirt, Vector3(20, 30, 0), MeshKit.T_MATTE, 10))
		_wound(tf, tl, Vector3(0.18, 0.38, 0.32), Vector3(0, 20, -15))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.18, 0.04), Vector3(0.3, 0.27, 0.28), fur, Vector3.ZERO, -1, 24))
		# hocico largo y rosa con la nariz en estrella
		h.append(_ellip(Vector3(0, 0.12, 0.3), Vector3(0.13, 0.11, 0.16), pink, Vector3(10, 0, 0), -1, 18))
		for k in 8:
			var a: float = TAU * float(k) / 8.0
			hf.append(_ellip(Vector3(cos(a) * 0.075, 0.13 + sin(a) * 0.065, 0.46), Vector3(0.03, 0.03, 0.045), pink.darkened(0.12), Vector3.ZERO, -1, 8))
		hf.append(_ellip(Vector3(0, 0.13, 0.47), Vector3(0.045, 0.04, 0.03), Color("#C2264A"), Vector3.ZERO, -1, 10))
		_eyes(h, hf, hl, Vector3(-0.12, 0.27, 0.25), Vector3(0.12, 0.27, 0.25), 0.05)
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.018, 0.12), Vector3(s * 0.12, 0.34, 0.25), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		# casco de minero abollado con lámpara
		h.append(_ellip(Vector3(0, 0.37, 0.0), Vector3(0.29, 0.17, 0.3), helmet, Vector3(-8, 0, 6), MeshKit.T_HARD, 22))
		h.append(_part(MeshKit.cylinder(0.33, 0.03, 22), Vector3(0, 0.3, 0.02), helmet.darkened(0.15), Vector3(1, 1, 1.05), Vector3(-8, 0, 6), MeshKit.T_HARD))
		hl.append(_part(MeshKit.cylinder(0.065, 0.07, 14), Vector3(0, 0.42, 0.26), Color("#5A5A66"), Vector3.ONE, Vector3(70, 0, 0), MeshKit.T_HARD))
		hf.append(_ellip(Vector3(0, 0.43, 0.3), Vector3(0.05, 0.05, 0.02), Color("#FFF3A0"), Vector3.ZERO, MeshKit.T_GLOW, 12))
		hl.append(_ellip(Vector3(0.18, 0.45, 0.12), Vector3(0.06, 0.04, 0.03), helmet.darkened(0.35), Vector3(0, 30, 0), MeshKit.T_MATTE, 10))
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.1), Vector3(0.14, 0.05, 0.1), fur_l, Vector3.ZERO, -1, 14))
		jf.append(_ellip(Vector3(0, 0.01, 0.12), Vector3(0.1, 0.025, 0.07), Color("#5A0A1E"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		# dos paletas grandes y torcidas
		for s in [-1.0, 1.0]:
			jf.append(_part(MeshKit.box(Vector3(0.05, 0.08, 0.025)), Vector3(s * 0.03, 0.06, 0.2), BONE, Vector3.ONE, Vector3(0, 0, s * 8), MeshKit.T_HARD))
		# brazos: garras de pala rosas con uñas largas
		var a2: Array = []
		var af: Array = []
		a2.append(_part(MeshKit.capsule(0.12, 0.38), Vector3(0, -0.16, 0), fur))
		a2.append(_part(MeshKit.capsule(0.11, 0.3), Vector3(0, -0.42, 0.02), fur))
		a2.append(_ellip(Vector3(0, -0.64, 0.05), Vector3(0.2, 0.16, 0.08), pink, Vector3(-10, 0, 0), -1, 18))
		for k in 5:
			af.append(MeshKit.cone(Vector3(-0.14 + k * 0.07, -0.8, 0.08), 0.03, 0.16, BONE, Vector3(180, 0, 0), MeshKit.T_HARD))
		af.append(_ellip(Vector3(0.08, -0.25, 0.1), Vector3(0.05, 0.04, 0.04), dirt, Vector3.ZERO, MeshKit.T_MATTE, 8))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.13, 0.26), Vector3(0, -0.1, 0), fur))
		l.append(_ellip(Vector3(0, -0.22, 0.08), Vector3(0.14, 0.06, 0.18), pink, Vector3.ZERO, -1, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.64, Vector3(0.44, 0.48, 0.04), 0.2, Vector3(0, 0.07, 0.24))


# ------------------------------------------------------------ marciano (espacio)

## Marciano de peluche zombi: cabeza verde enorme con tres ojos (botón, ojo que brilla y uno
## colgando de un hilo), antenas con bolas que brillan, boca ancha con dientes y traje espacial
## plateado roto con relleno.
static func marciano_rig() -> Dictionary:
	var key: String = "marciano"
	if not MeshKit._toon_bear_cache.has(key):
		var skin := Color("#8EE04E")
		var skin_d := Color("#4FA82E")
		var suit := Color("#C9D2E0")
		var suit_d := Color("#8A96AA")
		var accent := Color("#FF5FA8")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.27, 0), Vector3(0.38, 0.42, 0.32), suit, Vector3(5, 0, 0), -1, 26))
		t.append(_part(MeshKit.cylinder(0.24, 0.08, 20), Vector3(0, 0.62, 0.0), suit_d, Vector3(1.2, 1, 1), Vector3.ZERO, MeshKit.T_HARD))
		t.append(_part(MeshKit.box(Vector3(0.24, 0.18, 0.05)), Vector3(0, 0.34, 0.31), suit_d, Vector3.ONE, Vector3(-6, 0, 0), MeshKit.T_HARD))
		for k in 3:
			tf.append(_ellip(Vector3(-0.07 + k * 0.07, 0.36, 0.345), Vector3(0.025, 0.025, 0.012), [Color("#FF3B4E"), Color("#FFD23F"), Color("#3FE0FF")][k], Vector3.ZERO, MeshKit.T_GLOW, 8))
		tl.append(_part(MeshKit.box(Vector3(0.6, 0.05, 0.02)), Vector3(0, 0.12, 0.3), accent, Vector3.ONE, Vector3(-15, 0, 0), MeshKit.T_MATTE))
		_wound(tf, tl, Vector3(-0.18, 0.18, 0.28), Vector3(0, -20, 15))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.3, 0.0), Vector3(0.36, 0.34, 0.3), skin, Vector3.ZERO, -1, 26))
		h.append(_ellip(Vector3(0, 0.12, 0.08), Vector3(0.22, 0.16, 0.2), skin, Vector3.ZERO, -1, 18))
		for q in [Vector3(-0.22, 0.5, 0.12), Vector3(0.24, 0.42, 0.18), Vector3(0.05, 0.6, 0.05)]:
			hf.append(_ellip(q, Vector3(0.05, 0.04, 0.02), skin_d, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), -1, 10))
		# tres ojos: botón, el que brilla, y el de en medio colgando de un hilo
		_eyes(h, hf, hl, Vector3(-0.16, 0.32, 0.27), Vector3(0.16, 0.32, 0.27), 0.075)
		h.append(_ellip(Vector3(0, 0.43, 0.28), Vector3(0.06, 0.04, 0.02), Color("#2A1830"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		hl.append(_part(MeshKit.capsule(0.008, 0.12), Vector3(0.01, 0.37, 0.3), Color("#E8DCC0"), Vector3.ONE, Vector3(0, 0, 6), MeshKit.T_MATTE))
		h.append(_ellip(Vector3(0.015, 0.3, 0.31), Vector3(0.045, 0.045, 0.045), Color("#F4F0E6"), Vector3.ZERO, MeshKit.T_HARD, 12))
		hf.append(_ellip(Vector3(0.015, 0.29, 0.35), Vector3(0.02, 0.02, 0.01), INK2, Vector3.ZERO, MeshKit.T_HARD, 8))
		# antenas
		for s in [-1.0, 1.0]:
			h.append(MeshKit.limb(Vector3(s * 0.12, 0.58, 0.0), Vector3(s * 0.24, 0.86, -0.02), 0.025, skin_d))
			hf.append(_ellip(Vector3(s * 0.24, 0.9, -0.02), Vector3(0.06, 0.06, 0.06), Color("#FF5FA8"), Vector3.ZERO, MeshKit.T_GLOW, 12))
			hl.append(_part(MeshKit.capsule(0.02, 0.16), Vector3(s * 0.16, 0.43, 0.28), THREAD, Vector3.ONE, Vector3(-10, 0, -s * 55), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.1), Vector3(0.2, 0.06, 0.12), skin, Vector3.ZERO, -1, 16))
		jf.append(_ellip(Vector3(0, 0.02, 0.12), Vector3(0.16, 0.03, 0.08), Color("#3A0F52"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		_teeth(jf, 0.03, 0.19, 0.26, 7, 0.08)
		# brazo con mano de tres dedos (manga del traje y guante)
		var a2: Array = []
		var af: Array = []
		a2.append(_part(MeshKit.capsule(0.1, 0.36), Vector3(0, -0.16, 0), suit))
		a2.append(_part(MeshKit.cylinder(0.11, 0.06, 14), Vector3(0, -0.34, 0), accent, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		a2.append(_part(MeshKit.capsule(0.08, 0.28), Vector3(0, -0.48, 0.02), skin))
		a2.append(_ellip(Vector3(0, -0.66, 0.03), Vector3(0.1, 0.09, 0.08), skin, Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.05 + k * 0.05, -0.7, 0.04), Vector3(-0.08 + k * 0.08, -0.86, 0.08), 0.025, skin))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.12, 0.28), Vector3(0, -0.1, 0), suit))
		l.append(_ellip(Vector3(0, -0.22, 0.06), Vector3(0.13, 0.08, 0.17), suit_d, Vector3.ZERO, MeshKit.T_HARD, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.62, Vector3(0.4, 0.5, 0.02), 0.18, Vector3(0, 0.08, 0.16))


# ------------------------------------------------------------ hamburguesa (hamburguesería)

## Hamburguesa de peluche zombi (6 dic 2026, hamburguesería de los 60): la mascota del local
## echada a perder. El cuerpo es el pan de abajo con la carne, el queso que gotea y la lechuga;
## la cabeza es el pan de arriba con sésamo, un ojo de botón y otro que brilla; la boca, entre
## los dos panes, con dientes y lengua de kétchup. Brazos de fieltro con guantes blancos de
## dibujos animados y zapatillas rojas.
static func hamburguesa_rig() -> Dictionary:
	var key: String = "hamburguesa"
	if not MeshKit._toon_bear_cache.has(key):
		var bun := Color("#E9A24C")
		var bun_d := Color("#B8702C")
		var patty := Color("#6B3A22")
		var cheese := Color("#FFC531")
		var lettuce := Color("#7CCB4A")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.16, 0), Vector3(0.48, 0.22, 0.44), bun, Vector3.ZERO, -1, 26))
		t.append(_part(MeshKit.cylinder(0.5, 0.15, 26), Vector3(0, 0.4, 0), patty, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		t.append(_part(MeshKit.box(Vector3(0.86, 0.035, 0.86)), Vector3(0, 0.49, 0), cheese, Vector3.ONE, Vector3(0, 45, 0), MeshKit.T_HARD))
		for q in 4:
			var a: float = PI * 0.25 + q * PI * 0.5 + PI * 0.25
			tf.append(_ellip(Vector3(cos(a) * 0.58, 0.42, sin(a) * 0.58), Vector3(0.06, 0.1, 0.06), cheese, Vector3.ZERO, MeshKit.T_HARD, 10))
		t.append(_ellip(Vector3(0, 0.54, 0), Vector3(0.54, 0.045, 0.52), lettuce, Vector3.ZERO, -1, 22))
		for q in 10:
			var a2: float = q * TAU / 10.0
			tf.append(_ellip(Vector3(cos(a2) * 0.52, 0.52, sin(a2) * 0.5), Vector3(0.12, 0.04, 0.09), lettuce.darkened(0.1 * (q % 2)), Vector3(0, -rad_to_deg(a2), 18), -1, 8))
		# costura del pan y herida con el relleno saliendo
		for k in 6:
			tl.append(_part(MeshKit.box(Vector3(0.09, 0.014, 0.02)), Vector3(-0.3 + k * 0.12, 0.2, 0.43), THREAD, Vector3.ONE, Vector3(0, 0, 25 if k % 2 == 0 else -25), MeshKit.T_MATTE))
		_wound(tf, tl, Vector3(0.24, 0.12, 0.36), Vector3(0, 30, 10))
		# cabeza: el pan de arriba con sésamo, rodaja de tomate debajo
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.18, 0), Vector3(0.52, 0.38, 0.48), bun, Vector3.ZERO, -1, 28))
		h.append(_part(MeshKit.cylinder(0.47, 0.06, 24), Vector3(0, -0.02, 0), Color("#E8343E"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for q in 14:
			var a3: float = q * 2.39996
			var rr: float = 0.1 + 0.3 * sqrt(float(q) / 14.0)
			var yy: float = 0.18 + 0.38 * sqrt(maxf(0.0, 1.0 - (rr / 0.5) * (rr / 0.5)))
			if sin(a3) * rr > 0.15 and absf(cos(a3) * rr) < 0.3:
				continue   # sin semillas sobre los ojos
			hf.append(_ellip(Vector3(cos(a3) * rr, yy, -absf(sin(a3)) * rr * 0.6 + sin(a3) * rr * 0.4), Vector3(0.035, 0.018, 0.055), Color("#FFF4D8"), Vector3(0, rad_to_deg(a3), 0), MeshKit.T_HARD, 8))
		for q in [Vector3(-0.32, 0.36, 0.18), Vector3(0.3, 0.42, -0.1)]:
			hf.append(_ellip(q, Vector3(0.06, 0.04, 0.025), bun_d, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), -1, 10))
		_eyes(h, hf, hl, Vector3(-0.17, 0.26, 0.42), Vector3(0.17, 0.26, 0.42), 0.09)
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.022, 0.17), Vector3(s * 0.17, 0.39, 0.43), THREAD, Vector3.ONE, Vector3(-15, 0, -s * 62), MeshKit.T_MATTE))
		# boca: labio de lechuga, boca oscura, dientes y lengua de kétchup
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.03, 0.02), Vector3(0.3, 0.05, 0.1), lettuce, Vector3.ZERO, -1, 16))
		jf.append(_ellip(Vector3(0, 0.0, 0.05), Vector3(0.25, 0.035, 0.07), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		jf.append(_ellip(Vector3(0.04, 0.01, 0.08), Vector3(0.1, 0.02, 0.06), Color("#E8263E"), Vector3.ZERO, MeshKit.T_HARD, 10))
		_teeth(jf, 0.02, 0.1, 0.38, 7, 0.09)
		# brazo de fieltro con guante blanco de cuatro dedos
		var a4: Array = []
		var af: Array = []
		a4.append(_part(MeshKit.capsule(0.075, 0.46), Vector3(0, -0.22, 0), bun_d))
		a4.append(_ellip(Vector3(0, -0.5, 0.02), Vector3(0.1, 0.06, 0.1), Color("#FFFFFF"), Vector3.ZERO, -1, 12))
		a4.append(_ellip(Vector3(0, -0.62, 0.03), Vector3(0.12, 0.1, 0.09), Color("#FFFFFF"), Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.68, 0.05), Vector3(-0.08 + k * 0.08, -0.82, 0.08), 0.03, Color("#FFFFFF")))
		af.append(MeshKit.limb(Vector3(0.1, -0.6, 0.06), Vector3(0.16, -0.66, 0.1), 0.03, Color("#FFFFFF")))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.08, 0.26), Vector3(0, -0.1, 0), bun_d))
		l.append(_ellip(Vector3(0, -0.22, 0.07), Vector3(0.12, 0.08, 0.18), Color("#E8263E"), Vector3.ZERO, MeshKit.T_HARD, 14))
		l.append(_ellip(Vector3(0, -0.28, 0.07), Vector3(0.125, 0.03, 0.185), Color("#FFFFFF"), Vector3.ZERO, MeshKit.T_HARD, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a4, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.6, Vector3(0.5, 0.36, 0.02), 0.2, Vector3(0, -0.01, 0.4))


# ------------------------------------------------------------ momia (hospital)

## Momia de peluche zombi (6 dic 2026, hospital): un osito envuelto en vendas sucias, con tiras
## sueltas, una tirita en la frente, un ojo de botón y otro que brilla asomando entre las vendas,
## y una jeringa clavada en el hombro.
static func momia_rig() -> Dictionary:
	var key: String = "momia"
	if not MeshKit._toon_bear_cache.has(key):
		var band := Color("#E8E0CC")
		var band_d := Color("#C9BC9C")
		var stain := Color("#A8884E")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.3, 0), Vector3(0.44, 0.48, 0.36), band, Vector3.ZERO, -1, 26))
		# vueltas de venda (anillos aplastados algo inclinados)
		for k in 7:
			var y: float = -0.05 + k * 0.11
			var rr: float = 0.44 * sqrt(maxf(0.05, 1.0 - pow((y - 0.3) / 0.5, 2)))
			tf.append(_ellip(Vector3(0, y, 0.0), Vector3(rr + 0.025, 0.035, rr * 0.82 + 0.025), band_d if k % 2 else band, Vector3(0, 0, -12 + (k % 3) * 10), -1, 20))
		for q in [Vector3(0.22, 0.15, 0.3), Vector3(-0.25, 0.45, 0.26), Vector3(0.05, 0.55, 0.33)]:
			tl.append(_ellip(q, Vector3(0.08, 0.06, 0.02), stain, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.T_MATTE, 10))
		# tiras sueltas que cuelgan
		tf.append(_part(MeshKit.box(Vector3(0.1, 0.5, 0.02)), Vector3(0.3, -0.05, 0.22), band, Vector3.ONE, Vector3(10, 30, 12)))
		tf.append(_part(MeshKit.box(Vector3(0.09, 0.42, 0.02)), Vector3(-0.2, 0.0, -0.3), band_d, Vector3.ONE, Vector3(-8, 0, -10)))
		_wound(tf, tl, Vector3(-0.15, 0.25, 0.33), Vector3(0, -20, 10))
		# jeringa clavada en el hombro
		tl.append(_part(MeshKit.cylinder(0.05, 0.3, 10), Vector3(0.32, 0.72, -0.05), Color("#DDF2FF"), Vector3.ONE, Vector3(0, 0, -40), MeshKit.T_HARD))
		tl.append(_part(MeshKit.cylinder(0.04, 0.18, 8), Vector3(0.3, 0.72, -0.05), Color("#B6FF3B"), Vector3.ONE, Vector3(0, 0, -40), MeshKit.T_GLOW))
		tl.append(_part(MeshKit.cylinder(0.008, 0.16, 6), Vector3(0.23, 0.65, -0.05), Color("#DCE3EC"), Vector3.ONE, Vector3(0, 0, -40), MeshKit.T_HARD))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.2, 0), Vector3(0.32, 0.29, 0.29), band, Vector3.ZERO, -1, 24))
		for s in [-1.0, 1.0]:
			h.append(_ellip(Vector3(s * 0.23, 0.44, 0), Vector3(0.1, 0.1, 0.06), band, Vector3.ZERO, -1, 14))
			hf.append(_ellip(Vector3(s * 0.23, 0.44, 0.04), Vector3(0.05, 0.05, 0.03), band_d, Vector3.ZERO, -1, 10))
		for k in 5:
			hf.append(_ellip(Vector3(0, 0.04 + k * 0.08, 0), Vector3(0.33 - absf(k - 2) * 0.03, 0.025, 0.3 - absf(k - 2) * 0.03), band_d if k % 2 else band, Vector3(0, 0, -15 + k * 8), -1, 18))
		# hueco oscuro de los ojos entre las vendas
		hl.append(_ellip(Vector3(0, 0.25, 0.24), Vector3(0.24, 0.07, 0.06), Color("#2A1A22"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		_eyes(h, hf, hl, Vector3(-0.11, 0.25, 0.26), Vector3(0.11, 0.25, 0.26), 0.06)
		# tirita en la frente
		hl.append(_part(MeshKit.box(Vector3(0.2, 0.06, 0.02)), Vector3(0.1, 0.4, 0.27), Color("#F2C49A"), Vector3.ONE, Vector3(-20, 0, 25), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.1), Vector3(0.18, 0.06, 0.12), band, Vector3.ZERO, -1, 14))
		jf.append(_ellip(Vector3(0, 0.02, 0.14), Vector3(0.13, 0.03, 0.08), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		_teeth(jf, 0.02, 0.2, 0.2, 5, 0.07)
		var a2: Array = []
		var af: Array = []
		a2.append(_part(MeshKit.capsule(0.1, 0.6), Vector3(0, -0.28, 0), band))
		for k in 4:
			af.append(_ellip(Vector3(0, -0.1 - k * 0.13, 0), Vector3(0.115, 0.03, 0.115), band_d, Vector3(0, 0, 15 - k * 10), -1, 12))
		a2.append(_ellip(Vector3(0, -0.62, 0.02), Vector3(0.12, 0.1, 0.09), band, Vector3.ZERO, -1, 14))
		af.append(_part(MeshKit.box(Vector3(0.07, 0.4, 0.015)), Vector3(0.06, -0.8, 0.04), band, Vector3.ONE, Vector3(0, 0, 12)))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.12, 0.28), Vector3(0, -0.1, 0), band))
		l.append(_ellip(Vector3(0, -0.22, 0.06), Vector3(0.13, 0.07, 0.17), band_d, Vector3.ZERO, -1, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.7, Vector3(0.44, 0.52, 0.0), 0.2, Vector3(0, 0.05, 0.18))


# ------------------------------------------------------------ libro (librería)

## Libro monstruo zombi (6 dic 2026, librería): un tomo gordo de tapas de piel con cantoneras
## doradas; la cabeza es la tapa de arriba, con un ojo de botón y otro que brilla, y la boca son las
## hojas, con dientes de papel y una cinta de marcapáginas por lengua. Brazos y piernas de fieltro.
static func libro_rig() -> Dictionary:
	var key: String = "libro"
	if not MeshKit._toon_bear_cache.has(key):
		var cover := Color("#8E1E2A")
		var cover_d := Color("#5E121C")
		var pages := Color("#F2E6C8")
		var gold := Color("#E2B44C")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_part(MeshKit.box(Vector3(0.9, 0.78, 0.4)), Vector3(0, 0.32, 0), cover, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tf.append(_part(MeshKit.box(Vector3(0.84, 0.72, 0.36)), Vector3(0.04, 0.32, 0.03), pages, Vector3(1, 1, 1.02), Vector3.ZERO, MeshKit.T_MATTE))
		tf.append(_part(MeshKit.box(Vector3(0.9, 0.78, 0.04)), Vector3(0, 0.32, 0.2), cover, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for sx in [-1.0, 1.0]:
			tl.append(_part(MeshKit.box(Vector3(0.14, 0.14, 0.05)), Vector3(sx * 0.39, -0.02, 0.21), gold, Vector3.ONE, Vector3(0, 0, 45), MeshKit.T_HARD))
		for k in 3:
			tl.append(_part(MeshKit.box(Vector3(0.5, 0.03, 0.02)), Vector3(0, 0.15 + k * 0.08, 0.225), gold, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		# lomo con nervios dorados (a un lado)
		tf.append(_part(MeshKit.cylinder(0.2, 0.78, 14), Vector3(-0.45, 0.32, 0), cover_d, Vector3(0.5, 1, 1), Vector3.ZERO, MeshKit.T_HARD))
		_wound(tf, tl, Vector3(0.18, 0.38, 0.23), Vector3(0, 0, -10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# cabeza: la tapa de arriba con hojas debajo, algo abierta
		h.append(_part(MeshKit.box(Vector3(0.94, 0.08, 0.6)), Vector3(0, 0.12, 0.08), cover, Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_HARD))
		hf.append(_part(MeshKit.box(Vector3(0.88, 0.12, 0.55)), Vector3(0.02, 0.04, 0.08), pages, Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_MATTE))
		hl.append(_part(MeshKit.box(Vector3(0.3, 0.02, 0.18)), Vector3(0, 0.17, 0.0), gold, Vector3.ONE, Vector3(-8, 0, 0), MeshKit.T_HARD))
		# dientes de papel en el borde de las hojas de arriba
		for k in 7:
			hf.append(MeshKit.cone(Vector3(-0.36 + k * 0.12, -0.03, 0.34), 0.035, 0.1, Color("#FFF8E8"), Vector3(180, 0, 0), MeshKit.T_HARD))
		# ojos sobre la tapa (asomando por arriba)
		for s in [-1.0, 1.0]:
			h.append(_ellip(Vector3(s * 0.18, 0.24, 0.24), Vector3(0.11, 0.1, 0.08), cover, Vector3.ZERO, -1, 14))
		_eyes(h, hf, hl, Vector3(-0.18, 0.27, 0.3), Vector3(0.18, 0.27, 0.3), 0.07)
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.02, 0.14), Vector3(s * 0.18, 0.38, 0.3), Color("#2A1A22"), Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_part(MeshKit.box(Vector3(0.86, 0.1, 0.42)), Vector3(0, -0.02, 0.08), pages, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		jf.append(_part(MeshKit.box(Vector3(0.7, 0.04, 0.3)), Vector3(0, 0.035, 0.1), Color("#4A0A14"), Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		_teeth(jf, 0.03, 0.27, 0.72, 7, 0.1)
		# cinta del marcapáginas colgando como una lengua
		jf.append(_part(MeshKit.box(Vector3(0.07, 0.02, 0.36)), Vector3(0.05, 0.0, 0.38), Color("#C8203A"), Vector3.ONE, Vector3(30, 0, 0), MeshKit.T_MATTE))
		var a2: Array = []
		var af: Array = []
		a2.append(_part(MeshKit.capsule(0.07, 0.48), Vector3(0, -0.22, 0), cover_d))
		a2.append(_ellip(Vector3(0, -0.52, 0.02), Vector3(0.1, 0.06, 0.1), Color("#FFFFFF"), Vector3.ZERO, -1, 12))
		a2.append(_ellip(Vector3(0, -0.63, 0.03), Vector3(0.12, 0.1, 0.09), Color("#FFFFFF"), Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.69, 0.05), Vector3(-0.08 + k * 0.08, -0.83, 0.08), 0.03, Color("#FFFFFF")))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.08, 0.26), Vector3(0, -0.1, 0), cover_d))
		l.append(_ellip(Vector3(0, -0.22, 0.07), Vector3(0.12, 0.08, 0.18), Color("#2A1A22"), Vector3.ZERO, MeshKit.T_HARD, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.74, Vector3(0.52, 0.5, 0.0), 0.22, Vector3(0, 0.0, 0.0))


# ------------------------------------------------------------ palomitas (cine)

## Cubo de palomitas zombi (6 dic 2026, cine): cubo de cartón a rayas rojas y blancas, rebosante;
## la cabeza es el montón de palomitas con un ojo de botón y otro que brilla, boca con dientes de
## palomita y mantequilla que gotea. Brazos de fieltro rojo con guantes blancos.
static func palomitas_rig() -> Dictionary:
	var key: String = "palomitas"
	if not MeshKit._toon_bear_cache.has(key):
		var red := Color("#E2242F")
		var white := Color("#F8F4EC")
		var corn := Color("#FFF1C8")
		var butter := Color("#FFC531")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_part(MeshKit.cylinder(0.42, 0.85, 24, 0.5), Vector3(0, 0.33, 0), white, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		for q in 8:
			var a: float = q * TAU / 8.0
			tf.append(_part(MeshKit.box(Vector3(0.17, 0.86, 0.03)), Vector3(cos(a) * 0.455, 0.33, sin(a) * 0.455), red, Vector3.ONE, Vector3(sin(a) * 2.7, -rad_to_deg(a) + 90, -cos(a) * 2.7), MeshKit.T_MATTE))
		tf.append(_part(MeshKit.cylinder(0.53, 0.06, 24), Vector3(0, 0.76, 0), white, Vector3.ONE, Vector3.ZERO, MeshKit.T_MATTE))
		# chorretones de mantequilla por el cubo
		for q in [Vector3(0.25, 0.6, 0.38), Vector3(-0.3, 0.55, 0.33), Vector3(0.0, 0.62, 0.47)]:
			tl.append(_ellip(q, Vector3(0.05, 0.12, 0.03), butter, Vector3(0, rad_to_deg(atan2(q.x, q.z)), 0), MeshKit.T_HARD, 10))
		_wound(tf, tl, Vector3(-0.12, 0.25, 0.44), Vector3(0, -10, 5))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		h.append(_ellip(Vector3(0, 0.14, 0), Vector3(0.5, 0.3, 0.48), corn, Vector3.ZERO, -1, 22))
		var rng := RandomNumberGenerator.new()
		rng.seed = 13
		for q in 26:
			var a2: float = rng.randf() * TAU
			var up: float = rng.randf_range(0.1, 1.0)
			var p := Vector3(cos(a2) * 0.48 * sqrt(1.0 - up * up * 0.7), 0.14 + up * 0.3, sin(a2) * 0.46 * sqrt(1.0 - up * up * 0.7))
			if p.z > 0.2 and absf(p.x) < 0.3 and p.y < 0.36:
				continue   # sin palomitas sobre la cara
			hf.append(_ellip(p, Vector3.ONE * rng.randf_range(0.08, 0.12), corn.darkened(rng.randf() * 0.08), Vector3(rng.randf() * 90, rng.randf() * 90, 0), -1, 9))
		_eyes(h, hf, hl, Vector3(-0.14, 0.24, 0.4), Vector3(0.14, 0.24, 0.4), 0.075)
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.02, 0.15), Vector3(s * 0.14, 0.36, 0.42), Color("#2A1A22"), Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		hl.append(_ellip(Vector3(0.28, 0.4, 0.3), Vector3(0.06, 0.03, 0.04), butter, Vector3.ZERO, MeshKit.T_HARD, 8))
		var j: Array = []
		var jf: Array = []
		j.append(_ellip(Vector3(0, -0.02, 0.18), Vector3(0.24, 0.06, 0.12), corn, Vector3.ZERO, -1, 14))
		jf.append(_ellip(Vector3(0, 0.01, 0.22), Vector3(0.2, 0.035, 0.08), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 12))
		_teeth(jf, 0.02, 0.28, 0.32, 6, 0.09)
		jf.append(_ellip(Vector3(0.1, -0.06, 0.28), Vector3(0.03, 0.08, 0.03), butter, Vector3.ZERO, MeshKit.T_HARD, 8))
		var a3: Array = []
		var af: Array = []
		a3.append(_part(MeshKit.capsule(0.075, 0.46), Vector3(0, -0.22, 0), red))
		a3.append(_ellip(Vector3(0, -0.5, 0.02), Vector3(0.1, 0.06, 0.1), Color("#FFFFFF"), Vector3.ZERO, -1, 12))
		a3.append(_ellip(Vector3(0, -0.62, 0.03), Vector3(0.12, 0.1, 0.09), Color("#FFFFFF"), Vector3.ZERO, -1, 14))
		for k in 3:
			af.append(MeshKit.limb(Vector3(-0.06 + k * 0.06, -0.68, 0.05), Vector3(-0.08 + k * 0.08, -0.82, 0.08), 0.03, Color("#FFFFFF")))
		af.append(_ellip(Vector3(0.12, -0.6, 0.06), Vector3(0.06, 0.06, 0.06), corn, Vector3.ZERO, -1, 8))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.08, 0.26), Vector3(0, -0.1, 0), red))
		l.append(_ellip(Vector3(0, -0.22, 0.07), Vector3(0.12, 0.08, 0.18), Color("#2A1A22"), Vector3.ZERO, MeshKit.T_HARD, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a3, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.8, Vector3(0.5, 0.5, 0.0), 0.2, Vector3(0, 0.02, 0.1))


# ------------------------------------------------------------ grapadora (despacho)

## Grapadora zombi (6 dic 2026, despacho): cuerpo de plástico rojo con la placa cromada; la cabeza
## es el brazo de la grapadora, que se abre como una boca de cocodrilo con una fila de grapas por
## dientes. Ojo de botón y ojo que brilla encima, patas de goma y brazos de clip.
static func grapadora_rig() -> Dictionary:
	var key: String = "grapadora"
	if not MeshKit._toon_bear_cache.has(key):
		var red := Color("#C81E36")
		var dark := Color("#2E3038")
		var chrome := Color("#DCE3EC")
		var t: Array = []
		var tf: Array = []
		var tl: Array = []
		t.append(_ellip(Vector3(0, 0.3, 0), Vector3(0.4, 0.44, 0.34), red, Vector3.ZERO, MeshKit.T_HARD, 24))
		tf.append(_ellip(Vector3(0, 0.26, 0.2), Vector3(0.26, 0.3, 0.16), chrome, Vector3.ZERO, MeshKit.T_HARD, 18))
		for k in 4:
			tl.append(_part(MeshKit.box(Vector3(0.3, 0.02, 0.02)), Vector3(0, 0.12 + k * 0.08, 0.35), Color("#8A8E9A"), Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		tl.append(_part(MeshKit.box(Vector3(0.22, 0.1, 0.02)), Vector3(0.1, 0.55, 0.3), Color("#FFE84A"), Vector3.ONE, Vector3(0, 0, -12), MeshKit.T_MATTE))   # pósit pegado
		_wound(tf, tl, Vector3(-0.2, 0.42, 0.26), Vector3(0, -25, 10))
		var h: Array = []
		var hf: Array = []
		var hl: Array = []
		# brazo de arriba: largo hacia delante, con la tapa cromada
		h.append(_part(MeshKit.box(Vector3(0.44, 0.2, 0.86)), Vector3(0, 0.1, 0.22), red, Vector3.ONE, Vector3(-6, 0, 0), MeshKit.T_HARD))
		hf.append(_part(MeshKit.box(Vector3(0.36, 0.06, 0.7)), Vector3(0, 0.22, 0.24), chrome, Vector3.ONE, Vector3(-6, 0, 0), MeshKit.T_HARD))
		hf.append(_part(MeshKit.cylinder(0.12, 0.5, 14), Vector3(0, 0.08, -0.18), dark, Vector3.ONE, Vector3(0, 0, 90), MeshKit.T_HARD))
		# grapas en fila por dientes (de arriba)
		for k in 6:
			hf.append(_part(MeshKit.box(Vector3(0.035, 0.09, 0.02)), Vector3(-0.15 + k * 0.06, -0.03, 0.6), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for s in [-1.0, 1.0]:
			h.append(_ellip(Vector3(s * 0.13, 0.3, 0.32), Vector3(0.09, 0.09, 0.07), red, Vector3.ZERO, -1, 14))
		_eyes(h, hf, hl, Vector3(-0.13, 0.33, 0.37), Vector3(0.13, 0.33, 0.37), 0.065)
		for s in [-1.0, 1.0]:
			hl.append(_part(MeshKit.capsule(0.02, 0.14), Vector3(s * 0.13, 0.44, 0.37), Color("#2A1A22"), Vector3.ONE, Vector3(-10, 0, -s * 60), MeshKit.T_MATTE))
		var j: Array = []
		var jf: Array = []
		j.append(_part(MeshKit.box(Vector3(0.42, 0.08, 0.72)), Vector3(0, -0.04, 0.18), dark, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_part(MeshKit.box(Vector3(0.3, 0.03, 0.5)), Vector3(0, 0.01, 0.22), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		for k in 5:
			jf.append(_part(MeshKit.box(Vector3(0.035, 0.08, 0.02)), Vector3(-0.12 + k * 0.06, 0.05, 0.52), chrome, Vector3.ONE, Vector3.ZERO, MeshKit.T_HARD))
		jf.append(_ellip(Vector3(0, 0.03, 0.3), Vector3(0.12, 0.02, 0.15), Color("#4A0A14"), Vector3.ZERO, MeshKit.T_MATTE, 10))
		# brazos de clip metálico doblado con pinza al final
		var a2: Array = []
		var af: Array = []
		a2.append(MeshKit.limb(Vector3(0, 0, 0), Vector3(0, -0.5, 0.02), 0.04, chrome, MeshKit.T_HARD))
		a2.append(MeshKit.limb(Vector3(0.06, -0.05, 0), Vector3(0.06, -0.45, 0.02), 0.035, chrome, MeshKit.T_HARD))
		a2.append(_ellip(Vector3(0.03, -0.55, 0.02), Vector3(0.1, 0.08, 0.08), red, Vector3.ZERO, MeshKit.T_HARD, 12))
		for s in [-1.0, 1.0]:
			af.append(MeshKit.cone(Vector3(0.03 + s * 0.05, -0.7, 0.03), 0.035, 0.18, chrome, Vector3(180, 0, s * 10), MeshKit.T_HARD))
		var l: Array = []
		l.append(_part(MeshKit.capsule(0.09, 0.26), Vector3(0, -0.1, 0), dark))
		l.append(_ellip(Vector3(0, -0.24, 0.06), Vector3(0.13, 0.06, 0.18), Color("#22242C"), Vector3.ZERO, MeshKit.T_MATTE, 14))
		_pack(key, {"torso": [t, tf, tl], "head": [h, hf, hl], "jaw": [j, jf], "arm": [a2, af], "leg": [l, []]})
	return MeshKit._rig_from(MeshKit._toon_bear_cache[key], 0.3, 0.72, Vector3(0.44, 0.5, 0.0), 0.2, Vector3(0, -0.02, 0.0))
