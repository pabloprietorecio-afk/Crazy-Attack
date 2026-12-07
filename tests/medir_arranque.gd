extends SceneTree
## Mide cuánto tarda cada fase del arranque. Uso: godot --path . -s tests/medir_arranque.gd [-- --sonidos-antes]
## (con --sonidos-antes, los sonidos se preparan antes, como hace scripts/arranque.gd en otro hilo).

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var ps: PackedScene = load("res://scenes/main.tscn")
	var t1 := Time.get_ticks_msec()
	if OS.get_cmdline_user_args().has("--sonidos-antes"):
		Sfx.prebuild()
		print("sonidos aparte: %d ms" % (Time.get_ticks_msec() - t1))
		t1 = Time.get_ticks_msec()
	var m := ps.instantiate()
	var t2 := Time.get_ticks_msec()
	root.add_child(m)
	var t3 := Time.get_ticks_msec()
	await process_frame
	var t4 := Time.get_ticks_msec()
	for i in 5:
		await process_frame
	var t5 := Time.get_ticks_msec()
	print("cargar main.tscn y scripts: %d ms" % (t1 - t0))
	print("instanciar: %d ms" % (t2 - t1))
	print("_ready (construir todo): %d ms" % (t3 - t2))
	print("primer fotograma: %d ms" % (t4 - t3))
	print("5 fotogramas más: %d ms" % (t5 - t4))
	quit()
