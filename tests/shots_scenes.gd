extends SceneTree
## Capturas de los rincones de la casa (ronda 10, APK 3): arenero, ciudad de bloques y selva.
## Para cada nivel pedido, dos capturas en marcha (al empezar y a mitad del nivel).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_scenes.gd -- out=carpeta [niveles=2,3,4]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_scenes"
var levels: Array = [2, 3, 4]
var li: int = -1
var mark: int = 0
var shot_n: int = 0
var stage: int = 0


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
	print("SHOT ", path, " dibujos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _next() -> void:
	li += 1
	if li >= levels.size():
		quit()
		return
	if main == null:
		main = load("res://scenes/main.tscn").instantiate()
		main.set("skip_save", true)
		root.add_child(main)
	main.set("level", int(levels[li]))
	main.set("difficulty", 1)
	var t0: int = Time.get_ticks_msec()
	main.call("setup_level")
	print("NIVEL ", levels[li], " ", main.get("theme"), " montaje ", Time.get_ticks_msec() - t0, " ms")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("count", 40)
	mark = frame
	stage = 0


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 120 * levels.size() + 120:
		quit(1)
	if main == null or li < 0 or li >= levels.size():
		return false
	var k: int = frame - mark
	main.set("count", max(int(main.get("count")), 30))
	var th: String = String(main.get("theme"))
	if stage == 0 and k == 40:
		_snap(th + "_inicio")
	if stage == 0 and k == 41:
		# a mitad del nivel, sin peluches delante para que se vea el decorado
		var z: float = -float(main.get("level_len")) * 0.5
		main.set("squad_z", z)
		for zb in main.get("zombies"):
			var zz: float = (zb["pos"] as Vector3).z
			if zz < z + 5.0 and zz > z - 45.0:
				zb["dead"] = true
				(zb["node"] as Node3D).visible = false
		main.call("_update_camera", 1.0)
		stage = 1
		mark = frame
	if stage == 1 and k == 30:
		_snap(th + "_mitad")
		_next()
	return false
