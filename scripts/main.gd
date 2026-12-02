extends Node3D
## Crazy Attack · prototipo del corredor.
## Pelotón de soldaditos de plástico, puertas que suman/multiplican/restan,
## peluches zombis que avanzan a tirones y la Osa Madre al final.

signal finished(won: bool)

enum State { MENU, RUN, BOSS, END }

const TRACK_HALF := 4.0
const RUN_SPEED := 8.0
const RANGE := 24.0
const BULLET_SPEED := 34.0
const MAX_VISIBLE := 320
const MAX_BULLETS := 160
const SAVE_PATH := "user://crazy_attack.cfg"

# dificultad: vida peluches, velocidad peluches, prob. de puerta mala, recompensa
const DIFF := [
	{"hp": 0.7, "speed": 0.85, "bad": 0.45, "reward": 0.8, "count": 0.85},
	{"hp": 1.0, "speed": 1.0, "bad": 0.7, "reward": 1.0, "count": 1.0},
	{"hp": 1.5, "speed": 1.2, "bad": 0.9, "reward": 1.5, "count": 1.2},
]

var state: int = State.MENU
var autoplay: bool = false
var bot_error: float = 0.0   # probabilidad de que el bot elija la puerta peor (simula a un jugador)
var _bot_choice: Dictionary = {}
var skip_save: bool = false
var level: int = 1
var difficulty: int = 1
var coins: int = 0
var upgrades: Dictionary = {"cuartel": 0, "taller": 0}
var result_won: bool = false

# pelotón
var count: int = 10
var squad_x: float = 0.0
var target_x: float = 0.0
var squad_z: float = 0.0
var offs: Array = []          # Vector3 desplazamiento actual de cada soldado visible
var pops: Array = []          # escala de aparición 0..1
var t: float = 0.0
var fire_acc: float = 0.0
var kills: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var start_count: int = 10

# nivel
var level_len: float = 200.0
var z_stop: float = -200.0
var gates: Array = []
var zombies: Array = []
var groups: Array = []
var boss: Dictionary = {}
var boss_eat_timer: float = 0.0

# balas
var b_pos: Array = []
var b_vel: Array = []
var b_life: Array = []
var b_dmg: Array = []

# nodos
var world: Node3D
var level_root: Node3D
var cam: Camera3D
var shake: float = 0.0
var soldiers_mm: MultiMeshInstance3D
var bullets_mm: MultiMeshInstance3D
var count_label: Label3D
var hud: Hud
var sfx: Sfx
var fx: Fx
var bear_meshes: Array = []
var mat_cache: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _prog: float = 0.0  # 0 al principio del nivel, 1 al final (rampa de dificultad interna)


func _ready() -> void:
	_load()
	sfx = Sfx.new()
	add_child(sfx)
	fx = Fx.new()
	add_child(fx)
	_build_environment()
	world = Node3D.new()
	add_child(world)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 58.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	bear_meshes = [MeshKit.bear(0), MeshKit.bear(1)]
	_build_squad_nodes()
	hud = Hud.new()
	add_child(hud)
	hud.play_pressed.connect(_on_play)
	hud.next_pressed.connect(_on_next)
	hud.retry_pressed.connect(_on_retry)
	hud.menu_pressed.connect(_on_menu)
	hud.difficulty_changed.connect(_on_difficulty)
	hud.upgrade_pressed.connect(_on_upgrade)
	hud.set_difficulty(difficulty)
	_refresh_menu()
	setup_level()
	hud.show_menu(level)


# ------------------------------------------------------------ guardado

func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		level = int(cf.get_value("p", "level", 1))
		difficulty = int(cf.get_value("p", "difficulty", 1))
		coins = int(cf.get_value("p", "coins", 0))
		upgrades["cuartel"] = int(cf.get_value("p", "cuartel", 0))
		upgrades["taller"] = int(cf.get_value("p", "taller", 0))


func _save() -> void:
	if skip_save:
		return
	var cf := ConfigFile.new()
	cf.set_value("p", "level", level)
	cf.set_value("p", "difficulty", difficulty)
	cf.set_value("p", "coins", coins)
	cf.set_value("p", "cuartel", upgrades["cuartel"])
	cf.set_value("p", "taller", upgrades["taller"])
	cf.save(SAVE_PATH)


func upgrade_cost(key: String) -> int:
	var lv: int = upgrades[key]
	return (40 + lv * 60) if key == "cuartel" else (60 + lv * 80)


func _refresh_menu() -> void:
	hud.set_top(level, difficulty, coins)
	hud.set_upgrade("cuartel", "Cuartel +3", upgrades["cuartel"], upgrade_cost("cuartel"), coins >= upgrade_cost("cuartel"))
	hud.set_upgrade("taller", "Taller +15%", upgrades["taller"], upgrade_cost("taller"), coins >= upgrade_cost("taller"))


# ------------------------------------------------------------ escena fija

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#FBE3C6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color("#F6D7B4")
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.25
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.5
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.25
	add_child(fill)


