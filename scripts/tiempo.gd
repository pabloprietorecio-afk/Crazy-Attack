class_name Tiempo
extends Node3D
## Lo que cae o sube por el aire en algunos rincones (6 dic 2026): copos de nieve en el Polo Norte
## y ceniza con chispas en el volcán. Las partículas salen de una caja que va delante de la
## cámara (no se mueven con ella: se quedan en el mundo), así que bastan unas pocas para que
## siempre se vean alrededor del pelotón.

var kind: String = "nieve"
var _parts: Array = []


func _ready() -> void:
	if kind == "nieve":
		_parts.append(_make(Color(1, 1, 1, 0.95), 360, 6.0, Vector3(0, -1, 0), 2.6, 4.0, 0.05, 0.11, Vector3(0.4, -1.2, 0.0)))
	else:
		_parts.append(_make(Color(0.3, 0.27, 0.28, 0.75), 160, 7.0, Vector3(0, -1, 0), 0.6, 1.2, 0.04, 0.09, Vector3(0.3, -0.25, 0.0)))
		_parts.append(_make(Color(3.0, 1.2, 0.3, 1.0), 70, 3.5, Vector3(0, 1, 0), 2.0, 4.5, 0.06, 0.12, Vector3(0.0, 0.6, 0.0), true))


func _make(c: Color, amount: int, life: float, dir: Vector3, v0: float, v1: float, s0: float, s1: float, grav: Vector3, glow: bool = false) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 9, 15)
	pm.direction = dir
	pm.spread = 25.0
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = grav
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = s0
	pm.scale_max = s1
	var grad := Gradient.new()
	grad.set_color(0, Color(c.r, c.g, c.b, 0.0))
	grad.set_color(1, Color(c.r, c.g, c.b, 0.0))
	grad.add_point(0.12, c)
	grad.add_point(0.8, c)
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = RinconesTanda7._puff_tex()
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd: Vector3 = -cam.global_transform.basis.z
	var at: Vector3 = cam.global_position + fwd * 33.0
	for p in _parts:
		(p as GPUParticles3D).global_position = at
