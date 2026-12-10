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
	game.set_process(false)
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
		var duck: Dictionary = game.bosses[0]
		check(float(duck.base_scale) >= 10.0, "el pato finalista tiene la altura del oso jefe")
		check(duck.parts.has("mouth") and duck.parts.has("boss_joints"), "pico y extremidades articulados")
		for group: Array in duck.parts["boss_joints"]:
			for joint: Skeleton3D in group:
				check(is_instance_valid(joint) and joint.get_bone_count() == 2, "codo o rodilla del pato tiene dos segmentos")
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
						check((b.parts["jaw"] as Node3D).rotation.x > 0.60, "pico abierto en el fotograma de expulsión")
						if not game.pballs.is_empty():
							var bubble: Node3D = game.pballs.back()["node"]
							check(bubble.global_position.distance_to((b.parts["mouth"] as Node3D).global_position) < 0.02, "pompa nace exactamente en el pico")
							check(bubble.scale.x < 0.30, "la pompa empieza pequeña y crece al salir")
						game._step_boss(0.30)
						check(not b.has("release_kind") and game.pballs.size() == 1, "el gesto termina sin duplicar la burbuja")
					"pasta": check(b.get("ch_t",-1.0) >= 0.0, "embestida")
					"vater": check(not game.waves.is_empty(), "descarga")

	# Rescate: misma separación y cámara de entrada, misma vida y una sola recompensa.
	game.level = 1
	game.setup_level()
	game.start_run()
	game.squad_z = game.z_stop
	game._step_squad(0.0)
	game.count = 10
	game.peak_count = 20
	game.shake = 0.0
	game.boss_dolly = 0.0
	game._update_camera(1.0)
	var opening_camera: Vector3 = game.cam.position
	var opening_boss: Vector3 = game.boss.pos
	var hp: float = game.boss.hp * 0.5
	game.boss.hp = hp
	game.boss.pos = Vector3(1.0, 0.0, game.squad_z - 1.0)
	(game.boss.node as Node3D).position = game.boss.pos
	game.monet.simulate = true
	game.monet._ad_count = 0
	game.count = 0
	game._end(false)
	check(game.hud.rescue.visible, "oferta de rescate después del contacto")
	game._on_ad_rewarded("rescue:" + str(game._attempt))
	check(game.state == game.State.BOSS and game.count == 10 and is_equal_approx(float(game.boss.hp), hp), "rescate conserva vida y medio pelotón")
	check((game.boss.pos as Vector3).distance_to(opening_boss) < 0.01, "jefe vuelve a la posición de entrada")
	check(game.cam.position.distance_to(opening_camera) < 0.10, "cámara vuelve al encuadre de entrada")
	var bear_parts: Dictionary = game.boss.parts
	if bear_parts.has("skel"):
		var sk: Skeleton3D = bear_parts["skel"]
		check(sk.get_bone_count() == 13 and sk.get_bone_parent(9) == 5 and sk.get_bone_parent(11) == 7, "oso con codo y rodilla hijos de hombro y cadera")
	else:
		check(bear_parts.has("boss_joints"), "oso de piezas con articulaciones")
	# Inventario real de finalistas: instanciar una vez cada tipo para detectar
	# errores de mallas, jerarquías y poses sin recorrer las 37 misiones.
	var seen: Dictionary = {"oso": true}
	var atlas_only: Array = []
	for theme in Scenery.THEMES:
		for look: String in game.FINALISTAS[theme]:
			if seen.has(look):
				continue
			seen[look] = true
			if game.TOY_NAMES.has(look) and not Locales.has(look):
				atlas_only.append(look)
				continue
			game._make_partner(look, -1, game.DIFF[game._dl()])
			var fighter: Dictionary = game.bosses.pop_back()
			var parts: Dictionary = fighter.parts
			if parts.has("sprite"):
				atlas_only.append(look)
			elif parts.has("skel"):
				check((parts.skel as Skeleton3D).get_bone_count() == 13, look + " con esqueleto ampliado")
			else:
				check(parts.has("boss_joints"), look + " con articulaciones de piezas")
			game._animate_bear(fighter, 0.1, 0.0)
			(fighter.node as Node3D).position.z += 0.6
			fighter.pos = (fighter.node as Node3D).position
			game._animate_bear(fighter, 0.1, 1.0)
			(fighter.node as Node3D).free()
	print("FINALISTAS de atlas sin malla original: ", atlas_only)
	print("FINALES: 37 ternas, baño 2/39/76 y rescate, errores=", errors)
	game.queue_free()
	await process_frame
	# Dejar que Godot complete el borrado y que el mezclador libere sus buffers,
	# tal como hace balance.gd. No silenciar los avisos de recursos.
	var drain_until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < drain_until:
		await process_frame
		OS.delay_msec(4)
	quit(1 if errors else 0)
