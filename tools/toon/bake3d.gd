extends SceneTree
## Hornea los personajes de dibujos animados en 3D (MeshKit.toon_*_rig, poses en
## tools/toon/toon_poses.gd) en hojas de sprites vistas desde la cámara del juego. Cientos de
## figuras en 3D serían demasiadas piezas para un móvil; desde lejos, un fotograma con su luz
## y su contorno se ve igual.
##   godot --path . --rendering-method mobile -s tools/toon/bake3d.gd [-- only=soldado]
## (en la nube: xvfb-run -a y lavapipe; hornear con Vulkan, que es como pinta el móvil)
## Escribe en assets/toon/ (png + json, mismo formato que los de vídeo).

const SS := 2   # supermuestreo
# 5 dic (Pablo: «mucho detalle y definición»): los peluches se hornean 1,5 veces más grandes; las
# hojas sueltas se reparten en filas para no pasar de 4096 píxeles de ancho (límite seguro en móviles)
const PLUSH_K := 1.5
const MAX_W := 4096
## Modelos de IA que salen en las hordas (además del conejo, que sustituye al de piezas)
const IA_HORDE := ["oso_pardo", "conejo_gris"]

# nombre, pose, animaciones [nombre, fotogramas, fps], ancho, alto, inclinación de la cámara,
# borde de abajo y de arriba del fotograma (unidades del modelo) y si se juntan en una hoja.
# Ronda 11: fotogramas 1,5 veces más grandes (Pablo pidió más resolución en los juguetes)
const JOBS := [
	["soldado", "soldado", [["run", 12, 12.0], ["shoot", 12, 12.0], ["baz_run", 12, 12.0], ["baz_shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["sargento", "sargento", [["run", 12, 12.0], ["shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["capitan", "capitan", [["run", 12, 12.0], ["shoot", 12, 12.0]], 192, 288, 38.0, -0.07, 0.8, true],
	["oso", "oso", [["walk", 12, 10.0], ["attack", 10, 12.0], ["die", 10, 12.0]], 304, 384, 30.0, -0.22, 1.62, false],
	["muneca", "muneca", [["walk", 12, 9.0], ["die", 10, 12.0]], 272, 384, 30.0, -0.16, 1.9, false],
	["conejo", "conejo", [["walk", 10, 14.0], ["die", 10, 12.0]], 368, 384, 30.0, -0.12, 1.2, false],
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
var jobs: Array = []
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
	# piezas redondas con más lados, como en gráficos ALTOS (6 dic)
	MeshKit.seg_k = 1.5
	jobs = JOBS.duplicate()
	# enemigos propios de cada rincón (scripts/locales.gd y sus módulos): andar y morir
	var loc: Dictionary = Locales.all()
	for k in loc:
		var fr: Array = loc[k][1]["frame"]
		jobs.append([k, k, [["walk", 12, 10.0], ["die", 10, 12.0]], fr[0], fr[1], 30.0, fr[2], fr[3], false])
	# enemigos de las hordas sacados de los modelos de IA (7 dic)
	for k in IA_HORDE:
		if MeshKit.ia_has(k):
			jobs.append([k, k, [["walk", 10, 14.0], ["die", 10, 12.0]], 368, 384, 30.0, -0.12, 1.2, false])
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
	# 7 dic: enemigos nuevos sacados de los modelos de IA (oso pardo y conejo gris)
	if MeshKit.IA_SPECS.has(name) and MeshKit.ia_has(name):
		return MeshKit.ia_rig(name)
	if Locales.has(name):
		return Locales.rig(name)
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
			# 5 dic: los conejos de las hordas salen del conejo de pie hecho con IA
			if MeshKit.ia_has("conejo"):
				return MeshKit.ia_rig("conejo")
			return MeshKit.toon_bunny_rig()
		"cascanueces":
			return MeshKit.toon_nutcracker_rig()
	return MeshKit.toon_bear_rig(0)


var _lit: bool = false


## Los modelos de IA llevan sombreado con luz (los de piezas no): la misma luz que la partida
func _ia_lights() -> void:
	if _lit:
		return
	_lit = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 1.0)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.5
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.6
	vp.add_child(fill)


static func _plush(j: Array) -> bool:
	return not bool(j[8])


func _w(j: Array) -> int:
	return int(round(float(j[3]) * (PLUSH_K if _plush(j) else 1.0)))


func _h(j: Array) -> int:
	return int(round(float(j[4]) * (PLUSH_K if _plush(j) else 1.0)))


## Columnas de una hoja suelta: en una fila si cabe; si no, en filas iguales
func _cols(j: Array, n: int) -> int:
	var per: int = maxi(MAX_W / _w(j), 1)
	if n <= per:
		return n
	var rows: int = int(ceil(float(n) / float(per)))
	return int(ceil(float(n) / float(rows)))


func _next_job() -> void:
	job += 1
	while job < jobs.size() and only != "" and not String(jobs[job][0]).begins_with(only):
		job += 1
	if job >= jobs.size():
		quit()
		return
	var j: Array = jobs[job]
	if not rig.is_empty():
		(rig["root"] as Node3D).queue_free()
	rig = _make_rig(j[0])
	vp.add_child(rig["root"])
	if rig.has("ia"):
		_ia_lights()
	vp.size = Vector2i(_w(j) * SS, _h(j) * SS)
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
	var j: Array = jobs[job]
	var anims: Array = j[2]
	var a: Array = anims[anim_i]
	if j[8]:
		if anim_i == 0:
			atlas = Image.create(_w(j) * int(a[1]), _h(j) * anims.size(), false, Image.FORMAT_RGBA8)
	else:
		var cols: int = _cols(j, int(a[1]))
		atlas = Image.create(_w(j) * cols, _h(j) * int(ceil(float(a[1]) / float(cols))), false, Image.FORMAT_RGBA8)
	frame = 0
	_pose_frame()


func _pose_frame() -> void:
	var j: Array = jobs[job]
	var a: Array = j[2][anim_i]
	var n: int = int(a[1])
	var looped: bool = a[0] != "die" and a[0] != "attack"
	var u: float = float(frame) / float(n) if looped else float(frame) / float(n - 1)
	if rig.has("ia"):
		_pose_ia(a[0], u)
	else:
		ToonPoses.pose(rig, j[1], a[0], u)
	wait = 3


## Paso de zombi del modelo de IA (versión fija de main._pose_ia) y caída de espaldas al morir
func _pose_ia(anim: String, u: float) -> void:
	var hip: Node3D = rig["hip"]
	var sk: Skeleton3D = rig["skel"]
	var lean: float = float(rig.get("lean", 0.0))
	if anim == "die":
		var k: float = smoothstep(0.0, 1.0, u)
		hip.position = Vector3(0, MeshKit.IA_HIP_Y - k * 0.22, -k * 0.12)
		hip.rotation = Vector3(lean + 0.06 - k * 1.35, 0.0, k * 0.25)
		for i in 2:
			var sd: float = -1.0 if i == 0 else 1.0
			sk.set_bone_pose_rotation(7 + i, Quaternion.from_euler(Vector3(k * 0.7, 0.0, sd * k * 0.2)))
			sk.set_bone_pose_rotation(5 + i, Quaternion.from_euler(Vector3(-0.15 - k * 0.6, 0.0, sd * k * 0.4)))
			if rig.get("ears", false):
				sk.set_bone_pose_rotation(3 + i, Quaternion.from_euler(Vector3(k * 0.3, 0.0, -sd * k * 0.3)))
		sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(-k * 0.3, 0.0, 0.0)))
		sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(0.04 + k * 0.18, 0, 0)))
		return
	var a: float = u * TAU
	var step: float = pow(absf(sin(a)), 0.6)
	hip.position = Vector3(0, MeshKit.IA_HIP_Y + step * 0.035, 0)
	var yaw: float = sin(a) * 0.1
	hip.rotation = Vector3(lean + 0.1, yaw, sin(a) * 0.08)
	for i in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		sk.set_bone_pose_rotation(7 + i, Quaternion.from_euler(Vector3(sin(a + float(i) * PI) * 0.42, 0.0, sd * 0.04)))
		sk.set_bone_pose_rotation(5 + i, Quaternion.from_euler(Vector3(-0.3 + sin(a + float(i) * PI + PI) * 0.25, 0.0, 0.0)))
		if rig.get("ears", false):
			var lag: float = sin(a * 2.0 - 1.2 + float(i) * 0.5)
			sk.set_bone_pose_rotation(3 + i, Quaternion.from_euler(Vector3(-0.1 * lag, 0.0, -sd * 0.1 * lag)))
	sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(0.06 * sin(a * 2.0 + 0.9), -yaw * 0.4, -sin(a + 0.6) * 0.07)))
	sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(0.08 + 0.06 * maxf(sin(a * 2.0), 0.0), 0, 0)))


