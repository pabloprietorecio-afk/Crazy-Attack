class_name Titan
extends RefCounted

const BossMotion := preload("res://scripts/boss_motion.gd")
## Titán del final de las misiones múltiplos de 5 (6 dic, Pablo: «algo gigantesco que acongoje
## al jugador mientras se acerca y todo tiembla bajo el paso ensordecedor del enemigo»; «cada 5
## misiones, el titán va cambiando»). Sustituye al cuadrilátero de jefes en esas misiones.
##
## 1. Llegada: la silueta cruza el fondo mientras el pelotón todavía marcha. Cada pisada retumba,
##    levanta polvo y revienta la regla a su paso. Al llegar al combate ruge y sale su nombre.
## 2. Pelea: puñetazo (oso) o pisotón (dinosaurio) que abre una grieta por media regla hasta el
##    pelotón: se marca en rojo y hay que pasarse a la otra mitad. El oso además arranca bloques y
##    los lanza (círculo rojo); el dinosaurio hace llover bloques del techo. Ruge al 66 % y al 33 %
##    (onda que tumba a unos cuantos) y cada pocos ataques da un paso adelante rompiendo más regla.
## 3. Derrota: cae de espaldas a cámara lenta y el golpe levanta todo el polvo del rincón.
##
## Ganchos en main.gd: setup_level, _step_squad, _step_boss, _update_camera, _kill_boss,
## _step_fire y _bot (pocos y pequeños, para no pisar el trabajo de los otros hilos).

## En Normal, reforzar tanto la vida base como la calculada según el pelotón.
const NORMAL_HP_MULTIPLIER := 1.20
const BLOCK_R := 2.2
const RAIN_R := 1.8
const CHUNK := 6.0           # trozos de regla que se rompen a su paso (metros)
const REVEAL_DISTANCE := 74.0 # tramo que aún le queda al pelotón cuando se ve la silueta
const START_BACK := 232.0    # metros más allá del final de la regla
const DISTANT_BACK := 104.0  # hasta dónde avanza con el pelotón todavía en marcha
const COMBAT_ADVANCE := 8.0

var m: Node
var kind: String
var info: Dictionary
var rig: Dictionary
var ia: bool = false
var node: Node3D
var S: float = 13.0
var b: Dictionary = {}
var phase: String = "wait"
var pt: float = 0.0          # tiempo en la fase
var it: float = 0.0          # tiempo desde que se ve la silueta
var ft: float = 0.0          # tiempo de pelea
var floor_y: float = -7.0
var root_z: float = 0.0
var stand_z: float = 0.0
# andar: pisadas plantadas en el suelo (el pie de apoyo no resbala)
var feet: Array = [0.0, 0.0]
var swing_leg: int = 0
var step_t: float = -1.0
var step_dur: float = 1.0
var step_d: float = 8.0
var step_z0: float = 0.0
var swing_from: float = 0.0
var broke_this_step: bool = false
# ataques
var att: Dictionary = {}
var reinforced_bear := false
var att_cd: float = 2.0
var att_n: int = 0
var roars: int = 0
var drops: Array = []
var roar_t: float = -1.0
var dead_t: float = 0.0
var land_done: bool = false
var hit_x: float = 0.0
# regla que se rompe: trozos (nodo, z) y lo que cae
var chunks: Array = []
var falling: Array = []
var mm_cuts: Array = []      # [MultiMesh, [[índice, z, Transform3D]...]]
var cut_z: float = 0.0
var strip_mat: StandardMaterial3D
var _base_fog: float = 0.0
var _base_brightness: float = 1.0
var _brightness: float = 1.0
var _haze: float = 0.0


static func kind_for(lv: int) -> String:
	if lv <= 0 or lv % 5 != 0:
		return ""
	return Titanes.TURNO[(lv / 5 - 1) % Titanes.TURNO.size()]


func _init(main: Node, k: String) -> void:
	m = main
	kind = k
	reinforced_bear = k == "oso" and m.level == 5 and m.difficulty == 1
	info = Titanes.INFO[k]
	S = float(info["scale"])


func make(d: Dictionary) -> void:
	rig = Titanes.rig(kind)
	BossMotion.prepare(rig, kind)
	ia = rig.has("ia")
	if ia and kind == "oso":
		MeshKit.equip_bear(rig, m.level != 5)
	if kind == "oso" and not ia:
		# El oso articulado de piezas tiene el modelo base aproximadamente al doble de altura.
		info = info.duplicate()
		info["scale"] = 27.0
		info["chest"] = 1.35
		info["leg"] = 0.8
		info["stride"] = 0.65
		info["height"] = 2.3
		info["face_z"] = 0.40
		S = float(info["scale"])
	node = rig["root"]
	m.level_root.add_child(node)
	node.scale = Vector3.ONE * S
	floor_y = -float(m.BRIDGE_H)
	stand_z = m.z_stop - float(info["dist"])
	root_z = m.z_stop - START_BACK
	node.position = Vector3(_approach_side() * 18.0, floor_y, root_z)
	node.visible = false
	_base_fog = m.env_res.fog_density
	_base_brightness = m.env_res.adjustment_brightness
	_brightness = _base_brightness
	step_d = float(info["stride"]) * S
	feet = [root_z - step_d * 0.25, root_z + step_d * 0.25]
	var hp: float = (220.0 + m.level * 150.0) * float(d["hp"]) * 2.0
	b = {
		"node": node, "parts": rig, "pos": Vector3(0, 0, m.z_stop - 22.0), "hp": hp, "max": hp, "r": 2.6,
		"speed": 0.0, "name": String(info["name"]), "active": false, "dead": false, "ph": 0.0, "walk": 0.0,
		"squash": 0.0, "flash": 0.0, "tilt": 0.0, "twist": 0.0, "twist_t": 9.0, "lunge": 0.0, "eat": 0.0,
		"rabid": false, "big": true, "color": MeshKit.STUFFING, "look": "titan", "tstate": "titan", "tags": 0,
		"fresh": false, "titan": true, "roars": 9, "bench": Vector3(0, 0, stand_z),
	}
	m.boss = b
	m.bosses.append(b)
	_cut_road()
	_pose(0.0)


# ------------------------------------------------------------------ la regla, en trozos

## Corta la regla (y lo que va encima: alfombra, tablas, barandillas, marcas) a 7 m del final y
## hace trozos sueltos de ahí en adelante, para que el titán los reviente al pisar.
func _cut_road() -> void:
	cut_z = m.z_stop - 7.0
	var far_z: float = root_z - 30.0
	var n_ch: int = int(ceil((cut_z - far_z) / CHUNK))
	for i in n_ch:
		var cn := Node3D.new()
		var zc: float = cut_z - CHUNK * (float(i) + 0.5)
		cn.position = Vector3(0, 0, zc)
		m.level_root.add_child(cn)
		chunks.append({"node": cn, "z": zc, "broken": false})
	var stack: Array = [m.level_root]
	var found: Array = []
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			if c == node or c is Skeleton3D:
				continue
			stack.append(c)
			if c is MeshInstance3D:
				found.append(c)
			elif c is MultiMeshInstance3D:
				_cut_multimesh(c)
	for mi in found:
		_cut_mesh(mi)


