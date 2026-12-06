extends Node3D
## Abanderado del pelotón (6 dic, Pablo): un soldado lleva la bandera del país de las tropas.
## La bandera sale del cuerpo de élite puesto (su campo "from" en main.CORPS); la tropa normal
## lleva la de España. Mástil con punta dorada y tela que ondea (shaders/bandera.gdshader).
## Las texturas salen de tools/gen_banderas.py (assets/flags/<código>.png, 600 px de alto).

const BY_CORPS := {
	"": "es", "marina": "es", "legion": "es",
	"rangers": "us", "seal": "us", "desembarco": "us",
	"lanceros": "co", "bersaglieri": "it", "blackwatch": "sco", "gurkhas": "np",
	"extranjera": "fr", "avispas": "cu", "sas": "gb",
}
const POLE_H := 2.8     # alto del mástil sobre el suelo
const FLAG_H := 0.6      # alto de la tela
# 6 dic (Pablo): se veía demasiado larga. La tela se acorta a lo ancho (en perspectiva y con
# las ondas, la proporción real se leía muy alargada)
const FLAG_SQUASH := 0.78

var code: String = ""
var flag: MeshInstance3D
var mat: ShaderMaterial
var _phase: float = 0.0
var _wind: float = 1.0


static func country_of(corps: String) -> String:
	return String(BY_CORPS.get(corps, "es"))


func _init() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.22, 0.12)
	wood.roughness = 0.55
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.25)
	gold.metallic = 0.85
	gold.roughness = 0.28
	var pole := MeshInstance3D.new()
	pole.mesh = MeshKit.cylinder(0.026, POLE_H - 0.3, 10)
	pole.material_override = wood
	pole.position = Vector3(0, 0.3 + (POLE_H - 0.3) * 0.5, 0)
	add_child(pole)
	var ball := MeshInstance3D.new()
	ball.mesh = MeshKit.sphere(0.055, 14, 8)
	ball.material_override = gold
	ball.position = Vector3(0, POLE_H + 0.02, 0)
	add_child(ball)
	var tip := MeshInstance3D.new()
	tip.mesh = MeshKit.cylinder(0.042, 0.16, 8, 0.0)
	tip.material_override = gold
	tip.position = Vector3(0, POLE_H + 0.12, 0)
	add_child(tip)
	flag = MeshInstance3D.new()
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/bandera.gdshader")
	flag.material_override = mat
	flag.position = Vector3(0.018, POLE_H - 0.03, 0)
	add_child(flag)
	set_country("es")


func set_country(c: String) -> void:
	if c == code:
		return
	var tex: Texture2D = load("res://assets/flags/%s.png" % c)
	if tex == null:
		return
	code = c
	var w: float = FLAG_H * FLAG_SQUASH * float(tex.get_width()) / float(tex.get_height())
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(w, FLAG_H)
	pm.subdivide_width = 36
	pm.subdivide_depth = 10
	pm.center_offset = Vector3(w * 0.5, -FLAG_H * 0.5, 0)
	flag.mesh = pm
	mat.set_shader_parameter("flag_tex", tex)
	mat.set_shader_parameter("flag_w", w)


## pos: pies del abanderado; lateral: hacia dónde se mueve el pelotón (+ derecha)
func step(delta: float, pos: Vector3, s: float, moving: bool, lateral: float) -> void:
	var wt: float = 1.0 if moving else 0.4
	_wind = lerpf(_wind, wt, minf(delta * 2.0, 1.0))
	_phase += delta * (4.0 + 5.0 * _wind)
	mat.set_shader_parameter("wind", _wind)
	mat.set_shader_parameter("phase", _phase)
	position = pos
	scale = Vector3.ONE * maxf(s, 0.01)
	# la tela va hacia el lado y algo hacia atrás (para que se lea desde la cámara); al moverse
	# de lado el viento la empuja hacia el otro lado
	var yaw: float = -0.35 - clampf(lateral * 0.35, -0.45, 0.45)
	flag.rotation.y = lerp_angle(flag.rotation.y, yaw, minf(delta * 4.0, 1.0)) if delta > 0.0 else yaw
	rotation.z = clampf(-lateral * 0.05, -0.08, 0.08)
