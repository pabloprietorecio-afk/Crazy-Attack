extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("OK " if ok else "FALLO ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.skip_save = true
	root.add_child(game)
	game.set_process(false)
	game.monet.simulate = true
	game.monet._ad_count = 0
	game.start_run()
	game.state = game.State.BOSS
	game.peak_count = 19
	game.count = 0
	var hp: float = game.boss.hp
	game._end(false)
	check(game.hud.rescue.visible and game.state == game.State.END, "oferta de rescate")
	var rescue_tag := "rescue:" + str(game._attempt)
	game._on_ad_rewarded(rescue_tag)
	check(game.state == game.State.BOSS and game.count == 10 and game.boss.hp == hp, "continúa el mismo combate con medio pelotón")
	game.count = 0
	game._end(false)
	game._on_ad_rewarded(rescue_tag)
	check(game.state == game.State.END and game.count == 0, "una sola continuación")
	game.show_result_now()
	game.specials["misil"] = 3
	var retry_tag := "armed:" + str(game._attempt)
	game._on_ad_rewarded(retry_tag)
	check(game.state == game.State.RUN and game._trial_specials.get("misil") == 3, "reintento con armamento doble")
	game.use_special("misil")
	check(game.specials.misil == 3 and game._trial_specials.misil == 2, "consume antes las cargas temporales")
	game.setup_level()
	game._on_ad_rewarded(retry_tag)
	check(game._trial_specials.is_empty(), "caducidad de cargas y callback antiguo")
	quit(failures)
