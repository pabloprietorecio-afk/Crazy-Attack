extends RefCounted

const PERIOD := 604800
const OFFSET := 320400 # Domingo a las 07:00 UTC
const VERSION := 1
const ROOMS := ["bano","cocina","cuarto"]
const STEP := 1.0 / 30
const LIMIT := 9000
var player := ""
var original := {}
var week := 0
var ticks := 0
var carry := 0.0
var result := {}
var active := false
var started := 0
var monotonic := 0

static func now() -> int:
	return int(Time.get_unix_time_from_system())

static func period(at: int) -> int:
	return floori(float(at + OFFSET) / PERIOD)

static func remaining(at: int) -> int:
	return PERIOD - posmod(at + OFFSET, PERIOD)

static func room(w: int) -> String:
	return ROOMS[posmod(w, ROOMS.size())]

static func points(win: bool, frames: int, alive: int, route: int, damage: int) -> int:
	if win:
		return 1000000 + (LIMIT - clampi(frames,0,LIMIT))*1000 + clampi(alive,0,999)
	return clampi(route,0,999)*1000 + clampi(damage,0,999)

func begin(m, at: int, account := "") -> void:
	if active:
		return
	active = true
	player = account
	started = at
	monotonic = Time.get_ticks_msec()
	week = period(at)
	result = {}
	ticks = 0
	carry = 0
	var loan := {"level":2,"difficulty":2,"scene_pick":room(week),"seed_offset":week*31+VERSION,
		"upgrades":{"cuartel":6,"taller":4,"sarg":1,"cap":1},"train_lv":{},"corps":"","uniform":"verde",
		"hq_level":1,"arm_pick":"","ad_soldiers":0,"squad_engaged":false,"fire_acc":0.0}
	for key in ["arms","specials"]:
		var empty: Dictionary = m.get(key).duplicate()
		for item in empty:
			empty[item] = 0
		loan[key] = empty
	for key in loan:
		original[key] = m.get(key)
		m.set(key,loan[key])
	m.trng.seed = m.seed_offset
	m.setup_level()
	m.start_run()

func restore(m) -> void:
	for key in original:
		m.set(key,original[key])
	original.clear()
	active = false

func valid_end(at: int, elapsed_ms: int, version: int) -> bool:
	return version == VERSION and period(at) == week and at >= started and absf(at-started-elapsed_ms/1000.0) < 5

func finish(m, win: bool) -> void:
	var route := clampi(floori(-m.squad_z / m.level_len * 999),0,999)
	var damage := clampi(floori((1.0 - float(m.boss.get("hp",0))/maxf(m.boss.get("max",1),1))*1000),0,999)
	var value := points(win,ticks,m.count,route,damage)
	var key := "%d-%d" % [VERSION,week]
	var old := int(m.record.practice.get(key,0))
	if not player.is_empty():
		old = m.games.best()
	var valid := valid_end(now(),Time.get_ticks_msec()-monotonic,VERSION)
	if valid and player.is_empty():
		m.record.practice[key] = maxi(old,value)
	result = {"official":not player.is_empty(),"win":win,"score":value,"before":old,"best":m.record.practice.get(key,0),
		"route":route,"damage":1000 if win else damage,"alive":m.count,"ticks":ticks,"valid":valid}
	restore(m)
