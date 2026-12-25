extends SceneTree
## Política pura y entrada real de la UI; no se necesita cuenta, red ni un Android.
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("OK " if ok else "FALLO ") + label)
	if not ok:
		failures += 1

func wait_load(hud: Hud) -> void:
	for frame in 240:
		await process_frame
		if not is_instance_valid(hud.loading_cover) or not hud.loading_cover.visible:
			return

func run() -> void:
	var p = DeviceProfile
	check(p.performance_tier("Android", 8, 3072, "PowerVR GE8320") == p.TIER_LOW, "GPU débil")
	check(p.performance_tier("Android", 8, 12288, "unknown") == p.TIER_MEDIUM, "GPU desconocida conservadora")
	check(p.performance_tier("Android", 8, 8192, "Adreno (TM) 660") == p.TIER_UPPER, "GPU intermedia")
	check(p.performance_tier("Android", 8, 12288, "Immortalis-G720") == p.TIER_HIGH, "GPU potente")
	check(p.performance_tier("Android", 8, 12288, "Adreno (TM) 750", true) == p.TIER_LOW, "compatibilidad")
	check(is_equal_approx(p.mobile_initial_scale(p.TIER_HIGH, true, 0), 1.0), "potente alta calidad")
	check(is_equal_approx(p.mobile_initial_scale(p.TIER_MEDIUM, true, 0), 0.8), "media escala inicial")
	check(is_equal_approx(p.mobile_initial_scale(p.TIER_HIGH, true, 0.55), 0.55), "conservar escala aprendida")
	check(p.target_fps(p.TIER_HIGH, 120) == 60 and p.target_fps(p.TIER_UPPER, 90) == 45 and p.target_fps(p.TIER_MEDIUM, 120) == 30, "tope de FPS")
	check(p.pressure_scale(1.0, 3, false) == 0.65 and p.pressure_scale(0.55, -1, false) == 0.55, "temperatura baja sin subir")
	check(p.pressure_scale(0.9, 0, true) == p.MIN_SCALE and p.pressure_scale(0.9, 4, false) == p.MIN_SCALE, "memoria y temperatura crítica")
	var low: Dictionary = p.render_budget(0.55, true, false)
	var mid: Dictionary = p.render_budget(0.8, true, false)
	var high: Dictionary = p.render_budget(1.0, true, false)
	check(low.msaa == Viewport.MSAA_DISABLED and not low.detail and not low.shadows and not low.glow, "presupuesto bajo completo")
	check(mid.msaa == Viewport.MSAA_2X and high.msaa == Viewport.MSAA_4X and high.glow, "presupuesto medio y alto")
	check(low.shadow_distance < high.shadow_distance and high.shadow_distance <= 32.0, "sombras con distancia acotada")
	check(low.particles < mid.particles and mid.particles < high.particles, "partículas escalonadas")
	var load_panel := PantallaCarga.new()
	root.add_child(load_panel)
	var retry_count := [0]
	load_panel.show_failure(func(): retry_count[0] += 1)
	var retry_btn := load_panel.get_child(-1) as Button
	check(retry_btn != null and retry_btn.text == tr("REINTENTAR"), "error de carga ofrece reintentar")
	retry_btn.pressed.emit()
	check(retry_btn.disabled and retry_count[0] == 1, "reintento protegido")
	load_panel.queue_free()
	await process_frame
	var m = load("res://scenes/main.tscn").instantiate()
	m.skip_save = true
	root.add_child(m)
	await process_frame
	check(m.hud.cuartel._fort == null, "cuartel no se monta al arrancar")
	m._apply_render_budget(0.55)
	check(root.msaa_3d == Viewport.MSAA_DISABLED and not Fx.high and not m.env_res.glow_enabled, "presupuesto aplicado al viewport real")
	m._adaptive_scale = 0.55
	m.hud.gfx_changed.emit(m.gfx_high, true)
	check(root.msaa_3d == Viewport.MSAA_DISABLED and not Fx.high, "mostrar FPS no restaura calidad")
	m._adaptive_scale = 1.0
	m._apply_render_budget(1.0)
	m.level_top = 9
	var steps: Array[float] = []
	m.startup_progress.connect(func(progress: float, _stage: String): steps.append(progress))
	for level in [4, 9]:
		steps.clear()
		m.hud.mission_chosen.emit(level)
		check(m.hud.loading_cover.visible and root.disable_3d, "capa opaca antes de montar %d" % level)
		await wait_load(m.hud)
		check(not m.hud.loading_cover.visible and not root.disable_3d and not m._building_level, "carga finaliza %d" % level)
		check(m.level == level and m.theme == Scenery.theme_for(level) and steps.size() >= 5, "escenario y etapas %d" % level)
		check(m.level_root.get_child_count() > 0, "escenario visible en árbol %d" % level)
	# Reintentar desde la misma entrada de resultados, sin simular anuncios ni tocar datos guardados.
	m.state = m.State.MENU
	m.hud.retry_pressed.emit()
	await wait_load(m.hud)
	check(m.state == m.State.RUN and not m._building_level and not root.disable_3d and not m.hud.loading_cover.visible, "reintento devuelve el control")
	m.hud.menu_pressed.emit()
	await wait_load(m.hud)
	check(m.state == m.State.MENU and not root.disable_3d, "regreso al menú")
	m.hud.shop_opened.emit()
	await wait_load(m.hud)
	check(m.hud.cuartel._fort != null and m.hud.shop.visible and root.disable_3d, "cuartel se monta solo al abrir")
	m.hud.show_menu(m.level)
	check(not root.disable_3d and m.hud.cuartel.render_target_update_mode == SubViewport.UPDATE_DISABLED, "ocultar cuartel no sigue renderizando")
	m.queue_free()
	await process_frame
	print("RENDER_BUDGET checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
