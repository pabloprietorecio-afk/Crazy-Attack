class_name Grados
extends RefCounted
## Graduación del jugador (ronda 14). Pablo (4 dic): «hay que poner graduación para que el jugador
## se enganche: empezamos por soldado raso y, a medida que vaya cumpliendo misiones, va aumentando
## de grado en la escala militar».
##
## Es el empleo del jugador, aparte de los rangos de los soldados dentro de la partida (insignias
## que se disparan). Cada misión da méritos; al juntar los de un empleo, se asciende y se cobra una
## paga de botones. Los empleos son los del Ejército de Tierra, de Soldado a General de Ejército,
## según el folleto «La profesión militar 2024» del Ministerio de Defensa. Las divisas se dibujan
## aquí con un estilo propio (galones, barras y estrellas), no son copias de las reglamentarias.

## [nombre, méritos para llegar, categoría]
const RANKS := [
	["Soldado raso", 0, "tropa"],
	["Cabo", 25, "tropa"],
	["Cabo primero", 60, "tropa"],
	["Cabo mayor", 110, "tropa"],
	["Sargento", 180, "sub"],
	["Sargento primero", 270, "sub"],
	["Brigada", 380, "sub"],
	["Subteniente", 510, "sub"],
	["Suboficial mayor", 660, "sub"],
	["Alférez", 840, "ofi"],
	["Teniente", 1050, "ofi"],
	["Capitán", 1300, "ofi"],
	["Comandante", 1600, "jefe"],
	["Teniente coronel", 1950, "jefe"],
	["Coronel", 2350, "jefe"],
	["General de brigada", 2800, "gen"],
	["General de división", 3300, "gen"],
	["Teniente general", 3900, "gen"],
	["General de ejército", 4600, "gen"],
]
const DIFF_MULT := [1.0, 1.5, 2.0, 2.5]


static func index_for(merits: int) -> int:
	var i: int = 0
	for k in RANKS.size():
		if merits >= int(RANKS[k][1]):
			i = k
	return i


static func rank_name(i: int) -> String:
	return String(RANKS[clampi(i, 0, RANKS.size() - 1)][0])


## Méritos de una misión: ganar vale 10, cada estrella 4 y algo más cuanto más avanzado el nivel;
## perder da un poco según lo lejos que se llegó. Pesadilla paga el doble que Siesta.
static func merits_for(won: bool, stars: int, level: int, progress: int, diff: int) -> int:
	var base: float
	if won:
		base = 10.0 + 4.0 * stars + floor(level / 3.0)
	else:
		base = 2.0 + floor(progress / 25.0)
	return int(round(base * float(DIFF_MULT[clampi(diff, 0, DIFF_MULT.size() - 1)])))


## Paga del ascenso en botones.
static func promo_coins(i: int) -> int:
	return 50 + 25 * i


## Progreso dentro del empleo actual: [méritos desde el empleo, méritos que hacen falta] (0 si es
## el último).
static func progress(merits: int) -> Array:
	var i: int = index_for(merits)
	if i >= RANKS.size() - 1:
		return [0, 0]
	var a: int = int(RANKS[i][1])
	var b: int = int(RANKS[i + 1][1])
	return [merits - a, b - a]


## Para partidas guardadas de antes de la graduación: méritos aproximados por el nivel al que se
## ha llegado (como si cada misión se hubiera ganado en Recreo con dos estrellas).
static func merits_from_level(level: int) -> int:
	var m: int = 0
	for l in range(1, level):
		m += merits_for(true, 2, l, 100, 1)
	return m


