class_name RoomWalls
extends RefCounted
## Paredes del cuarto infantil (ronda 14). Pablo (4 dic): «hay que mejorar las paredes de la
## habitación, que son muy simples. Texturas de papel infantil, ventana, cortinas...».
##
## Abajo, un friso de tablas blancas con su moldura y el rodapié; arriba, papel pintado infantil
## (texturas de tools/gen_paredes.py). Ventanas con el jardín detrás y cortinas recogidas, una
## mancha de sol en el suelo, dibujos de niño enmarcados, estantes con libros y juguetes y
## guirnaldas de banderines. Todo lo pequeño va junto en unas pocas mallas (una por material)
## para no cargar el móvil, y nada de esto toca el dado del nivel.
##
## Medidas en unidades del juego desde el suelo del cuarto (un peluche sentado mide unas 10).

const WALL_X := 34.0       # centro de las paredes laterales (1 de grueso)
const FACE := 33.5         # cara de dentro de las paredes laterales
const RAIL := 8.0          # alto del friso de tablas
const WIN_W := 20.0
const WIN_LO := 10.5       # bajas a propósito: la cámara del juego solo ve la franja de abajo
const WIN_HI := 40.0
const CURTAIN_W := 9.0
const CURTAIN_TIE := 12.5  # altura del lazo que recoge la cortina
const WIN_EVERY := 112.0   # una ventana cada tanto en cada pared (al tresbolillo)

const TRIM := Color("#FBF8F1")      # pintura blanca de molduras y marcos
const WOOD := Color("#D9B48A")
const CURTAINS := [Color(1.0, 0.8, 0.34), Color(1.0, 0.58, 0.64), Color(0.52, 0.74, 1.0), Color(0.74, 0.62, 1.0)]
const FRAMES := [Color("#F7C873"), Color("#8FCBEA"), Color("#F29C9C"), Color("#A6DDB0"), Color("#FBF8F1"), Color("#C9A27A")]
const FLAGS := [Color("#FF6B6B"), Color("#FFD34E"), Color("#4FB8F2"), Color("#6CCB72"), Color("#B48CF2"), Color("#FF9A4E")]
const BOOKS := [Color("#E2574C"), Color("#3F8FD6"), Color("#F2B33D"), Color("#4CAF6A"), Color("#8E6CCF"), Color("#F07AA8"), Color("#2FB3A6")]

static var _mats: Dictionary = {}
static var _curtain_meshes: Dictionary = {}

var _curtains: Array = []     # [Transform3D, Color, dir] de cada cortina (van en dos MultiMesh)

var _st: Dictionary = {}      # SurfaceTool por material
var _r := RandomNumberGenerator.new()
var _floor: float = 0.0


## Monta las paredes del cuarto. total: largo del nivel; floor_y: altura del suelo del cuarto.
static func build(parent: Node3D, total: float, floor_y: float, level: int) -> void:
	var b := RoomWalls.new()
	b._r.seed = level * 7919 + 13
	b._floor = floor_y
	b._build(parent, total)


