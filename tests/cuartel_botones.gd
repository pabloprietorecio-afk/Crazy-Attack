extends SceneTree
## Verifica las tres acciones del pie del cuartel en los seis idiomas del juego.

var trained := false
var played := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(720, 1280)
	root.content_scale_size = Vector2i(720, 1280)
	await process_frame
	var hud := Hud.new()
	root.add_child(hud)
	hud.training_pressed.connect(func(): trained = true)
	hud.play_pressed.connect(func(): played = true)
	hud.show_shop()
	var row: HBoxContainer = hud.shop_box.get_child(-1)
	var errors := 0
	for height in [1280, 1520, 1600]:
		root.size = Vector2i(720, height)
		for lang in ["es", "en", "de", "fr", "it", "pt"]:
			TranslationServer.set_locale(lang)
			for frame in 4:
				await process_frame
			var right := 0.0
			for button: Button in row.get_children():
				var rect := button.get_global_rect()
				if not root.get_visible_rect().encloses(rect) or rect.position.x < right or rect.size.x < button.get_combined_minimum_size().x:
					push_error("%s · %s · %s" % [lang, button.text, rect])
					errors += 1
				right = rect.end.x
	if row.get_child_count() != 3 or row.get_child(1).text != "ENTRENAR" or row.get_child(2).text != "¡A LA CARGA!":
		push_error("Orden de las acciones del cuartel")
		quit(1)
		return
	row.get_child(1).pressed.emit()
	if not trained or played:
		errors += 1
	row.get_child(2).pressed.emit()
	if not played or hud.shop.visible:
		errors += 1
	hud.show_shop()
	row.get_child(0).pressed.emit()
	if hud.shop.visible:
		errors += 1
	print("Cuartel · errores = ", errors)
	hud.queue_free()
	await process_frame
	quit(errors)