func _mat(c: Color, rough: float = 0.35) -> StandardMaterial3D:
	var key: String = c.to_html() + str(rough)
	if not mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic_specular = 0.7 if rough < 0.5 else 0.2
		mat_cache[key] = m
	return mat_cache[key]


func _mesh_inst(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	return mi


func _build_squad_nodes() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshKit.soldier()
	mm.instance_count = MAX_VISIBLE
	mm.visible_instance_count = 0
	soldiers_mm = MultiMeshInstance3D.new()
	soldiers_mm.multimesh = mm
	soldiers_mm.extra_cull_margin = 400.0
	add_child(soldiers_mm)
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	bm.mesh = MeshKit.bullet()
	bm.instance_count = MAX_BULLETS
	bm.visible_instance_count = 0
	bullets_mm = MultiMeshInstance3D.new()
	bullets_mm.multimesh = bm
	bullets_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bullets_mm.extra_cull_margin = 400.0
	add_child(bullets_mm)
	count_label = Label3D.new()
	count_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	count_label.no_depth_test = true
	count_label.font_size = 110
	count_label.outline_size = 30
	count_label.outline_modulate = Color("#1B2A4A")
	count_label.pixel_size = 0.009
	count_label.render_priority = 10
	count_label.outline_render_priority = 9
	add_child(count_label)


# ------------------------------------------------------------ nivel

func setup_level() -> void:
	if level_root:
		level_root.queue_free()
	level_root = Node3D.new()
	world.add_child(level_root)
	gates.clear()
	_bot_choice.clear()
	zombies.clear()
	groups.clear()
	boss = {}
	b_pos.clear(); b_vel.clear(); b_life.clear(); b_dmg.clear()
	rng.seed = level * 7919 + difficulty * 31
	var d: Dictionary = DIFF[difficulty]
	level_len = min(150.0 + level * 10.0, 320.0)
	z_stop = -level_len
	start_count = 10 + 3 * int(upgrades["cuartel"])
	count = start_count
	squad_x = 0.0
	target_x = 0.0
	squad_z = 0.0
	offs.clear()
	pops.clear()
	kills = 0
	combo = 0
	t = 0.0
	shake = 0.0
	boss_eat_timer = 0.0
	Engine.time_scale = 1.0
	if fx:
		fx.clear()
	_build_track()
	var z: float = -26.0
	var flip: bool = false
	while z > -level_len + 25.0:
		_prog = clamp(-z / level_len, 0.0, 1.0)
		if not flip:
			_make_gate_pair(z, d)
		else:
			_make_group(z, d)
		flip = not flip
		z -= rng.randf_range(17.0, 23.0)
	_make_boss(d)
	_sync_soldiers(0.0)
	_update_camera(1.0)
	hud.hide_boss()
	sfx.set_tension(0.0)


func _build_track() -> void:
	var total: float = level_len + 140.0
	var floor_m := PlaneMesh.new()
	floor_m.size = Vector2(120, total + 120)
	_mesh_inst(floor_m, _mat(Color("#D9A066"), 0.6), Vector3(0, -0.02, -total * 0.5 + 40), level_root, false)
	# tablones del suelo
	for i in range(-6, 7):
		var line := PlaneMesh.new()
		line.size = Vector2(0.08, total + 120)
		_mesh_inst(line, _mat(Color("#B57E48"), 0.7), Vector3(i * 4.5 + 2.25, -0.01, -total * 0.5 + 40), level_root, false)
	# alfombra-carretera
	var carpet := BoxMesh.new()
	carpet.size = Vector3(TRACK_HALF * 2 + 1.0, 0.06, total)
	_mesh_inst(carpet, _mat(Color("#41557F"), 0.95), Vector3(0, 0.0, -total * 0.5 + 30), level_root, false)
	for s in [-1, 1]:
		var edge := BoxMesh.new()
		edge.size = Vector3(0.45, 0.1, total)
		_mesh_inst(edge, _mat(Color("#E8344E"), 0.4), Vector3(s * (TRACK_HALF + 0.3), 0.02, -total * 0.5 + 30), level_root, false)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.22, 0.08, 1.6)
	var zz: float = 20.0
	while zz > -total + 30:
		_mesh_inst(dash, _mat(Color("#FFE23B"), 0.6), Vector3(0, 0.01, zz), level_root, false)
		zz -= 4.0
	# decorado: bloques, pelotas, ceras, libros (escala gigante: somos soldaditos)
	var cols := [Color("#FF5F5F"), Color("#FFE23B"), Color("#2FA8FF"), Color("#3FBF3F"), Color("#FF9A1F"), Color("#B07CFF"), Color("#2EE6C8"), Color("#FF7EB6")]
	zz = 15.0
	while zz > -total:
		for s in [-1, 1]:
			var x: float = s * rng.randf_range(6.5, 13.0)
			var c: Color = cols[rng.randi() % cols.size()]
			var k: int = rng.randi() % 5
			var pos := Vector3(x, 0, zz + rng.randf_range(-3, 3))
			if k == 0 or k == 1:
				var sz: float = rng.randf_range(1.4, 3.0)
				var b := BoxMesh.new()
				b.size = Vector3(sz, sz, sz)
				var mi := _mesh_inst(b, _mat(c), pos + Vector3(0, sz * 0.5, 0), level_root)
				mi.rotation.y = rng.randf_range(0, 1.2)
				var stud := MeshKit.cylinder(sz * 0.16, sz * 0.12, 10)
				for q in 4:
					var sx: float = (q % 2 - 0.5) * sz * 0.5
					var sz2: float = (q / 2 - 0.5) * sz * 0.5
					_mesh_inst(stud, _mat(c), Vector3(sx, sz * 0.5 + sz * 0.06, sz2), mi)
			elif k == 2:
				var r: float = rng.randf_range(0.9, 1.8)
				var sp := MeshKit.sphere(r, 20, 12)
				_mesh_inst(sp, _mat(c, 0.25), pos + Vector3(0, r, 0), level_root)
			elif k == 3:
				var cr := Node3D.new()
				level_root.add_child(cr)
				cr.position = pos + Vector3(0, 0.45, 0)
				cr.rotation = Vector3(0, rng.randf_range(0, PI), PI * 0.5)
				_mesh_inst(MeshKit.cylinder(0.45, 5.0, 8), _mat(c, 0.6), Vector3.ZERO, cr)
				var tip := CylinderMesh.new()
				tip.top_radius = 0.05
				tip.bottom_radius = 0.45
				tip.height = 1.0
				tip.radial_segments = 8
				_mesh_inst(tip, _mat(c, 0.6), Vector3(0, 3.0, 0), cr)
			else:
				var hh: float = 0.0
				for q in rng.randi_range(2, 4):
					var bh: float = rng.randf_range(0.5, 0.9)
					var bk := BoxMesh.new()
					bk.size = Vector3(rng.randf_range(3.0, 4.0), bh, rng.randf_range(2.2, 2.8))
					var bm := _mesh_inst(bk, _mat(cols[rng.randi() % cols.size()], 0.7), pos + Vector3(0, hh + bh * 0.5, 0), level_root)
					bm.rotation.y = rng.randf_range(-0.3, 0.3)
					hh += bh
		zz -= rng.randf_range(9.0, 14.0)
	# patas gigantes de la cama y la pared del fondo con ventana
	for s in [-1, 1]:
		_mesh_inst(MeshKit.cylinder(1.3, 30.0, 16), _mat(Color("#F5F1E8"), 0.4), Vector3(s * 18.0, 15.0, -level_len * 0.6), level_root)
	var wall := BoxMesh.new()
	wall.size = Vector3(160, 90, 2)
	_mesh_inst(wall, _mat(Color("#9FD3F5"), 0.9), Vector3(0, 45, -total - 30), level_root, false)
	var win := QuadMesh.new()
	win.size = Vector2(40, 28)
	_mesh_inst(win, MeshKit.glow_mat(Color("#FFF6D8"), 1.6), Vector3(18, 40, -total - 28.9), level_root, false)


