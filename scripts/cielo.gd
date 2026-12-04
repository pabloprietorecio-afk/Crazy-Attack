class_name Cielo
extends Node3D
## Cielo vivo de los rincones al aire libre (ronda 16; Pablo, 4 dic: «en lo que sea cielo, poner
## una nubecita, algún sol»; «el sol y las nubes se pueden ir moviendo y puede venir alguna nube
## de tormenta, algún rayo, dar algo de vistosidad a los escenarios»).
##
## La cámara del juego mira muy hacia abajo: el cielo de verdad apenas se ve. Por eso este cielo
## va pegado a la cámara, como un telón pintado muy al fondo (a unos 350 m, detrás de todo el
## decorado): degradado de azul, sol de dibujos con rayos que giran, nubes de algodón que van de
## lado y, de vez en cuando, una nube de tormenta con cortina de lluvia, rayos, un destello suave y
## su trueno. Se ve en los huecos del decorado (entre edificios, encima del seto, tras los cristales
## del invernadero) y mucho más en la pelea del jefe.
##
## Destellos: suaves y nunca más de dos seguidos (cada rayo da un parpadeo doble y los rayos van
## separados al menos 2,5 s).

const DEPTH := 345.0      # distancia del sol y de las nubes (la cámara ve hasta 400 m)
const DOME_R := 385.0     # telón del fondo
const N_CLOUDS := 8

## Colores de cada rincón: arriba, abajo (= niebla, para que el decorado lejano se funda) y nubes
const SKIES := {
	"arenero": {"top": "#2A8FE6", "low": "#CDE9FF", "lit": "#FFFFFF", "shade": "#C9DDF4"},
	"ciudad": {"top": "#3593EA", "low": "#D4EBFF", "lit": "#FFFFFF", "shade": "#C4D6F0"},
	"selva": {"top": "#3D9FE2", "low": "#D3EEF2", "lit": "#FFFFFF", "shade": "#CBDFEA"},
	# tanda 4: rincones nuevos
	"playa": {"top": "#1C86E8", "low": "#CFF1FF", "lit": "#FFFFFF", "shade": "#C6E2F6"},
	"jardin": {"top": "#3296EC", "low": "#DDF2FF", "lit": "#FFFFFF", "shade": "#CCDDF0"},
	# el cuarto de los astronautas: cielo de noche con estrellas, planetas y estrellas fugaces
	# (sin sol, sin nubes y sin tormentas)
	"espacio": {"top": "#070A26", "low": "#1E1F5E", "lit": "#FFFFFF", "shade": "#FFFFFF", "night": true},
}

var cam: Camera3D
var env: Environment
var sun_light: DirectionalLight3D
var sfx: Node
var theme: String = "arenero"
var rng := RandomNumberGenerator.new()

var _t: float = 0.0
var _dome_mat: ShaderMaterial
var _sun: MeshInstance3D
var _sun_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _clouds: Array = []
var _storm: Dictionary = {}
var _storm_cd: float = 0.0
var _flash: float = 0.0
var _strikes: Array = []   # rayos en pantalla: {node, t, life}
var _thunders: Array = []  # truenos pendientes: segundos que faltan
var _amb0: float = -1.0
var _sun0: float = -1.0
var _sun_x0: float = 0.0
var _tan_v: float = 0.9
var _tan_h: float = 0.49
var _night: bool = false
var _planets: Array = []   # de noche: {node, fx, fy, d, v, spin}
var _shooting: Array = []  # estrellas fugaces: {node, t, life, from, dir}
var _shoot_cd: float = 3.0

static var _shaders: Dictionary = {}
static var _cloud_meshes: Array = []


static func outdoor(th: String) -> bool:
	return SKIES.has(th)


func setup(camera: Camera3D, environment: Environment, light: DirectionalLight3D, sounds: Node, th: String, seed_v: int) -> void:
	cam = camera
	env = environment
	sun_light = light
	sfx = sounds
	theme = th
	rng.seed = seed_v
	_amb0 = env.ambient_light_energy if env else -1.0
	_sun0 = light.light_energy if light else -1.0
	var pal: Dictionary = SKIES[th]
	if env:
		env.background_color = Color(pal["low"])
	_night = bool(pal.get("night", false))
	_build_dome(pal)
	if _night:
		_dome_mat.set_shader_parameter("stars", 1.0)
		_build_planets()
		_shoot_cd = rng.randf_range(2.0, 5.0)
		return
	_build_sun()
	_build_clouds(pal)
	# la primera tormenta llega pronto (para que se vea en casi todas las misiones)
	_storm_cd = rng.randf_range(14.0, 32.0)
	_sun_x0 = rng.randf_range(0.22, 0.4) * (-1.0 if rng.randf() < 0.5 else 1.0)


