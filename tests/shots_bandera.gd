extends SceneTree
## Capturas del abanderado: el pelotón en partida con la tropa normal y varios cuerpos de élite.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_bandera.gd -- out=carpeta [cuerpos=,sas,gurkhas] [n=30]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_bandera"
var mark: int = 0
var list: Array = ["", "sas", "gurkhas", "avispas", "rangers", "extranjera"]
var li: int = 0
var n: int = 30


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("cuerpos="):
			list = Array(a.substr(8).split(","))
		elif a.begins_with("n="):
			n = int(a.substr(2))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("hq_level", 6)
	main.set("level", 2)
	main.set("difficulty", 1)
	mark = 2


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == mark:
		var hud: Node = main.get("hud")
		main.set("corps_owned", list.filter(func(c): return c != ""))
		main.set("corps", String(list[li]))
		main.call("setup_level")
		main.set("autoplay", true)
		main.call("start_run")
		hud.get("hint").visible = false
		main.set("count", n)
	elif frame == mark + 45:
		var img: Image = root.get_texture().get_image()
		var name: String = String(list[li]) if String(list[li]) != "" else "tropa"
		var path: String = "%s/%d_%s.png" % [out_dir, li, name]
		img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
		print("SHOT ", path)
		li += 1
		if li >= list.size():
			quit()
		else:
			mark = frame + 1
	return false
