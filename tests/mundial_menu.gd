extends SceneTree

var failures := 0

func _initialize():
	run.call_deferred()

func verify(ok: bool, message: String):
	if not ok:
		push_error(message)
		failures += 1
	else:
		print("OK ",message)

func run():
	root.size = Vector2i(720,1280)
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	var p = m.dossier
	p.banner.pressed.emit()
	verify(p.visible and p.page==-1 and p.play_button.disabled,"Campeonato local")
	p.practice()
	for i in 4:
		await process_frame
	verify(m.weekly.active and m.state==1 and not m.hud.menu.visible,"Entrar desde menú")
	m.pause_game()
	m._on_retry()
	verify(m.weekly.active and m.count==15 and not paused,"Reintentar")
	m._on_menu()
	verify(not m.weekly.active and m.state==0 and m.record.practice.is_empty(),"Abandonar")
	m.weekly.begin(m,m.Weekly.now())
	m.weekly.ticks = 8999
	m._process(0.04)
	for i in 4:
		await process_frame
	verify(p.visible and p.page==-2 and m.state==0 and m.record.practice.size()==1,"Límite y resultado")
	p.open(0)
	for i in m.Service.KEYS.size():
		m.record[m.Service.KEYS[i]]=m.Service.GOALS[i].back()
	m.best_stars.clear()
	for i in 37:
		m.best_stars[i+1]=3
	m.merits=4600
	m.Service.update(m.record,m)
	verify(m.record.earned.size()==40 and m.Service.update(m.record,m)==0,"40 medallas únicas")
	p.open(1)
	m._on_back()
	verify(not p.visible,"Atrás")
	m.queue_free()
	await process_frame
	await create_timer(1.5).timeout
	print("MENÚ errores=",failures)
	quit(int(failures>0))
