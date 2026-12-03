extends SceneTree
## Vista previa del osito de dibujos animados en 3D (para iterar sin jugar una partida).
##   godot --path . --rendering-driver opengl3 -s tools/toon/preview3d.gd -- out=ruta.png
## Saca una lámina con 4 poses vistas desde la cámara del juego y una de perfil.

var out_path: String = "res://shots/oso3d.png"
var variant: int = 0
var cam: Camera3D
var rig: Dictionary
var shots: Array = []
var step: int = -1
var wait: int = 0
const POSES := [
	[0.0, Vector3(0, 6.0, 9.0), 0.0],
	[0.25, Vector3(0, 6.0, 9.0), 0.0],
	[0.5, Vector3(0, 6.0, 9.0), 0.6],
	[0.75, Vector3(4.5, 3.0, 7.0), 0.2],
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_path = a.substr(4)
		if a.begins_with("var="):
			variant = int(a.substr(4))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8FD0FF")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#2E3F8F")
	floor_mi.material_override = fm
	root.add_child(floor_mi)
	rig = MeshKit.toon_bear_rig(variant)
	root.add_child(rig["root"])
	(rig["root"] as Node3D).scale = Vector3.ONE * 3.0
	cam = Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	_next()


func _pose(t: float, eat: float) -> void:
	var walk: float = TAU * t
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	(legs[0] as Node3D).rotation.x = sin(walk) * 0.6
	(legs[1] as Node3D).rotation.x = -sin(walk) * 0.6
	hip.position.y = 0.3 + absf(sin(walk)) * 0.06
	hip.rotation.z = sin(walk) * 0.1
	hip.rotation.x = 0.16
	for i in 2:
		var a: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		a.rotation.x = -1.75 + sin(walk * 2.0 + i * 2.0) * 0.12 - eat * 0.4
		a.rotation.z = side * 0.15
	var neck: Node3D = rig["neck"]
	neck.rotation.z = 0.18 + sin(walk) * 0.05
	neck.rotation.x = 0.05
	(rig["jaw"] as Node3D).rotation.x = 0.15 + 0.35 * absf(sin(walk * 2.0)) + eat * 0.3


func _next() -> void:
	step += 1
	if step >= POSES.size():
		_save()
		quit()
		return
	var p: Array = POSES[step]
	_pose(float(p[0]), float(p[2]))
	cam.look_at_from_position(Vector3(p[1]), Vector3(0, 2.0, 0), Vector3.UP)
	wait = 4


func _process(_d: float) -> bool:
	if step < 0 or step >= POSES.size():
		return false
	wait -= 1
	if wait > 0:
		return false
	var img: Image = root.get_viewport().get_texture().get_image()
	shots.append(img)
	_next()
	return false


func _save() -> void:
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var sheet := Image.create(w * shots.size() / 2, h / 2, false, Image.FORMAT_RGB8)
	for i in shots.size():
		var s: Image = shots[i]
		s.convert(Image.FORMAT_RGB8)
		s.resize(w / 2, h / 2, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(s, Rect2i(0, 0, w / 2, h / 2), Vector2i(i * w / 2, 0))
	sheet.save_png(ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") else out_path)
	print("HECHO ", out_path)
