extends SceneTree
## Capturas del grito de la muñeca en cono (ronda 13): aviso rojo en el suelo y onda por la cuña.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_scream.gd -- out=carpeta
var main: Node
var out_dir := "res://shots_scream"
var f := 0
var tagged := false
var shots := 0
var seen := 0
var dodge := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_go.call_deferred()


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 8)
	main.set("difficulty", 2)
	main.call("setup_level")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("squad_z", float(main.get("z_stop")) + 1.0)
	for zb in main.get("zombies"):
		zb["dead"] = true
		(zb["node"] as Node3D).visible = false


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("SHOT ", name)


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	if f > 2400:
		quit()
	if int(main.get("state")) != 2:
		main.set("count", 260)
		return false
	main.set("count", maxi(int(main.get("count")), 120))
	var b: Dictionary = main.get("boss")
	if not tagged and String(b.get("look", "")) != "muneca":
		b["hp"] = float(b["max"]) * 0.1
		return false
	tagged = true
	var cones: Array = main.get("cones")
	if cones.is_empty():
		return false
	var c: Dictionary = cones[0]
	if not c["fired"] and float(c["t"]) > 0.45 and shots == 0:
		_snap("%02d_aviso" % seen)
		shots = 1
	if c["fired"] and not c["hit"] and shots == 1 and float(c["rad"]) > Vector2(float(main.get("squad_x")) - c["from"].x, float(main.get("squad_z")) - c["from"].z).length() * 0.75:
		_snap("%02d_onda" % seen)
		shots = 2
	if c["hit"] and shots == 2:
		_snap("%02d_golpe" % seen)
		shots = 0
		seen += 1
		if seen >= 2:
			quit()
	return false
