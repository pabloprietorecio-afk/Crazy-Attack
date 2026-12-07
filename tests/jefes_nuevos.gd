extends SceneTree
## Jefes nuevos (5 dic): entra el compañero del nivel y se capturan sus dos ataques.
## Uso: godot --path . --resolution 720x1280 -s tests/jefes_nuevos.gd -- lvl=7 out=DIR [shots=1]
var main: Node
var frame := 0
var out := "/tmp/jefes_nuevos"
var lvl := 5
var look := ""
var shots := false
var phase := 0
var mark := 0
var n := 0
var seen := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("lvl="): lvl = int(a.substr(4))
		if a.begins_with("shots="): shots = a.substr(6) == "1"
		if a.begins_with("look="): look = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	_setup.call_deferred()

func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", lvl)
	if look != "":
		main.set("test_roster", [look])
	main.set("difficulty", 1)
	main.call("setup_level")

func _snap(nm: String) -> void:
	n += 1
	print("SHOT ", nm, " frame ", frame)
	if shots:
		root.get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [out, look, n, nm])

func _process(_d: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 30:
		main.set("autoplay", true)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
	if frame < 40:
		return false
	main.set("count", 120)
	if phase == 0:
		main.set("squad_z", float(main.get("z_stop")) + 26.0)
		phase = 1
	elif phase == 1:
		if int(main.get("state")) == 2 and bool(main.get("boss").get("active", false)):
			main.call("_tag_out")
			phase = 2
			mark = frame
	elif phase == 2:
		var b: Dictionary = main.get("boss")
		if not b.is_empty():
			b["hp"] = max(float(b["hp"]), float(b["max"]) * 0.6)
			if frame % 120 == 0:
				print("jefe ", b["look"], " activo ", b["active"], " throw_cd ", snappedf(float(b.get("throw_cd", 0)), 0.1))
			var ct := float(b.get("ch_t", -1.0))
			if ct > 0.5 and not seen.has("ch" + str(b.get("ch_id", 0))):
				seen["ch" + str(b.get("ch_id", 0))] = true
				_snap("carga")
			if ct > float(b.get("ch_wind", 1.0)) + 0.25 and not seen.has("chh" + str(b.get("ch_id", 0))):
				seen["chh" + str(b.get("ch_id", 0))] = true
				_snap("embiste")
		for j in main.get("jacks"):
			if not seen.has("j%d" % j["id"]) and float(j["t"]) > 0.3:
				seen["j%d" % j["id"]] = true
				_snap("diana")
			if not seen.has("jj%d" % j["id"]) and float(j["t"]) > float(j["warn"]) + 0.15:
				seen["jj%d" % j["id"]] = true
				_snap("caja")
		var cbs: Array = main.get("cbombs")
		if not cbs.is_empty() and not seen.has("cb%d" % int(cbs[0]["id"] / 10)) and float(cbs[0]["t"]) > 1.2:
			seen["cb%d" % int(cbs[0]["id"] / 10)] = true
			_snap("globos")
		for pb in main.get("pballs"):
			if String(pb.get("kind", "balon")) != "balon" and not seen.has("p%d" % pb["id"]) and float(pb["pos"].z) > float(b["pos"].z) + 6.0:
				seen["p%d" % pb["id"]] = true
				seen["p%d" % (pb["id"] + 1)] = true
				seen["p%d" % (pb["id"] + 2)] = true
				seen["p%d" % (pb["id"] + 3)] = true
				seen["p%d" % (pb["id"] + 4)] = true
				_snap(String(pb["kind"]))
		# mirada del ojo amarillo del ventrílocuo
		var gz: Dictionary = main.get("_gz")
		if not gz.is_empty():
			if not seen.has("gz0") and float(gz["t"]) > 0.4:
				seen["gz0"] = true
				_snap("mirada")
			if not seen.has("gz1") and float(gz["lock"]) > 0.9:
				seen["gz1"] = true
				_snap("mirada_llena")
		if (frame - mark) in [90, 230, 370, 510]:
			_snap("pelea")
		if frame - mark > (650 if shots else 1500):
			print("FIN soldados ", main.get("count"))
			quit()
	if frame % 300 == 0:
		print("f ", frame, " state ", main.get("state"), " phase ", phase, " boss ", main.get("boss").get("look", "?"), " act ", main.get("boss").get("active", false), " bosses ", main.get("bosses").size())
	if frame > 3500:
		quit()
	return false
