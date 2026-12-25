class_name PantallaCarga
extends Control
## Pantalla de «CARGANDO» del arranque (Pablo, 7 dic: el juego tardaba ~15 s en su móvil con la pantalla en blanco).
## Sale tras el sello de OsoStudio mientras el juego se carga detrás (scripts/arranque.gd). Dibujada con código y con
## la Z de tela cosida del icono: fondo violeta oscuro con puntadas, la Z que late como un corazón y se tambalea, una
## barra de fieltro cosida que se llena de verde ácido con rayas que avanzan y el texto con puntos que saltan.
## progress (0..1) lo pone arranque.gd. Pruebas: tests/test_arranque.gd.

const BG_TOP := Color("2a0d4a")
const BG_BOTTOM := Color("12051f")
const LIME := Color("b5e61d")
const DARK := Color("1a0a24")
const STITCH := Color("e8d9b5")

var progress := 0.0
var _stage_text := "Cargando recursos"
var _shown := 0.0
var _t := 0.0
var _z: TextureRect
var _label: Label
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := get_viewport_rect().size
	_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	_z = TextureRect.new()
	_z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_z.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_z.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_z.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists("res://assets/ui/z_cosida.png"):
		var src: Texture2D = load("res://assets/ui/z_cosida.png")
		var img := src.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			_z.texture = ImageTexture.create_from_image(img)
	var zw := vp.x * 0.52
	_z.size = Vector2(zw, zw * 548.0 / 615.0)
	_z.position = Vector2(vp.x * 0.5, vp.y * 0.40) - _z.size * 0.5
	_z.pivot_offset = _z.size * 0.5
	add_child(_z)
	_label = Label.new()
	_label.text = "CARGANDO"
	_label.add_theme_font_override("font", _font)
	_label.add_theme_font_size_override("font_size", int(vp.x * 0.085))
	_label.add_theme_color_override("font_color", Color("ffe08a"))
	_label.add_theme_color_override("font_outline_color", DARK)
	_label.add_theme_constant_override("outline_size", int(vp.x * 0.022))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func update_progress(value: float, stage: String) -> void:
	progress = clampf(maxf(progress, value), 0.0, 1.0)
	_stage_text = stage
	if progress == 1.0:
		_shown = 1.0


## Texto centrado con sitio para los tres puntos (que se dibujan en _draw). Se recoloca cada fotograma porque
## la traducción puede cambiar el ancho.
func _layout_text() -> void:
	var vp := size
	var ms := _label.get_minimum_size()
	var dots_w := ms.y * 0.75
	_label.size = ms
	_label.position = Vector2((vp.x - ms.x - dots_w) * 0.5, vp.y * 0.655)


func _process(delta: float) -> void:
	_t += delta
	# la barra no salta: va detrás del progreso real, y sin llegar al final hasta que lo hay
	_shown = move_toward(_shown, progress, delta * maxf(0.35, (progress - _shown) * 3.0))
	# la Z late (dos golpes, como un corazón) y se tambalea un poco
	var beat := fmod(_t, 1.1)
	var pulse := 0.06 * exp(-beat * 9.0) + 0.04 * exp(-maxf(beat - 0.22, 0.0) * 9.0) * float(beat > 0.22)
	_z.scale = Vector2.ONE * (1.0 + pulse)
	_z.rotation = sin(_t * 2.3) * 0.06
	_layout_text()
	queue_redraw()