## Divisa dibujada: hombrera verde oliva con galones rojos (tropa), galones dorados (suboficiales),
## estrellas de seis puntas (oficiales), de ocho (jefes) o de cuatro con bastón y sable cruzados
## (generales).
class Divisa extends Control:
	var rank: int = 0:
		set(v):
			rank = v
			queue_redraw()

	func _draw() -> void:
		var s: Vector2 = size
		var w: float = min(s.x, s.y * 0.62)
		var h: float = min(s.y, w / 0.62)
		var r := Rect2((s.x - w) * 0.5, (s.y - h) * 0.5, w, h)
		var navy := Color("#1B2A4A")
		var gold := Color("#FFD23F")
		var red := Color("#E8344E")
		# hombrera: rectángulo redondeado con punta arriba y botón
		var board := PackedVector2Array()
		var tip: float = w * 0.32
		board.append(r.position + Vector2(0, tip))
		board.append(r.position + Vector2(w * 0.5, 0))
		board.append(r.position + Vector2(w, tip))
		board.append(r.position + Vector2(w, h))
		board.append(r.position + Vector2(0, h))
		var edge := PackedVector2Array()
		for p in board:
			edge.append(p)
		edge.append(board[0])
		draw_colored_polygon(board, Color("#4E5B2E"))
		draw_polyline(edge, navy, max(3.0, w * 0.06), true)
		draw_circle(r.position + Vector2(w * 0.5, tip * 0.95), w * 0.09, gold)
		draw_arc(r.position + Vector2(w * 0.5, tip * 0.95), w * 0.09, 0, TAU, 16, navy, 2.0, true)
		var cat: String = String(Grados.RANKS[rank][2])
		var cx: float = r.position.x + w * 0.5
		var top_y: float = r.position.y + tip + h * 0.12
		var area_h: float = h - tip - h * 0.16
		match cat:
			"tropa":
				var n: int = rank   # soldado raso: sin galones
				for k in n:
					_chevron(Vector2(cx, top_y + area_h * (0.25 + k * 0.26)), w * 0.62, w * 0.11, red, navy)
			"sub":
				var k2: int = rank - 4   # 0..4
				var bars: int = mini(k2 + 1, 3)
				for k in bars:
					_chevron(Vector2(cx, top_y + area_h * (0.22 + k * 0.22)), w * 0.62, w * 0.1, gold, navy)
				for k in maxi(k2 - 2, 0):
					var y: float = top_y + area_h * (0.82 + k * 0.12)
					draw_rect(Rect2(cx - w * 0.3, y, w * 0.6, w * 0.08), gold)
					draw_rect(Rect2(cx - w * 0.3, y, w * 0.6, w * 0.08), navy, false, 2.0)
			"ofi", "jefe":
				var n2: int = (rank - 9) % 3 + 1
				var pts: int = 6 if cat == "ofi" else 8
				for k in n2:
					_star(Vector2(cx, top_y + area_h * (0.2 + k * 0.3)), w * 0.2, pts, gold, navy)
			"gen":
				var n3: int = rank - 14
				# bastón y sable cruzados
				var c := Vector2(cx, top_y + area_h * 0.22)
				var d: float = w * 0.26
				draw_line(c + Vector2(-d, d), c + Vector2(d, -d), navy, w * 0.11, true)
				draw_line(c + Vector2(-d, d), c + Vector2(d, -d), gold, w * 0.06, true)
				draw_line(c + Vector2(-d, -d), c + Vector2(d, d), navy, w * 0.11, true)
				draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Color("#E9E9F2"), w * 0.06, true)
				for k in n3:
					var col: int = k % 2
					var row: int = k / 2
					var px: float = cx + (col - 0.5) * w * 0.38 if n3 > 1 else cx
					_star(Vector2(px, top_y + area_h * (0.58 + row * 0.27)), w * 0.15, 4, gold, navy)

	func _chevron(c: Vector2, wd: float, th: float, col: Color, line: Color) -> void:
		var hw: float = wd * 0.5
		var dy: float = wd * 0.28
		var p := PackedVector2Array([
			c + Vector2(-hw, dy), c + Vector2(0, 0), c + Vector2(hw, dy),
			c + Vector2(hw, dy + th), c + Vector2(0, th), c + Vector2(-hw, dy + th)])
		draw_colored_polygon(p, col)
		var e := PackedVector2Array(p)
		e.append(p[0])
		draw_polyline(e, line, 2.0, true)

	func _star(c: Vector2, rad: float, n: int, col: Color, line: Color) -> void:
		var p := PackedVector2Array()
		for k in n * 2:
			var a: float = -PI / 2.0 + float(k) * PI / n
			var rr: float = rad if k % 2 == 0 else rad * (0.42 if n == 4 else 0.55)
			p.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(p, col)
		var e := PackedVector2Array(p)
		e.append(p[0])
		draw_polyline(e, line, 2.0, true)
