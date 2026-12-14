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
		var radius := Entrenamiento.JOY_R
		_check(center.x + d * 0.5 < root.get_visible_rect().size.x * 0.5, "El joystick debe quedar a la izquierda en ambos flancos.")
		_check(stick.visible and stick.cue_time == 0.0, "El aviso debe empezar en cada encuentro.")
		flank.tt = 2.1
		flank._update_ui()
		_check(stick.visible and stick.cue_time >= 2.0, "Al terminar el parpadeo el mando debe seguir visible.")
		flank.aim = root.get_visible_rect().size * Vector2(0.5, 0.5)
		var neutral := flank.aim
		var start := center + Vector2(42, -24)
		_touch(0, start, true)
		flank._step_aim(0.1)
		_check(flank.aim.is_equal_approx(neutral), "Apoyar el dedo descentrado no debe mover la mira.")
		_drag(0, start + Vector2(4, -5))
		flank._step_aim(0.1)
		_check(flank.aim.is_equal_approx(neutral), "El pulso al apoyar el dedo no debe producir deriva.")
		_drag(0, start + Vector2(0, -60))
		flank._step_aim(0.1)
		_check(is_equal_approx(flank.aim.x, neutral.x) and flank.aim.y < neutral.y, "Arrastre vertical desde un toque descentrado.")
		_touch(0, start, false)
		flank.aim = neutral
		_touch(1, center, true)
		flank._step_aim(0.1)
		_check(flank.pointer == 1 and flank.aim.is_equal_approx(neutral), "El centro no debe mover la mira.")
		_drag(1, center + Vector2(radius * 0.5, 0.0))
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
		_check(is_equal_approx(flank.aim.x - before.x, fine.x * 4.0), "A medio recorrido debe dar un cuarto de velocidad como en 3D.")
		_check((stick.origin + stick.axis * radius).is_equal_approx(stick.size * 0.5 + Vector2(d, 0)), "La bola debe seguir bajo el dedo al salir del disco.")
		_drag(1, center + Vector2(d - radius, 0))
		_check(stick.axis.is_zero_approx(), "Tras un arrastre largo se vuelve al centro flotante.")
		_drag(1, center + Vector2(d - radius - 30, 0))
		_check(stick.axis.x < 0, "Debe invertir el sentido sin volver al origen de la pantalla.")
		_touch(1, center, false)
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2(1, -1).normalized()]:
			_touch(1, center, true)
			_drag(1, center + direction * d)
			before = flank.aim
			flank._step_aim(0.05)
			_check((flank.aim - before).normalized().is_equal_approx(direction), "La mira debe seguir la dirección del mando: " + str(direction))
			_check((flank.mira.position + flank.mira.size * 0.5).is_equal_approx(flank.aim), "La mira visible debe coincidir con la puntería.")
			_touch(1, center + direction * d, false)
		before = flank.aim
		flank._step_aim(0.2)
		_check(flank.pointer == -2 and stick.axis.is_zero_approx() and flank.aim.is_equal_approx(before),
			"Soltar fuera del mando debe detener la mira sin deriva.")
		_touch(3, center + Vector2(-d * 0.2, 0.0), true)
		_touch(3, center, false, true)
		_check(flank.pointer == -2 and stick.axis.is_zero_approx(), "Un toque cancelado debe soltar el mando.")
		_mouse(center + Vector2(d * 0.2, 0.0), true)
		_check(flank.pointer == -1 and stick.axis.is_zero_approx(), "El mando debe aceptar también el ratón.")
		main.pause_game()
		main.resume_game()
		_check(flank.pointer == -2 and stick.axis.is_zero_approx(), "La pausa no debe dejar un eje enganchado.")
		flank._ui(false)

	main.count = 10
	flank._make_cannon()
	var target := MeshInstance3D.new()
	var mark := Node3D.new()
	main.level_root.add_child(target)
	main.level_root.add_child(mark)
	target.global_position = main.cam.project_position(flank.aim, 12.0)
	mark.global_position = target.global_position + Vector3.RIGHT * 2.0
	var weak := {"dead": false, "vis": target, "mark": mark, "hp": 100000.0}
	flank.weak.append(weak)
	flank._fire(1.0 / Flanco.CANNON_RATE)
	_check(flank.shots.size() == 1, "El cañón debe disparar automáticamente.")
	if flank.shots.size() == 1:
		var shot: Dictionary = flank.shots[0]
		_check((shot.end as Vector3).is_equal_approx(target.global_position), "El disparo debe ir a la diana visible bajo la mira.")
		flank._step_shots(float(shot.life) + 0.01)
		_check(weak.hp < 100000.0, "El impacto debe quitar vida al punto débil seleccionado.")

	var cannon_audio: AudioStreamPlayer = main.sfx._players.get("flank_cannon")
	_check(cannon_audio != null and cannon_audio.stream is AudioStreamOggVorbis
		and cannon_audio.bus == &"Efectos", "El cañonazo se debe cargar en el canal de efectos.")
	main.queue_free()
	await process_frame
	# Dar tiempo al mezclador para liberar el sonido del encuentro.
	await create_timer(0.5).timeout
	print("Flanco: controles y carga del cañonazo; fallos: ", failures)
	quit(1 if failures else 0)
