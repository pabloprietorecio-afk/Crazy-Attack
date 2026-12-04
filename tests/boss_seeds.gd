extends SceneTree
## Pelea con el jefe en unos niveles con varias semillas (bot sin fallos): gana o pierde y cuánto
## dura. Sirve para comparar cambios en los jefes con menos ruido que boss_times.
## Uso: godot --headless --path . --fixed-fps 60 -s tests/boss_seeds.gd -- levels=4,7 seeds=4 diff=1
var main: Node
var runs: Array = []
var cur: Array = []
var diff := 1
var timer := 0.0
var t_boss := -1.0
var res: Dictionary = {}


func _initialize() -> void:
	var levels: Array = [4]
	var seeds := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("diff="): diff = int(a.substr(5))
		if a.begins_with("seeds="): seeds = int(a.substr(6))
		if a.begins_with("levels="):
			levels = []
			for x in a.substr(7).split(","): levels.append(int(x))
	for lv in levels:
		for s in seeds:
			runs.append([lv, s])
	_next.call_deferred()


func _next() -> void:
	if main:
		main.queue_free()
		main = null
	if runs.is_empty():
		for k in res:
			var r: Dictionary = res[k]
			print("RESUMEN nivel=%d dif=%d gana=%d/%d duración_media=%.1fs" % [k, diff, r["w"], r["n"], r["t"] / max(r["tn"], 1)])
		quit()
		return
	cur = runs.pop_front()
	t_boss = -1.0
	timer = 0.0
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("autoplay", true)
	main.set("bot_error", 0.0)
	main.set("level", cur[0])
	main.set("seed_offset", 1000 * int(cur[1]))
	main.set("difficulty", diff)
	main.set("upgrades", {"cuartel": 0, "taller": 0, "sarg": 0, "cap": 0})
	main.call("setup_level")
	main.call("start_run")
	main.connect("finished", func(w): _done(w))


func _done(w) -> void:
	var d: float = (timer - t_boss) if t_boss >= 0 else -1.0
	print("SEMILLA nivel=%d semilla=%d gana=%s jefes=%d pelea=%.1fs" % [cur[0], cur[1], w, (main.get("bosses") as Array).size(), d])
	var r: Dictionary = res.get(cur[0], {"w": 0, "n": 0, "t": 0.0, "tn": 0})
	r["n"] += 1
	if w: r["w"] += 1
	if d > 0:
		r["t"] += d
		r["tn"] += 1
	res[cur[0]] = r
	_next.call_deferred()


func _process(dt: float) -> bool:
	timer += dt
	if main and t_boss < 0 and int(main.get("state")) == 2:
		t_boss = timer
	if timer > 260:
		_done(false)
	return false
