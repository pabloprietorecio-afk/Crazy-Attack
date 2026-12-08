extends SceneTree
## Intro del título «TOY SOLDIER Z» (scripts/intro_titulo.gd): piezas, disparos a su hora, llegada al sitio del logo,
## final sola y salto con un toque. Uso: godot --headless --path . -s tests/test_intro_titulo.gd

var fallos := 0
var hechos := 0


func _initialize() -> void:
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	root.add_child(holder)
	await process_frame
	var fin := [false]
	var it := IntroTitulo.new()
	it.muted = true
	it.finished.connect(func(): fin[0] = true)
	holder.add_child(it)
	await process_frame
	_ok(it._words.size() == 3, "tres piezas: TOY, SOLDIER y Z")
	var tex_ok := true
	for k in it._words:
		var tr: TextureRect = it._words[k].get_child(1)
		if tr.texture == null:
			tex_ok = false
	_ok(tex_ok, "las tres piezas tienen imagen")
	_ok(it._players.has("intro_musica"), "la música carga")
	await create_timer(0.5).timeout
	_ok(not it._words["toy"].visible, "sin play() no dispara")
	it.play()
	await create_timer(IntroTitulo.SHOT_TOY + 0.1).timeout
	_ok(it._words["toy"].visible and not it._words["soldier"].visible, "primer cañonazo: TOY")
	await create_timer(IntroTitulo.SHOT_Z - IntroTitulo.SHOT_TOY + 0.9).timeout
	_ok(it._shots_done == 3, "tres cañonazos")
	var en_sitio := true
	for k in it._words:
		var w: Control = it._words[k]
		if w.position.distance_to(w.get_meta("home")) > 1.0 or absf(w.scale.x - 1.0) > 0.02:
			en_sitio = false
	_ok(en_sitio, "cada pieza acaba en su sitio del logo")
	_ok(not fin[0], "aún no ha terminado")
	await create_timer(IntroTitulo.HOLD_END - IntroTitulo.SHOT_Z + IntroTitulo.IRIS).timeout
	_ok(fin[0], "termina sola con el iris")
	var it2 := IntroTitulo.new()
	it2.muted = true
	var f2 := [false]
	it2.finished.connect(func(): f2[0] = true)
	holder.add_child(it2)
	await process_frame
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	it2._gui_input(ev)
	await create_timer(0.6).timeout
	_ok(f2[0], "un toque la salta")
	print("%d comprobaciones, %d fallos" % [hechos, fallos])
	if fallos == 0:
		print("TODO OK")
	quit(1 if fallos > 0 else 0)


func _ok(cond: bool, nombre: String) -> void:
	hechos += 1
	if not cond:
		fallos += 1
		print("FALLA: ", nombre)
	else:
		print("ok: ", nombre)
