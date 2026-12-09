extends SceneTree

var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	root.add_child(game)
	for theme in Scenery.THEMES:
		var team: Array = game.FINALISTAS[theme]
		check(team.size() == 3 and team[0] != team[1] and team[1] != team[2] and team[0] != team[2], theme)
		for look in team:
			check(look in ["oso","vater"] or game.BOSS_LOOKS.has(look) or Locales.has(look) or game.TOY_NAMES.has(look), look)
	for mission in [2, 39, 76]:
		game.level = mission
		game.setup_level()
		var actual := []
		for b in game.bosses:
			actual.append(b.look)
			game._animate_bear(b, 0.1, 1.0)
		var expected := ["patito"] if mission == 2 else ["patito","pasta","vater"]
		check(actual == expected, str(mission, " ", actual))
		if mission == 39:
			game.start_run()
			game.squad_z = game.z_stop
			game.state = 2
			for b in game.bosses:
				game.boss = b
				b.active = true
				b.tstate = "fight"
				b.throw_cd = 0.0
				game._step_boss(0.033)
				match b.look:
					"patito":
						# Desde la animación de preparación, el pato no dispara instantáneamente.
						check(b.get("release_kind", "") == "burbuja", "preparación de burbuja")
						check(game.pballs.is_empty(), "la burbuja no sale antes del gesto")
						game._step_boss(0.30)
						check(game.pballs.is_empty(), "la burbuja espera a la animación")
						game._step_boss(0.20)
						check(game.pballs.size() == 1 and game.pballs.back().kind == "burbuja", "burbuja al terminar el gesto")
						game._step_boss(0.30)
						check(not b.has("release_kind") and game.pballs.size() == 1, "el gesto termina sin duplicar la burbuja")
					"pasta": check(b.get("ch_t",-1.0) >= 0.0, "embestida")
					"vater": check(not game.waves.is_empty(), "descarga")
	print("FINALES: 37 ternas y baño 2/39/76, errores=", errors)
	game.queue_free()
	await process_frame
	# Dejar que Godot complete el borrado y que el mezclador libere sus buffers,
	# tal como hace balance.gd. No silenciar los avisos de recursos.
	var drain_until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < drain_until:
		await process_frame
		OS.delay_msec(4)
	quit(1 if errors else 0)
