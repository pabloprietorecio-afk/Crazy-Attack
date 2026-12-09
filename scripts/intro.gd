class_name Intro
extends CanvasLayer
## Intro del juego (5 dic). Pablo: «creamos una intro de juego donde se vea a todos ellos riendo
## amenazantes». Pablo eligió la versión corta (~8 s, sin presentarlos uno a uno). Hecha en tiempo
## real (no es un archivo de vídeo) para que cada villano nuevo entre solo en cuanto esté en VILLANOS:
##   0-1,2 s  el cuarto a oscuras, relámpago en la ventana y una cajita de música desafinada;
##   1,2-5 s  se encienden las luces, ríen todos a coro y el conejo jefe gigante se alza detrás;
##   5-8 s    logo con explosión y el sargento: «¡Adelante, mis valientes!» con el «¡hurra!».
## Va en su propio mundo 3D (SubViewport con own_world_3d), así que no toca la escena del juego.
## Se salta tocando la pantalla. Al acabar emite `finished` y se borra sola.

signal finished

## Villanos de la presentación, de pequeño a grande. Para sumar uno: su constructor de rig
## (diccionario con root/hip/neck/jaw/arms/legs como los de MeshKit), su risa
## (assets/audio/risa_<risa>.ogg) y su altura en pantalla.
const VILLANOS := [
	# fila 0 = delante (pequeños), 1 = en medio, 2 = detrás (los grandes)
	{"rig": "ia:muneca", "risa": "muneca", "alto": 1.3, "fila": 0},
	{"rig": "ia:conejo_gris", "risa": "conejo", "alto": 1.2, "fila": 0},
	{"rig": "ia:pato", "risa": "pato", "alto": 1.15, "fila": 0},
	{"rig": "ia:ventrilocuo", "risa": "ventrilocuo", "alto": 1.35, "fila": 0},
	{"rig": "cangrejo", "risa": "cangrejo", "alto": 1.0, "fila": 0},
	{"rig": "ia:cascanueces", "risa": "cascanueces", "alto": 1.6, "fila": 1},
	{"rig": "ia:payaso", "risa": "payaso", "alto": 1.55, "fila": 1},
	{"rig": "ia:mono_platillos", "risa": "mono", "alto": 1.5, "fila": 1},
	{"rig": "ia:robot", "risa": "robot", "alto": 1.6, "fila": 1},
	{"rig": "ia:cascanueces_engranajes", "risa": "cascanueces", "alto": 1.65, "fila": 1},
	{"rig": "ia:oso", "risa": "oso", "alto": 2.0, "fila": 2},
	{"rig": "ia:oso_pardo", "risa": "oso", "alto": 2.0, "fila": 2},
	{"rig": "gorila", "risa": "gorila", "alto": 2.1, "fila": 2},
]

const T_DARK := 1.2       # cuarto a oscuras
const T_CHORUS := 3.8     # todos riendo y el jefe que se alza
const T_END_EXTRA := 3.0  # logo

var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _under: OmniLight3D
var _env: Environment
var _key: DirectionalLight3D
var _flash_light: DirectionalLight3D
var _window_mat: StandardMaterial3D
var _boss: Dictionary = {}
var _cast: Array = []        # [{rig, rest, pos, h, risa, ph}]
var _t: float = 0.0
var _phase: String = ""
var _fade: ColorRect
var _white: ColorRect
var _logo: Label
var _skip_lbl: Label
var _players: Dictionary = {}
var _ending: bool = false
var _shake: float = 0.0
var _t_final: float
var _t_logo: float
var _t_end: float
var _font: Font


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	_t_final = T_DARK
	_t_logo = _t_final + T_CHORUS
	_t_end = _t_logo + T_END_EXTRA
	_build_view()
	_build_room()
	_build_cast()
	_build_boss()
	_build_overlay()
	_build_audio()
	_play("cajita", -2.0)
	_cam_at(Vector3(-0.6, 0.55, 2.6), Vector3(0, 0.9, -1.0))


# ------------------------------------------------------------ escena