func _build(parent: Node3D, total: float) -> void:
	var z_near: float = 110.0
	var z_back: float = -total - 29.0   # cara de dentro de la pared del fondo
	var zc: float = (z_near + z_back - 21.0) * 0.5
	var zlen: float = z_near - (z_back - 21.0)
	# paredes laterales: friso abajo, papel pintado arriba
	for sd in [-1.0, 1.0]:
		_wall_box(parent, Vector3(sd * WALL_X, 0.0, zc), Vector3(1.0, 0.0, zlen))
	# pared del fondo
	_wall_box(parent, Vector3(0.0, 0.0, z_back - 1.0), Vector3(160.0, 0.0, 2.0))
	# molduras, ventanas y adornos de cada pared lateral
	for sd in [-1.0, 1.0]:
		var f := _side_frame(sd)
		_trims(f, -z_near, -z_back + 0.0)
		var first: float = 18.0 + (0.0 if sd < 0 else WIN_EVERY * 0.5)
		var u: float = first
		var wins: Array = []
		while u < -z_back - 30.0:
			wins.append(u)
			_window(f, u, WIN_W, WIN_LO, WIN_HI, CURTAINS[int(_r.randi() % CURTAINS.size())])
			u += WIN_EVERY
		# adornos entre ventana y ventana, lejos de las cortinas
		var d: float = -18.0
		var kinds := ["dibujos", "estante", "banderines", "dibujos", "estante"]
		var ki: int = _r.randi() % kinds.size()
		while d < -z_back - 12.0:
			var clear: bool = true
			for w in wins:
				if absf(d - float(w)) < WIN_W * 0.5 + CURTAIN_W + 9.0:
					clear = false
			if clear:
				match String(kinds[ki % kinds.size()]):
					"dibujos":
						_pictures(f, d)
					"estante":
						_shelf(f, d)
					_:
						_bunting(f, d - 10.0, d + 10.0, 18.5)
				ki += 1
				d += _r.randf_range(24.0, 32.0)
			else:
				d += 6.0
	# pared del fondo: ventana grande en medio, dibujos y estantes a los lados
	var fb := {"o": Vector3(0.0, _floor, z_back), "u": Vector3(1, 0, 0), "n": Vector3(0, 0, 1)}
	_trims(fb, -80.0, 80.0)
	_window(fb, 0.0, 26.0, WIN_LO, 48.0, CURTAINS[int(_r.randi() % CURTAINS.size())])
	_bunting(fb, -22.0, 22.0, 60.0)
	for sd in [-1.0, 1.0]:
		_pictures(fb, sd * 36.0)
		_shelf(fb, sd * 56.0)
	_flush(parent)


# ------------------------------------------------------------------ paredes
func _wall_box(parent: Node3D, c: Vector3, sz: Vector3) -> void:
	var fr := BoxMesh.new()
	fr.size = Vector3(sz.x, RAIL + 1.0, sz.z)
	_inst(parent, fr, _tex_mat("friso", 1.0 / 12.0, 0.75), Vector3(c.x, _floor + (RAIL - 1.0) * 0.5, c.z))
	var wp := BoxMesh.new()
	wp.size = Vector3(sz.x, 90.0, sz.z)
	_inst(parent, wp, _tex_mat("papel_infantil", 1.0 / 22.0, 0.92), Vector3(c.x, _floor + RAIL + 45.0, c.z))


## Marco de una pared: o (origen en el suelo, sobre la cara de dentro), u (a lo largo), n (hacia
## dentro del cuarto). Para las laterales, u avanza hacia el fondo (-z): u = -z.
func _side_frame(sd: float) -> Dictionary:
	return {"o": Vector3(sd * FACE, _floor, 0.0), "u": Vector3(0, 0, -1), "n": Vector3(-sd, 0, 0)}


func _p(f: Dictionary, u: float, v: float, d: float) -> Vector3:
	return (f["o"] as Vector3) + (f["u"] as Vector3) * u + Vector3.UP * v + (f["n"] as Vector3) * d


func _trims(f: Dictionary, u0: float, u1: float) -> void:
	# rodapié y moldura del friso
	_box(f, u0, u1, 0.0, 2.4, 0.0, 0.6, TRIM)
	_box(f, u0, u1, 2.3, 2.6, 0.0, 0.75, TRIM)
	_box(f, u0, u1, RAIL - 0.25, RAIL + 0.55, 0.0, 0.6, TRIM)
	_box(f, u0, u1, RAIL + 0.45, RAIL + 0.7, 0.0, 0.8, TRIM)


