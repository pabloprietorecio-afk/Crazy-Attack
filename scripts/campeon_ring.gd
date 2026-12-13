extends SubViewport
## Figura de cinco unidades de altura. Las botas se quedan en la lona al esquivar.
var torso := Node3D.new()
var head := Node3D.new()
var limbs: Array[Dictionary] = []
var bruises: Array[MeshInstance3D] = []
var sphere := SphereMesh.new()
var materials := {}

func _mat(hex: String, plush := false, shine := 0.6) -> StandardMaterial3D:
	var id := hex + str(plush) + str(shine)
	if materials.has(id):
		return materials[id]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = shine
	if plush:
		m.albedo_texture = preload("res://assets/tex/pelo.png")
		m.normal_enabled = true
		m.normal_texture = preload("res://assets/tex/pelo_n.png")
		m.normal_scale = 0.76
		m.uv1_scale = Vector3(3, 2, 1)
		m.rim_enabled = true
		m.rim = 0.55
		m.rim_tint = 0.64
		m.roughness = 0.95
	if hex == "#ffc25b":
		m.metallic = 0.55
	materials[id] = m
	return m

func _oval(parent: Node, pos: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = sphere
	part.material_override = mat
	parent.add_child(part)
	part.position = pos
	part.scale = radii
	return part

func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	size = Vector2i(640, 640)
	msaa_3d = Viewport.MSAA_2X
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 14
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.6
	cam.position = Vector3(0, 2.65, 10)
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("#eed9ce")
	cam.environment.ambient_light_energy = 0.56
	for angle in [Vector3(-36,-32,0), Vector3(-23,143,0)]:
		var light := DirectionalLight3D.new()
		add_child(light)
		light.rotation_degrees = angle
		light.light_energy = 1.14 if angle.y < 0 else 1.8
		light.light_color = Color("#ffecd5") if angle.y < 0 else Color("#ffbd71")
	add_child(torso)
	torso.add_child(head)
	var fur := _mat("#c2783e", true)
	var cream := _mat("#ffd599", true)
	var ink := _mat("#301a1b")
	var gold := _mat("#ffc25b", false, 0.31)
	var leather := _mat("#602f24", false, 0.38)
	var satin := _mat("#08614e", false, 0.32)
	satin.albedo_texture = preload("res://assets/tex/terciopelo.png")
	satin.uv1_scale = Vector3(3,2,1)
	_oval(torso, Vector3(0,0.93,0), Vector3(0.95,1.22,0.74), fur)
	_oval(torso, Vector3(0,0.10,0), Vector3(1.02,0.56,0.79), satin)
	_oval(torso, Vector3(0,0.47,0), Vector3(1.0,0.19,0.85), gold)
	_oval(torso, Vector3(0,0.47,0.85), Vector3(0.26,0.17,0.055), leather)
	_oval(torso, Vector3(0,0.47,0.91), Vector3(0.13,0.13,0.035), gold)
	_oval(head, Vector3.ZERO, Vector3(1.22,1.06,0.94), fur)
	_oval(head, Vector3(0,-0.36,0.84), Vector3(0.57,0.39,0.34), cream)
	_oval(head, Vector3(0,-0.25,1.16), Vector3(0.21,0.14,0.095), _mat("#432623", false, 0.29))
	_oval(head, Vector3(0,-0.42,1.17), Vector3(0.018,0.13,0.016), ink)
	for stitch in 6:
		var height := 0.76 + stitch * 0.135
		var depth := 0.74*sqrt(1.0-pow((height-0.93)/1.22,2))
		var knot := _oval(torso,Vector3(0,height,depth),Vector3(0.058,0.014,0.017),cream)
		knot.rotation.z = 0.18 if stitch%2 else -0.18
	var patch := _oval(head,Vector3(0.90,-0.14,0.62),Vector3(0.20,0.13,0.045),cream)
	patch.rotation = Vector3(0.1,0.72,0.42)
	for i in 5:
		var y := 0.37 + i * 0.126
		var seam := _oval(head, Vector3(0,y,0.94*sqrt(1.0-pow(y/1.06,2))), Vector3(0.066,0.017,0.024), cream)
		seam.rotation.z = 0.22 * (-1 if i%2 else 1)
	for side in [-1.0,1.0]:
		var s: float = side
		_oval(head, Vector3(s*0.99,0.74,0), Vector3(0.48,0.48,0.29), fur)
		_oval(head, Vector3(s*0.99,0.74,0.19), Vector3(0.31,0.31,0.13), _mat("#884528",true))
		var eye := Node3D.new()
		head.add_child(eye)
		eye.position = Vector3(s*0.46,0.035,0.866)
		_oval(eye, Vector3.ZERO, Vector3(0.2,0.18,0.105), _mat("#fff3cd"))
		_oval(eye, Vector3(-s*0.03,0,0.086), Vector3(0.135,0.15,0.075), _mat("#351a0e",false,0.17))
		_oval(eye, Vector3(-0.04,0.058,0.156), Vector3.ONE*0.037, _mat("#ffffff"))
		var brow := _oval(head, Vector3(s*0.49,0.24,0.92), Vector3(0.31,0.081,0.078), ink)
		brow.rotation.z = s*0.39
		var smile := _oval(head, Vector3(s*0.116,-0.534,1.126), Vector3(0.136,0.022,0.035), ink)
		smile.rotation.z = s*0.23
		bruises.append(_oval(head, Vector3(s*0.74,-0.28,0.717), Vector3.ONE, _mat("#91424a",true)))
		var boot := Node3D.new()
		add_child(boot)
		boot.position = Vector3(s*0.99,0.27,s*0.24)
		boot.rotation.y = s*0.32
		_oval(boot, Vector3(0,-0.13,0.17), Vector3(0.49,0.14,0.68), ink)
		_oval(boot, Vector3(0,0,0.18), Vector3(0.48,0.25,0.67), leather)
		_oval(boot, Vector3(0,0.26,0), Vector3(0.44,0.44,0.47), leather)
		for lace in 3:
			var thread := _oval(boot, Vector3(0,0.24+lace*0.095,0.49-lace*0.013), Vector3(0.21,0.024,0.055), gold)
			thread.rotation.z = 0.21 if lace%2 else -0.21
		var glove := Node3D.new()
		add_child(glove)
		var red := _mat("#c32224",false,0.36).duplicate() as StandardMaterial3D
		red.normal_enabled = true
		red.normal_texture = preload("res://assets/tex/arpillera_n.png")
		red.normal_scale = 0.12
		red.uv1_scale = Vector3(4,3,1)
		red.emission_enabled = true
		red.emission = Color("#ff8514")
		_oval(glove, Vector3.ZERO, Vector3(0.51,0.54,0.51), red)
		_oval(glove, Vector3(-s*0.36,-0.16,0.12), Vector3(0.22,0.29,0.28), red)
		_oval(glove, Vector3(0,-0.44,0), Vector3(0.405,0.27,0.39), _mat("#86171c",false,0.4))
		_oval(glove, Vector3(0,-0.48,0), Vector3(0.422,0.07,0.4), gold)
		limbs.append({"side":s, "boot":boot, "glove":glove, "red":red, "eye":eye,
			"thigh":_oval(self,Vector3.ZERO,Vector3.ONE,satin),
			"hem":_oval(self,Vector3.ZERO,Vector3.ONE,gold),
			"leg":_oval(self,Vector3.ZERO,Vector3.ONE,fur),
			"upper":_oval(self,Vector3.ZERO,Vector3.ONE,fur),
			"lower":_oval(self,Vector3.ZERO,Vector3.ONE,fur)})
	bruises.append(_oval(head,Vector3(0,-0.64,1.045),Vector3.ONE,_mat("#8c4448",true)))

func _link(mesh: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var axis := b-a
	mesh.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())), (a+b)*0.5)
	mesh.scale = Vector3(radius,axis.length()*0.5+radius*0.58,radius)

