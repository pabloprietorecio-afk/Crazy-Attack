extends SceneTree
## Capturas de los rincones de la tanda 7 (6 dic 2026): castillo, barco pirata, volcán y Polo
## Norte. Para cada uno, vistas libres del decorado (pista, lados, fondo) y la del juego; en el
## primero, los cuatro gigantes nuevos de cerca en fila (caballero, capitán, T-rex y muñeco de nieve).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_tanda7.gd -- out=carpeta [temas=castillo,barco] [gigantes=0]
var main: Node
var f := 0
var cam: Camera3D
var views := []
var out := ""
var levels := []
var themes := ["castillo", "barco", "volcan", "polo"]
var giants := true
var li := -1
var mark := 0
var vi := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("temas="):
			themes = Array(a.substr(6).split(","))
		if a == "gigantes=0":
			giants = false
	# misión de cada rincón (su sitio en Scenery.THEMES puede cambiar al juntar ramas)
	for th in themes:
		levels.append(Scenery.THEMES.find(th) + 1)
	_next.call_deferred()


func _next() -> void:
	li += 1
	if li >= levels.size():
		quit()
		return
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", int(levels[li]))
	main.call("setup_level")
	main.call("start_run")
	main.get("hud").visible = false
	main.get("hud").get("root").visible = false
	for zb in main.get("zombies"):
		(zb["node"] as Node3D).visible = false
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 60
		cam.far = 900
		root.add_child(cam)
	cam.make_current()
	var th: String = main.get("theme")
	var back: float = -float(main.get("level_len")) - 140.0 - 52.0
	views = [
		[Vector3(0, 9, 10), Vector3(0, -2, -40), th + "_pista"],
		[Vector3(-6, 4, -40), Vector3(30, -2, -75), th + "_der"],
		[Vector3(6, 4, -120), Vector3(-30, -2, -155), th + "_izq"],
		[Vector3(0, 12, back + 90), Vector3(0, 10, back), th + "_fondo"],
	]
	views.append([Vector3(0, 13, 12), Vector3(0, 0, -14), th + "_juego"])
	if li == 0 and giants:
		var looks := ["caballero", "capitan", "trex", "muneco_nieve"]
		for i in 4:
			var rig: Dictionary = GigantesTanda7.rig(looks[i])
			var n: Node3D = rig["root"]
			main.add_child(n)
			n.position = Vector3(-6.6 + i * 4.4, 0.0, -60.0)
			n.scale = Vector3.ONE * 3.2
			n.rotation.y = 0.25 - i * 0.15
			(rig["jaw"] as Node3D).rotation.x = 0.35
			for a in rig["arms"]:
				(a as Node3D).rotation.x = -1.2
		views.append([Vector3(0, 6.0, -38.0), Vector3(0, 3.0, -60), "gigantes"])
	vi = 0
	mark = f


func _process(_d: float) -> bool:
	f += 1
	var k: int = f - mark
	if k > 20 and k % 6 == 0:
		if vi > 0:
			var p: String = "%s/%s.png" % [out, views[vi - 1][2]]
			root.get_texture().get_image().save_png(p)
			print("SHOT ", p, " tri=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if vi >= views.size():
			_next.call_deferred()
			mark = f + 100000
			return false
		var v: Array = views[vi]
		cam.look_at_from_position(v[0], v[1], Vector3.UP)
		vi += 1
	return false
