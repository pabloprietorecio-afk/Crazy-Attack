class_name Fx
extends RefCounted
## Efectos de partículas: confeti, relleno, chispas, humo y fuegos artificiales.

const CONFETTI_COLORS := [Color("#FFE23B"), Color("#FF9A1F"), Color("#2EE6C8"), Color("#FF5FA2"), Color("#2FA8FF"), Color("#B6FF3B")]

static var _confetti_mesh: Mesh
static var _puff_mesh: Mesh
static var _spark_mats: Dictionary = {}


static func _vc_mat(unshaded: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = 0.4
	return m


static func confetti_mesh() -> Mesh:
	if _confetti_mesh == null:
		var b := BoxMesh.new()
		b.size = Vector3(0.14, 0.02, 0.09)
		b.material = _vc_mat(true)
		_confetti_mesh = b
	return _confetti_mesh


static func puff_mesh() -> Mesh:
	if _puff_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.12
		s.height = 0.24
		s.radial_segments = 6
		s.rings = 3
		s.material = _vc_mat(false)
		_puff_mesh = s
	return _puff_mesh


static func spark_mesh(c: Color) -> Mesh:
	var key: String = c.to_html()
	if not _spark_mats.has(key):
		var s := SphereMesh.new()
		s.radius = 0.06
		s.height = 0.12
		s.radial_segments = 6
		s.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 4.0
		s.material = m
		_spark_mats[key] = s
	return _spark_mats[key]


static func _gradient(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	var n: int = colors.size()
	for i in n:
		offs.append(float(i) / max(1, n - 1))
		cols.append(colors[i])
	g.offsets = offs
	g.colors = cols
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return g


static func burst(parent: Node, pos: Vector3, mesh: Mesh, colors: Array, amount: int, vel_min: float, vel_max: float, life: float, gravity: float = -14.0, spread: float = 70.0, scale_max: float = 1.4) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = max(1, amount)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.5
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = scale_max
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(0.75, 1))
	sc.add_point(Vector2(1, 0))
	p.scale_amount_curve = sc
	if colors.size() > 0:
		p.color_initial_ramp = _gradient(colors)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(life + 0.3, false).timeout.connect(p.queue_free)
	return p


static func confetti(parent: Node, pos: Vector3, extra: Color, amount: int = 28, power: float = 1.0) -> void:
	var cols: Array = CONFETTI_COLORS.duplicate()
	cols.append(extra)
	cols.append(extra)
	burst(parent, pos, confetti_mesh(), cols, amount, 3.0 * power, 8.0 * power, 1.1, -11.0, 80.0)
	burst(parent, pos, puff_mesh(), [Color("#EDEAE4"), Color("#C9C5BE"), extra], int(amount / 3), 1.5 * power, 4.0 * power, 0.6, -6.0, 90.0, 1.6)


static func sparks(parent: Node, pos: Vector3, c: Color, amount: int = 24) -> void:
	burst(parent, pos, spark_mesh(c), [], amount, 4.0, 10.0, 0.45, -4.0, 180.0, 1.0)


static func smoke(parent: Node, pos: Vector3, amount: int = 12) -> void:
	burst(parent, pos, puff_mesh(), [Color("#9a9a9a"), Color("#bdbdbd"), Color("#7a7a7a")], amount, 0.8, 2.5, 0.9, 1.5, 120.0, 2.4)


static func plastic_bits(parent: Node, pos: Vector3, amount: int = 6) -> void:
	burst(parent, pos, confetti_mesh(), [Color("#3FBF3F"), Color("#2A8F30")], amount, 2.0, 4.5, 0.6, -14.0, 60.0, 1.0)


static func firework(parent: Node, pos: Vector3) -> void:
	var c: Color = CONFETTI_COLORS[randi() % CONFETTI_COLORS.size()]
	burst(parent, pos, spark_mesh(c), [], 40, 6.0, 9.0, 1.0, -3.0, 180.0, 1.2)