func pose(time: float, hip: Vector2, neck: Vector2, face: Vector2, tilt: float,
		attacker: int, warning: float, reach: float, guard: float, flash: float, marks: Array) -> void:
	var breath := sin(time*3.1)
	var twist := (reach*0.54-warning*0.23) * (1 if attacker == 0 else -1)
	torso.position = Vector3(hip.x*0.01,1.86-hip.y*0.01,0)
	torso.rotation = Vector3(0.035*breath,twist,(hip.x-neck.x)*0.005)
	torso.scale.y = 1.0 + breath*0.016 + (hip.y-neck.y)*0.002
	head.global_position = Vector3(face.x*0.01,4.07-face.y*0.01,0.18+0.12*reach)
	head.global_rotation = Vector3(-0.04 + breath*0.024,-face.x*0.002,-tilt)
	for i in 3:
		bruises[i].visible = marks[i] > 0
		bruises[i].scale = Vector3(0.14,0.08,0.055) * (1.0 + mini(4,marks[i])*0.16)
	for i in 2:
		var limb := limbs[i]
		var s: float = limb.side
		var ankle: Vector3 = limb.boot.position + Vector3(0,0.32,0)
		var thigh := torso.position + Vector3(s*0.45,0.14,0)
		var knee := ankle.lerp(thigh,0.38) + Vector3(s*0.19,0,0.18+maxf(0,hip.y)*0.012)
		_link(limb.thigh,thigh,knee,0.54)
		_link(limb.leg,knee,ankle,0.41)
		_link(limb.hem,knee.lerp(thigh,0.13),knee.lerp(thigh,0.17),0.51)
		limb.hem.scale.y = 0.075
		limb.eye.scale.y = 1.0-0.94*pow(maxf(0,cos(time*2.15+1.5)),180)
		var ext := reach if i == attacker else 0.0
		var load_up := warning if i == attacker else 0.0
		var shoulder := torso.to_global(Vector3(s*0.71,1.38,0))
		var hand := shoulder + Vector3(s*0.16,0.22+0.055*sin(time*5.2+s),1.2)
		hand += Vector3(s*0.18*load_up,guard*0.35-load_up*0.19,-load_up*0.34)
		hand = hand.lerp(Vector3(s*0.12,3.54,2.52),ext)
		var elbow := shoulder.lerp(hand,0.53) + Vector3(s*0.44,-0.68,0)*(1.0-ext*0.78)
		_link(limb.upper,shoulder,elbow,0.38)
		_link(limb.lower,elbow,hand,0.34)
		limb.glove.position = hand
		limb.glove.rotation = Vector3(ext*1.1,-s*0.17,s*(0.37+0.3*ext))
		limb.glove.scale = Vector3.ONE*(1.0+ext*1.27)
		limb.red.emission_energy_multiplier = flash*1.9 if i == attacker else 0.0
