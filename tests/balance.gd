extends SceneTree
## Partidas simuladas con un bot que elige la mejor puerta.
## Uso: godot --headless --path . --fixed-fps 60 -s tests/balance.gd -- levels=1-8 diffs=0,1,2
## (seed=N cambia la semilla de las partidas: el bot con errores es una sola muestra por nivel;
## especiales=M,T,S da al bot esos misiles, tanques y súper soldados y los gasta como un jugador;
## cuerpo=K juega con ese cuerpo de élite puesto, p. ej. cuerpo=legion; arma=K sale con esa arma
## de la armería, p. ej. arma=agua; hq=N pone el cuartel en el nivel N, que abre armas en las puertas;
## solo_jefe guarda los especiales para la pelea del jefe; reserva_jefe guarda una parte para el duelo.
## Cada línea dice si se perdió en el camino o
## contra el jefe: fase=camino|jefe, pelea=segundos contra el jefe, llega=soldados con los que llegó;
## entreno=N pone los cinco minijuegos del cuartel en el nivel N, de 0 a 10)

var runs: Array = []
var idx: int = -1
var main: Node
var timer: float = 0.0
var lines: Array = []
var failures: int = 0
var cur: Array = []
var done: bool = false
var bot_error: float = 0.0
var wins: Dictionary = {}
var seed_offset: int = 0
var specials: Dictionary = {}   # especiales=M,T,S: el bot empieza con esos misiles, tanques y súper soldados
var corps: String = ""   # cuerpo=K: cuerpo de élite puesto
var arm: String = ""     # arma=K: arma de la armería con la que sale
var hq: int = 1          # hq=N: nivel del cuartel
var train: int = 0       # entreno=N: nivel de los minijuegos de entrenamiento
var scene: String = ""   # escena=K: juega en ese rincón (p. ej. escena=cuarto) para separar rincón y nivel
var boss_only: bool = false   # solo_jefe: guarda los especiales para el jefe (como suele hacer un jugador)
var reserve_boss: bool = false
var boss_n: int = 0
var t_boss: float = -1.0  # cuándo empezó la pelea del jefe (state 2), para saber dónde se pierde
var titan_low_hp := INF
var titan_progress_at := 0.0


func _initialize() -> void:
	var lv_from: int = 1
	var lv_to: int = 8
	var diffs: Array = [0, 1, 2]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("levels="):
			var p: PackedStringArray = a.substr(7).split("-")
			lv_from = int(p[0])
			lv_to = int(p[p.size() - 1])
		elif a.begins_with("error="):
			bot_error = float(a.substr(6))
		elif a.begins_with("seed="):
			seed_offset = int(a.substr(5))
		elif a.begins_with("especiales="):
			# especiales=M,T,S[,B,O,F] (misil, tanque, súper, bolos, bombardero, fuegos) o por nombre:
			# especiales=jeep:1,heli:1,perro:1,dron:1,medico:1,ingeniero:1
			var q: PackedStringArray = a.substr(11).split(",")
			specials = {"misil": 0, "tanque": 0, "super": 0, "bolos": 0, "bombardero": 0, "fuegos": 0,
				"perro": 0, "dron": 0, "medico": 0, "jeep": 0, "heli": 0, "ingeniero": 0}
			if q[0].contains(":"):
				for kv in q:
					var p2: PackedStringArray = kv.split(":")
					if p2.size() == 2 and specials.has(p2[0]):
						specials[p2[0]] = int(p2[1])
					else:
						push_warning("especiales: no entiendo «%s»" % kv)
			elif q.size() >= 3:
				specials["misil"] = int(q[0])
				specials["tanque"] = int(q[1])
				specials["super"] = int(q[2])
				if q.size() >= 6:
					specials["bolos"] = int(q[3])
					specials["bombardero"] = int(q[4])
					specials["fuegos"] = int(q[5])
		elif a.begins_with("cuerpo="):
			corps = a.substr(7)
		elif a.begins_with("arma="):
			arm = a.substr(5)
		elif a.begins_with("entreno="):
			train = int(a.substr(8))
		elif a.begins_with("escena="):
			scene = a.substr(7)
		elif a == "solo_jefe":
			boss_only = true
		elif a == "reserva_jefe":
			reserve_boss = true
		elif a.begins_with("hq="):
			hq = int(a.substr(3))
		elif a.begins_with("diffs="):
			diffs = []
			for x in a.substr(6).split(","):
				diffs.append(int(x))
	for d in diffs:
		for lv in range(lv_from, lv_to + 1):
			runs.append([lv, d])
	_next.call_deferred()


