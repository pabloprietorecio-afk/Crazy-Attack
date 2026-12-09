extends SceneTree

var failures := 0

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var unique := {}
	for theme in Scenery.THEMES:
		unique[theme] = true
		_expect(Scenery.NAMES.has(theme) and Scenery.ENV.has(theme), "Entorno incompleto: " + theme)
		var is_new := Dioramas.SURFACES.has(theme)
		var art := "%s_0" % theme if is_new else String(theme)
		_expect(ResourceLoader.exists("res://assets/dioramas/%s.webp" % art), "Decorado ausente: " + art)
		if is_new:
			_expect(ResourceLoader.exists("res://assets/panoramas/%s.webp" % theme), "Panorama ausente: " + theme)
			for layer in [1, 2]:
				_expect(ResourceLoader.exists("res://assets/dioramas/%s_%d.webp" % [theme, layer]), "Capa ausente")
	_expect(unique.size() == 37 and Scenery.THEMES.size() == 37, "Campaña de 37 destinos")
	_expect(Scenery.theme_for(4) == "navidad" and Scenery.theme_for(9) == "mercado", "Orden navideño")
	for old in range(1, 101):
		var expected: String = Scenery.LEGACY_THEMES[(old - 1) % 25]
		_expect(Scenery.theme_for(Scenery.from_legacy_level(old)) == expected, "Migración de misión %d" % old)
	for theme in Dioramas.PAYLOADS:
		for kind in Dioramas.PAYLOADS[theme]:
			_expect(Dioramas.falling_mesh(kind).get_surface_count() > 0, "Carga sin malla: " + kind)
	var game = load("res://scripts/main.gd")
	for theme in game.DIORAMA_HORDES:
		for kind in game.DIORAMA_HORDES[theme]:
			var path := "res://assets/toon/%s_walk" % kind
			var tex := load(path + ".png") as Texture2D
			var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
			_expect(tex != null and tex.get_width() == int(m.w * m.cols) and tex.get_height() == int(m.h * m.rows), "Atlas inválido: " + kind)
	print("CATALOGO ", unique.size(), " escenarios, 100 niveles antiguos, ", failures, " errores")
	quit(1 if failures else 0)
