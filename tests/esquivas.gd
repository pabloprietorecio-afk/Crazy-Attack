extends SceneTree
## Esquivas (5 dic): soldados que se lleva cada ataque con la formación normal y con el pelotón
## separado o junto, con el pelotón en medio de la pista.
## Uso: godot --headless --path . --fixed-fps 60 -s tests/esquivas.gd
var main: Node
var f := 0
var sizes := [10, 30, 60, 120, 200]
var si := 0
var step := 0   # 0 normal, 1 maniobra (cuando ya ha cambiado de forma)
var res := {}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 6)
	main.set("difficulty", 1)
	main.call("setup_level")
	main.call("start_run")
	main.set("autoplay", false)


func _hits(tag: String, n_cnt: int) -> Array:
	var sz: float = main.get("squad_z")
	var out := []
	# ojo del oso en el centro del pelotón
	main.set("count", n_cnt)
	main.set("state", 2)
	main.set("last_eye_lost", 0)
	main.call("_eye_blast", {"to": Vector3(0.0, 0.0, sz)})
	out.append(int(main.get("last_eye_lost")))
	# bola del jefe por el centro
	main.set("count", n_cnt)
	main.call("_pball_hit", {"pos": Vector3(0.0, 0.0, sz), "r": 0.9})
	out.append(n_cnt - int(main.get("count")))
	# oso rodando por el centro
	main.set("count", n_cnt)
	main.call("_roller_hit", {"pos": Vector3(0.0, 0.0, sz)})
	out.append(n_cnt - int(main.get("count")))
	# gigante por la derecha, con el pelotón todo lo pegado a la izquierda que puede
	main.set("count", n_cnt)
	var sx0: float = main.get("squad_x")
	main.set("squad_x", float(res.get("left_" + tag, sx0)))
	main.call("_sync_soldiers", 0.0)
	main.call("_giant_hit", {"side": 1.0, "z": sz})
	out.append(n_cnt - int(main.get("count")))
	main.set("squad_x", sx0)
	# grito de la muñeca: cuña desde 9 m, apuntando 0,6 m a la izquierda del centro
	main.set("count", n_cnt)
	main.set("last_scream_lost", 0)
	var half: float = clamp(atan(1.2 / 9.0), deg_to_rad(7.0), deg_to_rad(20.0))
	main.call("_cone_hit", {"from": Vector3(-0.6, 0.0, sz - 9.0), "yaw": 0.0, "half": half})
	out.append(int(main.get("last_scream_lost")))
	main.set("count", n_cnt)
	main.set("state", 1)
	return out


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	if si >= sizes.size():
		quit()
		return false
	var n_cnt: int = sizes[si]
	main.set("count", n_cnt)
	main.set("squad_x", 0.0)
	main.set("target_x", 0.0)
	# hasta dónde puede irse a la izquierda con cada forma (lo que deja _step_squad)
	var r: float = main.call("squad_radius")
	res["left_normal"] = -maxf(4.0 - r * 0.85, 0.0)
	res["left_juntar"] = -maxf(4.0 - r * 0.4 * 0.85, 0.0)
	res["left_abrir"] = res["left_normal"]
	if f % 45 == 0:
		if step == 0:
			res["n"] = _hits("normal", n_cnt)
			main.set("man_cd", 0.0)
			main.call("maneuver", "abrir")
			step = 1
		elif step == 1:
			res["a"] = _hits("abrir", n_cnt)
			main.set("man_kind", "")
			main.set("man_cd", 0.0)
			step = 2
		elif step == 2:
			main.call("maneuver", "juntar")
			step = 3
		elif step == 3:
			# la maniobra dura 2 s: a los 45 fotogramas sigue juntos
			res["j"] = _hits("juntar", n_cnt)
			main.set("man_kind", "")
			main.set("man_cd", 0.0)
			print("ESQ n=%3d  [ojo, bola, rodando, gigante, grito]  normal %s  separados %s  juntos %s" % [n_cnt, res["n"], res["a"], res["j"]])
			si += 1
			step = 0
	return false