func _gate_value(good: bool, d: Dictionary) -> Dictionary:
	var lv: float = float(level)
	if good:
		var r: float = rng.randf()
		if r < 0.05 and level >= 4:
			return {"op": "x", "v": 3}
		if r < 0.28:
			return {"op": "x", "v": 2}
		return {"op": "+", "v": int(rng.randi_range(6, 14) + lv * 2.0)}
	var rb: float = rng.randf()
	if rb < 0.25:
		return {"op": "÷", "v": 2}
	# las restas crecen a lo largo del nivel: al principio no pueden borrar el pelotón entero
	var v: float = (rng.randi_range(6, 14) + lv * 3.0) * float(d["count"]) * lerp(0.35, 1.0, _prog)
	if _prog < 0.25:
		v = min(v, start_count * 0.6)
	return {"op": "-", "v": max(int(v), 2)}


func _op_text(g: Dictionary) -> String:
	return "%s%d" % [g["op"] if g["op"] != "x" else "×", g["v"]]


static func apply_op(n: int, g: Dictionary) -> int:
	match g["op"]:
		"+": return n + int(g["v"])
		"x": return n * int(g["v"])
		"-": return n - int(g["v"])
		"÷": return int(n / int(g["v"]))
	return n


static func is_good(g: Dictionary) -> bool:
	return g["op"] == "+" or g["op"] == "x"


func _make_gate_pair(z: float, d: Dictionary) -> void:
	var a: Dictionary
	var b: Dictionary
	if rng.randf() < float(d["bad"]):
		a = _gate_value(true, d)
		b = _gate_value(false, d)
	else:
		a = _gate_value(true, d)
		b = _gate_value(true, d)
	if rng.randf() < 0.5:
		var tmp := a
		a = b
		b = tmp
	var pair := {"z": z, "left": a, "right": b, "used": false, "nodes": []}
	pair["nodes"].append(_make_gate_node(-TRACK_HALF * 0.5, z, a))
	pair["nodes"].append(_make_gate_node(TRACK_HALF * 0.5, z, b))
	gates.append(pair)


