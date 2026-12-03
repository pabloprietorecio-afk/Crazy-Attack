extends SceneTree
## Duración y resultado de la pelea con el jefe en los niveles 1 a 10 (bot sin fallos).
## Uso: godot --headless --path . --fixed-fps 60 -s tests/boss_times.gd -- diff=1
var main: Node
var lv := 0
var diff := 1
var timer := 0.0
var t_boss := -1.0
var hp0 := 0.0
var dps0 := 0.0
var c0 := 0
var baz := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("diff="): diff = int(a.substr(5))
	_next.call_deferred()
func _next() -> void:
	if main:
		main.queue_free()
	lv += 1
	if lv > 10:
		quit()
		return
	t_boss = -1.0
	timer = 0.0
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("autoplay", true)
	main.set("bot_error", 0.0)
	main.set("level", lv)
	main.set("difficulty", diff)
	main.set("upgrades", {"cuartel": 0, "taller": 0, "sarg": 0, "cap": 0})
	main.call("setup_level")
	main.call("start_run")
	main.connect("finished", func(w): _done(w))
func _done(w) -> void:
	print("BOSS nivel=%d gana=%s soldados=%d final=%d hp=%.0f dps=%.0f bazuca=%d duracion=%.2fs" % [lv, w, c0, int(main.get("count")), hp0, dps0, baz, (timer - t_boss) if t_boss >= 0 else -1.0])
	_next.call_deferred()
func _process(d: float) -> bool:
	timer += d
	if main and t_boss < 0 and int(main.get("state")) == 2:
		t_boss = timer
		var b: Dictionary = main.get("boss")
		hp0 = float(b["hp"])
		dps0 = main.call("dps")
		c0 = main.get("count")
		baz = main.get("bazooka_lv")
	if main and t_boss >= 0:
		var b2: Dictionary = main.get("boss")
		if b2["dead"] and t_boss > -0.5:
			print("  muerto a los %.2fs" % (timer - t_boss))
			t_boss = -2.0 - 1000.0
	if timer > 240: _next()
	return false