# ------------------------------------------------------------------ ventana con cortinas
func _window(f: Dictionary, cu: float, w: float, lo: float, hi: float, cur: Color) -> void:
	var hw: float = w * 0.5
	# lo que se ve fuera (sin luz ni niebla: brilla como un día de sol)
	_quad_uv("cielo", f, cu - hw, cu + hw, lo, hi, 0.08, Color.WHITE)
	# marco blanco, parteluz en cruz y alféizar
	_box(f, cu - hw - 1.4, cu - hw, lo - 0.5, hi + 1.4, 0.0, 0.55, TRIM)
	_box(f, cu + hw, cu + hw + 1.4, lo - 0.5, hi + 1.4, 0.0, 0.55, TRIM)
	_box(f, cu - hw - 1.4, cu + hw + 1.4, hi, hi + 1.4, 0.0, 0.55, TRIM)
	_box(f, cu - 0.3, cu + 0.3, lo, hi, 0.0, 0.4, TRIM)
	var mid: float = lo + (hi - lo) * 0.6
	_box(f, cu - hw, cu + hw, mid - 0.3, mid + 0.3, 0.0, 0.4, TRIM)
	# hojas de la ventana: un listón por dentro del marco
	_box(f, cu - hw, cu + hw, lo, lo + 0.5, 0.0, 0.3, TRIM)
	_box(f, cu - hw - 2.2, cu + hw + 2.2, lo - 1.0, lo, 0.0, 2.0, TRIM)
	_box(f, cu - hw - 1.6, cu + hw + 1.6, lo - 1.7, lo - 1.0, 0.0, 0.9, TRIM)
	# barra de las cortinas con sus remates
	var rod: float = hi + 3.0
	var ru: float = hw + CURTAIN_W + 2.0
	_box(f, cu - ru, cu + ru, rod - 0.25, rod + 0.25, 2.3, 2.8, WOOD)
	for s in [-1.0, 1.0]:
		_ball(f, cu + s * (ru + 0.5), rod, 2.55, 0.65, WOOD)
		_box(f, cu + s * (ru - 1.0) - 0.2, cu + s * (ru - 1.0) + 0.2, rod - 0.2, rod + 0.2, 0.0, 2.55, WOOD)
		# cortina recogida a cada lado, del techo casi al suelo
		_curtain(f, cu + s * (hw + CURTAIN_W - 1.0), -s, rod - 0.3, cur)
	# mancha de sol en el suelo delante de la ventana
	_floor_light(f, cu, w)


## Cortina colocada en la pared: el borde de fuera (u_out) cuelga recto y el de dentro (hacia
## dir) se recoge con un lazo. La malla es la misma para todas (una por lado, en un MultiMesh);
## la base nunca es un espejo, para que la luz de las dos caras salga bien.
func _curtain(f: Dictionary, u_out: float, dir: float, top: float, col: Color) -> void:
	var U: Vector3 = f["u"]
	var N: Vector3 = f["n"]
	var flip: bool = U.cross(Vector3.UP).dot(N) < 0.0
	var X: Vector3 = -U if flip else U
	var ldir: float = -dir if flip else dir
	var xf := Transform3D(Basis(X, Vector3.UP, N), _p(f, u_out, 0.0, 0.0))
	_curtains.append([xf, col, ldir, top])
	# lazo del recogido
	var tu: float = u_out + dir * CURTAIN_W * 0.36 * 0.5
	_box(f, tu - CURTAIN_W * 0.24, tu + CURTAIN_W * 0.24, CURTAIN_TIE - 0.6, CURTAIN_TIE + 0.6, 1.0, 2.6, col.darkened(0.3))


