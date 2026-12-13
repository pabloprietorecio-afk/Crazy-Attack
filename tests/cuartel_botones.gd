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
	# Medir los píxeles visibles sin contar el margen de cada celda del atlas.
	var atlas := Hud.SHOP_ACTIONS.get_image()
	var cell := atlas.get_height()
	if atlas.get_width() != cell * 3 or not atlas.has_mipmaps():
		push_error("Atlas del cuartel sin tres celdas o sin mipmaps")
		errors += 1
	for i in 3:
		var action: Hud.ShopAction = i as Hud.ShopAction
		var button: Button = row.get_child(i)
		var dest := hud._shop_icon_rect(button, action)
		var visible := atlas.get_region(Rect2i(i * cell, 0, cell, cell)).get_used_rect()
		var height_px := visible.size.y * dest.size.y / cell
		print(button.text, " · alto visible: ", height_px)
		if height_px < 34 or height_px > 46 or button.custom_minimum_size.y < 124:
			push_error("Escala incorrecta de " + button.text)
			errors += 1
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
				var icon := hud._shop_icon_rect(button, button.get_index() as Hud.ShopAction)
				if icon.position.x < 0 or icon.end.x > rect.size.x or absf(icon.get_center().x - rect.size.x * 0.5) > 0.5:
					push_error("Icono fuera de centro: " + button.text)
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
