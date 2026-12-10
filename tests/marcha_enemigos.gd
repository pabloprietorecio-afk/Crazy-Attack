extends SceneTree

var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	root.add_child(game)
	game.set_process(false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("dificultad="):
			game.difficulty = clampi(int(arg.get_slice("=", 1)), 0, game.TIER.size() - 1)
	game.setup_level()
	var checked := 0
	for set_name: String in game.sprite_sets:
		if not game._has_set(set_name, "walk"):
			continue
		var kind := set_name.trim_suffix("3d")
		var meta: Dictionary = game.sprite_sets[set_name]["walk"]
		check(meta.get("contacts", []).size() == int(meta.frames), "Apoyos incompletos: " + kind)
		var z: Dictionary = game._spawn_zombie(Vector3.ZERO, "rabid" if kind == "conejo" else "small", 10, game.DIFF[game._dl()], -1, kind)
		check(z.parts["set"] == set_name, "Recurso equivocado: " + kind)
		var dt := 1.0 / 60.0
		game._animate_bear(z, dt, 1.0)
		var start := float(z.parts.frame_t)
		for i in 12:
			game._animate_bear(z, dt, 1.0)
		var airborne := kind in ["algodon", "astronauta", "murcielago", "fantasma"]
		check((float(z.parts.frame_t) > start) == airborne, "Reposo: " + kind)
		var increments := []
		for ticks in [15, 60]:
			var initial := float(z.parts.frame_t)
			for i in ticks:
				z.node.position.z += 2.0 / ticks
				game._animate_bear(z, 1.0 / ticks, 1.0)
			increments.append(float(z.parts.frame_t) - initial)
		check(increments[0] > 0.0 and is_equal_approx(increments[0], increments[1]), "Paso por distancia: " + kind)
		if kind in ["muneco_nieve", "duende", "platillos", "hojalata"]:
			z.toy_windup = 0.0
			z.toy_payload = {"muneco_nieve":"nieve", "duende":"regalo"}.get(kind, kind)
			game._step_horde_gesture(z, 0.20)
			check(z.has("toy_payload"), "Anticipación: " + kind)
			game._step_horde_gesture(z, 0.20)
			check(not z.has("toy_payload"), "Ataque de horda: " + kind)
			game._step_horde_gesture(z, 0.25)
			check(not z.has("toy_windup"), "Recuperación: " + kind)
		game.zombies.erase(z)
		z.node.free()
		checked += 1
	var lineup := {}
	for roster: Array in game.FINALISTAS.values():
		for kind in roster:
			lineup[kind] = true
	var special := {"cascanueces":"nuez", "robot":"tuerca", "payaso":"globo", "patito":"burbuja", "mono_platillos":"disco", "cascanueces_engranajes":"engranaje"}
	for kind: String in lineup:
		if kind == "oso": continue
		game._make_partner(kind, -1, game.DIFF[game._dl()])
		var b: Dictionary = game.bosses.back()
		game.boss = b
		b.active = true
		game._animate_bear(b, 0.02, 0.0)
		b.node.position.z += 0.1
		game._animate_bear(b, 0.02, 1.0)
		if kind in ["muneca", "conejo", "pasta", "vater", "ventrilocuo", "pato"]:
			game.bosses.erase(b)
			b.node.free()
			continue
		var attack: String = special.get(kind, kind)
		var before: int = game.pballs.size() + game.cbombs.size()
		var held: Node3D
		if attack == kind:
			b.throw_cd = 0.0
			game._step_boss(0.02)
			held = b.get("held_prop")
			check(held != null, "Objeto en mano: " + kind)
		else:
			game._prepare_ranged_gesture(attack)
		game._step_ranged_gesture(0.30)
		check(game.pballs.size() + game.cbombs.size() == before, "Disparo sin aviso: " + kind)
		for tick in 50:
			if b.has("release_kind"):
				game._step_ranged_gesture(0.02)
		var shots := 1
		if attack == "tuerca": shots = 5
		if attack == "engranaje": shots = 2
		if attack in ["globo", "disco"]: shots = 2 if game._dl() < 2 else 3
		check(game.pballs.size() + game.cbombs.size() == before + shots and not b.has("release_kind"), "Descarga: " + kind)
		if held != null:
			var shot: Dictionary = game.pballs.back()
			check(shot.kind == kind and shot.node == held and held.get_parent() == game.level_root, "Suelta el mismo objeto: " + kind)
			game._step_boss_toss(shot, shot.duration * 0.5)
			check(held.position.y > (shot.from.y + shot.landing.y) * 0.5, "Arco: " + kind)
			check(game._step_boss_toss(shot, shot.duration), "Impacto: " + kind)
			game.pballs.pop_back()
		game.bosses.erase(b)
		b.node.free()
	for kind: String in game.GIANT_FIT:
		var g := {"z": -75.0, "side": 1.0, "look": kind, "state": 0, "flash": 0.0, "dead": false}
		game.giants.append(g)
		game._giant_rise(g)
		game._step_giants(1.46)
		check(g.state == 2 and not g.has("hit"), "Preparación del gigante: " + kind)
		game._step_giants(0.15)
		check(g.get("hit", false), "Impacto del gigante: " + kind)
		game._step_giants(2.0)
		check(g.dead, "Salida del gigante: " + kind)
		game.giants.erase(g)
		await process_frame
	print("MARCHA ", checked, " hojas, ", lineup.size() - 1, " finalistas adicionales, ", game.GIANT_FIT.size(), " gigantes, ", failures, " errores")
	quit(1 if failures else 0)
