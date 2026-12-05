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
const N_CLOUDS := 7
## distancias de verdad a la cámara: la tormenta tapa el sol y el sol va delante de las nubes
## blancas (que van de 340 a 355 m, aplastadas de fondo); todo antes del telón (385 m)
const STORM_R := 292.0
const SUN_R := 322.0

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
var _thunders: Array = []  # truenos pendientes: {t: segundos que faltan, db, pitch}
var _glims: Array = []     # relámpagos dentro de la nube: {t, pos, amp, node?, mat?}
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
static var _storm_meshes: Array = []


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
// 5 dic: nubes de algodón en 3D. El cielo va pegado a la cámara, así que VERTEX y NORMAL (en el
// espacio de la vista) sirven tal cual; sun_pos es la posición del sol en ese mismo espacio.
uniform vec4 lit : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.78, 0.85, 0.95, 1.0);
uniform vec4 deep : source_color = vec4(0.5, 0.58, 0.72, 1.0);
uniform vec3 sun_pos = vec3(60.0, 250.0, -300.0);
uniform float flash = 0.0;          // destello de toda la nube (el rayo)
uniform vec3 flash_pos = vec3(0.0, 0.0, -300.0);
uniform float flash_in = 0.0;       // relámpago dentro de la nube, alrededor de flash_pos
uniform float flash_r = 40.0;
uniform float dim = 0.0;            // la tormenta apaga un poco las nubes blancas
uniform float bump = 0.55;
// el tonemap del juego (filmic, blanco 6) deja el 1,0 en un gris del 65 %: las nubes van algo
// por encima para leerse blancas (sin pasarse, que el resplandor empieza en 1,0)
uniform float gain = 1.0;
varying vec3 lp;
varying vec3 vp;
varying vec4 vc;
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}
float fbm(vec3 p) {
	return vn(p) * 0.5 + vn(p * 2.03 + 7.1) * 0.27 + vn(p * 4.11 + 3.3) * 0.15 + vn(p * 8.3 + 1.7) * 0.08;
}
void vertex() {
	lp = VERTEX;
	vc = COLOR;
	vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	// relieve de algodón: el ruido inclina la normal (bump con derivadas de pantalla)
	// relieve suave y grande (el fino parecía piedra y temblaba de lejos)
	float f = vn(lp * 0.2) * 0.62 + vn(lp * 0.43 + 7.1) * 0.38;
	vec3 dpx = dFdx(vp);
	vec3 dpy = dFdy(vp);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(f) * r1 + dFdy(f) * r2);
	n = normalize(abs(det) * n - g * bump * 3.0);
	vec3 to_sun = normalize(sun_pos - vp);
	// luz del sol algo de frente, para que la cara que vemos no quede apagada
	vec3 L = normalize(to_sun + vec3(0.0, 0.25, 0.9));
	float ndl = dot(n, L);
	float k = smoothstep(-0.25, 0.75, ndl);
	vec3 c = mix(shade.rgb, lit.rgb, k);
	// huecos entre bolas (sombra guardada en el vértice) y la panza, más oscura
	float ao = vc.r;
	c = mix(deep.rgb, c, smoothstep(-0.15, 0.95, ao));
	c = mix(c, mix(deep.rgb, shade.rgb, 0.5), (1.0 - smoothstep(0.0, 0.3, vc.g)) * 0.55);
	// borde plateado del lado del sol
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5);
	c += rim * lit.rgb * (0.12 + 0.35 * clamp(dot(n, to_sun), 0.0, 1.0));
	// grano fino de la fibra
	c *= 0.96 + 0.08 * fbm(lp * 0.9);
	c = mix(c, c * vec3(0.72, 0.75, 0.82), dim);
	c *= gain;
	// relámpago por dentro: la nube se ilumina alrededor del punto, con su textura
	float dd = length(vp - flash_pos) / flash_r;
	c += vec3(0.72, 0.78, 1.0) * min(flash_in, 1.0) * exp(-dd * dd) * (0.35 + 0.8 * f) * 0.85;
	c += flash * vec3(1.0, 1.05, 1.2) * (0.5 + 0.5 * k);
	ALBEDO = c;
}
""")


## Nubes de algodón en 3D (5 dic; Pablo: «la nube negra parece un pegote; nubes blancas de
## algodón 3d detalladas y con resolución»). Cúmulo de bolas grandes con bolitas encima (forma de
## coliflor), base plana, sombra en los huecos entre bolas (en el color del vértice: r = hueco,
## g = altura) y normales medio redondeadas hacia la nube entera para que se lea como un solo
## bulto. El cielo va pegado a la cámara: las nubes se ven siempre de frente y las caras de atrás
## no se hacen.
const CLOUD_SHAPES := 5


static func cloud_meshes() -> Array:
	if _cloud_meshes.is_empty():
		for i in CLOUD_SHAPES:
			_cloud_meshes.append(_cumulus(1000 + i * 37, 38.0 + float(i % 3) * 6.0, 24.0 + float(i % 2) * 5.0, false))
	return _cloud_meshes


## Tormenta: una nube grande y dos más pequeñas que van con ella
static func storm_meshes() -> Array:
	if _storm_meshes.is_empty():
		_storm_meshes.append(_cumulus(77, 72.0, 30.0, true))
		_storm_meshes.append(_cumulus(91, 46.0, 21.0, true))
		_storm_meshes.append(_cumulus(113, 40.0, 18.0, true))
	return _storm_meshes


static func _cumulus(seed_v: int, w: float, h: float, storm: bool) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var puffs: Array = []   # [centro, radio, bolita]
	var n_big: int = 13 if storm else 10
	for i in n_big:
		var t: float = lerpf(-1.0, 1.0, (float(i) + r.randf_range(0.2, 0.8)) / float(n_big))
		var prof: float = sqrt(maxf(0.0, 1.0 - t * t))
		var rad: float = w * lerpf(0.12, 0.23, prof) * r.randf_range(0.85, 1.12)
		var cy: float = rad * 0.45 + prof * r.randf_range(0.15, 0.6) * h * 0.55
		puffs.append([Vector3(t * w * 0.5, cy, r.randf_range(-0.1, 0.1) * w), rad, false])
	# copete: bolas altas hacia el centro
	for i in 5:
		var t2: float = r.randf_range(-0.45, 0.45)
		puffs.append([Vector3(t2 * w * 0.5, h * r.randf_range(0.5, 0.8), r.randf_range(-0.04, 0.1) * w), w * r.randf_range(0.12, 0.18), false])
	if storm:
		# panza colgante y desflecada de la nube de tormenta
		for i in 5:
			var t3: float = r.randf_range(-0.7, 0.7)
			puffs.append([Vector3(t3 * w * 0.5, -h * r.randf_range(0.02, 0.1), r.randf_range(0.0, 0.12) * w), w * r.randf_range(0.07, 0.11), false])
	var bigs: int = puffs.size()
	# bolitas por encima y por delante de las grandes
	for i in bigs:
		var c: Vector3 = puffs[i][0]
		var rad: float = puffs[i][1]
		for k in r.randi_range(4, 7):
			var a: float = r.randf_range(0.0, PI)
			var d := Vector3(cos(a), sin(a) * 0.9 + 0.1, r.randf_range(0.05, 0.85)).normalized()
			var sc: Vector3 = c + d * rad * 0.82
			var sr: float = rad * r.randf_range(0.28, 0.46)
			var hidden := false
			for j in bigs:
				if j != i and sc.distance_to(puffs[j][0]) + sr * 0.5 < float(puffs[j][1]):
					hidden = true
					break
			if not hidden:
				puffs.append([sc, sr, true])
	var floor_y: float = -h * 0.12 if storm else 0.0
	var cc := Vector3(0.0, h * 0.35, 0.0)
	var ext := Vector3(w * 0.5, h * 0.75, w * 0.35)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var face_z := PackedFloat32Array()
	for i in puffs.size():
		var c: Vector3 = puffs[i][0]
		var rad: float = puffs[i][1]
		var small: bool = puffs[i][2]
		var near: Array = []
		for j in puffs.size():
			if j != i and c.distance_to(puffs[j][0]) < rad + float(puffs[j][1]) * 1.6:
				near.append(j)
		var seg: int = 12 if small else 18
		var rings: int = 8 if small else 12
		var base: int = verts.size()
		for a in rings + 1:
			var th: float = PI * float(a) / float(rings)
			for b in seg + 1:
				var ph: float = TAU * float(b) / float(seg)
				var n := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
				var p: Vector3 = c + n * rad * (1.0 + 0.045 * sin(n.x * 5.0 + float(i)) * sin(n.y * 4.0 + float(i) * 1.7))
				var flat := false
				if p.y < floor_y:
					p.y = floor_y + (p.y - floor_y) * 0.05
					flat = true
				var occ: float = 0.0
				for j in near:
					var oc: Vector3 = puffs[j][0]
					var orad: float = puffs[j][1]
					var dd: float = (p.distance_to(oc) - orad) / (orad * 0.6)
					if dd < 1.0:
						var q: float = 1.0 - maxf(dd, 0.0)
						occ += q * q * 0.42
				var cn: Vector3 = ((p - cc) / ext).normalized()
				var nn: Vector3 = (n * 0.68 + cn * 0.32).normalized()
				if flat:
					nn = nn.lerp(Vector3.DOWN, 0.6).normalized()
				verts.append(p)
				norms.append(nn)
				face_z.append(n.z)
				cols.append(Color(clampf(1.0 - occ, 0.0, 1.0), clampf((p.y - floor_y) / h, 0.0, 1.0), 1.0 if small else 0.0, 1.0))
		for a in rings:
			for b in seg:
				var i0: int = base + a * (seg + 1) + b
				var i1: int = i0 + 1
				var i2: int = i0 + seg + 1
				var i3: int = i2 + 1
				# de espaldas a la cámara no se ve nunca
				# (en los bordes de la pantalla se ve algo de lado: margen de sobra)
				if face_z[i0] < -0.75 and face_z[i1] < -0.75 and face_z[i2] < -0.75 and face_z[i3] < -0.75:
					continue
				idx.append(i0)
				idx.append(i1)
				idx.append(i2)
				idx.append(i1)
				idx.append(i3)
				idx.append(i2)
	# el ancla de la nube a media altura
	for v in verts.size():
		verts[v] = verts[v] - Vector3(0.0, h * 0.4, 0.0)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _white_cloud_mat(pal: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Color(pal["shade"])
	m.set_shader_parameter("lit", Color("#FFFDF7"))
	m.set_shader_parameter("shade", sh.darkened(0.06))
	m.set_shader_parameter("deep", sh.darkened(0.3).lerp(Color("#7D8DB4"), 0.35))
	m.set_shader_parameter("gain", 1.45)
	return m


func _build_clouds(pal: Dictionary) -> void:
	_cloud_mat = _white_cloud_mat(pal)
	_cloud_mat.shader = _cloud_shader()
	var meshes: Array = cloud_meshes()
	for i in N_CLOUDS:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % meshes.size()]
		mi.material_override = _cloud_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		add_child(mi)
		# repartidas a lo ancho y en la franja de arriba de la pantalla
		var fy: float = rng.randf_range(0.6, 0.86)
		_clouds.append({"node": mi, "fx": lerpf(-1.35, 1.35, (float(i) + rng.randf_range(0.2, 0.8)) / float(N_CLOUDS)),
			"fy": fy, "d": rng.randf_range(340.0, 355.0), "v": rng.randf_range(0.006, 0.016) * (1.0 if rng.randf() < 0.8 else -1.0),
			"s": rng.randf_range(1.45, 2.1) * (1.0 if i % 2 == 0 else -1.0), "bob": rng.randf_range(0.0, TAU)})


# ------------------------------------------------------------ cada fotograma

## Fracción de pantalla (x: -1 izquierda, 1 derecha; y: -1 abajo, 1 arriba) a punto local a `d` m
func _at(fx: float, fy: float, d: float) -> Vector3:
	return Vector3(fx * _tan_h * d, fy * _tan_v * d, -d)


## Lo mismo, pero a `r` m de la cámara de verdad (no de profundidad). 5 dic: con la profundidad
## fija, lo que va arriba y a los lados quedaba más lejos que el telón (385 m) y que el final de
## la vista (400 m), y en los móviles alargados se cortaban nubes y planetas.
func _at_r(fx: float, fy: float, r: float) -> Vector3:
	return _at(fx, fy, 1.0).normalized() * r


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
	_sun.position = _at_r(sx, 0.79 + sin(_t * 0.05) * 0.015, SUN_R)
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
		n.position = _at_r(fx, float(c["fy"]) + sin(_t * 0.2 + float(c["bob"])) * 0.006, float(c["d"]))
		var cs: float = float(c["s"])
		# la mitad, en espejo (de cinco formas salen diez)
		n.scale = Vector3(cs, absf(cs), absf(cs) * 0.5)
	_step_storm(delta)


# ------------------------------------------------------------ tormenta

## 5 dic (Pablo: «si viene tormenta, las nubes oscuras igual de detalladas, 3d; se oscurece un
## poco el escenario; relámpagos y rayos igual de bien diseñados»): frente de tres nubes de
## algodón oscuras, cortina de lluvia en dos capas, rayos ramificados con núcleo blanco y halo
## azulado que bajan en un instante, y relámpagos que iluminan la nube por dentro (a veces con
## una culebrilla de luz por la panza). La escena se oscurece algo mientras la tormenta está
## encima. Destellos: suaves y nunca más de dos seguidos.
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
		var fx: float = lerpf(side * 1.9, float(st["stop"]), _ease(k_in))
		fx = lerpf(fx, -side * 1.9, _ease(k_out))
		stormy = minf(k_in, 1.0 - k_out)
		var n: Node3D = st["node"]
		n.position = _at_r(fx, float(st["fy"]), STORM_R)
		var rain: Node3D = st["rain"]
		var s: float = float(st["s"])
		rain.position = n.position + Vector3(0, -75.0 * s, 3.0)
		(st["rain_mat"] as ShaderMaterial).set_shader_parameter("amount", stormy)
		(st["rain_mat"] as ShaderMaterial).set_shader_parameter("time", _t)
		# rayos y relámpagos mientras está entera en el cielo (separados entre sí)
		if stormy > 0.95:
			st["next"] = float(st["next"]) - delta
			st["glim"] = float(st["glim"]) - delta
			if float(st["next"]) <= 0.0:
				st["next"] = rng.randf_range(2.8, 4.8)
				st["glim"] = maxf(float(st["glim"]), 1.2)
				_strike(n.position, s)
			elif float(st["glim"]) <= 0.0 and float(st["next"]) > 1.0:
				st["glim"] = rng.randf_range(1.1, 2.4)
				_glimmer(n.position, s)
		if tt >= dur:
			n.queue_free()
			rain.queue_free()
			_storm = {}
			_storm_cd = rng.randf_range(45.0, 75.0)
	# rayos: el trazo baja en un instante, golpe de luz, se apaga, segundo golpe y se desvanece
	var inner: float = 0.0
	var inner_pos := Vector3(0, 0, -DEPTH)
	var done: Array = []
	for b in _strikes:
		var lt: float = float(b["t"]) + delta
		b["t"] = lt
		var pw: float = 0.0
		var rv: float = 1.0
		if lt < 0.07:
			rv = lt / 0.07
			pw = 0.55
		elif lt < 0.12:
			pw = 1.25
		elif lt < 0.16:
			pw = 0.22
		elif lt < 0.24:
			pw = 1.0
		else:
			pw = exp(-(lt - 0.24) * 9.0)
		pw *= float(b.get("amp", 1.0))
		var m: ShaderMaterial = b["mat"]
		m.set_shader_parameter("power", pw)
		m.set_shader_parameter("reveal", rv)
		if lt > 0.07 and not b.get("hit", false):
			b["hit"] = true
			_flash = maxf(_flash, 1.0 * float(b.get("amp", 1.0)))
		if lt > 0.16 and not b.get("re", false):
			b["re"] = true
			_flash = maxf(_flash, 0.75 * float(b.get("amp", 1.0)))
		if pw * 1.4 > inner:
			inner = minf(pw * 1.4, 1.6)
			inner_pos = b["top"]
		if lt > 0.6:
			(b["node"] as Node3D).queue_free()
			done.append(b)
	for b in done:
		_strikes.erase(b)
	# relámpagos dentro de la nube: dos pulsos suaves
	var gdone: Array = []
	for g in _glims:
		var gt: float = float(g["t"]) + delta
		g["t"] = gt
		var e1: float = (gt - 0.05) / 0.05
		var e2: float = (gt - 0.24) / 0.08
		var env_g: float = (exp(-e1 * e1) + 0.65 * exp(-e2 * e2)) * float(g["amp"])
		if env_g > inner:
			inner = env_g
			inner_pos = g["pos"]
		_flash = maxf(_flash, env_g * 0.22)
		if g.has("mat"):
			(g["mat"] as ShaderMaterial).set_shader_parameter("power", env_g * 0.8)
		if gt > 0.5:
			if g.has("node"):
				(g["node"] as Node3D).queue_free()
			gdone.append(g)
	for g in gdone:
		_glims.erase(g)
	_flash = maxf(_flash - delta * 6.0, 0.0)
	# truenos que llegan después del destello
	var i: int = _thunders.size() - 1
	while i >= 0:
		var th: Dictionary = _thunders[i]
		th["t"] = float(th["t"]) - delta
		if float(th["t"]) <= 0.0:
			_thunders.remove_at(i)
			if sfx:
				sfx.call("play", "trueno", float(th["db"]), rng.randf_range(0.85, 1.1) * float(th["pitch"]), 0.5)
		i -= 1
	_dome_mat.set_shader_parameter("storm", stormy * 0.9)
	_dome_mat.set_shader_parameter("flash", _flash * 0.3)
	_cloud_mat.set_shader_parameter("flash", _flash * 0.1)
	_cloud_mat.set_shader_parameter("dim", stormy * 0.8)
	_cloud_mat.set_shader_parameter("sun_pos", _sun.position)
	if not _storm.is_empty():
		var sm: ShaderMaterial = _storm["mat"]
		sm.set_shader_parameter("flash", _flash * 0.22)
		sm.set_shader_parameter("flash_in", inner)
		sm.set_shader_parameter("flash_pos", inner_pos)
		sm.set_shader_parameter("sun_pos", _sun.position)
	# el sol se tapa si la tormenta le pasa por delante
	var hide: float = 0.0
	if not _storm.is_empty():
		var sp: Vector3 = (_storm["node"] as Node3D).position
		var dx: float = absf(sp.x / -sp.z - _sun.position.x / -_sun.position.z) / _tan_h
		hide = (1.0 - smoothstep(0.2, 0.6, dx)) * 0.75 * stormy
	_sun_mat.set_shader_parameter("hide", hide)
	# con la tormenta encima la escena se oscurece algo (sin perder el color); el destello aclara
	if env and _amb0 >= 0.0:
		env.ambient_light_energy = _amb0 * (1.0 - 0.22 * stormy) + _flash * 0.3
	if sun_light and is_instance_valid(sun_light) and _sun0 >= 0.0:
		sun_light.light_energy = _sun0 * (1.0 - 0.32 * stormy)


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


func _start_storm() -> void:
	var meshes: Array = storm_meshes()
	var mat := ShaderMaterial.new()
	mat.shader = _cloud_shader()
	mat.set_shader_parameter("lit", Color("#737D94"))
	mat.set_shader_parameter("shade", Color("#3E455A"))
	mat.set_shader_parameter("deep", Color("#1E2232"))
	mat.set_shader_parameter("bump", 0.6)
	mat.set_shader_parameter("flash_r", 38.0)
	mat.set_shader_parameter("gain", 1.25)
	var mi := MeshInstance3D.new()
	mi.mesh = meshes[0]
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	var s: float = rng.randf_range(1.45, 1.65)
	mi.scale = Vector3(s, s * 0.9, s * 0.6)
	add_child(mi)
	# dos nubes más pequeñas a los lados, algo más bajas: un frente de tormenta
	for k in 2:
		var sat := MeshInstance3D.new()
		sat.mesh = meshes[1 + k]
		sat.material_override = mat
		sat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sat.extra_cull_margin = 16384.0
		sat.position = Vector3(-44.0 if k == 0 else 46.0, -5.0 - 3.0 * k, 4.0 + 2.0 * k)
		sat.scale = Vector3(-0.9 if k == 0 else 0.85, 0.9, 0.9)
		mi.add_child(sat)
	# cortina de lluvia debajo: dos capas de gotas a distinta velocidad
	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = _shader("rain", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float amount = 0.0;
uniform float time = 0.0;
float h(float x) { return fract(sin(x * 91.7) * 4375.85); }
float layer(vec2 uv, float cols, float sp0, float sd) {
	float col = floor(uv.x * cols);
	float fx = fract(uv.x * cols + uv.y * 0.5);
	float sp = sp0 + h(col + sd) * 0.8;
	float y = fract(uv.y * 3.0 - time * sp + h(col + 3.0 + sd));
	return (1.0 - smoothstep(0.0, 0.16, abs(fx - 0.5))) * smoothstep(0.0, 0.2, y) * (1.0 - smoothstep(0.4, 0.55, y)) * step(0.25, h(col + 9.0 + sd));
}
void fragment() {
	vec2 uv = UV;
	float a = layer(uv, 34.0, 1.7, 0.0) * 0.75 + layer(uv + vec2(0.37, 0.21), 52.0, 2.4, 5.0) * 0.45;
	float edge = smoothstep(0.0, 0.15, uv.x) * smoothstep(1.0, 0.85, uv.x) * smoothstep(1.0, 0.65, uv.y) * smoothstep(0.0, 0.08, uv.y);
	ALBEDO = mix(vec3(0.6, 0.66, 0.78), vec3(0.85, 0.9, 1.0), a);
	ALPHA = (a * 0.75 + 0.2) * edge * amount;
}
""")
	var q := QuadMesh.new()
	q.size = Vector2(110.0 * s, 120.0 * s)
	var rain := MeshInstance3D.new()
	rain.mesh = q
	rain.material_override = rain_mat
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.extra_cull_margin = 16384.0
	add_child(rain)
	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	_storm = {"node": mi, "mat": mat, "rain": rain, "rain_mat": rain_mat, "t": 0.0, "dur": rng.randf_range(22.0, 28.0),
		"side": side, "stop": side * rng.randf_range(0.05, 0.3), "fy": rng.randf_range(0.74, 0.8), "s": s, "next": 0.8, "glim": 2.0}


