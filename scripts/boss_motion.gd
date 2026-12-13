extends RefCounted
## Codos y rodillas de los jefes 3D. Las hordas conservan los sprites ligeros.
static var _limbs: Dictionary = {}

static func prepare(parts: Dictionary, kind: String) -> void:
	if parts.has("ia") and kind in ["oso", "pato"] and not parts.has("couture"):
		_fabric(parts, kind)
	if parts.has("ia") or parts.has("sprite") or parts.has("boss_joints"):
		return
	if not parts.has("arms") or not parts.has("legs"):
		return
	var elbows: Array = []
	var knees: Array = []
	for group in ["arms", "legs"]:
		var joints: Array = elbows if group == "arms" else knees
		for limb: Node3D in parts[group]:
			# No inventar piernas humanas a un fantasma, ala o base rígida.
			if (group == "legs" and kind in ["fantasma", "vater", "murcielago", "algodon"]) or (group == "arms" and kind in ["murcielago", "fantasma", "vater"]):
				joints.append(null)
				continue
			joints.append(_joint(limb))
	parts["boss_joints"] = [elbows, knees]
	parts["hip_rest"] = (parts["hip"] as Node3D).position
	var leg_rest: Array = []
	for leg: Node3D in parts["legs"]:
		leg_rest.append(leg.position)
	parts["leg_rest"] = leg_rest
	if kind == "patito":
		# La salida está entre las dos valvas, en la punta del pico superior.
		var mouth := Node3D.new()
		mouth.name = "SalidaPico"
		mouth.position = Vector3(0.0, 0.045, 0.365)
		(parts["neck"] as Node3D).add_child(mouth)
		parts["mouth"] = mouth

static func _joint(limb: Node3D) -> Skeleton3D:
	var mi: MeshInstance3D
	for child in limb.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			mi = child as MeshInstance3D
			break
	if mi == null:
		return null
	var source: Mesh = mi.mesh
	var bounds := source.get_aabb()
	var length := -bounds.position.y
	if length < 0.11:
		return null
	var key := source.get_instance_id()
	if not _limbs.has(key):
		var pivot := Vector3(0.0, -length * 0.50, 0.0)
		var skin_mesh := ArrayMesh.new()
		var samples: Dictionary = {}
		for si in source.get_surface_count():
			var arr: Array = source.surface_get_arrays(si)
			var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			bones.resize(vertices.size() * 4)
			weights.resize(vertices.size() * 4)
			for i in vertices.size():
				var blend := smoothstep(length * 0.36, length * 0.64, -vertices[i].y)
				bones[i * 4] = 0
				bones[i * 4 + 1] = 1
				weights[i * 4] = 1.0 - blend
				weights[i * 4 + 1] = blend
				var v: Vector3 = vertices[i]
				if v.y < bounds.position.y + length * 0.15:
					var cell := Vector2i(floori(v.x / (length * 0.12)), floori(v.z / (length * 0.12)))
					if not samples.has(cell) or v.y < (samples[cell] as Vector3).y:
						samples[cell] = v
			arr[Mesh.ARRAY_BONES] = bones
			arr[Mesh.ARRAY_WEIGHTS] = weights
			skin_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			skin_mesh.surface_set_material(si, source.surface_get_material(si))
		# Limitar la caché: las hordas nunca usan estos esqueletos y sólo hay
		# hasta tres jefes simultáneos. Los nodos vivos conservan su propia malla.
		if _limbs.size() >= 48:
			_limbs.erase(_limbs.keys()[0])
		_limbs[key] = {"mesh": skin_mesh, "pivot": pivot, "source": source, "sole": samples.values()}
	var data: Dictionary = _limbs[key]
	var sk := Skeleton3D.new()
	sk.name = "Articulacion"
	sk.transform = mi.transform
	limb.add_child(sk)
	sk.add_bone("proximal")
	sk.add_bone("distal")
	sk.set_bone_parent(1, 0)
	sk.set_bone_rest(0, Transform3D.IDENTITY)
	sk.set_bone_rest(1, Transform3D(Basis.IDENTITY, data["pivot"]))
	sk.reset_bone_poses()
	limb.remove_child(mi)
	sk.add_child(mi)
	mi.transform = Transform3D.IDENTITY
	mi.mesh = data["mesh"]
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	mi.extra_cull_margin = maxf(mi.extra_cull_margin, length)
	sk.set_meta("sole", data["sole"])
	return sk