func _build_view() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("#05060F")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.35, 0.42, 0.85)
	_env.ambient_light_energy = 0.12
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_hdr_threshold = 0.9
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.25
	_env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = _env
	_world.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.current = true
	_world.add_child(_cam)
	# luz de luna fría y débil por la ventana
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-35, 30, 0)
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.25
	_world.add_child(moon)
	# relámpago
	_flash_light = DirectionalLight3D.new()
	_flash_light.rotation_degrees = Vector3(-20, 25, 0)
	_flash_light.light_color = Color(0.85, 0.9, 1.0)
	_flash_light.light_energy = 0.0
	_world.add_child(_flash_light)
	# luz del final: rojiza y desde abajo, para que den miedo aun con todo encendido
	_key = DirectionalLight3D.new()
	_key.rotation_degrees = Vector3(-30, -20, 0)
	_key.light_color = Color(1.0, 0.85, 0.7)
	_key.light_energy = 0.0
	_key.shadow_enabled = true
	_world.add_child(_key)
	_under = OmniLight3D.new()
	_under.light_color = Color(1.0, 0.38, 0.18)
	_under.light_energy = 0.0
	_under.omni_range = 2.6
	_world.add_child(_under)


func _tex_mat(path: String, scale: Vector3, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	m.albedo_color = tint
	m.uv1_scale = scale
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _build_room() -> void:
	# suelo de madera del cuarto y pared del fondo con el papel pintado infantil
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	floor_mi.material_override = _tex_mat("res://assets/tex/madera.png", Vector3(6, 6, 1), Color(0.7, 0.62, 0.58))
	_world.add_child(floor_mi)
	var wall := MeshInstance3D.new()
	var wm := QuadMesh.new()
	wm.size = Vector2(30, 24)
	wall.mesh = wm
	wall.position = Vector3(0, 12, -9)
	wall.material_override = _tex_mat("res://assets/tex/papel_infantil.png", Vector3(5, 4.0, 1), Color(0.55, 0.5, 0.62))
	_world.add_child(wall)
	# ventana con la tormenta: se enciende con cada relámpago
	var win := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.2, 4.0)
	win.mesh = qm
	win.position = Vector3(-4.6, 6.2, -8.95)
	_window_mat = StandardMaterial3D.new()
	_window_mat.albedo_color = Color("#04060F")
	_window_mat.emission_enabled = true
	_window_mat.emission = Color(0.6, 0.7, 1.0)
	_window_mat.emission_energy_multiplier = 0.04
	win.material_override = _window_mat
	_world.add_child(win)
	for bar in [[Vector3(-4.6, 6.2, -8.9), Vector2(0.12, 4.0)], [Vector3(-4.6, 6.2, -8.9), Vector2(3.2, 0.12)]]:
		var b := MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = bar[1]
		b.mesh = bq
		b.position = bar[0]
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("#2A1A12")
		b.material_override = bmat
		_world.add_child(b)


## "ia:<clave>" = modelo 3D hecho con IA (MeshKit.ia_rig); si aún no está, el de dibujos animados
static func make_rig(kind: String) -> Dictionary:
	if kind.begins_with("ia:"):
		var key: String = kind.substr(3)
		if MeshKit.ia_has(key):
			return MeshKit.ia_rig(key)
		kind = key
	match kind:
		"muneca":
			return MeshKit.toon_doll_rig()
		"conejo":
			return MeshKit.toon_bunny_rig()
		"cascanueces":
			return MeshKit.toon_nutcracker_rig()
		"cangrejo":
			return MeshKit.toon_crab_rig()
		"robot":
			return MeshKit.toon_robot_rig()
		"gorila":
			return MeshKit.toon_gorilla_rig()
		"payaso":
			return MeshKit.toon_doll_rig()
		"oso_grande":
			return MeshKit.toon_bear_rig(2)
	return MeshKit.toon_bear_rig(0)


## Altura del rig sin escalar (de los pies a lo más alto), con sus mallas ya en el árbol
func _rig_height(rig: Dictionary) -> float:
	var root: Node3D = rig["root"]
	var inv: Transform3D = root.global_transform.affine_inverse()
	var top: float = 0.01
	for mi in rig["meshes"]:
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var bb: AABB = (inv * m.global_transform) * m.mesh.get_aabb()
		top = maxf(top, bb.end.y)
	return top


