class_name ToonPoses
extends RefCounted
## Poses de los personajes de dibujos animados en 3D para hornear sus hojas de sprites
## (tools/toon/bake3d.gd) y para la vista previa. u va de 0 a 1 a lo largo de la animación.


static func _reset(rig: Dictionary, hip_y: float) -> void:
	var hip: Node3D = rig["hip"]
	hip.position = Vector3(0, hip_y, 0)
	hip.rotation = Vector3.ZERO
	(rig["neck"] as Node3D).rotation = Vector3.ZERO
	(rig["jaw"] as Node3D).rotation = Vector3.ZERO
	for a in rig["arms"]:
		(a as Node3D).rotation = Vector3.ZERO
	for l in rig["legs"]:
		(l as Node3D).rotation = Vector3.ZERO


static func pose(rig: Dictionary, kind: String, anim: String, u: float) -> void:
	if Locales.has(kind):
		Locales.pose(rig, kind, anim, u)
		return
	match kind:
		"soldado", "sargento", "capitan":
			_soldier(rig, anim, u)
		"muneca":
			_doll(rig, anim, u)
		"conejo":
			_bunny(rig, anim, u)
		"cascanueces":
			_nutcracker(rig, anim, u)
		_:
			_bear(rig, anim, u)


static func _soldier(rig: Dictionary, anim: String, u: float) -> void:
	_reset(rig, 0.24)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var w: float = TAU * u
	# run / shoot con fusil; baz_run / baz_shoot con la bazuca al hombro
	var bazooka: bool = anim.begins_with("baz")
	var running: bool = anim == "run" or anim == "baz_run"
	(rig["torso"] as Node3D).visible = running and not bazooka
	(rig["aim"] as Node3D).visible = not running and not bazooka
	(rig["baz"] as Node3D).visible = bazooka
	if running:
		# zancada de dibujo animado: piernas rígidas que van y vienen, cadera que bota y gira
		(legs[0] as Node3D).rotation.x = sin(w) * 0.75
		(legs[1] as Node3D).rotation.x = -sin(w) * 0.75
		hip.position.y = 0.24 + absf(sin(w)) * 0.03
		hip.rotation = Vector3(-0.2, sin(w) * 0.1, sin(w) * 0.05)
		(rig["neck"] as Node3D).rotation.x = 0.12
	else:
		# quieto disparando: piernas abiertas, una delante, y culatazo dos veces por ciclo
		# (la bazuca, un solo disparo por ciclo y con mucho más retroceso)
		var k: float = u if bazooka else fmod(u * 2.0, 1.0)
		var kick: float = max(0.0, 1.0 - k * (3.0 if bazooka else 5.0)) * (1.6 if bazooka else 1.0)
		(legs[0] as Node3D).rotation = Vector3(0.25, 0, -0.12)
		(legs[1] as Node3D).rotation = Vector3(-0.15, 0, 0.12)
		hip.position.y = 0.228
		hip.rotation = Vector3(-0.06 + kick * 0.14, 0.05, 0)
		(rig["neck"] as Node3D).rotation.x = 0.05 - kick * 0.05


static func _bear(rig: Dictionary, anim: String, u: float) -> void:
	_reset(rig, 0.3)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var jaw: Node3D = rig["jaw"]
	var w: float = TAU * u
	if anim == "walk":
		# paso pesado de zombi: una pierna arrastra, el cuerpo cae hacia la que pisa,
		# los brazos se alternan para agarrar y la cabeza llega tarde a cada paso
		(legs[0] as Node3D).rotation.x = sin(w) * 0.65
		(legs[1] as Node3D).rotation.x = -sin(w) * 0.4
		hip.position.y = 0.3 + pow(absf(sin(w)), 0.6) * 0.05
		hip.rotation = Vector3(0.18, sin(w) * 0.12, sin(w) * 0.14)
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			a.rotation.x = -1.7 + sin(w + float(i) * PI) * 0.3
			a.rotation.z = side * (0.14 + 0.08 * sin(w + float(i) * PI + 0.5))
		neck.rotation.z = 0.2 + sin(w - 0.8) * 0.13
		neck.rotation.x = 0.06 + absf(sin(w - 0.5)) * 0.1
		jaw.rotation.x = 0.12 + 0.35 * absf(sin(w * 2.0))
	elif anim == "attack":
		# se lanza: zarpazo cruzado con la boca abierta
		var k: float = sin(PI * u)
		(legs[0] as Node3D).rotation.x = -0.3 * k
		(legs[1] as Node3D).rotation.x = 0.4 * k
		hip.rotation.x = 0.16 + 0.4 * k
		for i in 2:
			var a2: Node3D = arms[i]
			var side2: float = -1.0 if i == 0 else 1.0
			var ph: float = fmod(u * 2.0 + float(i) * 0.5, 1.0)
			a2.rotation.x = -2.5 + 1.6 * ph
			a2.rotation.z = side2 * (0.5 - 0.6 * ph)
		neck.rotation.x = -0.15 * k
		jaw.rotation.x = 0.25 + 0.55 * k
	else:
		_collapse(rig, u, 0.3)