func _make_gate_node(x: float, z: float, g: Dictionary) -> Node3D:
	var good: bool = is_good(g)
	var c: Color = Color("#1E90FF") if good else Color("#E8344E")
	var edge: Color = Color("#7DF9FF") if good else Color("#FF8A8A")
	var n := Node3D.new()
	level_root.add_child(n)
	n.position = Vector3(x, 0, z)
	var post := BoxMesh.new()
	post.size = Vector3(0.28, 2.6, 0.28)
	for s in [-1, 1]:
		_mesh_inst(post, _mat(Color.WHITE, 0.3), Vector3(s * 1.85, 1.3, 0), n)
	var top := BoxMesh.new()
	top.size = Vector3(4.0, 0.3, 0.3)
	_mesh_inst(top, MeshKit.glow_mat(edge, 2.2), Vector3(0, 2.65, 0), n, false)
	var panel := QuadMesh.new()
	panel.size = Vector2(3.5, 2.4)
	var pm := StandardMaterial3D.new()
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = Color(c.r, c.g, c.b, 0.5 if good else 0.6)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_inst(panel, pm, Vector3(0, 1.3, 0), n, false)
	var l := Label3D.new()
	l.text = _op_text(g)
	l.font_size = 200
	l.outline_size = 44
	l.modulate = Color.WHITE
	l.outline_modulate = Color("#1B2A4A")
	l.pixel_size = 0.0085
	l.position = Vector3(0, 1.4, 0.05)
	n.add_child(l)
	return n


func _make_group(z: float, d: Dictionary) -> void:
	var n: int = int((4 + level * 1.3 + rng.randi_range(0, 3)) * float(d["count"]) * lerp(0.4, 1.0, _prog))
	n = min(n, 26)
	var gx: float = rng.randf_range(-2.0, 2.0)
	var grp := {"alive": 0, "disk": null, "z": z, "cleared": false}
	var gi: int = groups.size()
	# zona de plaga: luz enferma en el suelo
	var disk := MeshKit.cylinder(4.2, 0.02, 24)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.55, 1.0, 0.2, 0.32)
	dm.emission_enabled = true
	dm.emission = Color("#9BFF3B")
	dm.emission_energy_multiplier = 0.6
	grp["disk"] = _mesh_inst(disk, dm, Vector3(gx * 0.5, 0.06, z - 1.0), level_root, false)
	var hp_base: float = (3.0 + level * 1.1) * float(d["hp"]) * lerp(0.6, 1.0, _prog)
	for i in n:
		var rabid: bool = level >= 3 and rng.randf() < 0.25
		var pos := Vector3(clamp(gx + rng.randf_range(-2.6, 2.6), -TRACK_HALF + 0.5, TRACK_HALF - 0.5), 0, z + rng.randf_range(-3.5, 1.5))
		_spawn_zombie(pos, rabid, hp_base, d, gi)
		grp["alive"] = int(grp["alive"]) + 1
	groups.append(grp)


func _spawn_zombie(pos: Vector3, rabid: bool, hp_base: float, d: Dictionary, gi: int) -> Dictionary:
	var node := Node3D.new()
	level_root.add_child(node)
	node.position = pos
	var body := Node3D.new()
	node.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = bear_meshes[1 if rabid else 0]
	mi.visibility_range_end = 80.0
	body.add_child(mi)
	# los peluches son enormes comparados con un soldadito
	var sc: float = 1.25 if rabid else rng.randf_range(1.45, 1.7)
	node.scale = Vector3.ONE * sc
	if rabid:
		mi.rotation_degrees.x = 28.0
		mi.position.y = -0.1
	var zb := {
		"node": node, "body": body, "pos": pos,
		"hp": hp_base * (0.7 if rabid else 1.0), "max": hp_base,
		"speed": (3.6 if rabid else 1.7) * float(d["speed"]) * rng.randf_range(0.85, 1.15),
		"bite": 3 if rabid else 2, "r": 0.4 * sc, "rabid": rabid,
		"active": false, "dead": false, "ph": rng.randf() * TAU, "squash": 0.0, "group": gi,
		"color": MeshKit.LILAC if rabid else MeshKit.PINK,
	}
	node.rotation.y = rng.randf_range(-0.4, 0.4)
	zombies.append(zb)
	return zb


func _make_boss(d: Dictionary) -> void:
	var node := Node3D.new()
	level_root.add_child(node)
	var pos := Vector3(0, 0, z_stop - 24.0)
	node.position = pos
	var body := Node3D.new()
	node.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = bear_meshes[0]
	body.add_child(mi)
	var big: bool = level % 5 == 0
	var sc: float = 5.5 if big else 4.2
	node.scale = Vector3.ONE * sc
	var hp: float = (220.0 + level * 150.0) * float(d["hp"]) * (1.4 if big else 1.0)
	# aura de plaga alrededor del jefe
	var disk := MeshKit.cylinder(2.2, 0.02, 24)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.55, 1.0, 0.2, 0.4)
	_mesh_inst(disk, dm, Vector3(0, 0.03, 0), node, false)
	boss = {
		"node": node, "body": body, "pos": pos, "hp": hp, "max": hp, "r": 0.5 * sc,
		"speed": 1.5 * float(d["speed"]), "name": "LA OSA MADRE" if big else "OSO GORDINFLÓN",
		"active": false, "dead": false, "ph": 0.0, "squash": 0.0,
	}


