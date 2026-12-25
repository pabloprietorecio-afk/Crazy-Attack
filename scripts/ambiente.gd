class_name Ambiente
extends Node3D
## Lo que flota en el aire (o en el agua) alrededor de la cámara en los rincones nuevos del 6 dic:
## nevada en la montaña de hielo, motas de polvo de cristal que brillan en la caverna, y burbujas y
## nieve marina en el fondo marino. Partículas de CPU (baratas en el móvil) en una caja que sigue a
## la cámara; las partículas se quedan en el mundo (local_coords = false).

const THEMES := ["hielo", "caverna", "fondo_marino", "bano", "mercado", "aldea", "japones", "bosque_luz", "egipto", "museo", "navidad", "cine", "encantada", "volcan", "cocina", "fabrica", "libreria", "polo", "cojines", "cuarto", "relojero", "selva", "jardin"]

static var density := 1.0
var _cam_ref: Camera3D = null


static func has(theme: String) -> bool:
	return THEMES.has(theme)


func setup(theme: String) -> void:
	match theme:
		"hielo", "mercado", "aldea", "polo":
			_layer(460, 5.0, Vector3(26, 10, 22), Vector3(0, 4, -26), Vector3(0.6, -1, 0.1), 1.2, 2.4, 0.1, 0.18, Color(1, 1, 1, 0.95), 0.0, false)
			_layer(140, 4.0, Vector3(30, 10, 26), Vector3(0, 6, -32), Vector3(1.0, -1, 0.0), 2.0, 3.5, 0.18, 0.28, Color(1, 1, 1, 0.75), 0.0, false)
		"caverna":
			_dome(Color("#2A2240"), Color("#0C0A14"), 0.0)
			_layer(160, 9.0, Vector3(22, 5, 22), Vector3(0, 0, -26), Vector3(0.2, 0.3, 0.0), 0.15, 0.4, 0.06, 0.12, Color(0.75, 0.6, 1.0, 0.9), 2.5, false)
			_layer(80, 9.0, Vector3(22, 5, 22), Vector3(0, 0, -26), Vector3(-0.2, 0.2, 0.1), 0.1, 0.3, 0.05, 0.1, Color(0.4, 0.95, 1.0, 0.9), 2.5, false)
		"japones":
			_layer(115, 7.0, Vector3(17, 7, 18), Vector3(0, 5, -19), Vector3(0.65,-0.5,0.12), 0.6, 1.7, 0.10, 0.19, Color("#ffbcd4"), 0.12, false)
		"bosque_luz", "selva", "jardin":
			_layer(85, 7.5, Vector3(20, 6, 20), Vector3(0,1,-17), Vector3(0.25,0.4,0), 0.12, 0.42, 0.06, 0.12, Color("#d0ff8d"), 1.6, false)
		"volcan":
			_layer(90, 5.0, Vector3(16, 5, 22), Vector3(0,-1,-19), Vector3(0.3,1,0), 0.8, 1.8, 0.05, 0.12, Color("#ff9958"), 1.7, false)
		"cocina", "fabrica":
			_layer(40, 4.0, Vector3(13, 3, 18), Vector3(0,1,-18), Vector3(0.15,1,0), 0.25, 0.9, 0.16, 0.36, Color(1,0.92,0.8,0.18), 0.0, false)
		"egipto", "museo", "navidad", "cine", "encantada", "libreria", "cojines", "cuarto", "relojero":
			_layer(75, 8.0, Vector3(14, 6, 18), Vector3(0,2,-20), Vector3(0.4,-0.2,0), 0.05, 0.3, 0.035, 0.085, Color(1,0.84,0.64,0.66), 0.35, false)
		"bano":
			# pompas de jabón que suben despacio desde la bañera
			_layer(70, 8.0, Vector3(22, 6, 22), Vector3(-6, 0, -26), Vector3(0.2, 1, 0), 0.4, 0.9, 0.25, 0.6, Color(0.92, 0.97, 1.0, 0.75), 0.4, true)
		"fondo_marino":
			_dome(Color("#1A7CAA"), Color("#8EE4F6"), 1.0)
			_layer(110, 6.0, Vector3(24, 8, 22), Vector3(0, -2, -26), Vector3(0, 1, 0), 2.0, 3.6, 0.1, 0.28, Color(0.85, 0.97, 1.0, 0.8), 0.6, true)
			_layer(240, 8.0, Vector3(24, 8, 22), Vector3(0, 0, -26), Vector3(0.3, -0.2, 0.1), 0.15, 0.4, 0.04, 0.08, Color(0.85, 0.95, 0.9, 0.55), 0.0, false)


func _layer(n: int, life: float, box: Vector3, at: Vector3, dir: Vector3, v0: float, v1: float, s0: float, s1: float, c: Color, glow: float, bubble: bool) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, roundi(n * density))
	p.lifetime = life
	p.preprocess = life * density
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.position = at
	p.direction = dir.normalized()
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.visibility_aabb = AABB(-box - Vector3(0, 40, 0), box * 2.0 + Vector3(0, 80, 0))
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _dot_tex(bubble)
	m.albedo_color = c
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


## Fondo que rodea la cámara (bajo el agua o dentro de la cueva no hay cielo): degradado del color
## de la niebla, abajo, al de arriba; bajo el agua, con la superficie que ondula y brilla.
func _dome(low: Color, top: Color, surface: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 360.0
	sm.height = 720.0
	sm.radial_segments = 24
	sm.rings = 12
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never;
uniform vec3 low : source_color;
uniform vec3 top : source_color;
uniform float surface = 0.0;
varying vec3 dir;
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	float y = clamp(dir.y, -0.2, 1.0);
	float t = smoothstep(0.02, 0.75, y);
	vec3 c = mix(low, top, t);
	if (surface > 0.0) {
		vec2 p = dir.xz / max(dir.y, 0.08) * 3.0;
		float w = sin(p.x * 2.1 + TIME * 0.8) * sin(p.y * 1.7 - TIME * 0.6) + sin((p.x + p.y) * 1.3 + TIME * 1.1) * 0.5;
		c += vec3(0.6, 0.9, 1.0) * smoothstep(0.7, 1.4, w) * smoothstep(0.25, 0.8, y) * 0.35 * surface;
	}
	ALBEDO = c;
}
"""
	m.shader = sh
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("top", top)
	m.set_shader_parameter("surface", surface)
	m.render_priority = -100
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.0
	add_child(mi)


static var _dots: Dictionary = {}


## Punto blando (copo o mota) o burbuja (anillo con brillo) dibujado por código
static func _dot_tex(bubble: bool) -> ImageTexture:
	if _dots.has(bubble):
		return _dots[bubble]
	var n: int = 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx: float = (x + 0.5) / n * 2.0 - 1.0
			var dy: float = (y + 0.5) / n * 2.0 - 1.0
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float
			if bubble:
				a = clampf(1.0 - absf(r - 0.82) * 8.0, 0.0, 1.0) * 0.9 + clampf(1.0 - r, 0.0, 1.0) * 0.15
				var hl: float = clampf(1.0 - Vector2(dx + 0.35, dy + 0.35).length() * 5.0, 0.0, 1.0)
				a = maxf(a, hl)
			else:
				a = clampf(1.0 - r, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_dots[bubble] = t
	return t


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	global_position = Vector3(cam.global_position.x, 0.0, cam.global_position.z)