func _draw() -> void:
	var vp := size
	# fondo: degradado violeta y una tela con puntadas en rombo, muy suave
	var steps := 24
	for i in steps:
		var a := float(i) / steps
		draw_rect(Rect2(0, vp.y * a, vp.x, vp.y / steps + 1.0), BG_TOP.lerp(BG_BOTTOM, a))
	var cell := vp.x / 6.0
	var drift := fmod(_t * 12.0, cell)
	var stitch_col := Color(STITCH, 0.07)
	var y := -cell + drift
	while y < vp.y + cell:
		var x := -cell
		while x < vp.x + cell:
			draw_dashed_line(Vector2(x, y), Vector2(x + cell, y + cell), stitch_col, 2.0, 7.0)
			draw_dashed_line(Vector2(x + cell, y), Vector2(x, y + cell), stitch_col, 2.0, 7.0)
			x += cell
		y += cell
	# resplandor verde detrás de la Z
	var zc := _z.position + _z.size * 0.5
	for k in 6:
		draw_circle(zc, _z.size.x * (0.75 - k * 0.08), Color(LIME, 0.025 + k * 0.006))
	# barra de fieltro cosida
	var bw := vp.x * 0.72
	var bh := vp.x * 0.075
	var bp := Vector2((vp.x - bw) * 0.5, vp.y * 0.6)
	var outer := Rect2(bp - Vector2(6, 6), Vector2(bw + 12, bh + 12))
	_round_rect(outer, bh * 0.5 + 6.0, DARK)
	_round_rect(Rect2(bp, Vector2(bw, bh)), bh * 0.5, Color("3b2350"))
	var fw := maxf(bw * clampf(_shown, 0.0, 1.0), bh)
	_round_rect(Rect2(bp, Vector2(fw, bh)), bh * 0.5, LIME)
	# rayas que avanzan dentro del relleno
	var sx := fmod(_t * 60.0, bh)
	var x2 := bp.x - bh + sx
	while x2 < bp.x + fw:
		var a0 := Vector2(maxf(x2, bp.x + bh * 0.3), bp.y + 3)
		var a1 := Vector2(minf(x2 + bh * 0.6, bp.x + fw - bh * 0.3), bp.y + bh - 3)
		if a1.x > a0.x:
			draw_line(a0, a1, Color(1, 1, 1, 0.22), bh * 0.22)
		x2 += bh
	# brillo y puntadas alrededor
	draw_line(bp + Vector2(bh * 0.5, bh * 0.22), bp + Vector2(maxf(fw - bh * 0.5, bh * 0.5), bh * 0.22), Color(1, 1, 1, 0.3), bh * 0.12)
	var sy := [bp.y - 13.0, bp.y + bh + 13.0]
	for yy in sy:
		var xs := bp.x + bh * 0.3
		while xs < bp.x + bw - bh * 0.3:
			draw_line(Vector2(xs, yy - 3), Vector2(xs + 9, yy + 3), STITCH, 2.5)
			xs += 22.0
	_draw_dots()
	var status := "%d %%   %s" % [int(round(_shown * 100.0)), tr(_stage_text)]
	var fs := int(vp.x * 0.040)
	var width := _font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2((vp.x - width) * 0.5, vp.y * 0.775), status, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, STITCH)


func _draw_dots() -> void:
	var ms := _label.size
	var r := ms.y * 0.085
	var base := _label.position + Vector2(ms.x + r * 2.2, ms.y * 0.72)
	for i in 3:
		var ph := fmod(_t * 2.4 - i * 0.22, 1.2)
		var jump := sin(ph / 0.5 * PI) * ms.y * 0.22 if ph < 0.5 else 0.0
		var c := base + Vector2(i * r * 3.0, -jump)
		draw_circle(c, r + 3.0, DARK)
		draw_circle(c, r, Color("ffe08a"))


func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Un error de recursos no debe dejar un «Cargando» infinito ni bloquear el hilo con una carga síncrona.
func show_failure(retry: Callable) -> void:
	_stage_text = "No se pudo cargar el juego"
	var btn := Button.new()
	btn.text = tr("REINTENTAR")
	btn.add_theme_font_size_override("font_size", int(size.x * 0.045))
	add_child(btn)
	btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn.offset_left = -size.x * 0.26
	btn.offset_right = size.x * 0.26
	btn.offset_top = -size.y * 0.17
	btn.offset_bottom = -size.y * 0.08
	btn.pressed.connect(func() -> void:
		btn.disabled = true
		retry.call())
