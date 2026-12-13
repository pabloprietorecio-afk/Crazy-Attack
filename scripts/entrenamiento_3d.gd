class_name Entrenamiento3D
extends Node
## Decorado a escala de los soldaditos. La cámara y las siluetas comparten el mismo mundo.

const SECTION_DEPTH := 20.0
const SECTION_COUNT := 6
const RANGE := [5.4, 8.2, 6.8, 10.0, 7.6, 12.2]
const SOCKET_COUNT := 3
const CARD_HEIGHT := 1.8
const EYE_HEIGHT := 1.57
const RETICLE := Vector2(0.5, 0.465)
const AIM_LIMIT := Vector2(0.24, 0.16)
const CARD_DIR := "res://assets/ui/identificacion/"
const SET_WALLS := ["fabrica_ladrillo", "madera_refugio", "fabrica_chapa", "castillo_muro", "barco_casco", "feria_madera"]
const SET_COLORS := [Color("#dc9a7a"), Color("#d0ad7b"), Color("#91adb6"), Color("#acb5c8"), Color("#bd9782"), Color("#c88671")]
const SET_MARKS := [Color("#f28a58"), Color("#e8c379"), Color("#67bbc0"), Color("#a49deb"), Color("#488fb5"), Color("#ed8466")]

var viewport: SubViewport
var camera: Camera3D
var world: Node3D
var look := Vector2.ZERO
var panels: Array[Node3D] = []

var _bag_mesh: ArrayMesh
var _sun: DirectionalLight3D
var _spots: Array[Dictionary] = []
var _covers: Array[AABB] = []
var _materials: Dictionary = {}
var _cards: Dictionary = {}
var _field_size := Vector2.ZERO
var _scale := 0.8
var _quality_ceiling := 0.8
var _last_sample_us := 0
var _sample_time := 0.0
var _sample_frames := 0
var _good_samples := 0


func _ready() -> void:
	set_process(false)


func set_active(active: bool) -> void:
	if active and viewport == null:
		_build_world()
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	_last_sample_us = 0
	set_process(active and OS.has_feature("mobile"))


func set_quality(high: bool) -> void:
	_quality_ceiling = 1.0 if high else 0.8
	_scale = _quality_ceiling
	_sample_time = 0.0
	_sample_frames = 0
	_good_samples = 0
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	_sun.shadow_enabled = high


