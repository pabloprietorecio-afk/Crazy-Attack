extends SceneTree
## Hornea los iconos de la tienda y de los especiales (misil, tanque, súper soldado y los
## soldados de cada rango) desde sus modelos 3D, con el mismo sombreado de dibujos animados.
##   godot --path . --rendering-method mobile -s tools/toon/icons.gd
## (en la nube: xvfb-run -a y lavapipe). Escribe assets/ui/icon_*.png.

const SIZE := 256   # 5 dic: de 192 a 256 (en el Xiaomi el botón de 112 se ve a unos 190 px)
const SS := 2

var vp: SubViewport
var cam: Camera3D
var holder: Node3D
var jobs: Array = ["misil", "tanque", "super", "soldado", "sargento", "capitan", "granada", "ametralladora", "lanzallamas", "agua", "mortero", "lanzacohetes", "bombardero", "bolos", "fuegos",
	"jeep", "heli", "perro", "dron", "medico", "ingeniero"]
var job: int = -1
var wait: int = 0


func _initialize() -> void:
	# cuerpos de élite de la tienda (4 dic); «-- only=elite_» hornea solo los que empiezan así
	for c in MeshKit.CORPS_PAL:
		jobs.append("elite_" + String(c))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			var pre: String = a.substr(5)
			jobs = jobs.filter(func(j) -> bool: return String(j).begins_with(pre))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(SIZE * SS, SIZE * SS)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	cam = Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	_next()


