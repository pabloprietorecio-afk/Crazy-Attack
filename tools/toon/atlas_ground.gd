extends RefCounted

## Margen transparente bajo la pose más baja del ciclo, en píxeles del atlas.
## El límite de alfa coincide con el recorte de los sprites durante la partida.
static func measure(atlas: Image, meta: Dictionary) -> void:
	var w := int(meta.w)
	var h := int(meta.h)
	var contacts: Array[int] = []
	for frame in int(meta.frames):
		var margin := 0
		var origin := Vector2i(frame % int(meta.cols) * w, frame / int(meta.cols) * h)
		for row in h:
			var visible := 0
			for x in w:
				if atlas.get_pixel(origin.x + x, origin.y + h - 1 - row).a > 0.3:
					visible += 1
					if visible == 3:
						break
			if visible >= 3:
				margin = row
				break
		contacts.append(margin)
	meta["bottom_margin"] = contacts.min()
	meta["contacts"] = contacts
