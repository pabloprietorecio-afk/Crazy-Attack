extends SceneTree
## Capturas de pantalla de una partida automática (se ejecuta con ventana, p. ej. bajo xvfb).
## Uso: godot --path . --resolution 720x1280 -s tests/shots.gd

var main: Node
var frame: int = 0
var plan: Dictionary = {}
var started: bool = false
var shot_n: int = 0
var boss_seen: float = -1.0
var end_frame: int = -1
var engaged_frame: int = -1


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("level", 5)
	main.set("difficulty", 1)
	main.call("setup_level")


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "res://shots/%02d_%s.png" % [shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path))
	print("SHOT ", path)


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 40:
		_snap("menu")
	if frame == 45:
		main.set("autoplay", true)
		main.call("start_run")
		# el bot no arrastra el dedo: se quita la ayuda como haría un jugador
		main.get("hud").get("hint").visible = false
		started = true
	if started:
		var f: int = frame - 45
		if f in [100, 220, 330, 450, 600, 800]:
			_snap("carrera_%d" % f)
		# menú de pausa (el bot no pausa: se quita el piloto automático un momento)
		if f == 160:
			main.set("autoplay", false)
			main.call("pause_game")
		if f == 168:
			_snap("pausa")
			main.call("resume_game")
			main.set("autoplay", true)
		# combate quieto contra el oso intermedio
		if engaged_frame < 0 and bool(main.get("squad_engaged")):
			engaged_frame = frame
		if engaged_frame > 0 and frame == engaged_frame + 15:
			_snap("oso_intermedio")
		# el renderizado por software es lento: tras 800 fotogramas se salta al final del nivel
		if f == 820 and int(main.get("state")) == 1:
			main.set("squad_z", float(main.get("z_stop")) + 26.0)
		if int(main.get("state")) == 2 and boss_seen < 0.0:
			boss_seen = frame
		if boss_seen > 0.0 and frame == int(boss_seen) + 25:
			_snap("jefe_llega")
		if boss_seen > 0.0 and frame == int(boss_seen) + 90:
			_snap("jefe")
		# con los relevos la pelea es larga y el renderizado por software lento: tras la
		# captura se acaba con los jefes que queden (si no, se pasaba del tiempo en GitHub)
		if boss_seen > 0.0 and frame > int(boss_seen) + 120 and int(main.get("state")) == 2:
			var b: Dictionary = main.get("boss")
			if not b.is_empty() and not b["dead"] and String(b.get("tstate", "fight")) == "fight":
				b["hp"] = min(float(b["hp"]), 1.0)
			main.set("count", max(int(main.get("count")), 30))
		if int(main.get("state")) == 3 and end_frame < 0:
			end_frame = frame
		if end_frame > 0 and frame == end_frame + 20:
			_snap("final_explosion")
		if end_frame > 0 and frame == end_frame + 200:
			main.call("show_result_now")
		if end_frame > 0 and frame == end_frame + 240:
			_snap("resultado")
			return true
	return frame > 4500
