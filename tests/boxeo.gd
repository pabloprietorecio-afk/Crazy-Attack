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

func start_round() -> Dictionary:
	gym._load()
	gym._start("esquivar")
	gym.set_process(false)
	gym.rng.seed = 42
	gym.phase = 1
	gym.begin_btn.hide()
	gym.how_box.hide()
	return gym.g

func advance() -> void:
	var state: int = gym.g.state
	for i in 200:
		gym._process(0.016)
		if gym.g.state != state or gym.phase == 2:
			return
	check(false, "Estado bloqueado")

func run() -> void:
	TranslationServer.set_locale("es")
	gym = Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	var g := start_round()
	check(gym.score_lbl.text == "2:00", "Reloj inicial")
	check(gym._box_points[0].text == "0" and gym._box_points[1].text == "0", "Contadores iniciales")
	var first: int = g.order
	var initial: float = g.window
	touch(0.25, 0.8, true, 1)
	punch((first+1)%6)
	punch(first)
	check(g.failed and g.hits == 0 and g.hands.is_empty(), "El fallo consume la orden")
	advance()
	check(g.state == gym.BoxPhase.WARNING, "Aviso del guante")
	for side in 2:
		g.attacker = side
		var x := 0.25 if side == 0 else 0.75
		touch(x, 0.8, true)
		touch(x, 0.8, false)
		touch(1-x, 0.8, true)
		touch(0.5, 0.8, false)
		touch(x, 0.8, true)
		touch(2*x-0.5, 0.8, false)
		check(not g.dodged, "Rechazar toque, lado incorrecto y deslizamiento exterior")
		touch(x, 0.8, true)
		var drag := InputEventScreenDrag.new()
		drag.position = gym.field.size * Vector2(0.5, 0.8)
		gym._field_input(drag)
		check(g.dodged, "Deslizar al centro desde lado %d" % side)
		if side == 0:
			g.dodged = false
	advance()
	advance()
	advance()
	touch(0.25, 0.8, false, 1)
	check(g.order != first and g.state == gym.BoxPhase.ORDER, "Orden nueva tras fallo")
	check(g.dodges == 1 and g.bear_hits == 0, "Defensa correcta")
	check(not gym._box_flying.visible, "Fallo y esquiva sin animación de punto")
	advance()
	check(g.state == gym.BoxPhase.SLIP, "Esquiva al agotar tiempo")
	advance()
	advance()
	advance()
	check(g.bear_hits == 1 and g.hurt > 0, "Punto del oso al contacto")
	check(gym._box_flying.visible and gym._box_flying.text == "1" and gym._box_points[1].text == "0", "Sale el primer punto del oso")
	await create_timer(0.65).timeout
	check(not gym._box_flying.visible and gym._box_points[1].text == "1" and gym._box_points[0].text == "0", "Llega al contador del oso")
	advance()
	check(g.window < initial, "Dificultad progresiva")
	for order in 6:
		g.order = order
		punch(order)
		check(g.state == gym.BoxPhase.CONTACT and g.hits == order, "Gesto %d" % order)
		advance()
		check(g.hits == order + 1 and g.marks.max() > 0, "Punto al contacto")
		check(gym._box_flying.visible and gym._box_flying.text == str(order + 1), "Total acumulado del jugador")
		while g.state != gym.BoxPhase.ORDER and gym.phase == 1:
			advance()
	# Rondas completas con distintos ritmos de pantalla y niveles.
	for fps in [30, 60, 120]:
		g = start_round()
		gym.L = 10 if fps == 120 else 0
		var seen := {}
		while gym.phase == 1 and gym.gt < 121:
			if not seen.has(g.state):
				seen[g.state] = true
				gym.field.queue_redraw()
				await process_frame
				await process_frame
			if g.state == gym.BoxPhase.ORDER and gym.gt - g.since >= 0.62:
				punch(g.order)
			elif g.state == gym.BoxPhase.WARNING and not g.dodged and gym.gt - g.since > 0.44:
				touch(0.25 if g.attacker == 0 else 0.75, 0.8, true)
				touch(0.5, 0.8, false)
			gym._process(1.0 / fps)
		check(gym.phase == 2 and g.hits == 10 and g.bear_hits == 0 and gym.gt < 120, "Victoria")
		check(gym._box_flying.visible and gym._box_flying.text == "10", "Último punto visible")
		await create_timer(0.68).timeout
		check(gym._box_points[0].text == "10" and gym._box_points[1].text == "0" and not gym.end_box.visible, "Diez antes del resultado")
		check(gym._stars() == 3 and g.dodges == 12, "Defensa de combinaciones")
		print(fps, " FPS · ", gym.gt, " s · ", gym._result_text())
	g = start_round()
	while gym.phase == 1 and gym.gt < 121:
		gym._process(0.04)
	check(g.bear_hits == 10 and g.hits == 0 and gym._stars() == 0, "Victoria del oso")
	check(not gym._can_continue(), "No reabrir un combate terminado")
	# Defensa perfecta sin atacar: la partida debe durar los dos minutos completos.
	g = start_round()
	while gym.phase == 1 and gym.gt < 121:
		if g.state == gym.BoxPhase.WARNING and not g.dodged:
			touch(0.25 if g.attacker == 0 else 0.75, 0.8, true)
			touch(0.5, 0.8, false)
		gym._process(0.04)
	check(gym.gt == 120.0 and g.hits == 0 and g.bear_hits == 0 and g.dodges > 10, "Dos minutos completos")
	for score in [[3, 2], [2, 2], [2, 3]]:
		g = start_round()
		g.hits = score[0]
		g.bear_hits = score[1]
		gym.gt = 119.99
		punch(g.order)
		gym._process(0.02)
		check(gym.phase == 2 and gym.score_lbl.text == "0:00", "Fin por tiempo")
		check(g.hits == score[0] and gym._stars() == int(g.hits > g.bear_hits), "Sin impactos tardíos")
		print(gym._box_result(), " · ", gym._box_score())
	gym._start("marcha")
	check(gym.title_lbl.visible and not gym._box_panels[0].visible and not gym._box_flying.visible, "Restaurar cabecera")
	gym._stop_game()
	gym.queue_free()
	await create_timer(0.35).timeout
	print("Boxeo · errores = ", errors)
	quit(errors)