func _cut_mesh(mi: MeshInstance3D) -> void:
	var mesh: Mesh = mi.mesh
	var sz := Vector3.ZERO
	if mesh is BoxMesh:
		sz = (mesh as BoxMesh).size
	elif mesh is PlaneMesh:
		var ps: Vector2 = (mesh as PlaneMesh).size
		sz = Vector3(ps.x, 0.0, ps.y)
	else:
		return
	var gt: Transform3D = mi.global_transform
	# solo piezas largas a lo largo de la pista y sin girar (regla, alfombra, pasamanos...)
	if not gt.basis.is_equal_approx(Basis()) or sz.z < 60.0 or absf(gt.origin.x) + sz.x * 0.5 > 7.5:
		return
	var z0: float = gt.origin.z - sz.z * 0.5
	var z1: float = gt.origin.z + sz.z * 0.5
	if z0 >= cut_z or z1 <= cut_z:
		return
	# lo que queda entero: de la línea de corte hacia el pelotón
	var keep: Mesh = mesh.duplicate()
	_set_len(keep, z1 - cut_z)
	mi.mesh = keep
	mi.global_position = Vector3(gt.origin.x, gt.origin.y, (z1 + cut_z) * 0.5)
	# y un trozo igual en cada tramo de 6 m más allá (con una rendija entre trozos)
	var piece: Mesh = mesh.duplicate()
	_set_len(piece, CHUNK - 0.12)
	for ch in chunks:
		if float(ch["z"]) - CHUNK * 0.5 < z0:
			break
		var c := MeshInstance3D.new()
		c.mesh = piece
		c.material_override = mi.material_override
		c.cast_shadow = mi.cast_shadow
		(ch["node"] as Node3D).add_child(c)
		c.position = Vector3(gt.origin.x, gt.origin.y, 0.0)


func _set_len(mesh: Mesh, ln: float) -> void:
	if mesh is BoxMesh:
		var bm: BoxMesh = mesh
		bm.size = Vector3(bm.size.x, bm.size.y, ln)
	elif mesh is PlaneMesh:
		var pm: PlaneMesh = mesh
		pm.size = Vector2(pm.size.x, ln)


func _cut_multimesh(mmi: MultiMeshInstance3D) -> void:
	var mm: MultiMesh = mmi.multimesh
	if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
		return
	var gt: Transform3D = mmi.global_transform
	var lst: Array = []
	var n: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	for i in n:
		var xf: Transform3D = mm.get_instance_transform(i)
		var wp: Vector3 = gt * xf.origin
		if wp.z < cut_z and absf(wp.x) < 7.5 and wp.y > -9.0 and wp.y < 3.0:
			lst.append([i, wp.z, xf])
	if not lst.is_empty():
		mm_cuts.append([mm, lst])


## Revienta los trozos de regla que quedan detrás de z (los pisa o los arrolla)
func _break_behind(z: float, loud: bool) -> void:
	var n: int = 0
	for ch in chunks:
		if ch["broken"] or float(ch["z"]) > z:
			continue
		ch["broken"] = true
		n += 1
		var cn: Node3D = ch["node"]
		var zc: float = ch["z"]
		falling.append({"node": cn, "v": Vector3(randf_range(-4, 4), randf_range(3, 9), randf_range(-3, 3)),
			"w": Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.6), randf_range(-1.5, 1.5)), "t": 0.0})
		for e in mm_cuts:
			var mm: MultiMesh = e[0]
			for it2 in e[1]:
				if absf(float(it2[1]) - zc) <= CHUNK * 0.5 + 0.01:
					var xf: Transform3D = it2[2]
					mm.set_instance_transform(int(it2[0]), Transform3D(Basis().scaled(Vector3.ONE * 0.001), xf.origin))
		var p := Vector3(0, -0.5, zc)
		m.fx.emit(p, Fx.K_CONFETTI, [Color("#F2D98A"), Color("#C9A24E"), Color("#7A5A3A")], 16, 4.0, 12.0, 1.6, -22.0, 0.9, 2.6, 0.3)
		m.fx.emit(p, Fx.K_PUFF, [Color("#E8D2AA"), Color("#BFA27C")], 8, 2.0, 6.0, 1.3, -1.0, 0.4, 3.0, 1.6)
	if n > 0 and loud:
		var gain := lerpf(0.0, -18.0, smoothstep(45.0, 205.0, absf(float(m.squad_z) - z)))
		_sound("titan_madera", gain, randf_range(0.9, 1.1))


func _step_falling(delta: float) -> void:
	var i: int = falling.size() - 1
	while i >= 0:
		var f: Dictionary = falling[i]
		var cn: Node3D = f["node"]
		f["t"] = float(f["t"]) + delta
		var v: Vector3 = f["v"]
		v.y -= 30.0 * delta
		f["v"] = v
		cn.position += v * delta
		cn.rotation += (f["w"] as Vector3) * delta
		if cn.position.y < floor_y - 1.0:
			cn.position.y = floor_y - 1.0
			f["v"] = Vector3(v.x * 0.3, 0.0, v.z * 0.3)
			f["w"] = (f["w"] as Vector3) * 0.4
		if float(f["t"]) > 6.0:
			cn.visible = false
			falling.remove_at(i)
		i -= 1


# ------------------------------------------------------------------ llegada

## El pelotón llega al final de la regla: empieza la llegada del titán
func arrive() -> void:
	phase = "walk"
	pt = 0.0
	if not node.visible:
		_reveal()
	if step_t < 0.0:
		_start_step()
	m.sfx.stop_music()
	m.hud.hide_boss()


func _reveal() -> void:
	it = 0.0
	node.visible = true
	_sound("titan_paso", -19.0, 0.87)
	m.shake = maxf(m.shake, 0.18)
	for side in [-1.0, 1.0]:
		Flames.smoke(node.position + Vector3(side * 0.18 * S, 2.0, 0.1 * S), 14, S * 0.15, Color("#B9B2A1"))


func _approach_side() -> float:
	return -1.0 if kind == "rex" else 1.0


func fighting() -> bool:
	return phase == "fight"


func step(delta: float) -> void:
	if phase == "wait":
		if m.squad_z > m.z_stop + REVEAL_DISTANCE:
			return
		phase = "distant"
		_reveal()
		_start_step()
	pt += delta
	it += delta
	match phase:
		"distant", "walk":
			_step_walk(delta)
			if step_t < 0.0:
				if phase == "walk" and root_z >= stand_z - 0.05:
					phase = "roar"
					pt = 0.0
					_big_roar(true)
				else:
					_start_step()
		"roar":
			_pose(delta)
			if pt > 3.4:
				_start_fight()
		"fight":
			_step_fight(delta)
		"dead":
			_step_dead(delta)
	_step_drops(delta)
	_step_falling(delta)
	_apply_flash(delta)
	_step_atmosphere(delta)


