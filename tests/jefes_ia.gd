extends SceneTree
## Capturas de los dos ataques de un jefe de IA (9 dic: mono_platillos, pato,
## cascanueces_engranajes; vale para cualquiera que use _new_boss_attack).
##
## Uso: godot --path . --rendering-method mobile --fixed-fps 60 --resolution 540x960 \
##            -s tests/jefes_ia.gd -- look=mono_platillos out=DIR
##
## Hace falta --fixed-fps: por software (lavapipe) cada cuadro tarda casi un segundo real.
var main: Node
var out := "/tmp/jefes_ia"
var look := "mono_platillos"
var frame := 0
var phase := 0
var mark := 0
var n := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("look="): look = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	_setup.call_deferred()

func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 7)
	main.set("test_roster", [look])
	main.set("difficulty", 1)
	main.call("setup_level")

func _snap(nm: String) -> void:
	n += 1
	print("SHOT ", nm, " frame ", frame)
	root.get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [out, look, n, nm])

func _process(_d: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 30:
		main.set("autoplay", true)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
	if frame == 45:
		main.set("squad_z", float(main.get("z_stop")) + 26.0)
	if frame > 40:
		main.set("count", 120)
	if phase == 0:
		if int(main.get("state")) == 2 and bool(main.get("boss").get("active", false)):
			main.call("_tag_out")
			phase = 1
			mark = frame
	elif phase == 1:
		var b: Dictionary = main.get("boss")
		b["hp"] = maxf(float(b["hp"]), float(b["max"]) * 0.7)
		b["throw_cd"] = 99.0   # los ataques los lanza la prueba
		if String(b.get("look", "")) != look:
			return false
		var e: int = frame - mark
		if e == 120 or e == 420:
			b["key_stun"] = 0.0
			b["key_hp"] = float(b["hp"])
			main.call("_new_boss_attack", look)
		elif e in [150, 170, 190, 215]:
			_snap("ataque1_%d" % e)
		elif e in [450, 470, 490, 515]:
			_snap("ataque2_%d" % e)
		elif e > 540:
			print("FIN soldados ", main.get("count"))
			quit()
	if frame % 300 == 0:
		print("f ", frame, " state ", main.get("state"), " fase ", phase, " jefe ", main.get("boss").get("look", "?"))
	if frame > 2400:
		print("SIN JEFE")
		quit()
	return false