# ------------------------------------------------------------ flujo

func _on_play() -> void:
	sfx.play("click")
	start_run()


func start_run() -> void:
	state = State.RUN
	hud.show_play()
	hud.set_top(level, difficulty, coins)
	sfx.start_music()


func _on_next() -> void:
	sfx.play("click")
	setup_level()
	start_run()


func _on_retry() -> void:
	sfx.play("click")
	setup_level()
	start_run()


func _on_menu() -> void:
	sfx.play("click")
	state = State.MENU
	setup_level()
	_refresh_menu()
	hud.show_menu(level)


func _on_difficulty(i: int) -> void:
	sfx.play("click")
	difficulty = i
	_save()
	setup_level()
	_refresh_menu()


func _on_upgrade(key: String) -> void:
	var cost: int = upgrade_cost(key)
	if coins < cost:
		sfx.play("gate_bad", -8.0)
		return
	coins -= cost
	upgrades[key] = int(upgrades[key]) + 1
	sfx.play("gate_good")
	_save()
	setup_level()
	_refresh_menu()


func _end(won: bool) -> void:
	if state == State.END:
		return
	state = State.END
	result_won = won
	sfx.set_tension(0.0)
	sfx.stop_music()
	var info: String
	var d: Dictionary = DIFF[difficulty]
	if won:
		var gain: int = int((kills + count / 2 + level * 10) * float(d["reward"]))
		coins += gain
		info = "Peluches reventados: %d\nSoldados vivos: %d\n+%d botones" % [kills, count, gain]
		level += 1
		sfx.play("win")
	else:
		var gain2: int = int(kills * 0.5 * float(d["reward"]))
		coins += gain2
		info = "La plaga avanza...\nPeluches reventados: %d\n+%d botones" % [kills, gain2]
		sfx.play("lose")
	_save()
	hud.set_top(level, difficulty, coins)
	finished.emit(won)
	if autoplay:
		return
	get_tree().create_timer(1.6 if won else 1.0, true, false, true).timeout.connect(func() -> void: hud.show_result(won, info))


# ------------------------------------------------------------ entrada

func _unhandled_input(event: InputEvent) -> void:
	if state != State.RUN and state != State.BOSS:
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var w: float = get_viewport().get_visible_rect().size.x
		target_x += event.relative.x * (TRACK_HALF * 2.0 * 1.5 / max(w, 1.0))
		target_x = clamp(target_x, -TRACK_HALF, TRACK_HALF)
		hud.hint.visible = false


# ------------------------------------------------------------ bucle

func _process(delta: float) -> void:
	t += delta
	if state == State.RUN or state == State.BOSS:
		if autoplay:
			_bot()
		_step_squad(delta)
		_step_gates()
		_step_zombies(delta)
		_step_boss(delta)
		_step_fire(delta)
		_step_bullets(delta)
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
		if count <= 0:
			count = 0
			_end(false)
	elif state == State.MENU:
		squad_x = sin(t * 0.6) * 0.6
	_sync_soldiers(delta)
	_animate_world(delta)
	_update_camera(delta)


func squad_radius() -> float:
	var n: int = min(count, MAX_VISIBLE)
	return min(0.3 * sqrt(float(n)) + 0.25, 3.4)


func _step_squad(delta: float) -> void:
	var r: float = squad_radius()
	var lim: float = max(TRACK_HALF - r * 0.85, 0.0)
	squad_x = lerp(squad_x, clamp(target_x, -lim, lim), min(delta * 10.0, 1.0))
	if state == State.RUN:
		squad_z -= RUN_SPEED * delta
		if squad_z <= z_stop:
			squad_z = z_stop
			state = State.BOSS
			boss["active"] = true
			sfx.play("boss", 0.0)
			hud.shout_text(String(boss["name"]), Color("#B6FF3B"), 56)
			hud.set_boss(String(boss["name"]), 1.0)
			shake = 0.6


