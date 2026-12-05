extends SceneTree
## Capturas de los cuerpos de élite: los cuerpos en la pestaña RECLUTAS del cuartel (arriba y abajo) y el pelotón
## en partida con varios cuerpos puestos.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_cuerpos.gd -- out=carpeta [cuerpos=a,b]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_cuerpos"
var phase: int = 0
var mark: int = 0
var shot_n: int = 0
var list: Array = ["bersaglieri", "blackwatch", "seal", "legion"]
var li: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("cuerpos="):
			list = Array(a.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("coins", 2600)
	main.set("corps_owned", ["marina", "bersaglieri"])
	main.set("corps", "bersaglieri")
	main.set("hq_level", 6)
	main.set("level", 2)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.call("_refresh_menu")


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var hud: Node = main.get("hud")
	match phase:
		0:
			if frame == 6:
				_snap("menu_bersaglieri")
				main.call("_on_shop_open")
				hud.set("_shop_tab", 1)
				hud.call("_fill_shop")
			elif frame == 12:
				_snap("tienda_cuerpos_arriba")
				var sc: ScrollContainer = hud.get("shop_scroll")
				sc.scroll_vertical = 100000
			elif frame == 18:
				_snap("tienda_cuerpos_abajo")
				main.call("_on_shop_buy", "co_sas")
			elif frame == 24:
				_snap("tienda_sas_comprado")
				phase = 1
				mark = frame
		1:
			if frame == mark + 1:
				hud.get("shop").visible = false
				main.set("corps_owned", list.duplicate())
				main.set("corps", String(list[li]))
				main.call("setup_level")
				main.set("autoplay", true)
				main.call("start_run")
				hud.get("hint").visible = false
				main.set("count", 30)
			elif frame == mark + 40:
				_snap("partida_" + String(list[li]))
				li += 1
				if li >= list.size():
					quit()
				else:
					mark = frame
	return false