## Malla de una cortina en su propio marco: x a lo largo de la pared (hacia dir se recoge),
## y hacia arriba desde el suelo, z hacia dentro del cuarto.
static func _curtain_mesh(dir: float, top: float) -> ArrayMesh:
	var key: String = "%d_%d" % [int(dir), int(top * 10.0)]
	if _curtain_meshes.has(key):
		return _curtain_meshes[key]
	var nu: int = 10
	var nv: int = 12
	var pts: Array = []
	for j in nv + 1:
		var v: float = lerp(0.6, top, float(j) / nv)
		var wf: float
		if v > CURTAIN_TIE:
			var k: float = clampf((v - CURTAIN_TIE) / (top - CURTAIN_TIE), 0.0, 1.0)
			wf = lerp(0.36, 1.0, smoothstep(0.0, 1.0, pow(k, 0.7)))
		else:
			var k2: float = clampf((CURTAIN_TIE - v) / (CURTAIN_TIE - 0.6), 0.0, 1.0)
			wf = lerp(0.36, 0.62, sqrt(k2))
		var row: Array = []
		for i in nu + 1:
			var s: float = float(i) / nu
			var amp: float = clampf(0.45 / wf, 0.45, 1.3)
			var d: float = 1.2 + amp * (0.5 + 0.5 * sin(s * TAU * 3.0))
			row.append(Vector3(dir * CURTAIN_W * wf * s, v, d))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in := Vector3(0, 0, 1)
	for j in nv:
		for i in nu:
			var cs := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var q: Array = []
			var ns: Array = []
			var uvs: Array = []
			for c in cs:
				var pt: Vector3 = pts[c[1]][c[0]]
				q.append(pt)
				ns.append(_grid_normal(pts, c[0], c[1], nu, nv, n_in))
				uvs.append(Vector2(float(c[0]) / nu * 1.5, (top - pt.y) / 6.0))
			_emit_quad(st, q, ns, uvs, Color.WHITE, n_in)
	var m: ArrayMesh = st.commit()
	_curtain_meshes[key] = m
	return m


static func _grid_normal(pts: Array, i: int, j: int, nu: int, nv: int, n_in: Vector3) -> Vector3:
	var a: Vector3 = pts[j][mini(i + 1, nu)] - pts[j][maxi(i - 1, 0)]
	var b: Vector3 = pts[mini(j + 1, nv)][i] - pts[maxi(j - 1, 0)][i]
	var n: Vector3 = a.cross(b).normalized()
	return n if n.dot(n_in) >= 0.0 else -n


func _floor_light(f: Dictionary, cu: float, w: float) -> void:
	var st: SurfaceTool = _tool("luz")
	var a: Vector3 = _p(f, cu - w * 0.55, 0.04, 0.6)
	var b: Vector3 = _p(f, cu + w * 0.55, 0.04, 0.6)
	var c: Vector3 = _p(f, cu + w * 0.75, 0.04, 17.0)
	var d: Vector3 = _p(f, cu - w * 0.75, 0.04, 17.0)
	_emit_quad(st, [a, b, c, d], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Color.WHITE, Vector3.UP)


# ------------------------------------------------------------------ adornos
func _pictures(f: Dictionary, cu: float) -> void:
	var n: int = 2 + _r.randi() % 2
	var x: float = cu - (n - 1) * 3.6
	for k in n:
		var sz: float = _r.randf_range(4.6, 6.0)
		var v: float = _r.randf_range(12.6, 15.2)
		var fc: Color = FRAMES[_r.randi() % FRAMES.size()]
		var h: float = sz * 0.5
		_box(f, x - h - 0.55, x + h + 0.55, v - h - 0.55, v + h + 0.55, 0.0, 0.45, fc)
		var cell: int = _r.randi() % 8
		var u0: float = float(cell % 4) * 0.25
		var v0: float = float(cell / 4) * 0.5
		_quad_uv("dibujos", f, x - h, x + h, v - h, v + h, 0.47, Color.WHITE, Rect2(u0 + 0.01, v0 + 0.02, 0.23, 0.46))
		x += 7.2 + _r.randf_range(-0.4, 0.4)


