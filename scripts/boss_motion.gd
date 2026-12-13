extends RefCounted
## Codos y rodillas de los jefes 3D. Las hordas conservan los sprites ligeros.
static var _limbs: Dictionary = {}

static func prepare(parts: Dictionary, kind: String) -> void:
	parts.character = kind
	parts.stage = 0
	parts.kick_age = 1.0
	parts.kick_side = 1.0
	if parts.has("ia") and not parts.has("couture"):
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
		var lower := 14 + side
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
	var finish := material_for(kind)
	mat.set_shader_parameter("finish", finish)
	mat.set_shader_parameter("scar_offset", scar_offset(kind))
	mat.set_shader_parameter("duck", kind == "pato")
	mat.set_shader_parameter("colossal", parts.has("ia_titan"))
	body.material_override = mat
	parts["couture"] = 0
	parts["kick_age"] = 1.0
	parts["kick_side"] = 1.0

static func wear(parts: Dictionary, ratio: float) -> void:
	var stage := int(ratio <= 0.75) + int(ratio <= 0.50) + int(ratio <= 0.25)
	if stage <= int(parts.stage):
		return
	parts.stage = stage
	if not parts.has("couture"):
		for mi: MeshInstance3D in parts.get("meshes", []):
			mi.set_instance_shader_parameter("damage",float(stage))
		return
	if stage > parts["couture"]: # El descanso recupera vida, pero no cose la tela.
		parts["couture"] = stage
		var body: MeshInstance3D = parts["meshes"][0]
		body.set_instance_shader_parameter("damage", float(stage))
		if parts.has("enamel"):
			parts["enamel"].set_instance_shader_parameter("damage", float(stage))

## El retroceso no se reinicia con cada bala de una ráfaga.
static func recoil(parts: Dictionary, b: Dictionary, delta: float) -> Vector3:
	if not parts.has("kick_age"):
		return Vector3.ZERO
	var big := parts.has("ia_titan")
	var age := float(parts["kick_age"]) + delta / (0.63 if big else 0.38)
	if age >= 1.0 and (b["flash"] >= 0.95 or parts.has("impact")) and not b["dead"]:
		age = 0.0
		parts.kick_side = parts.get("impact_side",-float(parts.kick_side))
		parts.power = parts.get("impact",1.0)
		parts.high_hit = parts.get("impact_high",true)
	parts.erase("impact")
	parts.erase("impact_side")
	parts.erase("impact_high")
	parts["kick_age"] = age
	if age >= 1.0:
		return Vector3.ZERO
	var pulse := sin(age * TAU) * (1.0 - age) * (0.78 if big else 1.0)
	var side: float = parts["kick_side"]
	return Vector3(-0.23, side * 0.19, side * 0.13) * pulse * float(parts.get("power",1.0))

