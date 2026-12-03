extends SceneTree
## Capturas de una tanda de cascanueces zombis (ronda 11): busca el primer nivel con una tanda
## de cascanueces, salta el pelotón a unos metros y hace capturas mientras llegan y al morir.
## También el cascanueces gigante (bruto) si sale en ese nivel.
## Uso: godot --path . --resolution 720x1280 --fixed-fps 30 -s tests/shots_nut.gd -- out=carpeta [nivel=N] [dif=1]
## Sin nivel= prueba del 2 al 12 hasta encontrar una tanda.

var main: Node
var frame: int = 0
var out_dir: String = "res://shots_nut"
var lv: int = 2
var fixed: bool = false
var dif: int = 1
var mark: int = 0
var shot_n: int = 0
var stage: int = 0
var gz: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("nivel="):
			lv = int(a.substr(6))
			fixed = true
		if a.begins_with("dif="):
			dif = int(a.substr(4))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir)
	_try.call_deferred()


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	shot_n += 1
	var path: String = "%s/%02d_%s.png" % [out_dir, shot_n, name]
	img.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("SHOT ", path)


func _try() -> void:
	while true:
		if main:
			main.free()
		main = load("res://scenes/main.tscn").instantiate()
		main.set("skip_save", true)
		root.add_child(main)
		main.set("level", lv)
		main.set("difficulty", dif)
		main.call("setup_level")
		var found: bool = false
		for g in main.get("groups"):
			if String(g["look"]) == "cascanueces":
				gz = float(g["z"])
				found = true
				break
		print("NIVEL ", lv, " cascanueces=", found, " z=", gz)
		if found:
			break
		if fixed or lv >= 12:
			quit()
			return
		lv += 1
	main.set("autoplay", true)
	main.call("start_run")
	main.get("hud").get("hint").visible = false
	main.set("count", 60)
	main.set("squad_z", gz + 30.0)
	stage = 1
	mark = frame


func _process(_delta: float) -> bool:
	frame += 1
	if frame > 2400:
		quit()
	if stage == 0 or main == null:
		return false
	main.set("count", max(int(main.get("count")), 40))
	var k: int = frame - mark
	if stage == 1:
		if k in [20, 45, 70, 95]:
			_snap("cascanueces_%d" % k)
		if k == 96:
			# el cascanueces gigante, si lo hay
			for zb in main.get("zombies"):
				if zb.get("brute", false) and String(zb.get("pose_kind", "")) == "cascanueces" and not zb["dead"]:
					main.set("squad_z", float(zb["pos"].z) + 22.0)
					stage = 2
					mark = frame
					return false
			quit()
	elif stage == 2:
		if k in [40, 90]:
			_snap("cascanueces_gigante_%d" % k)
		if k > 91:
			quit()
	return false
