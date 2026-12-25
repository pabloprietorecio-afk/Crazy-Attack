class_name Dioramas
extends RefCounted

# Suelo y material de la superficie jugable por mundo.
const SURFACES := {
	"navidad": ["madera", "navidad_tejido"],
	"mercado": ["nieve", "mercado_adoquin"],
	"estacion": ["piedras", "vias_mina"],
	"japones": ["tierra", "tablas"],
	"relojero": ["madera", "tablas"],
	"egipto": ["arena", "piedras"],
	"arcade": ["vinilo", "panel"],
	"museo": ["cocina_marmol", "cocina_marmol"],
	"aldea": ["nieve", "polo_nieve"],
	"flotante": ["roca_cueva", "tablas"],
	"bosque_luz": ["tierra", "tablas"],
	"dulces": ["formica", "cocina_tabla"],
}

static func _models(theme: String) -> Array:
	match theme:
		"navidad":
			return [func() -> Mesh: return RinconesTanda7._fir_mesh(true),
				func() -> Mesh: return gift_mesh(),
				func() -> Mesh: return RinconesTanda7._sleigh_mesh()]
		"mercado":
			return [func() -> Mesh: return RinconesTanda6._cotton_stand_mesh(),
				func() -> Mesh: return RinconesTanda7._cane_lamp_mesh(),
				func() -> Mesh: return RinconesTanda6._carousel_mesh()]
		"estacion":
			return [func() -> Mesh: return RinconesTanda7._bridge_irons_mesh(),
				func() -> Mesh: return Scenery._bench_mesh(),
				func() -> Mesh: return RinconesExtremos._cart_mesh(false)]
		"japones":
			return [func() -> Mesh: return RinconesTanda7._fern_mesh(),
				func() -> Mesh: return RinconesExtremos._lantern_mesh(),
				func() -> Mesh: return Scenery._tulip_mesh(Color.LIGHT_PINK)]
		"relojero":
			return [func() -> Mesh: return EscenasNuevas._clock_mesh(),
				func() -> Mesh: return RinconesOficios._magnifier_mesh(),
				func() -> Mesh: return RinconesTanda6._gear_mesh(2.4, 18, Color.GOLDENROD)]
		"egipto":
			return [func() -> Mesh: return RinconesTanda7._torch_mesh(),
				func() -> Mesh: return RinconesExtremos._chest_mesh(),
				func() -> Mesh: return RinconesTanda6._coffin_mesh()]
		"arcade":
			return [func() -> Mesh: return Hamburgueseria._jukebox_mesh(),
				func() -> Mesh: return Hamburgueseria._stool_mesh(),
				func() -> Mesh: return RinconesOficios._monitor_mesh()]
		"museo":
			return [func() -> Mesh: return RinconesTanda7._bones_mesh(),
				func() -> Mesh: return RinconesExtremos._fossil_mesh(),
				func() -> Mesh: return RinconesTanda7._toy_dino_mesh(Color.OLIVE_DRAB,true)]
		"aldea":
			return [func() -> Mesh: return RinconesTanda7._workshop_mesh(),
				func() -> Mesh: return RinconesExtremos._fir_mesh(0.8),
				func() -> Mesh: return RinconesTanda7._reindeer_mesh()]
		"flotante":
			return [func() -> Mesh: return RinconesTanda7._island_mesh(),
				func() -> Mesh: return RinconesTanda7._tower_mesh(Color.TEAL),
				func() -> Mesh: return Scenery._pinwheel_mesh()]
		"bosque_luz":
			return [func() -> Mesh: return RinconesExtremos._glow_shroom_mesh(Color.AQUAMARINE),
				func() -> Mesh: return RinconesTanda7._fern_mesh(),
				func() -> Mesh: return RinconesExtremos._cave_crystal_mesh(Color.MEDIUM_PURPLE)]
		"dulces":
			return [func() -> Mesh: return RinconesTanda7._cane_mesh(6.0),
				func() -> Mesh: return RinconesTanda6._cotton_stand_mesh(),
				func() -> Mesh: return Hamburgueseria._shake_mesh(Color.PINK)]
	return []