func resize_for(size: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_field_size = size
	var native := Vector2(get_tree().root.size)
	var canvas := get_tree().root.get_visible_rect().size
	var ratio := minf(native.x / canvas.x, native.y / canvas.y)
	var resolution := (size * ratio * _scale).round().max(Vector2(2.0, 2.0))
	if viewport.size != Vector2i(resolution):
		viewport.size = Vector2i(resolution)


func reset(section_time: float) -> void:
	look = Vector2.ZERO
	hide_card()
	move_camera(0.0, section_time, Vector2.ZERO, 0.0, 0.0)


func move_camera(elapsed: float, section_time: float, control: Vector2, delta: float, recoil: float) -> void:
	var travel := 0.0
	for section in range(1, SECTION_COUNT):
		travel += smoothstep(section * section_time - 1.25, section * section_time + 0.15, elapsed)
	# Avance lento durante cada encuentro y carrera al cambiar de sala.
	var progress := -travel
	for section in SECTION_COUNT:
		progress += smoothstep(section * section_time, (section + 1) * section_time - 1.25, elapsed)
	var distance := travel * SECTION_DEPTH - 1.9 * (1.0 - progress)
	var walking := absf(sin(PI * travel))
	if control.length_squared() > 0.001:
		rotate_view(control * Vector2(0.95, 0.70) * delta)
	elif absf(walking) > 0.08:
		look = look.move_toward(Vector2.ZERO, delta * 0.6)
	camera.position = Vector3(0.12 * sin(travel * 1.3) + sin(elapsed * 2.1) * 0.025, EYE_HEIGHT + sin(elapsed * 15.0) * walking * 0.035 + sin(elapsed * 4.2) * 0.012, 0.75 - distance)
	camera.rotation = Vector3(-look.y + recoil * 0.009, -look.x, walking * 0.013)


func rotate_view(amount: Vector2) -> void:
	look = (look + amount).clamp(-AIM_LIMIT, AIM_LIMIT)


func show_card(section: int, socket: int, art: String, extension: float, fold: float, slide: float = 0.0) -> void:
	if not _cards.has(art):
		var texture := load(CARD_DIR + art + ".webp") as Texture2D
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.5
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mask := texture.get_image()
		if mask.is_compressed():
			mask.decompress()
		_cards[art] = {"material": material, "mask": mask, "ratio": float(texture.get_width()) / texture.get_height()}
	var stencil: Dictionary = _cards[art]
	var spot: Dictionary = _spots[section * SOCKET_COUNT + socket]
	var cutout := panels[socket]
	var card := cutout.get_child(0) as MeshInstance3D
	if card.material_override != stencil.material:
		cutout.set_meta("mask", stencil.mask)
		(card.mesh as QuadMesh).size = Vector2(CARD_HEIGHT * float(stencil.ratio), CARD_HEIGHT)
		card.material_override = stencil.material
	cutout.position = (spot["hidden"] as Vector3).lerp(spot["out"], extension)
	cutout.position.x += slide
	cutout.rotation = Vector3(-fold * 1.35, float(spot["angle"]), 0.0)
	cutout.visible = true


func hide_card() -> void:
	for panel in panels:
		panel.visible = false


func distance_to_card(socket: int) -> float:
	return camera.global_position.distance_to(panels[socket].global_position)


## Intersección de la mira con el recorte. Una pared o una caja delante intercepta el rayo.
func card_hit(socket: int) -> Vector2:
	var cutout := panels[socket]
	if not cutout.visible:
		return Vector2.INF
	var _card_mask: Image = cutout.get_meta("mask")
	var _card_size := ((cutout.get_child(0) as MeshInstance3D).mesh as QuadMesh).size
	var pixel := Vector2(viewport.size) * RETICLE
	var origin := camera.project_ray_origin(pixel)
	var end := origin + camera.project_ray_normal(pixel) * 40.0
	var local_origin := cutout.to_local(origin)
	var direction := cutout.to_local(end) - local_origin
	if direction.z >= -0.001:
		return Vector2.INF
	var t := -local_origin.z / direction.z
	if t < 0.0 or t > 1.0:
		return Vector2.INF
	var local_hit := local_origin + direction * t
	var uv := Vector2(0.5 + local_hit.x / _card_size.x, 1.0 - local_hit.y / _card_size.y)
	if not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return Vector2.INF
	var mask_pixel := Vector2i(uv * Vector2(_card_mask.get_size()))
	if _card_mask.get_pixelv(mask_pixel).a < 0.5:
		return Vector2.INF
	var contact := origin.lerp(end, t)
	for bounds in _covers:
		if bounds.intersects_segment(origin, contact) != null:
			return Vector2.INF
	return uv


func _build_world() -> void:
	viewport = SubViewport.new()
	viewport.name = "TrainingViewport"
	viewport.size = Vector2i(432, 768)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)

	var env := WorldEnvironment.new()
	var surroundings := Environment.new()
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = preload("res://assets/entreno/taller.webp")
	surroundings.sky = Sky.new()
	surroundings.sky.sky_material = sky_material
	surroundings.background_mode = Environment.BG_SKY
	surroundings.fog_sky_affect = 0.06
	surroundings.background_color = Color("#8ea6b1")
	surroundings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.ambient_light_color = Color("#edf1ee")
	surroundings.ambient_light_energy = 0.53
	surroundings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	surroundings.fog_enabled = true
	surroundings.fog_light_color = Color("#9daeb4")
	surroundings.fog_density = 0.014
	env.environment = surroundings
	world.add_child(env)

	camera = Camera3D.new()
	camera.name = "Eyes"
	camera.fov = 52.0
	camera.near = 0.06
	camera.far = 55.0
	camera.current = true
	world.add_child(camera)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-51.0, -28.0, 0.0)
	_sun.light_color = Color("#fff1d2")
	_sun.light_energy = 0.98
	_sun.directional_shadow_max_distance = 15.0
	world.add_child(_sun)

	var ground := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(12.0, SECTION_DEPTH * SECTION_COUNT + 6.0)
	var asphalt := _material(Color("#9c9b8f"), "asfalto").duplicate() as StandardMaterial3D
	asphalt.uv1_scale = Vector3(5.0, 44.0, 1.0)
	ground.mesh = surface
	ground.material_override = asphalt
	ground.position.z = 3.0 - surface.size.y * 0.5
	world.add_child(ground)
	_covers.append(AABB(Vector3(-6.0, -0.2, 3.0 - surface.size.y), Vector3(12.0, 0.2, surface.size.y)))
	for section in SECTION_COUNT:
		_build_section(section)
	_box(Vector3(7.5, 4.5, 0.45), Vector3(0, 2.25, -SECTION_DEPTH * SECTION_COUNT), _material(Color("#4a626b"), "fabrica_chapa"), true)
	var shutter := _material(Color("#455967"))
	_box(Vector3(3.43, 2.77, 0.15), Vector3(0, 1.38, -SECTION_DEPTH * SECTION_COUNT + 0.26), shutter)
	for slat in 8:
		_box(Vector3(3.35, 0.08, 0.065), Vector3(0, 0.22 + slat * 0.32, -SECTION_DEPTH * SECTION_COUNT + 0.37), _material(Color("#6d828b")))

	for slot in SOCKET_COUNT:
		var cutout := Node3D.new()
		panels.append(cutout)
		world.add_child(cutout)
		var card := MeshInstance3D.new()
		card.mesh = QuadMesh.new()
		card.position.y = CARD_HEIGHT * 0.5
		cutout.add_child(card)
	hide_card()


