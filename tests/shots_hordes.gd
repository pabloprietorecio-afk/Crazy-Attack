extends SceneTree
## Capturas de cerca de cada tipo de horda (osos, muñecas y conejos) llegando al pelotón y
## chocando con él (el pelotón se para a pelear). Busca en los niveles una tanda de cada tipo.
## Uso: godot --path . --resolution 720x1280 -s tests/shots_hordes.gd -- out=carpeta

const LOOKS := ["muneca", "conejo", "oso"]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_hordes"
var look_i: int = -1
var phase: int = 0
var mark: int = 0
var shot_n: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_next_look.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


## Prepara un nivel que tenga una tanda del tipo buscado y deja el pelotón justo antes
func _next_look() -> void:
	look_i += 1
	if look_i >= LOOKS.size():
		quit()
		return
	var want: String = LOOKS[look_i]
	for lv in range(4, 11):
		if main:
			main.queue_free()
		main = load("res://scenes/main.tscn").instantiate()
		main.set("skip_save", true)
		root.add_child(main)
		main.set("level", lv)
		main.set("difficulty", 1)
		main.call("setup_level")
		var groups: Array = main.get("groups")
		for gi in groups.size():
			var g: Dictionary = groups[gi]
			if String(g.get("look", "")) == want and int(g["alive"]) >= 6 and float(g["z"]) < -60.0:
				main.set("autoplay", true)
				main.call("start_run")
				main.get("hud").get("hint").visible = false
				main.set("count", 14)
				main.set("squad_z", float(g["z"]) + 34.0)
				phase = 1
				mark = frame
				print("TANDA ", want, " nivel=", lv, " z=", g["z"])
				return
	print("SIN TANDA ", want)
	_next_look.call_deferred()


func _process(_delta: float) -> bool:
	frame += 1
	if main == null or phase == 0:
		return false
	var want: String = LOOKS[look_i]
	if phase == 1:
		# pelotón pequeño y fijo (sin puertas que lo cambien): la horda llega hasta él
		main.set("count", 14)
		if frame == mark + 45:
			_snap(want + "_llega")
		if bool(main.get("horde_contact")) and frame > mark + 46:
			phase = 2
			mark = frame
		elif frame > mark + 900:
			print("SIN CHOQUE ", want)
			phase = 0
			_next_look.call_deferred()
	elif phase == 2:
		if frame == mark + 10:
			_snap(want + "_choque")
			phase = 0
			_next_look.call_deferred()
	return false
