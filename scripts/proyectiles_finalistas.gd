extends RefCounted

## Objetos de los finalistas que atacan mediante un lanzamiento en arco.
static func mesh_for(look: String) -> Mesh:
	return Scenery.cached("tiro_finalista_" + look, func() -> Mesh: return _build(look))


static func _build(look: String) -> Mesh:
	match look:
		"huevo":
			return _egg()
		"zanahoria":
			return RinconesTanda6._carrot_mesh()
		"jengibre":
			return _cookie()
		"muneco_nieve":
			return Dioramas.falling_mesh("nieve")
		"reno":
			return Dioramas.falling_mesh("adorno")
		"duende":
			return Dioramas.gift_mesh()
		"obrero":
			return Dioramas.falling_mesh("bloque")
		"radiocontrol":
			return _wheel()
		"oficinista":
			return RinconesOficios._mug_mesh(Color.STEEL_BLUE)
		"hojalata":
			return Dioramas.falling_mesh("rueda")
		"camarera":
			return Hamburgueseria._burger_mesh(false)
		"doctor":
			return RinconesOficios._syringe_mesh(Color.AQUAMARINE)
		"enfermera":
			return RinconesOficios._plaster_mesh()
		"bibliotecaria":
			return RinconesOficios._standing_book_mesh(Color.DARK_RED)
		"marioneta":
			return _spool()
		"arenoso":
			return Scenery._bucket_mesh(Color.ORANGE_RED)
		"explorador":
			return RinconesExtremos._lantern_mesh()
		"gnomo":
			return Scenery._mushroom_mesh()
		"unicornio":
			return EscenasNuevas._glow_star_mesh()
		"platillos":
			return Scenery.toy([MeshKit.part(MeshKit.cylinder(1, 0.1, 32), Vector3.ZERO, Color.GOLD), MeshKit.ellip(Vector3.UP * 0.08, Vector3(0.35, 0.20, 0.35), Color.GOLDENROD)])
		"dino_felpa":
			return RinconesExtremos._fossil_mesh()
		"banista":
			return EscenasNuevas._lifebuoy_mesh()
		"buzo":
			return RinconesExtremos._anchor_mesh()
		"juguete_roto":
			return Dioramas.falling_mesh("chispa")
		"cria_dino":
			return RinconesTanda7._boulder_mesh(4)
		"algodon":
			return Scenery.toy([MeshKit.part(MeshKit.cylinder(0.08, 1.4), Vector3.DOWN * 0.6, Color.WHEAT), MeshKit.ellip(Vector3.UP * 0.4, Vector3(0.68, 0.94, 0.68), Color.HOT_PINK)])
		"resorte":
			return _spring()
		"acomodador":
			return RinconesOficios._popcorn_mesh()
		"oveja":
			return EscenasNuevas._pillow_mesh()
		"fantasma":
			return RinconesTanda6._candle_mesh(1)
		"murcielago":
			return RinconesTanda6._spider_mesh()
		"astronauta":
			return EscenasNuevas._planet_mesh(Color.PURPLE, Color.GOLD, true)
		"esqueleto":
			return _bone()
		"caballito":
			return RinconesTanda7._hay_mesh()
		"momiita":
			return RinconesOficios._roll_mesh()
		"pirata":
			return RinconesTanda7._barrel_mesh()
		"loro":
			return _feather()
		"esquiador":
			return Dioramas.falling_mesh("carambano")
		"minero":
			return RinconesExtremos._crystal_mesh(Color.TURQUOISE)
	push_error("Finalista sin proyectil: " + look)
	return null


static func _egg() -> Mesh:
	var arrays := MeshKit.sphere(1.0, 32, 24).get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var v := vertices[i]
		var width := 0.78 - 0.15 * v.y
		vertices[i] = Vector3(v.x * width, v.y, v.z * width)
		normals[i] = Vector3(v.x, width * v.y + 0.15 * (1.0 - v.y * v.y), v.z).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Scenery.flat_mat(Color("#FFF0D0"), 0.7))
	return mesh


static func _cookie() -> Mesh:
	var pieces := [MeshKit.part(MeshKit.cylinder(1, 0.32, 24), Vector3.ZERO, Color.PERU)]
	for i in 6:
		var angle := i * TAU / 6
		pieces.append(MeshKit.ellip(Vector3(cos(angle) * 0.62, 0.16, sin(angle) * 0.62), Vector3(0.12, 0.06, 0.12), Color.SADDLE_BROWN))
	return Scenery.toy(pieces)


static func _wheel() -> Mesh:
	return Scenery.toy([MeshKit.part(MeshKit.cylinder(1, 0.55, 24), Vector3.ZERO, Color.DARK_SLATE_GRAY, Vector3.ONE, Vector3(0, 0, 90)),
		MeshKit.part(MeshKit.cylinder(0.6, 0.59, 12), Vector3.ZERO, Color.SILVER, Vector3.ONE, Vector3(0, 0, 90))])


static func _spool() -> Mesh:
	var pieces := [MeshKit.part(MeshKit.cylinder(0.56, 1.4), Vector3.ZERO, Color.CRIMSON)]
	for y in [-0.7, 0.7]:
		pieces.append(MeshKit.part(MeshKit.cylinder(0.8, 0.16), Vector3.UP * y, Color.BURLYWOOD))
	return Scenery.toy(pieces)


static func _spring() -> Mesh:
	var pieces := []
	var prev := Vector3(0.55, -0.85, 0)
	for i in range(1, 49):
		var u := i / 48.0
		var point := Vector3(0.55 * cos(u * TAU * 3), -0.85 + 1.7 * u, 0.55 * sin(u * TAU * 3))
		pieces.append(MeshKit.limb(prev, point, 0.09, Color.SILVER))
		prev = point
	return Scenery.toy(pieces)


static func _bone() -> Mesh:
	var pieces := [MeshKit.part(MeshKit.cylinder(0.19, 1.5), Vector3.ZERO, Color.IVORY)]
	for y in [-0.75, 0.75]:
		for x in [-0.18, 0.18]:
			pieces.append(MeshKit.ellip(Vector3(x, y, 0), Vector3.ONE * 0.28, Color.IVORY))
	return Scenery.toy(pieces)


static func _feather() -> Mesh:
	return Scenery.toy([MeshKit.limb(Vector3.DOWN, Vector3.UP, 0.05, Color.GOLD),
		MeshKit.ellip(Vector3(-0.15, 0.05, 0), Vector3(0.19, 0.72, 0.06), Color.TEAL, Vector3(0, 0, 12)),
		MeshKit.ellip(Vector3(0.14, 0.18, 0), Vector3(0.17, 0.76, 0.06), Color.LIME_GREEN, Vector3(0, 0, -10))])
