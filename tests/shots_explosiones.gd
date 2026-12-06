extends SceneTree
## Capturas de las explosiones (bazuca, granada y misil) delante del pelotón, para comparar
## gráficos ALTOS y NORMALES. Uso: godot --path . --resolution 1220x2712 -s tests/shots_explosiones.gd -- out=carpeta [normal]

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_expl"
var high: bool = true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a == "normal":
			high = false
	DirAccess.make_dir_recursive_absolute(out_dir)
	_setup.call_deferred()


func _setup() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("skip_save", true)
	root.add_child(main)
	main.set("gfx_high", high)
	main.call("_apply_gfx")
	main.set("level", 2)
	main.set("difficulty", 1)
	main.call("setup_level")


func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, n, "altos" if high else "normales"])
	print("SHOT ", n)


func _process(_delta: float) -> bool:
	frame += 1
	if main == null:
		return false
	if frame == 20:
		main.call("start_run")
		main.get("hud").get("hint").visible = false
		main.set("count", 12)
	var sz: float = float(main.get("squad_z"))
	var sx: float = float(main.get("squad_x"))
	if frame == 40:
		main.call("_explode", Vector3(sx - 1.5, 0.6, sz - 7.0), 1.0)
		main.call("_grenade_blast", Vector3(sx + 2.0, 0.2, sz - 11.0))
	if frame == 44:
		_snap("a_bazuca_granada")
	if frame == 52:
		_snap("b_bazuca_granada")
	if frame == 70:
		_snap("c_humo")
	if frame == 90:
		main.call("_missile_blast", Vector3(sx, 0.2, sz - 14.0))
	if frame == 95:
		_snap("d_misil")
	if frame == 104:
		_snap("e_misil")
	if frame == 125:
		_snap("f_misil_humo")
		quit()
	return false
