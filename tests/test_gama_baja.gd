extends SceneTree
## Gama baja (scripts/device_profile.gd): criterio de clasificación, defecto de gráficos sin
## elección guardada y escala 3D inicial. Lógica pura, sin montar el juego.
## Uso: godot --headless --path . -s tests/test_gama_baja.gd

var fallos := 0
var hechos := 0


func _initialize() -> void:
	# Criterio: el gama baja tipo Vivo (3 GB, GPU débil) clasifica; un gama alta no.
	_ok(DeviceProfile.classify("Android", 8, 3072, "PowerVR Rogue GE8320").low, "3 GB + PowerVR GE8320: gama baja")
	_ok(DeviceProfile.classify("Android", 8, 4096, "PowerVR Rogue GE8320").low, "4 GB + Rogue GE8320: detectar por GPU")
	_ok(DeviceProfile.classify("Android", 8, 3072, "").low, "3 GB solo: gama baja")
	_ok(DeviceProfile.classify("Android", 4, 4096, "").low, "4 GB + 4 núcleos: gama baja")
	_ok(DeviceProfile.classify("Android", 8, 8192, "Mali-G52").low, "GPU débil sola: gama baja")
	_ok(not DeviceProfile.classify("Android", 8, 12288, "Adreno (TM) 750").low, "12 GB gama alta: no")
	_ok(not DeviceProfile.classify("Android", 8, 8192, "Mali-G720").low, "8 GB gama media-alta: no")
	_ok(not DeviceProfile.classify("Android", 8, 4096, "Adreno (TM) 619").low, "4 GB solo (1 punto): no")
	_ok(not DeviceProfile.classify("Windows", 4, 4096, "").low, "PC nunca es gama baja")
	_ok(not DeviceProfile.classify("Android", 0, 0, "").low, "sin datos no se clasifica")
	_ok(not DeviceProfile.detect().low, "en el arnés (PC) no hay gama baja")

	# Defecto sin elección guardada y respeto a la guardada.
	_ok(not DeviceProfile.default_gfx_high(true, false, true), "gama baja sin elección: NORMALES")
	_ok(DeviceProfile.default_gfx_high(false, false, false), "gama alta sin elección: ALTOS")
	_ok(DeviceProfile.default_gfx_high(true, true, true), "gama baja con ALTOS guardado: se respeta")
	_ok(not DeviceProfile.default_gfx_high(false, true, false), "gama alta con NORMALES guardado: se respeta")

	var config := ConfigFile.new()
	_ok(not DeviceProfile.should_offer_normals(true, config), "instalación nueva: sin aviso")
	config.set_value("s", "gfx_high", true)
	_ok(DeviceProfile.should_offer_normals(true, config), "guardado antiguo en ALTOS: ofrecer NORMALES")
	_ok(not DeviceProfile.should_offer_normals(false, config), "gama alta: sin aviso")
	config.set_value("s", "gfx_high", false)
	_ok(not DeviceProfile.should_offer_normals(true, config), "ya usa NORMALES: sin aviso")
	config.set_value("s", "gfx_high", true)
	config.set_value("s", "offer_normal_graphics", false)
	_ok(not DeviceProfile.should_offer_normals(true, config), "mantener ALTOS: no repetir el aviso")

	# Recorte solo en gama baja con NORMALES.
	_ok(DeviceProfile.low_cut(true, false), "gama baja + NORMALES: recorte")
	_ok(not DeviceProfile.low_cut(true, true), "gama baja + ALTOS forzado: sin recorte")
	_ok(not DeviceProfile.low_cut(false, false), "gama alta + NORMALES: sin recorte")

	# Escala inicial: gama alta como siempre, gama baja al 65 %, aprendida acotada.
	_ok(is_equal_approx(DeviceProfile.initial_scale(false, true, false, 0.0), 1.0), "gama alta ALTOS: escala 1,0")
	_ok(is_equal_approx(DeviceProfile.initial_scale(false, false, false, 0.0), 0.8), "gama alta NORMALES: escala 0,8")
	_ok(is_equal_approx(DeviceProfile.initial_scale(false, true, true, 0.0), 0.70), "móvil modesto: escala 0,70 como antes")
	_ok(is_equal_approx(DeviceProfile.initial_scale(true, false, false, 0.0), 0.65), "gama baja NORMALES: escala 0,65")
	_ok(is_equal_approx(DeviceProfile.initial_scale(true, true, false, 0.0), 1.0), "gama baja ALTOS forzado: escala 1,0")
	_ok(is_equal_approx(DeviceProfile.initial_scale(true, false, false, 0.60), 0.60), "escala aprendida: se arranca desde ella")
	_ok(is_equal_approx(DeviceProfile.initial_scale(true, false, false, 0.30), 0.55), "escala aprendida bajo el suelo: 0,55")
	_ok(is_equal_approx(DeviceProfile.initial_scale(true, false, false, 1.0), 0.8), "escala aprendida sobre el techo NORMALES: 0,8")
	_ok(is_equal_approx(DeviceProfile.initial_scale(false, true, false, 0.65), 0.65), "gama alta con escala aprendida: se respeta")

	print("%d comprobaciones, %d fallos" % [hechos, fallos])
	if fallos == 0:
		print("TODO OK")
	quit(1 if fallos > 0 else 0)


func _ok(cond: bool, nombre: String) -> void:
	hechos += 1
	if not cond:
		fallos += 1
		print("FALLA: ", nombre)
	else:
		print("ok: ", nombre)