static func bend(parts: Dictionary, group: int, side: int, angle: float) -> void:
	if parts.has("skel"):
		var sk: Skeleton3D = parts["skel"]
		var bone := 9 + group * 2 + side
		if bone < sk.get_bone_count():
			sk.set_bone_pose_rotation(bone, Quaternion.from_euler(Vector3(angle, 0, 0)))
	elif parts.has("boss_joints"):
		var joints: Array = parts["boss_joints"][group]
		if side < joints.size() and is_instance_valid(joints[side]):
			var sk: Skeleton3D = joints[side]
			sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(angle, 0, 0)))

## Un punto en la mano definido en coordenadas del hombro sigue el antebrazo.
static func hand(parts: Dictionary, side: int, offset: Vector3) -> Vector3:
	if parts.has("skel"):
		var sk: Skeleton3D = parts["skel"]
		var upper := 5 + side
		var lower := 9 + side
		if lower < sk.get_bone_count():
			var rest := sk.get_bone_global_rest(upper) * offset
			var local := sk.get_bone_global_rest(lower).affine_inverse() * rest
			return sk.to_global(sk.get_bone_global_pose(lower) * local)
		return sk.to_global(sk.get_bone_global_pose(upper) * offset)
	var limb: Node3D = parts["arms"][side]
	if parts.has("boss_joints"):
		var sk: Skeleton3D = parts["boss_joints"][0][side]
		if is_instance_valid(sk):
			var rest := sk.transform.affine_inverse() * offset
			var local := sk.get_bone_global_rest(1).affine_inverse() * rest
			return sk.to_global(sk.get_bone_global_pose(1) * local)
	return limb.to_global(offset)

static func animate(parts: Dictionary, b: Dictionary, phase: float, stride: float, time: float) -> void:
	var eat := float(b.get("eat", 0.0))
	var load := 0.0
	var strike := 0.0
	var swipe := float(b.get("sw_t", -1.0))
	if swipe >= 0.0:
		var wind := maxf(float(b.get("sw_wind", 0.8)), 0.1)
		load = smoothstep(0.0, wind, swipe) * (1.0 - smoothstep(wind, wind + 0.22, swipe))
		strike = smoothstep(wind, wind + 0.16, swipe) * (1.0 - smoothstep(wind + 0.16, wind + 0.55, swipe))
	var charge := float(b.get("ch_t", -1.0))
	if charge >= 0.0:
		var wind := maxf(float(b.get("ch_wind", 0.8)), 0.1)
		load = maxf(load, smoothstep(0.0, wind, charge) * (1.0 - smoothstep(wind, wind + 0.18, charge)))
	var delivery := float(b.get("ball_time", -1.0))
	if delivery >= 0.0:
		load = maxf(load, smoothstep(0.0, 0.75, delivery) * (1.0 - smoothstep(0.88, 1.04, delivery)))
		strike = maxf(strike, smoothstep(0.88, 1.04, delivery) * (1.0 - smoothstep(1.04, 1.4, delivery)))
	var jump := 0.0
	if b.has("leap"):
		var leap_t := float(b["leap"]["t"])
		jump = sin(clampf((leap_t - 0.35) / 1.0, 0.0, 1.0) * PI)
	elif b.get("tstate", "") == "enter":
		jump = sin(clampf(float(b.get("leap_t", 0.0)) / 1.1, 0.0, 1.0) * PI)
	for i in 2:
		var a := phase + PI * i
		var swing := maxf(-sin(a), 0.0) * stride
		var elbow := -0.10 - 0.35 * (0.5 + 0.5 * sin(a - 0.7)) * stride
		elbow -= 0.37 * load + 0.20 * jump
		elbow -= 0.30 * eat * (0.5 + 0.5 * sin(time * 6.0 + PI * i))
		elbow = lerpf(elbow, -0.10, strike)
		if b.get("look", "") == "patito":
			elbow *= 0.60
		if i == 0 and (float(b.get("ey_t", -1.0)) >= 0.0 or float(b.get("ey_f", 0.0)) > 0.0):
			elbow = -0.04
		bend(parts, 0, i, elbow)
		bend(parts, 1, i, 0.06 + 0.48 * swing + 0.24 * load + 0.50 * jump)

