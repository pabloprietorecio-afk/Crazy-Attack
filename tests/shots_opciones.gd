extends SceneTree
## Capturas de la ronda 15: menú sin selector de escenario, pantalla de opciones (misión y
## volúmenes) y pausa con los volúmenes.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_opciones.gd -- out=carpeta
var main: Node
var hud: Node
var f := 0
var out := "res://shots_opciones"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	_go.call_deferred()


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	hud = main.get("hud")
	main.set("level_top", 9)
	main.set("level", 7)
	main.call("setup_level")
	main.call("_refresh_menu")
	hud.call("show_menu", 7)
	hud.call("set_volumes", 0.6, 0.85)


func _snap(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("SHOT ", name)


func _process(_d: float) -> bool:
	f += 1
	if f == 20:
		_snap("01_menu")
		hud.call("show_options")
	if f == 30:
		_snap("02_opciones")
		print("buses: música=", AudioServer.get_bus_index("Musica"), " efectos=", AudioServer.get_bus_index("Efectos"),
			" vol música dB=", snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musica")), 0.1))
		main.call("start_run")
	if f == 60:
		main.call("pause_game")
	if f == 70:
		_snap("03_pausa")
		quit()
	return false