func _step_gates() -> void:
	for g in gates:
		if g["used"]:
			continue
		if squad_z <= float(g["z"]):
			g["used"] = true
			var left: bool = squad_x < 0.0
			var op: Dictionary = g["left"] if left else g["right"]
			var before: int = count
			count = max(apply_op(count, op), 0)
			var chosen: Node3D = g["nodes"][0 if left else 1]
			var other: Node3D = g["nodes"][1 if left else 0]
			var p: Vector3 = chosen.global_position + Vector3(0, 1.4, 0)
			if is_good(op):
				Fx.sparks(level_root, p, Color("#7DF9FF"), 40)
				Fx.confetti(level_root, p, Color("#2FA8FF"), 20)
				sfx.play("gate_good")
				hud.shout_text(_op_text(op), Color("#7DF9FF"), 96)
			else:
				Fx.sparks(level_root, p, Color("#FF5050"), 30)
				Fx.smoke(level_root, Vector3(squad_x, 0.5, squad_z), 16)
				sfx.play("gate_bad")
				hud.shout_text(_op_text(op), Color("#FF6B6B"), 96)
				_vibrate(60)
				shake = max(shake, 0.25)
			if count < before:
				_soldier_deaths(min(before - count, 6))
			for nd in [chosen, other]:
				var tw := create_tween()
				tw.tween_property(nd, "scale", Vector3(1.2, 0.01, 1.2), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				tw.tween_callback(nd.queue_free)


func _step_zombies(delta: float) -> void:
	var r: float = squad_radius()
	var nearest: float = 999.0
	for zb in zombies:
		if zb["dead"]:
			continue
		var pos: Vector3 = zb["pos"]
		var ahead: float = squad_z - pos.z
		if not zb["active"]:
			if ahead < 30.0:
				zb["active"] = true
			else:
				continue
		nearest = min(nearest, abs(ahead))
		# avanza a tirones, hacia el pelotón
		var ph: float = zb["ph"]
		var lurch: float = 0.25 + 1.6 * pow(abs(sin(t * (5.0 if zb["rabid"] else 2.6) + ph)), 4.0)
		var sp: float = float(zb["speed"]) * lurch
		pos.z += sp * delta
		var dx: float = squad_x - pos.x
		pos.x += clamp(dx, -1.0, 1.0) * (1.4 if zb["rabid"] else 0.8) * delta * lurch
		pos.x = clamp(pos.x, -TRACK_HALF, TRACK_HALF)
		zb["pos"] = pos
		var node: Node3D = zb["node"]
		node.position = pos
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dx, max(squad_z - pos.z + 6.0, 0.5)) * -0.3, delta * 3.0)
		var body: Node3D = zb["body"]
		# cabeceo espasmódico + aplastamiento al recibir balas
		var sq: float = zb["squash"]
		sq = max(sq - delta * 6.0, 0.0)
		zb["squash"] = sq
		body.rotation.z = sin(t * 11.0 + ph) * 0.12 * lurch
		body.rotation.x = 0.1 + sin(t * 7.0 + ph * 2.0) * 0.08
		body.scale = Vector3(1.0 + sq * 0.25, 1.0 - sq * 0.3, 1.0 + sq * 0.25)
		# contacto con el pelotón
		var dist: float = Vector2(pos.x - squad_x, pos.z - squad_z).length()
		if dist < r + float(zb["r"]):
			var bite: int = zb["bite"]
			var before: int = count
			count = max(count - bite, 0)
			_soldier_deaths(min(before - count, 3))
			_kill_zombie(zb, false)
			shake = max(shake, 0.18)
			_vibrate(25)
		elif pos.z > squad_z + 6.0:
			zb["dead"] = true
			node.queue_free()
			_group_dec(int(zb["group"]))
	var tension: float = clamp(1.0 - (nearest - 4.0) / 24.0, 0.0, 1.0) if nearest < 900.0 else 0.0
	if state == State.BOSS:
		tension = 1.0
	sfx.set_tension(tension)


func _step_boss(delta: float) -> void:
	if boss.is_empty() or boss["dead"] or not boss["active"]:
		return
	var pos: Vector3 = boss["pos"]
	var dist: float = squad_z - pos.z
	var reach: float = float(boss["r"]) + squad_radius() * 0.8
	var node: Node3D = boss["node"]
	var body: Node3D = boss["body"]
	if dist > reach:
		var lurch: float = 0.3 + 1.4 * pow(abs(sin(t * 1.8)), 4.0)
		pos.z += float(boss["speed"]) * lurch * delta
		pos.x = lerp(pos.x, squad_x, delta * 0.4)
		boss["pos"] = pos
		node.position = pos
		body.rotation.z = sin(t * 3.0) * 0.08
	else:
		# la Osa se come a los soldados
		boss_eat_timer -= delta
		body.rotation.x = 0.25 + sin(t * 10.0) * 0.12
		if boss_eat_timer <= 0.0:
			boss_eat_timer = 0.35
			var before: int = count
			count = max(count - 3, 0)
			_soldier_deaths(min(before - count, 3))
			Fx.smoke(level_root, pos + Vector3(0, 1.0, 2.0), 6)
			shake = max(shake, 0.3)
			sfx.play("fump", -2.0, 0.6)
			_vibrate(30)
	var sq: float = max(float(boss["squash"]) - delta * 5.0, 0.0)
	boss["squash"] = sq
	body.scale = Vector3(1.0 + sq * 0.08, 1.0 - sq * 0.1, 1.0 + sq * 0.08)
	hud.set_boss(String(boss["name"]), float(boss["hp"]) / float(boss["max"]))


func _targets() -> Array:
	var out: Array = []
	for zb in zombies:
		if zb["active"] and not zb["dead"]:
			out.append(zb)
	if not boss.is_empty() and not boss["dead"] and (boss["active"] or squad_z - float(boss["pos"].z) < RANGE):
		out.append(boss)
	return out


func dps() -> float:
	return float(count) * 1.25 * (1.0 + 0.15 * int(upgrades["taller"]))


