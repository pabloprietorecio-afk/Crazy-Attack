extends SceneTree
## Capturas del gigante de cada rincón de la casa (ronda 10, APK 3): cangrejo del arenero,
## robot de la ciudad, gorila de la selva (y oso o muñeca del cuarto).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_scene_giants.gd -- out=carpeta [niveles=6,3,4]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_scene_giants"
var levels: Array = [6, 3, 4]
var li: int = -1
var mark: int = 0
var shot_n: int = 0
var giant: Dictionary = {}
var seen: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("niveles="):
			levels = []
			for p in a.substr(8).split(","):
				levels.append(int(p))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_next.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _next() -> void:
	li += 1
	if li >= levels.size():
		quit()
		return
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", int(levels[li]))
	main.set("difficulty", 1)
	main.call("setup_level")
	var gs: Array = main.get("giants")
	if gs.is_empty():
		print("SIN GIGANTES nivel ", levels[li])
		_next.call_deferred()
		return
	giant = gs[0]
	seen = false
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("count", 60)
	main.set("squad_z", float(giant["z"]) + 16.0)
	main.set("sky", [])
	for zb in main.get("zombies"):
		var zz: float = (zb["pos"] as Vector3).z
		if absf(zz - float(giant["z"])) < 40.0:
			zb["dead"] = true
			(zb["node"] as Node3D).visible = false
	main.call("_update_camera", 1.0)
	print("GIGANTE nivel ", levels[li], " ", main.get("theme"), " ", giant["look"])
	mark = frame


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 3000:
		quit()
	if main == null or giant.is_empty():
		return false
	main.set("count", max(int(main.get("count")), 50))
	var k: int = frame - mark
	if not seen:
		if int(giant.get("state", 0)) >= 1:
			seen = true
			mark = frame
		elif k > 300:
			print("NO ASOMA")
			giant = {}
			_next.call_deferred()
		return false
	# que no lo tumben antes del golpe
	if int(giant["state"]) == 1:
		giant["hp"] = 99999.0
	var look: String = String(giant["look"])
	if k in [24, 40, 47]:
		_snap(look)
	if k > 50:
		giant = {}
		_next.call_deferred()
	return false
