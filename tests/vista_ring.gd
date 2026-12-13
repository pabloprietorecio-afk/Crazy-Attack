extends SceneTree
const Motion = preload("res://scripts/boss_motion.gd")
func _initialize():
	run.call_deferred()

func run():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#283654")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.95)
	e.ambient_light_energy = 0.65
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 34
	var stats := FileAccess.open("/tmp/ring/stats.txt",FileAccess.WRITE)
	for key in ["oso","pato","titan"]:
		var kind = "pato" if key=="pato" else "oso"
		var rig = Titanes.rig("oso") if key=="titan" else MeshKit.ia_rig(kind)
		Motion.prepare(rig,kind)
		if key=="titan": MeshKit.equip_bear(rig,false)
		var piv = rig.root
		root.add_child(piv)
		cam.position = Vector3(0,0.27 if key=="titan" else 0.75,2.52)
		cam.look_at(Vector3(0,0.53,-0.1))
		for hp in [100,20,19]:
			if rig.has("couture"):
				Motion.wear(rig,hp*0.01)
			if hp == 19 and rig.has("enamel"):
				rig.enamel.set_instance_shader_parameter("fine_detail",false)
			if hp == 19:
				rig.meshes[0].set_instance_shader_parameter("fine_detail",false)
			for i in 5: await RenderingServer.frame_post_draw
			var start = Time.get_ticks_usec()
			for i in 36:
				piv.rotation.y = sin(i*TAU/35)*0.18
				await RenderingServer.frame_post_draw
			stats.store_line(str(key," ",hp," us ",(Time.get_ticks_usec()-start)/36," calls ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," tris ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)))
			root.get_texture().get_image().save_png("/tmp/ring/"+key+str(hp)+".png")
		piv.free()
	stats.close()
	quit()
