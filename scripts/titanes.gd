class_name Titanes
## Titanes (6 dic, Pablo: «un enemigo épico gigantesco que acongoje mientras se acerca y todo
## tiembla bajo su paso»): juguetes zombis del tamaño de un edificio que cierran las misiones
## múltiplos de 5, por turno. Mismo estilo que el resto (piezas + shaders/toon.gdshader con
## contorno), con una silueta que se reconoce desde el otro extremo del rincón.
## La raíz está en los pies, que se apoyan a los lados de la regla; cada muñeco mira hacia +Z.
##
## Cada rig devuelve las claves de siempre (root, hip, neck, jaw, arms, legs, meshes, toon) y además:
##   "hand": marcador en la mano (o en el morro del dinosaurio) con el que se apunta el golpe;
##   "throw": marcador donde se sujeta lo que lanza; "tail": nodos de la cola (dinosaurio);
##   "foot_y": altura de la cadera sobre el suelo (en unidades del muñeco).

const M := preload("res://scripts/mesh_kit.gd")

static var _cache: Dictionary = {}

## Turno de titanes: el de la misión 5 es el oso, el de la 10 el dinosaurio, luego otra vez...
const TURNO := ["oso", "rex"]
## scale: veces el muñeco; dist: a cuántos metros del pelotón se planta; chest: altura del pecho
## (en unidades del muñeco); leg: largo de la pierna; stride: zancada.
## height y face_z encuadran la cabeza y dejan espacio para la boca al rugir.
const INFO := {
	"oso": {"name": "OSO TITÁN", "scale": 54.0, "dist": 43.0, "chest": 0.62, "leg": 0.3, "stride": 0.34,
		"height": 1.16, "face_z": 0.20},
	"rex": {"name": "REX DE GOMA", "scale": 31.5, "dist": 49.0, "chest": 1.05, "leg": 0.92, "stride": 0.60,
		"height": 2.12, "face_z": 0.80},
}


static func rig(kind: String) -> Dictionary:
	match kind:
		"rex":
			return rex_rig()
		_:
			if MeshKit.ia_has("oso"):
				return oso_ia_rig()
			return oso_rig()


## Oso titán con el modelo de IA del oso jefe (peluche «de trapo» realista). Mismo esqueleto que el
## jefe (huesos: 1 cabeza, 2 boca, 5-6 brazos, 7-8 piernas); se le añaden ojos verdes que brillan
## (en el hueso de la cabeza) y un material propio algo más oscuro para que no parezca el jefe.
static func oso_ia_rig() -> Dictionary:
	var r: Dictionary = MeshKit.ia_rig("oso")
	var body: MeshInstance3D = r["meshes"][0]
	var base_mat: Material = body.mesh.surface_get_material(0)
	if base_mat is ShaderMaterial:
		var mat: ShaderMaterial = (base_mat as ShaderMaterial).duplicate()
		mat.set_shader_parameter("brillo", 0.78)
		mat.set_shader_parameter("saturacion", 0.88)
		mat.set_shader_parameter("propia", 0.11)
		body.material_override = mat
	body.extra_cull_margin = 2.0
	var head_at: BoneAttachment3D = r["head_at"]
	var eye := MeshInstance3D.new()
	eye.mesh = MeshKit.sphere(0.026, 14, 8)
	eye.material_override = MeshKit.glow_mat(Color("#ACFC48"), 2.0)
	eye.position = (r["eyes"][1] as Vector3) + Vector3(0, -0.022, 0.014)
	eye.scale = Vector3(1.0, 0.53, 0.7)
	eye.rotation.z = 0.20
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_at.add_child(eye)
	r["ia_titan"] = true
	return r


# ------------------------------------------------------------------ utilidades

static func _pin(out: Array, base: Vector3, dir: Vector3, ln: float, head: Color) -> void:
	# alfiler o aguja clavada: varilla metálica que sale de la tela con una bola de color
	var tip: Vector3 = base + dir.normalized() * ln
	out.append(M.limb(base - dir.normalized() * 0.02, tip, 0.008, Color("#C9CED8"), M.T_HARD))
	out.append(M.ellip(tip, Vector3.ONE * 0.034, head, Vector3.ZERO, M.T_HARD, 12))


static func _spike(out: Array, base: Vector3, dir: Vector3, r: float, h: float, col: Color) -> void:
	var y: Vector3 = dir.normalized()
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	out.append({"mesh": M.cylinder(r, h, 10, 0.0), "xf": Transform3D(Basis(x, y, z), base + y * h * 0.5), "color": col, "kind": M.T_HARD})


static func _safety_pin(out: Array, p: Vector3, n: Vector3, ln: float) -> void:
	# imperdible enorme atravesando la tela
	var t: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var a: Vector3 = p - t * ln * 0.5
	var b: Vector3 = p + t * ln * 0.5
	var steel := Color("#D8DCE4")
	out.append(M.limb(a + n * 0.01, b + n * 0.01, 0.009, steel, M.T_HARD))
	out.append(M.limb(a + n * 0.05, b + n * 0.05 - t * 0.04, 0.009, steel, M.T_HARD))
	out.append(M.ellip(b + n * 0.03, Vector3(0.02, 0.035, 0.02), steel, Vector3.ZERO, M.T_HARD, 10))
	out.append(M.ellip(a + n * 0.03, Vector3(0.03, 0.03, 0.025), Color("#E8B23A"), Vector3.ZERO, M.T_HARD, 10))


