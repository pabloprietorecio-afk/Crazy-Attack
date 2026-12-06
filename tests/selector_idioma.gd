extends SceneTree
## Selector de idioma con el paracaidista (6 dic): graba cuadros para vídeo y capturas.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/selector_idioma.gd -- out=carpeta [langs=es,en,fr] [video=1]
var main: Node
var f := 0
var out := "res://shots_selector"
var langs: Array = ["es", "en", "fr", "de", "it", "pt"]
var video := false
var li := -1
var per := 90
var sel: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("langs="):
			langs = Array(a.substr(6).split(","))
		if a == "video=1":
			video = true
	DirAccess.make_dir_recursive_absolute(out)
	_go.call_deferred()


func _go() -> void:
	Idioma.set_lang(langs[0])
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	main.set("level", 7)
	root.add_child(main)
	main.call("setup_level")
	main.call("_refresh_menu")
	main.get("hud").call("show_menu", 7)


func _snap(name: String) -> void:
	var path: String = "%s/%s.png" % [out, name]
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)


func _process(_d: float) -> bool:
	f += 1
	if main == null:
		return false
	if f == 8:
		sel = main.call("open_lang_selector", false)
	var start: int = 20
	if f >= start:
		var k: int = f - start
		if k % per == 0:
			li += 1
			if li >= langs.size():
				quit()
				return true
			sel.call("choose", langs[li])
		var kk: int = k % per
		if video:
			_snap("v_%04d" % (f - start))
			# momentos del sonido (para montar el audio del vídeo)
			var d: Dictionary = sel.get("_drop")
			for ev in ["landed", "planted", "cheered"]:
				if d.get(ev, false) and not d.get("_log_" + ev, false):
					d["_log_" + ev] = true
					print("EV %d %s" % [f - start, ev])
			if kk == 0:
				print("EV %d choose" % (f - start))
		elif kk in [20, 52, 58, 70, 89]:
			_snap("%s_%02d" % [langs[li], kk])
	return false
