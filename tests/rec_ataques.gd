extends SceneTree
## Vídeo (fotogramas) de los ataques nuevos de la ronda 15: zarpazo lateral del jefe oso o del oso
## grande y láser de los ojos del conejo jefe. El primer ataque lo esquiva el bot; el segundo,
## no (para ver el golpe).
## Ronda 16: modo=ojo graba al jefe oso arrancándose el ojo de botón y lanzándolo.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/rec_ataques.gd -- modo=oso|conejo|grande|ojo out=carpeta
var main: Node
var out_dir := "res://rec_ataques"
var modo := "oso"
var f := 0
var rec := -1
var n_atk := 0
var last_id := 0
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("modo="):
			modo = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_go.call_deferred()


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 4 if modo == "oso" or modo == "ojo" else (5 if modo == "conejo" else 3))
	main.set("difficulty", 1)
	main.call("setup_level")
	main.set("autoplay", true)
	main.set("bot_error", 0.0)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	if modo != "grande":
		main.set("squad_z", float(main.get("z_stop")) + 1.0)
		for zb in main.get("zombies"):
			zb["dead"] = true
			(zb["node"] as Node3D).visible = false


func _snap() -> void:
	frames += 1
	root.get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, frames])


func _attacker() -> Dictionary:
	if modo == "grande":
		for zb in main.get("zombies"):
			if zb["big"] and not zb.get("brute", false) and not zb["dead"]:
				return zb
		return {}
	return main.get("boss")


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	if f > 9000:
		print("sin terminar")
		quit()
	main.set("count", maxi(int(main.get("count")), 140))
	if modo != "grande" and int(main.get("state")) != 2:
		return false
	var b: Dictionary = _attacker()
	if b.is_empty():
		return false
	if modo == "conejo" and String(b.get("look", "")) != "conejo":
		b["hp"] = float(b["max"]) * 0.1
		return false
	# no dejar que el jefe muera mientras se graba
	# (con el ojo, por encima del 66 % para que no ruja a la vez y se vea solo el ojo)
	b["hp"] = maxf(float(b["hp"]), float(b["max"]) * (0.7 if modo == "ojo" else 0.5))
	var key := "lz_id" if modo == "conejo" else ("ey_id" if modo == "ojo" else "sw_id")
	var tkey := "lz_t" if modo == "conejo" else ("ey_t" if modo == "ojo" else "sw_t")
	if modo == "ojo" and float(b.get("ey_t", -1.0)) < 0.0 and (main.get("eyes") as Array).is_empty() and int(b.get("throw_n", 0)) % 3 != 2:
		b["throw_n"] = 2
	var id: int = int(b.get(key, 0))
	if id != last_id and float(b.get(tkey, -1.0)) >= 0.0:
		last_id = id
		n_atk += 1
		print("ATAQUE ", n_atk, " ", modo, " t=", b.get(tkey))
		if n_atk == 2:
			main.set("bot_error", 1.0)
		rec = 0
	if rec >= 0:
		_snap()
		rec += 1
		var c0 := int(main.get("count"))
		if rec == 1 or rec % 15 == 0:
			print("  fotograma ", frames, " ", tkey, "=", snappedf(float(b.get(tkey, -1.0)), 0.01), " pelotón=", c0, " x=", snappedf(float(main.get("squad_x")), 0.1))
		if rec >= (80 if modo == "ojo" else 66):
			rec = -1
			if n_atk >= 2:
				quit()
	return false
