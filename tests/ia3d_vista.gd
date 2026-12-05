extends SceneTree
## Vista rápida de un modelo .glb desde 4 ángulos. Uso: -s tests/ia3d_vista.gd -- glb=res://... out=DIR
var glb := "res://modelos_ia/conejo_jefe.glb"
var out := "/tmp/vista"
var f := 0
var cam: Camera3D
var piv: Node3D

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("glb="): glb = a.substr(4)
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#8FD3FF")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.85)
	e.ambient_light_energy = 0.6
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	piv = Node3D.new()
	root.add_child(piv)
	var m: Node3D = (load(glb) as PackedScene).instantiate()
	piv.add_child(m)
	cam = Camera3D.new()
	cam.position = Vector3(0, 0.15, 2.1)
	cam.fov = 35
	root.add_child(cam)

func _process(_d: float) -> bool:
	f += 1
	var k := int(f / 10)
	if f % 10 == 0 and k >= 1 and k <= 4:
		root.get_texture().get_image().save_png("%s/vista_%d.png" % [out, k])
	piv.rotation_degrees.y = [0, 0, 45, 90, 180, 180][min(k, 5)]
	return f > 50