static func _chain(out: Array, from: Vector3, dir: Vector3, n: int, link: float, col: Color) -> void:
	# cadena de eslabones alternos (toros) colgando en la dirección dir
	var d: Vector3 = dir.normalized()
	for k in n:
		var tm := TorusMesh.new()
		tm.inner_radius = link * 0.55
		tm.outer_radius = link
		tm.rings = 14
		tm.ring_segments = 8
		var c: Vector3 = from + d * (link * 1.55 * k)
		var up: Vector3 = d
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		var fwd: Vector3 = side.cross(up)
		var bs := Basis(side, up, fwd)
		# el toro está en el plano XZ: se pone de canto y cada eslabón gira 90° respecto al anterior
		bs = bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.0)
		if k % 2 == 1:
			bs = Basis(up, PI * 0.5) * bs
		out.append({"mesh": tm, "xf": Transform3D(bs.scaled(Vector3(1.0, 1.0, 1.0)), c), "color": col, "kind": M.T_HARD})


static func _assemble(m: Dictionary, hip_y: float, neck_pos: Vector3, jaw_pos: Vector3, sh: Vector3, leg_x: float) -> Dictionary:
	var root := Node3D.new()
	var hip := Node3D.new()
	hip.position = Vector3(0, hip_y, 0)
	root.add_child(hip)
	var meshes: Array = []
	var torso := MeshInstance3D.new()
	torso.mesh = m["torso"]
	hip.add_child(torso)
	meshes.append(torso)
	var neck := Node3D.new()
	neck.position = neck_pos
	hip.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = m["head"]
	neck.add_child(head)
	meshes.append(head)
	var jaw := Node3D.new()
	jaw.position = jaw_pos
	neck.add_child(jaw)
	var jm := MeshInstance3D.new()
	jm.mesh = m["jaw"]
	jaw.add_child(jm)
	meshes.append(jm)
	var arms: Array = []
	for s in [-1, 1]:
		var shn := Node3D.new()
		shn.position = Vector3(sh.x * s, sh.y, sh.z)
		hip.add_child(shn)
		var a := MeshInstance3D.new()
		a.mesh = m["arm_r"] if s > 0 and m.has("arm_r") else m["arm"]
		a.scale = Vector3(-1 if s < 0 else 1, 1, 1)
		shn.add_child(a)
		meshes.append(a)
		arms.append(shn)
	var legs: Array = []
	for s in [-1, 1]:
		var lp := Node3D.new()
		lp.position = Vector3(leg_x * s, 0.0, 0.0)
		hip.add_child(lp)
		var l := MeshInstance3D.new()
		l.mesh = m["leg"]
		l.scale = Vector3(-1 if s < 0 else 1, 1, 1)
		lp.add_child(l)
		meshes.append(l)
		legs.append(lp)
	for mi in meshes:
		(mi as MeshInstance3D).extra_cull_margin = 4.0
	return {"root": root, "hip": hip, "neck": neck, "jaw": jaw, "arms": arms, "legs": legs, "meshes": meshes,
		"torso": torso, "toon": true, "foot_y": hip_y}


# ------------------------------------------------------------------ OSO TITÁN

