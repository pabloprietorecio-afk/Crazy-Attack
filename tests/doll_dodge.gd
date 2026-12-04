extends SceneTree
## Grito de la muñeca (ronda 16): soldados que se lleva con el pelotón en el centro de la cuña y
## apartado todo lo que deja la pista, antes (cuña de ±2,3 m) y ahora (±1,2 m con peso al centro).
## Uso: godot --headless --path . --fixed-fps 60 -s tests/doll_dodge.gd
var main: Node
var f := 0
var sizes := [12, 25, 40, 70, 120, 200]
var si := 0
var phase := 0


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


func _old_loss(from: Vector3, n_cnt: int) -> int:
	var offs: Array = main.get("offs")
	var n: int = mini(n_cnt, offs.size())
	var sx: float = main.get("squad_x")
	var sz: float = main.get("squad_z")
	var dist: float = Vector2(0.0 - from.x, sz - from.z).length()
	var half: float = clamp(atan(2.3 / maxf(dist, 4.0)), deg_to_rad(14.0), deg_to_rad(32.0))
	var inside := 0
	for k in n:
		var o: Vector3 = offs[k]
		if absf(wrapf(atan2(sx + o.x - from.x, sz + o.z - from.z), -PI, PI)) < half:
			inside += 1
	if inside == 0:
		return 0
	return mini(maxi(2, int(ceil(float(n_cnt) * float(inside) / float(n) * 0.09 * 0.75))), n_cnt)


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
	if f % 40 != 0:
		return false
	# el pelotón ya formado con n soldados: la cuña apunta a su centro desde 9 m
	var sz: float = main.get("squad_z")
	var from := Vector3(0.0, 0.0, sz - 9.0)
	var r: float = main.call("squad_radius")
	var lim: float = 4.0 - r * 0.85
	var out := []
	for x in [0.0, lim]:
		main.set("squad_x", x)
		var old: int = _old_loss(from, n_cnt)
		main.set("count", n_cnt)
		main.set("last_scream_lost", 0)
		var half: float = clamp(atan(1.2 / 9.0), deg_to_rad(7.0), deg_to_rad(20.0))
		main.call("_cone_hit", {"from": from, "yaw": 0.0, "half": half})
		out.append([old, int(main.get("last_scream_lost"))])
	print("DOLL n=%d radio=%.2f se aparta %.2f m | antes: centro -%d apartado -%d | ahora: centro -%d apartado -%d" % [n_cnt, r, lim, out[0][0], out[1][0], out[0][1], out[1][1]])
	main.set("count", n_cnt)
	si += 1
	return false
