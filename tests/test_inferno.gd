extends SceneTree
## Inferno: combate sin bloqueo de inventario, furia, blindaje no invulnerable y HUD ajustado.
## Conserva la comprobación de blindaje de Pesadilla.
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
	# Las pruebas avanzan el tiempo a mano. Evitar el temporizador real de resultados.
	game.autoplay = true
	_expect(game._dl() == 4 and game.hud.diff_buttons.size() == 4, "Inferno tiene su propia dificultad en el menú")
	game.start_run()
	_expect(game.state == game.State.RUN, "Inferno permite salir sin equipo del cuartel")
	var fronts := 0
	var final_fronts := 0
	for group in game.groups:
		fronts += int(group.get("inferno_front", false))
		if group.get("inferno_final_front", false):
			final_fronts += 1
			_expect(float(group["z"]) <= game.z_stop + 55.0 and int(group["alive"]) > 0, "la última horda reforzada es un grupo real en el tramo final")
	_expect(fronts > 0, "la misión 1 tiene líneas reales de enemigos en Inferno")
	_expect(final_fronts == 1, "la misión 1 tiene exactamente un frente final reforzado")
	game.count = 9
	game.squad_z = game.z_stop + 1.0
	game._step_squad(1.0)
	_expect(game.state == game.State.BOSS and game.squad_z == game.z_stop, "el pelotón sin apoyo entra al combate")
	game._step_squad(game.INFERNO_FURY_START)
	_expect(game.waves.size() > 0, "la furia crea ondas reales de daño")
	var prior: int = game.count
	game.squad_x = game.TRACK_HALF - game.squad_radius()
	game._step_waves(1.5)
	_expect(game.count < prior, "el borde de la pista no evita la onda de furia")
	game._step_squad(game.INFERNO_RING_SECONDS)
	_expect(game.state == game.State.END and not game.result_won, "el duelo no queda abierto indefinidamente")
	# _end difiere la pantalla de derrota un segundo; construirla explícitamente
	# antes de medirla, de lo contrario está oculta y _layout_result no se ejecuta.
	game.hud.show_result(false, game.last_stats)
	game.hud.set_result_ad("▶ REINTENTAR CON +10 SOLDADOS")
	game.hud.result_armed.text = "▶ ANUNCIO · REINTENTAR CON 2 MISILES"
	game.hud.result_armed.show()
	var panel: Control = game.hud.result
	var box: Control = game.hud.result_box
	_expect(panel.is_visible_in_tree(), "pantalla de resultados abierta antes de medir")
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# 9:20 como la captura del móvil, formato original y un ancho aún más exigente.
	for requested: Vector2 in [Vector2(720, 1600), Vector2(720, 1280), Vector2(540, 1280)]:
		panel.size = requested
		await process_frame
		await process_frame
		game.hud._layout_result()
		await process_frame
		var display: Vector2 = panel.size
		var visual: Vector2 = box.size * box.scale
		var left: float = box.position.x
		var right: float = display.x - left - visual.x
		print("HUD formato=", display, " mínimo=", box.get_combined_minimum_size(), " caja=", box.size, " escala=", box.scale, " márgenes=", left, "/", right)
		_expect(left >= 35.0 and right >= 35.0 and absf(left - right) < 1.0, "resultados centrados con dos anuncios: %s" % str(requested))
		_expect(box.position.y + visual.y <= display.y - 79.0, "resultados dentro de la altura visible: %s" % str(requested))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	game.boss["hp"] = shield
	game.t += 3.0
	var strike: float = float(game.boss["max"]) * 0.02
	game._damage(game.boss, strike)
	_expect(is_equal_approx(float(game.boss["hp"]), shield - strike * game.INFERNO_ARMOR_K), "el blindaje reduce daño pero no impide bajar del 15 por ciento")
	_expect(not game._inferno_unlocked, "dos usos de la misma arma no rompen el blindaje")
	game.use_special("tanque")
	_expect(not game._inferno_unlocked, "dos armas sin tropas no rompen el blindaje de Inferno")
	game.upgrades["sarg"] = 1
	game.specials["medico"] = 1
	game.use_special("medico")
	_expect(game._inferno_unlocked, "los dos tipos de armas y refuerzos eliminan la resistencia extra")
	game.t += 3.0
	before = float(game.boss["hp"])
	game._damage(game.boss, strike)
	_expect(is_equal_approx(float(game.boss["hp"]), before - strike), "sin blindaje el daño es completo")
	game.boss["hp"] = strike * 0.2
	game.t += 3.0
	game._damage(game.boss, strike)
	_expect(game.boss["dead"], "el jefe se puede vencer")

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
	# _kill_boss y _end programan voz, fuegos artificiales y música hasta 5 s.
	# Completar el ciclo de vida antes de destruir la escena.
	await create_timer(5.5, true, false, true).timeout
	game.queue_free()
	await process_frame
	# Dejar que Godot complete el borrado y que el mezclador libere sus buffers,
	# tal como hace balance.gd. No silenciar los avisos de recursos.
	var drain_until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < drain_until:
		await process_frame
		OS.delay_msec(4)
	quit(1 if failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	print("ok: " if condition else "FALLA: ", label)
	failures += int(not condition)
