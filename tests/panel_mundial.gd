extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	root.size = Vector2i(720,1280)
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	var p = m.dossier
	for lang in Idioma.codes():
		if lang!="es" and DisplayServer.get_name()!="headless":
			continue
		TranslationServer.set_locale(lang)
		m._on_lang_changed()
		p.refresh()
		for i in [-3,-1,0,1,2,3,4,5]:
			root.disable_3d = i!=-3
			if i == -3:
				p.hide()
			else:
				p.open(i)
			for j in (5 if DisplayServer.get_name()=="headless" else 8):
				await process_frame
			var box = m.hud.menu_box if i == -3 else p.body
			if box.size.x > 676 or (i == -3 and box.get_global_rect().end.y>1280):
				push_error("%s %d %s" % [lang,i,box.get_global_rect()])
			if lang=="es":
				print(i," ",box.get_global_rect())
				if DisplayServer.get_name()!="headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("/tmp/toy-%d.png"%i)
	m.queue_free()
	await process_frame
	quit()