func _shelf(f: Dictionary, cu: float) -> void:
	var v: float = 11.4
	var hw: float = _r.randf_range(5.5, 7.0)
	_box(f, cu - hw, cu + hw, v - 0.45, v, 0.0, 2.4, WOOD)
	for s in [-1.0, 1.0]:
		_box(f, cu + s * (hw - 1.4) - 0.25, cu + s * (hw - 1.4) + 0.25, v - 1.8, v - 0.45, 0.0, 1.6, WOOD.darkened(0.1))
	# libros de pie, de alturas y colores distintos
	var u: float = cu - hw + 0.5
	var stop: float = cu + _r.randf_range(-1.0, 1.5)
	while u < stop:
		var bw: float = _r.randf_range(0.45, 0.75)
		var bh: float = _r.randf_range(2.0, 3.1)
		_box(f, u, u + bw, v, v + bh, 0.25, _r.randf_range(1.7, 2.1), BOOKS[_r.randi() % BOOKS.size()])
		u += bw + 0.04
	# al lado, un juguete: pelota o cubo de letras
	var tc: Color = FLAGS[_r.randi() % FLAGS.size()]
	if _r.randf() < 0.5:
		_ball(f, cu + hw - 1.7, v + 1.0, 1.2, 1.0, tc)
	else:
		_box(f, cu + hw - 2.8, cu + hw - 0.8, v, v + 2.0, 0.2, 2.2, tc)
	if _r.randf() < 0.6:
		_ball(f, cu + hw * 0.25, v + 0.7, 1.0, 0.7, FLAGS[_r.randi() % FLAGS.size()])


func _bunting(f: Dictionary, u0: float, u1: float, v_top: float) -> void:
	var sag: float = (u1 - u0) * 0.12
	var n: int = int((u1 - u0) / 1.9)
	var prev: Vector3 = Vector3.ZERO
	for k in n + 1:
		var s: float = float(k) / n
		var u: float = lerp(u0, u1, s)
		var v: float = v_top - sag * 4.0 * s * (1.0 - s)
		var p: Vector3 = _p(f, u, v, 0.5)
		if k > 0:
			# cordel
			_strip(prev, p, 0.12, f["n"], Color("#F4EEDC"))
			if k < n + 1:
				var c: Color = FLAGS[k % FLAGS.size()]
				var mid: Vector3 = (prev + p) * 0.5 + Vector3.DOWN * 2.3 + (f["n"] as Vector3) * 0.15
				_tri(prev + Vector3.DOWN * 0.05, p + Vector3.DOWN * 0.05, mid, f["n"], c)
		prev = p


