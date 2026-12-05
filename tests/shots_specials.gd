extends SceneTree
## Capturas de la tienda (sus tres pestañas) y de los especiales en partida: misil cayendo y
## explotando sobre una horda, tanque disparando y súper soldado, con uniforme rojo.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_specials.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_specials"
var phase: int = 0
var mark: int = 0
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
	main.set("coins", 1800)
	main.set("specials", {"misil": 2, "tanque": 1, "super": 1})
	main.set("uniforms_owned", ["verde", "nieve"])
	main.set("upgrades", {"cuartel": 0, "taller": 0, "sarg": 1, "cap": 0})
	main.set("hq_level", 3)
	main.set("level", 4)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.call("_refresh_menu")


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


## Deja el pelotón unos metros antes de la horda más numerosa que quede por delante
func _jump_to_horde(min_ahead: float) -> bool:
	var groups: Array = main.get("groups")
	var sz: float = main.get("squad_z")
	var best: int = -1
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		if int(g["alive"]) >= 6 and float(g["z"]) < sz - min_ahead and (best < 0 or float(g["z"]) > float(groups[best]["z"])):
			best = gi
	if best < 0:
		return false
	main.set("squad_z", float(groups[best]["z"]) + 30.0)
	return true


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var hud: Node = main.get("hud")
	match phase:
		0:
			if frame == 6:
				_snap("menu")
				main.call("_on_shop_open")
			elif frame == 12:
				_snap("tienda_especiales")
				hud.set("_shop_tab", 1)
				hud.call("_fill_shop")
			elif frame == 18:
				_snap("tienda_insignias")
				hud.set("_shop_tab", 2)
				hud.call("_fill_shop")
			elif frame == 24:
				_snap("tienda_uniformes")
				# compra el uniforme rojo desde la tienda (como un toque en su botón)
				main.call("_on_shop_buy", "un_rojo")
			elif frame == 30:
				_snap("tienda_rojo_comprado")
				main.set("autoplay", true)
				main.call("start_run")
				hud.get("hint").visible = false
				main.set("count", 40)
				_jump_to_horde(40.0)
				phase = 1
				mark = frame
		1:
			main.set("count", max(int(main.get("count")), 40))
			if frame == mark + 20:
				main.call("use_special", "misil")
			elif frame == mark + 30:
				_snap("misil_cae")
			elif frame >= mark + 52 and frame <= mark + 56 and (frame - mark) % 2 == 0:
				_snap("misil_explota")
			elif frame == mark + 80:
				_jump_to_horde(30.0)
				main.call("use_special", "tanque")
			elif frame == mark + 100 or frame == mark + 135:
				_snap("tanque")
			elif frame == mark + 150:
				main.call("use_special", "super")
			elif frame == mark + 175 or frame == mark + 215 or frame == mark + 260:
				_snap("super_soldado")
			elif frame == mark + 270:
				quit()
	return false
