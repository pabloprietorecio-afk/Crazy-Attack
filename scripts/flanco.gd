class_name Flanco
extends RefCounted
## Ataque por el flanco (idea de Pablo, 6 dic): de vez en cuando (como mucho una vez por misión,
## y no en todas) el gigante del rincón se planta junto a la pista. La cámara se va a primer
## plano, al frente de la tropa, y el juego cambia un momento: en vez de mover el pelotón se
## monta un cañón y se apuntan sus disparos automáticos con un joystick. Hay una cuenta atrás: si no se le tumba a tiempo,
## golpea la pista y se lleva soldados. Al tumbarlo (o tras el golpe) la cámara vuelve atrás y
## la marcha sigue como siempre.
##
## Todo vive aquí para no tocar main.gd más que en cinco enganches (setup_level, _process,
## _input, _update_camera y el giro de los soldados en _sync_soldiers).

const TRACK_HALF := 4.0
# segundos de la cuenta atrás y segundos de fuego perfecto que hacen falta, por dificultad
const LIMIT := [14.0, 13.0, 12.0, 11.0, 10.5]
const KILL_T := [4.2, 5.2, 6.2, 7.0, 7.6]
# parte del pelotón que se lleva el golpe si se acaba el tiempo
const HIT_LOSS := [0.2, 0.28, 0.35, 0.42, 0.47]
const BULLET_V := 55.0
const CANNON_RATE := 2.8
const AIM_WIDTHS_PER_SECOND := 0.80

enum { IDLE, INTRO, FIGHT, WON, SLAM, DONE }

var m: Node            # main.gd
var phase: int = DONE
var at_z: float = 0.0  # el pelotón llega aquí y empieza (si no hay peluches encima)
var tt: float = 0.0    # tiempo dentro de la fase
var left: float = 0.0  # cuenta atrás
var cb: float = 0.0    # mezcla de la cámara (0 vista normal, 1 primer plano)
var side: float = 1.0
var g: Dictionary = {}           # el gigante (mismo formato que los de los lados)
var weak: Array = []             # {mark: Node3D, vis: MeshInstance3D, mat, hp, max, name, dead, flash}
var aim := Vector2(-1, -1)       # mira en pantalla
var aim_goal := Vector2(-1, -1)  # adonde la lleva el dedo (o el bot)
var fire_acc: float = 0.0
var shots: Array = []            # {p, v, life, wi, end}
var mira: Control
var stick: AimStick
var pointer: int = -2 # -2 libre, -1 ratón, 0 o más toque
var cannon: Node3D
var barrel: Node3D
var crew: Array[Dictionary] = []
var count_lbl: Label
var hint_lbl: Label
var _tick: int = -1
var _bot_t: float = 0.0
var _calm: float = 0.0
var no_bot_aim: bool = false   # solo pruebas: el bot no apunta (para ver el golpe)
var base_y: float = 0.0
var _arm_rest: Array = []
var _ring_shader: Shader


func _init(main: Node) -> void:
	m = main


# ------------------------------------------------------------ plan del nivel

## ¿Habrá ataque por el flanco en esta misión, y dónde? Dado propio (no mueve el trazado).
func plan() -> void:
	clear()
	var lv: int = int(m.level)
	var r := RandomNumberGenerator.new()
	r.seed = lv * 92821 + int(m._dl()) * 37 + int(m.seed_offset) * 613
	phase = DONE
	# las misiones múltiplo de 5 son de titán: ese susto va solo
	if lv < 2 or lv % 5 == 0:
		return
	# no en todas: la primera vez en la misión 2, luego más o menos en 3 de cada 5
	if lv != 2 and r.randf() > 0.6:
		return
	var ll: float = float(m.level_len)
	var best: float = 0.0
	# lejos de los gigantes que asoman por los lados: dos sustos a la vez no se leen
	for k in 6:
		var z: float = -ll * r.randf_range(0.4, 0.66)
		var ok: bool = true
		for gg in m.giants:
			if absf(float(gg["z"]) - z) < 40.0:
				ok = false
		if ok:
			best = z
			break
	if best == 0.0:
		return
	at_z = best
	phase = IDLE


func clear() -> void:
	_remove_cannon()
	if not g.is_empty() and g.has("node") and is_instance_valid(g["node"]):
		(g["node"] as Node3D).queue_free()
	if not g.is_empty() and g.has("zone") and is_instance_valid(g["zone"]):
		(g["zone"] as Node3D).queue_free()
	g = {}
	for w in weak:
		if is_instance_valid(w["vis"]):
			(w["vis"] as Node3D).queue_free()
	weak.clear()
	shots.clear()
	cb = 0.0
	_ui(false)
	phase = DONE


func busy() -> bool:
	return phase == INTRO or phase == FIGHT or phase == WON or phase == SLAM


# ------------------------------------------------------------ bucle

