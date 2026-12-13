extends RefCounted

const KEYS := ["missions","stars","boss","titan","box","identify","rank","weeks"]
const TITLES := ["MISIONES","Estrellas","Jefes","Titanes","Boxeo libre","IDENTIFICACIÓN 3D","Ascensos","Campeonatos"]
const GOALS := [[1,5,12,25,37],[3,15,36,75,111],[1,5,15,30,50],[1,2,3,5,7],
	[1,3,5,10,25],[100,250,450,650,850],[1,4,9,13,18],[1,2,4,8,12]]

static func read_record(cf: ConfigFile, m) -> Dictionary:
	var d := {"since":Time.get_date_string_from_system(true),"recent":[],"practice":{},"earned":[],
		"wins":0,"streak":0,"sessions":0,"alias":"","archive":[],"best3d":0,"last_week":0}
	for key in KEYS:
		d[key] = 0
	var old = cf.get_value("service","v1",{})
	if old is Dictionary:
		for key in d:
			if old.has(key) and typeof(old[key]) == typeof(d[key]):
				d[key] = old[key]
	update(d,m)
	return d

static func update(d: Dictionary,m) -> int:
	d.missions = 0
	d.stars = 0
	for n in m.best_stars.values():
		d.stars += n
		d.missions += int(n > 0)
	d.wins = maxi(d.wins,d.missions)
	d.rank = Grados.index_for(m.merits)
	var previous: int = d.earned.size()
	for i in KEYS.size():
		for j in 5:
			var id := 5*i+j
			if d[KEYS[i]] >= GOALS[i][j] and not d.earned.has(id):
				d.earned.append(id)
	return d.earned.size()-previous

static func mission(m,won: bool,lv: int,stars: int) -> void:
	var d: Dictionary = m.record
	if won:
		d.wins += 1
		d.streak += 1
		if m.titan != null:
			d.titan += 1
		else:
			d.boss += m.bosses.size()
	else:
		d.streak = 0
	d.recent.push_front([lv,won,stars,Time.get_date_string_from_system(true)])
	d.recent.resize(mini(20,d.recent.size()))
	award(m)

static func training(m,k: String,g: Dictionary,level: int) -> void:
	var d: Dictionary = m.record
	d.sessions += 1
	if k == "esquivar" and g.get("free_mode",false) and g.hits >= 10 and g.hits > g.bear_hits:
		d.box += 1
	if k == "tiro" and g.n > 0:
		var value := clampi(roundi(1000.0*(2*g.hits+g.bulls-3*g.friends)/(3*g.n)),0,1000)
		d.identify = maxi(d.identify,value)
		# Solo la dificultad máxima sirve para el marcador comparable.
		if level == Entrenamiento.MAX_DIFFICULTY:
			d.best3d = maxi(d.best3d,value)
	award(m)

static func award(m) -> void:
	var gained := update(m.record,m)
	if gained > 0 and not m.autoplay:
		m.hud.toast(Idioma.t("Medallas nuevas · %d") % gained)
		m.sfx.play("pickup")
