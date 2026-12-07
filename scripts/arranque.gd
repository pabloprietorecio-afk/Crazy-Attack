extends Node
## Escena de arranque (Pablo, 7 dic: «el juego tarda ~15 s en cargar y se ve la pantalla en blanco; lo primero, la
## intro de OsoStudio y después un Cargando... animado»). Es la escena principal del proyecto y pesa muy poco: enseña
## el sello de OsoStudio al instante, debajo la pantalla de CARGANDO (scripts/pantalla_carga.gd), y mientras tanto
## carga el juego (scenes/main.tscn y todos sus scripts) en otro hilo. Cuando está cargado y el sello ha terminado,
## monta el juego debajo, quita la pantalla de carga y arranca la intro del título.
## main.gd sabe que viene de aquí por la marca «arranque» del árbol (no vuelve a enseñar el sello).

const MAIN := "res://scenes/main.tscn"
## Lo que pesa cargar los scripts frente a montar el juego, para repartir la barra.
const LOAD_SHARE := 0.55

var _splash_done := false
var _carga: PantallaCarga
var _carga_layer: CanvasLayer
var _main_added := false
## Tarea (en otro hilo) que prepara los sonidos sintetizados mientras tanto (Sfx.prebuild).
var _sfx_task := -1


func _ready() -> void:
	Idioma.start()
	get_tree().set_meta("arranque", true)
	ResourceLoader.load_threaded_request(MAIN, "", true)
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


func _process(_delta: float) -> void:
	if _main_added:
		return
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(MAIN, prog)
	if prog.size() > 0:
		_carga.progress = float(prog[0]) * LOAD_SHARE * (0.9 if st == ResourceLoader.THREAD_LOAD_LOADED and not (_sfx_task >= 0 and WorkerThreadPool.is_task_completed(_sfx_task)) else 1.0)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _sfx_task < 0:
		_sfx_task = WorkerThreadPool.add_task(Sfx.prebuild, true, "sonidos")
	var sfx_ready := _sfx_task >= 0 and WorkerThreadPool.is_task_completed(_sfx_task)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _splash_done and sfx_ready:
		WorkerThreadPool.wait_for_task_completion(_sfx_task)
		_main_added = true
		_carga.progress = LOAD_SHARE + 0.05
		# un par de fotogramas con la barra avanzando antes del bloqueo de montar el juego
		await get_tree().process_frame
		await get_tree().process_frame
		_mount()
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_main_added = true
		push_error("arranque: no se pudo cargar %s, se carga a la vieja usanza" % MAIN)
		get_tree().remove_meta("arranque")
		get_tree().change_scene_to_file(MAIN)


func _mount() -> void:
	var ps: PackedScene = ResourceLoader.load_threaded_get(MAIN)
	var main := ps.instantiate()
	# el juego se monta debajo de la pantalla de carga (capa 101, por encima de todo lo del juego)
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	_carga.progress = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	var intro = main.get("title_intro")
	if is_instance_valid(intro) and main.has_method("_menu_logo_rect"):
		intro.target_rect = main._menu_logo_rect()
		intro.play()
	var tw := create_tween()
	tw.tween_property(_carga, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
