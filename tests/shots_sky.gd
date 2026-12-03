extends SceneTree
## Capturas de los ataques del cielo (ronda 10): avión de juguete que suelta osos bola con
## círculos rojos, globo de colores que baja (reventado a tiros y aterrizando con osos) y
## gigante de un lado que aparta el tanque de un manotazo.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_sky.gd -- out=carpeta [solo=avion|globo|manotazo]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_sky"
var phase: int = 0
var mark: int = 0
var shot_n: int = 0
var only: String = ""
var giant: Dictionary = {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("solo="):
			only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_next.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _new_level(lv: int) -> void:
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lv)
	main.set("difficulty", 1)
	main.call("setup_level")


## Deja el pelotón justo antes del primer suceso del cielo de ese tipo
func _go_to(kind: String, cnt: int) -> bool:
	for lv in range(4, 11):
		_new_level(lv)
		for ev in main.get("sky"):
			if ev["kind"] == kind:
				main.set("autoplay", true)
				main.call("start_run")
				main.get("hud").get("hint").visible = false
				main.set("count", cnt)
				main.set("squad_z", float(ev["z"]) + 4.0)
				# los sucesos que quedan detrás ya no saltan
				for ev2 in main.get("sky"):
					if float(ev2["z"]) > float(ev["z"]) + 1.0:
						ev2["done"] = true
				# fuera los peluches y brutos cercanos: que se vea el suceso solo
				for zb in main.get("zombies"):
					var zz: float = (zb["pos"] as Vector3).z
					if absf(zz - float(ev["z"])) < 45.0:
						zb["dead"] = true
						(zb["node"] as Node3D).visible = false
				main.call("_update_camera", 1.0)
				print("SUCESO ", kind, " nivel=", lv, " z=", ev["z"])
				return true
	print("SIN SUCESO ", kind)
	return false


func _next() -> void:
	phase += 1
	mark = frame
	match phase:
		1:
			if only != "" and only.find("avion") < 0 or not _go_to("avion", 60):
				_next.call_deferred()
		2:
			if only != "" and only.find("globo") < 0 or not _go_to("globo", 120):
				phase = 3
				_next.call_deferred()
		3:
			if only != "" and only.find("globo") < 0 or not _go_to("globo", 4):
				_next.call_deferred()
		4:
			if only != "" and only.find("manotazo") < 0:
				quit()
				return
			_new_level(6)
			var gs: Array = main.get("giants")
			if gs.is_empty():
				print("SIN GIGANTES")
				quit()
				return
			giant = gs[0]
			main.set("autoplay", true)
			main.call("start_run")
			main.get("hud").get("hint").visible = false
			main.set("count", 80)
			main.set("squad_z", float(giant["z"]) + 34.0)
			main.set("sky", [])
			for zb in main.get("zombies"):
				var zz: float = (zb["pos"] as Vector3).z
				if absf(zz - float(giant["z"])) < 50.0:
					zb["dead"] = true
					(zb["node"] as Node3D).visible = false
			main.call("_update_camera", 1.0)
			main.call("_launch_tank")
		_:
			quit()


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 3000:
		quit()
	if main == null:
		return false
	var k: int = frame - mark
	match phase:
		1:
			main.set("count", max(int(main.get("count")), 40))
			if k in [6, 18, 26, 34, 48, 70, 84, 100]:
				_snap("avion")
			if k > 130:
				_next()
		2:
			main.set("count", max(int(main.get("count")), 100))
			if k in [40, 80, 120, 150]:
				_snap("globo_tiros")
			if k > 175:
				_next()
		3:
			# pocos soldados: el globo llega al suelo y salen los osos
			main.set("count", 4)
			main.set("autoplay", false)
			for b in main.get("balloons"):
				if int(b["state"]) == 0:
					b["hp"] = 99999.0
			if k in [120, 205, 228, 250]:
				_snap("globo_aterriza")
			if k > 262:
				_next()
		4:
			main.set("count", max(int(main.get("count")), 60))
			if int(giant.get("state", 0)) >= 1 and not giant.has("_seen"):
				giant["_seen"] = true
				mark = frame
				phase = 5
		5:
			# que no lo tumben a tiros antes del golpe: se quiere ver el manotazo
			if int(giant["state"]) == 1:
				giant["hp"] = 99999.0
			if k in [10, 30, 46, 52, 60, 72]:
				_snap("manotazo")
			if k > 80:
				quit()
	return false