func _next() -> void:
	job += 1
	if job >= jobs.size():
		quit()
		return
	if holder:
		holder.queue_free()
	holder = Node3D.new()
	vp.add_child(holder)
	match String(jobs[job]):
		"misil":
			var mi := MeshInstance3D.new()
			mi.mesh = MeshKit.missile()
			mi.rotation_degrees = Vector3(-35, 35, 0)
			holder.add_child(mi)
			cam.look_at_from_position(Vector3(0, 0.6, 4.6), Vector3(0, 0, 0), Vector3.UP)
		"granada":
			var gm := MeshInstance3D.new()
			gm.mesh = MeshKit.grenade()
			gm.rotation_degrees = Vector3(0, 30, -14)
			holder.add_child(gm)
			cam.look_at_from_position(Vector3(0, 0.9, 2.55), Vector3(0, 0.47, 0), Vector3.UP)
		"ametralladora", "lanzallamas", "agua", "mortero", "lanzacohetes":
			var dsp: Dictionary = MeshKit.heavy_display(String(jobs[job]))
			var bm := MeshInstance3D.new()
			bm.mesh = dsp["body"]
			holder.add_child(bm)
			if dsp["spin"] != null:
				var sm := MeshInstance3D.new()
				sm.mesh = dsp["spin"]
				holder.add_child(sm)
			holder.rotation_degrees = Vector3(10, 70, 0)
			if String(jobs[job]) == "agua":
				cam.look_at_from_position(Vector3(0, 0.27, 1.5), Vector3(0, 0, -0.02), Vector3.UP)
			elif String(jobs[job]) in ["mortero", "lanzacohetes"]:
				# de tres cuartos por delante: que se vean la boca del mortero y las puntas de los cohetes
				holder.rotation_degrees = Vector3(0, 140, 0)
				cam.look_at_from_position(Vector3(0, 0.36, 1.0), Vector3(0, 0.02, 0.06), Vector3.UP)
			else:
				cam.look_at_from_position(Vector3(0, 0.25, 1.35), Vector3(0, 0, -0.08), Vector3.UP)
		"bombardero":
			var pm: Dictionary = MeshKit.army_plane()
			var pb := MeshInstance3D.new()
			pb.mesh = pm["body"]
			holder.add_child(pb)
			for pa in pm["prop_at"]:
				var pp := MeshInstance3D.new()
				pp.mesh = pm["prop"]
				pp.position = pa
				pp.rotation.z = 0.4
				holder.add_child(pp)
			for k in 2:
				var bb := MeshInstance3D.new()
				bb.mesh = MeshKit.toy_bomb()
				bb.position = Vector3(-0.35 + k * 0.7, -1.0 - k * 0.45, 0.2)
				bb.rotation_degrees = Vector3(0, 0, 20 - k * 40)
				bb.scale = Vector3.ONE * 0.9
				holder.add_child(bb)
			holder.rotation_degrees = Vector3(0, 145, 0)
			cam.look_at_from_position(Vector3(0, 6.0, 8.9), Vector3(0, -0.75, 0), Vector3.UP)
		"bolos":
			var bm2 := MeshInstance3D.new()
			bm2.mesh = MeshKit.bowling_ball()
			bm2.rotation_degrees = Vector3(60, 15, 0)
			holder.add_child(bm2)
			cam.look_at_from_position(Vector3(0, 0.3, 4.4), Vector3(0, 0, 0), Vector3.UP)
		"fuegos":
			var fb := MeshInstance3D.new()
			fb.mesh = MeshKit.firework_battery()
			fb.rotation_degrees = Vector3(0, 30, 0)
			holder.add_child(fb)
			var fcols: Array = [Color("#FF5FA2"), Color("#2EE6C8"), Color("#FFE23B")]
			for k in 3:
				var fr := MeshInstance3D.new()
				fr.mesh = MeshKit.firework_rocket(fcols[k])
				fr.position = Vector3(-0.45 + k * 0.45, 1.55 + (0.3 if k == 1 else 0.0), 0.1)
				fr.rotation_degrees = Vector3(0, 0, 25 - k * 25)
				holder.add_child(fr)
			cam.look_at_from_position(Vector3(0, 1.6, 4.4), Vector3(0, 1.0, 0), Vector3.UP)
		"tanque":
			var t: Dictionary = MeshKit.toy_tank()
			var h := MeshInstance3D.new()
			h.mesh = t["hull"]
			holder.add_child(h)
			var tu := MeshInstance3D.new()
			tu.mesh = t["turret"]
			tu.position = Vector3(0, 0.87, 0)
			tu.rotation_degrees = Vector3(0, -20, 0)
			holder.add_child(tu)
			holder.rotation_degrees = Vector3(0, 145, 0)
			cam.look_at_from_position(Vector3(0, 4.3, 8.6), Vector3(0, 0.6, 0), Vector3.UP)
		"jeep":
			var jm: Dictionary = MeshKit.toy_jeep()
			_add(jm["body"], Vector3.ZERO)
			for wa in jm["wheel_at"]:
				_add(jm["wheel"], wa)
			_add(jm["gun"], jm["gun_at"]).rotation_degrees = Vector3(0, 15, 0)
			holder.rotation_degrees = Vector3(0, 145, 0)
			cam.look_at_from_position(Vector3(0, 3.6, 7.4), Vector3(0, 0.75, 0), Vector3.UP)
		"heli":
			var hm: Dictionary = MeshKit.toy_heli()
			_add(hm["body"], Vector3.ZERO)
			_add(hm["rotor"], hm["rotor_at"]).rotation_degrees = Vector3(0, 25, 0)
			_add(hm["tail"], hm["tail_at"]).rotation_degrees = Vector3(30, 0, 0)
			holder.rotation_degrees = Vector3(0, 140, 0)
			cam.look_at_from_position(Vector3(0, 5.4, 11.2), Vector3(0, 0.2, 0.9), Vector3.UP)
		"perro":
			var dm: Dictionary = MeshKit.wind_dog()
			_add(dm["body"], Vector3.ZERO)
			var lk: int = 0
			for la in dm["leg_at"]:
				_add(dm["leg"], la).rotation_degrees = Vector3([25.0, -20.0, -25.0, 20.0][lk], 0, 0)
				lk += 1
			_add(dm["key"], dm["key_at"]).rotation_degrees = Vector3(0, 60, 0)
			holder.rotation_degrees = Vector3(0, 140, 0)
			cam.look_at_from_position(Vector3(0, 1.9, 5.3), Vector3(0, 0.8, 0), Vector3.UP)
		"dron":
			var drm: Dictionary = MeshKit.toy_drone()
			_add(drm["body"], Vector3.ZERO)
			for pa in drm["prop_at"]:
				_add(drm["prop"], pa).rotation_degrees = Vector3(0, 30, 0)
			holder.rotation_degrees = Vector3(0, 150, 0)
			cam.look_at_from_position(Vector3(0, 3.0, 5.6), Vector3(0, -0.05, 0), Vector3.UP)
		"medico", "ingeniero":
			var crig: Dictionary = MeshKit.toon_soldier_rig(0)
			var gear: Dictionary = MeshKit.trooper_gear(String(jobs[job]))
			var hg := MeshInstance3D.new()
			hg.mesh = gear["head"]
			(crig["neck"] as Node3D).add_child(hg)
			var bg := MeshInstance3D.new()
			bg.mesh = gear["back"]
			(crig["hip"] as Node3D).add_child(bg)
			holder.add_child(crig["root"])
			ToonPoses.pose(crig, "soldado", "run", 0.1)
			if String(jobs[job]) == "medico":
				# de tres cuartos por detrás: se ven la cruz del casco y la de la bolsa
				holder.rotation_degrees = Vector3(0, 35, 0)
				cam.look_at_from_position(Vector3(0, 0.72, 1.7), Vector3(0, 0.36, 0), Vector3.UP)
			else:
				# con su torreta al lado
				var tm: Dictionary = MeshKit.toy_turret()
				var tb := _add(tm["base"], Vector3(0.36, 0, -0.18))
				tb.scale = Vector3.ONE * 0.24
				var tg := _add(tm["gun"], Vector3(0.36, 0.95 * 0.24, -0.18))
				tg.scale = Vector3.ONE * 0.24
				tg.rotation_degrees = Vector3(0, 20, 0)
				holder.rotation_degrees = Vector3(0, 200, 0)
				cam.look_at_from_position(Vector3(0, 0.75, 2.05), Vector3(-0.08, 0.3, 0), Vector3.UP)
		var jn when String(jn).begins_with("elite_"):
			# de tres cuartos por detrás: el gorro y lo que llevan a la espalda es lo que los distingue
			var erig: Dictionary = MeshKit.toon_soldier_rig(0, String(jn).substr(6))
			holder.add_child(erig["root"])
			ToonPoses.pose(erig, "soldado", "shoot", 0.4)
			holder.rotation_degrees = Vector3(0, 140, 0)
			cam.look_at_from_position(Vector3(0, 0.66, 1.75), Vector3(0, 0.37, 0), Vector3.UP)
		"super", "soldado", "sargento", "capitan":
			var rank: int = ["soldado", "sargento", "capitan", "super"].find(String(jobs[job]))
			var rig: Dictionary = MeshKit.toon_soldier_rig(rank)
			holder.add_child(rig["root"])
			ToonPoses.pose(rig, "soldado", "shoot", 0.4)
			holder.rotation_degrees = Vector3(0, 200, 0)
			cam.look_at_from_position(Vector3(0, 0.62, 1.75), Vector3(0, 0.37, 0), Vector3.UP)
	wait = 4


func _add(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	holder.add_child(mi)
	return mi


func _process(_d: float) -> bool:
	if job < 0 or job >= jobs.size():
		return false
	wait -= 1
	if wait > 0:
		return false
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var path: String = "res://assets/ui/icon_%s.png" % jobs[job]
	img.save_png(ProjectSettings.globalize_path(path))
	print("HECHO ", path)
	_next()
	return false