func _step_fire(delta: float) -> void:
	if count <= 0:
		return
	var targets: Array = _targets()
	if targets.is_empty():
		return
	var bps: float = min(float(count) * 2.0, 70.0)
	var dmg: float = dps() / bps
	fire_acc += delta * bps
	var n_vis: int = min(count, MAX_VISIBLE)
	while fire_acc >= 1.0:
		fire_acc -= 1.0
		if b_pos.size() >= MAX_BULLETS:
			break
		var i: int = rng.randi() % max(n_vis, 1)
		var o: Vector3 = offs[i] if i < offs.size() else Vector3.ZERO
		var from := Vector3(squad_x, 0, squad_z) + o + Vector3(0.09, 0.4, -0.35)
		# apunta al objetivo vivo más cercano dentro del alcance
		var best: Dictionary = {}
		var bd: float = RANGE
		for tg in targets:
			var tp: Vector3 = tg["pos"]
			var dd: float = squad_z - tp.z
			if dd < -1.0 or dd > RANGE:
				continue
			var d2: float = Vector2(tp.x - from.x, dd).length() + rng.randf() * 3.0
			if d2 < bd:
				bd = d2
				best = tg
		if best.is_empty():
			continue
		var aim: Vector3 = best["pos"] + Vector3(rng.randf_range(-0.2, 0.2), 0.6 * (4.0 if is_same(best, boss) else 1.0), 0)
		var dir: Vector3 = (aim - from).normalized()
		b_pos.append(from)
		b_vel.append(dir * BULLET_SPEED)
		b_life.append(RANGE / BULLET_SPEED + 0.25)
		b_dmg.append(dmg)
		sfx.play("pew", -16.0, rng.randf_range(0.9, 1.15), 0.06)


func _step_bullets(delta: float) -> void:
	var targets: Array = _targets()
	var i: int = b_pos.size() - 1
	while i >= 0:
		var p: Vector3 = b_pos[i] + b_vel[i] * delta
		b_pos[i] = p
		b_life[i] = float(b_life[i]) - delta
		var hit: bool = false
		for tg in targets:
			if tg["dead"]:
				continue
			var tp: Vector3 = tg["pos"]
			var rr: float = float(tg["r"]) + 0.15
			if abs(p.z - tp.z) < rr and abs(p.x - tp.x) < rr:
				hit = true
				tg["hp"] = float(tg["hp"]) - float(b_dmg[i])
				tg["squash"] = 1.0
				if is_same(tg, boss):
					if float(boss["hp"]) <= 0.0:
						_kill_boss()
				elif float(tg["hp"]) <= 0.0:
					_kill_zombie(tg, true)
				sfx.play("fump", -12.0, rng.randf_range(0.9, 1.1), 0.05)
				break
		if hit or float(b_life[i]) <= 0.0:
			b_pos.remove_at(i)
			b_vel.remove_at(i)
			b_life.remove_at(i)
			b_dmg.remove_at(i)
		i -= 1
	var mm: MultiMesh = bullets_mm.multimesh
	var n: int = min(b_pos.size(), MAX_BULLETS)
	mm.visible_instance_count = n
	for k in n:
		var v: Vector3 = b_vel[k]
		var basis := Basis.looking_at(v.normalized(), Vector3.UP) if v.length() > 0.01 else Basis()
		mm.set_instance_transform(k, Transform3D(basis, b_pos[k]))


func _kill_zombie(zb: Dictionary, by_bullet: bool) -> void:
	if zb["dead"]:
		return
	zb["dead"] = true
	var node: Node3D = zb["node"]
	var p: Vector3 = node.global_position + Vector3(0, 0.6, 0)
	Fx.confetti(level_root, p, zb["color"], 26 if by_bullet else 16)
	node.queue_free()
	_group_dec(int(zb["group"]))
	if by_bullet:
		kills += 1
		combo = combo + 1 if combo_timer > 0.0 else 1
		combo_timer = 0.7
		sfx.play("pop", -3.0, 1.0 + min(combo, 12) * 0.0595)
		if combo >= 5 and combo % 5 == 0:
			hud.shout_text("¡COMBO x%d!" % combo)
			_vibrate(40)
	else:
		sfx.play("pop", -6.0, 0.7)


func _group_dec(gi: int) -> void:
	if gi < 0 or gi >= groups.size():
		return
	var g: Dictionary = groups[gi]
	g["alive"] = int(g["alive"]) - 1
	if int(g["alive"]) <= 0 and not g["cleared"]:
		g["cleared"] = true
		# limpiar la plaga devuelve el color: se apaga la luz enferma
		var disk: MeshInstance3D = g["disk"]
		if is_instance_valid(disk):
			var m: StandardMaterial3D = disk.material_override
			var tw := create_tween()
			tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
			tw.tween_callback(disk.queue_free)
			Fx.sparks(level_root, disk.global_position + Vector3(0, 0.4, 0), Color("#FFE23B"), 30)


