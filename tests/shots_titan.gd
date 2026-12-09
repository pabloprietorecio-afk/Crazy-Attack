extends SceneTree
## Capturas (o vídeo con --write-movie) de la llegada y la pelea del titán (scripts/titan.gd).
## Salta antes de que asome el titán, con un pelotón fijo, y deja jugar al bot.
## Uso: godot --path . --resolution 720x1280 -s tests/shots_titan.gd -- out=carpeta [nivel=5] [cada=20] [fin=1500] [bot=1]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_titan"
var lv: int = 5
var every: int = 20
var last: int = 1500
var shot_n: int = 0
var jumped: bool = false
var use_bot: bool = true
var snaps: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("nivel="):
			lv = int(a.substr(6))
		elif a.begins_with("cada="):
			every = int(a.substr(5))
		elif a.begins_with("fin="):
			last = int(a.substr(4))
		elif a.begins_with("bot="):
			use_bot = a.substr(4) == "1"
		elif a == "sin_capturas":
			snaps = false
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
	if not snaps:
		return
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%03d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 20:
		main.set("autoplay", use_bot)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
		main.set("count", 70)
	if frame == 24 and not jumped:
		jumped = true
		for zb in main.get("zombies"):
			zb["dead"] = true
			(zb["node"] as Node3D).visible = false
		main.set("squad_z", float(main.get("z_stop")) + Titan.REVEAL_DISTANCE + 8.0)
	if frame < 24:
		return false
	if int(main.get("count")) < 40 and main.get("titan") != null and not main.get("titan").fighting():
		main.set("count", 70)
	var tt = main.get("titan")
	var ph: String = tt.phase if tt != null else "-"
	if frame % every == 0:
		_snap(ph)
	if frame % 30 == 0:
		var b: Dictionary = main.get("boss")
		print("f=", frame, " fase=", ph, " count=", main.get("count"), " hp=", b.get("hp", 0), "/", b.get("max", 0), " estado=", main.get("state"))
	if frame >= last or int(main.get("state")) == 3:
		print("FIN f=", frame, " estado=", main.get("state"), " gana=", main.get("result_won"), " count=", main.get("count"))
		return true
	return false
