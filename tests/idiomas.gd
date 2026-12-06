extends SceneTree
## Traducciones (6 dic): recorre las pantallas en cada idioma, saca capturas y lista los textos que
## se ven y no están en la tabla (idiomas/textos.csv) ni como clave ni como traducción. Esos
## suelen ser textos montados con números («MISSION 7»), que están bien, o textos nuevos que
## faltan por traducir (se ven en español). Para los que faltan en el código: tools/idiomas_faltan.py
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/idiomas.gd -- out=carpeta [langs=en,fr]
var main: Node
var hud: Node
var f := 0
var out := "res://shots_idiomas"
var langs: Array = ["es", "en", "fr", "de", "it", "pt"]
var li := 0
var known: Dictionary = {}
var odd: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("langs="):
			langs = Array(a.substr(6).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var fa := FileAccess.open("res://idiomas/textos.csv", FileAccess.READ)
	while not fa.eof_reached():
		for c in fa.get_csv_line():
			known[c] = true
	_go.call_deferred()


func _go() -> void:
	Idioma.set_lang(langs[0])
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	main.set("coins", 2650)
	main.set("hq_level", 2)
	main.set("merits", 70)
	main.set("corps_owned", ["marina", "rangers"])
	main.set("corps", "rangers")
	main.set("upgrades", {"cuartel": 3, "taller": 1, "sarg": 1, "cap": 0})
	main.set("specials", {"misil": 2, "tanque": 0, "super": 1, "bolos": 0, "bombardero": 0, "fuegos": 0,
		"perro": 1, "dron": 0, "medico": 0, "jeep": 0, "heli": 0, "ingeniero": 0})
	main.set("level_top", 9)
	main.set("level", 7)
	root.add_child(main)
	hud = main.get("hud")
	main.call("setup_level")
	main.call("_refresh_menu")
	hud.call("show_menu", 7)


func _collect(n: Node) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	var t: String = ""
	if n is Label or n is Button:
		t = String(n.get("text"))
	if t != "":
		var shown: String = n.atr(t) if n.can_auto_translate() else t
		for part in shown.split("\n"):
			var p: String = part.strip_edges()
			if p != "" and not known.has(p) and not known.has(shown) and not known.has(t) \
					and RegEx.create_from_string("[A-Za-zÀ-ÿ]{3,}").search(p) != null:
				odd["%s · %s" % [langs[li], p]] = true
	for c in n.get_children():
		_collect(c)


func _snap(name: String) -> void:
	_collect(hud)
	var path: String = "%s/%s_%s.png" % [out, langs[li], name]
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _tab(i: int) -> void:
	hud.set("_shop_tab", i)
	hud.call("_fill_shop")


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	match f:
		15:
			_snap("1_menu")
			hud.call("show_options")
		25:
			_snap("2_opciones")
			hud.get("options").visible = false
			hud.call("show_missions")
		33:
			_snap("3_misiones")
			hud.get("missions").visible = false
			main.call("_on_shop_open")
			(hud.get("cuartel") as Node).set("_intro_t", 99.0)
		45:
			_snap("4_cuartel_armeria")
			_tab(1)
		51:
			_snap("5_cuartel_reclutas")
			(hud.get("shop_scroll") as ScrollContainer).scroll_vertical = 100000
		57:
			_snap("6_cuartel_cuerpos")
			_tab(3)
		63:
			_snap("7_cuartel_mejoras")
			main.call("_on_menu")
			main.call("start_run")
		110:
			hud.call("shout_text", tr("¡GLOBO A LA VISTA!"))
			hud.call("float_text", tr("¡%s %s!") % [tr("LANZACOHETES"), tr("LISTO")], Vector2(360, 700), Color.YELLOW)
		114:
			_snap("8_partida")
			main.call("pause_game")
		124:
			_snap("9_pausa")
			main.call("resume_game")
			hud.call("show_result", true, {"kills": 312, "alive": 41, "coins": 180, "merits": 12, "m_before": 50, "m_after": 62, "r_before": 1, "r_after": 2})
		150:
			_snap("10_victoria")
			hud.call("show_promotion", 2, 120)
		165:
			_snap("11_ascenso")
			li += 1
			if li >= langs.size():
				var ks: Array = odd.keys()
				ks.sort()
				print("TEXTOS FUERA DE LA TABLA (", ks.size(), "):")
				for k in ks:
					print("  ", k)
				quit()
				return true
			Idioma.set_lang(langs[li])
			f = 0
			hud.get("promo").visible = false
			main.call("_on_menu")
			hud.call("_relang")
			main.call("_refresh_menu")
			hud.call("show_menu", 7)
	return false
