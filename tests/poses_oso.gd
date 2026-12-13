extends SceneTree
# Rasterizador de control para entornos sin pantalla. No ejecuta shaders GPU.
const Motion = preload("res://scripts/boss_motion.gd")
const W = 360
var zbuf := PackedFloat32Array()
var frame: Image
var tex: Image
var game
func _initialize():
	run.call_deferred()
func run():
	var args = OS.get_cmdline_user_args()
	if args.is_empty() or (args.has("gpu") and DisplayServer.get_name()=="headless"):
		push_error("Indicar directorio de salida y usar gpu solo si hay pantalla")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	game = load("res://scenes/main.tscn").instantiate()
	var kind := "oso"
	for arg in args:
		if arg.begins_with("look="):
			kind = arg.trim_prefix("look=")
	var size_k := 9.0 if kind == "oso" else float(game.BOSS_LOOKS[kind].scale)
	var p = MeshKit.ia_rig(kind)
	Motion.prepare(p,kind)
	root.add_child(p.root)
	p.root.scale = Vector3.ONE*size_k
	var camera:=Camera3D.new()
	if args.has("gpu"):
		root.add_child(camera)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size=1.65*size_k
		camera.basis=(Basis(Vector3.RIGHT,.20)*Basis(Vector3.UP,.18)).inverse()
		var key:=DirectionalLight3D.new()
		root.add_child(key)
		key.look_at(Vector3(.45,-.65,-.78))
		key.light_energy=1.3
	var b = {"parts":p,"node":p.root,"tstate":"fight","look":kind,"walk":0.0,"pos":Vector3.ZERO,"eat":0.0,"flash":0.0,"dead":false,"squash":0.0,"lunge":0.0,"base_scale":size_k,"max":100.0,"hp":100.0}
	var mesh = p.meshes[0].mesh
	tex = p.meshes[0].get_active_material(0).get_shader_parameter("albedo_tex").get_image()
	if tex.is_compressed(): tex.decompress()
	print(tex.get_size())
	var a = mesh.surface_get_arrays(0)
	# Secuencia de control sin HUD ni proyectiles. Misma distancia y fase
	# en los dos commits. Las poses se evalúan sin depender del reloj real.
	var ko: Tween
	for n in 109:
		game.t = n/15.0
		if n < 24: p.root.position.z += 0.036*size_k
		if kind=="oso" and n >= 27 and n < 49: b.ball_time = (n-27)/15.0
		else: b.erase("ball_time")
		if args.has("sample") and n > 10:
			break
		if args.has("sample") and n == 10:
			b.eat = .38
		if n == 52 or n == 65: b.flash = 1.0
		if n == 65:
			b.hp = 20.0
			if p.has("couture"): Motion.wear(p,0.2)
		if n < 89:
			game._animate_bear(b,1.0/15.0,1.0 if n < 24 else 0.0)
		elif n==89:
			b.dead=true
			Motion.knockout(p,true)
			ko=get_processed_tweens().back()
			ko.pause()
		else:
			ko.custom_step(1.0/15.0)
		if args.has("sample") and n < 10: continue
		if args.has("quick") and n not in [10,33,40,43,53,78]: continue
		if not args.has("gpu"):
			draw(p.skel,a,size_k)
		else:
			camera.position=p.root.global_position+(Vector3(0,.43,-.12)+camera.basis.z*3)*size_k
		if args.has("gpu"):
			await RenderingServer.frame_post_draw
			frame = root.get_texture().get_image()
		frame.save_png("%s/%03d.png" % [args[0],n])
	if not camera.is_inside_tree():camera.free()
	p.root.free()
	game.free()
	quit()
func draw(sk: Skeleton3D,a: Array,size_k:float):
	frame = Image.create(W,W,false,Image.FORMAT_RGB8)
	frame.fill(Color("#253344"))
	zbuf.resize(W*W)
	zbuf.fill(-100.0)
	var mats:Array[Transform3D]=[]
	for i in sk.get_bone_count():
		mats.append(sk.global_transform * sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse())
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX].duplicate()
	var normals:=PackedVector3Array()
	normals.resize(v.size())
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for j in range(0,idx.size(),3):
		var normal:Vector3=(v[idx[j+2]]-v[idx[j]]).cross(v[idx[j+1]]-v[idx[j]])
		for h in 3: normals[idx[j+h]] += normal
	var light:=Vector3(-0.45,0.65,0.78).normalized()
	var cam:=Basis(Vector3.RIGHT,0.20)*Basis(Vector3.UP,0.18)
	for i in v.size():
		var pt:=Vector3.ZERO
		var nm:=Vector3.ZERO
		for j in range(i*4,i*4+4):
			if weights[j] == 0: continue
			pt += (mats[bones[j]] * v[i])*weights[j]
			nm += (mats[bones[j]].basis * normals[i])*weights[j]
		v[i] = (cam*((pt-sk.get_parent().get_parent().get_parent().global_position)/size_k-Vector3(0,0.43,-0.12)))*Vector3(218,-218,1)+Vector3(180,180,0)
		normals[i] = nm.normalized()
	var size:=Vector2(tex.get_size())
	for j in range(0,idx.size(),3):
		var i:=idx[j]
		var k:=idx[j+1]
		var l:=idx[j+2]
		var x:=v[i]
		var y:=v[k]
		var z:=v[l]
		var ab:=Vector2(y.x-x.x,y.y-x.y)
		var ac:=Vector2(z.x-x.x,z.y-x.y)
		var det:=ab.cross(ac)
		if absf(det)<0.001: continue
		for row in range(maxi(0,ceili(min(x.y,y.y,z.y))),mini(W,1+floori(max(x.y,y.y,z.y)))):
			for col in range(maxi(0,ceili(min(x.x,y.x,z.x))),mini(W,1+floori(max(x.x,y.x,z.x)))):
				var d:=Vector2(col-x.x,row-x.y)
				var u:=d.cross(ac)/det
				var w:=ab.cross(d)/det
				var r:=1-u-w
				if min(u,w,r)<-0.00001: continue
				var depth:=x.z*r+y.z*u+z.z*w
				if depth<=zbuf[row*W+col]:continue
				zbuf[row*W+col]=depth
				var st:=(uv[i]*r+uv[k]*u+uv[l]*w)*size
				var color:=tex.get_pixelv(Vector2i(st).clamp(Vector2i.ZERO,tex.get_size()-Vector2i.ONE))
				frame.set_pixel(col,row,color*(0.66+0.58*maxf(0,light.dot(normals[i]*r+normals[k]*u+normals[l]*w))))
