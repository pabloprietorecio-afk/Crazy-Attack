extends SceneTree
## Fotogramas de una ficha del camino (bidón de arma o insignia) que se rompe a tiros y se arrastra
## hasta el pelotón (ronda 16).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/rec_ficha.gd -- out=carpeta [nivel=3]
var main: Node
var out_dir := "res://rec_ficha"
var lvl := 3
var f := 0
var rec := -1
var frames := 0
var target: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("nivel="):
			lvl = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_go.call_deferred()


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lvl)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.set("bot_error", 0.0)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	# la primera ficha: el pelotón aparece 30 m antes, sin peluches entre medias
	var bs: Array = main.get("barrels")
	if bs.is_empty():
		print("sin fichas")
		quit()
		return
	target = bs[0]
	var bz: float = (target["pos"] as Vector3).z
	main.set("squad_z", bz + 30.0)
	main.set("squad_x", float((target["pos"] as Vector3).x))
	main.set("count", 60)
	for zb in main.get("zombies"):
		var zz: float = (zb["pos"] as Vector3).z
		if zz > bz - 20.0:
			zb["dead"] = true
			if is_instance_valid(zb["node"]):
				(zb["node"] as Node3D).visible = false
	print("FICHA ", target["reward"], " vida=", target["hp"])


func _snap() -> void:
	frames += 1
	root.get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, frames])


func _process(_d: float) -> bool:
	f += 1
	if main == null or target.is_empty():
		return false
	if f > 1200:
		print("sin terminar")
		quit()
	main.set("count", maxi(int(main.get("count")), 60))
	if rec < 0 and float(target["hp"]) < float(target["max"]) * 0.6:
		rec = 0
	if rec >= 0:
		_snap()
		rec += 1
		if rec % 10 == 0:
			print("  fotograma ", frames, " muerta=", target["dead"], " dt=", snappedf(float(target.get("dt", -1.0)), 0.01), " z=", snappedf((target["pos"] as Vector3).z, 0.1), " pelotón z=", snappedf(float(main.get("squad_z")), 0.1), " n=", main.get("count"))
		if rec > 20 and target["dead"] and not main.get("drags").has(target) and not target.has("llega"):
			target["llega"] = rec
			print("LLEGA tras ", rec, " fotogramas")
		if rec > 200 or (target.has("llega") and rec > int(target["llega"]) + 15):
			quit()
	return false