static func _doll(rig: Dictionary, anim: String, u: float) -> void:
	_reset(rig, 0.42)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var w: float = TAU * u
	if anim == "walk":
		# muñeca rota: pasitos rígidos, contoneo de lado a lado y la cabeza que se tuerce a tirones
		(legs[0] as Node3D).rotation.x = sin(w) * 0.35
		(legs[1] as Node3D).rotation.x = -sin(w) * 0.35
		hip.position.y = 0.42 + absf(sin(w)) * 0.025
		hip.rotation = Vector3(0.05, 0, sin(w) * 0.16)
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			a.rotation.x = -1.45 + sin(w * 2.0 + float(i)) * 0.08
			a.rotation.z = side * 0.08
		var snap: float = 1.0 if fmod(u * 2.0, 1.0) > 0.5 else -1.0
		neck.rotation.z = 0.32 + snap * 0.1 - sin(w) * 0.16
		neck.rotation.y = snap * 0.12
		(rig["jaw"] as Node3D).rotation.x = 0.1 + 0.15 * absf(sin(w * 2.0))
	else:
		_collapse(rig, u, 0.42)


static func _bunny(rig: Dictionary, anim: String, u: float) -> void:
	_reset(rig, 0.26)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var w: float = TAU * u
	if anim == "walk":
		# conejo rabioso: carrera a saltos, inclinado hacia delante, con las garras por delante
		var hop: float = absf(sin(w))
		for l in legs:
			(l as Node3D).rotation.x = sin(w) * 0.8
		hip.position.y = 0.26 + hop * 0.13
		hip.rotation = Vector3(0.45 - hop * 0.15, 0, sin(w * 0.5) * 0.06)
		for i in 2:
			var a: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			a.rotation.x = -1.3 + cos(w) * 0.5
			a.rotation.z = side * 0.2
		neck.rotation.x = -0.35 + hop * 0.1
		(rig["jaw"] as Node3D).rotation.x = 0.2 + 0.4 * absf(sin(w * 2.0))
	else:
		_collapse(rig, u, 0.26)


## Cascanueces: marcha rígida de madera (piernas y brazos sin doblar, la cadera baja cuando
## abre el paso), la cabeza tiembla de miedo y la mandíbula, descolgada y torcida, castañetea.
## Muere cayendo de espaldas tieso como una tabla, con un rebote.
const JAW_OPEN := Vector3(0, 0.11, -0.015)   # la mandíbula descolgada baja y se adelanta


static func _nutcracker(rig: Dictionary, anim: String, u: float) -> void:
	_reset(rig, 0.615)
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var neck: Node3D = rig["neck"]
	var jaw: Node3D = rig["jaw"]
	var w: float = TAU * u
	if anim == "walk":
		var a: float = sin(w) * 0.42
		(legs[0] as Node3D).rotation.x = a
		(legs[1] as Node3D).rotation.x = -a
		hip.position.y = 0.615 * cos(a)
		hip.rotation = Vector3(-0.04, sin(w) * 0.06, sin(w) * 0.05)
		for i in 2:
			var arm: Node3D = arms[i]
			var side: float = -1.0 if i == 0 else 1.0
			arm.rotation.x = -sin(w + float(i) * PI) * 0.5
			arm.rotation.z = side * 0.1
		neck.rotation = Vector3(-0.1, sin(w * 6.0) * 0.07, sin(w * 4.0 + 1.0) * 0.05)
		jaw.position = JAW_OPEN
		jaw.rotation = Vector3(0.55 + 0.18 * absf(sin(w * 2.0)), -0.08, 0.2)
	else:
		var e: float = clampf(u / 0.7, 0.0, 1.0)
		var back: float = minf(e * e * 1.5, 1.45)
		if u > 0.7:
			back -= sin((u - 0.7) / 0.3 * PI) * 0.12
		hip.rotation.x = -back
		hip.position = Vector3(0, 0.615 * cos(back), -0.615 * sin(back))
		for i in 2:
			var arm2: Node3D = arms[i]
			var side2: float = -1.0 if i == 0 else 1.0
			arm2.rotation.x = -0.9 * e
			arm2.rotation.z = side2 * (0.1 + 0.5 * e)
		neck.rotation.x = -0.25 * e
		jaw.position = JAW_OPEN
		jaw.rotation = Vector3(0.7 + 0.25 * e, -0.1, 0.2 + 0.2 * e)


## Muere: se desinfla como un muñeco roto (se sienta, cabeza colgando, brazos caídos)
static func _collapse(rig: Dictionary, u: float, hip_y: float) -> void:
	var hip: Node3D = rig["hip"]
	var legs: Array = rig["legs"]
	var arms: Array = rig["arms"]
	var e: float = ease(u, 0.5)
	hip.position.y = hip_y - hip_y * 0.65 * e
	hip.rotation = Vector3(0.16 + 0.35 * e, 0, 0.25 * e)
	for i in arms.size():
		var a: Node3D = arms[i]
		var side: float = -1.0 if i == 0 else 1.0
		a.rotation.x = lerp(-1.7, -0.2, e)
		a.rotation.z = side * (0.14 + 0.5 * e)
	(legs[0] as Node3D).rotation = Vector3(-1.2 * e, 0, -0.4 * e)
	(legs[1] as Node3D).rotation = Vector3(-1.0 * e, 0, 0.4 * e)
	(rig["neck"] as Node3D).rotation = Vector3(0.7 * e, 0, -0.4 * e)
	(rig["jaw"] as Node3D).rotation.x = 0.2 + 0.5 * e