## Ajuste de apoyo de los pies de piezas en la lona. Durante la marcha se
## corrige la penetración, pero no se aplasta el pie que está en el aire.
static func ground(parts: Dictionary, stride: float) -> void:
	if not parts.has("boss_joints"):
		return
	var root: Node3D = parts["root"]
	var floor_y := root.global_position.y + 0.025
	for i in (parts["legs"] as Array).size():
		var sk: Skeleton3D = parts["boss_joints"][1][i]
		if not is_instance_valid(sk):
			continue
		var leg: Node3D = parts["legs"][i]
		var rest: Vector3 = parts["leg_rest"][i]
		leg.position = rest
		var skin := sk.global_transform * sk.get_bone_global_pose(1) * sk.get_bone_global_rest(1).affine_inverse()
		var lowest := INF
		for point: Vector3 in sk.get_meta("sole", []):
			lowest = minf(lowest, (skin * point).y)
		if lowest == INF:
			continue
		var shift := floor_y - lowest
		if shift < 0.0:
			shift *= 1.0 - stride
		var local_shift: Vector3 = (leg.get_parent() as Node3D).global_basis.inverse() * Vector3.UP * shift
		leg.position = rest + local_shift.limit_length(0.10)


## Pato: cabeza con retraso, cambio de apoyo y alas articuladas, no zarpazos de oso.
static func duck(parts: Dictionary, phase: float, stride: float, time: float, eat: float, gaze: float) -> void:
	var hip: Node3D = parts["hip"]
	var neck: Node3D = parts["neck"]
	var jaw: Node3D = parts["jaw"]
	hip.position = Vector3(sin(phase) * 0.018 * stride, 0.26 + 0.025 * absf(sin(phase)) * stride + sin(time * 2.0) * 0.008, 0)
	hip.rotation = Vector3(0.04 + eat * 0.08, sin(phase) * 0.045 * stride, sin(phase) * 0.12 * stride)
	neck.rotation = Vector3(0.05 + sin(phase - 0.5) * 0.06 * stride + eat * 0.12 * sin(time * 7.0), clampf(gaze, -0.25, 0.25), -sin(phase - 0.4) * 0.09 * stride)
	jaw.rotation.x = 0.035 + eat * (0.22 + 0.18 * sin(time * 8.0))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg: Node3D = parts["legs"][i]
		var wing: Node3D = parts["arms"][i]
		leg.rotation = Vector3(sin(phase + PI * i) * 0.48 * stride, 0, side * 0.025)
		wing.rotation = Vector3(0.10 * sin(phase + PI * i) * stride, 0, side * (0.22 + 0.20 * stride * (0.5 + 0.5 * sin(phase - 0.5 + PI * i)) + 0.025 * sin(time * 2.8 + i)))

static func duck_release(parts: Dictionary, load: float, elapsed: float) -> void:
	# La boca llega abierta ANTES del instante 0.48, no después del disparo.
	var open := smoothstep(0.23, 0.43, elapsed) * (1.0 - smoothstep(0.52, 0.73, elapsed))
	var hip: Node3D = parts["hip"]
	var neck: Node3D = parts["neck"]
	var jaw: Node3D = parts["jaw"]
	hip.rotation.x += -0.10 * load + 0.11 * open
	neck.rotation.x += -0.15 * load + 0.08 * open
	jaw.rotation.x = lerpf(0.035, 0.72, open)
	for i in 2:
		var wing: Node3D = parts["arms"][i]
		wing.rotation.z += (-1.0 if i == 0 else 1.0) * 0.25 * load
		bend(parts, 0, i, -0.12 - load * 0.22)
		bend(parts, 1, i, 0.08 + load * 0.12)

