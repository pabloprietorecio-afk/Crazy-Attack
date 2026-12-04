extends SceneTree
## Ronda 13: fotogramas seguidos de los muñecos poseídos que giran la cabeza al paso del
## pelotón (para un vídeo corto). Uso:
## godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_toys.gd -- out=carpeta [nivel=1] [desde=60] [hasta=240]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_toys"
var lvl: int = 1
var f0: int = 60
var f1: int = 240


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("nivel="):
			lvl = int(a.substr(6))
		elif a.begins_with("desde="):
			f0 = int(a.substr(6))
		elif a.begins_with("hasta="):
			f1 = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_start.call_deferred()


func _start() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lvl)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false


func _process(_delta: float) -> bool:
	if main == null:
		return false
	frame += 1
	main.set("count", max(int(main.get("count")), 30))
	if frame >= f0 and frame <= f1:
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/f%04d.png" % [out_dir, frame - f0]
		img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	if frame > f1:
		quit()
	return false