func _build_section(section: int) -> void:
	var z := -section * SECTION_DEPTH
	# La altura, la cubierta y el color de la luz cambian entre decorados.
	var wall := _material(SET_COLORS[section], SET_WALLS[section])
	var frame := _material(Color("#584b3e") if section < 2 else Color("#324b56"))
	var accent := _material(SET_MARKS[section])
	var dark := _material(Color("#303c42"))
	var wood := _material(Color("#d0a977"), "madera_refugio")
	var line := _material(Color("#dec8a1"))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.84, z - RANGE[section] + 1.3)
	light.light_color = Color("#ffce89").lerp(SET_MARKS[section], 0.46)
	light.light_energy = 2.8
	light.omni_range = 6.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 16.0
	light.distance_fade_length = 4.0
	world.add_child(light)
	var glow := _material(Color("#ffe4ac"))
	glow.emission_enabled = true
	glow.emission = Color("#ffbc60")
	glow.emission_energy_multiplier = 2.2
	for arch in 3:
		var az := z - 4.0 - arch * 4.4
		for side in [-1, 1]:
			var x: float = side * 2.82
			match section:
				0, 2: # Cerchas de taller y focos suspendidos.
					_box(Vector3(0.20, 4.4, 0.18), Vector3(x, 2.2, az), frame)
					_box(Vector3(2.94, 0.16, 0.22), Vector3(x * 0.5, 4.34, az), frame)
					_box(Vector3(1.18, 0.08, 0.21), Vector3(x * 0.47, 4.21, az), glow)
				1: # Estanterías de madera.
					_box(Vector3(0.17, 1.3, 3.8), Vector3(x, 4.36, az), _material(Color.WHITE, "estante_libros"))
					_box(Vector3(0.44, 0.14, 4.4), Vector3(x, 3.8, az), wood)
				3:
					for merlon in 2:
						_box(Vector3(0.42, 0.68, 1.0), Vector3(x, 4.1, az - merlon * 2.2), wall)
				4:
					_box(Vector3(0.22, 5.3, 0.2), Vector3(x, 2.65, az), wood)
					_box(Vector3(0.94, 1.35, 0.07), Vector3(x * 0.8, 4.48, az), _material(Color.WHITE, "barco_vela"))
				5:
					for bulb in 6:
						_box(Vector3(0.14, 0.16, 0.14), Vector3(x, 3.86, az - bulb * 0.72), glow if bulb % 2 else accent)
	if _bag_mesh == null:
		var pieces := [MeshKit.ellip(Vector3.ZERO, Vector3(0.39, 0.13, 0.23), Color("#91885b"), Vector3.ZERO, MeshKit.MATTE, 12)]
		for side in [-1, 1]:
			pieces.append(MeshKit.ellip(Vector3(side * 0.36, 0.025, 0), Vector3(0.075,0.10,0.18), Color("#81764e"), Vector3.ZERO, MeshKit.MATTE, 8))
		_bag_mesh = Scenery.toy(pieces)
	for row in 2:
		for col in 3 - row:
			var bag := MeshInstance3D.new()
			bag.mesh = _bag_mesh
			world.add_child(bag)
			bag.position = Vector3(2.42, 0.13 + row * 0.20, z - 2.8 - col * 0.69 - row * 0.32)
			bag.rotation.y = PI * 0.5 + 0.05 * sin(section + col)
	_covers.append(AABB(Vector3(2.19, 0, z - 4.52), Vector3(0.46, 0.36, 2.1)))
	for side in [-1.0, 1.0]:
		_box(Vector3(0.28, 3.8, SECTION_DEPTH), Vector3(side * 3.05, 1.9, z - SECTION_DEPTH * 0.5), wall, true)
		_box(Vector3(0.35, 0.24, SECTION_DEPTH), Vector3(side * 2.98, 0.12, z - SECTION_DEPTH * 0.5), dark)
		_box(Vector3(0.24, 3.25, 0.31), Vector3(side * 1.7, 1.625, z - 1.25), frame, true)
		_box(Vector3(0.26, 0.28, 0.34), Vector3(side * 1.7, 0.24, z - 1.25), accent)
		var trim_z: float = z - (4.25 if side < 0.0 else 5.35)
		_box(Vector3(0.76, 0.16, 2.6), Vector3(side * 2.72, 2.93, trim_z), frame)
		_box(Vector3(0.10, 0.97, 1.75), Vector3(side * 2.89, 2.11, trim_z), frame)
		_box(Vector3(0.04, 0.76, 1.54), Vector3(side * 2.82, 2.11, trim_z), dark)
		_box(Vector3(0.055, 0.84, 0.07), Vector3(side * 2.79, 2.11, trim_z), frame)
		_box(Vector3(0.21, 0.075, 1.83), Vector3(side * 2.78, 1.65, trim_z), accent)
		for dash in 4:
			_box(Vector3(0.055, 0.012, 0.65), Vector3(side * 1.53, 0.008, z - 1.2 - dash * 2.4), line)
	_box(Vector3(3.65, 0.27, 0.32), Vector3(0, 3.19, z - 1.25), frame, true)
	_box(Vector3(0.85, 0.31, 0.085), Vector3(0, 2.93, z - 1.09), dark)
	var sign := Label3D.new()
	sign.text = "%02d" % (section + 1)
	sign.font_size = 92
	sign.pixel_size = 0.0026
	sign.outline_size = 0
	sign.modulate = Color("#f7ddb3")
	sign.position = Vector3(0, 2.93, z - 1.035)
	world.add_child(sign)

	# Escenografía fuera de la línea de tiro: cartelería, luminarias y atrezzo por sala.
	var motifs := ["fabrica_carteles", "estante_libros", "fabrica_rayas", "castillo_estandartes", "barco_mapa", "feria_carteles"]
	var poster := _material(Color.WHITE, motifs[section])
	for side in [-1, 1]:
		var place := Vector3(side * 2.65, 1.96, z - RANGE[section] + 0.45)
		_box(Vector3(0.9, 1.13, 0.08), place, frame)
		_box(Vector3(0.84, 1.06, 0.035), place + Vector3(0, 0, 0.061), poster)
		for tier in 2:
			var crate := Vector3(side * (2.43 + tier * 0.08), 0.28 + 0.52 * tier, z - RANGE[section] + 1.1)
			_box(Vector3(0.78 - tier * 0.12, 0.53, 0.64), crate, wood)
			_box(Vector3(0.09, 0.55, 0.67), crate + Vector3(0.23,0,0), frame)
		var lamp := _material(Color("#ffecba"))
		lamp.emission_enabled = true
		lamp.emission = Color("#ffc474")
		_box(Vector3(0.42, 0.10, 0.24), Vector3(side * 1.28, 3.01, z - 1.19), lamp)
	# Dos paneles desfasados forman esquinas. La base del recorte permanece en el suelo.
	for side in [-1.0, 1.0]:
		var corner_z: float = z - float(RANGE[section]) - (0.0 if side < 0 else 1.15)
		_box(Vector3(1.34, 3.18, 0.25), Vector3(side * 2.39, 1.59, corner_z), wall, true)
		_box(Vector3(0.14, 3.24, 0.33), Vector3(side * 1.75, 1.62, corner_z), frame, true)
		_box(Vector3(1.38, 0.13, 0.28), Vector3(side * 2.39, 2.24, corner_z + 0.014), accent)
		_box(Vector3(0.22, 0.35, 0.34), Vector3(side * 1.75, 0.175, corner_z), accent)
		_spots.append({
			"hidden": Vector3(side * 2.42, 0.035, corner_z - 0.48),
			"out": Vector3(side * 0.93, 0.035, corner_z - 0.48), "angle": side * -0.10,
		})

	# El tercer recorte sube detrás de un parapeto bajo.
	var box_center := Vector3(0.12, 0.366, z - float(RANGE[section]) - 2.45)
	_box(Vector3(1.48, 0.73, 0.75), box_center, wood, true)
	_box(Vector3(1.53, 0.10, 0.80), box_center + Vector3(0, 0.35, 0), frame, true)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.11, 0.61, 0.055), box_center + Vector3(side * 0.60, 0, 0.39), frame)
	_box(Vector3(0.40, 0.14, 0.045), box_center + Vector3(0, 0.04, 0.39), accent)
	_spots.append({
		"hidden": Vector3(0.12, -1.56, box_center.z - 0.59),
		"out": Vector3(0.12, 0.15, box_center.z - 0.59), "angle": 0.02,
	})


