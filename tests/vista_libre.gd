extends SceneTree
var gym: Entrenamiento
func _initialize():
	run.call_deferred()

func shot(n):
	gym.field.queue_redraw()
	for i in 3: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/ring/"+n+".png")

func run():
	TranslationServer.set_locale("es")
	gym = Entrenamiento.new()
	root.add_child(gym)
	gym.skip_save = true
	gym._load()
	gym._start("esquivar")
	gym.set_process(false)
	gym._select_box_mode(true)
	await shot("a")
	gym.phase=1
	gym.how_box.hide()
	gym.begin_btn.hide()
	gym.g.hits=5
	gym.g.bear_hits=4
	gym.g.marks=[2,2,1]
	gym._update_score()
	gym._free_warn(false)
	gym.g.attacker=0
	gym.gt=gym.g.deadline-0.16
	gym.g.energy=0.56
	gym._process(0.01)
	await shot("b")
	gym._free_gesture(gym.g.attacker,Vector2(80,0),80,30,false,0)
	for i in 11: gym._process(0.033)
	await shot("c")
	gym._free_gesture(1,Vector2.ZERO,0,30,false,0)
	for i in 6: gym._process(0.033)
	await shot("d")
	quit()
