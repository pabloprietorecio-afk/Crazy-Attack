class_name MeshKit
extends RefCounted
## Construye las mallas provisionales (formas simples con colores por vértice).
## Se sustituirán por modelos 3D reales cuando existan.

const GREEN := Color("#3FBF3F")
const GREEN_DARK := Color("#2A8F30")
const GREEN_LIGHT := Color("#63D85F")
const PINK := Color("#C98BA6")
const PINK_PALE := Color("#E3B9C9")
const LILAC := Color("#8A7AA8")
const LILAC_PALE := Color("#B3A6C9")
const LIME := Color("#B6FF3B")
const NAVY := Color("#1B2A4A")
const STUFFING := Color("#9C9A97")


static func part(mesh: PrimitiveMesh, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO) -> Dictionary:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	b = b.scaled(scale)
	return {"mesh": mesh, "xf": Transform3D(b, pos), "color": color}


static func _arrays_for(parts: Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var m: PrimitiveMesh = p["mesh"]
		var xf: Transform3D = p["xf"]
		var c: Color = p["color"]
		var arr: Array = m.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base: int = verts.size()
		var nb: Basis = xf.basis.inverse().transposed()
		for k in v.size():
			verts.append(xf * v[k])
			norms.append((nb * n[k]).normalized())
			cols.append(c)
		if ii.is_empty():
			for k in v.size():
				idx.append(base + k)
		else:
			for k in ii.size():
				idx.append(base + ii[k])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out


## groups: Array de [parts: Array, material: Material]
static func merge(groups: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for g in groups:
		var parts: Array = g[0]
		var mat: Material = g[1]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays_for(parts))
		am.surface_set_material(am.get_surface_count() - 1, mat)
	return am


static func plastic_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.3
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.15
	m.rim_tint = 0.8
	return m


static func plush_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.2
	return m


static func glow_mat(c: Color, energy: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func sphere(r: float, segs: int = 10, rings: int = 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s


static func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 2
	return c


static func cylinder(r: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


## Soldadito de plástico verde con base redonda (mira hacia -Z).
static func soldier() -> ArrayMesh:
	var p: Array = []
	p.append(part(cylinder(0.17, 0.05), Vector3(0, 0.025, 0), GREEN_DARK))
	p.append(part(box(Vector3(0.17, 0.2, 0.1)), Vector3(0, 0.15, 0), GREEN))
	p.append(part(capsule(0.1, 0.32), Vector3(0, 0.34, 0), GREEN))
	p.append(part(sphere(0.1, 10, 6), Vector3(0, 0.55, 0), GREEN_LIGHT))
	var helmet := sphere(0.12, 10, 4)
	helmet.is_hemisphere = true
	helmet.height = 0.12
	p.append(part(helmet, Vector3(0, 0.58, 0), GREEN_DARK, Vector3(1, 0.9, 1)))
	p.append(part(box(Vector3(0.05, 0.05, 0.34)), Vector3(0.09, 0.38, -0.14), GREEN_DARK))
	p.append(part(capsule(0.035, 0.2), Vector3(0.09, 0.36, -0.04), GREEN, Vector3.ONE, Vector3(90, 0, 0)))
	return merge([[p, plastic_mat()]])


## Peluche zombi (mira hacia +Z, hacia el jugador). variant: 0 osito, 1 oso rabioso
static func bear(variant: int = 0) -> ArrayMesh:
	var body_c: Color = PINK if variant == 0 else LILAC
	var pale_c: Color = PINK_PALE if variant == 0 else LILAC_PALE
	var p: Array = []
	var eyes: Array = []
	var dark: Array = []
	p.append(part(sphere(0.38, 12, 8), Vector3(0, 0.48, 0), body_c, Vector3(1, 1.1, 0.95)))
	p.append(part(sphere(0.24, 10, 6), Vector3(0, 0.45, 0.2), pale_c, Vector3(1, 1.1, 0.6)))
	p.append(part(sphere(0.31, 12, 8), Vector3(0, 1.02, 0.02), body_c))
	p.append(part(sphere(0.11, 8, 5), Vector3(-0.23, 1.27, 0), body_c, Vector3(1, 1, 0.6)))
	p.append(part(sphere(0.11, 8, 5), Vector3(0.24, 1.22, 0), body_c, Vector3(1, 1, 0.6), Vector3(0, 0, -35)))
	p.append(part(sphere(0.13, 8, 5), Vector3(0, 0.95, 0.27), pale_c, Vector3(1, 0.8, 0.8)))
	# brazos estirados hacia delante, como zombi
	p.append(part(capsule(0.09, 0.5), Vector3(-0.33, 0.72, 0.28), body_c, Vector3.ONE, Vector3(80, 0, 8)))
	p.append(part(capsule(0.09, 0.5), Vector3(0.33, 0.66, 0.26), body_c, Vector3.ONE, Vector3(70, 0, -8)))
	p.append(part(sphere(0.15, 8, 5), Vector3(-0.18, 0.12, 0.02), body_c))
	p.append(part(sphere(0.15, 8, 5), Vector3(0.18, 0.12, 0.02), body_c))
	# relleno que asoma por las costuras rotas
	p.append(part(sphere(0.09, 6, 4), Vector3(0.26, 1.1, 0.12), STUFFING))
	p.append(part(sphere(0.07, 6, 4), Vector3(0.3, 1.0, 0.05), STUFFING))
	p.append(part(sphere(0.1, 6, 4), Vector3(-0.3, 0.55, 0.15), STUFFING))
	# boca cosida demasiado abierta
	dark.append(part(box(Vector3(0.24, 0.07, 0.04)), Vector3(0, 0.85, 0.33), NAVY))
	for k in 5:
		dark.append(part(box(Vector3(0.015, 0.13, 0.02)), Vector3(-0.1 + k * 0.05, 0.85, 0.36), Color("#3a2433")))
	# ojos de botón desparejados que brillan
	eyes.append(part(sphere(0.06, 8, 5), Vector3(-0.12, 1.08, 0.26), LIME))
	eyes.append(part(sphere(0.085, 8, 5), Vector3(0.13, 1.06, 0.25), LIME))
	var eye_m := glow_mat(LIME, 4.0)
	eye_m.vertex_color_use_as_albedo = false
	var dark_m := plush_mat()
	return merge([[p, plush_mat()], [dark, dark_m], [eyes, eye_m]])


static func bullet() -> ArrayMesh:
	var p: Array = [part(capsule(0.05, 0.3), Vector3.ZERO, Color("#FFE23B"), Vector3.ONE, Vector3(90, 0, 0))]
	var m := glow_mat(Color("#FFE23B"), 2.5)
	m.vertex_color_use_as_albedo = false
	return merge([[p, m]])
