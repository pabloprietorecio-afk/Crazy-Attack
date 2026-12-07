extends SceneTree
## Capturas de los dos ataques del muñeco de ventrílocuo (7 dic, primero de los siete
## personajes nuevos de IA): dentellada (castañeteo y salto con la boca abierta) y mirada del
## ojo amarillo (cono que persigue al pelotón y lo deja de madera).
##
## Uso: godot --path . --rendering-method mobile --fixed-fps 60 --resolution 720x1280 \
##            -s tests/ventrilocuo.gd -- out=DIR
##
## Hace falta --fixed-fps: por software (lavapipe) cada cuadro tarda casi un segundo real y sin
## él la partida se acaba antes de que entre el jefe.
var main: Node
var out := "/tmp/ventri"
var frame := 0
var phase := 0
var mark := 0
var n := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	_setup.call_deferred()

func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 7)
	main.set("test_roster", ["ventrilocuo"])
	main.set("difficulty", 1)
	main.call("setup_level")

func _snap(nm: String) -> void:
	n += 1
	print("SHOT ", nm, " frame ", frame)
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, nm])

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
		# espera al jefe y hace entrar al ventrílocuo en el relevo
		if int(main.get("state")) == 2 and bool(main.get("boss").get("active", false)):
			main.call("_tag_out")
			phase = 1
			mark = frame
	elif phase == 1:
		var b: Dictionary = main.get("boss")
		b["hp"] = maxf(float(b["hp"]), float(b["max"]) * 0.7)
		if String(b.get("look", "")) != "ventrilocuo":
			return false
		var e: int = frame - mark
		# dentellada a los 2 s y mirada a los 7 s, con capturas en los momentos buenos
		if e == 120 and not OS.has_environment("CA_SOLO_MIRADA"):
			main.call("_charge_start", false, true)
		elif e == 160:
			_snap("dentellada_castaneteo")
		elif e == 190:
			_snap("dentellada_salto")
		elif e == 210:
			_snap("dentellada_golpe")
		elif e == 420:
			main.call("_gaze_start")
		elif e == 450:
			_snap("mirada_enfoca")
		elif e == 540:
			_snap("mirada_llena")
		elif e == 600:
			_snap("pelea")
		elif e > 640:
			print("FIN soldados ", main.get("count"))
			quit()
	if frame % 300 == 0:
		print("f ", frame, " state ", main.get("state"), " fase ", phase, " jefe ", main.get("boss").get("look", "?"))
	if frame > 2400:
		print("SIN JEFE")
		quit()
	return false
