extends SceneTree
# Sólo CPU de pose y apoyo. Se excluyen carga, GPU, física, audio, HUD y horda.
const Motion := preload("res://scripts/boss_motion.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	for kind in ["oso","pato","robot"]:
		var p := MeshKit.ia_rig(kind)
		Motion.prepare(p,kind)
		root.add_child(p.root)
		var b := {"parts":p,"node":p.root,"tstate":"fight","look":kind,"walk":.0,"pos":Vector3.ZERO,
			"eat":.0,"flash":.0,"dead":false,"squash":.0,"lunge":.0,"base_scale":9.0,"max":100.0,"hp":20.0}
		if p.has("couture"):
			Motion.wear(p,.2)
		var samples := PackedFloat64Array()
		for batch in 10:
			var start := Time.get_ticks_usec()
			for i in 180:
				game.t = i/60.0
				if i<90: p.root.position.z += .04
				if i%30==0: b.flash=1.0
				if kind=="oso" and i>=90: b.ball_time=(i-90)/60.0
				else: b.erase("ball_time")
				game._animate_bear(b,1.0/60.0,1.0 if i<90 else .0)
			if batch>0: samples.append((Time.get_ticks_usec()-start)/180.0)
		samples.sort()
		print(kind," us/pose mediana ",snappedf(samples[4],.1)," min ",snappedf(samples[0],.1)," max ",snappedf(samples[-1],.1))
		p.root.free()
	game.free()
	quit()
