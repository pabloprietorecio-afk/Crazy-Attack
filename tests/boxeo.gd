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
	check(gym.BOX_FACES.get_width() >= 1024 and gym.BOX_FALL.get_width() >= 1024, "Atlas de expresiones y caída")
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
	check(is_equal_approx(g.window, initial), "Tiempo estable para principiantes")
	var last := initial
	for skill in range(1, 51):
		g.skill = skill
		check(gym._box_window() <= last, "Progresión de nivel " + str(skill))
		last = gym._box_window()
	check(is_equal_approx(last, 0.85), "Ventana del nivel 50")
	g = start_round()
	for order in 6:
		g.order = order
		g.series = [order]
		g.step = 0
		punch(order)
		check(g.state == gym.BoxPhase.CONTACT and g.hits == order, "Gesto %d" % order)
		advance()
		check(g.hits == order + 1 and g.marks.max() > 0, "Punto al contacto")
		check(gym._box_flying.visible and gym._box_flying.text == str(order + 1), "Total acumulado del jugador")
		while g.state != gym.BoxPhase.ORDER and gym.phase == 1:
			advance()
	# Combinación de cierre, sin puntos ni moratones por los dos primeros gestos.
	for kind in 3:
		g = start_round()
		g.hits = 9
		gym._box_next()
		check(g.series.size() == 3, "Triple obligatorio")
		g.order = kind
		g.series[0] = kind
		punch(kind)
		gym._process(0.05)
		check(gym._box_evade(0) > 0, "Inicia la esquiva antes del contacto")
		advance()
		check(g.hits == 9 and g.step == 1 and g.marks.max() == 0 and not gym._box_flying.visible, "Finta sin daño")
		if kind == 0:
			punch((g.order + 1) % 6)
			check(g.state == gym.BoxPhase.SLIP, "Error rompe la serie")
		elif kind == 1:
			advance()
			check(g.state == gym.BoxPhase.SLIP, "Tiempo agotado a mitad de serie")
		else:
			punch(g.order)
			advance()
			check(g.hits == 9 and g.step == 2 and g.marks.max() == 0, "Segunda esquiva")
			punch(g.order)
			advance()
			check(g.hits == 10 and g.marks.max() == 1 and gym.phase == 2, "Un solo impacto final")
			continue
		advance()
		check(g.hits == 9 and g.state == gym.BoxPhase.WARNING, "Contraataque sin punto parcial")
	g = start_round()
	g.hits = 5
	gym._box_next()
	punch(g.order)
	punch(g.series[1])
	for i in 30:
		gym._process(0.04)
	check(g.hits == 6 and g.marks.max() == 1, "Gesto anticipado sin doble puntuación")
	# Rondas completas con distintos ritmos de pantalla y niveles.
	for fps in [30, 60, 120]:
		g = start_round()
		g.skill = {30: 0, 60: 20, 120: 50}[fps]
		gym._box_next()
		var seen := {}
		while gym.phase == 1 and gym.gt < 121:
			if not seen.has(g.state):
				seen[g.state] = true
				gym.field.queue_redraw()
				await process_frame
				await process_frame
			if g.state == gym.BoxPhase.ORDER and gym.gt - g.since >= 0.62:
				check(g.series.size() in [[1],[1],[1],[1,2],[1,2],[2],[2],[2,3],[2,3],[3]][g.hits], "Longitud según puntos")
				punch(g.order)
			elif g.state == gym.BoxPhase.WARNING and not g.dodged and gym.gt - g.since > 0.44:
				touch(0.25 if g.attacker == 0 else 0.75, 0.8, true)
				touch(0.5, 0.8, false)
			gym._process(1.0 / fps)
		check(gym.phase == 2 and g.hits == 10 and g.bear_hits == 0 and gym.gt < 120, "Victoria")
		check(g.finish_time == 0 and gym._box_rate() == 0 and not gym.end_box.visible, "Pausa del último golpe")
		for i in 12:
			gym._process(0.025)
		check(is_equal_approx(gym._box_rate(),0.25) and g.recoil > 0.8, "Cámara lenta")
		await create_timer(1.74).timeout
		check(gym._box_points[0].text == "10" and gym._box_points[1].text == "0" and not gym.end_box.visible, "Diez antes del resultado")
		for i in 38:
			gym._process(0.05)
		check(gym.end_box.visible and g.hits == 10, "Victoria tras la caída")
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
