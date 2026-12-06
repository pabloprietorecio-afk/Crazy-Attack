extends SceneTree
## Capturas de los anuncios con recompensa y la compra de botones (6 dic), en modo simulado:
## pestaña BOTONES, botones ▶ GRATIS / ▶ PROBAR de la armería y los cuerpos, anuncio de prueba,
## compra de prueba y la pantalla de resultado con «doblar botones» y «reintentar con refuerzos».
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_monetizacion.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_monetizacion"
var shot_n: int = 0
var fails: int = 0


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
	main.set("coins", 900)
	main.set("hq_level", 2)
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


func _check(cond: bool, what: String) -> void:
	print(("OK " if cond else "FALLA ") + what)
	if not cond:
		fails += 1


func _tab(hud: Node, i: int) -> void:
	hud.set("_shop_tab", i)
	hud.call("_fill_shop")


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var hud: Node = main.get("hud")
	var monet: Node = main.get("monet")
	match frame:
		6:
			main.call("_on_shop_open")
			(hud.get("cuartel") as Node).set("_intro_t", 99.0)
		14:
			_snap("armeria_con_anuncios")
			_tab(hud, 4)
		20:
			_snap("pestana_botones")
			monet.call("show_ad", "coins")
		30:
			_snap("anuncio_de_prueba")
		140:
			_check(int(main.get("coins")) == 900 + 150, "anuncio: +150 botones (tiene %d)" % int(main.get("coins")))
			_snap("botones_tras_anuncio")
			main.call("_on_shop_buy", "bt_botones_4000")
		146:
			_check(int(main.get("coins")) == 1050 + 4000, "compra de prueba: +4000 (tiene %d)" % int(main.get("coins")))
			_snap("compra_de_prueba")
			main.call("_on_ad_rewarded", "sp_heli")
			main.call("_on_ad_rewarded", "co_legion")
			_check(int((main.get("specials") as Dictionary)["heli"]) == 1, "anuncio: helicóptero con candado probado")
			_check(String(main.get("corps")) == "legion" and String(main.get("corps_trial")) == "legion", "anuncio: La Legión de prueba")
			_tab(hud, 1)
			(hud.get("shop_scroll") as ScrollContainer).scroll_vertical = 100000
		156:
			_snap("cuerpos_probar")
			(hud.get("shop") as Control).visible = false
			main.set("last_stats", {"kills": 120, "alive": 40, "gain": 96, "stars": 2, "merits": 14, "m_before": 30, "m_after": 44,
				"r_before": 1, "r_after": 1, "progress": 100, "level": 3})
			main.set("result_won", true)
			main.call("show_result_now")
		176:
			_snap("resultado_doblar")
			main.set("result_won", false)
			main.set("last_stats", {"kills": 40, "alive": 0, "gain": 20, "stars": 0, "merits": 3, "m_before": 44, "m_after": 47,
				"r_before": 1, "r_after": 1, "progress": 55, "level": 3})
			main.call("show_result_now")
		196:
			_snap("resultado_refuerzos")
			main.call("_on_ad_rewarded", "soldiers")
		230:
			_check(String(main.get("corps")) == "legion", "la prueba sigue durante la misión")
			_snap("reintento_con_refuerzos")
			# anuncio normal: toca a la 3.ª misión terminada al salir del resultado
			monet.set("no_ads", false)   # la compra de prueba de antes los había quitado
			monet.set("_missions", 2)
			monet.set("_last_ad_ms", -999999)
			main.set("state", 3)   # State.END
			main.set("result_won", true)
			main.call("show_result_now")
			_check(bool(monet.call("interstitial_due")), "anuncio normal tras 3 misiones")
			main.call("_after_result", func() -> void: main.set("coins", 7777))
		250:
			_snap("anuncio_normal")
			_check(int(main.get("coins")) != 7777, "la misión espera a que acabe el anuncio")
		360:
			_check(int(main.get("coins")) == 7777, "tras el anuncio normal sigue el juego")
			monet.set("no_ads", true)
			monet.set("_missions", 5)
			_check(not bool(monet.call("interstitial_due")), "con una compra no hay anuncios normales")
			print("RESUMEN monetizacion: %d fallos" % fails)
			return true
	return false
