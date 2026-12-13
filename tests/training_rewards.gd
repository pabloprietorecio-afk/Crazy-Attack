extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label_text: String) -> void:
	if not ok:
		failures += 1
		push_error(label_text)

func run() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	var e: Entrenamiento = m.entreno
	e.open()
	for key in ["tiro", "punteria", "marcha", "esquivar"]:
		e._start(key)
		e.phase = 1
		e.begin_btn.hide()
		var previous_count := 0
		if key == "tiro":
			previous_count = e.g.plan.size()
			e.g.plan[0].hit_at = 1.0
			e.g.hits = 1
			e.g.next = 2
		elif key == "punteria":
			for target in e.g.targets:
				target.score = 0
			e.g.targets[0].score = 10
			e.g.points = 10
			e.g.cur = 6
		elif key == "marcha":
			for note in e.g.notes:
				note.res = 0
			e.g.notes[0].res = 2
			e.g.perfect = 1
		else:
			e.g.hits = 2
			e.g.bear_hits = 10
			e.gt = 25.0
		e._finish()
		e._show_end(0, 0)
		var tag := "continuar_entreno:%d" % e._attempt_id
		e._pending_ad = tag
		e._on_ad_rewarded(tag + "0")
		check(e.phase == 2, key + " invalid reward")
		e._on_ad_rewarded(tag)
		if key in ["marcha", "esquivar"]:
			check(e.phase == 2 and not e._can_continue(), key + " no continuation")
			var chart := String(e.g.get("chart_id", ""))
			var bag := e._march_bag.duplicate()
			e._pending_ad = key
			e._on_ad_rewarded("entreno:" + key)
			check(e.phase == 0 and not e._continued and e.gt == 0, key + " full restart")
			if key == "marcha":
				check(e.g.chart_id == chart and e._march_bag == bag, "same chart")
				check(e.g.perfect == 0 and e.g.miss == 0 and e.g.notes.all(func(n): return n.res == -1), "reset all notes")
			else:
				check(e.g.hits == 0 and e.g.bear_hits == 0, "reset boxing scores")
			continue
		check(e.phase == 1 and e._continued, key + " resume")
		match key:
			"tiro": check(e.g.hits == 1 and e.g.plan.size() < previous_count and e.g.active.is_empty() and e.g.plan.filter(func(t): return not t.friend).size() == e.g.n - 1, "gallery score")
			"punteria": check(e.g.cur == 1 and e.g.points == 10, "sniper score")
		e._finish()
		e._show_end(0, 0)
		check(not e._can_continue(), key + " double continuation")
	e.lv.esquivar = 9
	e.xp.esquivar = e.need(9) - 1
	e._start("esquivar")
	e.phase = 1
	e.g.hits = 4
	e._finish()
	check(e.lv.esquivar == 10 and m.training_rewards == 1, "first mastery reward")
	check(m.claim_training_reward("camuflaje") and m.uniforms_owned.has("camuflaje"), "uniform grant")
	check(not m.claim_training_reward("camuflaje"), "repeat claim")
	e._start("esquivar")
	e.phase = 1
	e.g.hits = 10
	e._finish()
	check(e.lv.esquivar == 10 and e.xp.esquivar == 3 and m.training_rewards == 1, "progress with mastery reward")
	var key: String = m.training_choices().back().key
	var previous: int = m.arms[key]
	check(m.claim_training_reward(key) and m.arms[key] == previous + 1, "weapon inventory")
	for pair in [[0, 0.0], [10, 0.1], [11, 0.105], [20, 0.15], [21, 0.1525], [30, 0.175], [31, 0.17625], [50, 0.2]]:
		e.lv.esquivar = pair[0]
		e._push()
		check(is_equal_approx(m.train_k("esquivar"), pair[1]) and e.bonus("esquivar") == m.train_k("esquivar"), str(pair))
	e.lv.esquivar = 49
	e.xp.esquivar = e.need(49) - 1
	for i in 2:
		e._start("esquivar")
		check(e.L == 10, "playable difficulty")
		e.phase = 1
		e.g.hits = 10
		e._finish()
		check(e.lv.esquivar == 50 and e.xp.esquivar == 0 and m.training_rewards == i + 1, "level cap and gear")
	m.coins = 0
	var ads: Monetizacion = m.monet
	ads.simulate = true
	ads._roll_day()
	ads._ad_count = Monetizacion.ADS_PER_DAY
	e.free_day.marcha = e._today()
	e.open()
	check(not ads.ads_available() and e._ads_ok() and ads.ads_available("continuar_entreno:1"), "independent ad quota")
	var attempt := e._attempt_id
	e._ask_ad("marcha")
	check(ads._ad_busy and attempt == e._attempt_id, "wait for reward")
	await create_timer(3.5).timeout
	check(e.game == "marcha" and e._attempt_id == attempt + 1 and m.coins == 0, "free ad entry")
	check(ads._ad_count == Monetizacion.ADS_PER_DAY, "quota unchanged")
	print("Training continuation and rewards: ", failures, " failures")
	quit(1 if failures else 0)