## El material original se comparte con otros personajes. Sólo se sustituye en este cuerpo.
static func _fabric(parts: Dictionary, kind: String) -> void:
	var body: MeshInstance3D = parts["meshes"][0]
	var base: ShaderMaterial = body.get_active_material(0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/jefe_tela.gdshader")
	for param in ["albedo_tex", "saturacion", "brillo", "propia"]:
		mat.set_shader_parameter(param, base.get_shader_parameter(param))
	mat.set_shader_parameter("tears", preload("res://assets/tex/descosidos.webp"))
	mat.set_shader_parameter("fibers", preload("res://assets/tex/arpillera.png") if kind == "pato" else preload("res://assets/tex/pelo.png"))
	mat.set_shader_parameter("duck", kind == "pato")
	mat.set_shader_parameter("colossal", parts.has("ia_titan"))
	body.material_override = mat
	parts["couture"] = 0
	parts["kick_age"] = 1.0
	parts["kick_side"] = 1.0

static func wear(parts: Dictionary, ratio: float) -> void:
	var stage := int(ratio <= 0.75) + int(ratio <= 0.50) + int(ratio <= 0.25)
	if stage > parts["couture"]: # El descanso recupera vida, pero no cose la tela.
		parts["couture"] = stage
		var body: MeshInstance3D = parts["meshes"][0]
		body.set_instance_shader_parameter("damage", float(stage))
		if parts.has("enamel"):
			parts["enamel"].set_instance_shader_parameter("damage", float(stage))

## El retroceso no se reinicia con cada bala de una ráfaga.
static func recoil(parts: Dictionary, b: Dictionary, delta: float) -> Vector3:
	if not parts.has("couture"):
		return Vector3.ZERO
	var big := parts.has("ia_titan")
	var age := float(parts["kick_age"]) + delta / (0.63 if big else 0.38)
	if age >= 1.0 and b["flash"] >= 0.95 and not b["dead"]:
		age = 0.0
		parts["kick_side"] *= -1.0
	parts["kick_age"] = age
	if age >= 1.0:
		return Vector3.ZERO
	var pulse := sin(age * TAU) * (1.0 - age) * (0.78 if big else 1.0)
	var side: float = parts["kick_side"]
	return Vector3(-0.23, side * 0.19, side * 0.13) * pulse

## El relevo sigue jugando a velocidad normal. El último KO se alarga hasta
## justo antes del panel de victoria. Tween ligado al nodo de esta partida.
static func knockout(parts: Dictionary, final_hit: bool) -> void:
	var node: Node3D = parts["root"]
	var sk: Skeleton3D = parts["skel"]
	var duck: bool = parts["ia"] == "pato"
	wear(parts, 0.0)
	var start := node.rotation
	var pose: Array[Quaternion] = []
	for i in [1, 2, 5, 6]:
		pose.append(sk.get_bone_pose_rotation(i))
	var tween := node.create_tween().set_ignore_time_scale(true)
	var fall := func(u: float) -> void:
		var snap := smoothstep(0.0, 0.24, u)
		var drop := smoothstep(0.26, 0.91, u)
		var swing := sin(PI * drop)
		var bounce := sin(PI * smoothstep(0.91, 1.0, u))
		var roll := (0.92 if duck else -0.22) * drop
		node.rotation = start + Vector3(-0.15*snap - (0.69 if duck else 1.04)*drop + 0.09*bounce, 0.17*swing, roll)
		var neck := Vector3(-0.42*snap + 0.74*drop, 0.26*swing, -0.18*snap)
		sk.set_bone_pose_rotation(1, pose[0] * Quaternion.from_euler(neck))
		sk.set_bone_pose_rotation(2, pose[1].slerp(Quaternion(Vector3.RIGHT, 0.22), snap))
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var flap := sin(u * TAU * 2.5) * swing * 0.42 if duck else 0.0
			var arm := Vector3(-0.5 - swing + flap, 0, side * (0.5 + swing * 0.52))
			sk.set_bone_pose_rotation(5+i, pose[2+i].slerp(Quaternion.from_euler(arm), snap))
	tween.tween_method(fall, 0.0, 1.0, 1.32 if final_hit else 0.62)
	tween.tween_callback(node.queue_free)