## Oso de peluche zombi colosal: lomo de gorila y cabeza pequeña para que se lea enorme, pelo
## pardo y sucio, collar de pinchos, una cadena rota en la muñeca, alfileres e imperdibles
## clavados como en un acerico, la tripa abierta con el corazón de relleno brillando en verde,
## un ojo encendido en la cuenca rota y el otro, el botón, colgando de un hilo.
static func oso_parts() -> Dictionary:
	var fur := Color("#6F4E34")
	var fur_d := Color("#4E3524")
	var pale := Color("#DDBB8C")
	var raw := Color("#4A0C14")
	var bone := Color("#F4ECD6")
	var thread := Color("#20140F")
	var thread_l := Color("#E9DFC6")
	var glow := Color("#7CFF3A")
	var iron := Color("#4A4E58")
	var line := M.toon_mat(0.022)
	var fine := M.toon_mat(0.012)
	var flat := M.toon_mat(0.0)

	# --- tronco (pivote en la cadera, a 0,8 del suelo)
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	var bc := Vector3(0, 0.46, 0)
	var br := Vector3(0.6, 0.6, 0.47)
	t.append(M.ellip(bc, br, fur, Vector3.ZERO, -1, 36))
	# lomo enorme de hombros (de gorila): se le ve encorvado y gigante
	var hc := Vector3(0, 0.8, -0.06)
	var hr := Vector3(0.7, 0.38, 0.46)
	t.append(M.ellip(hc, hr, fur, Vector3.ZERO, -1, 36))
	t.append(M.ellip(Vector3(0, 0.34, 0.2), Vector3(0.42, 0.44, 0.3), pale, Vector3.ZERO, -1, 30))
	# pelo apelmazado: mechones oscuros por el lomo y los costados
	for k in 22:
		var a: float = float(k) * 2.39996
		var d := Vector3(sin(a) * 0.95, 0.2 + 0.75 * M.rng_f(k * 5), cos(a) * 0.9 - 0.25)
		var p: Vector3 = M._surf(hc if d.y > 0.55 else bc, hr if d.y > 0.55 else br, d, -0.01)
		var n: Vector3 = M._surf_n(hc if d.y > 0.55 else bc, hr if d.y > 0.55 else br, d)
		t.append(M.ellip(p, Vector3(0.07, 0.035, 0.11) * (0.8 + 0.5 * M.rng_f(k)), fur_d, Vector3(rad_to_deg(-n.y), rad_to_deg(atan2(n.x, n.z)), 0), -1, 10))
	# parches cosidos: azul en el costado izquierdo y cuadros rojos en el derecho
	for pd in [[Vector3(-0.85, 0.15, 0.45), Color("#3E78C2")], [Vector3(0.9, 0.4, 0.3), Color("#C8323C")], [Vector3(-0.5, 0.9, -0.5), Color("#E8B23A")]]:
		var dd: Vector3 = pd[0]
		var pp: Vector3 = M._surf(bc, br, dd, 0.004)
		var pn: Vector3 = M._surf_n(bc, br, dd)
		var pt: Vector3 = pn.cross(Vector3.UP).normalized()
		t.append({"mesh": M.box(Vector3(0.24, 0.22, 0.03)), "xf": Transform3D(Basis(pt, pn.cross(pt), pn).rotated(pn, 0.25), pp), "color": pd[1], "kind": M.T_CLOTH})
		for k in 8:
			var aa: float = TAU * float(k) / 8.0
			var q: Vector3 = pp + (pt * cos(aa) * 0.13 + pn.cross(pt) * sin(aa) * 0.12) + pn * 0.018
			M._stitch(tl, q, pn, (q - pp).normalized().cross(pn), 0.05, thread_l, true)
	# la tripa abierta: roto grande, el relleno saliendo y el corazón zombi que brilla dentro
	var wd := Vector3(-0.22, 0.12, 1.0)
	var wp: Vector3 = M._surf(bc, br, wd, 0.0)
	var wn: Vector3 = M._surf_n(bc, br, wd)
	M._tear(tf, wp, wn, Vector2(0.2, 0.17), pale, 3, Color("#1A0A08"))
	tf.append(M.ellip(wp + wn * 0.02, Vector3(0.1, 0.11, 0.07), glow, Vector3(0, 0, 10), M.T_GLOW, 18))
	tf.append(M.ellip(wp + wn * 0.035 + Vector3(0.03, 0.04, 0), Vector3(0.045, 0.045, 0.03), Color("#E8FFB0"), Vector3.ZERO, M.T_GLOW, 10))
	for k in 6:
		var aa2: float = TAU * float(k) / 6.0 + 0.4
		var v0: Vector3 = wp + wn * 0.03
		var v1: Vector3 = wp + wn * 0.01 + Vector3(cos(aa2), sin(aa2), 0) * 0.17
		tf.append(M.limb(v0, v1, 0.01, Color("#3FD02A"), M.T_GLOW))
	for k in 9:
		var aa3: float = TAU * float(k) / 9.0
		var sp: Vector3 = wp + Vector3(cos(aa3) * 0.2, sin(aa3) * 0.16, 0) + wn * 0.02
		M._stuffing(tf, sp, (wn + Vector3(cos(aa3), sin(aa3), 0) * 0.6).normalized(), 0.07, 4, k * 3)
	# costuras grandes: del cuello a la tripa y por el costado
	M._seam(tl, bc, br, Vector3(0.15, 0.95, 1.0), Vector3(0.35, -0.4, 1.0), 8, thread, 0.08, true)
	M._seam(tl, bc, br, Vector3(-1.0, 0.6, 0.2), Vector3(-1.0, -0.4, 0.35), 6, thread, 0.07, false)
	M._seam(tl, hc, hr, Vector3(0.9, 0.6, -0.3), Vector3(-0.2, 1.0, -0.6), 7, thread, 0.07, true)
	# alfileres y agujas clavados por el lomo y los hombros (acerico) e imperdibles
	var pin_cols: Array = [Color("#E8344E"), Color("#FFD23F"), Color("#2B8CFF"), Color("#F2F2F2"), Color("#3DDC84")]
	for k in 16:
		var a4: float = -1.3 + 2.6 * M.rng_f(k * 11 + 3)
		var d4 := Vector3(sin(a4) * 0.9, 0.35 + 0.6 * M.rng_f(k * 7 + 1), -cos(a4) * 0.6 - 0.2)
		var p4: Vector3 = M._surf(hc, hr, d4, -0.01)
		var n4: Vector3 = M._surf_n(hc, hr, d4)
		_pin(tf, p4, (n4 + Vector3(M.rng_f(k) - 0.5, 0.3, M.rng_f(k + 9) - 0.5) * 0.5).normalized(), 0.16 + 0.1 * M.rng_f(k * 3), pin_cols[k % pin_cols.size()])
	for d5 in [Vector3(0.8, 0.1, 0.6), Vector3(-0.6, -0.3, 0.75)]:
		_safety_pin(tf, M._surf(bc, br, d5, 0.0), M._surf_n(bc, br, d5), 0.2)
	# collar de perro con pinchos (cuero negro y pinchos de metal)
	var collar := TorusMesh.new()
	collar.inner_radius = 0.24
	collar.outer_radius = 0.32
	collar.rings = 40
	collar.ring_segments = 10
	t.append({"mesh": collar, "xf": Transform3D(Basis(Vector3.RIGHT, 0.3).scaled(Vector3(1.0, 1.4, 1.0)), Vector3(0, 1.02, 0.1)), "color": Color("#2A2226"), "kind": M.T_HARD})
	for k in 11:
		var a6: float = -PI * 0.75 + PI * 1.5 * float(k) / 10.0
		var dir6 := Vector3(sin(a6), 0.12, cos(a6))
		var base6: Vector3 = Vector3(0, 1.02, 0.1) + Basis(Vector3.RIGHT, 0.3) * (dir6 * 0.31)
		_spike(tf, base6, Basis(Vector3.RIGHT, 0.3) * dir6, 0.035, 0.13, Color("#D8DCE4"))
	# rabito roto
	t.append(M.ellip(Vector3(0, 0.12, -0.46), Vector3(0.1, 0.1, 0.09), fur, Vector3.ZERO, -1, 14))

	# --- cabeza (pivote en el cuello)
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	var cc := Vector3(0, 0.2, 0.08)
	var cr := Vector3(0.34, 0.3, 0.3)
	h.append(M.ellip(cc, cr, fur, Vector3.ZERO, -1, 34))
	# orejas: la izquierda entera, la derecha arrancada a medias con el relleno fuera
	h.append(M.ellip(Vector3(-0.27, 0.46, 0.02), Vector3(0.13, 0.13, 0.07), fur, Vector3(0, 0, 18), -1, 22))
	hf.append(M.ellip(Vector3(-0.27, 0.45, 0.065), Vector3(0.08, 0.08, 0.03), pale, Vector3(0, 0, 18), -1, 14))
	h.append(M.ellip(Vector3(0.27, 0.4, 0.02), Vector3(0.12, 0.07, 0.07), fur, Vector3(0, 0, -30), -1, 18))
	M._tear(hf, Vector3(0.3, 0.45, 0.06), Vector3(0.3, 0.6, 0.7).normalized(), Vector2(0.06, 0.04), pale, 5)
	M._stuffing(hf, Vector3(0.31, 0.46, 0.05), Vector3(0.3, 0.8, 0.3).normalized(), 0.08, 8, 2)
	# ceño enorme y hundido
	for s in [-1.0, 1.0]:
		h.append(M.ellip(M._surf(cc, cr, Vector3(s * 0.4, 0.38, 1.0), -0.03), Vector3(0.14, 0.055, 0.07), fur_d, Vector3(-12, s * 18, s * 28), -1, 16))
	# ojo izquierdo: cuenca rota con un ojo verde encendido dentro
	var le_d := Vector3(-0.42, 0.16, 1.0)
	var le: Vector3 = M._surf(cc, cr, le_d, 0.0)
	var ln: Vector3 = M._surf_n(cc, cr, le_d)
	M._tear(hf, le, ln, Vector2(0.1, 0.085), fur_d, 9, Color("#120406"))
	hf.append(M.ellip(le + ln * 0.02, Vector3(0.06, 0.05, 0.03), glow, Vector3.ZERO, M.T_GLOW, 16))
	hl.append(M.ellip(le + ln * 0.042, Vector3(0.018, 0.04, 0.008), Color("#0E1A06"), Vector3.ZERO, M.T_MATTE, 10))
	# ojo derecho: el botón colgando de dos hilos sobre la mejilla, la cuenca vacía y rota
	var re_d := Vector3(0.42, 0.16, 1.0)
	var re: Vector3 = M._surf(cc, cr, re_d, 0.0)
	var rn: Vector3 = M._surf_n(cc, cr, re_d)
	M._tear(hf, re, rn, Vector2(0.09, 0.08), fur_d, 4, Color("#1A0808"))
	M._stuffing(hf, re + rn * 0.005, rn, 0.07, 6, 7)
	var btn: Vector3 = re + rn * 0.06 + Vector3(0.05, -0.2, 0.02)
	var bb := Basis(Vector3.RIGHT, PI * 0.5 - 0.5) * Basis(Vector3.FORWARD, 0.4)
	hf.append({"mesh": M.cylinder(0.075, 0.025, 24), "xf": Transform3D(bb, btn), "color": Color("#1E1F24"), "kind": M.T_HARD})
	hf.append({"mesh": M.cylinder(0.055, 0.03, 22), "xf": Transform3D(bb, btn + bb.y * 0.004), "color": Color("#3A3D46"), "kind": M.T_HARD})
	for k in 2:
		hl.append(M.limb(re + rn * 0.02 + Vector3(-0.02 + k * 0.04, 0, 0), btn + Vector3(-0.015 + k * 0.03, 0.03, 0.01), 0.004, thread_l, M.T_MATTE))
	# cicatriz cosida de la frente a la oreja
	M._seam(hl, cc, cr, Vector3(-0.15, 1.0, 0.55), Vector3(0.75, 0.75, 0.2), 7, thread, 0.06, true)
	# hocico, nariz y la boca: un tajo enorme con dos filas de dientes de sierra
	h.append(M.ellip(Vector3(0, 0.07, 0.3), Vector3(0.2, 0.12, 0.13), pale, Vector3(-8, 0, 0), -1, 24))
	hf.append(M.ellip(Vector3(0, 0.14, 0.43), Vector3(0.07, 0.05, 0.045), Color("#24120E"), Vector3(-10, 0, 0), M.T_HARD, 16))
	hl.append(M.ellip(Vector3(0, -0.02, 0.33), Vector3(0.19, 0.08, 0.1), raw, Vector3.ZERO, M.T_MATTE, 18))
	for k in 11:
		var x: float = -0.16 + k * 0.032
		var big: bool = k % 3 == 1
		var tl2: float = 0.09 if big else 0.055
		hf.append(M.cone(Vector3(x, 0.03 - tl2 * 0.5, 0.405 - x * x * 1.6), 0.019 if big else 0.014, tl2, bone, Vector3(180, 0, (k - 5) * 3), M.T_HARD))
	# babas verdes colgando
	hf.append(M.part(M.capsule(0.016, 0.2), Vector3(-0.09, -0.12, 0.38), Color("#8CF03A"), Vector3.ONE, Vector3(0, 0, 5), M.T_HARD))
	hf.append(M.ellip(Vector3(-0.095, -0.23, 0.38), Vector3(0.026, 0.032, 0.026), Color("#8CF03A"), Vector3.ZERO, M.T_HARD, 10))

	# --- mandíbula
	var j: Array = []
	var jf: Array = []
	j.append(M.ellip(Vector3(0, -0.04, 0.09), Vector3(0.18, 0.075, 0.13), pale, Vector3.ZERO, -1, 22))
	jf.append(M.ellip(Vector3(0, 0.0, 0.09), Vector3(0.14, 0.035, 0.095), Color("#9A1A30"), Vector3.ZERO, M.T_MATTE, 14))
	for k in 9:
		var x2: float = -0.13 + k * 0.0325
		var ln2: float = 0.08 if k % 4 == 0 else 0.05
		jf.append(M.cone(Vector3(x2, 0.025 + ln2 * 0.5, 0.18 - x2 * x2 * 2.0), 0.016, ln2, bone, Vector3(0, 0, (k - 4) * -4), M.T_HARD))

	# --- brazo (pivote en el hombro, cuelga hacia -Y; largo, de gorila, con zarpas)
	var a: Array = []
	var af: Array = []
	var al: Array = []
	a.append(M.limb(Vector3(0, 0.02, 0), Vector3(0, -0.48, 0.02), 0.17, fur))
	a.append(M.limb(Vector3(0, -0.48, 0.02), Vector3(0, -0.92, 0.05), 0.19, fur))
	a.append(M.ellip(Vector3(0, -0.04, 0), Vector3(0.22, 0.2, 0.21), fur, Vector3.ZERO, -1, 22))
	a.append(M.ellip(Vector3(0, -1.0, 0.06), Vector3(0.24, 0.19, 0.23), fur, Vector3.ZERO, -1, 24))
	af.append(M.ellip(Vector3(0, -1.08, 0.13), Vector3(0.15, 0.1, 0.12), pale, Vector3(25, 0, 0), -1, 16))
	for k in 4:
		var cx: float = -0.13 + k * 0.087
		af.append(M.cone(Vector3(cx, -1.15, 0.2), 0.03, 0.15, bone, Vector3(150, 0, (k - 1.5) * 8), M.T_HARD))
	M._seam(al, Vector3(0, -0.48, 0.02), Vector3(0.19, 0.5, 0.19), Vector3(0, 0.8, 1), Vector3(0, -0.8, 1), 6, thread, 0.06, false)
	var ar: Array = a.duplicate()
	var arf: Array = af.duplicate()
	var arl: Array = al.duplicate()
	# izquierdo: grillete de hierro roto en la muñeca y la cadena colgando
	var cuff := TorusMesh.new()
	cuff.inner_radius = 0.18
	cuff.outer_radius = 0.25
	cuff.rings = 32
	cuff.ring_segments = 10
	af.append({"mesh": cuff, "xf": Transform3D(Basis().scaled(Vector3(1, 1.6, 1)), Vector3(0, -0.8, 0.04)), "color": iron, "kind": M.T_HARD})
	for k in 6:
		af.append(M.ellip(Vector3(sin(k * 1.05) * 0.21, -0.8, cos(k * 1.05) * 0.21 + 0.04), Vector3.ONE * 0.025, Color("#8A8E98"), Vector3.ZERO, M.T_HARD, 8))
	_chain(af, Vector3(0.12, -0.86, 0.2), Vector3(0.15, -1.0, 0.25), 6, 0.06, iron)
	# derecho: roto en el codo con el relleno fuera y un imperdible
	M._tear(arf, Vector3(0, -0.48, 0.2), Vector3(0, 0, 1), Vector2(0.09, 0.08), pale, 11)
	M._stuffing(arf, Vector3(0, -0.48, 0.21), Vector3(0, 0, 1), 0.09, 9, 4)
	_safety_pin(arf, Vector3(0.17, -0.25, 0.05), Vector3(1, 0, 0.2).normalized(), 0.16)

	# --- pierna (pivote en la cadera; pies hacia fuera para pisar a los lados de la regla)
	var l: Array = []
	var lf: Array = []
	l.append(M.limb(Vector3(0, 0.0, 0), Vector3(0.1, -0.45, 0.0), 0.23, fur))
	l.append(M.limb(Vector3(0.1, -0.45, 0.0), Vector3(0.14, -0.7, 0.02), 0.2, fur))
	l.append(M.ellip(Vector3(0.14, -0.74, 0.12), Vector3(0.24, 0.11, 0.32), fur, Vector3.ZERO, -1, 24))
	lf.append(M.ellip(Vector3(0.14, -0.79, 0.14), Vector3(0.19, 0.05, 0.26), pale, Vector3.ZERO, -1, 18))
	M._tear(lf, Vector3(0.06, -0.3, 0.2), Vector3(0, 0, 1), Vector2(0.08, 0.07), pale, 13)
	M._stuffing(lf, Vector3(0.06, -0.3, 0.21), Vector3(0, 0.1, 1).normalized(), 0.08, 7, 6)
	for k in 3:
		lf.append(M.cone(Vector3(0.06 + k * 0.08, -0.78, 0.42), 0.028, 0.1, bone, Vector3(90, 0, 0), M.T_HARD))

	return {
		"torso": M.merge([[t, M.T_CLOTH, line], [tf, M.T_CLOTH, fine], [tl, M.T_MATTE, flat]]),
		"head": M.merge([[h, M.T_CLOTH, line], [hf, M.T_CLOTH, fine], [hl, M.T_MATTE, flat]]),
		"jaw": M.merge([[j, M.T_CLOTH, line], [jf, M.T_CLOTH, fine]]),
		"arm": M.merge([[a, M.T_CLOTH, line], [af, M.T_CLOTH, fine], [al, M.T_MATTE, flat]]),
		"arm_r": M.merge([[ar, M.T_CLOTH, line], [arf, M.T_CLOTH, fine], [arl, M.T_MATTE, flat]]),
		"leg": M.merge([[l, M.T_CLOTH, line], [lf, M.T_CLOTH, fine]]),
	}