## Para las pruebas: la nube de tormenta entra ya
func force_storm() -> void:
	if _storm.is_empty():
		_storm_cd = 0.0


## Para las pruebas: un rayo ya (si hay tormenta)
func test_strike() -> void:
	if not _storm.is_empty():
		_strike((_storm["node"] as Node3D).position, float(_storm["s"]))
		_storm["next"] = 3.0


## Al cambiar de nivel: deja la luz como estaba (por si se va a mitad de un destello) y suelta el
## entorno, que el nivel nuevo ya ha puesto a su gusto
func release() -> void:
	if env and _amb0 >= 0.0:
		env.ambient_light_energy = _amb0
	if sun_light and is_instance_valid(sun_light) and _sun0 >= 0.0:
		sun_light.light_energy = _sun0
	env = null
	sun_light = null
	cam = null


# ------------------------------------------------------------ piezas

static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


func _build_dome(pal: Dictionary) -> void:
	_dome_mat = ShaderMaterial.new()
	_dome_mat.shader = _shader("dome", """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, shadows_disabled, ambient_light_disabled;
uniform vec4 top_col : source_color;
uniform vec4 low_col : source_color;
uniform vec4 storm_col : source_color = vec4(0.42, 0.47, 0.58, 1.0);
uniform float tan_v = 0.9;
uniform float storm = 0.0;
uniform float flash = 0.0;
uniform float stars = 0.0;
uniform float time = 0.0;
varying vec3 ldir;
void vertex() { ldir = VERTEX; }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec3 d = normalize(ldir);
	// altura en la pantalla: -1 abajo, 1 arriba (el telón va girado con la cámara)
	float f = (d.y / max(-d.z, 0.05)) / tan_v;
	float k = smoothstep(0.05, 0.95, f);
	vec3 c = mix(low_col.rgb, top_col.rgb, k);
	c = mix(c, storm_col.rgb, storm * (0.25 + 0.35 * k));
	c += flash * vec3(0.55, 0.6, 0.7);
	if (stars > 0.0) {
		// de noche: estrellas que titilan (en dos tamaños) y una nebulosa morada
		vec2 sp = vec2(d.x / max(-d.z, 0.05), d.y / max(-d.z, 0.05)) * 60.0;
		vec2 cell = floor(sp);
		vec2 fr = fract(sp) - 0.5;
		float r1 = hh(cell);
		vec2 off = vec2(hh(cell + 7.3), hh(cell + 3.1)) - 0.5;
		float dd = length(fr - off * 0.6);
		float big = step(0.93, r1);
		float tw = 0.6 + 0.4 * sin(time * (1.5 + r1 * 4.0) + r1 * 40.0);
		float st = (1.0 - smoothstep(0.02, 0.06 + big * 0.06, dd)) * step(0.72, r1) * tw;
		vec3 scol = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.95, 0.7), hh(cell + 1.7));
		float neb = smoothstep(0.35, 1.0, sin(sp.x * 0.05 + sp.y * 0.03) * 0.5 + sin(sp.x * 0.021 - sp.y * 0.05 + 1.3) * 0.5);
		c += vec3(0.32, 0.12, 0.45) * neb * 0.45 * k;
		c += scol * st * (1.4 + big * 1.6) * smoothstep(-0.2, 0.4, f);
	}
	ALBEDO = c;
}
""")
	_dome_mat.set_shader_parameter("top_col", Color(pal["top"]))
	_dome_mat.set_shader_parameter("low_col", Color(pal["low"]))
	var sm := SphereMesh.new()
	sm.radius = DOME_R
	sm.height = DOME_R * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = _dome_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)