# ------------------------------------------------------------------ mallas
func _tool(name: String) -> SurfaceTool:
	if not _st.has(name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[name] = st
	return _st[name]


## Cuatro esquinas (en orden alrededor) con su normal: las mete en el orden de giro que Godot
## toma por la cara de delante (horario visto desde donde apunta la normal).
static func _emit_quad(st: SurfaceTool, q: Array, ns: Array, uvs: Array, col: Color, face_n: Vector3) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var order := [0, 1, 2, 0, 2, 3]
	if (b - a).cross(c - a).dot(face_n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k in order:
		st.set_color(col)
		st.set_normal(ns[k])
		st.set_uv(uvs[k])
		st.add_vertex(q[k])


func _box(f: Dictionary, u0: float, u1: float, v0: float, v1: float, d0: float, d1: float, col: Color) -> void:
	var st: SurfaceTool = _tool("molduras")
	var U: Vector3 = f["u"]
	var N: Vector3 = f["n"]
	var faces := [
		[N, [Vector3(u0, v0, d1), Vector3(u1, v0, d1), Vector3(u1, v1, d1), Vector3(u0, v1, d1)]],
		[-N, [Vector3(u0, v0, d0), Vector3(u1, v0, d0), Vector3(u1, v1, d0), Vector3(u0, v1, d0)]],
		[Vector3.UP, [Vector3(u0, v1, d0), Vector3(u1, v1, d0), Vector3(u1, v1, d1), Vector3(u0, v1, d1)]],
		[Vector3.DOWN, [Vector3(u0, v0, d0), Vector3(u1, v0, d0), Vector3(u1, v0, d1), Vector3(u0, v0, d1)]],
		[U, [Vector3(u1, v0, d0), Vector3(u1, v1, d0), Vector3(u1, v1, d1), Vector3(u1, v0, d1)]],
		[-U, [Vector3(u0, v0, d0), Vector3(u0, v1, d0), Vector3(u0, v1, d1), Vector3(u0, v0, d1)]],
	]
	var z := Vector2.ZERO
	for fc in faces:
		var n: Vector3 = fc[0]
		var q: Array = []
		for c in fc[1]:
			var l: Vector3 = c
			q.append(_p(f, l.x, l.y, l.z))
		_emit_quad(st, q, [n, n, n, n], [z, z, z, z], col, n)


func _ball(f: Dictionary, u: float, v: float, d: float, r: float, col: Color) -> void:
	var st: SurfaceTool = _tool("molduras")
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 12
	sp.rings = 6
	var arr: Array = sp.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var c: Vector3 = _p(f, u, v, d)
	for k in ii:
		st.set_color(col)
		st.set_normal(ns[k])
		st.set_uv(Vector2.ZERO)
		st.add_vertex(c + vs[k])


func _quad_uv(mat: String, f: Dictionary, u0: float, u1: float, v0: float, v1: float, d: float, col: Color, rect: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var st: SurfaceTool = _tool(mat)
	var n: Vector3 = f["n"]
	var q := [_p(f, u0, v0, d), _p(f, u1, v0, d), _p(f, u1, v1, d), _p(f, u0, v1, d)]
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var y0: float = rect.position.y
	var y1: float = rect.end.y
	_emit_quad(st, q, [n, n, n, n], [Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0), Vector2(x0, y0)], col, n)


func _strip(a: Vector3, b: Vector3, h: float, n: Vector3, col: Color) -> void:
	var up := Vector3.UP * h * 0.5
	var z := Vector2.ZERO
	_emit_quad(_tool("molduras"), [a - up, b - up, b + up, a + up], [n, n, n, n], [z, z, z, z], col, n)


func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var st: SurfaceTool = _tool("molduras")
	var order := [a, b, c]
	if (b - a).cross(c - a).dot(n) > 0.0:
		order = [a, c, b]
	for p in order:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)


func _flush(parent: Node3D) -> void:
	# cortinas: un MultiMesh por malla (lado y alto), con el color de cada una
	var groups: Dictionary = {}
	for c in _curtains:
		var key: String = "%d_%d" % [int(c[2]), int(float(c[3]) * 10.0)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)
	for key in groups:
		var list: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _curtain_mesh(float(list[0][2]), float(list[0][3]))
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k][0])
			mm.set_instance_color(k, list[k][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat("cortina")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	for name in _st:
		var st: SurfaceTool = _st[name]
		var mesh: ArrayMesh = st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _mat(String(name))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


func _inst(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos


# ------------------------------------------------------------------ materiales
static func _tex_mat(name: String, per_m: float, rough: float) -> StandardMaterial3D:
	var key: String = "tex_" + name
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/tex/%s.png" % name)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * per_m
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = rough
		# las paredes miran de lado al sol y la luz del cuarto es azulada: con un poco de luz
		# propia el papel conserva su color en vez de quedarse gris
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 0.14
		_mats[key] = m
	return _mats[key]


static func _mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match name:
		"molduras":
			m.roughness = 0.55
			m.emission_enabled = true
			m.emission = Color(0.24, 0.23, 0.2)
		"cielo":
			m.albedo_texture = load("res://assets/tex/ventana_cielo.png")
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.disable_fog = true
		"cortina":
			m.albedo_texture = load("res://assets/tex/cortina.png")
			m.roughness = 0.95
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.7
		"dibujos":
			m.albedo_texture = load("res://assets/tex/dibujos.png")
			m.roughness = 0.85
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission_energy_multiplier = 0.3
		"luz":
			m.albedo_texture = load("res://assets/tex/luz_ventana.png")
			m.albedo_color = Color(0.5, 0.46, 0.36)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			m.disable_fog = true
	_mats[name] = m
	return m
