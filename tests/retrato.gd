extends SceneTree

const Photo = preload("res://scripts/retrato.gd")
const TEST_PATH := "user://test_toy_portrait.jpg"

func _initialize() -> void:
	var source := Image.create_empty(900,600,false,Image.FORMAT_RGB8)
	source.fill(Color.RED)
	source.fill_rect(Rect2i(150,0,600,600),Color.GREEN)
	assert(Photo.save(source,TEST_PATH))
	assert(not Photo.save(null,TEST_PATH))
	var saved := Image.load_from_file(TEST_PATH)
	assert(saved.get_size()==Vector2i(512,512))
	assert(saved.get_pixel(10,256).g>0.95)
	assert(saved.get_pixel(500,256).g>0.95)
	source.fill(Color.BLUE)
	assert(Photo.save(source,TEST_PATH))
	assert(Image.load_from_file(TEST_PATH).get_pixel(256,256).b>0.95)
	assert(DirAccess.remove_absolute(TEST_PATH)==OK)
	print("Retrato: recorte, archivo local y reemplazo OK")
	quit()
