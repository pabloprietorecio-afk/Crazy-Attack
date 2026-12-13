extends Node

const W = preload("res://scripts/mundial.gd")
# Solo recursos creados para com.pabloprieto.crazyattack.
const ANDROID_READY = false
const PROJECT = "163046959259"
const BOARDS := {
	"weekly": "CgkIm9Hsst8EEAIQKA",
	"stars": "CgkIm9Hsst8EEAIQKQ",
	"boss": "CgkIm9Hsst8EEAIQKg",
	"titan": "CgkIm9Hsst8EEAIQKw",
	"box": "CgkIm9Hsst8EEAIQLQ",
	"best3d": "CgkIm9Hsst8EEAIQLg"
}
const ACHIEVEMENTS := [
	"CgkIm9Hsst8EEAIQAA", "CgkIm9Hsst8EEAIQHA", "CgkIm9Hsst8EEAIQEg", "CgkIm9Hsst8EEAIQFQ", "CgkIm9Hsst8EEAIQCA",
	"CgkIm9Hsst8EEAIQBg", "CgkIm9Hsst8EEAIQBw", "CgkIm9Hsst8EEAIQHQ", "CgkIm9Hsst8EEAIQJA", "CgkIm9Hsst8EEAIQFA",
	"CgkIm9Hsst8EEAIQBA", "CgkIm9Hsst8EEAIQDw", "CgkIm9Hsst8EEAIQGg", "CgkIm9Hsst8EEAIQBQ", "CgkIm9Hsst8EEAIQEw",
	"CgkIm9Hsst8EEAIQJw", "CgkIm9Hsst8EEAIQIA", "CgkIm9Hsst8EEAIQFg", "CgkIm9Hsst8EEAIQCg", "CgkIm9Hsst8EEAIQHg",
	"CgkIm9Hsst8EEAIQCw", "CgkIm9Hsst8EEAIQIQ", "CgkIm9Hsst8EEAIQAQ", "CgkIm9Hsst8EEAIQAw", "CgkIm9Hsst8EEAIQIw",
	"CgkIm9Hsst8EEAIQGA", "CgkIm9Hsst8EEAIQEA", "CgkIm9Hsst8EEAIQFw", "CgkIm9Hsst8EEAIQAg", "CgkIm9Hsst8EEAIQCQ",
	"CgkIm9Hsst8EEAIQHw", "CgkIm9Hsst8EEAIQJQ", "CgkIm9Hsst8EEAIQGw", "CgkIm9Hsst8EEAIQIg", "CgkIm9Hsst8EEAIQDQ",
	"CgkIm9Hsst8EEAIQJg", "CgkIm9Hsst8EEAIQEQ", "CgkIm9Hsst8EEAIQDA", "CgkIm9Hsst8EEAIQGQ", "CgkIm9Hsst8EEAIQDg",
]
const PATH := "user://toy_rank.cfg"
var api
var m
var account_hash := ""
var request := ""
var config := ConfigFile.new()
var score := 0
var rank := ""
var week := 0
var timeout_at := 0
var next_sync := 0

func install(game) -> void:
	m = game
	if not ANDROID_READY or PROJECT.is_empty() or not Engine.has_singleton("ToyGames"):
		return
	api = Engine.get_singleton("ToyGames")
	config.load(PATH)
	m.cloud.bound = config.get_value("user","account_hash","")
	api.games_result.connect(receive)
	next_sync = Time.get_ticks_msec()+5000

func ready_for_week() -> bool:
	return api != null and not BOARDS.weekly.is_empty()

func attempt(action: String) -> void:
	if not api or not request.is_empty() or m.weekly.active:
		return
	request = action
	timeout_at = Time.get_ticks_msec()+30000
	api.session(action in ["play","position","board"])

func _process(_delta: float) -> void:
	if not api:
		return
	var t := Time.get_ticks_msec()
	if not request.is_empty() and t>=timeout_at:
		request = ""
		redraw_result()
		m.hud.toast(tr("Solo local"))
	if t>=next_sync and m.state==0 and not m.dossier.visible:
		next_sync = t+90000
		attempt("sync")

