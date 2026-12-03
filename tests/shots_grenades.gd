extends SceneTree
## Capturas de las granadas: el barril que las da, el lanzamiento lejano con el círculo rojo
## donde caerán, los peluches apartándose, la explosión y la barra de munición a la derecha.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_grenades.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_grenades"
var phase: int = 0
var mark: int = 0
var shot_n: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


## Busca un nivel con barril de granadas y deja el pelotón delante de él
func _setup() -> void:
	for lv in range(3, 12):
		if main:
			main.queue_free()
		main = load("res://scenes/main.tscn").instantiate()
		main.set("skip_save", true)
		root.add_child(main)
		main.set("level", lv)
		main.set("difficulty", 1)
		main.call("setup_level")
		for b in main.get("barrels"):
			if String(b["reward"]) == "granadas":
				main.set("autoplay", true)
				main.call("start_run")
				main.get("hud").get("hint").visible = false
				main.set("count", 50)
				main.set("squad_z", float(b["pos"].z) + 16.0)
				print("BARRIL nivel=", lv, " z=", b["pos"].z)
				phase = 1
				mark = frame
				return
	print("SIN BARRIL DE GRANADAS")
	quit()


func _process(_delta: float) -> bool:
	frame += 1
	if main == null or phase == 0:
		return false
	main.set("count", max(int(main.get("count")), 50))
	if phase == 1:
		if frame == mark + 6:
			_snap("barril_granadas")
		# el bot no siempre se pone delante del barril: se le dan las granadas si no lo rompe
		if frame == mark + 60 and int(main.get("grenades")) == 0:
			main.set("grenades", 10)
			main.set("grenades_max", 10)
		if int(main.get("grenades")) > 0:
			# a la siguiente horda grande
			var groups: Array = main.get("groups")
			var sz: float = main.get("squad_z")
			var best: int = -1
			for gi in groups.size():
				var g: Dictionary = groups[gi]
				if int(g["alive"]) >= 8 and float(g["z"]) < sz - 20.0 and (best < 0 or float(g["z"]) > float(groups[best]["z"])):
					best = gi
			if best >= 0:
				main.set("squad_z", float(groups[best]["z"]) + 34.0)
			phase = 2
			mark = frame
	elif phase == 2:
		var k: int = frame - mark
		if k in [24, 30, 36, 42, 48, 56, 64]:
			_snap("granadas")
		if k > 70:
			quit()
	return false
