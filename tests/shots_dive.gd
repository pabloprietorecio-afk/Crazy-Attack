extends SceneTree
## Capturas de la avioneta en picado (ronda 11): sale del fondo, baja sobre un carril soltando
## osos bola y pasa por delante de la cámara hasta perderse por abajo. Desde la ronda 12 los
## osos llegan rodando por el carril: las capturas siguen hasta que pasan.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_dive.gd -- out=carpeta [nivel=4] [cada=8]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_dive"
var lv: int = 4
var every: int = 8
var mark: int = -1
var shot_n: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("nivel="):
			lv = int(a.substr(6))
		if a.begins_with("cada="):
			every = int(a.substr(5))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lv)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("sky", [])
	main.set("count", 40)
	mark = frame


func _process(_delta: float) -> bool:
	frame += 1
	if mark < 0 or main == null:
		return false
	var k: int = frame - mark
	if k == 20:
		main.call("_launch_dive")
	if k > 20 and (k - 20) % every == 0:
		_snap("picado")
		if (main.get("dives") as Array).is_empty() and (main.get("rollers") as Array).is_empty() and (main.get("sky_drops") as Array).is_empty() and k > 40:
			quit()
	if k > 400:
		quit()
	return false