func publish() -> void:
	for key in BOARDS:
		if key!="weekly" and BOARDS[key]!="" and m.record[key]>0:
			api.submit(BOARDS[key],m.record[key])
	for i in m.record.earned:
		if i>=0 and i<ACHIEVEMENTS.size() and not ACHIEVEMENTS[i].is_empty():
			api.unlock(ACHIEVEMENTS[i])

func redraw_result() -> void:
	if m.dossier.visible and m.dossier.page==-2:
		m.dossier.open(-2)

func receive(event: String,value: String) -> void:
	if request.is_empty():
		return
	var action := request
	if event=="session" and action not in ["play","finish","sync","position","board"]:
		return
	request = ""
	if action in ["submit","finish","rank"]:
		redraw_result.call_deferred()
	if event=="session":
		if value.is_empty() or not m.cloud.owns(value) or config.get_value("user","account_hash",value.sha256_text())!=value.sha256_text():
			m.hud.toast(tr("Sin conexión"))
			return
		account_hash = value.sha256_text()
		m.cloud.bound = account_hash
		config.set_value("user","account_hash",account_hash)
		config.save(PATH)
		var server := int(api.networkSeconds())
		if action=="sync":
			publish()
		if server<=0 or absi(server-W.now())>5:
			if action!="sync":
				m.hud.toast(tr("Sin conexión"))
			return
		var current := W.period(server)
		if action=="finish":
			if current==week and W.remaining(server)>120 and m.weekly.player==account_hash and score>best():
				request = "submit"
				api.finishWeekly(BOARDS.weekly,score)
			return
		if m.state!=0 or (action!="sync" and (not m.dossier.visible or m.dossier.page!=-1)):
			return
		week = current
		rank = config.get_value(str(week),"rank","")
		if action!="sync":
			publish()
		match action:
			"play":
				if week==m.dossier.week and W.remaining(server)>420:
					m.dossier.hide()
					m.weekly.begin(m,server,account_hash)
				else:
					m.hud.toast(tr("Cambio de semana o de reloj. Intento sin registrar."))
			"position":
				request = "position"
				api.weeklyRank(BOARDS.weekly)
			"board": api.showWeekly(BOARDS.weekly)
			"sync": rollover()
		return
	if event=="accepted" and action=="submit" and week==W.period(W.now()):
		if not best() and m.record.last_week<week:
			m.record.last_week = week
			m.record.weeks += 1
			m.Service.award(m)
		config.set_value(str(week),"score",score)
		config.set_value(str(week),"rank","")
		config.set_value("user","last",week)
		config.save(PATH)
		m._save()
		request = "rank"
		api.weeklyRank(BOARDS.weekly)
		return
	if event=="weekly_rank" and action in ["rank","position"] and week==W.period(W.now()):
		rank = value
		config.set_value(str(week),"rank",rank)
		config.save(PATH)
		if m.dossier.visible and m.dossier.page in [-1,-2]:
			m.dossier.open(m.dossier.page)
	elif action!="sync":
		m.hud.toast(tr("Sin conexión"))

func best() -> int:
	return config.get_value(str(week),"score",0) if not account_hash.is_empty() and week==W.period(W.now()) else 0

func finish() -> void:
	var r: Dictionary = m.weekly.result
	if r.official and r.valid and not account_hash.is_empty() and r.score>best():
		score = r.score
		attempt("finish")

func rollover() -> void:
	var last: int = config.get_value("user","last",0)
	if last<=0 or last>=week or m.dossier.visible or m.hud.shop.visible or m.hud.options.visible or m.hud.missions.visible or m.entreno.visible:
		return
	var row := [last,config.get_value(str(last),"score",0),config.get_value(str(last),"rank","")]
	if not m.record.archive.has(row):
		m.record.archive.push_front(row)
		m.record.archive.resize(mini(520,m.record.archive.size()))
		m._save()
		m.dossier.open(4)
	config.set_value("user","last",0)
	config.save(PATH)