func _kill_boss() -> void:
	if boss["dead"]:
		return
	boss["dead"] = true
	kills += 1
	var node: Node3D = boss["node"]
	var p: Vector3 = node.global_position + Vector3(0, 2.5, 0)
	hud.hide_boss()
	sfx.play("boom", 2.0)
	shake = 1.0
	_vibrate(300)
	# cámara lenta y explosión de relleno que llena la pantalla
	Engine.time_scale = 0.3
	for k in 4:
		Fx.confetti(level_root, p + Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(-1, 1), 0), MeshKit.PINK, 60, 1.8)
	Fx.sparks(level_root, p, Color("#B6FF3B"), 60)
	var tw := create_tween()
	tw.tween_property(node, "scale", node.scale * Vector3(1.4, 0.2, 1.4), 0.15)
	tw.tween_callback(node.queue_free)
	var tr := get_tree().create_timer(1.0, true, false, true)
	tr.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	for k in 5:
		var tf := get_tree().create_timer(0.3 + k * 0.25, true, false, true)
		tf.timeout.connect(func() -> void:
			if is_instance_valid(level_root):
				Fx.firework(level_root, Vector3(rng.randf_range(-5, 5), rng.randf_range(5, 9), squad_z - rng.randf_range(10, 18)))
				sfx.play("pop", -4.0, rng.randf_range(1.2, 1.6)))
	_end(true)


func _soldier_deaths(n: int) -> void:
	var nv: int = offs.size()
	for k in n:
		if nv - 1 - k < 0:
			break
		var o: Vector3 = offs[nv - 1 - k]
		Fx.plastic_bits(level_root, Vector3(squad_x, 0.3, squad_z) + o, 5)
	sfx.play("clac", -6.0, rng.randf_range(0.9, 1.2), 0.04)


func _vibrate(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# ------------------------------------------------------------ dibujo

static func formation(i: int) -> Vector3:
	var r: float = 0.3 * sqrt(float(i) + 0.3)
	var a: float = float(i) * 2.39996
	return Vector3(cos(a) * r, 0, sin(a) * r * 0.85)


func _sync_soldiers(delta: float) -> void:
	var n: int = min(count, MAX_VISIBLE)
	while offs.size() < n:
		offs.append(Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)))
		pops.append(0.0)
	while offs.size() > n:
		offs.pop_back()
		pops.pop_back()
	var mm: MultiMesh = soldiers_mm.multimesh
	mm.visible_instance_count = n
	var moving: bool = state == State.RUN
	var k: float = min(delta * 7.0, 1.0)
	var fs: float = min(1.0, 3.3 / max(0.3 * sqrt(float(n)), 0.01))
	for i in n:
		var target: Vector3 = formation(i) * fs
		var o: Vector3 = offs[i]
		o = o.lerp(target, k) if delta > 0.0 else target
		offs[i] = o
		var pp: float = min(float(pops[i]) + delta * 4.0, 1.0) if delta > 0.0 else 1.0
		pops[i] = pp
		var s: float = ease(pp, -2.4) * (1.0 + 0.25 * sin(pp * PI))
		var hop: float = abs(sin(t * 13.0 + i * 0.73)) * (0.09 if moving else 0.03)
		var yaw: float = sin(t * 3.0 + i) * 0.08 + (squad_x - target_x) * 0.04
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * max(s, 0.01))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(squad_x + o.x, hop, squad_z + o.z)))
	count_label.visible = false
	var wp := Vector3(squad_x, 1.2, squad_z - squad_radius() - 0.3)
	if cam.is_inside_tree() and not cam.is_position_behind(wp):
		hud.set_count(str(count), cam.unproject_position(wp), count > 0)


func _animate_world(delta: float) -> void:
	for g in gates:
		if g["used"]:
			continue
		for nd in g["nodes"]:
			var n3: Node3D = nd
			if is_instance_valid(n3):
				n3.position.y = sin(t * 2.0 + n3.position.x) * 0.05


func _update_camera(delta: float) -> void:
	var spread: float = squad_radius() * 0.6
	var desired := Vector3(squad_x * 0.45, 6.8 + spread, squad_z + 8.0 + spread)
	var look := Vector3(squad_x * 0.55, 0.6, squad_z - 8.0)
	if state == State.BOSS:
		desired = Vector3(squad_x * 0.45, 8.0 + spread, squad_z + 9.5 + spread)
		look = Vector3(squad_x * 0.5, 2.0, squad_z - 12.0)
	var k: float = min(delta * 5.0, 1.0)
	var cp: Vector3 = cam.position.lerp(desired, k) if delta < 0.9 else desired
	cam.position = cp
	shake = max(shake - delta * 2.2, 0.0)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * 0.6
	cam.look_at_from_position(cp + sh, look + sh * 0.5, Vector3.UP)


# ------------------------------------------------------------ bot (pruebas)

func _bot() -> void:
	var best_x: float = squad_x
	# siguiente puerta sin usar
	for g in gates:
		if g["used"]:
			continue
		var dz: float = squad_z - float(g["z"])
		if dz < 45.0:
			var a: int = apply_op(count, g["left"])
			var b: int = apply_op(count, g["right"])
			var left: bool = a >= b
			var key: String = str(g["z"])
			if not _bot_choice.has(key):
				_bot_choice[key] = left if rng.randf() >= bot_error else not left
			left = _bot_choice[key]
			best_x = -TRACK_HALF * 0.5 if left else TRACK_HALF * 0.5
		break
	target_x = best_x
