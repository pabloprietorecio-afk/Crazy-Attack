extends Button

const PATH := "user://retrato_toy.jpg"
const DEFAULT := preload("res://assets/ui/retrato.webp")
const INK := Color("302435")
var photo: Texture2D = DEFAULT

static func save(img: Image, path := PATH) -> bool:
	if img == null or img.is_empty():
		return false
	var side := mini(img.get_width(), img.get_height())
	var crop := img.get_region(Rect2i((img.get_width()-side)/2, (img.get_height()-side)/2, side, side))
	crop.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	crop.convert(Image.FORMAT_RGB8)
	if crop.save_jpg(path+".tmp", 0.92) != OK:
		return false
	return DirAccess.rename_absolute(path+".tmp", path) == OK

func _ready() -> void:
	custom_minimum_size = Vector2(242, 274)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	tooltip_text = tr("Cambiar foto")
	for state in ["normal","hover","pressed","focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if FileAccess.file_exists(PATH):
		var img := Image.load_from_file(PATH)
		if img != null and not img.is_empty():
			photo = ImageTexture.create_from_image(img)

func _draw() -> void:
	draw_set_transform(size*0.5 + Vector2(0, 4 if button_pressed else 0), -0.07)
	var paper := Rect2(-109,-111,218,232)
	draw_rect(Rect2(paper.position+Vector2(5,7),paper.size),Color("51343160"))
	draw_rect(paper,Color("fffdf0"))
	draw_rect(paper,INK,false,4,true)
	draw_texture_rect(photo,Rect2(-99,-101,198,198),false)
	draw_rect(Rect2(-99,-101,198,198),INK,false,2,true)
	# Clip de acero de dos vueltas, montado sobre el borde de la foto.
	var wire := PackedVector2Array([Vector2(-74,-84),Vector2(-74,-119)])
	for i in 17:
		wire.append(Vector2(-60,-119)+Vector2.from_angle(PI+PI*i/16)*14)
	for i in 17:
		wire.append(Vector2(-56,-72)+Vector2.from_angle(PI*i/16)*10)
	wire.append(Vector2(-66,-112))
	for pair in [[INK,9],[Color("9faeb0"),5],[Color.WHITE,2]]:
		draw_polyline(wire,pair[0],pair[1],true)
	# Sello de la unidad. La tinta y el clip nunca se graban en la foto.
	draw_set_transform(Vector2(193,225),-0.31)
	var red := Color("b82e22da")
	for r in [38,45]:
		draw_arc(Vector2.ZERO,r,0,TAU,64,red,4,true)
	for y in [-16,16]:
		draw_line(Vector2(-33,y),Vector2(33,y),red,3,true)
	draw_string(get_theme_default_font(),Vector2(-38,10),"TSZ",HORIZONTAL_ALIGNMENT_CENTER,76,28,red)
	for y in [-26,26]:
		draw_circle(Vector2(0,y),5,red)