func _step_atmosphere(delta: float) -> void:
	var distance := float(m.squad_z) - root_z
	var entrance := smoothstep(0.0, 1.5, it)
	var target := 0.00034 * smoothstep(85.0, 265.0, distance) * entrance
	var next := move_toward(_haze, target, 0.0007 * delta)
	if next != _haze:
		_haze = next
		m.env_res.fog_density = _base_fog + _haze
	if phase != "dead":
		var exposure := _base_brightness * (1.0 - 0.11 * entrance)
		if _brightness != exposure:
			_brightness = exposure
			m.env_res.adjustment_brightness = _brightness


func _start_step() -> void:
	var full: float = float(info["stride"]) * S
	var in_combat := phase == "fight"
	var limit: float = float(m.z_stop) - DISTANT_BACK if phase == "distant" else stand_z
	if in_combat:
		limit = stand_z + COMBAT_ADVANCE
	step_d = minf(full * (0.45 if in_combat else 1.0), maxf(limit - root_z, 0.0))
	if step_d < 0.05:
		return
	step_t = 0.0
	step_z0 = root_z
	broke_this_step = false
	step_dur = 1.0 if in_combat else lerpf(0.75, 1.42, step_d / full)
	# pisa la pierna que está detrás
	swing_leg = 0 if float(feet[0]) < float(feet[1]) else 1
	swing_from = feet[swing_leg]


