extends SceneTree
## Capturas del ataque por el flanco (scripts/flanco.gd): salta hasta justo antes, deja que el
## bot apunte (o no, con pierde=1) y saca fotos de la entrada, la pelea, el final y la vuelta.
## Uso: godot --path . --resolution 720x1280 -s tests/shots_flanco.gd -- out=carpeta [nivel=4] [pierde=1]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_flanco"
var lv: int = 4
var lose: bool = false
var shot_n: int = 0
var started: int = -1
var jumped: bool = false
var last_phase: int = -1
var phase_frame: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("nivel="):
			lv = int(a.substr(6))
		if a == "pierde=1":
			lose = true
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
		main.set("count", 40)
	if frame < 40:
		return false
	var fl = main.get("flank")
	if fl == null or int(fl.phase) == 5 and started < 0:
		print("SIN FLANCO en el nivel ", lv)
		quit()
		return false
	if not jumped:
		jumped = true
		fl.set("no_bot_aim", lose)
		var z: float = float(fl.at_z) + 6.0
		main.set("squad_z", z)
		for zb in main.get("zombies"):
			var dz: float = z - float(zb["pos"].z)
			if dz > -40.0 and dz < 45.0:
				zb["dead"] = true
				(zb["node"] as Node3D).visible = false
		print("FLANCO z=", fl.at_z, " level_len=", main.get("level_len"), " tema=", main.get("theme"))
		return false
	var ph: int = fl.phase
	if ph != last_phase:
		print("fase ", ph, " frame ", frame, " count ", main.get("count"))
		last_phase = ph
		phase_frame = frame
		if ph == 1:
			started = frame
			_snap("antes")
	var pf: int = frame - phase_frame
	if ph == 1 and pf == 20:
		_snap("entrada")
	if ph == 2 and (pf == 10 or pf == 90 or pf == 200 or pf == 380):
		_snap("pelea_%d" % pf)
	if ph == 3 and (pf == 15 or pf == 70):
		_snap("abatido_%d" % pf)
	if ph == 4 and (pf == 12 or pf == 50):
		_snap("golpe_%d" % pf)
	if started > 0 and ph == 5:
		if pf == 30:
			_snap("vuelta")
		if pf == 40:
			print("FIN count ", main.get("count"))
			quit()
	if frame > 4000:
		quit()
	return false