static func build(s: Scenery, theme: String) -> void:
	var models := _models(theme)
	if models.is_empty():
		return
	var surfaces: Array = SURFACES[theme]
	var ambience := AudioStreamPlayer.new()
	var loop := load("res://assets/audio/ambientes/%s.wav" % theme) as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	ambience.stream = loop
	ambience.bus = &"Efectos"
	ambience.volume_db = -16.0
	s.root.add_child(ambience)
	ambience.play()
	if theme in ["mercado", "navidad"]:
		_christmas_room(s, theme)
		return
	if theme != "flotante":
		s._ground(Scenery.tex(surfaces[0], 0.085, 0.85, Color("#bcb5ac")), 160.0)
	var length := s.total + 80.0
	s._mesh(MeshKit.box(Vector3(8.7, 0.5, length)), Scenery.tex(surfaces[1], 0.105, 0.72, Color("#cabdb0")), Vector3(0, -0.25, 30.0 - length * 0.5))
	for i in models.size():
		var key := "%s_%d" % [theme, i]
		s._type(key, Scenery.cached(key, models[i]), null, true, 165.0)
	if theme in ["estacion", "navidad", "aldea"]:
		_railway(s, Vector3(22.0, Scenery.LOW, -29.0))
	var z := 8.0
	var cluster := 0
	while z > -s.total:
		var side := 1.0 if cluster % 2 == 0 else -1.0
		var anchor := Vector3(side * s.r.randf_range(19, 27), Scenery.LOW, z)
		var primary := "%s_0" % theme
		if cluster % 3 == 2:
			s._put(primary, Scenery.xf(anchor, -side * 0.42, Vector3.ONE * 1.55))
		for i in s.r.randi_range(1, 2):
			var offset := Vector3(side * s.r.randf_range(-4, 8), 0, s.r.randf_range(-13, 13))
			s._put("%s_1" % theme, Scenery.xf(anchor + offset, s.r.randf_range(-0.5, 0.5), Vector3.ONE * s.r.randf_range(1.1, 1.7)))
		var landmark := MeshInstance3D.new()
		landmark.mesh = Scenery.cached("%s_2" % theme, models[2])
		s.root.add_child(landmark)
		landmark.position = Vector3(-side * 28, Scenery.LOW, z - 13)
		landmark.scale = Vector3.ONE * 2.2
		landmark.visibility_range_end = 180.0
		if theme in ["mercado", "relojero", "flotante"]:
			var rotation_axis := "rotation:y" if theme == "mercado" else "rotation:z"
			var spin := landmark.create_tween().set_loops()
			spin.tween_property(landmark, rotation_axis, TAU, 15.0).from(0.0)
		z -= s.r.randf_range(38, 58)
		cluster += 1

const PAYLOADS := {
	"navidad": [
		"adorno",
		"regalo"
	],
	"mercado": [
		"carambano",
		"nieve"
	],
	"aldea": [
		"regalo",
		"nieve"
	],
	"hielo": [
		"carambano",
		"nieve"
	],
	"relojero": [
		"rueda",
		"rueda"
	],
	"fabrica": [
		"rueda",
		"pintura"
	],
	"jardin": [
		"maceta",
		"maceta"
	],
	"japones": [
		"maceta",
		"maceta"
	],
	"ciudad": [
		"bloque",
		"bloque"
	],
	"museo": [
		"fosil",
		"fosil"
	],
	"arcade": [
		"bloque",
		"bloque"
	]
}

static func falling_mesh(kind: String) -> Mesh:
	match kind:
		"rueda":
			return RinconesTanda6._gear_mesh(1.1, 14, Color.GOLDENROD)
		"pintura":
			return RinconesTanda6._paint_cans_mesh()
		"bloque":
			return Scenery._brick_mesh(Vector3(1.6, 0.9, 1.0), Color.CRIMSON, 3, 2)
		"fosil":
			return RinconesExtremos._fossil_mesh()
		"regalo":
			return gift_mesh()
		"adorno":
			return Scenery.toy([Scenery.P(MeshKit.sphere(0.95, 24, 16), Vector3.ZERO, Color.CRIMSON), Scenery.P(MeshKit.cylinder(0.23, 0.32, 12), Vector3.UP, Color.GOLD)])
		"carambano":
			return Scenery.toy([Scenery.P(MeshKit.cylinder(0.02, 2.4, 8, 0.52), Vector3.ZERO, Color.SKY_BLUE)])
		"chispa":
			return Scenery.toy([Scenery.P(MeshKit.sphere(0.7, 12, 8), Vector3.ZERO, Color.CYAN, Vector3(1,1.4,1), Vector3.ZERO, MeshKit.GLOW)])
		"maceta":
			return Scenery.toy([Scenery.P(MeshKit.cylinder(0.58, 1.35, 18, 0.91), Vector3.ZERO, Color.SIENNA), Scenery.P(MeshKit.cylinder(0.96, 0.24, 18), Vector3.UP * 0.65, Color.CORAL), Scenery.P(MeshKit.cylinder(0.83, 0.04, 18), Vector3.UP * 0.78, Color.SADDLE_BROWN)])
	return Scenery.toy([Scenery.P(MeshKit.sphere(1.0, 20, 12), Vector3.ZERO, Color.SNOW)])