## Un paso: la cadera avanza, la pierna de atrás se levanta y cae delante. Al pisar, temblor.
func _step_walk(delta: float) -> void:
	if step_t < 0.0:
		_pose(delta)
		return
	step_t += delta / step_dur
	var u: float = clamp(step_t, 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	root_z = step_z0 + step_d * e
	var land_z: float = step_z0 + step_d + float(info["stride"]) * S * 0.25
	feet[swing_leg] = lerpf(swing_from, land_z, smoothstep(0.08, 0.90, u))
	var turn := smoothstep(float(info["dist"]), START_BACK, float(m.z_stop) - root_z)
	var lateral := _approach_side() * 18.0 * smoothstep(DISTANT_BACK, START_BACK, float(m.z_stop) - root_z)
	node.position = Vector3(lateral, floor_y, root_z)
	node.rotation.y = -_approach_side() * 0.25 * turn
	_pose(delta)
	# justo antes de pisar, revienta la regla donde va a caer el pie (y todo lo que deja atrás)
	if u >= 0.90 and not broke_this_step:
		broke_this_step = true
		_break_behind(land_z + 0.1 * S, true)
		_footfall(swing_leg)
	if u >= 1.0:
		step_t = -1.0
		feet[swing_leg] = land_z


func _footfall(leg: int) -> void:
	var lx: float = 0.15 if ia else 0.5
	var sx: float = (-1.0 if leg == 0 else 1.0) * lx * S
	var fp := node.position + Basis(Vector3.UP, node.rotation.y) * Vector3(sx, 0.3, float(feet[leg]) - root_z + 0.05 * S)
	var dist: float = absf(m.squad_z - fp.z)
	var near := 1.0 - smoothstep(35.0, 235.0, dist)
	var k := lerpf(0.10, 0.78, near)
	var budget := clampf((float(m._adaptive_scale)-.50)*2.0,.38,1.0)
	m.shake = max(m.shake, k)
	m.fov_kick = max(m.fov_kick, 2.5 * k)
	# Pablo: la pisada empieza baja a lo lejos y sube según se acerca; cuando ya suena fuerte,
	# vibra el móvil (cada vez más largo y más fuerte), en vez de graves que hagan zumbar el altavoz
	_sound("titan_paso", lerpf(-18.0, 3.0, near), randf_range(0.94, 1.04))
	if near > 0.45:
		var vk: float = (near - 0.45) / 0.55
		m._vibrate(int(90 + 260 * vk), lerpf(0.45, 1.0, vk))
	# nube de polvo en el suelo del rincón y cascotes
	var sz: float = clampf(S / 23.0, 1.25, 2.4)
	Flames.smoke(fp, roundi(18*budget), 3.1 * sz, Color("#CDB894"))
	m.fx.emit(fp, Fx.K_PUFF, [Color("#E8D2AA"), Color("#BFA27C")], roundi(26*budget), 4.0, 11.0 * sz, 1.5, -1.0, 0.3, 5.0 * sz, 1.6)
	m.fx.emit(fp + Vector3(0, 1.0, 0), Fx.K_CONFETTI, [Color("#7A5A3A"), Color("#C9B18A")], roundi(14*budget), 5.0, 14.0, 1.6, -22.0, 0.8, 3.0, 0.4)
	# en la regla, junto al pelotón, salta el polvo
	if dist < 90.0:
		for i in 3:
			var q := Vector3(m.squad_x + randf_range(-4, 4), 0.1, m.squad_z - randf_range(2.0, 6.0))
			m.fx.emit(q, Fx.K_PUFF, [Color("#E8D2AA")], 2, 0.4, 1.4, 0.8, -2.0, 0.6, 0.9, 1.5)
	if phase == "walk" and dist < 80.0 and randf() < 0.45:
		m.sfx.voice("oh", -4.0, 2.5)


## Rugido: se yergue, abre los brazos y echa la cabeza atrás. intro = sale el nombre
func _big_roar(intro: bool) -> void:
	roar_t = 0.0
	_sound("titan_rugido" if intro else "titan_rugido_corto", 3.0, 1.0)
	m.shake = max(m.shake, 1.0)
	m.fov_kick = 7.0
	m._vibrate(350)
	var c := Vector3(0, 0, root_z + 0.25 * S)
	m._spawn_wave(c, 2.0, intro, 1.2)
	if intro:
		m.hud.shout_text(String(info["name"]), Color("#B6FF3B"), 96)
		m.sfx.voice("grito", 0.0, 0.0)


func _start_fight() -> void:
	phase = "fight"
	pt = 0.0
	ft = 0.0
	m.sfx.start_boss_music()
	m.sfx.say("jefe", 3)
	b["active"] = true
	b["tstate"] = "fight"
	# Con miles de soldados la pérdida porcentual por golpe es enorme. Una formación excepcional
	# debe acortar el duelo: por encima del millar sólo la mitad de los refuerzos aumenta su vida.
	var strength: float = m._fight_dps()
	if m.count > 1000:
		strength *= (1000.0 + 0.5 * (m.count - 1000)) / m.count
	var floor_hp: float = strength * float(m.DIFF[m._dl()]["boss_t"])
	if m.difficulty == 1:
		floor_hp = maxf(floor_hp, float(b["hp"])) * NORMAL_HP_MULTIPLIER
	if float(b["hp"]) < floor_hp:
		b["hp"] = floor_hp
		b["max"] = floor_hp
	att_cd = 0.9 if reinforced_bear else 1.4
	m.hud.set_boss(String(b["name"]), 1.0)


# ------------------------------------------------------------------ pelea

func _step_fight(delta: float) -> void:
	ft += delta
	hit_x = sin(ft * 0.35) * 0.6
	# blanco de las balas: delante de él y siempre a tiro (alcance 24 m)
	b["pos"] = Vector3(hit_x, 0.0, max(root_z + 0.2 * S, m.squad_z - 22.0))
	var frac: float = float(b["hp"]) / max(float(b["max"]), 1.0)
	if (roars == 0 and frac < 0.66) or (roars == 1 and frac < 0.33):
		roars += 1
		_big_roar(false)
	if not att.is_empty():
		_step_attack(delta)
	elif step_t >= 0.0:
		_step_walk(delta)
	else:
		att_cd -= delta
		if att_cd <= 0.0 and roar_t < 0.0:
			_next_attack()
		_pose(delta)
	m.hud.set_boss(String(b["name"]), frac)


func _next_attack() -> void:
	att_n += 1
	var cd: float = float(m.DIFF[m._dl()]["ball_cd"])
	var recovery := 0.90 if reinforced_bear else 1.15
	# Pesadilla exige esquivar antes, sin alargar los duelos de pelotones mermados.
	if m.difficulty == 2 and ft < 45.0:
		recovery = 1.0
	att_cd = cd * recovery * randf_range(0.85, 1.15)
	# La silueta puede acercarse unos metros durante la pelea sin invadir el pelotón.
	if att_n % 4 == 0 and root_z < stand_z + COMBAT_ADVANCE - 0.5:
		_start_step()
		att_cd = 0.5
		return
	if att_n % 3 == 2:
		if kind == "rex":
			_start_rain()
		else:
			_start_throw()
	else:
		_start_crack()


## Grieta: puñetazo (oso) o pisotón (dinosaurio) en el suelo delante de él; la regla se raja por
## la mitad donde está el pelotón y la grieta corre hasta él. Se marca en rojo: a la otra mitad.
func _start_crack() -> void:
	var side: float = signf(m.squad_x) if absf(m.squad_x) > 0.4 else (1.0 if randf() < 0.5 else -1.0)
	var z_far: float = min(cut_z, root_z + 0.3 * S)
	var z_near: float = m.squad_z + 4.0
	var strip := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(m.TRACK_HALF, 0.05, max(z_near - z_far, 1.0))
	strip.mesh = bm
	if strip_mat == null:
		strip_mat = StandardMaterial3D.new()
		strip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		strip_mat.albedo_color = Color(1.0, 0.12, 0.1, 0.42)
	strip.material_override = strip_mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.level_root.add_child(strip)
	strip.position = Vector3(side * m.TRACK_HALF * 0.5, 0.06, (z_near + z_far) * 0.5)
	att = {"type": "crack", "t": 0.0, "side": side, "strip": strip, "z0": z_far, "z1": z_near, "hit": false,
		"front": z_far, "wind": 1.35, "slam": false}
	_sound("titan_carga", -2.0, 1.0)


func _start_throw() -> void:
	var blk: Node3D = Titanes.toy_block()
	m.level_root.add_child(blk)
	blk.scale = Vector3.ONE * 2.2
	att = {"type": "throw", "t": 0.0, "thrown": false, "block": blk}
	_sound("titan_carga", -4.0, 1.15)


func _start_rain() -> void:
	att = {"type": "rain", "t": 0.0, "hit": false}
	_sound("titan_carga", -3.0, 0.9)


func _step_attack(delta: float) -> void:
	att["t"] = float(att["t"]) + delta
	var tt: float = att["t"]
	_pose(delta) # Mano y objeto en el mismo fotograma de liberación.
	match String(att["type"]):
		"crack":
			var wind: float = att["wind"]
			var strip: Variant = att["strip"]
			if strip != null and is_instance_valid(strip):
				strip_mat.albedo_color.a = 0.3 + 0.2 * (0.5 + 0.5 * sin(tt * (10.0 + 12.0 * tt / wind)))
			if tt >= wind + 0.15 and not att["slam"]:
				att["slam"] = true
				var p0 := Vector3(float(att["side"]) * m.TRACK_HALF * 0.5, 0.3, float(att["z0"]))
				_sound("titan_golpe", 3.0, randf_range(0.95, 1.05))
				m.shake = max(m.shake, 1.1)
				m.fov_kick = 5.0
				m._vibrate(220)
				Flames.smoke(p0, 12, 2.2, Color("#E2CFA8"))
				m.fx.emit(p0, Fx.K_CONFETTI, [Color("#F2D98A"), Color("#C9A24E")], 24, 5.0, 14.0, 1.5, -22.0, 1.0, 2.6, 0.3)
			if att["slam"] and not att["hit"]:
				# la grieta corre hacia el pelotón levantando astillas y polvo
				var last: float = att["front"]
				var fz: float = last + delta * 55.0
				att["front"] = fz
				var sx: float = float(att["side"]) * m.TRACK_HALF * 0.5
				var zz: float = last
				while zz < fz:
					zz += 3.0
					if zz > float(att["z1"]):
						break
					var q := Vector3(sx + randf_range(-1.2, 1.2), 0.2, zz)
					m.fx.emit(q, Fx.K_CONFETTI, [Color("#F2D98A"), Color("#C9A24E"), Color("#7A5A3A")], 6, 3.0, 9.0, 1.2, -22.0, 1.0, 1.6, 0.3)
					m.fx.emit(q, Fx.K_PUFF, [Color("#EFE0C0")], 3, 1.0, 4.0, 0.9, -1.0, 0.6, 1.6, 1.6)
					if int(zz / 3.0) % 3 == 0:
						m._break_road(sx, zz, float(att["side"]))
				if fz >= m.squad_z - 1.0:
					att["hit"] = true
					_crack_hit(float(att["side"]))
					if strip != null and is_instance_valid(strip):
						(strip as Node).queue_free()
					att["strip"] = null
			if tt > wind + 1.6:
				att = {}
		"throw":
			var blk: Variant = att.get("block")
			if not att["thrown"] and blk != null and is_instance_valid(blk):
				(blk as Node3D).global_position = _hand_pos(0) + Vector3(0, 0.03 * S, 0)
				(blk as Node3D).rotation += Vector3(0.6, 0.9, 0.3) * delta
			if tt >= 1.05 and not att["thrown"]:
				att["thrown"] = true
				var to := Vector3(clamp(m.squad_x + randf_range(-0.6, 0.6), -3.2, 3.2), 0.0, m.squad_z + randf_range(-0.5, 0.5))
				var from: Vector3 = _hand_pos(0)+Vector3.UP*.03*S
				if blk != null and is_instance_valid(blk):
					(blk as Node).queue_free()
				att["block"] = null
				_launch_block(from, to, 1.35, BLOCK_R, 2.2)
				_sound("titan_lanza", 0.0, 1.0)
			if tt > 2.0:
				att = {}
		"rain":
			if tt >= 0.85 and not att["hit"]:
				att["hit"] = true
				_footfall(0)
				_sound("titan_golpe", 2.0, 0.85)
				var xs: Array = [clamp(m.squad_x, -3.3, 3.3)]
				var side: float = -1.0 if m.squad_x > 0.0 else 1.0
				xs.append(clamp(m.squad_x + side * 3.6, -3.4, 3.4))
				xs.append(clamp(m.squad_x - side * 3.4, -3.4, 3.4) if absf(m.squad_x) < 1.5 else clamp(m.squad_x + side * 7.0, -3.4, 3.4))
				for i in xs.size():
					var to2 := Vector3(float(xs[i]), 0.0, m.squad_z + randf_range(-1.5, 1.5) - i * 0.5)
					_launch_block(to2 + Vector3(randf_range(-3, 3), 34.0, -6.0), to2, 1.35 + i * 0.3, RAIN_R, 1.6)
			if tt > 2.2:
				att = {}


## La grieta llega al pelotón: caen los soldados que están en esa mitad de la regla
func _crack_hit(side: float) -> void:
	var n: int = mini(m.count, m.offs.size())
	if n <= 0:
		return
	var inside: int = 0
	for k in n:
		var o: Vector3 = m.offs[k]
		if (m.squad_x + o.x) * side > -0.25:
			inside += 1
	_sound("titan_madera", 1.0, 0.9)
	m.shake = max(m.shake, 0.8)
	if inside == 0:
		return
	var hit: float = clamp(float(m.DIFF[m._dl()]["ball_hit"]) * 1.3, 0.32, 0.54)
	var lost: int = int(ceil(float(m.count) * float(inside) / float(n) * hit))
	var before: int = m.count
	m.count = max(m.count - lost, 0)
	m._soldier_deaths(mini(before - m.count, 8))
	m.sfx.voice("dolor" if lost * 5 >= before else "oh")
	m._vibrate(160)
	var sp: Vector2 = m._screen(Vector3(m.squad_x, 1.5, m.squad_z))
	if sp.x >= 0.0:
		m.hud.float_text("-%d" % (before - m.count), sp + Vector2(0, -60), Hud.C_LOSS, 96)


func _launch_block(from: Vector3, to: Vector3, dur: float, r: float, sc: float) -> void:
	var blk: Node3D = Titanes.toy_block()
	m.level_root.add_child(blk)
	blk.scale = Vector3.ONE * sc
	blk.position = from
	drops.append({"node": blk, "from": from, "to": to, "t": 0.0, "dur": dur, "r": r, "hit": false,
		"warn": m._warn_ring(to + Vector3(0, 0.05, 0), r), "spin": Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), "sc": sc})


