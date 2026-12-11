extends SceneTree

var gym: Entrenamiento
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func touch(x: float, y: float, down: bool, id := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = gym.field.size * Vector2(x, y)
	event.index = id
	event.pressed = down
	gym._field_input(event)

func punch(order: int) -> void:
	var x := 0.25 if order < 3 else 0.75
	touch(x, 0.8, true)
	touch(0.5 if order % 3 == 2 else x, 0.55 if order % 3 == 1 else 0.8, false)

func advance() -> void:
	var state: int = gym.g.state
	for i in 200:
		gym.gt += 0.016
		gym._esq_step(0.016)
		if gym.g.state != state:
			return
	check(false, "Estado bloqueado")

func run() -> void:
	TranslationServer.set_locale("es")
	gym = Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	gym._start("esquivar")
	gym.set_process(false)
	gym.phase = 1
	var g := gym.g
	var first: int = g.order
	var initial: float = g.window
	touch(0.25, 0.8, true, 1)
	punch((first+1)%6)
	punch(first)
	check(g.failed and g.hits == 0 and g.hands.is_empty(), "El fallo debe consumir la orden")
	advance()
	touch(0.25, 0.8, false, 1)
	check(g.order != first and g.state == gym.BoxPhase.ORDER, "Orden nueva tras fallo")
	advance()
	check(g.state == gym.BoxPhase.SLIP, "Esquiva al agotar tiempo")
	advance()
	punch(g.order)
	advance()
	check(g.hits == 1 and g.marks.max() == 1, "Marca al contacto")
	check(g.state == gym.BoxPhase.WARNING, "Aviso del guante")
	var x := 0.75 if g.attacker == 0 else 0.25
	touch(1-x, 0.8, true)
	touch(1.5-2*x, 0.8, false)
	check(not g.dodged, "Lado incorrecto")
	touch(x, 0.8, true)
	var drag := InputEventScreenDrag.new()
	drag.position = gym.field.size * Vector2(2*x-0.5, 0.8)
	gym._field_input(drag)
	advance()
	advance()
	check(g.dodges == 1 and g.combo == 1 and g.hurt == 0, "Defensa correcta")
	advance()
	check(g.window < initial, "Dificultad progresiva")
	for j in 3:
		punch(g.order)
		advance()
		if g.state == gym.BoxPhase.WARNING:
			break
	advance()
	advance()
	check(g.combo == 0 and g.hurt > 0, "Impacto recibido")
	advance()
	for order in 6:
		g.order = order
		punch(order)
		check(g.state == gym.BoxPhase.CONTACT, "Gesto %d" % order)
		advance()
		if g.state == gym.BoxPhase.WARNING:
			advance()
			advance()
			advance()
	check(g.hits == 10, "Recuento de golpes")
	# Rondas completas con distintos ritmos de pantalla y niveles. Redibujar todas las fases.
	for fps in [30, 60, 120]:
		gym._start("esquivar")
		gym.set_process(false)
		gym.L = 10 if fps == 120 else 0
		gym.rng.seed = 42
		gym._esq_init()
		gym.phase = 1
		gym.begin_btn.hide()
		gym.how_box.hide()
		g = gym.g
		var seen := {}
		while gym.gt < gym.DUR:
			if not seen.has(g.state):
				seen[g.state] = true
				gym.field.queue_redraw()
				await process_frame
				await process_frame
			if g.state == gym.BoxPhase.ORDER and gym.gt - g.since >= 0.62:
				punch(g.order)
			elif g.state == gym.BoxPhase.WARNING and not g.dodged and gym.gt - g.since > 0.44:
				x = 0.75 if g.attacker == 0 else 0.25
				touch(x, 0.8, true)
				touch(2*x-0.5, 0.8, false)
			gym.gt += 1.0 / fps
			gym._esq_step(1.0 / fps)
		check(g.hits >= 12 and g.dodges > 0 and g.combo == g.hits, "Ronda %d FPS" % fps)
		check(gym._stars() == 3, "Premio por ataque y defensa")
		print(fps, " FPS simulados · ", gym._result_text())
	g.dodges = 0
	check(gym._stars() == 2, "Sin defender no hay tres estrellas")
	gym._stop_game()
	gym.queue_free()
	await create_timer(0.35).timeout
	await process_frame
	await process_frame
	print("Boxeo · errores = ", errors)
	quit(errors)
