extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(720, 1280)
	root.disable_3d = true
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	root.add_child(game)
	var hud: Hud = game.hud
	var button := hud.rank_button
	var play: Button = button.get_parent().get_child(1)
	var errors := 0
	for lang in Idioma.codes():
		TranslationServer.set_locale(lang)
		game._on_lang_changed()
		for i in Grados.RANKS.size():
			hud.set_rank(i, Grados.RANKS[i][1])
			for frame in 4:
				await process_frame
			var rect := button.get_global_rect()
			var text := hud.rank_caption
			var caption: Label = text.get_parent().get_child(1)
			if not rect.encloses(text.get_global_rect()) or not rect.encloses(caption.get_global_rect()) or text.text != tr(Grados.rank_name(i)) or hud.rank_badge.rank != i:
				push_error("%s %s %s %s" % [lang, text.text, text.get_global_rect(), rect])
				errors += 1
		if button.get_global_rect().end.x >= play.global_position.x or play.size.x <= button.size.x or play.get_global_rect().end.x > 670 or play.get_global_rect().end.y > 1280:
			push_error("%s %s" % [lang, play.get_global_rect()])
			errors += 1
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = hud.rank_badge.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	if not game.dossier.visible or game.dossier.page != 0:
		errors += 1
	print("Rango en menú · errores = ", errors)
	game.queue_free()
	await process_frame
	quit(errors)