func _build_sun() -> void:
	_sun_mat = ShaderMaterial.new()
	_sun_mat.shader = _shader("sun", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float spin = 0.0;
uniform float hide = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float seg = 6.2831853 / 12.0;
	float idx = floor(a / seg);
	float u = abs(mod(a, seg) - seg * 0.5) / (seg * 0.5);
	float len = mod(idx, 2.0) < 1.0 ? 0.97 : 0.78;
	float w = 0.62 * (1.0 - clamp((r - 0.44) / (len - 0.44), 0.0, 1.0));
	float ray = (1.0 - smoothstep(w - 0.06, w + 0.02, u)) * step(0.4, r) * (1.0 - smoothstep(len - 0.02, len, r));
	float disc = 1.0 - smoothstep(0.405, 0.425, r);
	float rim = smoothstep(0.3, 0.41, r);
	float halo = (1.0 - smoothstep(0.42, 1.0, r)) * 0.3;
	vec3 core = mix(vec3(1.0, 0.95, 0.55), vec3(1.0, 0.74, 0.22), rim);
	vec3 c = core * 1.55 * disc + vec3(1.0, 0.82, 0.3) * 1.25 * ray * (1.0 - disc) + vec3(1.0, 0.93, 0.66) * halo * (1.0 - disc) * (1.0 - ray);
	ALBEDO = c;
	ALPHA = clamp(max(disc, max(ray * 0.92, halo)), 0.0, 1.0) * (1.0 - hide);
}
""")
	var q := QuadMesh.new()
	q.size = Vector2(80.0, 80.0)
	_sun = MeshInstance3D.new()
	_sun.mesh = q
	_sun.material_override = _sun_mat
	_sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sun.extra_cull_margin = 16384.0
	add_child(_sun)


func _cloud_shader() -> Shader:
	return _shader("cloud", """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, ambient_light_disabled;
