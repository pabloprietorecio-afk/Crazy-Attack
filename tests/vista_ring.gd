extends SceneTree
var gym: Entrenamiento
func _initialize():
	run.call_deferred()

func snap(id: String):
	for f in 3:
		gym.field.queue_redraw()
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/ring/"+id+".png")

func run():
	TranslationServer.set_locale("es")
	gym = Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	gym._load()
	gym._start("esquivar")
	gym.set_process(false)
	gym.phase = 1
	gym.begin_btn.hide()
	gym.how_box.hide()
	gym.gt = 2.0
	gym._box_next()
	gym.g.series = [0,2,4]
	gym.g.order = 0
	gym.g.step = 0
	await snap("guardia")
	gym.g.marks = [3,2,1]
	gym.g.hits = 6
	gym._update_score()
	await snap("marcas")
	gym.g.hits = 9
	gym.g.marks = [3,3,3]
	gym.g.dodges = 9
	gym.g.counters = 9
	gym.g.step = 0
	gym.g.order = 0
	gym._update_score()
	var next := 16
	var last := -1
	for i in 156:
		if i >= next and gym.phase == 1 and gym.g.state == gym.BoxPhase.ORDER and gym.g.step != last:
			last = gym.g.step
			gym._box_attempt(gym.g.order)
			next = i+28
		gym._process(1.0/30.0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/ring/%03d.jpg"%i,0.93)
	quit()
