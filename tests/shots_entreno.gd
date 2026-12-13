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
var order: Array = ["tiro", "punteria", "esquivar", "marcha"]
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
	if DisplayServer.get_name() == "headless":
		return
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
		var mid: int = {"marcha": 330, "limpiar": 120, "punteria": 200, "tiro": 124}.get(k, 260)
		if gf == mid:
			_snap(k + "_jugando")
		if k == "marcha" and (gf == 560 or gf == 800):
			_snap(k + "_jugando_%d" % gf)
		if k == "tiro" and gf in [544, 964, 1384, 1804, 2224]:
			_snap(k + "_tramo_%d" % (1 + floori((gf - 100) / 249.0)))
		if k == "punteria" and ent.g.cur < 6 and not ent.g.get("_shot_fall", false):
			var active: Dictionary = ent.g.targets[ent.g.cur]
			if active.has("fall_at") and ent.gt - active.fall_at > 0.45:
				ent.g._shot_fall = true
				_snap("rescate_caida")
		if k == "punteria" and gf > 100 and float(ent.g.get("hold", 0.0)) > 0.5 and not bool(ent.g.get("_shot_mira", false)):
			ent.g["_shot_mira"] = true
			_snap(k + "_mira")
		if int(ent.get("phase")) == 2 and ent.end_box.visible and gf > 40:
			if not bool(ent.g.get("_shot_end", false)):
				ent.g["_shot_end"] = true
				ent.g["_end_f"] = gf
			elif gf - int(ent.g["_end_f"]) == 45:
				_snap(k + "_resultado")
				print("RESULT ", k, " estrellas=", ent.get("_stars_won"), " nivel=", ent.lv[k], " xp=", ent.xp[k], " ", ent.call("_result_text"))
				_next_game()
		if gf > (3900 if k == "esquivar" else 2400):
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
	if ent.begin_btn.visible and gf == 30:
		ent.begin_btn.pressed.emit()
	if int(ent.get("phase")) != 1:
		return
	var g: Dictionary = ent.g
	match k:
		"tiro":
			ent.joy_v = Vector2.ZERO
			var target: Dictionary = g["target"]
			if target.is_empty() or bool(target["friend"]) or float(target["hit_at"]) >= 0.0 or float(target["extension"]) < 0.97:
				return
			var stage: Entrenamiento3D = ent.get("_tiro_3d")
			var vp_size := Vector2(stage.viewport.size)
			var point := stage.panels[target.socket].to_global(Vector3(0.0, Entrenamiento3D.CARD_HEIGHT * 0.52, 0.0))
			var offset := stage.camera.unproject_position(point) / vp_size - Entrenamiento3D.RETICLE
			offset.x *= vp_size.aspect()
			if offset.length() < 0.024 and stage.card_hit(target.socket) != Vector2.INF:
				ent.call("_fire_press")
			else:
				ent.joy_v = offset.normalized() * clampf(sqrt(offset.length() * 7.0), 0.18, 1.0)
		"punteria":
			if int(g["cur"]) < 6 and float(g["wait"]) <= 0.0:
				var tg: Dictionary = g["targets"][int(g["cur"])]
				var d2: Vector2 = (tg["p"] as Vector2) - (g["aim"] as Vector2)
				ent.joy_v = d2.normalized() * clampf(d2.length() / 60.0, 0.0, 1.0)
				if d2.length() < float(tg["r"]) * 0.5 and not ent.fire_down and (g["bullet"] as Dictionary).is_empty():
					ent.fire_down = true
					ent.call("_fire_press")
					g["_hold_f"] = gf
				elif ent.fire_down and gf - int(g.get("_hold_f", gf)) > 25:
					ent.fire_down = false
					ent.call("_fire_release")
		"esquivar":
			if g.state == Entrenamiento.BoxPhase.WARNING and not g.dodged and ent.gt - g.since > 0.45:
				var x := 0.25 if g.attacker == 0 else 0.75
				var dodge := InputEventScreenTouch.new()
				dodge.position = ent.field.size * Vector2(x, 0.82)
				dodge.pressed = true
				ent._field_input(dodge)
				dodge.position.x = ent.field.size.x * 0.5
				dodge.pressed = false
				ent._field_input(dodge)
			elif gf % 25 == 0:
				var order_id: int = g.order
				var left := order_id < 3
				var start := ent.field.size * Vector2(0.25 if left else 0.75, 0.80)
				var touch := InputEventScreenTouch.new()
				touch.index = 0 if left else 1
				touch.position = start
				touch.pressed = true
				ent._field_input(touch)
				touch.pressed = false
				if order_id % 3 == 1:
					touch.position.y -= 90
				elif order_id % 3 == 2:
					touch.position.x += 90 if left else -90
				ent._field_input(touch)
		"marcha":
			var st: float = ent.call("_song_time")
			for n in g["notes"]:
				if int(n["res"]) < 0 and absf(st - float(n["t"])) < 0.05 and randf() < 0.97:
					var start := Vector2(ent._mar_lane_x(n.lane), ent._mar_line())
					var touch := InputEventScreenTouch.new()
					touch.index = n.lane
					touch.position = ent.field.get_global_transform_with_canvas() * start
					touch.pressed = true
					ent._input(touch)
					if n.gesture != Vector2.ZERO:
						var drag := InputEventScreenDrag.new()
						drag.index = n.lane
						drag.position = ent.field.get_global_transform_with_canvas() * (start + Vector2(n.gesture) * 55)
						ent._input(drag)
						touch.position = drag.position
					touch.pressed = false
					ent._input(touch)
