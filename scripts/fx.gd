class_name Fx
extends Node3D
## Sistema de partículas propio sobre MultiMesh (confeti, relleno, chispas, humo, fuegos artificiales).
## Todo se dibuja en 3 llamadas de dibujo, sea cual sea el número de partículas.

const CONFETTI_COLORS := [Color("#FFE23B"), Color("#FF9A1F"), Color("#2EE6C8"), Color("#FF5FA2"), Color("#2FA8FF"), Color("#B6FF3B")]
const MAX_P := 1400
const K_CONFETTI := 0
const K_PUFF := 1
const K_SPARK := 2

static var inst: Fx
## gráficos ALTOS: fuego y humo de las explosiones con bocanadas de ruido (Flames) en vez de esferas
static var high: bool = true

var _applied_high := -1
var _mm: Array = []         # MultiMesh por tipo
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var life := PackedFloat32Array()
var max_life := PackedFloat32Array()
var size := PackedFloat32Array()
var spin := PackedFloat32Array()
var kind := PackedInt32Array()
var col := PackedColorArray()
var grav := PackedFloat32Array()
var drag := PackedFloat32Array()
var _t: float = 0.0


func _ready() -> void:
	inst = self
	var confetti := BoxMesh.new()
	confetti.size = Vector3(0.16, 0.025, 0.1)
	confetti.material = _vc_mat(true)
	var puff := SphereMesh.new()
	puff.radius = 0.14
	puff.height = 0.28
	puff.radial_segments = 8
	puff.rings = 4
	puff.material = _vc_mat(false)
	var spark := SphereMesh.new()
	spark.radius = 0.07
	spark.height = 0.14
	spark.radial_segments = 6
	spark.rings = 3
	spark.material = _vc_mat(true)
	for m in [confetti, puff, spark]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = m
		mm.instance_count = MAX_P
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1000.0
		add_child(mi)
		_mm.append(mm)


## Gráficos ALTOS: humo y chispas más redondos (con 8 lados el humo se veía como polígonos grises
## a la resolución del móvil). Son MultiMesh: el coste extra son triángulos, no llamadas de dibujo.
static func set_quality(high_q: bool) -> void:
	high = high_q
	if inst == null or inst._mm.size() < 3 or inst._applied_high == int(high_q):
		return
	inst._applied_high = int(high_q)
	var puff: SphereMesh = (inst._mm[K_PUFF] as MultiMesh).mesh
	puff.radial_segments = 16 if high_q else 8
	puff.rings = 8 if high_q else 4
	var spark: SphereMesh = (inst._mm[K_SPARK] as MultiMesh).mesh
	spark.radial_segments = 10 if high_q else 6
	spark.rings = 5 if high_q else 3


