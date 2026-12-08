class_name Entrenamiento3D
extends Node
## Escenario 3D del ejercicio de identificación. Reutiliza los modelos GLB del juego y
## el soldadito plástico de MeshKit. La lógica de puntuación sigue en Entrenamiento.

const MESH_KIT = preload("res://scripts/mesh_kit.gd")
const ENEMY_MODELS := {
	"oso": "res://modelos_ia/oso_pardo.glb",
	"conejo": "res://modelos_ia/conejo_gris.glb",
	"muneca": "res://modelos_ia/muneca.glb",
	"cascanueces": "res://modelos_ia/cascanueces.glb"
}

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var actors: Dictionary = {}
var model_cache: Dictionary = {}
var floor_mat: StandardMaterial3D
var _time := 0.0
var render_scale := 0.72
var _quality_ceiling: float = 1.0
var _sample_time: float = 0.0
var _sample_frames: int = 0
var _good_samples: int = 0


func _ready() -> void:
	_build_world()


func texture() -> ViewportTexture:
	return viewport.get_texture() if viewport else null


func set_active(active: bool) -> void:
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	set_process(active)


func set_quality(high: bool) -> void:
	_quality_ceiling = 1.0 if high else 0.8
	render_scale = _quality_ceiling
	_sample_time = 0.0
	_sample_frames = 0
	_good_samples = 0
	if viewport:
		viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED


func resize_for(size: Vector2) -> void:
	if viewport == null:
		return
	var native_size := Vector2(get_tree().root.size)
	var ratio := minf(native_size.x / maxf(size.x, 1.0), native_size.y / maxf(size.y, 1.0))
	var w := maxi(2, int(round(size.x * ratio * render_scale)))
	var h := maxi(2, int(round(size.y * ratio * render_scale)))
	var next_size := Vector2i(w, h)
	if viewport.size != next_size:
		viewport.size = next_size


func _build_world() -> void:
	viewport = SubViewport.new()
	viewport.name = "Training3DViewport"
	viewport.size = Vector2i(720, 1280)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)

	world = Node3D.new()
	world.name = "ToyTrainingRange"
	viewport.add_child(world)

	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4777A5")
	sky_mat.sky_horizon_color = Color("#E6B77D")
	sky_mat.ground_bottom_color = Color("#51453D")
	sky_mat.ground_horizon_color = Color("#C39A70")
	environment.sky = sky
	sky.sky_material = sky_mat
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#D7DCE5")
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world.add_child(env)

	camera = Camera3D.new()
	camera.name = "TrainingCamera"
	camera.fov = 52.0
	camera.position = Vector3(0, 5.2, 14.5)
	world.add_child(camera)
	camera.look_at(Vector3(0, 1.15, 0), Vector3.UP)
	camera.current = true

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	world.add_child(sun)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-5, 5, 5)
	fill.light_color = Color("#B9D7FF")
	fill.light_energy = 2.0
	fill.omni_range = 18.0
	world.add_child(fill)

	_add_box("Floor", Vector3(24, 0.35, 34), Vector3(0, -0.2, -3), Color("#8C806B"))
	_add_box("BackWall", Vector3(24, 7, 0.5), Vector3(0, 3.2, -12), Color("#68717A"))
	_add_box("LeftWall", Vector3(0.5, 7, 25), Vector3(-11.5, 3.2, -2), Color("#78818A"))
	_add_box("RightWall", Vector3(0.5, 7, 25), Vector3(11.5, 3.2, -2), Color("#78818A"))
	_add_box("TargetRail", Vector3(20, 0.18, 0.45), Vector3(0, 0.1, -3.2), Color("#C28B4D"))
	for x in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_add_box("RangePost", Vector3(0.18, 3.5, 0.18), Vector3(x, 1.75, -10.5), Color("#4B535C"))
	for z in [-7.0, -2.0, 3.0]:
		_add_box("LaneMark", Vector3(18, 0.025, 0.12), Vector3(0, 0.0, z), Color("#E7D7B5"))
	set_process(false)