uniform vec4 lit : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.78, 0.85, 0.95, 1.0);
uniform float flash = 0.0;
uniform float alpha_k = 1.0;
varying vec3 ln;
void vertex() { ln = NORMAL; }
void fragment() {
	vec3 n = normalize(ln);
	// dos tonos de dibujo: arriba al sol, abajo en sombra, con un borde claro
	float k = smoothstep(-0.05, 0.45, n.y * 0.8 + n.x * 0.2);
	vec3 c = mix(shade.rgb, lit.rgb, k);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	c += rim * 0.12 * lit.rgb;
	c += flash * vec3(1.1, 1.15, 1.3);
	ALBEDO = c * COLOR.rgb;
}
""")


## Nubes de algodón hechas con elipsoides (planas por abajo): tres formas
static func cloud_meshes() -> Array:
	if not _cloud_meshes.is_empty():
		return _cloud_meshes
	var shapes := [
		[[0, 0, 0, 13, 9], [-11, -2, 2, 9, 6.5], [11, -2.5, 1, 10, 6], [3, 4, -1, 8, 7], [-4, -4, 3, 15, 4.5], [7, -4.5, 3, 12, 4]],
		[[0, 0, 0, 10, 8], [-9, -1.5, 1, 8, 6], [9, -2, 2, 7, 5.5], [-2, -4, 3, 13, 4]],
		[[0, 1, 0, 9, 9], [-10, -1, 1, 10, 6.5], [10, -1, 2, 9, 6.5], [-19, -3, 2, 6, 4], [18, -3, 1, 6, 4], [0, -4, 3, 20, 4]],
	]
	for sh in shapes:
		var parts: Array = []
		for e in sh:
			parts.append(MeshKit.ellip(Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[3] * 0.55), Color.WHITE, Vector3.ZERO, MeshKit.MATTE, 16))
		_cloud_meshes.append(MeshKit.merge([[parts, MeshKit.MATTE, null]]))
	return _cloud_meshes


func _build_clouds(pal: Dictionary) -> void:
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = _cloud_shader()
	_cloud_mat.set_shader_parameter("lit", Color(pal["lit"]))
	_cloud_mat.set_shader_parameter("shade", Color(pal["shade"]))
	var meshes: Array = cloud_meshes()
	for i in N_CLOUDS:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % meshes.size()]
		mi.material_override = _cloud_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		add_child(mi)
		# repartidas a lo ancho y en la franja de arriba de la pantalla; las de arriba, más grandes
		var fy: float = rng.randf_range(0.66, 0.86)
		_clouds.append({"node": mi, "fx": lerpf(-1.4, 1.4, (float(i) + rng.randf_range(0.1, 0.9)) / float(N_CLOUDS)),
			"fy": fy, "d": DEPTH - rng.randf_range(0.0, 30.0), "v": rng.randf_range(0.006, 0.016) * (1.0 if rng.randf() < 0.8 else -1.0),
			"s": rng.randf_range(1.4, 2.0), "bob": rng.randf_range(0.0, TAU)})


# ------------------------------------------------------------ cada fotograma

## Fracción de pantalla (x: -1 izquierda, 1 derecha; y: -1 abajo, 1 arriba) a punto local a `d` m
func _at(fx: float, fy: float, d: float) -> Vector3:
	return Vector3(fx * _tan_h * d, fy * _tan_v * d, -d)


func step(delta: float) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	_t += delta
	global_transform = cam.global_transform
	# encuadre de la cámara (vertical con KEEP_WIDTH: crece en los móviles alargados)
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	_tan_h = tan(deg_to_rad(cam.fov * 0.5))
	_tan_v = _tan_h * (vp.y / maxf(vp.x, 1.0))
	_dome_mat.set_shader_parameter("tan_v", _tan_v)
	if _night:
		_dome_mat.set_shader_parameter("time", _t)
		_step_night(delta)
		return
	# sol: cruza el cielo muy despacio y gira los rayos
	var sx: float = _sun_x0 + sin(_t * 0.02) * 0.18
	# delante de las nubes blancas (que pasan por detrás) y detrás de la de tormenta, que lo tapa
	_sun.position = _at(sx, 0.79 + sin(_t * 0.05) * 0.015, DEPTH - 45.0)
	_sun_mat.set_shader_parameter("spin", _t * 0.18)
	var pulse: float = 1.0 + sin(_t * 1.6) * 0.025
	_sun.scale = Vector3.ONE * pulse
	# nubes: de lado, cada una a su paso, y vuelven a entrar por el otro lado
	for c in _clouds:
		var fx: float = float(c["fx"]) + float(c["v"]) * delta
		if fx > 1.6:
			fx = -1.6
		elif fx < -1.6:
			fx = 1.6
		c["fx"] = fx
		var n: Node3D = c["node"]
		n.position = _at(fx, float(c["fy"]) + sin(_t * 0.2 + float(c["bob"])) * 0.006, float(c["d"]))
		n.scale = Vector3.ONE * float(c["s"])
	_step_storm(delta)


# ------------------------------------------------------------ tormenta

func _step_storm(delta: float) -> void:
	var stormy: float = 0.0
	if _storm.is_empty():
		_storm_cd -= delta
		if _storm_cd <= 0.0:
			_start_storm()
	if not _storm.is_empty():
		var st: Dictionary = _storm
		var tt: float = float(st["t"]) + delta
		st["t"] = tt
		var dur: float = float(st["dur"])
		# entra por un lado, se para cerca del centro y se va por el otro
		var k_in: float = clampf(tt / 7.0, 0.0, 1.0)
		var k_out: float = clampf((tt - (dur - 7.0)) / 7.0, 0.0, 1.0)
		var side: float = float(st["side"])
		var fx: float = lerpf(side * 1.7, float(st["stop"]), _ease(k_in))
		fx = lerpf(fx, -side * 1.7, _ease(k_out))
		stormy = minf(k_in, 1.0 - k_out)
		var n: Node3D = st["node"]
		n.position = _at(fx, float(st["fy"]), DEPTH - 70.0)
		var rain: Node3D = st["rain"]
		rain.position = n.position + Vector3(0, -30.0 * float(st["s"]), 3.0)
		(st["rain_mat"] as ShaderMaterial).set_shader_parameter("amount", stormy)
		(st["rain_mat"] as ShaderMaterial).set_shader_parameter("time", _t)
		# rayos mientras está entera en el cielo
		if stormy > 0.95:
			st["next"] = float(st["next"]) - delta
			if float(st["next"]) <= 0.0:
				st["next"] = rng.randf_range(2.5, 4.5)
				_strike(n.position, float(st["s"]))
		if tt >= dur:
			n.queue_free()
			rain.queue_free()
			_storm = {}
			_storm_cd = rng.randf_range(45.0, 75.0)
	# los rayos: parpadeo doble y fuera
	var done: Array = []
	for s in _strikes:
		var lt: float = float(s["t"]) + delta
		s["t"] = lt
		var on: bool = lt < 0.07 or (lt > 0.11 and lt < 0.2)
		(s["node"] as Node3D).visible = on
		if lt > 0.11 and not s.get("re", false):
			s["re"] = true
			_flash = maxf(_flash, 0.75)
		if lt > 0.25:
			(s["node"] as Node3D).queue_free()
			done.append(s)
	for s in done:
		_strikes.erase(s)
	_flash = maxf(_flash - delta * 6.0, 0.0)
	# truenos que llegan después del destello
	var i: int = _thunders.size() - 1
	while i >= 0:
		_thunders[i] = float(_thunders[i]) - delta
		if float(_thunders[i]) <= 0.0:
			_thunders.remove_at(i)
			if sfx:
				sfx.call("play", "trueno", -7.0, rng.randf_range(0.85, 1.1), 0.5)
		i -= 1
	_dome_mat.set_shader_parameter("storm", stormy * 0.85)
	_dome_mat.set_shader_parameter("flash", _flash * 0.3)
	_cloud_mat.set_shader_parameter("flash", _flash * 0.12)
	if not _storm.is_empty():
		(_storm["mat"] as ShaderMaterial).set_shader_parameter("flash", _flash * 0.55)
	# el sol se tapa un poco si la tormenta le pasa por delante
	var hide: float = 0.0
	if not _storm.is_empty():
		var dx: float = absf((_storm["node"] as Node3D).position.x / (DEPTH - 70.0) / _tan_h - _sun.position.x / (DEPTH - 45.0) / _tan_h)
		hide = (1.0 - smoothstep(0.15, 0.45, dx)) * 0.6 * stormy
	_sun_mat.set_shader_parameter("hide", hide)
	# la luz casi no baja con la tormenta (a Pablo le gusta luminoso); el destello aclara la escena
	if env and _amb0 >= 0.0:
		env.ambient_light_energy = _amb0 * (1.0 - 0.06 * stormy) + _flash * 0.3
	if sun_light and is_instance_valid(sun_light) and _sun0 >= 0.0:
		sun_light.light_energy = _sun0 * (1.0 - 0.1 * stormy)


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


func _start_storm() -> void:
	var meshes: Array = cloud_meshes()
	var mat := ShaderMaterial.new()
	mat.shader = _cloud_shader()
	mat.set_shader_parameter("lit", Color("#8790A6"))
	mat.set_shader_parameter("shade", Color("#3F475D"))
	var mi := MeshInstance3D.new()
	mi.mesh = meshes[0]
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	var s: float = rng.randf_range(3.3, 3.8)
	mi.scale = Vector3(s, s * 0.85, s)
	add_child(mi)
	# cortina de lluvia debajo
	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = _shader("rain", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float amount = 0.0;
uniform float time = 0.0;
float h(float x) { return fract(sin(x * 91.7) * 4375.85); }
void fragment() {
	vec2 uv = UV;
	float col = floor(uv.x * 22.0);
	float fx = fract(uv.x * 22.0 + uv.y * 0.6);
	float sp = 1.6 + h(col) * 0.8;
	float y = fract(uv.y * 3.0 - time * sp + h(col + 3.0));
	float streak = (1.0 - smoothstep(0.0, 0.18, abs(fx - 0.5))) * smoothstep(0.0, 0.25, y) * (1.0 - smoothstep(0.45, 0.6, y));
	float edge = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x) * smoothstep(1.0, 0.7, uv.y) * smoothstep(0.0, 0.1, uv.y);
	ALBEDO = vec3(0.72, 0.78, 0.9);
	ALPHA = (streak * 0.8 + 0.16) * edge * amount;
}
""")
	var q := QuadMesh.new()
	q.size = Vector2(40.0 * s, 55.0 * s)
	var rain := MeshInstance3D.new()
	rain.mesh = q
	rain.material_override = rain_mat
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.extra_cull_margin = 16384.0
	add_child(rain)
	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	_storm = {"node": mi, "mat": mat, "rain": rain, "rain_mat": rain_mat, "t": 0.0, "dur": rng.randf_range(22.0, 28.0),
		"side": side, "stop": side * rng.randf_range(0.05, 0.35), "fy": rng.randf_range(0.76, 0.82), "s": s, "next": 0.8}


