extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	m.autoplay = true
	m.set_process(false)
	for i in 3:
		m.weekly.begin(m,m.Weekly.now()+i*604800)
		var room = m.theme
		var reached = 0
		while m.weekly.active:
			m._process(1.0/60)
			if m.state == 2 and reached == 0:
				reached = m.weekly.ticks/30
			if m.weekly.ticks%100 == 0:
				await process_frame
		print("BOT ",room," boss=",reached," ",m.weekly.result)
	quit()