func _process(_d: float) -> bool:
	if job < 0 or job >= jobs.size():
		return false
	wait -= 1
	if wait > 0:
		return false
	var j: Array = jobs[job]
	var w: int = _w(j)
	var h: int = _h(j)
	var a: Array = j[2][anim_i]
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	if j[8]:
		atlas.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(frame * w, anim_i * h))
	else:
		var cols: int = _cols(j, int(a[1]))
		atlas.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((frame % cols) * w, (frame / cols) * h))
	frame += 1
	if frame < int(a[1]):
		_pose_frame()
		return false
	var anims: Array = j[2]
	if not j[8] or anim_i == anims.size() - 1:
		# hoja conjunta (una fila por animación): se llama como la primera animación
		var base: String = "res://assets/toon/%s_%s" % [j[0], anims[0][0] if j[8] else a[0]]
		atlas.save_png(ProjectSettings.globalize_path(base + ".png"))
		var cols2: int = int(a[1]) if j[8] else _cols(j, int(a[1]))
		var rows: int = anims.size() if j[8] else int(ceil(float(a[1]) / float(cols2)))
		var meta := {"frames": int(a[1]) * (rows if j[8] else 1), "cols": cols2, "rows": rows, "w": w, "h": h, "fps": float(a[2])}
		if a[0] in ["walk", "attack"]:
			preload("res://tools/toon/atlas_ground.gd").measure(atlas, meta)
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
