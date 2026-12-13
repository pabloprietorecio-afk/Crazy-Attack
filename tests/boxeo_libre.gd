extends SceneTree

class TestMain extends Node:
	var training_rewards := 0
	var train_lv: Dictionary
	var hud: Node

var gym: Entrenamiento
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func start(skill := 0) -> Dictionary:
	gym._load()
	gym.lv.esquivar = skill
	gym._start("esquivar")
	gym.set_process(false)
	gym.rng.seed = 42
	gym._select_box_mode(true)
	gym.phase = 1
	gym.begin_btn.hide()
	gym.how_box.hide()
	return gym.g

func move_hand(side: int, kind: int) -> void:
	var x := 0.24 if side == 0 else 0.76
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.pressed = down
		ev.position = gym.field.size * Vector2(x, 0.79)
		if not down:
			match kind:
				1: ev.position.y -= 150
				2: ev.position.x += -80 if side == 0 else 80
				3: ev.position.x = gym.field.size.x * 0.5
		gym._field_input(ev)

func run() -> void:
	TranslationServer.set_locale("es")
	gym = Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	gym.main = TestMain.new()
	root.add_child(gym.main)
	await process_frame
	var g := start()
	check(g.free_mode and g.series.is_empty() and gym.score_lbl.text == "A 10", "Combate sin órdenes")
	gym.gt = 122
	gym._process(0.02)
	check(gym.phase == 1, "Sin campana a los dos minutos")
	for hand in 2:
		for kind in 3:
			g = start()
			gym._free_warn(false)
			move_hand(hand, kind)
			move_hand(1-hand, 0)
			check(g.gloves[hand].kind == kind and g.gloves[1-hand].is_empty(), "Gesto y bloqueo de doble toque")
			for i in 18:
				gym._process(0.02)
			check(g.hits == 1 and g.marks[2 if kind == 1 else hand] == 1, "Contacto único con contusión")
	for offset in [-0.01, 0.01]:
		g = start()
		g.hits = 9
		g.bear_hits = 9
		gym._box_phase(gym.BoxPhase.STRIKE, 0.14 + offset)
		move_hand(0, 0)
		for i in 5:
			gym._process(0.04)
		check(g.hits + g.bear_hits == 19 and gym.phase == 2, "Un solo ganador")
		check((g.hits == 10) == (offset > 0), "El primero en impactar gana")
		check((g.finish_time >= 0) == (offset > 0), "El oso solo cae si pierde")
	for fps in [20, 30, 60, 120]:
		for play in [false, true]:
			g = start(40)
			for i in fps * 60:
				if gym.phase == 2:
					break
				if play:
					if g.state == gym.BoxPhase.STRIKE and gym.gt - g.dodge_time > 0.5:
						move_hand(g.attacker, 3)
					if g.counter_until > gym.gt:
						move_hand(1-g.attacker, g.hits % 3)
				gym._process(1.0 / fps)
			check(gym.phase == 2 and maxi(g.hits, g.bear_hits) == 10, "Terminar a diez")
			check(g.hits == (10 if play else 0) and g.bear_hits == (0 if play else 10), "Esquiva y contraataque")
			print(fps, " FPS · ", gym._result_text())
	g = start()
	var slips := 0
	for i in 1800:
		if gym.phase == 2:
			break
		var previous: int = g.state
		move_hand(0, 0)
		if g.state == gym.BoxPhase.SLIP and previous != g.state:
			slips += 1
		gym._process(1.0/60)
	check(slips > 0 and g.bear_hits == 10, "El oso esquiva y contraataca")
	print("Directos repetidos · ", gym._box_score(), " · esquivas del oso ", slips)
	gym._start("esquivar")
	gym._select_box_mode(false)
	check(not gym.g.free_mode and gym.score_lbl.text == "2:00" and not gym.g.series.is_empty(), "Volver a series")
	gym._stop_game()
	gym.main.queue_free()
	gym.queue_free()
	await create_timer(0.35).timeout
	OS.delay_msec(350)
	await process_frame
	print("Boxeo libre · errores = ", errors)
	quit(errors)
