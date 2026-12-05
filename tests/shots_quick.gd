extends SceneTree
## Capturas rápidas de los personajes grandes (oso intermedio con su rugido y jefe), saltando el
## resto del nivel. El pelotón lleva bazuca para ver los soldados con bazuca y sus cohetes.
## Uso: godot --path . --resolution 720x1280 -s tests/shots_quick.gd -- out=carpeta [nivel=13]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_quick"
var phase: int = 0
var mark: int = -1
var shot_n: int = 0
var roar_shot: bool = false
var wave_shot: bool = false
var lv: int = 5


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("nivel="):
			lv = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lv)
	main.set("difficulty", 1)
	main.call("setup_level")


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
	if frame == 30:
		main.set("autoplay", true)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
		main.set("count", 60)
		main.set("bazooka_lv", 2)
	if frame < 40:
		return false
	var hud: Node = main.get("hud")
	if phase == 0:
		# salta hasta poco antes del oso intermedio
		for zb in main.get("zombies"):
			if zb["big"] and not zb["dead"]:
				main.set("squad_z", float(zb["pos"].z) + 30.0)
				break
		phase = 1
		mark = frame
	elif phase == 1:
		# pelotón fijo y pequeño: el oso llega hasta él (con muchos soldados muere antes)
		main.set("count", 60)
		if frame == mark + 40:
			_snap("oso_grande_llega")
		for zb in main.get("zombies"):
			if zb["big"] and not zb["dead"] and float(zb.get("roar", 0.0)) > 0.0 and float(zb["roar"]) < 1.3 and not roar_shot:
				roar_shot = true
				_snap("rugido")
		var waves: Array = main.get("waves")
		if not wave_shot and not waves.is_empty() and bool(waves[0]["hit"]):
			wave_shot = true
			_snap("onda_expansiva")
		if bool(main.get("squad_engaged")) and frame > mark + 41:
			print("ENGANCHADO boss_box visible=", hud.get("boss_box").visible, " pos=", hud.get("boss_box").position)
			phase = 2
			mark = frame
	elif phase == 2:
		if frame == mark + 12:
			_snap("oso_grande_pelea")
			main.set("squad_z", float(main.get("z_stop")) + 26.0)
			main.set("count", 260)
			phase = 3
	elif phase == 3:
		if int(main.get("state")) == 2:
			phase = 4
			mark = frame
	elif phase == 4:
		if frame == mark + 25:
			_snap("jefe_llega")
		if frame == mark + 100:
			_snap("jefe_cerca")
		if frame == mark + 190:
			_snap("jefe_pelea")
			quit()
	if frame > 3000:
		quit()
	return false
