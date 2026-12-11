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
			if level == 10:
				for n in song.notes:
					song.song_end = n.t
					training._mar_gesture(n.lane, n.gesture)
					training._march_countermelody(n.t)
				check(song.perfect == song.notes.size(), id + " unreachable gesture")
				await process_frame
	print("March repertoire: 7 charts x 11 levels, failures=", failures)
	quit(1 if failures else 0)
