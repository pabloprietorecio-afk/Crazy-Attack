extends SceneTree
## Hornea el osito de dibujos animados en 3D (MeshKit.toon_bear_rig) en hojas de sprites
## vistas desde la cámara del juego, para las hordas: cientos de osos en 3D serían demasiadas
## piezas para un móvil, y desde lejos un fotograma con su luz y su contorno se ve igual.
##   godot --path . --rendering-driver opengl3 -s tools/toon/bake3d.gd
## Escribe assets/toon/oso_walk, oso_attack y oso_die (png + json, mismo formato que los de vídeo).

const SS := 2              # supermuestreo
const W := 200
const H := 256
const PITCH := 30.0        # grados: la cámara del juego ve las hordas desde arriba
const U_MIN := -0.22       # borde de abajo del fotograma, en unidades del modelo
const U_MAX := 1.62

var vp: SubViewport
var cam: Camera3D
var rig: Dictionary
var jobs: Array = [
	# animación, fotogramas, fps
	["walk", 12, 10.0],
	["attack", 10, 12.0],
	["die", 10, 12.0],
]
var job: int = -1
var frame: int = 0
var wait: int = 0
var atlas: Image
var preview: Array = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/toon"))
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(W * SS, H * SS)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	rig = MeshKit.toon_bear_rig(0)
	vp.add_child(rig["root"])
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = U_MAX - U_MIN
	var pr: float = deg_to_rad(PITCH)
	var fwd := Vector3(0, -sin(pr), -cos(pr))
	var up := Vector3(0, cos(pr), -sin(pr))
	# centro del fotograma: a media altura entre U_MIN y U_MAX sobre el plano de la imagen
	var center: Vector3 = up * ((U_MIN + U_MAX) * 0.5)
	cam.transform = Transform3D(Basis(fwd.cross(up), up, -fwd), center - fwd * 10.0)
	vp.add_child(cam)
	_next_job()


func _pose(anim: String, u: float) -> void:
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var jaw: Node3D = rig["jaw"]
	var walk: float = TAU * u
	hip.position = Vector3(0, 0.3, 0)
	hip.rotation = Vector3(0.16, 0, 0)
	neck.rotation = Vector3.ZERO
	if anim == "walk":
		# andar a tirones de zombi: pierna rígida, cadera que se balancea, cabeza que cuelga
		(legs[0] as Node3D).rotation.x = sin(walk) * 0.6
		(legs[1] as Node3D).rotation.x = -sin(walk) * 0.6
		hip.position.y = 0.3 + absf(sin(walk)) * 0.06
		hip.rotation.z = sin(walk) * 0.12
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			a.rotation.x = -1.7 + sin(walk + i * PI) * 0.18
			a.rotation.z = side * 0.14
		neck.rotation.z = 0.2 + sin(walk) * 0.08
		neck.rotation.x = 0.06 + absf(sin(walk)) * 0.06
		jaw.rotation.x = 0.12 + 0.32 * absf(sin(walk * 2.0))
	elif anim == "attack":
		# se lanza: zarpazo cruzado con la boca abierta
		var k: float = sin(PI * u)
		(legs[0] as Node3D).rotation.x = -0.3 * k
		(legs[1] as Node3D).rotation.x = 0.4 * k
		hip.rotation.x = 0.16 + 0.4 * k
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			var ph: float = fmod(u * 2.0 + float(i) * 0.5, 1.0)
			a.rotation.x = -2.5 + 1.6 * ph
			a.rotation.z = side * (0.5 - 0.6 * ph)
		neck.rotation.x = -0.15 * k
		jaw.rotation.x = 0.25 + 0.55 * k
	else:
		# muere: se desinfla como un muñeco roto (se sienta, cabeza colgando, brazos caídos)
		var e: float = ease(u, 0.5)
		hip.position.y = 0.3 - 0.2 * e
		hip.rotation.x = 0.16 + 0.35 * e
		hip.rotation.z = 0.25 * e
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			a.rotation.x = lerp(-1.7, -0.2, e)
			a.rotation.z = side * (0.14 + 0.5 * e)
		(legs[0] as Node3D).rotation.x = -1.2 * e
		(legs[1] as Node3D).rotation.x = -1.0 * e
		(legs[0] as Node3D).rotation.z = -0.4 * e
		(legs[1] as Node3D).rotation.z = 0.4 * e
		neck.rotation.x = 0.7 * e
		neck.rotation.z = -0.4 * e
		jaw.rotation.x = 0.2 + 0.5 * e


func _next_job() -> void:
	job += 1
	if job >= jobs.size():
		_save_preview()
		quit()
		return
	var j: Array = jobs[job]
	atlas = Image.create(W * int(j[1]), H, false, Image.FORMAT_RGBA8)
	frame = 0
	_pose_frame()


func _pose_frame() -> void:
	var j: Array = jobs[job]
	var n: int = int(j[1])
	var u: float = float(frame) / float(n) if j[0] == "walk" else float(frame) / float(n - 1)
	_pose(j[0], u)
	wait = 3


func _process(_d: float) -> bool:
	if job < 0 or job >= jobs.size():
		return false
	wait -= 1
	if wait > 0:
		return false
	var j: Array = jobs[job]
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(W, H, Image.INTERPOLATE_LANCZOS)
	atlas.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(frame * W, 0))
	frame += 1
	if frame < int(j[1]):
		_pose_frame()
		return false
	var base: String = "res://assets/toon/oso_%s" % j[0]
	atlas.save_png(ProjectSettings.globalize_path(base + ".png"))
	var meta := {"frames": int(j[1]), "cols": int(j[1]), "rows": 1, "w": W, "h": H, "fps": float(j[2])}
	var f := FileAccess.open(base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("HECHO ", base)
	_next_job()
	return false


func _save_preview() -> void:
	pass
