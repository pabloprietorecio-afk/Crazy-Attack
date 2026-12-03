extends SceneTree
## Capturas de los brutos (grandes especiales entre las hordas), de un gigante asomando por un
## lado de la regla con su zona roja y su manotazo, y del jefe rugiendo en su pelea.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_giants.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_giants"
var phase: int = 0
var mark: int = 0
var shot_n: int = 0
var brute_i: int = 0
var looks_seen: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a == "solo=gigantes":
			brute_i = 99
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
	main.set("level", 7)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	phase = 1 if brute_i < 99 else 2
	mark = frame


## Siguiente bruto por delante (de un tipo no visto aún si lo hay)
func _next_brute() -> Dictionary:
	var sz: float = main.get("squad_z")
	var best: Dictionary = {}
	for zb in main.get("zombies"):
		if zb.get("brute", false) and not zb["dead"] and float(zb["pos"].z) < sz - 10.0:
			if best.is_empty() or (not looks_seen.has(zb["pose_kind"]) and looks_seen.has(best["pose_kind"])):
				best = zb
	return best


func _process(_delta: float) -> bool:
	frame += 1
	if main == null or phase == 0:
		return false
	main.set("count", max(int(main.get("count")), 60))
	var k: int = frame - mark
	match phase:
		1:
			# bruto: se salta a unos metros de él
			if k == 2:
				var b: Dictionary = _next_brute()
				if b.is_empty():
					print("SIN BRUTOS")
					phase = 2
					mark = frame
					return false
				looks_seen.append(b["pose_kind"])
				print("BRUTO ", b["name"], " z=", b["pos"].z)
				main.set("squad_z", float(b["pos"].z) + 22.0)
			elif k == 40:
				_snap("bruto_llega")
			elif k == 100:
				_snap("bruto_pelea")
				brute_i += 1
				mark = frame
				if brute_i >= 2:
					phase = 2
		2:
			# gigante de un lado
			if k == 2:
				var gs: Array = main.get("giants")
				var sz: float = main.get("squad_z")
				var tgt: Dictionary = {}
				for g in gs:
					if int(g["state"]) == 0 and float(g["z"]) < sz - 20.0:
						tgt = g
						break
				if tgt.is_empty():
					print("SIN GIGANTES")
					phase = 3
					mark = frame
					return false
				print("GIGANTE lado=", tgt["side"], " z=", tgt["z"])
				main.set("squad_z", float(tgt["z"]) + 20.0)
			elif k in [34, 44, 52, 58, 64, 72]:
				_snap("gigante")
			elif k == 120:
				phase = 3
				mark = frame
		3:
			# jefe: al final de la regla, y captura cuando ruge
			if k == 2:
				main.set("squad_z", float(main.get("z_stop")) + 2.0)
			var boss: Dictionary = main.get("boss")
			if k > 10 and not boss.is_empty() and not boss["dead"] and boss["active"]:
				if k % 45 == 0:
					_snap("jefe")
				if float(boss.get("roar", 0.0)) > 1.0 and not boss.get("_shot", false):
					boss["_shot"] = true
					_snap("jefe_ruge")
			if k > 900 or (not boss.is_empty() and boss["dead"]):
				print("FIN jefe muerto=", boss.get("dead", false), " t=", k / 30.0)
				quit()
	return false
