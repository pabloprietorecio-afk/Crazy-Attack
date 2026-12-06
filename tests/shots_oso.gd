extends SceneTree
## Capturas del sello de OsoStudio al arrancar, con el juego de verdad debajo (escena principal).
## Con render por software todo va más lento: el sello completo sale hacia los 7-9 s.
## Uso: xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/shots_oso.gd -- out=DIR

func _initialize() -> void:
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var t0 := Time.get_ticks_msec()
	for at in [0.5, 1.5, 2.5, 4.0, 6.0, 9.0]:
		while Time.get_ticks_msec() - t0 < at * 1000.0:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/oso_%04d.png" % [out, int(at * 1000)])
	quit()
