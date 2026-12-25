extends SceneTree
## Arranque (scripts/arranque.gd + pantalla_carga.gd): sello, pantalla de carga, juego cargado en otro hilo, intro
## del título al final; y que las hojas de dibujos se importan con mipmaps (main.gd ya no se los genera).
## Uso: godot --headless --path . -s tests/test_arranque.gd

var fallos := 0
var hechos := 0


func _initialize() -> void:
	var sin_mm: Array = []
	for f in DirAccess.get_files_at("res://assets/toon"):
		if f.ends_with(".png"):
			var imp := FileAccess.get_file_as_string("res://assets/toon/%s.import" % f)
			if not imp.contains("mipmaps/generate=true"):
				sin_mm.append(f)
	_ok(sin_mm.is_empty(), "todas las hojas de assets/toon/ se importan con mipmaps %s" % [sin_mm])
	var t0 := Time.get_ticks_msec()
	var arr: Node = load("res://scenes/arranque.tscn").instantiate()
	root.add_child(arr)
	current_scene = arr
	await process_frame
	var carga: PantallaCarga = null
	for c in arr.get_children():
		if c is CanvasLayer and c.get_child_count() > 0 and c.get_child(0) is PantallaCarga:
			carga = c.get_child(0)
	_ok(carga != null, "pantalla de carga debajo del sello")
	var main: Node = null
	var last_progress := 0.0
	var progress_samples := 0
	var monotonic := true
	while Time.get_ticks_msec() - t0 < 30000:
		await process_frame
		if is_instance_valid(carga):
			monotonic = monotonic and carga.progress >= last_progress
			if carga.progress > last_progress:
				progress_samples += 1
				last_progress = carga.progress
		if current_scene and current_scene.name == "Main":
			main = current_scene
			break
	_ok(main != null, "el juego se monta solo (%d ms)" % (Time.get_ticks_msec() - t0))
	_ok(monotonic and progress_samples >= 5 and last_progress == 1.0, "la carga avanza por etapas hasta el 100 %% (%d etapas)" % progress_samples)
	_ok(Time.get_ticks_msec() - t0 >= 2000, "no antes de que acabe el sello")
	if main == null:
		quit(1)
		return
	await create_timer(0.8).timeout
	var intro = main.get("title_intro") if main else null
	_ok(is_instance_valid(intro) and intro._t >= 0.0, "la intro del título está en marcha")
	_ok(not is_instance_valid(arr), "la escena de arranque se ha ido")
	var oso := 0
	for n in main.find_children("*", "OsoSplash", true, false):
		oso += 1
	_ok(oso == 0, "el juego no repite el sello")
	var m: Dictionary = main.sprite_sets.get("oso3d", {}).get("walk", {})
	_ok(m.has("path") and main._anim_tex(m) != null, "las hojas se cargan cuando hacen falta")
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