## El relevo sigue jugando a velocidad normal. El último KO se alarga hasta
## justo antes del panel de victoria. Tween ligado al nodo de esta partida.
static func knockout(parts: Dictionary, final_hit: bool, on_land := Callable()) -> void:
	var node: Node3D = parts["root"]
	var kind: String = parts.character
	var sk: Skeleton3D = parts.get("skel")
	var style: Vector3 = CHARACTER.get(kind,Vector3(2,.05,.08))
	var rigid := material_for(kind) in [1,2]
	var duck := kind in ["pato","patito"]
	wear(parts, 0.0)
	var start := node.rotation
	var pose: Array[Quaternion] = []
	if sk:
		for i in [1,2,5,6,13,11,12,3,4]:
			pose.append(sk.get_bone_pose_rotation(i))
	var duration := 1.32 if final_hit else .62
	var tween := node.create_tween().set_ignore_time_scale(true)
	var direction := 1.0 if duck or kind in ["conejo","marioneta","robot","payaso","duende","loro","pirata"] else -1.0
	var roll := direction * (.96 if duck else .16+style.y*3.0)
	var fall := func(u: float) -> void:
		var snap := smoothstep(.0,.21,u)
		var drop := clampf((u-.22)/.63,0,1)
		drop = drop*drop
		var swing := sin(PI*drop)
		var bounce := sin(PI*smoothstep(.85,1.0,u))
		var pitch := -.14*snap - ( .65 if duck else 1.13 )*drop + (.045 if rigid else .12)*bounce
		node.rotation = start + Vector3(pitch, style.z*2.7*swing,roll*(drop-.12*bounce))
		if parts.has("sprite"):
			# Los atlas miran a cámara incluso tumbados. Abatir el plano en su eje.
			if drop > 0.0:
				parts.sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			parts.sprite.rotation.z = direction*.45*drop
			parts.sprite.scale.y = 1.0-.33*drop+.07*bounce
			return
		var neck := Vector3(-.38*snap+.68*drop-.17*bounce,direction*.26*swing,-.18*snap)
		if not sk:
			parts.neck.rotation = neck
			for i in mini(2,parts.arms.size()):
				parts.arms[i].rotation = Vector3(-.45-swing,0,(2*i-1)*(.44+.6*swing))
				bend(parts,1,i,.11+.51*swing)
			return
		sk.set_bone_pose_rotation(1,pose[0]*Quaternion.from_euler(neck))
		sk.set_bone_pose_rotation(2,pose[1].slerp(Quaternion(Vector3.RIGHT,.22),snap))
		sk.set_bone_pose_rotation(13,pose[4]*Quaternion.from_euler(Vector3(.26*swing-.13*bounce,roll*.25*swing,0)))
		for i in 2:
			var side := 2.0*i-1.0
			var flap := sin(u*TAU*2.5)*swing*.42 if duck else 0.0
			var arm := Vector3(-.5-swing+flap,0,side*(.5+swing*.52))
			sk.set_bone_pose_rotation(5+i,pose[2+i].slerp(Quaternion.from_euler(arm),snap))
			sk.set_bone_pose_rotation(11+i,pose[5+i].slerp(Quaternion(Vector3.RIGHT,.48+.24*side),swing))
			sk.set_bone_pose_rotation(3+i,pose[7+i]*Quaternion(Vector3.RIGHT,.29*swing-.44*bounce))
	tween.tween_method(fall,0.0,.85,duration*.85)
	if on_land.is_valid():
		tween.tween_callback(on_land)
	tween.tween_method(fall,.85,1.0,duration*.15)
	tween.tween_callback(node.queue_free)

# Ritmo, inclinación lateral y giro de hombros. Todas las fases usan segundos
# de juego, sin números aleatorios que puedan alterar la secuencia de ataques.
const CHARACTER := {
	"oso": Vector3(2.35, .074, .146), "pato": Vector3(3.6, .13, .065),
	"conejo": Vector3(4.5, .05, .09), "muneca": Vector3(1.7, .095, .052),
	"mono_platillos": Vector3(4.1, .10, .135), "payaso": Vector3(3.3, .138, .128),
	"robot": Vector3(1.65, .018, .096), "ventrilocuo": Vector3(2.8, .036, .064),
	"cascanueces": Vector3(2.0, .026, .085), "cascanueces_engranajes": Vector3(2.7, .032, .115),
	"patito": Vector3(3.2,.09,.08), "pasta": Vector3(2.5,.075,.05), "vater": Vector3(1.4,.015,.02),
	"huevo": Vector3(2.8,.098,.03), "zanahoria": Vector3(3.5,.062,.07), "jengibre": Vector3(3.9,.070,.06),
	"muneco_nieve": Vector3(1.6,.062,.045), "reno": Vector3(3.4,.052,.09), "duende": Vector3(4.4,.080,.11),
	"obrero": Vector3(2.1,.035,.092), "radiocontrol": Vector3(5.2,.012,.02), "oficinista": Vector3(2.8,.026,.067),
	"hojalata": Vector3(2.2,.022,.09), "camarera": Vector3(3.1,.047,.05), "doctor": Vector3(2.4,.035,.068),
	"enfermera": Vector3(2.9,.044,.058), "bibliotecaria": Vector3(1.8,.024,.044), "marioneta": Vector3(3.0,.102,.115),
	"arenoso": Vector3(1.5,.049,.075), "explorador": Vector3(2.5,.034,.105), "gnomo": Vector3(3.2,.068,.07),
	"unicornio": Vector3(2.9,.047,.065), "dino_felpa": Vector3(2.1,.064,.11), "banista": Vector3(2.4,.072,.062),
	"buzo": Vector3(1.5,.041,.045), "juguete_roto": Vector3(3.7,.11,.08), "cria_dino": Vector3(4.0,.084,.093),
	"algodon": Vector3(1.3,.12,.08), "resorte": Vector3(5.0,.092,.084), "acomodador": Vector3(2.7,.051,.056),
	"oveja": Vector3(2.0,.085,.044), "fantasma": Vector3(1.2,.108,.103), "murcielago": Vector3(4.9,.082,.127),
	"astronauta": Vector3(1.45,.026,.04), "esqueleto": Vector3(3.65,.054,.106), "caballito": Vector3(2.7,.069,.083),
	"momiita": Vector3(1.9,.065,.036), "pirata": Vector3(2.2,.079,.12), "loro": Vector3(4.6,.099,.12),
	"esquiador": Vector3(3.4,.123,.096), "minero": Vector3(2.35,.04,.083), "rex": Vector3(1.4,.04,.08)
}

