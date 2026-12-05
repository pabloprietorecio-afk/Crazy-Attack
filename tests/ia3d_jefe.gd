extends SceneTree
## Experimento modelo por IA (5 dic): el conejo jefe peleando en la playa (misión 5), con el
## modelo de IA (ia=1) o el de dibujos de ahora (ia=0).
## Uso: godot --path . --resolution 720x1280 -s tests/ia3d_jefe.gd -- out=DIR ia=1
var main: Node
var frame := 0
var out := "/tmp/ia3d_jefe"
var ia := true
var phase := 0
var mark := 0
var shot := 0
var lz_shots := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("ia="): ia = a.substr(3) == "1"
	DirAccess.make_dir_recursive_absolute(out)
	_setup.call_deferred()

func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("ia_conejo", ia)
	main.set("level", 5)
	main.set("difficulty", 1)
	main.call("setup_level")

func _snap(n: String) -> void:
	shot += 1
	root.get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [out, "ia" if ia else "dibujo", shot, n])

func _conejo() -> Dictionary:
	for b in main.get("bosses"):
		if String(b["look"]) == "conejo":
			return b
	return {}

func _process(_d: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 30:
		main.set("autoplay", true)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
		main.get("hud").call("set_gfx", true, true)
	if frame < 40:
		return false
	if phase == 0:
		main.set("squad_z", float(main.get("z_stop")) + 26.0)
		main.set("count", 120)
		phase = 1
	elif phase == 1:
		main.set("count", 120)
		if int(main.get("state")) == 2 and bool(main.get("boss").get("active", false)):
			main.call("_tag_out")
			phase = 2
			mark = frame
	elif phase == 2:
		main.set("count", 120)
		var c := _conejo()
		if not c.is_empty():
			c["hp"] = max(float(c["hp"]), float(c["max"]) * 0.55)
		if not c.is_empty() and float(c.get("lz_t", -1.0)) > 0.45 and lz_shots < 2:
			lz_shots += 1
			_snap("laser")
		if frame - mark == 1:
			print("MARCA ", frame)
		if frame - mark in [150, 200, 250, 300, 350, 400]:
			_snap("conejo")
		if frame - mark > 430:
			quit()
	if frame > 4000:
		print("SIN CONEJO")
		quit()
	return false