## Piezas fotográficas situadas en el mundo. Cada textura se carga sólo en su misión.
static func dress(parent: Node3D, theme: String, length: float, staged: bool = false) -> void:
	var is_new := SURFACES.has(theme)
	var layers := 3 if is_new else 1
	var deadline := Time.get_ticks_usec() + 8000
	for i in layers:
		var key := "%s_%d" % [theme, i] if is_new else theme
		var art := load("res://assets/dioramas/%s.webp" % key) as Texture2D
		if art == null:
			continue
		var height: float = [17.0, 10.0, 13.0][i]
		if theme == "navidad":
			height = [23.0, 12.0, 5.0][i]
		elif theme == "mercado":
			height = [8.4, 8.0, 11.5][i]
		var step := 105.0 if is_new else 160.0
		if theme == "mercado":
			step = [24.0, 19.0, 36.0][i]
		elif theme == "navidad":
			step = [200.0, 140.0, 18.0][i]
		var z := -24.0 - i * 27.0
		var count := 0
		while z > -length + 8.0:
			var side := 1.0 if (count + i) % 2 == 0 else -1.0
			var prop := Sprite3D.new()
			prop.texture = art
			if theme == "mercado":
				prop.modulate = Color("#d6cccf")
			prop.pixel_size = height / art.get_height()
			prop.offset.y = art.get_height() * 0.5
			prop.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			prop.alpha_scissor_threshold = 0.25
			prop.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			prop.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			prop.visibility_range_end = 145.0
			prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(prop)
			var half_width := art.get_width() * prop.pixel_size * 0.5
			prop.position = Vector3(side * (6.0 + half_width + (2.0 if i == 2 else 0.0)), Scenery.LOW + 0.04, z)
			if theme in ["mercado", "navidad"]:
				prop.position.y = -0.10
			if theme == "navidad" and i == 0 and count == 0:
				prop.position = Vector3(15, -0.1, -51)
			z -= step
			count += 1
			if staged and Time.get_ticks_usec() >= deadline:
				await parent.get_tree().process_frame
				deadline = Time.get_ticks_usec() + 8000


static func locomotive() -> ArrayMesh:
	var red := Color("#a52c31")
	var brass := Color("#d0a151")
	var black := Color("#26302d")
	var pieces := [
		Scenery.P(MeshKit.box(Vector3(2.2, 0.6, 5.2)), Vector3(0, 0.94, 0), red),
		Scenery.P(MeshKit.cylinder(0.85, 2.95, 20), Vector3(0, 1.94, -0.75), Color("#234d40"), Vector3.ONE, Vector3(90, 0, 0)),
		Scenery.P(MeshKit.cylinder(0.36, 1.05, 14, 0.56), Vector3(0, 3.04, -1.6), black),
		Scenery.P(MeshKit.box(Vector3(2.25, 0.2, 1.95)), Vector3(0, 3.55, 1.55), black),
		Scenery.P(MeshKit.box(Vector3(1.95, 1.1, 1.78)), Vector3(0, 1.65, 1.54), red)]
	for side in [-1, 1]:
		for z in [-1.65, 0.0, 1.55]:
			pieces.append(Scenery.P(MeshKit.cylinder(0.63, 0.24, 16), Vector3(side * 1.04, 0.7, z), black, Vector3.ONE, Vector3(0,0,90)))
			pieces.append(Scenery.P(MeshKit.cylinder(0.32, 0.26, 12), Vector3(side * 1.09, 0.7, z), brass, Vector3.ONE, Vector3(0,0,90)))
		for z in [0.83, 2.25]:
			pieces.append(Scenery.P(MeshKit.box(Vector3(0.16, 1.3, 0.14)), Vector3(side * 0.89, 2.88, z), brass))
	for z in [-1.62, -0.45]:
		pieces.append(Scenery.P(MeshKit.cylinder(0.87, 0.11, 20), Vector3(0, 1.94, z), brass, Vector3.ONE, Vector3(90,0,0)))
	return Scenery.toy(pieces)


