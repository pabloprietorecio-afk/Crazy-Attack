class_name Plush
extends RefCounted
## Peluches de verdad del cuarto infantil (ronda 13). Pablo: «no me refiero a repetir los mismos
## muñecos 3D que atacan, sino a peluches de verdad, no zombies. Peluches con textura de verdad
## que están apoyados sobre la pared que se ve al fondo del cuarto, no tan pegados al camino».
##
## Ositos, conejos, perritos y elefantes sentados con las piernas estiradas, hechos de piezas
## redondeadas con tela de pelo corto (assets/tex/pelo.png, tools/gen_peluche.py), ojos de botón
## brillantes, hocico bordado y lazo de raso. Miden ~1,3 sentados antes de escalar y miran hacia
## +Z. La cabeza va aparte, colgada de un pivote (neck), para que pueda girarse.

const KINDS := ["oso", "conejo", "oso", "perro", "elefante", "oso", "conejo"]

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


## Tela de peluche: el color de cada pieza tiñe el pelo (gris claro), con relieve y un brillo
## suave en el contorno, como la pelusa a contraluz.
static func fur_mat() -> StandardMaterial3D:
	if _mats.has("fur"):
		return _mats["fur"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/pelo.png")
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * 2.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.normal_enabled = true
	m.normal_texture = load("res://assets/tex/pelo_n.png")
	m.normal_scale = 1.2
	m.roughness = 1.0
	m.metallic_specular = 0.12
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	_mats["fur"] = m
	return m


static func _plain(key: String, rough: float, spec: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic_specular = spec
	_mats[key] = m
	return m


## Colores: [pelo, barriga y hocico, almohadillas y orejas por dentro, lazo]
const LOOKS := {
	"oso": [["#C68A4E", "#EBCB9C", "#E2B583", "#D62839"], ["#E9D6B4", "#FFF3DE", "#F2D3B0", "#2F7BD6"], ["#7C5032", "#D9B58C", "#C99A6E", "#3FAF5A"]],
	"conejo": [["#F3B8CB", "#FFF3F6", "#FF8FB0", "#8E6CFF"], ["#F4F0EA", "#FFFFFF", "#F6B3C6", "#FF9A1F"]],
	"perro": [["#E8D0A8", "#FFF4E0", "#8E5E3A", "#D62839"]],
	"elefante": [["#A8B8D2", "#C9D5E8", "#F3B8CB", "#FFC21A"]],
}


static func variants(kind: String) -> int:
	return (LOOKS[kind] as Array).size()


## Devuelve {"root", "neck", "jaw", "meshes"} (jaw no se usa: está por compatibilidad con los
## muñecos de main.gd que la mueven).
static func make(kind: String, variant: int) -> Dictionary:
	var key: String = "%s_%d" % [kind, variant]
	if not _cache.has(key):
		_cache[key] = _build(kind, variant % variants(kind))
	var parts: Dictionary = _cache[key]
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = parts["body"]
	root.add_child(body)
	var neck := Node3D.new()
	neck.position = parts["neck"]
	root.add_child(neck)
	var head := MeshInstance3D.new()
	head.mesh = parts["head"]
	neck.add_child(head)
	var jaw := Node3D.new()
	neck.add_child(jaw)
	return {"root": root, "neck": neck, "jaw": jaw, "meshes": [body, head]}


static func _c(hex: String) -> Color:
	return Color(hex)


static func _E(pos: Vector3, r: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, segs: int = 16) -> Dictionary:
	return MeshKit.ellip(pos, r, c, rot, -1, segs)


static func _build(kind: String, variant: int) -> Dictionary:
	var look: Array = LOOKS[kind][variant]
	var fur: Color = _c(look[0])
	var belly: Color = _c(look[1])
	var pad: Color = _c(look[2])
	var ribbon: Color = _c(look[3])
	var ink := Color("#1A1210")
	var thread := Color("#3A2418")
	var b_fur: Array = []
	var b_satin: Array = []
	var h_fur: Array = []
	var h_eye: Array = []
	var h_thread: Array = []
	var neck := Vector3(0, 0.78, -0.05)
	var slim: float = 0.86 if kind == "conejo" else (1.06 if kind == "elefante" else 1.0)
	# --- cuerpo sentado, un poco echado hacia atrás contra la pared
	b_fur.append(_E(Vector3(0, 0.42, -0.03), Vector3(0.35 * slim, 0.41, 0.3 * slim), fur, Vector3(-12, 0, 0), 20))
	b_fur.append(_E(Vector3(0, 0.38, 0.17), Vector3(0.24 * slim, 0.28, 0.13), belly, Vector3(-12, 0, 0)))
	for sd in [-1.0, 1.0]:
		# piernas estiradas hacia delante y algo abiertas
		var leg_r: float = 0.155 if kind == "elefante" else 0.14
		b_fur.append(_E(Vector3(sd * 0.19, 0.13, 0.22), Vector3(leg_r, 0.13, 0.27), fur, Vector3(0, sd * 10, 0)))
		if kind == "conejo":
			b_fur.append(_E(Vector3(sd * 0.24, 0.09, 0.5), Vector3(0.1, 0.085, 0.17), fur, Vector3(0, sd * 10, 0), 12))
			b_fur.append(_E(Vector3(sd * 0.25, 0.1, 0.66), Vector3(0.07, 0.065, 0.03), pad, Vector3(0, sd * 10, 0), 12))
		else:
			b_fur.append(_E(Vector3(sd * 0.23, 0.15, 0.48), Vector3(leg_r * 0.85, 0.12, 0.05), pad, Vector3(0, sd * 10, 0), 12))
		# brazos caídos a los lados
		b_fur.append(_E(Vector3(sd * 0.37 * slim, 0.42, 0.06), Vector3(0.105, 0.24, 0.105), fur, Vector3(12, 0, sd * 22)))
		b_fur.append(_E(Vector3(sd * 0.45 * slim, 0.22, 0.13), Vector3(0.07, 0.065, 0.045), pad, Vector3(-30, 0, sd * 22), 10))
	# cola
	if kind == "conejo":
		b_fur.append(_E(Vector3(0, 0.12, -0.3), Vector3(0.1, 0.1, 0.09), belly, Vector3.ZERO, 12))
	elif kind == "perro":
		b_fur.append(_E(Vector3(0.05, 0.2, -0.32), Vector3(0.05, 0.13, 0.05), pad, Vector3(-30, 0, -20), 10))
	else:
		b_fur.append(_E(Vector3(0, 0.12, -0.3), Vector3(0.07, 0.07, 0.06), fur, Vector3.ZERO, 10))
	# lazo de raso al cuello
	b_satin.append(_E(Vector3(0, 0.74, 0.2), Vector3(0.05, 0.045, 0.04), ribbon, Vector3.ZERO, 10))
	for sd in [-1.0, 1.0]:
		b_satin.append(_E(Vector3(sd * 0.1, 0.75, 0.19), Vector3(0.09, 0.055, 0.03), ribbon, Vector3(0, sd * 15, -sd * 15), 12))
		b_satin.append(_E(Vector3(sd * 0.05, 0.66, 0.22), Vector3(0.028, 0.08, 0.014), ribbon, Vector3(-10, 0, sd * 20), 8))
	# --- cabeza (relativa al pivote del cuello)
	match kind:
		"conejo":
			h_fur.append(_E(Vector3(0, 0.2, 0.02), Vector3(0.26, 0.24, 0.24), fur, Vector3.ZERO, 20))
			for sd in [-1.0, 1.0]:
				h_fur.append(_E(Vector3(sd * 0.07, 0.12, 0.2), Vector3(0.09, 0.07, 0.07), belly, Vector3.ZERO, 12))
			# una oreja tiesa y la otra caída
			h_fur.append(_E(Vector3(0.1, 0.62, -0.03), Vector3(0.075, 0.3, 0.045), fur, Vector3(-8, 0, -8)))
			h_fur.append(_E(Vector3(0.1, 0.62, 0.0), Vector3(0.045, 0.24, 0.02), pad, Vector3(-8, 0, -8), 12))
			h_fur.append(_E(Vector3(-0.36, 0.52, -0.03), Vector3(0.075, 0.3, 0.045), fur, Vector3(0, 0, 60)))
			h_fur.append(_E(Vector3(-0.36, 0.52, 0.0), Vector3(0.045, 0.24, 0.02), pad, Vector3(0, 0, 60), 12))
			h_thread.append(_E(Vector3(0, 0.17, 0.27), Vector3(0.035, 0.026, 0.02), pad.darkened(0.15), Vector3.ZERO, 8))
			for sd in [-1.0, 1.0]:
				h_eye.append(_E(Vector3(sd * 0.1, 0.25, 0.21), Vector3(0.038, 0.042, 0.028), ink, Vector3.ZERO, 10))
		"perro":
			h_fur.append(_E(Vector3(0, 0.2, 0.0), Vector3(0.27, 0.25, 0.25), fur, Vector3.ZERO, 20))
			h_fur.append(_E(Vector3(0, 0.12, 0.22), Vector3(0.13, 0.1, 0.15), belly, Vector3.ZERO, 14))
			h_fur.append(_E(Vector3(0.11, 0.28, 0.19), Vector3(0.09, 0.08, 0.06), pad, Vector3.ZERO, 12))
			for sd in [-1.0, 1.0]:
				h_fur.append(_E(Vector3(sd * 0.27, 0.12, -0.01), Vector3(0.07, 0.2, 0.13), pad, Vector3(0, 0, sd * 12)))
				h_eye.append(_E(Vector3(sd * 0.1, 0.27, 0.23), Vector3(0.038, 0.042, 0.028), ink, Vector3.ZERO, 10))
			h_eye.append(_E(Vector3(0, 0.17, 0.36), Vector3(0.06, 0.045, 0.04), ink, Vector3.ZERO, 10))
			h_thread.append(_E(Vector3(0, 0.04, 0.3), Vector3(0.04, 0.02, 0.04), Color("#E86A86"), Vector3(-20, 0, 0), 8))
		"elefante":
			h_fur.append(_E(Vector3(0, 0.22, 0.03), Vector3(0.29, 0.27, 0.27), fur, Vector3.ZERO, 20))
			for sd in [-1.0, 1.0]:
				h_fur.append(_E(Vector3(sd * 0.3, 0.22, -0.04), Vector3(0.05, 0.25, 0.21), fur, Vector3(0, sd * 25, 0)))
				h_fur.append(_E(Vector3(sd * 0.32, 0.22, 0.0), Vector3(0.03, 0.19, 0.15), pad, Vector3(0, sd * 25, 0), 12))
				h_eye.append(_E(Vector3(sd * 0.12, 0.3, 0.25), Vector3(0.036, 0.04, 0.026), ink, Vector3.ZERO, 10))
			h_fur.append(_E(Vector3(0, 0.12, 0.27), Vector3(0.085, 0.1, 0.09), fur, Vector3(30, 0, 0), 12))
			h_fur.append(_E(Vector3(0, 0.0, 0.33), Vector3(0.068, 0.085, 0.07), fur, Vector3(15, 0, 0), 12))
			h_fur.append(_E(Vector3(0, -0.11, 0.37), Vector3(0.058, 0.065, 0.058), fur, Vector3.ZERO, 12))
		_:
			h_fur.append(_E(Vector3(0, 0.22, 0.02), Vector3(0.3, 0.27, 0.27), fur, Vector3.ZERO, 20))
			h_fur.append(_E(Vector3(0, 0.15, 0.24), Vector3(0.14, 0.11, 0.1), belly, Vector3.ZERO, 14))
			for sd in [-1.0, 1.0]:
				h_fur.append(_E(Vector3(sd * 0.22, 0.44, -0.02), Vector3(0.11, 0.11, 0.06), fur, Vector3(0, 0, -sd * 15), 14))
				h_fur.append(_E(Vector3(sd * 0.22, 0.43, 0.02), Vector3(0.068, 0.068, 0.03), pad, Vector3(0, 0, -sd * 15), 10))
				h_eye.append(_E(Vector3(sd * 0.11, 0.29, 0.25), Vector3(0.04, 0.045, 0.03), ink, Vector3.ZERO, 10))
				# boca bordada: dos puntadas en V bajo la nariz
				h_thread.append(MeshKit.part(MeshKit.box(Vector3(0.012, 0.055, 0.012)), Vector3(sd * 0.022, 0.1, 0.335), thread, Vector3.ONE, Vector3(0, 0, sd * 40)))
			h_thread.append(_E(Vector3(0, 0.2, 0.33), Vector3(0.055, 0.038, 0.03), thread, Vector3.ZERO, 10))
			h_thread.append(MeshKit.part(MeshKit.box(Vector3(0.012, 0.06, 0.012)), Vector3(0, 0.145, 0.338), thread))
	var body := MeshKit.merge([[b_fur, MeshKit.PLUSH, fur_mat()], [b_satin, MeshKit.PLASTIC, _plain("satin", 0.32, 0.7)]])
	var groups: Array = [[h_fur, MeshKit.PLUSH, fur_mat()], [h_eye, MeshKit.PLASTIC, _plain("eye", 0.06, 1.0)]]
	if not h_thread.is_empty():
		groups.append([h_thread, MeshKit.MATTE, _plain("thread", 0.9, 0.1)])
	var head := MeshKit.merge(groups)
	return {"body": body, "head": head, "neck": neck}