## Un rayo: línea quebrada con una o dos ramas, de la panza de la nube hacia el horizonte
func _strike(from: Vector3, s: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := from + Vector3(rng.randf_range(-12.0, 12.0) * s * 0.5, -4.0 * s, 4.0)
	var bottom_y: float = from.y - rng.randf_range(150.0, 200.0)
	var pts: Array = [top]
	var p: Vector3 = top
	var segs: int = 9
	for k in segs:
		p = Vector3(p.x + rng.randf_range(-14.0, 14.0), lerpf(top.y, bottom_y, float(k + 1) / float(segs)), p.z)
		pts.append(p)
	_bolt_strip(st, pts, 5.0)
	for b in rng.randi_range(1, 2):
		var at: int = rng.randi_range(2, 5)
		var q: Vector3 = pts[at]
		var br: Array = [q]
		var dir: float = -1.0 if rng.randf() < 0.5 else 1.0
		for k in 3:
			q = q + Vector3(dir * rng.randf_range(8.0, 16.0), -rng.randf_range(12.0, 20.0), 0.0)
			br.append(q)
		_bolt_strip(st, br, 2.6)
	var m := ShaderMaterial.new()
	m.shader = _shader("bolt", """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(3.2, 3.2, 3.6); }
""")
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	# halo: la misma línea, tres veces más ancha y medio transparente
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bolt_strip(hs, pts, 16.0)
	var hm := ShaderMaterial.new()
	hm.shader = _shader("bolt_halo", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(0.55, 0.65, 1.0); ALPHA = 0.5; }
""")
	var halo := MeshInstance3D.new()
	halo.mesh = hs.commit()
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = 16384.0
	halo.position.z = 1.0
	mi.add_child(halo)
	_strikes.append({"node": mi, "t": 0.0})
	_flash = 1.0
	_thunders.append(rng.randf_range(0.5, 1.2))


## Tira plana (de cara a la cámara: el cielo va girado con ella) a lo largo de una línea quebrada
static func _bolt_strip(st: SurfaceTool, pts: Array, w: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d: Vector3 = (b - a).normalized()
		var side := Vector3(-d.y, d.x, 0.0) * w * 0.5
		var wb: float = w * (0.55 if i == pts.size() - 2 else 1.0)
		var side_b := Vector3(-d.y, d.x, 0.0) * wb * 0.5
		st.add_vertex(a - side)
		st.add_vertex(a + side)
		st.add_vertex(b + side_b)
		st.add_vertex(a - side)
		st.add_vertex(b + side_b)
		st.add_vertex(b - side_b)


# ------------------------------------------------------------ noche (rincón del espacio)

## Planetas pintados en el telón: uno grande con anillos, una luna con cráteres y uno pequeño
func _build_planets() -> void:
	var sh := _shader("planet", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 a_col : source_color;
uniform vec4 b_col : source_color;
uniform float ring = 0.0;
uniform float craters = 0.0;
uniform float spin = 0.0;
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rr = ring > 0.5 ? 0.55 : 0.9;
	float r = length(p) / rr;
	vec3 c = vec3(0.0);
	float a = 0.0;
	// anillo por detrás (la mitad de arriba la tapa el planeta)
	vec2 q = vec2(p.x * cos(0.35) + p.y * sin(0.35), (-p.x * sin(0.35) + p.y * cos(0.35)) * 3.4);
	float rd = length(q);
	float ringm = ring * step(0.72, rd) * (1.0 - step(0.98, rd)) * (0.75 + 0.25 * sin(rd * 60.0));
	if (r < 1.0) {
		vec2 n = p / rr;
		float band = sin(n.y * 9.0 + sin(n.x * 3.0 + spin) * 0.8);
		c = mix(a_col.rgb, b_col.rgb, smoothstep(-0.2, 0.4, band));
		if (craters > 0.5) {
			c = mix(vec3(0.86, 0.86, 0.9), vec3(0.62, 0.62, 0.72), smoothstep(0.3, 0.7, hh(floor(n * 5.0))));
			vec2 g = fract(n * 3.0) - 0.5;
			c *= 1.0 - 0.25 * (1.0 - smoothstep(0.12, 0.2, length(g)));
		}
		float lit = clamp(0.35 + dot(normalize(vec3(n, sqrt(max(1.0 - dot(n, n), 0.0)))), normalize(vec3(-0.6, 0.6, 0.6))), 0.18, 1.2);
		c *= lit;
		c += vec3(0.5, 0.6, 1.0) * pow(r, 6.0) * 0.5;
		a = 1.0;
		// la mitad de abajo del anillo pasa por delante del planeta
		if (ringm > 0.0 && q.y > 0.0) { c = mix(c, vec3(0.96, 0.9, 0.75), 0.9); }
	} else if (ringm > 0.0) {
		c = vec3(0.92, 0.85, 0.7) * 0.9;
		a = 0.95;
	} else {
		// halo
		a = (1.0 - smoothstep(1.0, 1.25, r)) * 0.35;
		c = b_col.rgb * 1.2;
	}
	ALBEDO = c;
	ALPHA = a;
}
""")
	var defs := [
		{"a": "#FF9A5C", "b": "#FFD79A", "ring": 1.0, "craters": 0.0, "size": 150.0, "fx": rng.randf_range(0.35, 0.6) * (-1.0 if rng.randf() < 0.5 else 1.0), "fy": 0.74, "d": DEPTH - 30.0},
		{"a": "#E6E6EE", "b": "#B9B9C9", "ring": 0.0, "craters": 1.0, "size": 58.0, "fx": 0.0, "fy": 0.86, "d": DEPTH - 50.0},
		{"a": "#6FD8FF", "b": "#3A7BE0", "ring": 0.0, "craters": 0.0, "size": 34.0, "fx": 0.0, "fy": 0.66, "d": DEPTH - 60.0},
	]
	defs[1]["fx"] = -float(defs[0]["fx"]) * 0.9
	defs[2]["fx"] = float(defs[0]["fx"]) * -0.2
	for dd in defs:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("a_col", Color(dd["a"]))
		m.set_shader_parameter("b_col", Color(dd["b"]))
		m.set_shader_parameter("ring", dd["ring"])
		m.set_shader_parameter("craters", dd["craters"])
		var q := QuadMesh.new()
		q.size = Vector2(float(dd["size"]), float(dd["size"]))
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		add_child(mi)
		_planets.append({"node": mi, "mat": m, "fx": dd["fx"], "fy": dd["fy"], "d": dd["d"], "v": rng.randf_range(0.002, 0.005), "ph": rng.randf_range(0, TAU)})


