extends SceneTree
## Peleas con el jefe en niveles altos (ronda 13: Pablo vio una pelea interminable con la muñeca
## en Pesadilla, nivel 26). Mide cuánto dura cada pelea, con cuántos soldados se llega y si se gana.
## Uso: godot --headless --path . --fixed-fps 60 -s tests/boss_long.gd -- diff=2 niveles=20,24,26 cuartel=4 taller=4 error=0.1
var main: Node
var levels: Array = [20, 24, 26]
var li := -1
var diff := 2
var ups := {"cuartel": 0, "taller": 0, "sarg": 0, "cap": 0}
var err := 0.1
var timer := 0.0
var t_boss := -1.0
var c0 := 0
var hp0 := 0.0
var swaps := 0
var last_look := ""
var jump := 0   # >0: salta al jefe con este pelotón (sin la carrera)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("diff="):
			diff = int(a.substr(5))
		elif a.begins_with("niveles="):
			levels = []
			for p in a.substr(8).split(","):
				levels.append(int(p))
		elif a.begins_with("salto="):
			jump = int(a.substr(6))
		elif a.begins_with("error="):
			err = float(a.substr(6))
		else:
			for k in ["cuartel", "taller", "sarg", "cap"]:
				if a.begins_with(k + "="):
					ups[k] = int(a.substr(k.length() + 1))
	_next.call_deferred()


func _next() -> void:
	if main:
		main.queue_free()
	li += 1
	if li >= levels.size():
		quit()
		return
	t_boss = -1.0
	timer = 0.0
	swaps = 0
	last_look = ""
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("autoplay", true)
	main.set("bot_error", err)
	main.set("level", int(levels[li]))
	main.set("difficulty", diff)
	main.set("upgrades", ups.duplicate())
	main.call("setup_level")
	main.call("start_run")
	main.connect("finished", func(w): _done(w))
	if jump > 0:
		main.set("squad_z", float(main.get("z_stop")) + 2.0)
		main.set("count", jump)
		for zb in main.get("zombies"):
			zb["dead"] = true
			(zb["node"] as Node3D).visible = false


func _done(w) -> void:
	var dur: float = (timer - t_boss) if t_boss >= 0 else -1.0
	print("JEFE nivel=%d gana=%s llegan=%d quedan=%d vida=%.0f relevos=%d pelea=%.1fs total=%.1fs" % [int(levels[li]), w, c0, int(main.get("count")), hp0, swaps, dur, timer])
	_next.call_deferred()


func _process(d: float) -> bool:
	timer += d
	if main == null:
		return false
	if jump > 0 and t_boss < 0 and int(main.get("state")) != 2:
		main.set("count", jump)
	if t_boss < 0 and int(main.get("state")) == 2:
		t_boss = timer
		c0 = main.get("count")
		var b: Dictionary = main.get("boss")
		hp0 = float(b["hp"])
	if t_boss >= 0:
		var b2: Dictionary = main.get("boss")
		var lk: String = String(b2.get("look", ""))
		if lk != last_look:
			if last_look != "":
				swaps += 1
			last_look = lk
			print("   t=%.1f entra %s vida=%.0f soldados=%d dps=%.0f" % [timer - t_boss, lk, float(b2["hp"]), int(main.get("count")), float(main.call("dps"))])
		if int(fmod(timer - t_boss, 10.0) * 60.0) == 0:
			print("   t=%.0f %s vida=%.0f soldados=%d dps=%.0f" % [timer - t_boss, lk, float(b2["hp"]), int(main.get("count")), float(main.call("dps"))])
	if timer > 420:
		print("JEFE nivel=%d SIN TERMINAR a los 420 s (pelea %.0fs)" % [int(levels[li]), timer - t_boss])
		_next()
	return false
