extends Node
## Escena de arranque (Pablo, 7 dic: «el juego tarda ~15 s en cargar y se ve la pantalla en blanco; lo primero, la
## intro de OsoStudio y después un Cargando... animado»). Es la escena principal del proyecto y pesa muy poco: enseña
## el sello de OsoStudio al instante, debajo la pantalla de CARGANDO (scripts/pantalla_carga.gd), y mientras tanto
## carga el juego (scenes/main.tscn y todos sus scripts) en otro hilo. Cuando está cargado y el sello ha terminado,
## monta el juego debajo, quita la pantalla de carga y arranca la intro del título.
## main.gd sabe que viene de aquí por la marca «arranque» del árbol (no vuelve a enseñar el sello).

const MAIN := "res://scenes/main.tscn"
const LOAD_SHARE := 0.48
const LEGACY_SAVES := ["crazy_attack.cfg", "entrenamiento.cfg", "idioma.cfg", "monetizacion.cfg"]

var _splash_done := false
var _carga: PantallaCarga
var _carga_layer: CanvasLayer
var _main_added := false
var _request_started := false
var _failed := false
## Tarea (en otro hilo) que prepara los sonidos sintetizados mientras tanto (Sfx.prebuild).
var _sfx_task := -1


func _ready() -> void:
	_migrate_saves()
	Idioma.start()
	get_tree().set_meta("arranque", true)
	get_viewport().disable_3d = true
	_carga_layer = CanvasLayer.new()
	_carga_layer.layer = 101
	add_child(_carga_layer)
	_carga = PantallaCarga.new()
	_carga_layer.add_child(_carga)
	var layer := CanvasLayer.new()
	layer.layer = 102
	add_child(layer)
	var splash := OsoSplash.new()
	layer.add_child(splash)
	splash.finished.connect(func() -> void:
		_splash_done = true
		layer.queue_free())
	# Primero pintar el sello. En móvil no saturar el pool con subhilos de importación.
	await get_tree().process_frame
	await get_tree().process_frame
	_request_started = true
	if ResourceLoader.load_threaded_request(MAIN, "PackedScene", not OS.has_feature("mobile")) != OK:
		_show_failure()


func _process(_delta: float) -> void:
	if _main_added or not _request_started or _failed:
		return
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(MAIN, prog)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not prog.is_empty():
		_carga.update_progress(float(prog[0]) * LOAD_SHARE, "Cargando recursos")
	if st == ResourceLoader.THREAD_LOAD_LOADED and _sfx_task < 0:
		_sfx_task = WorkerThreadPool.add_task(Sfx.prebuild, true, "sonidos")
		_carga.update_progress(LOAD_SHARE, "Preparando sonido")
	var sfx_ready := _sfx_task >= 0 and WorkerThreadPool.is_task_completed(_sfx_task)
	if st == ResourceLoader.THREAD_LOAD_LOADED and sfx_ready:
		_carga.update_progress(0.61, "Montando el juego")
	if st == ResourceLoader.THREAD_LOAD_LOADED and _splash_done and sfx_ready:
		WorkerThreadPool.wait_for_task_completion(_sfx_task)
		_main_added = true
		await get_tree().process_frame
		_mount()
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_show_failure()


func _show_failure() -> void:
	if _failed:
		return
	_failed = true
	_carga.show_failure(func() -> void:
		get_tree().remove_meta("arranque")
		get_tree().reload_current_scene())


func _mount() -> void:
	var ps: PackedScene = ResourceLoader.load_threaded_get(MAIN)
	if ps == null:
		_show_failure()
		return
	var main := ps.instantiate()
	main.connect("startup_progress", _carga.update_progress)
	# el juego se monta debajo de la pantalla de carga (capa 101, por encima de todo lo del juego)
	get_tree().root.add_child(main)
	await Signal(main, "startup_ready")
	get_tree().current_scene = main
	get_viewport().disable_3d = false
	_carga.update_progress(1.0, "CARGANDO")
	await get_tree().process_frame
	await get_tree().process_frame
	var intro = main.get("title_intro")
	if is_instance_valid(intro) and main.has_method("_menu_logo_rect"):
		intro.target_rect = main._menu_logo_rect()
		intro.play()
	var tw := create_tween()
	tw.tween_property(_carga, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


func _migrate_saves() -> void:
	var current := OS.get_user_data_dir()
	var previous := current.get_base_dir().path_join("Toy War Z")
	if current == previous or not DirAccess.dir_exists_absolute(previous):
		return
	for file in LEGACY_SAVES:
		var source := previous.path_join(file)
		var destination := current.path_join(file)
		if FileAccess.file_exists(source) and not FileAccess.file_exists(destination):
			DirAccess.copy_absolute(source, destination)
