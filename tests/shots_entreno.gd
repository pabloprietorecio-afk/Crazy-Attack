extends SceneTree
## Capturas de los minijuegos de entrenamiento del cuartel (6 dic): el botón ENTRENAR en el
## cuartel, la lista de minijuegos y cada minijuego a media partida y al acabar, jugado por un
## bot sencillo (toca dianas, busca huecos, se aparta, toca a tiempo y frota manchas).
## Uso: godot --path . --resolution 720x1520 --fixed-fps 30 -s tests/shots_entreno.gd -- out=carpeta [solo=tiro] [lang=en]
## (crear antes la carpeta out=)

var main: Node
var ent: Entrenamiento
var frame: int = 0
var out_dir: String = "res://shots_entreno"
var shot_n: int = 0
var order: Array = ["tiro", "obstaculos", "esquivar", "marcha", "limpiar"]
var gi: int = -1
var gf: int = 0
var errors: int = 0
var lang: String = ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("lang="):
			lang = a.substr(5)
		elif a.begins_with("solo="):
			order = [a.substr(5)]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	if lang != "":
		TranslationServer.set_locale(lang)
	main.set("coins", 1850)
	main.set("hq_level", 3)
	main.set("level", 4)
	main.call("setup_level")
	main.call("_refresh_menu")


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var hud: Node = main.get("hud")
	if frame == 6:
		main.call("_on_shop_open")
		(hud.get("cuartel") as Node).set("_intro_t", 99.0)
	elif frame == 20:
		_snap("cuartel_boton_entrenar")
		ent = main.get("entreno")
		# niveles variados para ver la barra y los precios
		ent.lv["tiro"] = 3
		ent.xp["tiro"] = 2
		ent.lv["marcha"] = 1
		ent.free_day["obstaculos"] = ent.call("_today")
		ent.call("_push")
		ent.open()
	elif frame == 30:
		_snap("entrenamiento_lista")
		_next_game()
	elif gi >= 0 and gi < order.size():
		gf += 1
		_bot(String(order[gi]))
		var k: String = order[gi]
		var mid: int = 300 if k == "marcha" else (120 if k == "limpiar" else 260)
		if gf == mid:
			_snap(k + "_jugando")
		if int(ent.get("phase")) == 2 and ent.end_box.visible and gf > 40:
			if not bool(ent.g.get("_shot_end", false)):
				ent.g["_shot_end"] = true
				ent.g["_end_f"] = gf
			elif gf - int(ent.g["_end_f"]) == 45:
				_snap(k + "_resultado")
				print("RESULT ", k, " estrellas=", ent.get("_stars_won"), " nivel=", ent.lv[k], " xp=", ent.xp[k], " ", ent.call("_result_text"))
				_next_game()
		if gf > 2400:
			print("ERROR: ", k, " no acaba")
			errors += 1
			_next_game()
	elif gi >= order.size():
		print("TRAIN ", main.get("train_lv"), " coins=", main.get("coins"))
		print("FIN errores=", errors)
		return true
	return false


func _next_game() -> void:
	gi += 1
	gf = 0
	if gi < order.size():
		ent.call("_start", String(order[gi]))
		# en la prueba no hay prisa: la cuenta atrás corre igual
		print("START ", order[gi])


## Bot de cada minijuego (lo justo para que se vea jugar y se pueda acabar)
func _bot(k: String) -> void:
	if int(ent.get("phase")) != 1:
		return
	var g: Dictionary = ent.g
	match k:
		"tiro":
			if gf % 9 == 0:
				for tg in g["targets"]:
					if not bool(tg["hit"]) and not bool(tg["friend"]) and float(tg["t"]) > 0.25:
						var c: Vector2 = (tg["p"] as Vector2) + Vector2(0, -float(tg["r"]) - 40.0) + Vector2(randf_range(-20, 20), randf_range(-20, 20))
						ent.call("_on_press", c)
						break
		"obstaculos":
			var sy: float = ent.field.size.y * 0.74
			for r in g["rowsl"]:
				if not bool(r["done"]):
					g["tx"] = float(r["gap"]) + (60.0 if gf % 400 < 15 else 0.0)
					break
		"esquivar":
			var p: Vector2 = g["p"]
			var away := Vector2.ZERO
			for d in g["dummies"]:
				var dp: Vector2 = d["p"]
				if dp.y < p.y + 40 and dp.y > p.y - 450 and absf(dp.x - p.x) < 140:
					away.x += 1.0 if p.x > dp.x else -1.0
			for s in g["sacks"]:
				if not bool(s.get("landed", false)) and (s["p"] as Vector2).distance_to(p) < 130:
					away += (p - (s["p"] as Vector2)).normalized()
			if away != Vector2.ZERO:
				g["tp"] = ent.call("_esq_clamp", p + away.normalized() * 160.0)
		"marcha":
			var st: float = ent.call("_song_time")
			for n in g["notes"]:
				if int(n["res"]) < 0 and absf(st - float(n["t"])) < 0.05:
					var x: float = ent.field.size.x * (0.25 if int(n["lane"]) == 0 else 0.75)
					ent.call("_on_press", Vector2(x, 900))
		"limpiar":
			for s in g["stains"]:
				if float(s["dirt"]) > 0.0:
					var c2: Vector2 = s["p"]
					var p2: Vector2 = c2 + Vector2(sin(gf * 0.7) * 60.0, cos(gf * 0.5) * 30.0)
					ent.touching = true
					ent.call("_on_drag", p2, Vector2(28, 0))
					break
			for f in g["fluff"]:
				if float(f["dirt"]) > 0.0:
					ent.call("_on_drag", f["p"], Vector2(20, 0))
					break