func _next() -> void:
	if main:
		main.queue_free()
		main = null
	idx += 1
	if idx >= runs.size():
		_report()
		return
	cur = runs[idx]
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("autoplay", true)
	main.set("bot_error", bot_error)
	main.set("seed_offset", seed_offset)
	main.set("level", cur[0])
	main.set("difficulty", cur[1])
	main.set("upgrades", {"cuartel": 0, "taller": 0})
	if not specials.is_empty():
		main.set("specials", specials.duplicate())
		main.set("bot_specials", true)
		main.set("bot_specials_boss", boss_only)
		main.set("bot_reserve_boss", reserve_boss)
	if corps != "":
		main.set("corps_owned", [corps])
		main.set("corps", corps)
	if arm != "":
		var ad: Dictionary = main.get("arms")
		ad[arm] = 1
		main.set("arm_pick", arm)
	main.set("hq_level", hq)
	main.set("train_lv", {"tiro": train, "obstaculos": train, "esquivar": train, "marcha": train, "limpiar": train, "punteria": train})
	if scene != "":
		main.set("scene_pick", scene)
	main.call("setup_level")
	main.call("start_run")
	main.connect("finished", _on_finished)
	timer = 0.0
	t_boss = -1.0
	boss_n = 0
	titan_low_hp = INF
	titan_progress_at = 0.0


func _on_finished(won: bool) -> void:
	var names := Hud.DIFF_NAMES
	var st: Dictionary = main.get("last_stats")
	var sp_left: Dictionary = main.get("specials")
	var used: String = ""
	if not specials.is_empty():
		used = " gastados="
		for k in specials:
			if int(specials[k]) > 0:
				used += "%s:%d " % [k, int(specials.get(k, 0)) - int(sp_left.get(k, 0))]
	var line: String = "BAL nivel=%d dif=%s %s soldados=%d max=%d estrellas=%d peluches=%d/%d perdidos=%d/%d t=%.1fs botones=%d" % [cur[0], names[cur[1]], "GANA" if won else "PIERDE", main.get("count"), int(st.get("peak", 0)), int(st.get("stars", 0)), main.get("kills"), int(st.get("total", 0)), int(st.get("lost", 0)), int(st.get("gained", 0)), timer, int(st.get("gain", 0)) + int(st.get("promo", 0))] + used
	# dónde se decide la partida: en el camino o contra el jefe (pelea = segundos contra él,
	# llega = soldados con los que llegó)
	line += " fase=%s pelea=%.1fs llega=%d" % ["jefe" if t_boss >= 0 else "camino", (timer - t_boss) if t_boss >= 0 else 0.0, boss_n]
	if t_boss >= 0 and not main.boss.is_empty():
		line += " vida_jefe_final=%.1f%%" % (100.0 * float(main.boss["hp"]) / maxf(float(main.boss["max"]), 1.0))
	print(line)
	var key: String = names[cur[1]]
	wins[key] = int(wins.get(key, 0)) + (1 if won else 0)
	lines.append(line)
	_next.call_deferred()


func _process(delta: float) -> bool:
	if done:
		return false
	timer += delta
	if main and t_boss < 0 and int(main.get("state")) == 2:
		t_boss = timer
		boss_n = int(main.get("count"))
	# Cronometra por separado el recorrido y el combate. Los titanes escalan con el pelotón que llega.
	var phase_time := timer - t_boss if t_boss >= 0.0 else timer
	# Un pelotón pequeño puede seguir desgastando al titán tras cuatro minutos.
	# Solo se prolonga un duelo en curso que haya causado daño en los últimos 30 s.
	if main and t_boss >= 0.0 and main.titan != null and main.titan.phase in ["fight", "dead"]:
		var hp := float(main.boss.hp)
		if hp < titan_low_hp:
			titan_low_hp = hp
			titan_progress_at = phase_time
		if phase_time <= 480.0 and phase_time - titan_progress_at < 30.0:
			return false
	if main and phase_time > 240.0:
		print("BAL nivel=%d TIMEOUT" % cur[0])
		failures += 1
		_next()
	return false


func _report() -> void:
	print("BAL resumen (error del bot %.0f%%): %d partidas, %d timeouts, victorias por dificultad %s" % [bot_error * 100.0, lines.size(), failures, str(wins)])
	Engine.time_scale = 1.0
	done = true
	# Con --fixed-fps los fotogramas vacíos pueden pasar antes del siguiente ciclo de audio.
	# Espera varios búferes reales para que el mezclador libere las reproducciones del último nivel.
	var drain_until := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < drain_until:
		await process_frame
		OS.delay_msec(4)
	quit(1 if failures > 0 else 0)
