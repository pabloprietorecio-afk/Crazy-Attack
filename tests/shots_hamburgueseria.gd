extends SceneTree
## Capturas de cerca de la hamburguesería (6 dic 2026): pared con carteles pin-up y neones, comida
## gigante, la barra y la pared del fondo, con una cámara libre (como tests/shots_walls.gd).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_hamburgueseria.gd -- out=carpeta
var main: Node
var f := 0
var cam: Camera3D
var views := []
var vi := 0
var out := ""
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	_go.call_deferred()
func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 9)
	main.call("setup_level")
	main.call("start_run")
	main.get("hud").visible = false
	main.get("hud").get("root").visible = false
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 900
	root.add_child(cam)
	cam.make_current()
	var back: float = -float(main.get("level_len")) - 140.0 - 52.0
	views = [
		[Vector3(-6, 4, -40), Vector3(35, 4, -80), "pared_der"],
		[Vector3(6, 4, -120), Vector3(-35, 4, -160), "pared_izq"],
		[Vector3(2, 3, -60), Vector3(-16, -5, -85), "comida"],
		[Vector3(9, 1, -80), Vector3(2, -3, -100), "barra"],
		[Vector3(0, 12, back + 90), Vector3(0, 12, back), "fondo"],
	]
func _process(_d: float) -> bool:
	f += 1
	if views.is_empty():
		return false
	if f > 30 and f % 8 == 0:
		if vi > 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, views[vi - 1][2]])
			print("SHOT ", views[vi - 1][2])
		if vi >= views.size():
			quit()
			return false
		var v: Array = views[vi]
		cam.look_at_from_position(v[0], v[1], Vector3.UP)
		vi += 1
	return false
