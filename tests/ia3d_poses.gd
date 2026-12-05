extends SceneTree
## Posturas extremas del conejo con huesos (experimento IA) para revisar cómo se dobla la piel.
var f := 0
var rig: Dictionary
var piv: Node3D
const POSES := [
	["reposo", {}],
	["boca", {2: Vector3(0.28, 0, 0)}],
	["orejas", {3: Vector3(-0.3, 0, 0.45), 4: Vector3(-0.3, 0, -0.45)}],
	["patas_arriba", {5: Vector3(-0.75, 0, 0.2), 6: Vector3(-0.75, 0, -0.2)}],
	["cabeza", {1: Vector3(0.25, 0.35, 0.1), 2: Vector3(0.3, 0, 0)}],
	["zarpazo", {5: Vector3(-0.75, -0.2, -0.3), 6: Vector3(-0.75, -0.2, -0.3), 1: Vector3(-0.15, 0, -0.1)}],
]
func _initialize() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#8FD3FF")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.9)
	e.ambient_light_energy = 0.7
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	root.add_child(sun)
	rig = MeshKit.ia_bunny_rig()
	piv = rig["root"]
	root.add_child(piv)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.5, 2.0)
	cam.fov = 35
	root.add_child(cam)
	cam.look_at.call_deferred(Vector3(0, 0.4, 0))

func _process(_d: float) -> bool:
	f += 1
	var k := int(f / 8)
	if k < POSES.size() * 2:
		var sk: Skeleton3D = rig["skel"]
		sk.reset_bone_poses()
		var pz: Dictionary = POSES[k / 2][1]
		for bi in pz:
			sk.set_bone_pose_rotation(bi, Quaternion.from_euler(pz[bi]))
		piv.rotation_degrees.y = 0.0 if k % 2 == 0 else 40.0
		if f % 8 == 7:
			root.get_texture().get_image().save_png("/tmp/poses/%02d_%s_%d.png" % [k, POSES[k / 2][0], k % 2])
		return false
	return true