func _rest_of(rig: Dictionary) -> Dictionary:
	var rest := {}
	for k in ["hip", "neck", "jaw"]:
		var n: Node3D = rig.get(k)
		if n:
			rest[k] = n.transform
	var arms: Array = []
	for a in rig.get("arms", []):
		arms.append((a as Node3D).transform)
	rest["arms"] = arms
	return rest


func _build_cast() -> void:
	# formato vertical: dos filas, los pequeños delante y los grandes detrás asomando entre ellos
	var rows: Array = [[], [], []]
	for v in VILLANOS:
		(rows[int(v["fila"])] as Array).append(v)
	for row in [[rows[2], -2.3, 1.7], [rows[1], -1.15, 1.1], [rows[0], 0.0, 0.92]]:
		var vs: Array = row[0]
		var n: int = vs.size()
		for i in n:
			var v: Dictionary = vs[i]
			var rig: Dictionary = make_rig(String(v["rig"]))
			var root: Node3D = rig["root"]
			_world.add_child(root)
			var sc: float = float(v["alto"]) / _rig_height(rig)
			root.scale = Vector3.ONE * sc
			var u: float = (float(i) - float(n - 1) * 0.5)
			var pos := Vector3(u * float(row[2]), 0.0, float(row[1]) - absf(u) * 0.25)
			root.position = pos
			root.rotation.y = -u * 0.12
			_cast.append({"rig": rig, "rest": _rest_of(rig), "pos": pos, "h": float(v["alto"]),
				"risa": "risa_" + String(v["risa"]), "ph": float(_cast.size()) * 1.7, "laugh": 0.0})


func _build_boss() -> void:
	var rig: Dictionary = make_rig("ia:conejo")
	var root: Node3D = rig["root"]
	_world.add_child(root)
	var sc: float = 9.5 / _rig_height(rig)
	root.scale = Vector3.ONE * sc
	root.position = Vector3(0.0, -10.0, -6.8)
	root.visible = false
	_boss = {"rig": rig, "rest": _rest_of(rig), "ph": 0.0, "laugh": 0.0}


func _build_overlay() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	_logo = Label.new()
	_logo.text = "CRAZY\nATTACK"
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo.offset_bottom = -820
	_logo.add_theme_font_override("font", _font)
	_logo.add_theme_font_size_override("font_size", 150)
	_logo.add_theme_color_override("font_color", Color("#FFD23F"))
	_logo.add_theme_color_override("font_outline_color", Color("#7A1010"))
	_logo.add_theme_constant_override("outline_size", 34)
	_logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_logo.add_theme_constant_override("shadow_offset_y", 14)
	_logo.add_theme_constant_override("line_spacing", -40)
	_logo.visible = false
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	# 7 dic: el juego pasó a llamarse TOY WAR Z: si está su logo, se usa en vez del texto
	if ResourceLoader.exists("res://assets/ui/logo_toywarz.png"):
		_logo.text = ""
		var lt := TextureRect.new()
		lt.texture = load("res://assets/ui/logo_toywarz.png")
		lt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lt.set_anchors_preset(Control.PRESET_TOP_WIDE)
		lt.offset_left = 30
		lt.offset_right = -30
		lt.offset_top = 90
		lt.offset_bottom = 90 + 340
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo.add_child(lt)
	_skip_lbl = Label.new()
	_skip_lbl.text = "Toca para saltar"
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_lbl.offset_left = -360
	_skip_lbl.offset_top = -90
	_skip_lbl.offset_right = -30
	_skip_lbl.offset_bottom = -40
	_skip_lbl.add_theme_font_override("font", _font)
	_skip_lbl.add_theme_font_size_override("font_size", 30)
	_skip_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_skip_lbl)


func _build_audio() -> void:
	var names := ["cajita", "trueno", "risas_coro", "rugido", "explosion", "canto_01"]
	for v in VILLANOS:
		names.append("risa_" + String(v["risa"]))
	names.append("risa_jefe")
	for nm in names:
		var path: String = "res://assets/audio/%s.ogg" % nm
		if not ResourceLoader.exists(path):
			continue
		var pl := AudioStreamPlayer.new()
		pl.stream = load(path)
		if pl.stream is AudioStreamOggVorbis:
			(pl.stream as AudioStreamOggVorbis).loop = false
		pl.bus = "Fuertes" if AudioServer.get_bus_index("Fuertes") >= 0 else "Master"
		add_child(pl)
		_players[nm] = pl


