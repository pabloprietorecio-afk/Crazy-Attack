extends SceneTree
## Capturas de los rincones 14 a 17 (6 dic 2026): cocina, feria, casa encantada y fábrica. Para cada
## uno, una vista libre del decorado (lado, comida/objetos, pared del fondo) y, en el primero, los
## cuatro gigantes nuevos de cerca en fila (tostadora, payaso, calabaza y grúa).
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_tanda6.gd -- out=carpeta [niveles=14,15,16,17]
var main: Node
var f := 0
var cam: Camera3D
var views := []
var out := ""
var levels := [Scenery.THEMES.find("cocina") + 1, Scenery.THEMES.find("feria") + 1, Scenery.THEMES.find("encantada") + 1, Scenery.THEMES.find("fabrica") + 1]
var li := -1
var mark := 0
var vi := 0
var gigantes := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a == "sin_gigantes":
			gigantes = false
		if a.begins_with("niveles="):
			levels = []
			for p in a.substr(8).split(","):
				levels.append(int(p))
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
	if li == 0 and gigantes:
		for i in 4:
			var rig: Dictionary = GigantesTanda6.rig(["tostadora", "payaso_feria", "calabaza", "grua"][i])
			var n: Node3D = rig["root"]
			main.add_child(n)
			n.position = Vector3(0.0, 0.0, -60.0 - i * 40.0)
			n.scale = Vector3.ONE * 3.2
			n.rotation.y = 0.3
			(rig["jaw"] as Node3D).rotation.x = 0.35
			for a in rig["arms"]:
				(a as Node3D).rotation.x = -1.2
		for i in 4:
			views.append([Vector3(0.6, 4.2, -50.0 - i * 40.0), Vector3(0, 2.4, -60 - i * 40.0), "gigante%d" % i])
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