## Un fotograma. Devuelve true mientras el ataque ocupa la partida (main se salta lo demás).
func step(delta: float) -> bool:
	if phase == IDLE:
		# hace falta un momento de calma (nada encima ni muriendo cerca) antes de empezar
		if float(m.squad_z) <= at_z and _clear_ahead():
			_calm += delta
			if _calm >= 1.2:
				_start()
		else:
			_calm = 0.0
		if phase == IDLE and float(m.squad_z) < -float(m.level_len) * 0.82:
			phase = DONE   # no hubo hueco: esta misión se queda sin él
		return busy()
	if not busy():
		return false
	tt += delta
	m.march = 0.0
	_step_giant(delta)
	_step_weak(delta)
	_step_aim(delta)
	_step_shots(delta)
	match phase:
		INTRO:
			_assemble_cannon()
			cb = _ease_io(clampf(tt / 1.1, 0.0, 1.0))
			if tt >= 1.25:
				phase = FIGHT
				tt = 0.0
				_ui(true)
				m.hud.shout_text("¡APUNTA CON EL JOYSTICK!", Hud.C_YELLOW, 52)
				m.sfx.voice("huh", 0.0, 0.0)
		FIGHT:
			cb = 1.0
			left = maxf(left - delta, 0.0)
			_fire(delta)
			_update_ui()
			var sec: int = int(ceil(left))
			if sec != _tick and sec <= 3 and sec > 0:
				m.sfx.play("click", 2.0, 1.6 + 0.2 * float(3 - sec))
				m._vibrate(25)
			_tick = sec
			if left <= 0.0:
				_slam_start()
		WON:
			cb = 1.0 - _ease_io(clampf((tt - 0.9) / 1.2, 0.0, 1.0))
			if tt >= 2.2:
				_finish()
		SLAM:
			cb = 1.0 - _ease_io(clampf((tt - 1.1) / 1.2, 0.0, 1.0))
			if tt >= 2.4:
				_finish()
	return true


func _clear_ahead() -> bool:
	if bool(m.horde_contact) or bool(m.squad_engaged):
		return false
	var sz: float = m.squad_z
	for zb in m.zombies:
		if zb["dead"]:
			continue
		var dz: float = sz - float((zb["pos"] as Vector3).z)
		if dz > -8.0 and dz < 30.0:
			return false
	# osos rodando, bolas que caen o aviones encima: espera a que pasen
	if not m.sky_drops.is_empty() or not m.planes.is_empty():
		return false
	for ro in m.rollers:
		if not ro["dead"]:
			return false
	# una puerta justo delante taparía al gigante
	for gt in m.gates:
		if gt["used"]:
			continue
		var gd: float = sz - float(gt["z"])
		if gd > -2.0 and gd < 15.0:
			return false
	for gg in m.giants:
		var st: int = gg["state"]
		if st == 1 or st == 2:
			return false
	return true