static func _vc_mat(unshaded: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = 0.9
	return m


func clear() -> void:
	pos.clear(); vel.clear(); life.clear(); max_life.clear(); size.clear()
	spin.clear(); kind.clear(); col.clear(); grav.clear(); drag.clear()


func emit(p: Vector3, k: int, colors: Array, amount: int, v_min: float, v_max: float, lt: float, g: float, up_bias: float, sz: float, dr: float = 1.5) -> void:
	if high and k == K_PUFF and Flames.inst != null and colors.size() > 0:
		# bola de fuego (bocanadas con color por encima de 1): en ALTOS, fuego de verdad con ruido
		# (se queda la mitad de las esferas como núcleo brillante: sin él la explosión se apagaba)
		if (colors[0] as Color).r > 1.5:
			Flames.blast(p, clampi(int(amount * 0.8), 4, 26), v_max * 0.55, 0.32 + sz * 0.42, lt * 1.5)
			amount = maxi(int(amount / 2), 2)
		elif Flames.inst.pos.size() < 640:
			# humo y polvo: bocanadas con volumen mientras quepan (si no, las esferas de siempre)
			var n: int = maxi(int(ceil(amount * 0.6)), 1)
			for i in n:
				var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
				if d.length_squared() < 0.0001:
					d = Vector3.UP
				d = (d.normalized() + Vector3.UP * up_bias).normalized()
				var c: Color = colors[randi() % colors.size()]
				Flames.inst._spawn(p + d * 0.1, d * randf_range(v_min, v_max) * 0.7 + Vector3(0, g * 0.3, 0), 0.15 + sz * 0.4 * randf_range(0.7, 1.3),
					lt * randf_range(1.0, 1.5), 0.0, Color(c.r * 0.72, c.g * 0.72, c.b * 0.72, 0.5), dr)
			return
	for i in amount:
		if pos.size() >= MAX_P:
			return
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		if d.length_squared() < 0.0001:
			d = Vector3.UP
		d = (d.normalized() + Vector3.UP * up_bias).normalized()
		pos.append(p + d * 0.1)
		vel.append(d * randf_range(v_min, v_max))
		var l: float = lt * randf_range(0.7, 1.2)
		life.append(l)
		max_life.append(l)
		size.append(sz * randf_range(0.6, 1.4))
		spin.append(randf_range(-14.0, 14.0))
		kind.append(k)
		col.append(colors[randi() % colors.size()])
		grav.append(g)
		drag.append(dr)


## Como emit, pero con dirección: velocidad v más un desvío al azar de hasta spread (chorro de agua)
func emit_dir(p: Vector3, k: int, colors: Array, amount: int, v: Vector3, spread: float, lt: float, g: float, sz: float, dr: float = 0.5) -> void:
	for i in amount:
		if pos.size() >= MAX_P:
			return
		pos.append(p)
		vel.append(v + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread)
		var l: float = lt * randf_range(0.7, 1.2)
		life.append(l)
		max_life.append(l)
		size.append(sz * randf_range(0.6, 1.4))
		spin.append(randf_range(-14.0, 14.0))
		kind.append(k)
		col.append(colors[randi() % colors.size()])
		grav.append(g)
		drag.append(dr)


func _process(delta: float) -> void:
	_t += delta
	var i: int = pos.size() - 1
	while i >= 0:
		var l: float = life[i] - delta
		if l <= 0.0:
			var last: int = pos.size() - 1
			if i != last:
				pos[i] = pos[last]; vel[i] = vel[last]; life[i] = life[last]; max_life[i] = max_life[last]
				size[i] = size[last]; spin[i] = spin[last]; kind[i] = kind[last]; col[i] = col[last]
				grav[i] = grav[last]; drag[i] = drag[last]
			pos.resize(last); vel.resize(last); life.resize(last); max_life.resize(last); size.resize(last)
			spin.resize(last); kind.resize(last); col.resize(last); grav.resize(last); drag.resize(last)
		else:
			life[i] = l
			var v: Vector3 = vel[i]
			v.y += grav[i] * delta
			v *= max(1.0 - drag[i] * delta, 0.0)
			# el confeti planea y se mece al caer
			if kind[i] == K_CONFETTI and v.y < 0.0:
				v.y = max(v.y, -2.2)
				v.x += sin(_t * 6.0 + i) * 3.0 * delta
			vel[i] = v
			var p: Vector3 = pos[i] + v * delta
			if p.y < 0.03:
				p.y = 0.03
				vel[i] = Vector3(v.x * 0.5, 0.0, v.z * 0.5)
			pos[i] = p
		i -= 1
	var n_k := [0, 0, 0]
	for j in pos.size():
		var k: int = kind[j]
		var mm: MultiMesh = _mm[k]
		var idx: int = n_k[k]
		n_k[k] = idx + 1
		var f: float = life[j] / max_life[j]
		var s: float = size[j]
		if k == K_PUFF:
			s *= (1.0 + (1.0 - f) * 1.5) * min(f * 3.0, 1.0)
		else:
			s *= min(f * 4.0, 1.0)
		var b: Basis
		var vj: Vector3 = vel[j]
		var sp2: float = vj.length_squared()
		if high and k == K_SPARK and sp2 > 1.0:
			# ALTOS: chispas estiradas en la dirección en que vuelan (estelas finas, no bolitas)
			var sp: float = sqrt(sp2)
			var yax: Vector3 = vj / sp
			var xax: Vector3 = yax.cross(Vector3.UP if absf(yax.y) < 0.95 else Vector3.RIGHT).normalized()
			var zax: Vector3 = xax.cross(yax)
			var ss: float = max(s, 0.001)
			b = Basis(xax * ss * 0.55, yax * ss * minf(1.0 + sp * 0.32, 4.5), zax * ss * 0.55)
		else:
			var a: float = spin[j] * _t
			b = Basis(Vector3(sin(j), 1.0, cos(j * 1.3)).normalized(), a).scaled(Vector3.ONE * max(s, 0.001))
		mm.set_instance_transform(idx, Transform3D(b, pos[j]))
		mm.set_instance_color(idx, col[j])
	for k in 3:
		var mm2: MultiMesh = _mm[k]
		mm2.visible_instance_count = n_k[k]


# ---------- atajos (mismos nombres que usa el juego) ----------

static func confetti(_parent: Node, p: Vector3, extra: Color, amount: int = 28, power: float = 1.0) -> void:
	if inst == null:
		return
	var cols: Array = CONFETTI_COLORS.duplicate()
	cols.append(extra)
	cols.append(extra)
	inst.emit(p, K_CONFETTI, cols, amount, 3.5 * power, 8.5 * power, 1.4, -9.0, 0.9, 1.0, 1.2)
	inst.emit(p, K_PUFF, [Color("#F2EEE8"), Color("#D5D0C8"), extra.lightened(0.3)], int(amount / 3), 1.5 * power, 4.0 * power, 0.7, -2.0, 0.6, 1.2, 3.0)
	inst.emit(p, K_SPARK, [Color(3.0, 2.8, 1.6)], int(amount / 4), 3.0 * power, 7.0 * power, 0.35, 0.0, 0.2, 0.8, 2.0)


static func sparks(_parent: Node, p: Vector3, c: Color, amount: int = 24) -> void:
	if inst == null:
		return
	var hdr := Color(c.r * 3.0, c.g * 3.0, c.b * 3.0)
	inst.emit(p, K_SPARK, [hdr, Color(3, 3, 3)], amount, 4.0, 11.0, 0.5, -3.0, 0.1, 1.0, 2.5)


static func smoke(_parent: Node, p: Vector3, amount: int = 12) -> void:
	if inst == null:
		return
	if high and Flames.inst != null:
		# humo con volumen y sombreado (las esferas grises se veían como polígonos)
		Flames.smoke(p, clampi(int(ceil(amount * 0.4)), 1, 10), 0.55 + amount * 0.02, Color(0.7, 0.68, 0.66, 0.38))
		return
	inst.emit(p, K_PUFF, [Color("#9a9a9a"), Color("#bdbdbd"), Color("#7a7a7a")], amount, 0.6, 2.2, 0.7, 1.5, 0.5, 1.1, 2.5)


static func plastic_bits(_parent: Node, p: Vector3, amount: int = 6) -> void:
	if inst == null:
		return
	inst.emit(p, K_CONFETTI, [Color("#3FBF3F"), Color("#2A8F30")], amount, 2.0, 4.5, 0.6, -14.0, 0.8, 0.8, 1.0)


static func firework(_parent: Node, p: Vector3) -> void:
	if inst == null:
		return
	var c: Color = CONFETTI_COLORS[randi() % CONFETTI_COLORS.size()]
	inst.emit(p, K_SPARK, [Color(c.r * 3.5, c.g * 3.5, c.b * 3.5)], 50, 6.0, 9.0, 1.1, -2.5, 0.0, 1.3, 1.2)
