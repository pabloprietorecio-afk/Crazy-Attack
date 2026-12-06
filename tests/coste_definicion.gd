extends SceneTree
## Mide triángulos y tiempo de dibujo de cada rincón (misiones 1-9) a mitad de la carrera, con la
## horda en pantalla, en gráficos ALTOS o NORMALES.
## Uso: godot --path . --rendering-method mobile --resolution 1220x2712 -s tests/coste_definicion.gd -- [normal] [desde=1] [hasta=9] [out=carpeta]

var main: Node
var frame: int = 0
var lv: int = 1
var last_lv: int = 9
var high: bool = true
var out_dir: String = ""
var mark: int = 0
var acc_ms: float = 0.0
var acc_n: int = 0
var last_us: int = 0
var tris_max: int = 0
var calls_max: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "normal":
			high = false
		elif a.begins_with("desde="):
			lv = int(a.substr(6))
		elif a.begins_with("hasta="):
			last_lv = int(a.substr(6))
		elif a.begins_with("out="):
			out_dir = a.substr(4)
			DirAccess.make_dir_recursive_absolute(out_dir)
	_start.call_deferred()


func _start() -> void:
	if main:
		main.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	main.set("gfx_high", high)
	MeshKit.seg_k = 1.5 if high else 1.0
	MeshKit._toon_bear_cache.clear()
	root.add_child(main)
	main.set("gfx_high", high)
	main.call("_apply_gfx")
	main.set("level", lv)
	main.set("difficulty", 1)
	main.call("setup_level")
	mark = frame
	acc_ms = 0.0
	acc_n = 0
	tris_max = 0
	calls_max = 0
	last_us = 0


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	var f: int = frame - mark
	if f == 20:
		main.set("autoplay", true)
		main.call("start_run")
		main.get("hud").get("hint").visible = false
		main.set("count", 40)
	if f > 20:
		main.set("count", maxi(int(main.get("count")), 40))
	if f > 70 and f <= 110:
		var now: int = Time.get_ticks_usec()
		if last_us > 0:
			acc_ms += float(now - last_us) / 1000.0
		last_us = now
		acc_n += 1
		tris_max = maxi(tris_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		calls_max = maxi(calls_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if f == 100 and out_dir != "":
		root.get_texture().get_image().save_png("%s/m%d_%s.png" % [out_dir, lv, "altos" if high else "normales"])
	if f == 111:
		print("COSTE mision=%d %s tris_max=%d llamadas_max=%d ms_medio=%.1f" % [lv, "ALTOS" if high else "NORMALES", tris_max, calls_max, acc_ms / max(acc_n, 1)])
		lv += 1
		if lv > last_lv:
			quit()
			return false
		_start()
	return false