func _play(nm: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var pl: AudioStreamPlayer = _players.get(nm)
	if pl:
		pl.volume_db = db
		pl.pitch_scale = pitch
		pl.play()


func _stop_all() -> void:
	for k in _players:
		(_players[k] as AudioStreamPlayer).stop()


# ------------------------------------------------------------ guion

func _cam_at(pos: Vector3, look: Vector3) -> void:
	_cam.position = pos
	_cam.look_at(look, Vector3.UP)


func _process(delta: float) -> void:
	if _ending:
		return
	_t += delta
	# relámpagos: uno al principio y otro cuando se alza el jefe
	var flash: float = 0.0
	for lt in [0.35, 0.6, _t_final + 0.9]:
		var d: float = _t - float(lt)
		if d >= 0.0 and d < 0.35:
			flash = maxf(flash, (1.0 - d / 0.35) * (1.0 if fmod(d, 0.12) < 0.07 else 0.4))
	_flash_light.light_energy = flash * 2.2
	if _t >= 0.3 and _t - delta < 0.3:
		_play("trueno", -6.0)
	_window_mat.emission_energy_multiplier = 0.04 + flash * 6.0

	if _t < _t_final:
		# entrada: la cámara avanza despacio por el cuarto a oscuras; sólo se ven siluetas
		var k: float = _t / _t_final
		_cam_at(Vector3(-0.6 + k * 0.6, 0.55, 2.6 - k * 0.5), Vector3(0, 0.9, -1.0))
	elif _t < _t_logo:
		if _phase != "final":
			_phase = "final"
			_on_final()
		var k2: float = clampf((_t - _t_final) / 3.0, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - k2, 3.0)
		_cam_at(Vector3(0, 0.6 + e * 0.5, 2.1 + e * 3.3), Vector3(0, 0.9 + e * 2.5, -1.5 - e * 0.5))
		# el jefe se alza detrás de todos
		var bt: float = clampf((_t - _t_final - 0.3) / 1.3, 0.0, 1.0)
		var root: Node3D = _boss["rig"]["root"]
		root.visible = bt > 0.0
		root.position.y = -10.0 + (1.0 - pow(1.0 - bt, 2.0)) * 10.0
		if bt > 0.0 and bt < 1.0:
			_shake = maxf(_shake, 0.12)
	else:
		if _phase != "logo":
			_phase = "logo"
			_on_logo()
		var k3: float = clampf((_t - _t_logo) / T_END_EXTRA, 0.0, 1.0)
		_cam_at(Vector3(0, 1.1, 5.4 + k3 * 0.4), Vector3(0, 3.4, -2.0))
		if _t >= _t_end:
			_finish(0.6)
	# risas
	for c in _cast:
		_animate(c, delta)
	if (_boss["rig"]["root"] as Node3D).visible:
		_animate(_boss, delta)
	if _shake > 0.0:
		_cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
		_shake = maxf(_shake - delta * 0.5, 0.0)


func _on_final() -> void:
	_under.position = Vector3(0, 0.9, 1.3)
	_under.omni_range = 3.6
	_under.light_energy = 0.6
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_key, "light_energy", 1.1, 0.5)
	tw.tween_property(_env, "ambient_light_energy", 0.3, 0.5)
	for c in _cast:
		c["laugh"] = 1.0
	_play("risas_coro", -5.0)
	get_tree().create_timer(0.7, true, false, true).timeout.connect(func() -> void:
		if _ending:
			return
		_boss["laugh"] = 1.0
		_play("rugido", -10.0)
		_play("risa_jefe", -4.0))


func _on_logo() -> void:
	_logo.visible = true
	_logo.pivot_offset = get_viewport().get_visible_rect().size * Vector2(0.5, 0.18)
	_logo.scale = Vector2(2.4, 2.4)
	_logo.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_logo, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "modulate:a", 1.0, 0.15)
	_white.color.a = 0.9
	create_tween().tween_property(_white, "color:a", 0.0, 0.5)
	_shake = 0.25
	_play("explosion", -7.0)
	_play("canto_01", -3.0)