func _add_box(label: String, dimensions: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	world.add_child(mi)


func _enemy_path(art_key: String) -> String:
	if art_key.contains("oso"):
		return ENEMY_MODELS["oso"]
	if art_key.contains("conejo"):
		return ENEMY_MODELS["conejo"]
	if art_key.contains("muneca"):
		return ENEMY_MODELS["muneca"]
	return ENEMY_MODELS["cascanueces"]


func _make_actor(is_enemy: bool, art_key: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ZombieToy" if is_enemy else "PlasticAlly"
	var visual: Node3D
	if is_enemy:
		var path := _enemy_path(art_key)
		if not model_cache.has(path):
			var packed := load(path) as PackedScene
			model_cache[path] = packed
		var packed_scene: PackedScene = model_cache[path]
		if packed_scene:
			visual = packed_scene.instantiate() as Node3D
		else:
			visual = _fallback_toy()
		visual.scale = Vector3.ONE * 1.35
		visual.rotation.y = PI
	else:
		var soldier := MeshInstance3D.new()
		soldier.name = "GreenPlasticSoldier"
		soldier.mesh = MESH_KIT.soldier()
		soldier.scale = Vector3.ONE * 3.0
		visual = soldier
	root.add_child(visual)
	return root


func _fallback_toy() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.42
	mesh.height = 0.9
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#B56A4A")
	mat.roughness = 0.35
	mat.metallic = 0.0
	body.material_override = mat
	root.add_child(body)
	return root


## specs: [{slot, foot: Vector2, height, enemy, art_key, active}]
func sync_targets(specs: Array, canvas_size: Vector2) -> void:
	if viewport == null or camera == null:
		return
	resize_for(canvas_size)
	var live: Dictionary = {}
	for spec in specs:
		if not bool(spec.get("active", false)):
			continue
		var key := int(spec.get("slot", -1))
		if key < 0:
			continue
		live[key] = true
		var actor: Node3D = actors.get(key)
		var is_enemy := bool(spec.get("enemy", true))
		var art_key := String(spec.get("art_key", ""))
		if actor == null or not is_instance_valid(actor) or bool(actor.get_meta("enemy", not is_enemy)) != is_enemy or String(actor.get_meta("art_key", "")) != art_key:
			if actor and is_instance_valid(actor):
				actor.queue_free()
			actor = _make_actor(is_enemy, art_key)
			actor.set_meta("enemy", is_enemy)
			actor.set_meta("art_key", art_key)
			world.add_child(actor)
			actors[key] = actor
		var foot: Vector2 = spec.get("foot", Vector2.ZERO)
		var vp_pos := Vector2(foot.x * float(viewport.size.x) / maxf(canvas_size.x, 1.0), foot.y * float(viewport.size.y) / maxf(canvas_size.y, 1.0))
		var origin := camera.project_ray_origin(vp_pos)
		var direction := camera.project_ray_normal(vp_pos)
		if absf(direction.y) < 0.0001:
			continue
		var distance := (-4.0 - origin.z) / direction.z
		var ground := origin + direction * distance
		actor.position = Vector3(ground.x, ground.y, -4.0)
		var target_height := float(spec.get("height", 190.0)) * float(viewport.size.y) / maxf(canvas_size.y, 1.0)
		var world_height := 2.0 * maxf(distance, 1.0) * tan(deg_to_rad(camera.fov * 0.5)) * target_height / float(viewport.size.y)
		var nominal := 1.65 if is_enemy else 0.65
		var scale_factor := clampf(world_height / nominal, 0.55, 5.0)
		actor.scale = Vector3.ONE * scale_factor
		actor.visible = true
	for key in actors.keys():
		if not live.has(key):
			var old: Node3D = actors[key]
			if is_instance_valid(old):
				old.queue_free()
			actors.erase(key)


func _process(delta: float) -> void:
	if OS.has_feature("mobile"):
		_sample_time += delta
		_sample_frames += 1
		if _sample_time >= 3.0:
			var fps: float = float(_sample_frames) / _sample_time
			_sample_time = 0.0
			_sample_frames = 0
			if fps < 48.0:
				render_scale = maxf(0.55, render_scale - 0.1)
				_good_samples = 0
			elif fps >= 57.0:
				_good_samples += 1
				if _good_samples >= 4:
					render_scale = minf(_quality_ceiling, render_scale + 0.05)
					_good_samples = 0
			else:
				_good_samples = 0
	_time += delta
	for actor in actors.values():
		if not is_instance_valid(actor):
			continue
		var phase := float(actor.get_meta("phase", 0.0))
		if phase == 0.0:
			phase = randf_range(0.0, TAU)
			actor.set_meta("phase", phase)
		actor.rotation.y = PI + sin(_time * 1.8 + phase) * 0.08
		actor.position.y += sin(_time * 2.5 + phase) * delta * 0.025
