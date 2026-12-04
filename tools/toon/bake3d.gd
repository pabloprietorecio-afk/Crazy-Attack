extends SceneTree
## Hornea los personajes de dibujos animados en 3D (MeshKit.toon_*_rig, poses en
## tools/toon/toon_poses.gd) en hojas de sprites vistas desde la cámara del juego. Cientos de
## figuras en 3D serían demasiadas piezas para un móvil; desde lejos, un fotograma con su luz
## y su contorno se ve igual.
##   godot --path . --rendering-method mobile -s tools/toon/bake3d.gd [-- only=soldado]
## (en la nube: xvfb-run -a y lavapipe; hornear con Vulkan, que es como pinta el móvil)
## Escribe en assets/toon/ (png + json, mismo formato que los de vídeo).

const SS := 2   # supermuestreo

# nombre, pose, animaciones [nombre, fotogramas, fps], ancho, alto, inclinación de la cámara,
# borde de abajo y de arriba del fotograma (unidades del modelo) y si se juntan en una hoja.
# Ronda 11: fotogramas 1,5 veces más grandes (Pablo pidió más resolución en los juguetes)
const JOBS := [
	["soldado", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["sargento", "sargento", [["run", 12, 12.0], ["shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["capitan", "capitan", [["run", 12, 12.0], ["shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["oso", "oso", [["walk", 12, 10.0], ["attack", 10, 12.0], ["die", 10, 12.0]], 304, 384, 30.0, -0.22, 1.62, false],
	["muneca", "muneca", [["walk", 12, 9.0], ["die", 10, 12.0]], 272, 384, 30.0, -0.16, 1.9, false],
	["conejo", "conejo", [["walk", 10, 14.0], ["die", 10, 12.0]], 368, 384, 30.0, -0.2, 1.4, false],
	["cascanueces", "cascanueces", [["walk", 12, 10.0], ["die", 10, 12.0]], 240, 384, 30.0, -0.15, 1.98, false],
	# cuerpos de élite (4 dic): el soldadito con el gorro y el equipo de cada cuerpo (MeshKit.CORPS_PAL)
	["elite_marina", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_rangers", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_lanceros", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_bersaglieri", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_blackwatch", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_seal", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_gurkhas", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_extranjera", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_avispas", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_sas", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_desembarco", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["elite_legion", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
]

var vp: SubViewport
var cam: Camera3D
var rig: Dictionary
var only: String = ""
var job: int = -1
var anim_i: int = 0
var frame: int = 0
var wait: int = 0
var atlas: Image


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/toon"))
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	_next_job()


func _make_rig(name: String) -> Dictionary:
	if name.begins_with("elite_"):
		return MeshKit.toon_soldier_rig(0, name.substr(6))
	match name:
		"soldado":
			return MeshKit.toon_soldier_rig()
		"sargento":
			return MeshKit.toon_soldier_rig(1)
		"capitan":
			return MeshKit.toon_soldier_rig(2)
		"muneca":
			return MeshKit.toon_doll_rig()
		"conejo":
			return MeshKit.toon_bunny_rig()
		"cascanueces":
			return MeshKit.toon_nutcracker_rig()
	return MeshKit.toon_bear_rig(0)


func _next_job() -> void:
	job += 1
	while job < JOBS.size() and only != "" and not String(JOBS[job][0]).begins_with(only):
		job += 1
	if job >= JOBS.size():
		quit()
		return
	var j: Array = JOBS[job]
	if not rig.is_empty():
		(rig["root"] as Node3D).queue_free()
	rig = _make_rig(j[0])
	vp.add_child(rig["root"])
	vp.size = Vector2i(int(j[3]) * SS, int(j[4]) * SS)
	var u0: float = j[6]
	var u1: float = j[7]
	cam.size = u1 - u0
	var pr: float = deg_to_rad(float(j[5]))
	var fwd := Vector3(0, -sin(pr), -cos(pr))
	var up := Vector3(0, cos(pr), -sin(pr))
	cam.transform = Transform3D(Basis(fwd.cross(up), up, -fwd), up * ((u0 + u1) * 0.5) - fwd * 10.0)
	anim_i = 0
	_start_anim()


func _start_anim() -> void:
	var j: Array = JOBS[job]
	var anims: Array = j[2]
	var a: Array = anims[anim_i]
	if j[8]:
		if anim_i == 0:
			atlas = Image.create(int(j[3]) * int(a[1]), int(j[4]) * anims.size(), false, Image.FORMAT_RGBA8)
	else:
		atlas = Image.create(int(j[3]) * int(a[1]), int(j[4]), false, Image.FORMAT_RGBA8)
	frame = 0
	_pose_frame()


func _pose_frame() -> void:
	var j: Array = JOBS[job]
	var a: Array = j[2][anim_i]
	var n: int = int(a[1])
	var looped: bool = a[0] != "die" and a[0] != "attack"
	var u: float = float(frame) / float(n) if looped else float(frame) / float(n - 1)
	ToonPoses.pose(rig, j[1], a[0], u)
	wait = 3


func _process(_d: float) -> bool:
	if job < 0 or job >= JOBS.size():
		return false
	wait -= 1
	if wait > 0:
		return false
	var j: Array = JOBS[job]
	var w: int = j[3]
	var h: int = j[4]
	var a: Array = j[2][anim_i]
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var row: int = anim_i if j[8] else 0
	atlas.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(frame * w, row * h))
	frame += 1
	if frame < int(a[1]):
		_pose_frame()
		return false
	var anims: Array = j[2]
	if not j[8] or anim_i == anims.size() - 1:
		# hoja conjunta (una fila por animación): se llama como la primera animación
		var base: String = "res://assets/toon/%s_%s" % [j[0], anims[0][0] if j[8] else a[0]]
		atlas.save_png(ProjectSettings.globalize_path(base + ".png"))
		var rows: int = anims.size() if j[8] else 1
		var meta := {"frames": int(a[1]) * rows, "cols": int(a[1]), "rows": rows, "w": w, "h": h, "fps": float(a[2])}
		var f := FileAccess.open(base + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify(meta))
		f.close()
		print("HECHO ", base)
	anim_i += 1
	if anim_i < anims.size():
		_start_anim()
	else:
		_next_job()
	return false
