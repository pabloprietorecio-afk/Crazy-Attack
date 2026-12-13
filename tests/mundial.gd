extends SceneTree
const W = preload("res://scripts/mundial.gd")
const C = preload("res://scripts/copia_toy.gd")
const N = preload("res://scripts/nube_toy.gd")
var failures := 0

class Fake extends RefCounted:
	signal cloud_result(request,event,player,raw)
	signal games_result(event,value)
	var calls := []
	func snapshot(request,interactive,user,base,content):
		calls.append([request,interactive,user,base,content])
	func reply(event,raw,user="A"):
		cloud_result.emit(calls.back()[0],event,user,raw)

func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("OK ",label)

func _initialize():
	run.call_deferred()

func run():
	if FileAccess.file_exists(C.PATH) or FileAccess.file_exists(C.TRAIN) or FileAccess.file_exists(N.PATH) or Engine.has_singleton("ToyGames"):
		push_error("Use an empty XDG_DATA_HOME")
		quit(2)
		return
	var edge := int(Time.get_unix_time_from_datetime_string("2026-12-13T07:00:00"))
	check(W.period(edge)==W.period(edge-1)+1 and W.remaining(edge-1)==1 and W.remaining(edge)==604800,"UTC")
	check(W.points(true,99999,0,0,0)>W.points(false,0,999,9999,9999),"Victoria mínima > derrota máxima")
	check(W.points(true,100,1,0,0)>W.points(true,101,5000,0,0) and W.points(false,0,0,2,0)>W.points(false,0,0,1,9999),"Desempates")
	var old := ConfigFile.new()
	old.set_value("p","level",5)
	old.set_value("p","stars",{1:3,2:2})
	old.set_value("p","merits",1050)
	old.set_value("p","coins",85)
	old.save(C.PATH)
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.autoplay = true
	check(m.record.stars==5 and m.coins==85 and m.record.rank==10 and m.Service.update(m.record,m)==0,"Migración sin paga ni medallas duplicadas")
	var snapshot = []
	for fps in [20,30,60,120]:
		m.gfx_high = fps>=60
		m._apply_gfx()
		m.upgrades.cuartel = fps
		m.specials.misil = fps
		m.train_lv.tiro = fps
		m.ad_soldiers = fps
		m.arm_pick = "agua"
		m.arms.agua = fps
		m.weekly.begin(m,W.now())
		check(m.count==15 and m.specials.misil==0 and m.ad_soldiers==0 and m.arm_pick=="" and m._dl()==3,"Préstamo %s"%fps)
		for j in fps*12:
			m._process(1.0/fps)
		var data = [m.weekly.ticks,m.rng.state,m.count,m.squad_z,m.groups.size(),m.zombies.size(),m.boss.look,m.boss.hp]
		for g in m.gates:
			data.append([g.z,g.left.get("value",0),g.right.get("value",0)])
		if snapshot.is_empty():
			snapshot = data
		check(snapshot==data and m.weekly.ticks==360,"Misión reproducible %s"%fps)
		check(not m.weekly.valid_end(W.now()+60,0,W.VERSION) and not m.weekly.valid_end(W.now(),0,0),"Reloj y versión")
		m._end(false)
		m._end(true)
		check(m.coins==85 and m.merits==1050 and m.ad_soldiers==fps and m.arms.agua==fps and m.specials.misil==fps and m.record.weeks==0 and m.record.practice.size()==1,"Práctica aislada")
		await process_frame
	m._on_menu()
	m._record_training("esquivar",{"free_mode":true,"hits":10,"bear_hits":8},0)
	m._record_training("tiro",{"n":30,"hits":30,"bulls":30,"friends":0},10)
	m.record.alias = "PRIVATE"
	m._save()
	var raw := C.pack()
	var x := C.unpack(raw)
	check(C.meaningful(x) and not x.d.has("alias") and not x.d.has("practice") and x.d.box==1 and x.d.best3d==1000,"Copia y exclusiones")
	var bad = x.duplicate(true)
	bad.p.coins = -1
	check(C.unpack(Marshalls.variant_to_base64(bad)).is_empty(),"Saldo inválido")
	var api := Fake.new()
	var sync = m.cloud
	sync._attach(api)
	sync._timeout()
	api.reply("preview",raw)
	check(not sync.pending(),"Misma partida")
	m.coins = 92
	m._save()
	sync._timeout()
	api.reply("preview",raw)
	check(api.calls.back()[3]==raw and api.calls.back()[4]==C.pack(),"Comparar antes de escribir")
	m.coins = 99
	m._save()
	api.reply("saved","")
	check(sync.pending(),"Cambios durante la escritura")
	sync._timeout()
	api.reply("preview",raw,"B")
	check(sync._blocked and sync.pending(),"Cambio de cuenta")
	sync.preview()
	api.reply("preview",raw)
	check(sync.restore(raw) and FileAccess.file_exists(C.PATH+".bak"),"Restauración con copia")
	m._load()
	check(m.coins==85 and m.merits==1050 and m.record.alias=="PRIVATE","Restauración sin sumar premios")
	DirAccess.remove_absolute(C.PATH)
	check(C.pack()=="" and not C.meaningful({}),"Instalación vacía")
	var fresh := N.new()
	root.add_child(fresh)
	var second := Fake.new()
	fresh._attach(second)
	fresh._state.clear()
	fresh.queue_save()
	fresh._timeout()
	second.reply("preview",raw)
	check(fresh._blocked and second.calls.size()==1,"Segundo dispositivo no sobrescribe la nube")
	fresh.preview()
	second.reply("preview",raw)
	check(fresh.restore(raw) and C.unpack(C.pack()).p.coins==85,"Segundo dispositivo recupera partida")
	m.queue_free()
	fresh.queue_free()
	await process_frame
	await create_timer(1.0).timeout
	print("MUNDIAL errores=",failures)
	quit(int(failures>0))
