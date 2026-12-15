extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	main.skip_save = true
	root.add_child(main)
	var training: Entrenamiento = main.entreno
	training.open()
	training._start("marcha")
	for page in range(training.MAR_HELP.size()):
		training._process(2.0)
		check(training.phase == 0 and not training.g.started, "music waits for start")
		check(training.march_page == page and training.how_box.visible, "visible tutorial page")
		if page + 1 < training.MAR_HELP.size():
			training.march_next.pressed.emit()
	check(not training.march_next.visible, "final tutorial page")
	training.begin_btn.pressed.emit()
	training._process(0.01)
	check(training.g.started and not training.how_box.visible, "start from tutorial")
	training._music.stop()
	training.set_process(false)
	for level in range(11):
		training.L = level
		training._march_bag.clear()
		var charts := {}
		for round_index in range(7):
			training._mar_init()
			var song := training.g
			var id := String(song.chart_id)
			check(not charts.has(id), id + " repeated before rotation ended")
			charts[id] = true
			var audio := training._mar_audio
			check(audio != null and audio.stream_count == 2, id + " missing stems")
			if audio == null:
				continue
			var length := audio.get_sync_stream(0).get_length()
			check(absf(length - audio.get_sync_stream(1).get_length()) < .03, id + " stem length")
			check(song.roots.size() * song.chord_beats == song.beats, id + " harmony length")
			var prev := -1.0
			for n in song.notes:
				check(n.t >= prev and n.t < length, id + " event outside score")
				prev = n.t
			check(song.notes.size() > 25, id + " missing notes")
			for n in song.notes:
				song.song_end = n.t
				# Deslizar desde otro carril y soltar sin puntuar dos veces.
				var lane: int = n.lane if n.gesture == Vector2.ZERO else (int(n.lane) + 1) % 3
				var pos := Vector2(training._mar_lane_x(lane), training._mar_line())
				training._mar_pointer(0, 1, pos)
				if n.gesture != Vector2.ZERO:
					pos += Vector2(n.gesture) * 55
					training._mar_pointer(0, 3, pos)
				training._mar_pointer(0, 2, pos)
				check(n.res == 2 and training.g.impacts.back().lane == n.lane, id + " impact lane")
				training._march_countermelody(n.t)
			check(song.perfect == song.notes.size(), id + " unreachable gesture")
			if level == 10:
				await process_frame
	# Los espacios entre botones pertenecen a la franja. Un toque o un gesto
	# fuera de tiempo no puede activar una flecha de otro carril.
	var origin := Vector2(training.field.size.x * 0.34, training._mar_line() + 85)
	var arrow := {"gesture": Vector2.UP, "lane": 2, "kind": "paso", "res": -1, "t": 2.0}
	training.g.notes = [arrow]
	training.g.song_end = 1.5
	training._mar_pointer(0, 1, origin)
	training._mar_pointer(0, 2, origin + Vector2.UP * 65)
	check(arrow.res == -1, "early swipe")
	training.g.song_end = 2.0
	training._mar_pointer(0, 1, origin)
	training._mar_pointer(0, 2, origin)
	check(arrow.res == -1, "tap in another lane")
	training._mar_pointer(0, 1, origin)
	training._mar_pointer(0, 2, origin + Vector2.DOWN * 65)
	check(arrow.res == 0, "wrong direction")
	arrow.res = -1
	training._mar_pointer(0, 1, origin)
	training._mar_pointer(0, 2, origin + Vector2.UP * 65)
	check(arrow.res == 2, "swipe between buttons")
	var target := {"gesture": Vector2.ZERO, "lane": 0, "kind": "redoble", "res": -1, "t": 3.0}
	training.g.notes = [target]
	training.g.song_end = 3.0 - training.NOTE_FALL * 0.5
	var mid_y := (214.0 + training._safe_top() + training._mar_line()) * 0.5
	var falling := Vector2(training._mar_lane_x(0) + 10, mid_y)
	var before := int(training.g.good)
	training._mar_pointer(0, 1, falling)
	check(target.res == 1, "direct hit on falling target on press")
	training._mar_pointer(0, 2, falling)
	check(training.g.good == before + 1, "one score per direct tap")
	print("March repertoire: 7 charts x 11 levels, failures=", failures)
	quit(1 if failures else 0)