## Línea quebrada natural: se parte cada tramo por la mitad y se empuja de lado, varias veces
func _zigzag(a: Vector3, b: Vector3, levels: int, rough: float) -> Array:
	var pts: Array = [a, b]
	for l in levels:
		var out: Array = [pts[0]]
		for i in pts.size() - 1:
			var p: Vector3 = pts[i]
			var q: Vector3 = pts[i + 1]
			var d: Vector3 = q - p
			var perp := Vector3(-d.y, d.x, 0.0).normalized()
			out.append((p + q) * 0.5 + perp * rng.randf_range(-1.0, 1.0) * d.length() * rough)
			out.append(q)
		pts = out
	return pts


func _bolt_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("bolt2", """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float power = 1.0;
uniform float reveal = 1.0;
varying float pw;
void vertex() { pw = COLOR.r; }
void fragment() {
	// UV.x de lado a lado (núcleo en el centro), UV.y a lo largo del rayo desde la nube
	float x = abs(UV.x - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.07, 0.15, x);
	float glow = exp(-x * x * 9.0);
	float halo = exp(-x * x * 2.5) * 0.3;
	float on = 1.0 - smoothstep(reveal - 0.05, reveal, UV.y);
	vec3 c = vec3(1.0, 0.98, 1.0) * core * 3.4 + vec3(0.6, 0.7, 1.0) * glow * 1.2 + vec3(0.5, 0.45, 1.0) * halo;
	ALBEDO = c * power * pw * on;
}
""")
	return m


