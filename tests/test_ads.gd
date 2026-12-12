extends SceneTree

var fallos := 0
var rewards := 0
var continuations := 0

class Provider:
	var ready := false
	var earn: Callable
	var finish: Callable

	func show_reward(_kind: String, _id: String, earned: Callable, finished: Callable) -> bool:
		earn = earned
		finish = finished
		return ready

	func show(done: Callable) -> bool:
		finish = done
		return ready


func _ok(ok: bool, label: String) -> void:
	print(("OK " if ok else "FALLO ") + label)
	if not ok:
		fallos += 1


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var ads := Ads.new()
	ads.load_config()
	_ok(not ads.available() and not ads.reward_ready("rescue"), "sin plugin")
	_ok(ads.cfg.size() == 3 and ads.cfg.interstitial != ads.cfg.rewarded and
		not str(ads.cfg).contains("3940256099942544"), "sin bloques de prueba")
	var m := Monetizacion.new()
	m.skip_save = true
	root.add_child(m)
	m.simulate = false
	m.no_ads = false
	m._ad_count = 0
	m._missions = 2
	var p := Provider.new()
	m._ads = p
	m.ad_rewarded.connect(func(_tag: String) -> void: rewards += 1)
	var next := func() -> void: continuations += 1
	_ok(not m.interstitial_due(), "dos misiones")
	m._missions = 3
	m.interstitial_then(next)
	m.show_ad("rescue:1")
	_ok(not m._ad_busy and not paused and continuations == 1 and rewards == 0, "sin conexión")
	p.ready = true
	m.blocked = func() -> bool: return true
	m.show_ad("rescue:1")
	_ok(not m._ad_busy and not m.interstitial_due(), "sin anuncios en combate")
	m.blocked = Callable()
	m.show_ad("rescue:1")
	_ok(paused and AudioServer.is_bus_mute(0), "pausa y silencio")
	p.finish.call()
	_ok(not paused and not AudioServer.is_bus_mute(0) and rewards == 0, "cancelación")
	m.show_ad("rescue:1")
	p.earn.call()
	p.earn.call()
	p.finish.call()
	p.finish.call()
	_ok(rewards == 1 and m._ad_count == 1 and not m.interstitial_due(), "premio único y espera")
	m._last_ad_ms = -120000
	paused = true
	AudioServer.set_bus_mute(0, true)
	m.interstitial_then(next)
	p.finish.call()
	_ok(paused and AudioServer.is_bus_mute(0) and continuations == 2, "respeta pausa y silencio previos")
	paused = false
	AudioServer.set_bus_mute(0, false)
	m._ad_count = 12
	_ok(not m.ads_available() and m.ads_available("entreno:boxeo"), "cupo y excepción de entrenamiento")
	m.free()
	quit(fallos)
