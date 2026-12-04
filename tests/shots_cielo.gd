extends SceneTree
## Capturas del cielo y las paredes de cada rincón (ronda 16): en marcha al empezar, a mitad
## del nivel y en la pelea del jefe (donde más cielo se ve). Con tormenta=1 fuerza la nube de
## tormenta y saca varias capturas seguidas para ver el rayo.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_cielo.gd -- out=carpeta [niveles=2,3,4] [tormenta=1]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_cielo"
var levels: Array = [2, 3, 4]
var storm: bool = false
var no_fog: bool = false
var only_start: bool = false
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
		if a == "tormenta=1":
			storm = true
		if a == "niebla=0":
			no_fog = true
		if a == "solo_inicio=1":
			only_start = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_next.call_deferred()


func _snap(name: String) -> void:
	var sky = main.get("cielo") if main else null
	if sky != null and is_instance_valid(sky):
		var cam: Camera3D = main.get("cam")
		var out: Array = []
		for c in sky.get("_clouds"):
			var n: Node3D = c["node"]
			out.append(Vector2i(cam.unproject_position(n.global_position)))
		print("NUBES ", out, " SOL ", Vector2i(cam.unproject_position((sky.get("_sun") as Node3D).global_position)))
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
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", int(levels[li]))
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("count", 40)
	mark = frame
	stage = 0


func _clear_ahead(z: float) -> void:
	for zb in main.get("zombies"):
		var zz: float = (zb["pos"] as Vector3).z
		if zz < z + 5.0 and zz > z - 60.0:
			_kill(zb)


func _kill(zb: Dictionary) -> void:
	zb["dead"] = true
	var n = zb.get("node")
	if is_instance_valid(n):
		(n as Node3D).visible = false


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 6000:
		quit()
	if main == null or li < 0 or li >= levels.size():
		return false
	var k: int = frame - mark
	main.set("count", max(int(main.get("count")), 30))
	var th: String = String(main.get("theme"))
	var sky = main.get("cielo")
	if storm and sky != null and k == 2:
		sky.call("force_storm")
	if no_fog and k == 1:
		(main.get("env_res") as Environment).fog_enabled = false
	if stage == 0 and k == 40:
		_snap(th + "_inicio")
		if only_start:
			_next()
			return false
	if stage == 0 and k == 41:
		var z: float = -float(main.get("level_len")) * 0.5
		main.set("squad_z", z)
		_clear_ahead(z)
		main.call("_update_camera", 1.0)
		stage = 1
		mark = frame
	if stage == 1 and k == 30:
		_snap(th + "_mitad")
	if stage == 1 and k == 31:
		main.set("squad_z", float(main.get("z_stop")) + 1.0)
		_clear_ahead(float(main.get("z_stop")) + 1.0)
		for zb in main.get("zombies"):
			_kill(zb)
		stage = 2
		mark = frame
	if stage == 2:
		var b: Dictionary = main.get("boss")
		if not b.is_empty():
			b["hp"] = maxf(float(b["hp"]), float(b["max"]) * 0.6)
		if int(main.get("state")) == 2 and stage == 2:
			stage = 3
			mark = frame
	if stage == 3:
		if k == 45:
			_snap(th + "_jefe")
		if storm and sky != null and k == 170:
			sky.call("test_strike")
		if storm and k == 171:
			_snap(th + "_rayo")
		if storm and k == 185:
			_snap(th + "_tormenta")
		if k >= (186 if storm else 46):
			_next()
	return false