func _ease_io(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


# ------------------------------------------------------------ el gigante

func _start() -> void:
	phase = INTRO
	tt = 0.0
	var dl: int = m._dl()
	left = float(LIMIT[dl])
	_tick = -1
	side = 1.0 if float(m.squad_x) <= 0.0 else -1.0   # sale por el lado contrario: hay que girarse
	var gz: float = float(m.squad_z) - 9.5
	# el gigante del rincón: se monta igual que los de los lados (su aspecto, su rugido)
	g = {"z": gz, "side": side, "look": m._giant_look(1), "state": 0, "t": 0.0, "pos": Vector3.ZERO,
		"dead": false, "hp": 1.0, "max": 1.0, "r": 1.3, "giant": true, "squash": 0.0, "flash": 0.0}
	m._giant_rise(g)
	g["side"] = side
	g["z"] = gz
	g["state"] = 0   # fuera de la lista de blancos normales
	var node: Node3D = g["node"]
	var sc: float = node.scale.x
	# entero por encima de la pista (no solo asomando) y más cerca que los de los lados
	base_y = float(g["peek_y"]) + 1.6
	node.position = Vector3(side * (TRACK_HALF + 3.3), base_y - 14.0, gz)
	var to: Vector3 = Vector3(float(m.squad_x), 0.0, float(m.squad_z)) - node.position
	node.rotation = Vector3(0.0, atan2(to.x, to.z), 0.0)
	node.scale = Vector3.ONE * sc * 1.08
	var rig: Dictionary = g["rig"]
	_arm_rest.clear()
	for a in rig["arms"]:
		_arm_rest.append((a as Node3D).rotation)
	# los proyectiles que volaban se quedan quietos en el aire: fuera
	m.b_pos.clear()
	m.b_vel.clear()
	m.b_life.clear()
	m.b_dmg.clear()
	m.b_col.clear()
	m.b_sp.clear()
	m.bullets_mm.multimesh.visible_instance_count = 0
	shots.clear()
	fire_acc = 0.0
	_make_cannon()
	m.sfx.play("rugido", 2.0, 0.66)
	m.sfx.play("thud", 2.0, 0.5)
	m.shake = maxf(float(m.shake), 0.5)
	m._vibrate(90)
	# puntos débiles en cuanto está en su sitio (las cuentas necesitan el gigante ya de pie)
	node.position.y = base_y
	# todos con la misma talla en pantalla: la coronilla, entre 7,5 y 9 m sobre la pista
	var top: float = _aabb(node, []).end.y
	if top > 9.0:
		base_y -= top - 9.0
	elif top < 7.5:
		base_y += 7.5 - top
	node.position.y = base_y
	_make_weak_points()
	node.position.y = base_y - 14.0
	var sp: Vector2 = m._screen(Vector3(side * 3.0, 1.5, gz))
	if sp.x >= 0.0:
		m.hud.float_text("¡POR EL FLANCO!", sp, Hud.C_LOSS, Hud.F_H1, 90.0)
	aim = Vector2(-1, -1)


func _step_giant(delta: float) -> void:
	if g.is_empty() or not is_instance_valid(g.get("node")):
		return
	var node: Node3D = g["node"]
	var rig: Dictionary = g["rig"]
	var arms: Array = rig["arms"]
	var t: float = m.t
	match phase:
		INTRO:
			var up: float = ease(clampf(tt / 0.85, 0.0, 1.0), 0.35)
			node.position.y = lerpf(base_y - 14.0, base_y, up)
			if tt < 0.85 and int(tt * 30.0) % 3 == 0:
				Fx.smoke(m.level_root, Vector3(side * (TRACK_HALF + 1.2), 0.3, float(g["z"])), 3)
		FIGHT:
			# amenaza: se balancea, abre la boca y va levantando los brazos según se acaba el tiempo
			var lim: float = float(LIMIT[m._dl()])
			var wind: float = clampf(1.0 - left / lim, 0.0, 1.0)
			node.position.y = base_y + sin(t * 2.2) * 0.25
			node.rotation.z = sin(t * 1.3) * 0.04 + side * (float(g.get("reel", 0.0)) - 0.09 * wind * wind)
			node.rotation.x = -0.12 * wind * wind
			g["reel"] = lerpf(float(g.get("reel", 0.0)), 0.0, minf(delta * 5.0, 1.0))
			for i in arms.size():
				var a: Node3D = arms[i]
				var hurt: bool = _hand_dead(i)
				var rx: float = lerpf(-1.4, -2.9, wind * wind) + sin(t * 3.0 + float(i)) * 0.12
				if hurt:
					rx = lerpf(a.rotation.x, 0.35, minf(delta * 3.0, 1.0))
				a.rotation.x = lerpf(a.rotation.x, rx, minf(delta * 6.0, 1.0))
				a.rotation.z = (-1.0 if i == 0 else 1.0) * (0.3 + 0.1 * sin(t * 2.0 + float(i)))
			if rig.has("jaw") and rig["jaw"] != null:
				(rig["jaw"] as Node3D).rotation.x = 0.25 + 0.3 * absf(sin(t * 2.6)) + 0.3 * wind
			if rig.has("neck") and rig["neck"] != null:
				(rig["neck"] as Node3D).rotation.x = -0.15 * wind + sin(t * 1.7) * 0.05
		WON:
			# tumbado: se tambalea hacia atrás y se hunde por el borde
			var k: float = clampf(tt / 1.3, 0.0, 1.0)
			node.rotation.z = -side * 0.55 * k * k
			node.rotation.x = -0.35 * k
			node.position.y = lerpf(base_y, base_y - 16.0, k * k * k)
			for a in arms:
				(a as Node3D).rotation.x = lerpf((a as Node3D).rotation.x, -2.6, minf(delta * 4.0, 1.0))
		SLAM:
			# manotazo sobre la pista: los brazos caen de golpe, luego se retira
			var k2: float = clampf(tt / 0.16, 0.0, 1.0)
			var follow := 1.0 - smoothstep(0.23, 0.75, tt)
			for i in arms.size():
				if not _hand_dead(i):
					(arms[i] as Node3D).rotation.x = lerpf(-1.5, lerpf(-3.0, -0.6, k2 * k2), follow)
			node.rotation.x = lerpf(-0.12, 0.25, k2) * follow
			node.rotation.z = side * lerpf(-0.09, 0.12, k2) * follow
			if not g.get("hit", false) and k2 >= 1.0:
				g["hit"] = true
				_slam_hit()
			if tt > 1.0:
				var down: float = clampf((tt - 1.0) / 1.0, 0.0, 1.0)
				node.position.y = lerpf(base_y, base_y - 16.0, down * down)
	# destello al recibir disparos
	var fl: float = maxf(float(g["flash"]) - delta * 7.0, 0.0)
	if fl > 0.0 or fl != float(g["flash"]):
		for mi in rig["meshes"]:
			(mi as MeshInstance3D).set_instance_shader_parameter("flash", fl * 0.08)
	g["flash"] = fl


func _hand_dead(i: int) -> bool:
	for w in weak:
		if w["dead"] and int(w.get("arm", -1)) == i:
			return true
	return false


# ------------------------------------------------------------ puntos débiles

## Cabeza, pecho y la mano del lado de la pista: se calculan con la caja de cada parte del
## gigante, así valen para todos (oso, robot, tiburón, grapadora...).
func _make_weak_points() -> void:
	weak.clear()
	var rig: Dictionary = g["rig"]
	var node: Node3D = g["node"]
	var cam_p: Vector3 = Vector3(float(m.squad_x), 2.0, float(m.squad_z) + 2.0)
	var arms: Array = rig["arms"]
	var neck: Node3D = rig.get("neck")
	var hip: Node3D = rig.get("hip", node)
	if hip == null:
		hip = node
	var excl: Array = arms.duplicate()
	if neck != null:
		excl.append(neck)
	# pecho
	var body: AABB = _aabb(hip, excl)
	if body.size == Vector3.ZERO:
		body = _aabb(node, [])
	var whole: AABB = _aabb(node, [])
	var hh: float = whole.size.y
	var c: Vector3 = body.get_center()
	c.y = lerpf(body.position.y, body.end.y, 0.58)
	_add_weak(hip, _front(c, body, cam_p), "PECHO", 1.15, -1)
	# cabeza
	if neck != null:
		var hb: AABB = _aabb(neck, [])
		if hb.size != Vector3.ZERO:
			var hc: Vector3 = hb.get_center()
			hc.y = lerpf(hb.position.y, hb.end.y, 0.6)
			_add_weak(neck, _front(hc, hb, cam_p), "CABEZA", 0.95, -1)
	# mano del lado de la pista (la más cerca del pelotón)
	var best: int = -1
	var bd: float = 1e9
	for i in arms.size():
		var d: float = (arms[i] as Node3D).global_position.distance_to(cam_p)
		if d < bd:
			bd = d
			best = i
	if best >= 0:
		var ab: AABB = _aabb(arms[best], [])
		if ab.size != Vector3.ZERO:
			var sh: Vector3 = (arms[best] as Node3D).global_position
			# la punta del brazo: la esquina de la caja más lejos del hombro
			var far := sh
			for k in 8:
				var cc: Vector3 = ab.get_endpoint(k)
				if cc.distance_to(sh) > far.distance_to(sh):
					far = cc
			# a media altura del brazo: la punta se sale de la pantalla en los gigantes anchos
			var tip: Vector3 = sh.lerp(far, 0.55)
			_add_weak(arms[best], tip, "BRAZO", 0.85, best)
	if weak.size() < 2:
		# rig raro: un segundo punto en lo alto del cuerpo
		var top: Vector3 = whole.get_center()
		top.y = whole.position.y + hh * 0.8
		_add_weak(node, _front(top, whole, cam_p), "CABEZA", 0.95, -1)
	# vida: segundos de fuego perfecto del pelotón que lleva, repartidos entre los puntos
	var total: float = maxf(float(m.dps()) * float(KILL_T[m._dl()]), 9.0)
	var wsum: float = 0.0
	for w in weak:
		wsum += float(w["wt"])
	for w in weak:
		w["hp"] = total * float(w["wt"]) / wsum
		w["max"] = w["hp"]


func _front(c: Vector3, box: AABB, toward: Vector3) -> Vector3:
	var d: Vector3 = toward - c
	d.y = 0.0
	if d.length() < 0.01:
		return c
	d = d.normalized()
	var rad: float = minf(box.size.x, box.size.z) * 0.42
	return c + d * rad


func _aabb(n: Node, excl: Array) -> AABB:
	var out := AABB()
	var first: bool = true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur != n and excl.has(cur):
			continue
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = cur
			var b: AABB = mi.global_transform * mi.get_aabb()
			if first:
				out = b
				first = false
			else:
				out = out.merge(b)
		for ch in cur.get_children():
			stack.append(ch)
	return out


func _add_weak(attach: Node3D, wp: Vector3, nm: String, wt: float, arm: int) -> void:
	var mark := Node3D.new()
	attach.add_child(mark)
	mark.global_position = wp
	var vis := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	vis.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = _shader()
	mat.set_shader_parameter("hp", 1.0)
	vis.material_override = mat
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.level_root.add_child(vis)
	vis.global_position = wp
	weak.append({"mark": mark, "vis": vis, "mat": mat, "hp": 1.0, "max": 1.0, "name": nm, "dead": false,
		"flash": 0.0, "wt": wt, "arm": arm, "pop": 0.0})


## Diana que brilla encima del punto débil: siempre de cara a la cámara y por delante del
## gigante; aro que late y gira, núcleo caliente y un arco con la vida que le queda.
func _shader() -> Shader:
	if _ring_shader != null:
		return _ring_shader
	_ring_shader = Shader.new()
	_ring_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform float hp = 1.0;
uniform float flash = 0.0;
uniform float on = 0.0;
uniform float pop = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float tm = TIME;
	float beat = 0.5 + 0.5 * sin(tm * 7.0);
	// núcleo caliente
	float core = exp(-r * r * 26.0) * (1.4 + 0.6 * beat);
	float halo = exp(-r * r * 5.0) * 0.35;
	// aro que late
	float rr = 0.52 + 0.04 * beat - 0.12 * pop;
	float ring = smoothstep(0.045, 0.0, abs(r - rr));
	// cuatro marcas que giran
	float ang = mod(a + tm * 1.6, 1.5707963) - 0.785398;
	float ticks = smoothstep(0.16, 0.06, abs(ang)) * smoothstep(0.05, 0.0, abs(r - 0.72)) * 1.2;
	ticks *= step(abs(r - 0.72), 0.09);
	// arco de vida por fuera
	float frac = fract(-a / 6.2831853 + 0.25);
	float arc = smoothstep(0.035, 0.0, abs(r - 0.86)) * step(frac, hp);
	vec3 hot = mix(vec3(1.0, 0.85, 0.25), vec3(1.0, 0.28, 0.12), 1.0 - hp);
	vec3 aimc = vec3(0.55, 1.0, 0.35);
	vec3 col = hot * (core * 2.2 + halo) + mix(hot, aimc, on) * (ring * 1.6 + ticks) + vec3(0.6, 1.0, 0.5) * arc * 1.3;
	col += vec3(1.0) * flash * exp(-r * r * 6.0) * 2.0;
	float al = clamp(core + halo + ring + ticks + arc, 0.0, 1.0) * (1.0 - pop);
	ALBEDO = col * al;
	ALPHA = 1.0;
}
"""
	return _ring_shader


func _step_weak(delta: float) -> void:
	# Conserva el punto de impacto en el modelo y separa las dianas en pantalla.
	var cam: Camera3D = m.cam
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	var placed: Array[Vector2] = []
	var lower := Vector2(vs.x * 0.1, vs.y * 0.20)
	var upper := Vector2(vs.x * 0.9, vs.y * 0.68)
	var gap: float = minf(vs.x * 0.23, vs.y * 0.14)
	for w in weak:
		if phase != FIGHT or w["dead"]:
			continue
		var mark: Node3D = w["mark"]
		var pos: Vector2 = cam.unproject_position(mark.global_position).clamp(lower, upper)
		var best := pos
		var cost := INF
		for offset in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
				Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var candidate: Vector2 = (pos + offset * gap).clamp(lower, upper)
			var score: float = candidate.distance_to(pos)
			for other in placed:
				score += maxf(gap - candidate.distance_to(other), 0.0) * 50.0
			if score < cost:
				cost = score
				best = candidate
		placed.append(best)
		var depth: float = (cam.global_transform.affine_inverse() * mark.global_position).z
		var vis: MeshInstance3D = w["vis"]
		var distance := maxf(-depth, 4.0)
		vis.global_position = cam.project_position(best, distance)
		var radius_world := vis.global_position.distance_to(cam.project_position(best + Vector2(gap * 0.53, 0), distance))
		w["scale"] = clampf(radius_world / 1.3, 0.25, 1.0)
		w["aim_radius"] = gap * 0.53
	for w in weak:
		var vis: MeshInstance3D = w["vis"]
		if not is_instance_valid(vis):
			continue
		var mark: Node3D = w["mark"]
		if phase == INTRO and is_instance_valid(mark):
			vis.global_position = mark.global_position
		var fl: float = maxf(float(w["flash"]) - delta * 6.0, 0.0)
		w["flash"] = fl
		var mat: ShaderMaterial = w["mat"]
		mat.set_shader_parameter("flash", fl)
		mat.set_shader_parameter("hp", float(w["hp"]) / maxf(float(w["max"]), 0.001))
		mat.set_shader_parameter("on", 1.0 if _aimed() == w else 0.0)
		if w["dead"]:
			var pp: float = minf(float(w["pop"]) + delta * 3.0, 1.0)
			w["pop"] = pp
			mat.set_shader_parameter("pop", pp)
			vis.scale = Vector3.ONE * float(w.get("scale", 1.0)) * (1.0 + pp * 1.2)
			if pp >= 1.0:
				vis.visible = false
		elif phase != FIGHT and phase != INTRO:
			vis.visible = false
		else:
			vis.scale = Vector3.ONE * (0.4 + 0.6 * clampf(tt / 0.6, 0.0, 1.0) if phase == INTRO else float(w.get("scale", 1.0)))


# ------------------------------------------------------------ mira y disparo

## Se llama antes de la GUI. Solo consume el gesto que empieza en el mando.
func input(event: InputEvent) -> bool:
	if phase != FIGHT or not is_instance_valid(stick) or not stick.is_visible_in_tree():
		return false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		return _stick_press(touch.index, touch.position, touch.pressed and not touch.canceled)
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if pointer == drag.index:
			_set_stick(_stick_local(drag.position))
			return true
		return false
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		# La copia del toque no debe llegar a un botón del HUD bajo el mando.
		return pointer >= 0
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			return _stick_press(-1, button.position, button.pressed)
	elif event is InputEventMouseMotion and pointer == -1:
		_set_stick(_stick_local((event as InputEventMouseMotion).position))
		return true
	return false


func _stick_local(pos: Vector2) -> Vector2:
	return stick.get_global_transform_with_canvas().affine_inverse() * pos


func _stick_press(id: int, pos: Vector2, pressed: bool) -> bool:
	if pressed and pointer == -2:
		var local := _stick_local(pos)
		if local.distance_to(stick.size * 0.5) <= AimStick.RADIUS:
			pointer = id
			stick.origin = local
			_set_stick(local)
			return true
	elif not pressed and pointer == id:
		cancel_aim_input()
		return true
	return false


func cancel_aim_input() -> void:
	pointer = -2
	if is_instance_valid(stick):
		stick.axis = Vector2.ZERO
		stick.origin = stick.size * 0.5
		stick.queue_redraw()


func _set_stick(local: Vector2) -> void:
	# Como en identificación 3D, el centro acompaña al dedo al superar el radio.
	var offset := (local - stick.origin).limit_length(AimStick.RADIUS)
	stick.origin = local - offset
	stick.axis = offset / AimStick.RADIUS
	stick.queue_redraw()


func _step_aim(delta: float) -> void:
	if phase != FIGHT:
		return
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	var lower := Vector2(32.0, vs.y * 0.14)
	var upper := Vector2(vs.x - 32.0, vs.y * 0.76)
	if aim.x < 0.0:
		aim = vs * Vector2(0.5, 0.58)
		aim_goal = aim
	if bool(m.autoplay) and not no_bot_aim:
		_bot_aim(delta)
		aim = aim.lerp(aim_goal.clamp(lower, upper), minf(delta * 22.0, 1.0))
	elif stick != null:
		# Misma curva y umbral de reposo que _joy_vel y move_camera en el entrenamiento.
		var control := stick.axis * stick.axis.length()
		if control.length_squared() > 0.001:
			var movement := control * minf(vs.x, vs.y) * AIM_WIDTHS_PER_SECOND
			aim = (aim + movement * delta).clamp(lower, upper)
		aim_goal = aim
	if mira:
		mira.position = aim - mira.size * 0.5
		mira.set("hot", _aimed() != null)
		mira.queue_redraw()


## Pruebas: el bot lleva la mira al primer punto que quede, con algo de retraso y temblor
func _bot_aim(delta: float) -> void:
	_bot_t -= delta
	for w in weak:
		if w["dead"]:
			continue
		var sp: Vector2 = m._screen((w["vis"] as Node3D).global_position)
		var vs: Vector2 = m.get_viewport().get_visible_rect().size
		if sp.x < 0.0 or sp.x > vs.x or sp.y < 0.0 or sp.y > vs.y:
			continue
		var err: float = float(m.bot_error)
		if _bot_t <= 0.0:
			_bot_t = 0.25
			aim_goal = sp + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (20.0 + 140.0 * err)
		aim_goal = aim_goal.move_toward(sp, delta * 260.0)
		return


## El punto débil que tiene la mira encima (o null)
func _aimed() -> Variant:
	if phase != FIGHT or aim.x < 0.0:
		return null
	var best: Variant = null
	var bd: float = 1e9
	for w in weak:
		if w["dead"]:
			continue
		var wp: Vector3 = (w["vis"] as Node3D).global_position
		var sp: Vector2 = m._screen(wp)
		if sp.x < 0.0:
			continue
		var rad: float = float(w.get("aim_radius", 40.0))
		var d: float = sp.distance_to(aim)
		if d < rad and d < bd:
			bd = d
			best = w
	return best


func _fire(delta: float) -> void:
	if int(m.count) <= 0 or aim.x < 0.0:
		return
	var tgt: Variant = _aimed()
	var cam: Camera3D = m.cam
	var to: Vector3
	if tgt != null:
		to = (tgt["vis"] as Node3D).global_position
	else:
		var giant: Node3D = g["node"]
		var depth: float = (cam.global_transform.affine_inverse() * giant.global_position).z
		to = cam.project_position(aim, maxf(-depth, 4.0))
	var pivot := cannon.global_position + Vector3.UP * 0.8
	var direction := (to - pivot).normalized()
	if absf(direction.dot(Vector3.UP)) < 0.99:
		barrel.global_basis = Basis.looking_at(direction, Vector3.UP)
	barrel.global_position = pivot + direction * 0.78
	fire_acc += delta * CANNON_RATE
	while fire_acc >= 1.0:
		fire_acc -= 1.0
		var from := pivot + direction * 1.7
		var v := (to - from).normalized() * BULLET_V
		shots.append({"p": from, "v": v, "life": from.distance_to(to) / BULLET_V,
			"w": tgt, "d": float(m.dps()) / CANNON_RATE, "end": to})
		m.fx.emit(from, Fx.K_SPARK, [Color(3.0, 2.4, 0.8)], 4, 0.0, 1.0, 0.08, 0.0, 0.0, 2.2, 0.0)
		m.sfx.play("flank_cannon", -6.0)


func _make_cannon() -> void:
	cannon = Node3D.new()
	m.level_root.add_child(cannon)
	cannon.position = Vector3(float(m.squad_x) + side * 0.75, 0.05, float(m.squad_z) - 0.8)
	var carriage := BoxMesh.new()
	carriage.size = Vector3(1.05, 0.55, 1.3)
	_cannon_part(carriage, Vector3.UP * 0.3, Color("#5D6842"))
	for x in [-0.62, 0.62]:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.35
		wheel.bottom_radius = 0.35
		wheel.height = 0.24
		var part := _cannon_part(wheel, Vector3(x, 0.35, 0.0), Color("#35382E"))
		part.rotation.z = PI * 0.5
	var tube := CylinderMesh.new()
	tube.top_radius = 0.23
	tube.bottom_radius = 0.34
	tube.height = 1.9
	barrel = Node3D.new()
	var tube_part := _cannon_part(tube, Vector3.ZERO, Color("#64715E"))
	cannon.add_child(barrel)
	tube_part.reparent(barrel, false)
	tube_part.rotation.x = -PI * 0.5
	for i in mini(int(m.count), 3):
		var rig: Dictionary = MeshKit.toon_soldier_rig(0)
		var soldier: Node3D = rig["root"]
		cannon.add_child(soldier)
		soldier.position = Vector3((float(i) - 1.0) * 0.8, 0.0, 1.15)
		soldier.rotation.y = PI
		crew.append(rig)
	_assemble_cannon()


func _cannon_part(mesh: PrimitiveMesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	part.mesh = mesh
	part.material_override = material
	cannon.add_child(part)
	part.position = pos
	return part


func _assemble_cannon() -> void:
	var build := smoothstep(0.15, 0.9, tt)
	for part in cannon.get_children():
		if part is MeshInstance3D or part == barrel:
			(part as Node3D).scale = Vector3.ONE * maxf(build, 0.001)
	barrel.position = Vector3(side * 0.6, 0.8 + (1.0 - build) * 0.45, -0.5)
	barrel.rotation.y = -side * 0.65
	for rig in crew:
		ToonPoses.pose(rig, "soldado", "shoot", fmod(tt * 3.2, 1.0))


func _remove_cannon() -> void:
	if is_instance_valid(cannon):
		cannon.queue_free()
	cannon = null
	barrel = null
	crew.clear()


func _step_shots(delta: float) -> void:
	var impacts: int = 0
	var i: int = shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		s["p"] = (s["p"] as Vector3) + (s["v"] as Vector3) * delta
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			var p: Vector3 = s["end"]
			var w: Variant = s["w"]
			if w != null and not w["dead"] and phase == FIGHT:
				_hit(w, float(s["d"]), p, impacts < 4)
			elif impacts < 4:
				# blindado: rebota sin hacer nada
				m.fx.emit(p, Fx.K_SPARK, [Color(2.2, 2.2, 2.4), Color(1.6, 1.4, 1.0)], 2, 1.0, 4.0, 0.12, -6.0, 0.3, 1.4, 1.0)
				if randf() < 0.15:
					m.sfx.play("clac", -14.0, randf_range(1.6, 2.2), 0.08)
			impacts += 1
			shots.remove_at(i)
		i -= 1
	# trazadoras con la misma malla de las balas del pelotón
	var mm: MultiMesh = m.bullets_mm.multimesh
	var n: int = mini(shots.size(), 160)
	mm.visible_instance_count = n
	var on: bool = _aimed() != null
	var tc: Color = Color(0.55, 1.0, 0.35) if on else Color(1.0, 0.55, 0.12)
	for k in n:
		var v: Vector3 = shots[k]["v"]
		var basis := Basis.looking_at(v.normalized(), Vector3.UP)
		mm.set_instance_transform(k, Transform3D(basis.scaled(Vector3(0.34, 1, 2.2)), (shots[k]["p"] as Vector3) - v.normalized() * 1.1))
		mm.set_instance_custom_data(k, tc)


func _hit(w: Dictionary, dmg: float, p: Vector3, show: bool) -> void:
	w["hp"] = float(w["hp"]) - dmg
	w["flash"] = 1.0
	g["flash"] = 1.0
	if show:
		m.fx.emit(p, Fx.K_PUFF, [Color("#F2EEE8"), Color("#FFB03B")], 2, 0.5, 2.5, 0.35, -3.0, 0.4, 0.7, 2.0)
		m.fx.emit(p, Fx.K_SPARK, [Color(4.0, 3.2, 1.4), Color(3.5, 3.5, 4.0)], 3, 1.0, 5.0, 0.16, 0.0, 0.0, 2.2, 1.0)
		m.sfx.play("fump", -10.0, randf_range(0.9, 1.1), 0.05)
	if float(w["hp"]) <= 0.0:
		_weak_broken(w)


func _weak_broken(w: Dictionary) -> void:
	w["dead"] = true
	w["hp"] = 0.0
	var p: Vector3 = (w["mark"] as Node3D).global_position
	Fx.confetti(m.level_root, p, MeshKit.STUFFING, 40, 1.4)
	Fx.sparks(m.level_root, p, Color("#FFB03B"), 34)
	Fx.smoke(m.level_root, p, 8)
	m.sfx.play("boom", -2.0, 1.3)
	m.sfx.play("roar", 0.0, 0.8)
	m.shake = maxf(float(m.shake), 0.35)
	m._vibrate(50)
	g["reel"] = 0.18
	var alive: int = 0
	for o in weak:
		if not o["dead"]:
			alive += 1
	var sp: Vector2 = m._screen(p)
	if alive == 0:
		_won()
	elif sp.x >= 0.0:
		m.hud.float_text(tr("¡%s!") % tr(String(w["name"])), sp + Vector2(0, -50), Hud.C_GAIN, Hud.F_H2, 80.0)
		m.sfx.voice("yeah", -2.0, 0.8)


# ------------------------------------------------------------ final

func _won() -> void:
	phase = WON
	if OS.has_environment("CA_DEBUG"):
		print("FLANCO tumbado nivel=", m.level, " quedaban=", snappedf(left, 0.1), "s pelotón=", m.count)
	tt = 0.0
	_ui(false)
	var node: Node3D = g["node"]
	var p: Vector3 = node.global_position + Vector3(0, 4.0, 0)
	Fx.confetti(m.level_root, p, MeshKit.STUFFING, 70, 1.8)
	Fx.firework(m.level_root, p + Vector3(0, 2.0, 0))
	m.sfx.play("rugido", 0.0, 0.85)
	m.sfx.play("gate_good", -2.0, 1.0)
	m.sfx.voice("hurra", 0.0, 0.0)
	m.kills = int(m.kills) + 1
	# premio: refuerzos que se suman al pelotón
	var bonus: int = maxi(2, int(ceil(float(m.count) * 0.1)))
	m.count = int(m.count) + bonus
	m.hud.shout_text(tr("¡ABATIDO!  +%d") % bonus, Color("#7DFF8A"), 64)
	m.shake = maxf(float(m.shake), 0.6)
	m._vibrate(120)


func _slam_start() -> void:
	phase = SLAM
	if OS.has_environment("CA_DEBUG"):
		print("FLANCO golpe nivel=", m.level, " pelotón=", m.count)
	tt = 0.0
	_ui(false)
	m.sfx.play("rugido", 3.0, 0.62)
	m.hud.shout_text("¡CUIDADO!", Hud.C_LOSS, 72)


func _slam_hit() -> void:
	var gz: float = float(m.squad_z) - 3.0
	var hp3 := Vector3(float(m.squad_x), 0.4, float(m.squad_z) - 1.0)
	m._break_road(float(m.squad_x) * 0.5 + side * 0.8, gz, side)
	Fx.smoke(m.level_root, hp3, 24)
	Fx.sparks(m.level_root, hp3, Color("#FFB03B"), 34)
	m.sfx.play("thud", 5.0, 0.5)
	m.sfx.play("boom", 2.0, 0.55)
	m.shake = maxf(float(m.shake), 1.0)
	m._vibrate(160)
	var before: int = m.count
	var lost: int = maxi(1, int(ceil(float(before) * float(HIT_LOSS[m._dl()]))))
	m.count = maxi(before - lost, 0)
	m._soldier_deaths(mini(before - int(m.count), 10))
	var sp: Vector2 = m._screen(Vector3(float(m.squad_x), 1.2, float(m.squad_z)))
	if sp.x >= 0.0:
		m.hud.float_text("-%d" % (before - int(m.count)), sp + Vector2(0, -60), Hud.C_LOSS, 96)
	m.sfx.voice("dolor", 0.0, 0.0)


func _finish() -> void:
	_ui(false)
	_remove_cannon()
	phase = DONE
	cb = 0.0
	if not g.is_empty() and is_instance_valid(g.get("node")):
		(g["node"] as Node3D).queue_free()
	if not g.is_empty() and is_instance_valid(g.get("zone")):
		(g["zone"] as Node3D).queue_free()
	for w in weak:
		if is_instance_valid(w["vis"]):
			(w["vis"] as Node3D).queue_free()
	weak.clear()
	shots.clear()
	m.bullets_mm.multimesh.visible_instance_count = 0
	m.hud.hide_boss()


# ------------------------------------------------------------ cámara

## Primer plano al frente de la tropa, de cara al gigante (mezclado con la vista de siempre)
func camera(desired: Vector3, look: Vector3, fov: float) -> Array:
	if cb <= 0.0 or g.is_empty() or not is_instance_valid(g.get("node")):
		return [desired, look, fov]
	var sx: float = m.squad_x
	var sz: float = m.squad_z
	var gz: float = g["z"]
	var cpos := Vector3(sx - side * 3.1, 3.4, sz + 5.2)
	var gl := Vector3(side * (TRACK_HALF + 2.2), 2.9, gz + 0.5)
	if phase == SLAM and tt > 0.12 and tt < 0.9:
		gl = gl.lerp(Vector3(sx, 0.5, sz - 3.0), 0.35)
	return [desired.lerp(cpos, cb), look.lerp(gl, cb), lerpf(fov, 64.0, cb)]


## Giro de los soldados hacia el gigante (radianes)
func soldier_yaw() -> float:
	if cb <= 0.0:
		return 0.0
	return -side * 0.75 * cb


# ------------------------------------------------------------ interfaz

class Mira extends Control:
	var hot: bool = false

	func _draw() -> void:
		var center := size * 0.5
		var radius := size.x * 0.29
		var ink := Color("#07101C")
		var color := Color("#A2FF70") if hot else Color("#55F3FF")
		draw_arc(center, radius, 0.0, TAU, 48, ink, 12.0, true)
		draw_arc(center, radius, 0.0, TAU, 48, color, 5.0, true)
		for k in 4:
			var dir := Vector2.RIGHT.rotated(k * PI * 0.5)
			var start := center + dir * (radius - 9.0)
			var end := center + dir * (radius + 14.0)
			draw_line(start, end, ink, 12.0, true)
			draw_line(start, end, color, 5.0, true)
		draw_circle(center, 8.0, ink, true, -1.0, true)
		draw_circle(center, 4.0, Color.WHITE, true, -1.0, true)


class AimStick extends Control:
	const RADIUS := Entrenamiento.JOY_R
	var origin := Vector2.ZERO
	var axis := Vector2.ZERO
	var cue_time := 0.0

	func _draw() -> void:
		var center := origin
		var radius := RADIUS
		var rim := Color("#55F3FF")
		draw_circle(center, radius + 3.0, Color("#07101C"), true, -1.0, true)
		if cue_time < 2.0:
			var pulse := 0.5 + 0.5 * cos(cue_time * TAU * 1.5)
			draw_arc(center, radius + 5.0, 0.0, TAU, 64, Color(1.0, 0.88, 0.24, pulse), 7.0, true)
		draw_circle(center, radius, Color("#173247"), true, -1.0, true)
		draw_arc(center, radius - 3.0, 0.0, TAU, 64, rim, 5.0, true)
		for k in 4:
			var dir := Vector2.RIGHT.rotated(k * PI * 0.5)
			draw_line(center + dir * radius * 0.67, center + dir * radius * 0.85, rim, 4.0, true)
		var thumb := center + axis * radius
		draw_circle(thumb, radius * 0.40, Color("#07101C"), true, -1.0, true)
		draw_circle(thumb, radius * 0.34, Color("#E0FAFF"), true, -1.0, true)


func _ui(on: bool) -> void:
	var hud: Node = m.hud
	if hud == null:
		return
	if on:
		if not is_instance_valid(stick):
			stick = AimStick.new()
			stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stick.z_index = 24
			hud.add_child(stick)
			stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		var diameter := 2.0 * AimStick.RADIUS
		stick.offset_left = m.hud._safe_side + 16.0
		stick.offset_right = stick.offset_left + diameter
		stick.offset_bottom = minf(-166.0, m.hud.weapons.offset_top - 10.0)
		stick.offset_top = stick.offset_bottom - diameter
		cancel_aim_input()
		stick.cue_time = 0.0
		stick.queue_redraw()
		stick.show()
		if mira == null or not is_instance_valid(mira):
			mira = Mira.new()
			mira.size = Vector2(138, 138)
			mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mira.z_index = 25
			hud.add_child(mira)
		mira.visible = true
		if count_lbl == null or not is_instance_valid(count_lbl):
			count_lbl = Label.new()
			var ls := LabelSettings.new()
			ls.font_size = Hud.F_TITLE
			ls.font_color = Color.WHITE
			ls.outline_size = 18
			ls.outline_color = Color(0.1, 0.05, 0.1)
			ls.shadow_size = 6
			ls.shadow_color = Color(0, 0, 0, 0.5)
			count_lbl.label_settings = ls
			count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			count_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
			count_lbl.offset_top = 250
			count_lbl.offset_bottom = 370
			count_lbl.pivot_offset = Vector2(360, 60)
			count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud.add_child(count_lbl)
		count_lbl.visible = false   # sale cuando se va el grito de la entrada
		if hint_lbl == null or not is_instance_valid(hint_lbl):
			hint_lbl = Label.new()
			var ls2 := LabelSettings.new()
			ls2.font_size = Hud.F_BODY
			ls2.font_color = Hud.C_YELLOW
			ls2.outline_size = 10
			ls2.outline_color = Color(0.1, 0.05, 0.1)
			hint_lbl.label_settings = ls2
			hint_lbl.text = "Apunta con el joystick"
			hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			hint_lbl.offset_top = -390
			hint_lbl.offset_bottom = -345
			hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud.add_child(hint_lbl)
		hint_lbl.visible = true
	else:
		cancel_aim_input()
		for c in [mira, count_lbl, hint_lbl, stick]:
			if c != null and is_instance_valid(c):
				(c as Control).visible = false


func _update_ui() -> void:
	if stick.cue_time < 2.0:
		stick.cue_time = tt
		stick.queue_redraw()
	if count_lbl:
		count_lbl.visible = tt > 1.0
		var sec: int = int(ceil(left))
		count_lbl.text = str(sec)
		var urgent: bool = left <= 3.0
		count_lbl.label_settings.font_color = Hud.C_LOSS if urgent else Color.WHITE
		var fr: float = left - floorf(left)
		count_lbl.scale = Vector2.ONE * (1.0 + (0.25 * fr * fr if urgent else 0.0))
	if hint_lbl:
		hint_lbl.visible = tt < 4.0
	var hp: float = 0.0
	var mx: float = 0.0
	for w in weak:
		hp += maxf(float(w["hp"]), 0.0)
		mx += float(w["max"])
	m.hud.set_boss("¡POR EL FLANCO!", hp / maxf(mx, 0.001))