func _step_drops(delta: float) -> void:
	var i: int = drops.size() - 1
	while i >= 0:
		var dr: Dictionary = drops[i]
		dr["t"] = float(dr["t"]) + delta
		var u: float = float(dr["t"]) / float(dr["dur"])
		var blk: Node3D = dr["node"]
		if not dr["hit"]:
			var a: Vector3 = dr["from"]
			var c: Vector3 = dr["to"]
			var p: Vector3 = a.lerp(c, u)
			p.y = lerp(a.y, c.y + float(dr["sc"]) * 0.5, u) + sin(u * PI) * 10.0 * (1.0 if a.y < 30.0 else 0.0)
			blk.position = p
			blk.rotation += (dr["spin"] as Vector3) * delta
			if u >= 1.0:
				dr["hit"] = true
				dr["t"] = 0.0
				var lost: int = m._crush_in_circle(c, float(dr["r"]), clamp(float(m.DIFF[m._dl()]["ball_hit"]) * 0.8, 0.18, 0.3))
				_sound("titan_bloque", 0.0, randf_range(0.9, 1.1))
				m.shake = max(m.shake, 0.7)
				m._vibrate(120)
				m.fx.emit(c + Vector3(0, 0.3, 0), Fx.K_PUFF, [Color("#EFE0C0"), Color("#C9B08A")], 14, 2.0, 7.0, 0.9, -2.0, 0.4, 1.8, 1.8)
				m.fx.emit(c + Vector3(0, 0.6, 0), Fx.K_CONFETTI, Fx.CONFETTI_COLORS, 16, 3.0, 9.0, 1.2, -20.0, 1.0, 1.4, 0.3)
				if is_instance_valid(dr["warn"]):
					(dr["warn"] as Node).queue_free()
				if lost > 0:
					var sp: Vector2 = m._screen(Vector3(m.squad_x, 1.5, m.squad_z))
					if sp.x >= 0.0:
						m.hud.float_text("-%d" % lost, sp + Vector2(0, -60), Hud.C_LOSS, 84)
		else:
			blk.position += Vector3(signf(blk.position.x + 0.01) * 3.0, -2.5, 2.0) * delta
			blk.rotation += (dr["spin"] as Vector3) * delta * 0.4
			if float(dr["t"]) > 1.4:
				blk.queue_free()
				drops.remove_at(i)
		i -= 1


## Quita lo que quede (fin de misión o titán derrotado)
func clear() -> void:
	if _haze > 0.0:
		m.env_res.fog_density = _base_fog
		_haze = 0.0
	if _brightness != _base_brightness:
		m.env_res.adjustment_brightness = _base_brightness
		_brightness = _base_brightness
	for dr in drops:
		if is_instance_valid(dr["node"]):
			(dr["node"] as Node).queue_free()
		if is_instance_valid(dr["warn"]):
			(dr["warn"] as Node).queue_free()
	drops.clear()
	if not att.is_empty():
		for key in ["strip", "block"]:
			if att.get(key) != null and is_instance_valid(att[key]):
				(att[key] as Node).queue_free()
	att = {}


## Para el bot: quita puntos a los carriles amenazados (mitad de la grieta, círculos de bloques)
func bot_scores(cands: Array, scores: Array, r: float) -> void:
	if not att.is_empty() and String(att["type"]) == "crack" and not att["hit"]:
		var side: float = att["side"]
		for k in cands.size():
			var edge: float = float(cands[k]) * side + r * 0.7
			if edge > -0.25:
				scores[k] -= 100.0 + 20.0 * edge
	for dr in drops:
		if dr["hit"]:
			continue
		var cx: float = float((dr["to"] as Vector3).x)
		var rr: float = float(dr["r"]) + r * 0.6
		for k in cands.size():
			var off: float = absf(float(cands[k]) - cx)
			if off < rr:
				scores[k] -= 90.0 * (1.0 - off / rr) + 25.0
	for k in cands.size():
		if absf(float(cands[k]) - hit_x) < 2.6:
			scores[k] += 6.0


