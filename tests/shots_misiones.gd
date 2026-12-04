extends SceneTree
## Capturas y comprobaciones del selector de misiones (ronda 15): menú con la misión elegida y sus
## estrellas, las dos páginas del selector, la elección de una misión ya superada, el consejo tras
## tres fracasos seguidos y lo que se apunta al ganar una misión repetida.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_misiones.gd -- out=carpeta
var main: Node
var hud: Node
var f := 0
var out := "res://shots_misiones"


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
	main.set("merits", 640)
	main.set("level_top", 23)
	main.set("level", 6)
	main.set("best_stars", {1: 3, 2: 2, 3: 1, 4: 3, 5: 2, 6: 2, 7: 3, 8: 1, 9: 3, 10: 2, 11: 3, 13: 2, 14: 1,
		15: 3, 16: 2, 17: 3, 18: 1, 19: 2, 20: 3, 21: 2, 22: 1})
	main.call("setup_level")
	main.call("_refresh_menu")
	hud.call("show_menu", 6)


func _snap(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("SHOT ", name)


func _process(_d: float) -> bool:
	f += 1
	if f == 20:
		_snap("01_menu_mision")
		hud.call("show_missions")
	if f == 30:
		_snap("02_selector")
		hud.set("_mis_page", 1)
		hud.call("_fill_missions")
	if f == 36:
		_snap("03_selector_p2")
		hud.set("_mis_page", 0)
		hud.call("_fill_missions")
		# pulsar la casilla de la misión 3
		var tile: Button = hud.get("mis_grid").get_child(2)
		tile.pressed.emit()
	if f == 46:
		_snap("04_menu_mision3")
		print("elegida=", main.get("level"), " visible_selector=", hud.call("is_missions_shown"))
		# tres fracasos seguidos en la misión 8: consejo de jugar la 7
		main.set("level", 8)
		main.set("fail_level", 8)
		main.set("fail_n", 2)
		main.call("setup_level")
		main.call("start_run")
	if f == 50:
		main.call("_end", false)
		var st: Dictionary = main.get("last_stats")
		print("fracasos=", main.get("fail_n"), " consejo=", st.get("tip"))
	if f == 50 + 30 * 3:
		_snap("05_consejo")
		# ganar la misión 3 repetida: mejores estrellas, mitad de méritos, la cima no cambia
		main.set("level", 3)
		main.call("setup_level")
		main.call("start_run")
	if f == 50 + 30 * 3 + 4:
		var m0: int = main.get("merits")
		main.set("gained_total", 100)
		main.set("lost_total", 5)
		main.call("_end", true)
		var st2: Dictionary = main.get("last_stats")
		print("repetida=", st2.get("replay"), " estrellas=", st2.get("stars"), " antes=", st2.get("best_before"),
			" guardadas=", main.get("best_stars").get(3), " méritos=+", int(main.get("merits")) - m0,
			" (completa: ", Grados.merits_for(true, int(st2.get("stars")), 3, 100, int(main.get("difficulty"))), ")",
			" nivel=", main.get("level"), " cima=", main.get("level_top"), " fracasos=", main.get("fail_n"))
	if f == 50 + 30 * 6:
		_snap("06_resultado_repetida")
		quit()
	return false