## Un rayo: tronco quebrado de la panza de la nube hacia el horizonte, con dos a cuatro ramas
## (alguna con su ramita), más fino hacia abajo
func _strike(from: Vector3, s: float) -> void:
	var top := from + Vector3(rng.randf_range(-22.0, 22.0) * s, -14.0 * s, 6.0)
	var bottom := Vector3(top.x + rng.randf_range(-45.0, 45.0), from.y - rng.randf_range(170.0, 215.0), top.z)
	var trunk: Array = _zigzag(top, bottom, 5, 0.3)
	var total: float = _plen(trunk)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bolt_strip(st, trunk, 2.7, 1.1, 1.0, 0.0, total)
	var acc: Array = [0.0]
	for i in range(1, trunk.size()):
		acc.append(float(acc[i - 1]) + (trunk[i] as Vector3).distance_to(trunk[i - 1]))
	for b in rng.randi_range(2, 4):
		var at: int = rng.randi_range(3, int(trunk.size() * 0.65))
		var q0: Vector3 = trunk[at]
		var dir: float = -1.0 if rng.randf() < 0.5 else 1.0
		var ln: float = rng.randf_range(30.0, 75.0)
		var q1 := q0 + Vector3(dir * ln * rng.randf_range(0.45, 0.9), -ln, 0.0)
		var br: Array = _zigzag(q0, q1, 4, 0.34)
		var a0: float = float(acc[at]) / total
		_bolt_strip(st, br, 1.5, 0.35, 0.7, a0, total)
		if rng.randf() < 0.55:
			var mid: int = rng.randi_range(4, br.size() - 5)
			var r0: Vector3 = br[mid]
			var ln2: float = ln * rng.randf_range(0.3, 0.5)
			var r1 := r0 + Vector3(-dir * ln2 * rng.randf_range(0.3, 0.8), -ln2, 0.0)
			_bolt_strip(st, _zigzag(r0, r1, 3, 0.35), 0.9, 0.25, 0.5, a0 + _plen(br.slice(0, mid + 1)) / total, total)
	var m := _bolt_mat()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	_strikes.append({"node": mi, "mat": m, "t": 0.0, "top": top + Vector3(0, 8.0 * s, -4.0), "amp": 1.0})
	_flash = maxf(_flash, 0.35)
	_thunders.append({"t": rng.randf_range(0.5, 1.2), "db": -7.0, "pitch": 1.0})