## Velocidad vertical para que las balas suban hasta el pecho (solo se ve: el impacto cuenta en el suelo)
func aim_vy(from: Vector3, speed: float) -> float:
	var chest_y: float = floor_y + float(info["chest"]) * S
	var dz: float = max(from.z - (root_z + 0.12 * S), 4.0)
	return (chest_y - from.y) / (dz / speed)


# ------------------------------------------------------------------ derrota

func die() -> void:
	if phase == "dead":
		return
	phase = "dead"
	pt = 0.0
	clear()
	b["dead"] = true
	b["active"] = false
	m.kills += 1
	m.hud.hide_boss()
	_sound("titan_rugido_muere", 2.0, 0.9)
	m.shake = 0.8
	m._vibrate(300)
	Engine.time_scale = 0.45
	m.hud.shout_text("¡DERRIBADO!", Color("#FFE23B"), 80)
	BossMotion.wear(rig, 0.0)
	for k in 4:
		var p: Vector3 = _chest_pos() + Vector3(randf_range(-4, 4), randf_range(-3, 3), 0)
		Fx.confetti(m.level_root, p, BossMotion.debris(kind), 32 if m._adaptive_scale >= .75 else 14, 3.0)


func _step_dead(delta: float) -> void:
	# cae de espaldas, girando sobre los pies, cada vez más deprisa
	dead_t += delta
	var u: float = clamp(dead_t / 2.2, 0.0, 1.0)
	var fall: float = u * u * u
	if not land_done:
		Engine.time_scale = lerpf(0.45, 1.0, smoothstep(0.45, 1.95, dead_t))
	node.rotation.x = (-1.45 if kind=="oso" else -1.21) * fall + .065*sin(PI*smoothstep(2.2,2.52,dead_t))
	if kind=="rex":
		node.rotation.z = .68*fall
	if rig.has("couture"):
		node.rotation.z = 0.10 * sin(PI * u)
	roar_t = -1.0
	_pose(delta)
	if u >= 1.0 and not land_done:
		land_done = true
		# El resultado espera al contacto, incluso con FPS bajos o pausa.
		var owner = m
		m.get_tree().create_timer(0.95, false).timeout.connect(func() -> void:
			if is_instance_valid(owner) and owner.titan == self:
				owner._end(true))
		Engine.time_scale = 1.0
		var land := Vector3(0, floor_y + 1.0, root_z - float(info["chest"]) * S * 1.3)
		_sound("titan_caida", 4.0, 1.0)
		m.shake = 1.4
		m._vibrate(500)
		for k in (7 if m._adaptive_scale>=.75 else 3):
			var q: Vector3 = land + Vector3(randf_range(-12, 12), 0, randf_range(-14, 14))
			Flames.smoke(q, 10, 3.2, Color("#CDB894"))
			m.fx.emit(q, Fx.K_PUFF, [Color("#E8D2AA"), Color("#BFA27C")], 20, 5.0, 16.0, 1.8, -1.0, 0.3, 6.5, 1.4)
		Fx.sparks(m.level_root, land + Vector3(0, 4, 0), Color("#B6FF3B"), 80)
		for k in 6:
			var tf: SceneTreeTimer = m.get_tree().create_timer(0.2 + k * 0.3, true, false, true)
			tf.timeout.connect(func() -> void:
				if is_instance_valid(m) and m.titan == self and is_instance_valid(m.level_root):
					Fx.firework(m.level_root, Vector3(randf_range(-6, 6), randf_range(7, 12), m.squad_z - randf_range(12, 22)))
					m.sfx.play("pop", -4.0, randf_range(1.2, 1.6)))


# ------------------------------------------------------------------ postura

