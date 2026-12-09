extends SceneTree
## Comprueba el blindaje del último jefe en Pesadilla e Inferno.
## Uso: godot --headless --path . -s tests/test_inferno.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	game.difficulty = game.INFERNO
	root.add_child(game)
	game.set_process(false)
	_expect(game._dl() == 4 and game.hud.diff_buttons.size() == 4, "Inferno tiene su propia dificultad en el menú")
	game.start_run()
	_expect(game.state == game.State.RUN, "Inferno permite salir sin equipo del cuartel")
	game.squad_z = game.z_stop + 1.0
	game._step_squad(1.0)
	_expect(game.state == game.State.RUN and game.squad_z > game.z_stop, "el pelotón sin apoyo queda fuera del ring")
	game._step_squad(game.INFERNO_HOLD_SECONDS)
	_expect(game.state == game.State.END and not game.result_won, "el pelotón sin apoyo se retira")
	game.setup_level()
	game.start_run()
	game.specials["misil"] = 2
	game.specials["tanque"] = 1
	game.use_special("misil")
	game.squad_z = game.z_stop
	game._step_squad(0.0)
	_expect(game.state == game.State.BOSS, "el jefe entra a combatir en Inferno")
	var center: Vector3 = game.boss["node"].global_position
	var face_z := center.z + (float(game.boss["r"]) + 0.15) * 0.25
	game._tg_frame = Engine.get_process_frames()
	game._tg_cache = [game.boss]
	game._ally_bullet(Vector3(center.x, 0.8, face_z + 1.0), Vector3.FORWARD, 1.0)
	var before: float = game.boss["hp"]
	game._step_bullets(0.5 / game.BULLET_SPEED)
	_expect(game.boss["hp"] == before, "atravesar el radio de combate aún no causa daño")
	game._step_bullets(1.0 / game.BULLET_SPEED)
	_expect(game.boss["hp"] < before and is_equal_approx(game.b_pos.back().z, face_z), "daño y punta de la trazadora coinciden en el contacto")
	var after: float = game.boss["hp"]
	game._step_bullets(1.0 / game.BULLET_SPEED)
	_expect(game.boss["hp"] == after and game.b_pos.is_empty(), "la trazadora de impacto desaparece sin repetir el daño")
	game.use_special("misil")
	var shield: float = float(game.boss["max"]) * 0.15
	game._damage(game.boss, float(game.boss["max"]) * 2.0)
	_expect(float(game.boss["hp"]) > shield, "una ráfaga concentrada deja tiempo para que responda el jefe")
	game.boss["hp"] = shield + 1.0
	game.t += 3.0
	game._damage(game.boss, shield + 1.0)
	_expect(is_equal_approx(float(game.boss["hp"]), shield), "dos usos de la misma arma no rompen el blindaje")
	_expect(not game.boss["dead"], "el jefe protegido sigue vivo")
	game.use_special("tanque")
	game.t += 3.0
	game._damage(game.boss, shield + 1.0)
	_expect(is_equal_approx(float(game.boss["hp"]), shield), "dos armas sin tropas no rompen el blindaje de Inferno")
	game.upgrades["sarg"] = 1
	game.specials["medico"] = 1
	game.use_special("medico")
	game.t += 3.0
	game._damage(game.boss, shield + 1.0)
	game.t += 3.0
	game._damage(game.boss, shield + 1.0)
	_expect(game.boss["dead"], "el segundo tipo de arma desplegado permite vencer al jefe")

	game.setup_level()
	game.start_run()
	game.specials["tanque"] = 1
	game.use_special("tanque")
	game.squad_z = game.z_stop
	game._step_squad(0.0)
	game.count = 9
	game._step_squad(game.INFERNO_RING_SECONDS)
	_expect(game.state == game.State.END and not game.result_won, "esquivar con nueve soldados tiene un final")
	var origin := Vector3.ZERO
	_expect(game._bullet_contact(Vector3(0, 0, 4), Vector3(0, 0, 1), origin, 3.0, 0.0) < 0, "la bala no estalla antes del sprite")
	_expect(is_equal_approx(game._bullet_contact(Vector3(0, 0, 2), Vector3(0, 0, -2), origin, 3.0, 0.0), 0.5), "impacto en el plano visible incluso con un paso largo")
	_expect(game._bullet_contact(Vector3(4, 0, 2), Vector3(4, 0, -2), origin, 3.0, 0.0) < 0, "un disparo fuera de la silueta pasa de largo")

	Engine.time_scale = 1.0
	game.difficulty = game.PESADILLA
	game.setup_level()
	game.start_run()
	game.squad_z = game.z_stop
	game._step_squad(0.0)
	shield = float(game.boss["max"]) * 0.15
	game.boss["hp"] = shield + 1.0
	game._damage(game.boss, shield + 1.0)
	_expect(is_equal_approx(float(game.boss["hp"]), shield), "Pesadilla protege al jefe aunque se usaran armas en la misión anterior")
	game._give_weapon("granadas", Vector3.ZERO)
	for i in 3:
		game.t += 3.0
		game._damage(game.boss, shield + 1.0)
	_expect(game.boss["dead"], "unas granadas recogidas en la pista bastan en Pesadilla")
	Engine.time_scale = 1.0
	game.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	print("ok: " if condition else "FALLA: ", label)
	failures += int(not condition)