## Risa: la cabeza echada atrás a sacudidas, la boca que se abre y se cierra, los hombros que
## suben y bajan y las garras hacia delante, como si fueran a por el que mira.
func _animate(c: Dictionary, delta: float) -> void:
	var rig: Dictionary = c["rig"]
	var rest: Dictionary = c["rest"]
	var on: float = c["laugh"]
	c["ph"] = float(c["ph"]) + delta * (11.0 if on > 0.0 else 2.0)
	var ph: float = c["ph"]
	var s: float = sin(ph)
	if rig.has("skel"):
		_animate_ia(rig, rest, on, ph)
		return
	var hip: Node3D = rig.get("hip")
	if hip and rest.has("hip"):
		var tf: Transform3D = rest["hip"]
		hip.transform = tf
		hip.position.y += absf(s) * 0.03 * on + sin(ph * 0.2) * 0.008
		hip.rotate_object_local(Vector3.RIGHT, (-0.12 + s * 0.04) * on)
	var neck: Node3D = rig.get("neck")
	if neck and rest.has("neck"):
		neck.transform = rest["neck"]
		neck.rotate_object_local(Vector3.RIGHT, (-0.16 + sin(ph * 2.0) * 0.1) * on + sin(ph * 0.3) * 0.05)
		neck.rotate_object_local(Vector3.FORWARD, sin(ph * 0.5) * 0.12 * on)
	var jaw: Node3D = rig.get("jaw")
	if jaw and rest.has("jaw"):
		jaw.transform = rest["jaw"]
		jaw.rotate_object_local(Vector3.RIGHT, (0.18 + 0.16 * sin(ph * 2.0)) * on)
	var arms: Array = rig.get("arms", [])
	for i in arms.size():
		var a: Node3D = arms[i]
		a.transform = rest["arms"][i]
		var side: float = -1.0 if i == 0 else 1.0
		a.rotate_object_local(Vector3.RIGHT, (-1.1 + sin(ph + float(i)) * 0.18) * on)
		a.rotate_object_local(Vector3.FORWARD, side * 0.25 * on)


## Modelos IA (huesos de MeshKit.IA_BONES): la boca no pasa de 0,22 rad ni los brazos de 0,75,
## o se rasga la piel
func _animate_ia(rig: Dictionary, rest: Dictionary, on: float, ph: float) -> void:
	var sk: Skeleton3D = rig["skel"]
	var hip: Node3D = rig["hip"]
	if rest.has("hip"):
		hip.transform = rest["hip"]
	hip.position.y += absf(sin(ph)) * 0.025 * on
	hip.rotation = Vector3(float(rig.get("lean", 0.0)) - 0.05 * on + sin(ph) * 0.03 * on, 0.0, sin(ph * 0.5) * 0.05 * on)
	sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3((-0.16 + 0.08 * sin(ph * 2.0)) * on, sin(ph * 0.3) * 0.1, sin(ph * 0.5) * 0.1 * on)))
	sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(minf((0.12 + 0.1 * sin(ph * 2.0)) * on + 0.03, 0.22), 0, 0)))
	for i in 2:
		var sd: float = -1.0 if i == 0 else 1.0
		sk.set_bone_pose_rotation(5 + i, Quaternion.from_euler(Vector3((-0.55 + sin(ph + float(i)) * 0.12) * on, 0.0, sd * 0.15 * on)))
		if rig.get("ears", false):
			sk.set_bone_pose_rotation(3 + i, Quaternion.from_euler(Vector3(0.0, 0.0, -sd * sin(ph * 1.3 + float(i)) * 0.15 * on)))


func _unhandled_input(event: InputEvent) -> void:
	if _ending:
		return
	var tap: bool = (event is InputEventScreenTouch and event.pressed) or \
		(event is InputEventMouseButton and event.pressed)
	if tap:
		get_viewport().set_input_as_handled()
		_finish(0.3)


func _input(event: InputEvent) -> void:
	# la intro tapa el menú: se come los toques para que no pulsen botones de debajo
	if _ending:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		_finish(0.3)


func _finish(secs: float) -> void:
	if _ending:
		return
	_ending = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_fade, "color:a", 1.0, secs)
	for k in _players:
		var pl: AudioStreamPlayer = _players[k]
		if pl.playing:
			tw.tween_property(pl, "volume_db", -40.0, secs)
	tw.chain().tween_callback(func() -> void:
		_stop_all()
		finished.emit()
		queue_free())