## Postura de cada fotograma: andar, respirar, carga y golpe del ataque, rugido y caída.
## Se calcula en ángulos (cadera, piernas, brazos, cuello, boca) y se aplica al esqueleto del
## modelo de IA (huesos) o a los nodos del muñeco de piezas.
func _pose(delta: float) -> void:
	var t: float = m.t
	var leg_len: float = float(info["leg"])
	var breathe: float = sin(t * 1.6)
	var legs_x: Array = [0.0, 0.0]
	var legs_lift: Array = [0.0, 0.0]
	for i in 2:
		var rel: float = (float(feet[i]) - root_z) / S
		legs_x[i] = -asin(clamp(rel / leg_len, -0.85, 0.85))
	var swinging: bool = step_t >= 0.0
	var su: float = clamp(step_t, 0.0, 1.0)
	if swinging:
		legs_lift[swing_leg] = sin(clampf((su - 0.08) / 0.82, 0.0, 1.0) * PI)
	var sway: float = 0.0
	if swinging:
		sway = (1.0 if swing_leg == 0 else -1.0) * sin(su * PI) * 0.07
	var base_lean: float = (0.08 if ia else 0.22) if kind == "oso" else 0.12
	var bob: float = -absf(cos(su * PI)) * 0.025 if swinging else 0.0
	var hip := Vector3(base_lean + breathe * 0.015, sway * 0.5, sway)
	var arm_x: Array = [-0.25 + breathe * 0.04, -0.25 - breathe * 0.04]
	var arm_z: Array = [-0.22, 0.22]
	var neck_x: float = 0.05 + sin(t * 0.9) * 0.04
	var neck_y: float = sin(t * 0.5) * 0.12
	var jaw_open: float = 0.18 + 0.08 * sin(t * 2.3)
	if ia:
		arm_x = [-0.35 + breathe * 0.05, -0.35 - breathe * 0.05]
		arm_z = [-0.12, 0.12]
		jaw_open = 0.08 + 0.04 * sin(t * 2.3)
	if kind == "rex":
		arm_x = [-0.6 + sin(t * 3.0) * 0.2, -0.6 + sin(t * 3.0 + 1.0) * 0.2]
		arm_z = [-0.1, 0.1]
		neck_x = 0.12 + sin(t * 0.9) * 0.05
		jaw_open = 0.32 + 0.12 * sin(t * 2.3)
	if phase == "distant" or phase == "walk":
		# Inclina la cabeza hacia la regla. Los hombros abiertos dibujan la silueta al fondo.
		hip.x += 0.10
		neck_x += 0.10
		neck_y = clampf(atan2(float(m.squad_x) - node.position.x, maxf(float(m.squad_z) - root_z, 1.0)) - node.rotation.y * 0.7, -0.18, 0.18)
		jaw_open += 0.03 if ia else 0.09
		if kind == "oso":
			arm_z = [-0.31, 0.31]
	if swinging and kind == "oso":
		var sw: float = sin(su * PI) * 0.35
		arm_x[swing_leg] = float(arm_x[swing_leg]) - sw
		arm_x[1 - swing_leg] = float(arm_x[1 - swing_leg]) + sw * 0.6
	var hip_y_off: float = bob
	var arm_hi: float = -2.3 if ia else -3.0
	if not att.is_empty():
		var tt: float = att["t"]
		match String(att["type"]):
			"crack":
				var wind: float = att["wind"]
				if kind == "rex":
					# pisotón: levanta la pata del lado de la grieta y la deja caer
					var lg: int = 0 if float(att["side"]) < 0.0 else 1
					if tt < wind:
						var kk: float = smoothstep(0.0, wind * 0.8, tt)
						legs_lift[lg] = 1.6 * kk
						legs_x[lg] = float(legs_x[lg]) - 0.45 * kk
						hip.z = -0.12 * kk * (1.0 if lg == 0 else -1.0)
						neck_x = lerp(neck_x, -0.5, kk)
						jaw_open = lerp(jaw_open, 0.95, kk)
					else:
						var k2: float = clamp((tt - wind) / 0.15, 0.0, 1.0)
						legs_lift[lg] = 1.6 * (1.0 - k2)
						neck_x = lerp(-0.5, 0.25, k2)
						jaw_open = 0.9
				else:
					# puñetazo con los dos puños: arriba por encima de la cabeza y abajo, al suelo
					var hit_x2: float = -0.9 if ia else -1.3
					var lean_hit: float = 0.75 if ia else 0.7
					if tt < wind:
						var k3: float = smoothstep(0.0, wind * 0.75, tt)
						hip.x = lerp(base_lean, -0.2, k3)
						for i in 2:
							arm_x[i] = lerp(float(arm_x[i]), arm_hi, k3)
							arm_z[i] = (-1.0 if i == 0 else 1.0) * lerp(0.12, -0.05, k3)
						neck_x = lerp(neck_x, -0.3, k3)
						jaw_open = lerp(jaw_open, 0.22 if ia else 0.8, k3)
					elif tt < wind + 0.15:
						var k4: float = (tt - wind) / 0.15
						k4 = k4 * k4
						hip.x = lerp(-0.2, lean_hit, k4)
						for i in 2:
							arm_x[i] = lerp(arm_hi, hit_x2, k4)
							arm_z[i] = 0.0
						jaw_open = 0.22 if ia else 0.9
					else:
						var k5: float = smoothstep(wind + 0.6, wind + 1.5, tt)
						hip.x = lerp(lean_hit, base_lean, k5)
						for i in 2:
							arm_x[i] = lerp(hit_x2, float(arm_x[i]), k5)
						jaw_open = lerp(0.2 if ia else 0.7, jaw_open, k5)
					hip_y_off -= 0.04 * hip.x
			"throw":
				if tt < 1.05:
					var k6: float = smoothstep(0.0, 0.85, tt)
					arm_x[0] = lerp(float(arm_x[0]), arm_hi, k6)
					arm_z[0] = -0.15 * k6
					hip.x = lerp(base_lean, -0.15, k6)
				else:
					var k7: float = smoothstep(1.05, 1.2, tt)
					var k8: float = smoothstep(1.4, 2.0, tt)
					arm_x[0] = lerp(arm_hi, -1.0, k7) * (1.0 - k8) + float(arm_x[0]) * k8
					hip.x = lerp(-0.15, 0.4, k7) * (1.0 - k8) + base_lean * k8
				jaw_open = 0.2 if ia else 0.6
			"rain":
				var k9: float = sin(clamp(tt / 0.85, 0.0, 1.0) * PI * 0.5)
				if tt < 0.85:
					legs_lift[0] = 1.5 * k9
					legs_x[0] = float(legs_x[0]) - 0.5 * k9
					hip.z = -0.12 * k9
				neck_x = -0.3
				jaw_open = 0.9
	# rugido: erguido, brazos abiertos arriba y la cabeza atrás
	if roar_t >= 0.0:
		roar_t += delta
		var rk: float = clamp(min(roar_t * 3.0, (3.0 - roar_t) * 2.0), 0.0, 1.0)
		hip.x = lerp(hip.x, -0.22, rk)
		neck_x = lerp(neck_x, (-0.35 if ia else -0.55) + 0.03 * sin(t * 40.0), rk)
		jaw_open = lerp(jaw_open, 0.24 if ia else 1.0, rk)
		for i in 2:
			arm_x[i] = lerp(float(arm_x[i]), (-2.0 if ia else -2.5) if kind == "oso" else -1.4, rk)
			arm_z[i] = lerp(float(arm_z[i]), (-1.0 if i == 0 else 1.0) * (0.5 if ia else 0.7), rk)
		if roar_t > 3.0:
			roar_t = -1.0
	# derrota: brazos arriba, la boca abierta
	if phase == "dead":
		for i in 2:
			arm_x[i] = -2.0 if ia else -2.9
			arm_z[i] = (-1.0 if i == 0 else 1.0) * 0.7
		jaw_open = 0.22 if ia else 0.9
		hip.x = -0.2
	var k10: float = 1.0-exp(-6.4*delta) if delta > 0.0 else 1.0
	var fatigue := 1.0-smoothstep(.04,.31,float(b.hp)/maxf(1.0,b.max))
	var kick := BossMotion.recoil(rig,b,delta)
	var landing := sin(PI*smoothstep(.76,1.0,su)) if swinging else 0.0
	hip.x += fatigue*.065 + kick.x*.24 + landing*.035
	hip_y_off -= landing*.042
	neck_x += fatigue*.091 - landing*.095
	if kind == "rex":
		neck_x += kick.x
		neck_y += kick.y + .067*sin(t*1.48-.65)
		hip.z += kick.z*.54
		rig.torso.set_instance_shader_parameter("sweep", .73*sin(t*1.5-.85)+2.4*sway)
		for i in 2:
			arm_x[i] += sin(t*1.6+i*PI)*.096 + sway*1.34
	var hn: Node3D = rig["hip"]
	hn.rotation = hn.rotation.lerp(hip, k10)
	if ia:
		hn.position.y = MeshKit.IA_HIP_Y + hip_y_off * 0.5
		var sk: Skeleton3D = rig["skel"]
		for i in 2:
			var sd: float = -1.0 if i == 0 else 1.0
			sk.set_bone_pose_rotation(7 + i, Quaternion.from_euler(Vector3(float(legs_x[i]), 0.0, sd * 0.05)))
			var rest: Vector3 = sk.get_bone_rest(7 + i).origin
			sk.set_bone_pose_position(7 + i, rest + Vector3(0, 0.06 * float(legs_lift[i]), 0.0))
			var cur: Quaternion = sk.get_bone_pose_rotation(5 + i)
			var want := Quaternion.from_euler(Vector3(float(arm_x[i]), 0.0, float(arm_z[i])))
			sk.set_bone_pose_rotation(5 + i, cur.slerp(want, k10))
		sk.set_bone_pose_rotation(13, Quaternion.from_euler(Vector3(.033*breathe+kick.x*.42,-1.45*sway+kick.y,.52*sway)))
		for i in 2:
			var lag := sin(t*1.6-.9+i*.65)
			sk.set_bone_pose_rotation(3+i,Quaternion.from_euler(Vector3(.095*lag+.18*landing,0,(1-2*i)*.22*fatigue)))
			sk.set_bone_pose_rotation(14+i,Quaternion(Vector3.RIGHT,.105*lag))
			sk.set_bone_pose_rotation(16+i,Quaternion(Vector3.RIGHT,-.72*float(legs_x[i])-.25*float(legs_lift[i])))
		if phase == "dead" and rig.has("couture"):
			neck_x += -0.36 * sin(PI * clampf(dead_t / 1.3, 0.0, 1.0)) + 0.22 * smoothstep(1.6, 2.2, dead_t)
		var hc: Quaternion = sk.get_bone_pose_rotation(1)
		sk.set_bone_pose_rotation(1, hc.slerp(Quaternion.from_euler(Vector3(neck_x, neck_y, 0.0) + kick), k10))
		sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(minf(jaw_open, 0.24), 0, 0)))
	else:
		hn.position.y = float(rig["foot_y"]) + hip_y_off
		var legs: Array = rig["legs"]
		for i in 2:
			(legs[i] as Node3D).rotation.x = float(legs_x[i])
			(legs[i] as Node3D).position.y = 0.17 * float(legs_lift[i])
		var arms: Array = rig["arms"]
		for i in 2:
			var a: Node3D = arms[i]
			a.rotation.x = lerp(a.rotation.x, float(arm_x[i]), k10)
			a.rotation.z = lerp(a.rotation.z, float(arm_z[i]), k10)
		var neck: Node3D = rig["neck"]
		neck.rotation = neck.rotation.lerp(Vector3(neck_x, neck_y, 0.0), k10)
		var jaw: Node3D = rig["jaw"]
		jaw.rotation.x = lerp(jaw.rotation.x, jaw_open, min(delta * 10.0, 1.0) if delta > 0.0 else 1.0)
	# Mantener la pierna de apoyo estable; flexionar la rodilla de la pierna
	# que se eleva, y el codo que carga el puñetazo o lanzamiento.
	var wind_up := 0.0
	if not att.is_empty():
		var elapsed := float(att["t"])
		var wind := maxf(float(att.get("wind", 1.05)), 0.1)
		wind_up = smoothstep(0.0, wind * 0.8, elapsed) * (1.0 - smoothstep(wind, wind + 0.18, elapsed))
	for i in 2:
		var elbow := -0.10 - wind_up * (0.32 if kind == "rex" else 0.62)
		if swinging:
			elbow -= 0.15 * sin(su * PI) if i == swing_leg else 0.06
		BossMotion.bend(rig, 0, i, elbow)
		BossMotion.bend(rig, 1, i, 0.04 + 0.38 * clampf(float(legs_lift[i]), 0.0, 1.6))