static func _add(sk: Skeleton3D, i: int, v: Vector3) -> void:
	sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion.from_euler(v))

static func expression(p: Dictionary, b: Dictionary, phase: float, stride: float, t: float, delta: float) -> void:
	var kind: String = p.character
	var style: Vector3 = CHARACTER.get(kind, Vector3(2,.05,.08))
	var tired := smoothstep(.0,.32, .33 - float(b.hp)/maxf(float(b.max),1.0))
	var beat := t * style.x
	var breath := sin(beat) + .28*sin(beat*1.65)
	var shift := style.y * (sin(beat*.68) + .36*sin(beat*1.13)) * (1.0-.65*stride)
	var hit := recoil(p,b,delta)
	var lean := hit * (1.0 if p.get("high_hit",false) else .58)
	if p.has("sprite"):
		var sp: Sprite3D = p.sprite
		var cue := float(b.get("release_time",0.0))
		var load := smoothstep(.0,.32,cue)*(1.0-smoothstep(.35,.48,cue))
		var snap := smoothstep(.35,.48,cue)*(1.0-smoothstep(.48,.73,cue))
		var bob := .0
		match kind:
			"resorte": bob = .081*sin(beat)-.21*load+.15*snap
			"marioneta": bob = .034*tanh(4.0*sin(beat))+.08*load
			"hojalata": bob = -.054*load+.05*snap
			"radiocontrol": bob = .015*sin(beat*2.0)-.055*load
			"jengibre": bob = -.084*load+.059*snap
			"caballito": bob = .034*cos(beat)+.07*load
			"reno": bob = -.06*load+.079*snap
			"unicornio": bob = .041*sin(beat)+.096*snap
			"dino_felpa": bob = .058*load-.068*snap
		sp.scale.y += bob
		sp.rotation.z = shift*.55 + hit.z
		sp.scale.y *= 1.0 + .022*breath - .07*tired
		sp.modulate *= Color(1.0,1.0-.06*p.stage,1.0-.095*p.stage)
		return
	var hip: Node3D = p.hip
	if not p.has("skel"):
		# Quitar el acento en la siguiente llamada antes de evaluar la pose local.
		var neck: Node3D = p.neck
		p.rest_accent = [hip.rotation,neck.rotation]
		hip.rotation += Vector3(.075*tired + hit.x*.31, style.z*.45*sin(beat-.4), shift*.54+hit.z*.45)
		neck.rotation += Vector3(.035*breath+.08*tired, -.55*shift, -shift) + lean
		return
	var sk: Skeleton3D = p.skel
	var cast := float(b.get("ball_time",-1.0))
	var wind := smoothstep(.39,.84,cast)*(1.0-smoothstep(.86,1.03,cast))
	var send := smoothstep(.86,1.03,cast)*(1.0-smoothstep(1.06,1.42,cast))
	var guard := 1.0 - maxf(wind,send)
	if float(b.get("ey_t",-1)) >= 0 or float(b.get("ey_f",0)) > 0: guard = 0.0
	var twist := style.z*(sin(phase-.73)*stride + .54*sin(beat-.55)) + .29*wind-.30*send
	var tilt := shift + .055*stride*sin(phase-.9)
	var nod := .033*breath + tired*.14 + hit.x*.48
	match kind:
		"robot","cascanueces","cascanueces_engranajes":
			twist = tanh(twist*18.0)*style.z
			nod *= .38
		"pato":
			var puff := (1.0-smoothstep(.08,.39,float(b.get("throw_cd",1)))) if b.get("alt",false) else 0.0
			nod += -.14*puff + .18*float(b.get("lunge",0))
			_add(sk,2,Vector3(.34*puff+.52*float(b.get("lunge",0)),0,0))
		"muneca","ventrilocuo":
			_add(sk,1,Vector3(0,.085*tanh(4.0*sin(beat*.64)),.14*sin(beat*.56)))
		"conejo": nod += .065*absf(sin(beat))
		"payaso": tilt += .09*sin(beat*.57)
		"mono_platillos": twist += .10*sin(beat*1.5)
	hip.position.x += .45*shift - .046*wind + .039*send + hit.z*.16
	hip.rotation.z -= tilt*.42
	sk.set_bone_pose_rotation(13,Quaternion.from_euler(Vector3(nod,twist+hit.y*.43,tilt+hit.z*.4)))
	_add(sk,1,Vector3(-.6*nod+.047*sin(beat-.92),-.65*twist,-.76*tilt)+lean)
	_add(sk,2,Vector3(absf(hit.x)*.6 + tired*(.08+.07*sin(beat*1.72)),0,0))
	if kind=="oso":
		var blink := 1.0-smoothstep(.018,.104,absf(fmod(t+1.15,3.17)-1.58))
		sk.set_bone_pose_scale(18,Vector3(1,1.0-.86*maxf(blink,absf(hit.x)*2.1),1))
	for i in 2:
		var side := 2.0*i-1.0
		var lag := sin(beat-.8+i*.55)
		var recoil_arm := hit.x * (1.15 if side*hit.y>0 else .24)
		var lift := .09*lag*guard + recoil_arm
		if kind=="pato": lift += .28*sin(beat*1.6+i*.5)
		_add(sk,5+i,Vector3(lift+.13*tired,side*twist*.18,side*(.06*lag+.18*tired)))
		var flex := -.09*(1.0+lag)*guard if kind in ["oso","conejo","mono_platillos"] else .0
		_add(sk,9+i,Vector3(flex,side*flex*.5,0))
		sk.set_bone_pose_rotation(14+i,Quaternion.from_euler(Vector3(.11*lag+.26*send,0,side*(.12*wind-.11*tired))))
		var ankle := -.76*(sk.get_bone_pose_rotation(7+i).get_euler().x+sk.get_bone_pose_rotation(11+i).get_euler().x+hip.rotation.x)
		sk.set_bone_pose_rotation(16+i,Quaternion.from_euler(Vector3(ankle,0,-hip.rotation.z)))
		if p.ears:
			_add(sk,3+i,Vector3(.11*lag+hit.x,0,-side*(.22*tired+.07*lag+.12*send)))

# 0 textil, 1 madera, 2 chapa, 3 esmalte o plástico.
static func material_for(kind: String) -> int:
	match kind:
		"cascanueces","cascanueces_engranajes","ventrilocuo","marioneta","caballito": return 1
		"robot","hojalata","radiocontrol","juguete_roto": return 2
		"muneca","payaso","rex","vater","patito","huevo","esqueleto","pasta","resorte": return 3
	return 0

static func scar_offset(kind: String) -> Vector2:
	match kind:
		"conejo": return Vector2(.085,-.075)
		"mono_platillos": return Vector2(.105,.025)
		"muneca": return Vector2(.12,-.025)
		"robot": return Vector2(-.045,-.045)
		"cascanueces": return Vector2(.135,.055)
		"cascanueces_engranajes": return Vector2(.048,-.04)
		"ventrilocuo": return Vector2(.088,.064)
		"payaso": return Vector2(-.026,.018)
	return Vector2.ZERO

static func debris(kind: String) -> Color:
	match material_for(kind):
		1: return Color("#C79059")
		2: return Color("#85ABB4")
		3: return Color("#EDD1B1")
	return MeshKit.STUFFING
