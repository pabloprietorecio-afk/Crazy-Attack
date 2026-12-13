extends SceneTree
const Motion = preload("res://scripts/boss_motion.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for key in ["oso", "pato", "titan"]:
		var kind := "pato" if key == "pato" else "oso"
		var rig := Titanes.rig("oso") if key == "titan" else MeshKit.ia_rig(kind)
		Motion.prepare(rig, kind)
		root.add_child(rig.root)
		assert(rig.has("couture"))
		for i in 4:
			Motion.wear(rig, 1.0 - i * 0.25)
			assert(rig.couture == i)
		Motion.wear(rig, 0.45)
		assert(rig.couture == 3)
		var b := {"dead": false, "flash": 1.0}
		Motion.recoil(rig, b, 0.01)
		assert(Motion.recoil(rig, b, 0.08).length() > 0.1)
		b.flash = 0.0
		assert(Motion.recoil(rig, b, 1.0) == Vector3.ZERO)
		if key == "titan":
			rig.root.free()
		else:
			Motion.knockout(rig, key == "oso")
			await create_timer(1.45).timeout
			assert(not is_instance_valid(rig.root))
		print("OK ", key)
	var game = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	root.add_child(game)
	for i in 25:
		await process_frame
	for level in [1, 5, 7, 10]:
		game.test_roster = ["pato"] if level == 7 else []
		game.level = level
		game.difficulty = 1
		game.setup_level()
		game.autoplay = true
		game.start_run()
		game.squad_z = game.z_stop
		game.state = game.State.BOSS
		var titan = game.titan
		if titan:
			titan._reveal()
			titan._start_fight()
		if level == 7:
			var first = game.boss
			first.hp = first.max * 0.09
			game._damage(first, first.max)
			assert(first.dead and game.boss.look == "pato")
			assert(Engine.time_scale == 1.0)
			# Aislar el relevo de la horda omitida al saltar al final de la misión.
			game.set_process(false)
			for i in 45:
				game._step_boss(1.0 / 30.0)
				await process_frame
			assert(not is_instance_valid(first.node))
			assert(game.boss.active)
			game.set_process(true)
		# Recorrer ataques completos con el paso real de la prueba, antes del KO.
		game.set_process(false)
		var dt := 1.0/30.0
		if OS.get_cmdline_user_args().size()>0:
			dt = 1.0/float(OS.get_cmdline_user_args()[0])
		if level == 1:
			game._start_bear_delivery()
			var ball: MeshInstance3D = game.boss.held_ball
			while game.boss.has("ball_time"):
				game.t += dt
				game._step_bear_delivery(dt)
				if game.boss.has("held_ball"):
					assert(game.boss.ball_time < 1.04 and ball.get_parent()==game.boss.node)
			assert(game.pballs.back().node == ball and ball.get_parent()==game.level_root)
			game._damage(game.boss,1.0,game.boss.node.position+Vector3(1,7,0))
			game._animate_bear(game.boss,dt,0)
			assert(game.boss.parts.high_hit and game.boss.parts.kick_side>0.0)
		if level == 7:
			game._duck_row()
			assert(game.pballs.size()==4)
			for duck in game.pballs:
				assert(duck.node.position.distance_to(duck.beak)<.001)
			for i in ceili(.35/dt):
				game._step_pballs(dt)
			for duck in game.pballs:
				assert(absf(duck.node.position.x-duck.x)<.001)
		if titan:
			titan._start_step()
			for i in ceili(1.6/dt):
				titan._step_walk(dt)
			assert(titan.step_t<0.0)
			if level == 5:
				titan._start_throw()
			else:
				titan._start_rain()
			for i in ceili(2.4/dt):
				if not titan.att.is_empty():
					titan._step_attack(dt)
			assert(titan.att.is_empty() and titan.drops.size()==(1 if level==5 else 3))
		game.set_process(true)
		# Forzar el último tramo de la pelea dentro del límite de daño por ráfaga.
		game.boss.hp = game.boss.max * 0.09
		game._damage(game.boss, game.boss.max)
		assert(game.boss.dead)
		for i in 400:
			await process_frame
			if game.state == game.State.END and Engine.time_scale == 1.0 and (titan or not is_instance_valid(game.boss.node)):
				break
		print("VICTORIA ",level," ",game.result_won," estado ",game.state," suelo ",titan.land_done if titan else true," velocidad ",Engine.time_scale)
		assert(game.state == game.State.END and game.result_won)
		assert(not titan or titan.land_done)
		assert(Engine.time_scale == 1.0)
	game.queue_free()
	await process_frame
	await process_frame
	# Con FPS fijos el mezclador de audio sigue usando tiempo real.
	OS.delay_msec(350)
	await process_frame
	quit()