## Relámpago dentro de la nube: la ilumina por dentro en un punto; a veces con una culebrilla de
## luz que corre por la panza
func _glimmer(from: Vector3, s: float) -> void:
	var pos := from + Vector3(rng.randf_range(-30.0, 30.0) * s, rng.randf_range(-6.0, 6.0) * s, 8.0)
	var g := {"t": 0.0, "pos": pos, "amp": rng.randf_range(0.6, 1.0)}
	if rng.randf() < 0.45:
		var y: float = from.y - 15.0 * s
		var a := Vector3(pos.x - rng.randf_range(18.0, 30.0) * s, y + rng.randf_range(-3.0, 3.0), from.z + 10.0)
		var b := Vector3(pos.x + rng.randf_range(18.0, 30.0) * s, y + rng.randf_range(-4.0, 2.0), from.z + 10.0)
		var line: Array = _zigzag(a, b, 4, 0.22)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var total: float = _plen(line)
		_bolt_strip(st, line, 1.0, 0.5, 0.65, 0.0, total)
		for k in 2:
			var at: int = rng.randi_range(3, line.size() - 4)
			var q0: Vector3 = line[at]
			var q1 := q0 + Vector3(rng.randf_range(-12.0, 12.0), -rng.randf_range(8.0, 16.0), 0.0)
			_bolt_strip(st, _zigzag(q0, q1, 3, 0.3), 0.6, 0.2, 0.45, 0.0, total)
		var m := _bolt_mat()
		m.set_shader_parameter("power", 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		add_child(mi)
		g["node"] = mi
		g["mat"] = m
	_glims.append(g)
	_thunders.append({"t": rng.randf_range(0.9, 1.8), "db": -15.0, "pitch": 0.8})


static func _plen(pts: Array) -> float:
	var l: float = 0.0
	for i in range(1, pts.size()):
		l += (pts[i] as Vector3).distance_to(pts[i - 1])
	return maxf(l, 0.001)


## Tira de cara a la cámara (el cielo va girado con ella) a lo largo de una línea quebrada, con las
## juntas unidas. Es siete veces más ancha que el núcleo para que quepa el halo; UV.y = distancia
## desde lo alto del rayo (para que baje en un instante) y COLOR.r = fuerza de la rama.
static func _bolt_strip(st: SurfaceTool, pts: Array, w0: float, w1: float, pw: float, a0: float, total: float) -> void:
	var n: int = pts.size()
	var acc: float = 0.0
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	var pv: float = 0.0
	for i in n:
		var p: Vector3 = pts[i]
		var d: Vector3
		if i == 0:
			d = (pts[1] as Vector3) - p
		elif i == n - 1:
			d = p - (pts[n - 2] as Vector3)
		else:
			d = (pts[i + 1] as Vector3) - (pts[i - 1] as Vector3)
		d = d.normalized()
		var side := Vector3(-d.y, d.x, 0.0)
		var t: float = float(i) / float(n - 1)
		var w: float = lerpf(w0, w1, t) * 7.0 * (0.4 if i == n - 1 else 1.0)
		if i > 0:
			acc += p.distance_to(pts[i - 1])
		var v: float = a0 + acc / total
		var l: Vector3 = p - side * w * 0.5
		var r: Vector3 = p + side * w * 0.5
		if i > 0:
			var c := Color(pw, 0, 0, 1)
			for e in [[pl, 0.0, pv], [pr, 1.0, pv], [r, 1.0, v], [pl, 0.0, pv], [r, 1.0, v], [l, 0.0, v]]:
				st.set_color(c)
				st.set_uv(Vector2(float(e[1]), float(e[2])))
				st.add_vertex(e[0])
		pl = l
		pr = r
		pv = v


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
		n.position = _at_r(float(pl["fx"]) + sin(_t * float(pl["v"]) + float(pl["ph"])) * 0.06, float(pl["fy"]) + sin(_t * 0.05 + float(pl["ph"])) * 0.01, minf(float(pl["d"]) * 1.2, 370.0))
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
		n2.position = _at_r(at.x, at.y, (DEPTH - 80.0) * 1.2)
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