func _step_night(delta: float) -> void:
	for pl in _planets:
		var n: Node3D = pl["node"]
		n.position = _at(float(pl["fx"]) + sin(_t * float(pl["v"]) + float(pl["ph"])) * 0.06, float(pl["fy"]) + sin(_t * 0.05 + float(pl["ph"])) * 0.01, float(pl["d"]))
		(pl["mat"] as ShaderMaterial).set_shader_parameter("spin", _t * 0.05)
	# estrellas fugaces cada pocos segundos: cruzan la parte de arriba en diagonal
	_shoot_cd -= delta
	if _shoot_cd <= 0.0:
		_shoot_cd = rng.randf_range(3.5, 8.0)
		_shoot_star()
	var done: Array = []
	for s in _shooting:
		var lt: float = float(s["t"]) + delta
		s["t"] = lt
		var k: float = lt / float(s["life"])
		var n2: Node3D = s["node"]
		var from: Vector2 = s["from"]
		var dir: Vector2 = s["dir"]
		var at: Vector2 = from + dir * k
		n2.position = _at(at.x, at.y, DEPTH - 80.0)
		n2.rotation = Vector3(0, 0, atan2(dir.y * _tan_v, dir.x * _tan_h))
		(s["mat"] as ShaderMaterial).set_shader_parameter("fade", sin(clampf(k, 0.0, 1.0) * PI))
		if k >= 1.0:
			n2.queue_free()
			done.append(s)
	for s in done:
		_shooting.erase(s)


func _shoot_star() -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("shoot", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float fade = 1.0;
void fragment() {
	float tail = UV.x;
	float w = 1.0 - smoothstep(0.0, 0.5, abs(UV.y - 0.5) * (1.6 + (1.0 - tail) * 3.0));
	float head = 1.0 - smoothstep(0.0, 0.08, 1.0 - tail);
	ALBEDO = mix(vec3(0.6, 0.75, 1.0), vec3(1.6, 1.5, 1.2), tail) * (1.0 + head * 2.0);
	ALPHA = w * pow(tail, 1.5) * fade;
}
""")
	var q := QuadMesh.new()
	q.size = Vector2(60.0, 3.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	var sd: float = -1.0 if rng.randf() < 0.5 else 1.0
	var from := Vector2(sd * rng.randf_range(-0.2, 0.9), rng.randf_range(0.72, 0.95))
	var dir := Vector2(-sd * rng.randf_range(0.6, 1.0), -rng.randf_range(0.12, 0.25))
	_shooting.append({"node": mi, "mat": m, "t": 0.0, "life": rng.randf_range(0.7, 1.1), "from": from, "dir": dir})