## Dónde tiene la zarpa (arm 0 izquierda, 1 derecha), en el mundo
func _hand_pos(arm: int) -> Vector3:
	if ia:
		var hand: Vector3 = m.IA_HAND * Vector3(1.0 if arm == 0 else -1.0, 1.0, 1.0)
		return BossMotion.hand(rig, arm, hand)
	if kind == "oso":
		return BossMotion.hand(rig, arm, Vector3(0, -1.12, 0.1))
	return (rig["hands"][arm] as Node3D).global_position


func _apply_flash(delta: float) -> void:
	var fl: float = float(b.get("flash", 0.0))
	if fl <= 0.0:
		return
	b["flash"] = maxf(fl - delta * 7.2, 0.0)
	for mi in rig["meshes"]:
		(mi as MeshInstance3D).set_instance_shader_parameter("flash", float(b.get("flash", 0.0)) * 0.05)


func _chest_pos() -> Vector3:
	return Vector3(0, floor_y + float(info["chest"]) * S, root_z + 0.1 * S)


# ------------------------------------------------------------------ cámara

## Encuadra dos alturas desde la misma perspectiva: el pelotón abajo y la cabeza al fondo.
## La cámara conserva la pista entre ambos y ajusta la apertura al formato de pantalla.
func camera(normal: Array) -> Array:
	if phase == "wait":
		return []
	var sx: float = m.squad_x
	var sz: float = m.squad_z
	var close := 1.0 - smoothstep(45.0, 155.0, sz - root_z)
	var dolly := lerpf(16.0, 23.0, close)
	var pos := Vector3(sx * 0.22 + _approach_side() * (1.0 - close) * 1.55, lerpf(6.0, 9.0, close), sz + dolly)
	var top := floor_y + S * float(info["height"])
	var face_z := root_z + S * float(info["face_z"])
	if phase == "roar":
		top += S * 0.09 * smoothstep(0.0, 0.55, pt) * (1.0 - smoothstep(2.5, 3.4, pt))
	elif phase == "dead":
		var fall := smoothstep(0.4, 2.2, dead_t)
		top = lerpf(top, floor_y + S * 0.36, fall)
		face_z -= S * 0.95 * fall
		if rig.has("couture"):
			pos.x += 2.6 * sin(PI * clampf(dead_t / 2.4, 0.0, 1.0))
			pos.y += 3.0 * fall
	var upper := atan2(top - pos.y, maxf(pos.z - face_z, 1.0))
	var lower := atan2(-pos.y, dolly - 1.5)
	var pitch := lerpf(lower, upper, 0.55)
	var look := Vector3(sx * 0.12, pos.y + tan(pitch) * 32.0, pos.z - 32.0)
	var aspect: float = m.get_viewport().get_visible_rect().size.aspect()
	var vertical_half := maxf((upper - lower) * 0.66, deg_to_rad(24.0))
	var horizontal_fov := rad_to_deg(2.0 * atan(tan(vertical_half) * aspect))
	var fov := clampf(maxf(horizontal_fov, lerpf(34.0, 48.0, close)), 34.0, 116.0)
	var blend := smoothstep(0.0, 1.35, it)
	return [(normal[0] as Vector3).lerp(pos, blend), (normal[1] as Vector3).lerp(look, blend),
		lerpf(float(normal[2]), fov, blend)]


func _sound(name: String, vol: float, pitch: float) -> void:
	if m.sfx.has(name):
		m.sfx.play(name, vol, pitch)
		return
	match name:
		"titan_paso":
			m.sfx.play("boom", vol - 2.0, pitch * 0.55)
		"titan_golpe", "titan_caida", "titan_bloque":
			m.sfx.play("boom", vol, pitch * 0.7)
		"titan_madera":
			m.sfx.play("derrumbe", vol, pitch)
		"titan_rugido", "titan_rugido_corto", "titan_rugido_muere":
			m.sfx.play("rugido", vol, pitch * 0.72)
		"titan_carga":
			m.sfx.play("growl2", vol, pitch * 0.6)
		"titan_lanza":
			m.sfx.play("zarpazo", vol, pitch * 0.7)
