extends SceneTree
## Lámina de los enemigos propios de cada rincón (scripts/locales.gd) para revisarlos de cerca:
## cada tipo de frente, de tres cuartos y andando, con la luz de la partida.
##   godot --path . --rendering-method mobile -s tools/toon/preview_locales.gd -- kinds=enfermera,doctor out=/tmp/x.png

var out_path: String = "/tmp/locales.png"
var kinds: Array = []
var wait: int = 8
var vp: SubViewport


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_path = a.substr(4)
		if a.begins_with("kinds="):
			kinds = a.substr(6).split(",")
	if kinds.is_empty():
		kinds = Locales.all().keys()
	MeshKit.seg_k = 1.5
	var w: int = 900 * kinds.size()
	vp = SubViewport.new()
	vp.size = Vector2i(w, 1100)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var host: Node = vp
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9FD6F2")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	host.add_child(we)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 30)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#C9D3D8")
	floor_mi.material_override = fm
	host.add_child(floor_mi)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	host.add_child(sun)
	for i in kinds.size():
		var k: String = kinds[i]
		for v in 3:
			var r: Dictionary = Locales.rig(k)
			var n: Node3D = r["root"]
			host.add_child(n)
			n.position = Vector3((i * 3 + v) * 1.15 - (kinds.size() * 3 - 1) * 0.575, 0, 0)
			n.rotation.y = [0.0, 0.6, -0.35][v]
			Locales.pose(r, k, "walk", [0.0, 0.3, 0.62][v])
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.transform = Transform3D.IDENTITY.looking_at(Vector3(0, 0.72, 0) - Vector3(0, 1.6, 4.2 + kinds.size() * 1.6)).translated(Vector3(0, 1.6, 4.2 + kinds.size() * 1.6))
	host.add_child(cam)
	cam.current = true


func _process(_d: float) -> bool:
	wait -= 1
	if wait == 0:
		var img: Image = vp.get_texture().get_image()
		img.save_png(out_path)
		quit()
	return false