static func _railway(s: Scenery, center: Vector3) -> void:
	var radius := 10.0
	for r in [radius - 0.8, radius + 0.8]:
		var rail := TorusMesh.new()
		rail.inner_radius = r - 0.08
		rail.outer_radius = r + 0.08
		rail.rings = 64
		rail.ring_segments = 5
		s._mesh(rail, Scenery.flat_mat(Color.SLATE_GRAY, 0.28), center + Vector3.UP * 0.21)
	s._type("sleeper", MeshKit.box(Vector3(2.4, 0.18, 0.42)), Scenery.tex("madera", 0.8))
	for i in 48:
		var a := i * TAU / 48.0
		s._put("sleeper", Scenery.xf(center + Vector3(cos(a) * radius, 0.09, -sin(a) * radius), a))
	var hub := Node3D.new()
	s.root.add_child(hub)
	hub.position = center
	var engine := MeshInstance3D.new()
	engine.mesh = Scenery.cached("locomotora", locomotive)
	hub.add_child(engine)
	engine.position = Vector3(radius, 0.24, 0)
	hub.create_tween().set_loops().tween_property(hub, "rotation:y", TAU, 15.0).from(0.0)


static func gift_mesh() -> ArrayMesh:
	var parts := [Scenery.P(MeshKit.box(Vector3(2, 2, 2)), Vector3.UP, Color.FIREBRICK)]
	for size in [Vector3(0.29, 2.04, 2.04), Vector3(2.04, 2.04, 0.29)]:
		parts.append(Scenery.P(MeshKit.box(size), Vector3.UP, Color.GOLDENROD))
	for side in [-1, 1]:
		parts.append(MeshKit.ellip(Vector3(side * 0.33, 2.17, 0), Vector3(0.42, 0.19, 0.17), Color.GOLD, Vector3(0, 0, side * 25)))
	return Scenery.toy(parts)

static func _christmas_room(s: Scenery, theme: String) -> void:
	var indoors := theme == "navidad"
	var depth := s.total + 900.0
	var ground := PlaneMesh.new()
	ground.size = Vector2(490, depth)
	var floor_tex := "madera" if indoors else "nieve"
	s._mesh(ground, Scenery.tex(floor_tex, 0.07, 0.74, Color("#88745e") if indoors else Color("#506989")), Vector3(0,-0.12,80 - depth * 0.5))
	var path := PlaneMesh.new()
	path.size = Vector2(12.0 if indoors else 17.0, depth)
	s._mesh(path, Scenery.tex(SURFACES[theme][1], 0.12 if indoors else 0.23, 0.90 if indoors else 0.48, Color("#dbb392") if indoors else Color("#7688ac"), 0.55), Vector3(0,-0.02,80 - depth * 0.5))
	if indoors:
		_railway(s, Vector3(15, -0.10, -51))
	else:
		var carousel := s._mesh(Scenery.cached("market_carousel", RinconesTanda6._carousel_mesh), null, Vector3(-20,-0.10,-45), true)
		carousel.create_tween().set_loops().tween_property(carousel,"rotation:y",TAU,19.0).from(0.0)
	var brass := Scenery.flat_mat(Color("#886637"), 0.40)
	s._type("guirnalda_poste", MeshKit.cylinder(0.10, 8.0, 10), brass, false, 120.0)
	s._type("guirnalda_cable", MeshKit.box(Vector3(1.0, 0.045, 0.045)), brass, false, 120.0)
	var bulbs := Scenery.flat_mat(Color("#ffe2a4"), 0.35, 1.8).duplicate() as StandardMaterial3D
	s._type("guirnalda_luz", MeshKit.sphere(0.14, 8, 4), bulbs, false, 110.0)
	var glow := s.root.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glow.tween_property(bulbs, "emission_energy_multiplier", 0.75, 1.6)
	glow.tween_property(bulbs, "emission_energy_multiplier", 1.8, 1.6)
	for depth_offset in [36.0, 94.0]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffb057")
		lamp.light_energy = 2.4
		lamp.omni_range = 14.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 32.0
		s.root.add_child(lamp)
		lamp.position = Vector3(-8.5, 3.0, -depth_offset)
	var z := -31.0
	while z > -s.total:
		for side in [-1,1]:
			s._put("guirnalda_poste", Scenery.xf(Vector3(side * 10, 4.0, z)))
		for i in 20:
			var u := i / 20.0
			var h := 7.95 - 0.9 * sin(PI*u)
			var next_h := 7.95 - 0.9 * sin(PI*(u+0.05))
			s._put("guirnalda_cable", Scenery.xf(Vector3(-9.5+i,(h+next_h)*0.5,z), 0.0, Vector3.ONE, 0.0, atan(next_h-h)))
			s._put("guirnalda_luz", Scenery.xf(Vector3(-10+i,h-0.13,z)))
		z -= 52.0 if indoors else 28.0
