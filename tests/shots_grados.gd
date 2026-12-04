extends SceneTree
## Capturas de la graduación del jugador (ronda 14): las 19 divisas, la tarjeta del menú, la
## pantalla final con los méritos y la pantalla de ascenso.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_grados.gd -- out=carpeta
var main: Node
var f := 0
var out := "res://shots_grados"
var grid: Control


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
	main.set("merits", 170)
	main.set("level", 6)
	main.call("_refresh_menu")
	main.get("hud").call("show_menu", 6)


func _snap(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("SHOT ", name)


func _process(_d: float) -> bool:
	f += 1
	if f == 20:
		_snap("01_menu_graduacion")
		# todas las divisas en una rejilla
		grid = ColorRect.new()
		(grid as ColorRect).color = Color("#24345C")
		grid.size = Vector2(720, 1280)
		var cl := CanvasLayer.new()
		cl.layer = 100
		root.add_child(cl)
		cl.add_child(grid)
		for i in Grados.RANKS.size():
			var d := Grados.Divisa.new()
			d.rank = i
			d.size = Vector2(110, 170)
			d.position = Vector2(20 + (i % 5) * 140, 30 + (i / 5) * 300)
			grid.add_child(d)
			var l := Hud.lbl(Grados.rank_name(i), 20, Color.WHITE, 6)
			l.size = Vector2(136, 60)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.position = Vector2(8 + (i % 5) * 140, 205 + (i / 5) * 300)
			grid.add_child(l)
	if f == 26:
		_snap("02_divisas")
		grid.get_parent().queue_free()
		main.call("start_run")
	if f == 40:
		main.call("_end", true)
	if f == 40 + 30 * 2:
		_snap("03_resultado")
	if f == 40 + 30 * 5:
		_snap("04_ascenso")
	if f == 40 + 30 * 6:
		print("méritos=", main.get("merits"), " botones=", main.get("coins"))
		quit()
	return false
