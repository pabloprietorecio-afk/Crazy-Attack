extends SceneTree
## Toques reales de Godot (no autoplay) en el HUD del encuentro lateral.
## godot --headless --path . -s tests/flanco_controles.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _touch(id: int, pos: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = pos
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)


func _drag(id: int, pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = pos
	root.push_input(event, true)


func _mouse(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set_process(false)
	main.state = 1 # RUN
	var flank := Flanco.new(main)
	main.flank = flank
	flank.phase = Flanco.FIGHT
	for side in [-1.0, 1.0]:
		flank.side = side
		flank._ui(true)
		await process_frame
		var stick := flank.stick
		var center: Vector2 = stick.get_global_transform_with_canvas() * (stick.size * 0.5)
		var d := stick.size.x
		flank.aim = root.get_visible_rect().size * Vector2(0.5, 0.5)
		var neutral := flank.aim
		_touch(1, center, true)
		flank._step_aim(0.1)
		_check(flank.pointer == 1 and flank.aim.is_equal_approx(neutral), "El centro no debe mover la mira.")
		_drag(1, center + Vector2(d * 0.18, 0.0))
		flank._step_aim(0.1)
		var fine := flank.aim - neutral
		_check(fine.x > 0.0 and absf(fine.y) < 0.01, "El arrastre a la derecha solo debe mover el eje X.")
		_touch(2, center, true)
		_drag(2, center + Vector2(0.0, -d))
		_check(flank.pointer == 1 and absf(stick.axis.y) < 0.01, "Otro dedo no debe tomar el mando.")
		_touch(2, center, false)
		_drag(1, center + Vector2(d, 0.0))
		var before := flank.aim
		flank._step_aim(0.1)
		_check(flank.aim.x - before.x > fine.x, "El mando debe permitir un ajuste fino antes de la velocidad máxima.")
		_touch(1, center + Vector2(d, 0.0), false)
		before = flank.aim
		flank._step_aim(0.2)
		_check(flank.pointer == -2 and stick.axis.is_zero_approx() and flank.aim.is_equal_approx(before),
			"Soltar fuera del mando debe detener la mira sin deriva.")
		_touch(3, center + Vector2(-d * 0.2, 0.0), true)
		_touch(3, center, false, true)
		_check(flank.pointer == -2 and stick.axis.is_zero_approx(), "Un toque cancelado debe soltar el mando.")
		_mouse(center + Vector2(d * 0.2, 0.0), true)
		_check(flank.pointer == -1 and stick.axis.x > 0.0, "El mando debe aceptar también el ratón.")
		main.pause_game()
		main.resume_game()
		_check(flank.pointer == -2 and stick.axis.is_zero_approx(), "La pausa no debe dejar un eje enganchado.")
		flank._ui(false)

	var cannon_audio: AudioStreamPlayer = main.sfx._players.get("flank_cannon")
	_check(cannon_audio != null and cannon_audio.stream is AudioStreamOggVorbis
		and cannon_audio.bus == &"Efectos", "El cañonazo se debe cargar en el canal de efectos.")
	main.queue_free()
	await process_frame
	print("Flanco: controles y carga del cañonazo; fallos: ", failures)
	quit(1 if failures else 0)