static func oso_rig() -> Dictionary:
	if not _cache.has("oso"):
		_cache["oso"] = oso_parts()
	var r: Dictionary = _assemble(_cache["oso"], 0.82, Vector3(0, 1.06, 0.14), Vector3(0, 0.0, 0.24), Vector3(0.7, 0.84, 0.02), 0.46)
	var hands: Array = []
	for arm in r["arms"]:
		var mk := Node3D.new()
		mk.position = Vector3(0, -1.12, 0.1)
		(arm as Node3D).add_child(mk)
		hands.append(mk)
	r["hands"] = hands
	return r


# ------------------------------------------------------------------ REX DE GOMA

## Dinosaurio de goma de juguete (tiranosaurio de los de toda la vida) convertido en zombi: goma
## rojo anaranjado con manchas oscuras, tripa amarilla y crestas turquesa (contrasta con el pelotón
## verde), cabezota de morro largo con la boca abierta llena de dientes, la goma agrietada y mordida
## (es hueca: por los bocados se ve el interior oscuro), ojos verdes que brillan, babas, una mano
## arrancada que deja ver el alambre y la cola que barre a un lado (se ve desde delante).
## Secciones transversales del molde: centro XYZ, semiancho y semialto.
## Para la cola, orienta los anillos según la curva de su eje.
static func _rex_shell(mesh: ArrayMesh, rings: Array, paint: Color, material: Material, tail: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	paint.a = M.T_HARD / 10.0
	var sides := 32
	for i in rings.size():
		var ring: Array = rings[i]
		var center: Vector3 = ring[0]
		var tangent: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		var right := Vector3.UP.cross(tangent).normalized()
		var up := tangent.cross(right).normalized()
		for k in sides:
			var angle := TAU * k / sides
			var x := cos(angle)
			var y := sin(angle)
			var exponent := 0.96 if tail else 0.63
			st.set_color(paint)
			st.add_vertex(center + right * signf(x) * pow(absf(x), exponent) * float(ring[1]) + up * signf(y) * pow(absf(y), exponent) * float(ring[2]))
			if i > 0:
				var a := (i - 1) * sides + k
				var b := (i - 1) * sides + (k + 1) % sides
				for index in [a, a + sides, b, b, a + sides, b + sides]:
					st.add_index(index)
	st.generate_normals()
	st.commit(mesh)


static func rex_parts() -> Dictionary:
	var body := Color("#D64730")
	var body_d := Color("#803022")
	var belly := Color("#D6A552")
	var plate := Color("#348F90")
	var bone := Color("#FFF6DC")
	var hollow := Color("#16100E")
	var crack := Color("#4A140A")
	var glow := Color("#9CFF3A")
	var ooze := Color("#8CF03A")
	var vinyl := ShaderMaterial.new()
	vinyl.shader = preload("res://shaders/rex_vinilo.gdshader")

	# --- tronco (pivote en la cadera, a 0,96 del suelo), echado hacia delante
	var t: Array = []
	var tf: Array = []
	var tl: Array = []
	var bc := Vector3(0, 0.32, 0.04)
	var br := Vector3(0.405, 0.54, 0.48)
	var tilt := Vector3(32, 0, 0)
	t.append(M.ellip(bc, br, body, tilt, M.T_HARD, 36))
	t.append(M.ellip(Vector3(0, 0.26, 0.22), Vector3(0.25, 0.38, 0.22), belly, tilt, M.T_HARD, 30))
	# manchas oscuras de juguete por el lomo y los costados
	for k in 16:
		var a: float = float(k) * 2.39996
		var d := Vector3(sin(a), -0.5 + 1.3 * M.rng_f(k * 3), -absf(cos(a)) * 0.8 - 0.05)
		var p: Vector3 = M._surf(bc, br, d, -0.012)
		t.append(M.ellip(p, Vector3(0.075, 0.06, 0.03) * (0.7 + 0.7 * M.rng_f(k)), body_d, Vector3(0, rad_to_deg(atan2(d.x, d.z)), 0), M.T_HARD, 12))
	# crestas turquesa por la columna
	for k in 6:
		var u: float = float(k) / 5.0
		var p2 := Vector3(0, 0.8 - u * 0.75, -0.08 - u * 0.32)
		tf.append(M.ellip(p2, Vector3(0.055, 0.15 - u * 0.04, 0.085), plate, Vector3(-32, 0, 0), M.T_HARD, 16))
	# bocados en la goma: agujeros con el borde roto y el interior hueco, babas que caen
	for bd in [[Vector3(0.95, 0.1, 0.35), Vector2(0.13, 0.11)], [Vector3(-0.8, -0.35, 0.55), Vector2(0.1, 0.09)], [Vector3(-0.6, 0.45, 0.6), Vector2(0.08, 0.07)]]:
		var dd: Vector3 = bd[0]
		var wp: Vector3 = M._surf(bc, br, dd, 0.0)
		var wn: Vector3 = M._surf_n(bc, br, dd)
		M._tear(tf, wp, wn, bd[1], body_d, int(dd.x * 10.0) + 20, hollow)
		tf.append(M.part(M.capsule(0.018, 0.18), wp + wn * 0.02 + Vector3(0, -0.12, 0), ooze, Vector3.ONE, Vector3.ZERO, M.T_HARD))
		tf.append(M.ellip(wp + wn * 0.02 + Vector3(0, -0.23, 0), Vector3(0.03, 0.035, 0.03), ooze, Vector3.ZERO, M.T_HARD, 10))
	# grietas de la goma en zigzag
	for gk in 7:
		var a2: float = float(gk) * 1.7 + 0.4
		var d0 := Vector3(sin(a2), -0.2 + 0.8 * M.rng_f(gk * 13), cos(a2))
		var prev: Vector3 = M._surf(bc, br, d0, 0.002)
		for s in 4:
			var d1: Vector3 = d0 + Vector3((M.rng_f(gk * 7 + s) - 0.5) * 0.5, -0.12 * (s + 1), (M.rng_f(gk * 5 + s) - 0.5) * 0.5)
			var nx: Vector3 = M._surf(bc, br, d1, 0.002)
			tl.append(M.limb(prev, nx, 0.007, crack, M.T_MATTE))
			prev = nx
	# etiqueta de precio de la juguetería colgando de la cadera
	tf.append(M.part(M.box(Vector3(0.12, 0.08, 0.008)), Vector3(0.3, -0.02, 0.3), Color("#F4F0E6"), Vector3.ONE, Vector3(10, 30, -15), M.T_MATTE))
	tl.append(M.limb(Vector3(0.27, 0.05, 0.28), Vector3(0.29, 0.01, 0.3), 0.004, Color("#C8202E"), M.T_MATTE))
	# cola: arrastra por el suelo y barre hacia la derecha (se ve desde delante)
	var tail_rings: Array = [[Vector3(0, 0.17, -0.15), 0.26, 0.25]]
	for k in 12:
		var u2: float = float(k + 1) / 12.0
		var c := Vector3(u2 * 1.05, 0.14 - sin(u2 * PI) * 0.19 + u2 * u2 * 0.34, -0.19 - sin(u2 * PI * 0.6) * 0.86)
		var r: float = 0.26 * (1.0 - u2 * 0.99)
		tail_rings.append([c, r, r * 0.95])
		if k % 2 == 0:
			tf.append(M.ellip(c + Vector3(0, r * 0.85, 0), Vector3(0.055, 0.10, 0.065) * (1.0 - u2 * 0.45), plate, Vector3(-25, 0, -18), M.T_HARD, 14))
		if k % 3 == 1:
			t.append(M.ellip(c + Vector3(0, r * 0.5, r * 0.4), Vector3(0.05, 0.05, 0.03) * (1.0 - u2 * 0.5), body_d, Vector3(0, 0, 0), M.T_HARD, 10))

	# --- cabeza (pivote en el cuello): cráneo grande y morro largo, boca abierta
	var h: Array = []
	var hf: Array = []
	var hl: Array = []
	h.append(M.ellip(Vector3(0, 0.05, 0.42), Vector3(0.21, 0.06, 0.36), body_d, Vector3.ZERO, M.T_HARD, 20))
	# bultos de goma por encima del cráneo
	for k in 7:
		var bx: float = (M.rng_f(k * 3) - 0.5) * 0.24
		var bz: float = 0.05 + k * 0.09
		h.append(M.ellip(Vector3(bx, 0.3 - bz * 0.18 + (0.03 if bz < 0.4 else -0.03), bz), Vector3(0.035, 0.025, 0.035), body_d, Vector3.ZERO, M.T_HARD, 10))
	for s in [-1.0, 1.0]:
		# arcos de las cejas, enfadados
		h.append(M.ellip(Vector3(s * 0.15, 0.3, 0.32), Vector3(0.1, 0.045, 0.1), body_d, Vector3(-10, s * 20, s * 30), M.T_HARD, 16))
		hl.append(M.ellip(Vector3(s * 0.084, 0.165, 0.792), Vector3(0.024, 0.017, 0.012), hollow, Vector3.ZERO, M.T_MATTE, 14))
		# ojos verdes que brillan en la cuenca oscura, pupila de reptil
		var ep := Vector3(s * 0.197, 0.249, 0.383)
		hf.append(M.ellip(ep, Vector3(0.07, 0.055, 0.055), hollow, Vector3(0, s * 35, 0), M.T_MATTE, 14))
		hf.append(M.ellip(ep + Vector3(s * 0.014, 0, 0.022), Vector3(0.052, 0.042, 0.035), glow, Vector3(0, s * 35, 0), M.T_GLOW, 16))
		hl.append(M.ellip(ep + Vector3(s * 0.031, 0.006, 0.05), Vector3(0.021, 0.025, 0.012), Color("#ECFF9B"), Vector3(0, s * 35, 0), M.T_GLOW, 12))
	# bocado en la mejilla izquierda (goma hueca) con babas
	M._tear(hf, Vector3(-0.23, 0.1, 0.3), Vector3(-1, 0.1, 0.3).normalized(), Vector2(0.07, 0.05), body_d, 31, hollow)
	# boca: paladar rojo oscuro y dientes de arriba grandes y desiguales en todo el borde
	hl.append(M.ellip(Vector3(0, 0.0, 0.48), Vector3(0.17, 0.045, 0.3), Color("#6A0E1E"), Vector3.ZERO, M.T_MATTE, 18))
	for s2 in [-1.0, 1.0]:
		for k in 8:
			var zz: float = 0.78 - k * 0.07
			var xx: float = s2 * (0.105 if k == 0 else 0.15 + 0.004 * k)
			var ln3: float = 0.084 if k % 3 == 1 else 0.058
			hf.append(M.cone(Vector3(xx, 0.038 - ln3 * 0.45, zz), 0.027, ln3, bone, Vector3(180, 0, 0), M.T_HARD))
	hf.append(M.part(M.capsule(0.015, 0.24), Vector3(0.13, -0.13, 0.62), ooze, Vector3.ONE, Vector3(0, 0, 4), M.T_HARD))
	hf.append(M.ellip(Vector3(0.132, -0.26, 0.62), Vector3(0.026, 0.032, 0.026), ooze, Vector3.ZERO, M.T_HARD, 10))

	# --- mandíbula (pivote atrás, bajo el cráneo): se abre mucho
	var j: Array = []
	var jf: Array = []
	j.append(M.ellip(Vector3(0, -0.07, 0.36), Vector3(0.19, 0.082, 0.36), belly, Vector3.ZERO, M.T_HARD, 28))
	j.append(M.ellip(Vector3(0, -0.1, 0.34), Vector3(0.15, 0.05, 0.3), belly, Vector3.ZERO, M.T_HARD, 18))
	jf.append(M.ellip(Vector3(0, -0.018, 0.36), Vector3(0.168, 0.044, 0.313), Color("#681B29"), Vector3.ZERO, M.T_MATTE, 24))
	jf.append(M.ellip(Vector3(0, 0.015, 0.34), Vector3(0.097, 0.043, 0.207), Color("#9C4351"), Vector3.ZERO, M.T_HARD, 20))
	for s3 in [-1.0, 1.0]:
		for k in 7:
			var zz2: float = 0.66 - k * 0.07
			var xx2: float = s3 * (0.05 + k * 0.02)
			jf.append(M.cone(Vector3(xx2, 0.02, zz2), 0.02, 0.07, bone, Vector3.ZERO, M.T_HARD))

	# --- bracito (pivote en el hombro): corto, con dos garras; el derecho arrancado con alambre
	var a: Array = []
	var af: Array = []
	a.append(M.limb(Vector3(0, 0, 0), Vector3(0, -0.12, 0.1), 0.05, body, M.T_HARD))
	a.append(M.limb(Vector3(0, -0.12, 0.1), Vector3(0, -0.14, 0.24), 0.04, body, M.T_HARD))
	for s4 in [-1.0, 1.0]:
		af.append(M.cone(Vector3(s4 * 0.02, -0.15, 0.3), 0.015, 0.07, bone, Vector3(80, 0, 0), M.T_HARD))

	# --- pata (pivote en la cadera): muslo enorme, pie de tres dedos con garras
	var l: Array = []
	var lf: Array = []
	l.append(M.ellip(Vector3(0.05, -0.12, 0.02), Vector3(0.22, 0.36, 0.3), body, Vector3(10, 0, 8), M.T_HARD, 30))
	l.append(M.ellip(Vector3(0.085, -0.57, -0.065), Vector3(0.145, 0.30, 0.16), body, Vector3(15, 0, 0), M.T_HARD, 24))
	l.append(M.ellip(Vector3(0.10, -0.83, 0.055), Vector3(0.18, 0.13, 0.25), body, Vector3.ZERO, M.T_HARD, 26))
	for k in 3:
		var tx: float = 0.12 + (k - 1) * 0.08
		l.append(M.ellip(Vector3(tx, -0.91, 0.27), Vector3(0.05, 0.05, 0.08), body, Vector3(0, (k - 1) * 14, 0), M.T_HARD, 14))
		lf.append(M.ellip(Vector3(tx, -0.924, 0.323), Vector3(0.041, 0.034, 0.062), Color("#483430"), Vector3(-12, (k - 1) * 14, 0), M.T_HARD, 16))
	for k in 4:
		lf.append(M.ellip(M._surf(Vector3(0.05, -0.12, 0.02), Vector3(0.22, 0.36, 0.3), Vector3(0.9, -0.3 + k * 0.3, 0.2 + k * 0.1), -0.01), Vector3(0.05, 0.05, 0.02), body_d, Vector3(0, 80, 0), M.T_HARD, 10))

	var torso_mesh := M.merge([[t + tf + tl, M.T_HARD, vinyl]])
	_rex_shell(torso_mesh, tail_rings, body, vinyl, true)
	var head_mesh := M.merge([[h + hf + hl, M.T_HARD, vinyl]])
	_rex_shell(head_mesh, [
		[Vector3(0, 0.13, -0.11), 0.015, 0.016], [Vector3(0, 0.14, -0.045), 0.18, 0.15],
		[Vector3(0, 0.15, 0.10), 0.245, 0.197], [Vector3(0, 0.14, 0.26), 0.24, 0.19],
		[Vector3(0, 0.108, 0.38), 0.199, 0.122], [Vector3(0, 0.104, 0.53), 0.186, 0.105],
		[Vector3(0, 0.105, 0.70), 0.182, 0.10], [Vector3(0, 0.101, 0.775), 0.155, 0.083],
		[Vector3(0, 0.10, 0.805), 0.104, 0.052], [Vector3(0, 0.10, 0.813), 0.001, 0.001]
	], body, vinyl, false)
	return {
		"torso": torso_mesh,
		"head": head_mesh,
		"jaw": M.merge([[j + jf, M.T_HARD, vinyl]]),
		"arm": M.merge([[a + af, M.T_HARD, vinyl]]),
		"leg": M.merge([[l + lf, M.T_HARD, vinyl]]),
	}


static func rex_rig() -> Dictionary:
	if not _cache.has("rex"):
		_cache["rex"] = rex_parts()
	var r: Dictionary = _assemble(_cache["rex"], 0.96, Vector3(0, 0.76, 0.34), Vector3(0, 0.02, 0.1), Vector3(0.28, 0.48, 0.34), 0.32)
	(r["neck"] as Node3D).scale = Vector3(1.50, 1.24, 1.0)
	var mk := Node3D.new()
	mk.position = Vector3(0, -0.02, 0.8)
	(r["neck"] as Node3D).add_child(mk)
	r["hands"] = [mk, mk]
	return r


## Bloque de juguete con letra (lo que lanza el oso y lo que llueve con el pisotón del dinosaurio)
static func toy_block() -> Node3D:
	var node := Node3D.new()
	var cols: Array = [Color("#E8344E"), Color("#2B8CFF"), Color("#FFD23F"), Color("#3DDC84")]
	var c: Color = cols[randi() % cols.size()]
	var parts: Array = []
	parts.append(M.part(M.box(Vector3(1.0, 1.0, 1.0)), Vector3.ZERO, Color("#F4EAD2"), Vector3.ONE, Vector3.ZERO, M.T_HARD))
	for f in 6:
		var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD][f]
		var sz := Vector3(0.82, 0.82, 0.82) - n.abs() * 0.8
		parts.append(M.part(M.box(sz), n * 0.5, c, Vector3.ONE, Vector3.ZERO, M.T_HARD))
	var mi := MeshInstance3D.new()
	mi.mesh = M.merge([[parts, M.T_HARD, M.toon_mat(0.03)]])
	node.add_child(mi)
	var letters := "ABCXZ"
	for f in 4:
		var lb := Label3D.new()
		lb.text = letters[randi() % letters.length()]
		lb.font_size = 160
		lb.pixel_size = 0.005
		lb.outline_size = 0
		lb.modulate = Color("#FFFFFF")
		lb.rotation = Vector3(0, f * PI * 0.5, 0)
		lb.position = Basis(Vector3.UP, f * PI * 0.5) * Vector3(0, 0, 0.53)
		node.add_child(lb)
	return node
