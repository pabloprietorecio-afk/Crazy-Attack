extends SceneTree
## Capturas de cómo se encapota el cielo (6 dic): en marcha, despejado y a los 3, 6 y 10 s de
## empezar la tormenta; luego en la pelea del jefe (donde más cielo se ve) con un rayo.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_tormenta.gd -- out=carpeta [niveles=2,3,4]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_tormenta"
var levels: Array = [2]
var li: int = -1
var mark: int = 0
var stage: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("niveles="):
			levels = []
			for p in a.substr(8).split(","):
				levels.append(int(p))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_next.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path: String = "%s/%s_%s.png" % [out_dir, String(main.get("theme")), name]
	img.save_png(path)
	print("SHOT ", path, " encapotado=", main.get("cielo").get("_over"))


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


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 8000:
		quit()
	if main == null or li < 0 or li >= levels.size():
		return false
	var k: int = frame - mark
	main.set("count", max(int(main.get("count")), 30))
	var sky = main.get("cielo")
	if stage == 0:
		# que no lleguen peluches: solo se mira el cielo y la luz
		for zb in main.get("zombies"):
			zb["dead"] = true
			var n = zb.get("node")
			if is_instance_valid(n):
				(n as Node3D).visible = false
		if k == 30:
			_snap("1_despejado")
			sky.call("force_storm")
		if k == 30 + 90:
			_snap("2_a_3s")
		if k == 30 + 180:
			_snap("3_a_6s")
		if k == 30 + 300:
			_snap("4_encapotado")
		if k == 30 + 301:
			main.set("squad_z", float(main.get("z_stop")) + 1.0)
			stage = 2
			mark = frame
	if stage == 2:
		var b: Dictionary = main.get("boss")
		if not b.is_empty():
			b["hp"] = maxf(float(b["hp"]), float(b["max"]) * 0.6)
		if int(main.get("state")) == 2:
			stage = 3
			mark = frame
	if stage == 3:
		var b2: Dictionary = main.get("boss")
		if not b2.is_empty():
			b2["hp"] = maxf(float(b2["hp"]), float(b2["max"]) * 0.6)
		if k == 45:
			_snap("5_jefe")
		if k == 50:
			sky.call("test_strike")
		if k == 53:
			_snap("6_rayo")
		if k == 56:
			_snap("7_rayo")
		if k >= 57:
			_next()
	return false
