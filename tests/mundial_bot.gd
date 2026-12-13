extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	m.autoplay = true
	m.set_process(false)
	var first = {}
	var failures := 0
	var at := int(Time.get_unix_time_from_datetime_string("2026-12-13T10:00:00"))
	for i in [0,1,2,3]:
		m.gfx_high = i!=3
		m._apply_gfx()
		var fps := 20 if i==3 else 60
		m.weekly.begin(m,at+(i%3)*604800)
		var room = m.theme
		var reached = 0
		while m.weekly.active:
			m._process(1.0/fps)
			if m.state == 2 and reached == 0:
				reached = m.weekly.ticks/30
			if m.weekly.ticks%100 == 0:
				await process_frame
		if i==0:
			first = m.weekly.result
		if i==3 and first.score!=m.weekly.result.score:
			push_error("La repetición cambió de resultado")
			failures += 1
		if reached==0 or m.weekly.ticks>9000:
			failures += 1
		print("BOT ",fps," FPS ",room," boss=",reached," ",m.weekly.result)
	m.queue_free()
	await process_frame
	await create_timer(1.6).timeout
	quit(int(failures>0))
