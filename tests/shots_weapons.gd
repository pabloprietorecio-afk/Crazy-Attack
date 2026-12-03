extends SceneTree
## Capturas de la ronda 10: puerta de arma (cerrada, abierta a tiros), artillero con la
## ametralladora y con el lanzallamas, y jefes por relevos (balones de playa del oso,
## salto del compañero, chillido de la muñeca y salto del conejo con su círculo rojo).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_weapons.gd -- out=carpeta

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_weapons"
var phase: int = 0
var mark: int = 0
var shot_n: int = 0
var gate: Dictionary = {}
var only: String = ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("solo="):
			only = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _new_level(lv: int, diff: int) -> void:
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lv)
	main.set("difficulty", diff)
	main.call("setup_level")


func _setup() -> void:
	if only == "jefes":
		_start_boss()
		return
	# un nivel con puerta de ametralladora
	for lv in range(2, 12):
		_new_level(lv, 1)
		for g in main.get("gates"):
			for side in ["left", "right"]:
				var op: Dictionary = g[side]
				if op["op"] == "w" and op["w"] == "ametralladora":
					gate = g
					break
			if not gate.is_empty():
				break
		if not gate.is_empty():
			print("PUERTA nivel=", lv, " z=", gate["z"])
			main.set("autoplay", true)
			main.call("start_run")
			main.get("hud").get("hint").visible = false
			main.set("count", 250)
			main.set("squad_z", float(gate["z"]) + 30.0)
			var wl: bool = gate["left"]["op"] == "w"
			main.set("autoplay", false)
			main.set("target_x", -2.0 if wl else 2.0)
			main.set("squad_x", -2.0 if wl else 2.0)
			main.call("_update_camera", 1.0)
			phase = 1
			mark = frame
			return
	print("SIN PUERTA DE ARMA")
	quit()


func _start_boss() -> void:
	_new_level(7, 1)
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("squad_z", float(main.get("z_stop")) + 1.0)
	main.set("count", 260)
	main.call("_update_camera", 1.0)
	phase = 10
	mark = frame


func _jump_to_horde(min_ahead: float, back: float) -> bool:
	var groups: Array = main.get("groups")
	var sz: float = main.get("squad_z")
	var best: int = -1
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		if int(g["alive"]) >= 6 and float(g["z"]) < sz - min_ahead and (best < 0 or float(g["z"]) > float(groups[best]["z"])):
			best = gi
	if best < 0:
		return false
	main.set("squad_z", float(groups[best]["z"]) + back)
	return true


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 2400:
		quit()
	if main == null or phase == 0:
		return false
	var k: int = frame - mark
	match phase:
		1:
			# delante de la puerta: el bot se pone en el lado del arma y la abre a tiros
			main.set("count", max(int(main.get("count")), 200))
			if k == 4:
				_snap("puerta_cerrada")
			if k > 3:
				var wl2: bool = gate["left"]["op"] == "w"
				main.set("target_x", -2.0 if wl2 else 2.0)
			if k == 22:
				_snap("puerta_disparos")
			if gate["used"]:
				print("PUERTA CRUZADA SIN ABRIR")
				phase = 3
				mark = frame
			var op: Dictionary = gate["left"] if gate["left"]["op"] == "w" else gate["right"]
			if op["open"] and not gate.has("_shot"):
				gate["_shot"] = true
				mark = frame
				phase = 2
		2:
			if k == 4:
				_snap("puerta_abierta")
			if gate["used"]:
				phase = 3
				mark = frame
		3:
			if k == 10:
				_snap("artillero_coge")
			if k == 20:
				# en otro nivel, contra hordas: ametralladora y luego lanzallamas
				_new_level(4, 1)
				main.set("autoplay", true)
				main.call("start_run")
				main.get("hud").get("hint").visible = false
				main.set("count", 120)
				_jump_to_horde(40.0, 30.0)
				main.call("_update_camera", 1.0)
				main.call("_give_weapon", "ametralladora", Vector3(0, 1, float(main.get("squad_z"))))
			if k > 20:
				main.set("count", max(int(main.get("count")), 100))
			if k in [50, 62, 74]:
				_snap("ametralladora")
			if k == 90:
				_jump_to_horde(30.0, 15.0)
				main.call("_update_camera", 1.0)
				main.call("_give_weapon", "lanzallamas", Vector3(0, 1, float(main.get("squad_z"))))
			if k in [112, 122, 132, 142]:
				_snap("lanzallamas")
			if k == 150:
				_start_boss()
		10:
			main.set("count", max(int(main.get("count")), 150))
			var boss: Dictionary = main.get("boss")
			if k in [60, 100, 140]:
				_snap("jefe_balones")
			if k == 150 and not boss.is_empty():
				boss["hp"] = float(boss["max"]) * 0.15
			if k in [175, 190, 205]:
				_snap("relevo")
			if k == 260 and not boss.is_empty():
				boss["throw_cd"] = 0.0
			if k in [268, 280]:
				_snap("muneca_chillido")
			if k == 330 and not boss.is_empty():
				boss["hp"] = 1.0
			if k == 360:
				var b2: Dictionary = main.get("boss")
				b2["throw_cd"] = 0.0
				if b2.get("tstate", "") == "enter":
					b2["throw_cd"] = 0.05
			if k in [400, 412, 424, 436]:
				_snap("conejo_salto")
			if k > 460:
				quit()
	return false
