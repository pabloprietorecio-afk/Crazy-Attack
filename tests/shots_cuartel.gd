extends SceneTree
## Capturas del cuartel (5 dic): la pantalla con el fuerte, las cuatro pestañas con sus candados,
## la mejora de nivel con su celebración, el fuerte en el nivel 6 y el paso desde el resultado.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_cuartel.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_cuartel"
var shot_n: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("coins", 2650)
	main.set("hq_level", 1)
	main.set("corps_owned", ["marina", "rangers"])
	main.set("corps", "rangers")
	main.set("upgrades", {"cuartel": 3, "taller": 1, "sarg": 1, "cap": 0})
	main.set("level", 3)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.call("_refresh_menu")


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _tab(hud: Node, i: int) -> void:
	hud.set("_shop_tab", i)
	hud.call("_fill_shop")


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var hud: Node = main.get("hud")
	match frame:
		6:
			_snap("menu")
			main.call("_on_shop_open")
			# sin el vuelo de cámara de entrada, para que las capturas salgan con la vista final
			(hud.get("cuartel") as Node).set("_intro_t", 99.0)
		16:
			_snap("cuartel_nv1_armeria")
			_tab(hud, 1)
		22:
			_snap("cuartel_reclutas")
			(hud.get("shop_scroll") as ScrollContainer).scroll_vertical = 100000
		28:
			_snap("cuartel_reclutas_abajo")
			_tab(hud, 2)
		34:
			_snap("cuartel_sastre")
			_tab(hud, 3)
		40:
			_snap("cuartel_mejoras")
			main.call("_on_shop_buy", "hq_up")
		44:
			_snap("mejora_nv2_empieza")
		58:
			_snap("mejora_nv2_fuegos")
		80:
			_snap("cuartel_nv2")
			main.set("coins", 9000)
			main.set("hq_level", 5)
			main.set("corps_owned", ["marina", "rangers", "lanceros", "bersaglieri", "blackwatch", "seal", "gurkhas", "sas"])
			main.set("corps", "sas")
			main.set("upgrades", {"cuartel": 6, "taller": 4, "sarg": 3, "cap": 2})
			main.call("_refresh_shop")
			_tab(hud, 0)
		90:
			_snap("cuartel_nv5")
			main.call("_on_shop_buy", "hq_up")
		130:
			_snap("cuartel_nv6")
			# resultado de una misión ganada: el botón principal lleva al cuartel
			hud.get("shop").visible = false
			hud.call("show_result", true, {"kills": 120, "alive": 14, "gain": 260, "stars": 3, "merits": 20, "m_before": 100, "m_after": 120})
		160:
			_snap("resultado_ganado")
			hud.call("show_result", false, {"kills": 80, "progress": 64, "gain": 90, "stars": 0, "merits": 5, "m_before": 120, "m_after": 125})
		190:
			_snap("resultado_perdido")
			quit()
	return false
