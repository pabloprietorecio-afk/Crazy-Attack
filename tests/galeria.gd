extends SceneTree

var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var gym := Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	gym._load()
	gym._start("tiro")
	gym.set_process(false)
	gym.phase = 1
	for n in 30:
		gym.L = n % 11
		gym.rng.seed = n
		gym._tiro_init()
		var ends := [0.0, 0.0, 0.0]
		var count := 0
		var pairs := 0
		var last := -1.0
		for t in gym.g.plan:
			check(t.start >= ends[t.socket], "overlapping socket")
			ends[t.socket] = t.start + t.hold + gym.TIRO_RISE + gym.TIRO_FALL
			check(ends[t.socket] < (t.section+1)*gym.TIRO_SECTION_TIME - 1.24, "transition")
			if t.start - last < 0.5:
				pairs += 1
			last = t.start
			if not t.friend:
				count += 1
		check(count == gym.g.n and count > 24 and pairs >= 6, "plan")
		for i in 6:
			var group: Array = gym.g.plan.filter(func(t): return t.section == i)
			check(group.size() >= 6, "short section")
	gym.fire_down = true
	for i in 60:
		gym.gt += 1.0/60
		gym._tiro_step(1.0/60)
	check(gym.g.mag == 6, "held fire")
	gym.fire_down = false
	gym._tiro_step(0.2)
	check(gym.g.mag == 6, "released fire")
	gym.fire_down = true
	for i in 40:
		gym.gt += 1.0/60
		gym._tiro_step(1.0/60)
	check(gym.g.reload > 0, "automatic reload")
	gym.fire_down = false
	gym._tiro_step(1.0)
	check(gym.g.mag == gym.TIRO_MAG, "refilled")
	var seen := false
	for i in 1700:
		gym.gt += 0.05
		gym._tiro_step(0.05)
		if gym.g.active.size() == 2:
			seen = true
			for t in gym.g.active:
				check(gym._tiro_3d.panels[t.socket].visible, "pair visibility")
	check(seen and gym.g.active.is_empty(), "end of route")
	# Proyección real sobre las dos siluetas y puntuación única por contacto.
	gym.gt = 1.0
	gym._tiro_init()
	var stage := gym._tiro_3d
	var first: Dictionary = gym.g.plan[0]
	var second := first.duplicate()
	second.socket = 1 - first.socket
	second.friend = true
	second.art = "soldado"
	gym.g.plan.insert(1,second)
	gym._tiro_step(0.01)
	for target in [first, second]:
		var point := stage.panels[target.socket].to_global(Vector3(0,1.08,0))
		stage.camera.look_at(point)
		stage.camera.rotate_object_local(Vector3.RIGHT,-0.034)
		check(stage.card_hit(target.socket) != Vector2.INF, "ray and mask")
		gym.g.cool = 0.0
		gym._tiro_shoot()
		gym.g.cool = 0.0
		gym._tiro_shoot()
	check(gym.g.hits == 1 and gym.g.friends == 1, "unique scoring")
	gym._stop_game()
	gym.queue_free()
	await create_timer(0.4).timeout
	print("Gallery: ", errors, " failures")
	quit(errors)
