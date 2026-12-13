extends SceneTree
const Motion = preload("res://scripts/boss_motion.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for key in ["oso", "pato", "titan"]:
		var kind := "pato" if key == "pato" else "oso"
		var rig := Titanes.rig("oso") if key == "titan" else MeshKit.ia_rig(kind)
		Motion.prepare(rig, kind)
		root.add_child(rig.root)
		assert(rig.has("couture"))
		for i in 4:
			Motion.wear(rig, 1.0 - i * 0.25)
			assert(rig.couture == i)
		var b := {"dead": false, "flash": 1.0}
		Motion.recoil(rig, b, 0.01)
		assert(Motion.recoil(rig, b, 0.08).length() > 0.1)
		b.flash = 0.0
		assert(Motion.recoil(rig, b, 1.0) == Vector3.ZERO)
		Motion.knockout(rig, key == "oso")
		await create_timer(1.45).timeout
		assert(not is_instance_valid(rig.root))
		print("OK ", key)
	quit()