func _material(color: Color, texture_name: String = "") -> StandardMaterial3D:
	var key := str(color) + texture_name
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.93
		if not texture_name.is_empty():
			material.albedo_texture = load("res://assets/tex/%s.png" % texture_name) as Texture2D
			var normal := "res://assets/tex/%s_n.png" % texture_name
			if ResourceLoader.exists(normal):
				material.normal_enabled = true
				material.normal_texture = load(normal)
				material.normal_scale = 0.65
		_materials[key] = material
	return _materials[key]


func _box(dimensions: Vector3, at: Vector3, material: Material, cover: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	world.add_child(instance)
	if cover:
		_covers.append(AABB(at - dimensions * 0.5, dimensions))


static func sample_target_fps() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	var cap := Engine.max_fps
	var target := minf(60.0, hz) if hz > 0 else 60.0
	return minf(target, cap) if cap > 0 else target


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := float(now - _last_sample_us) / 1000000.0
	_last_sample_us = now
	if delta > 0.5:
		_sample_time = 0.0
		_sample_frames = 0
		return
	_sample_time += delta
	_sample_frames += 1
	if _sample_time < 3.0:
		return
	var fps := float(_sample_frames) / _sample_time
	_sample_time = 0.0
	_sample_frames = 0
	var target := sample_target_fps()
	if fps < target * 0.80:
		_scale = maxf(0.55, _scale - 0.1)
		_good_samples = 0
	elif fps >= target * 0.95:
		_good_samples += 1
		if _good_samples >= 4:
			_scale = minf(_quality_ceiling, _scale + 0.05)
			_good_samples = 0
	else:
		_good_samples = 0
	resize_for(_field_size)
