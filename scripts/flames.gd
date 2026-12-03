class_name Flames
extends Node3D
## Fuego de los peluches muertos: cada hoguera suelta llamas y luego humo durante unos segundos.
## Un solo MultiMesh con el shader fx_fire (llamas con ruido, adaptado de A-Tank-Story-II).

const MAX_P := 520

static var inst: Flames

var mm: MultiMesh
var pos: PackedVector3Array = []
var vel: PackedVector3Array = []
var age: PackedFloat32Array = []
var life: PackedFloat32Array = []
var size: PackedFloat32Array = []
var seed: PackedFloat32Array = []
var heat: PackedFloat32Array = []
var fires: Array = []   # {p, r, t, dur, acc}


func _ready() -> void:
	inst = self
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = MAX_P
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fx_fire.gdshader")
	m.set_shader_parameter("fx_noise", load("res://assets/fx/noise.png"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 500.0
	add_child(mi)


## Hoguera en p de radio r durante dur segundos.
static func burn(p: Vector3, r: float, dur: float = 2.0) -> void:
	if inst == null:
		return
	if inst.fires.size() > 40:
		inst.fires.pop_front()
	inst.fires.append({"p": p, "r": r, "t": 0.0, "dur": dur, "acc": 0.0})


## Bocanada suelta (chorro del lanzallamas): sale en p con velocidad v
func puff(p: Vector3, v: Vector3, sz: float, lt: float, h: float) -> void:
	_spawn(p, v, sz, lt, h)


func clear() -> void:
	fires.clear()
	pos.clear(); vel.clear(); age.clear(); life.clear(); size.clear(); seed.clear(); heat.clear()
	mm.visible_instance_count = 0


func _spawn(p: Vector3, v: Vector3, sz: float, lt: float, h: float) -> void:
	if pos.size() >= MAX_P:
		return
	pos.append(p); vel.append(v); age.append(0.0); life.append(lt); size.append(sz); seed.append(randf()); heat.append(h)


func _process(delta: float) -> void:
	var load_k: float = clamp(1.0 - float(pos.size()) / float(MAX_P), 0.2, 1.0)
	var i: int = fires.size() - 1
	while i >= 0:
		var f: Dictionary = fires[i]
		f["t"] = float(f["t"]) + delta
		var tt: float = float(f["t"]) / float(f["dur"])
		if tt >= 1.0:
			fires.remove_at(i)
			i -= 1
			continue
		var r: float = f["r"]
		var p0: Vector3 = f["p"]
		# llamas fuertes al principio que se apagan; el humo aumenta al final
		var rate: float = (18.0 + r * 16.0) * (1.0 - tt * 0.7) * load_k
		f["acc"] = float(f["acc"]) + delta * rate
		while float(f["acc"]) >= 1.0:
			f["acc"] = float(f["acc"]) - 1.0
			var a: float = randf() * TAU
			var d: float = sqrt(randf()) * r * 0.8
			var sp := p0 + Vector3(cos(a) * d, 0.15 + randf() * 0.3 * r, sin(a) * d)
			# poco humo y oscuro: que se vea el fuego, no una nube gris tapando a los soldados
			if randf() < 0.08 + tt * 0.3:
				_spawn(sp + Vector3(0, r * 1.2, 0), Vector3(randf_range(-0.3, 0.3), 1.4 + randf(), randf_range(-0.3, 0.3)), r * randf_range(0.5, 0.8), randf_range(0.8, 1.2), 0.0)
			else:
				_spawn(sp, Vector3(randf_range(-0.2, 0.2), 1.6 + randf() * 1.4, randf_range(-0.2, 0.2)), r * randf_range(0.55, 0.95), randf_range(0.45, 0.8), randf_range(1.1, 1.5) * (1.0 - tt * 0.5))
		i -= 1
	var n: int = 0
	var j: int = pos.size() - 1
	while j >= 0:
		age[j] = age[j] + delta / life[j]
		if age[j] >= 1.0:
			pos.remove_at(j); vel.remove_at(j); age.remove_at(j); life.remove_at(j); size.remove_at(j); seed.remove_at(j); heat.remove_at(j)
		else:
			pos[j] = pos[j] + vel[j] * delta
		j -= 1
	n = pos.size()
	mm.visible_instance_count = n
	for k in n:
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * size[k]), pos[k]))
		mm.set_instance_custom_data(k, Color(seed[k], age[k], heat[k], 0.0))
		mm.set_instance_color(k, Color(0.12, 0.1, 0.1, 0.5) if heat[k] <= 0.0 else Color(0.3, 0.25, 0.2, 1.0))
