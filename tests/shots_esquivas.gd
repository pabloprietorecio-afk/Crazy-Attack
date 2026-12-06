extends SceneTree
## Capturas de las esquivas (5 dic): formación normal, separados y juntos, con los botones.
## Uso: godot --path . --resolution 720x1600 -s tests/shots_esquivas.gd -- out=carpeta
var main: Node
var f := 0
var out_dir := "res://shots_esquivas"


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
	main.set("level", 3)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.call("start_run")
	main.set("autoplay", false)
	var sp: Dictionary = main.get("specials")
	sp["misil"] = 2
	sp["tanque"] = 1


func _shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	main.set("count", 90)
	main.set("target_x", 0.0)
	match f:
		200:
			_shot("1_normal")
			main.call("maneuver", "abrir")
		235:
			_shot("2_separados")
		300:
			main.set("man_cd", 0.0)
			main.set("man_kind", "")
		360:
			main.call("maneuver", "juntar")
		395:
			_shot("3_juntos")
		420:
			_shot("4_recarga")
			quit()
	return false
