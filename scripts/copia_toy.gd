extends RefCounted

const PATH := "user://crazy_attack.cfg"
const TRAIN := "user://entrenamiento.cfg"
const FIELDS := ["campaign_format","level","level_top","stars","fails","difficulty","coins","merits",
	"cuartel","taller","sarg","cap","hq","specials","arms","arm_pick","training_rewards","training_claims",
	"uniforms","uniform","corps_owned","corps"]
const NUMBERS := ["level","level_top","difficulty","coins","merits","cuartel","taller","sarg","cap","hq","training_rewards","training_claims"]

static func pack() -> String:
	var cf := ConfigFile.new()
	if cf.load(PATH)!=OK or not cf.has_section("p"):
		return ""
	var p := {}
	for k in FIELDS:
		if not cf.has_section_key("p",k):
			return ""
		p[k] = cf.get_value("p",k)
	var d: Dictionary = cf.get_value("service","v1",{}).duplicate(true)
	d.erase("practice")
	d.erase("alias")
	var ent := {}
	var training := ConfigFile.new()
	if training.load(TRAIN)==OK and training.has_section("ent"):
		for key in training.get_section_keys("ent"):
			if key.begins_with("lv_") or key.begins_with("xp_") or key.begins_with("best_") or key.begins_with("free_"):
				ent[key] = training.get_value("ent",key)
	return Marshalls.variant_to_base64({"format":"toy-z/1","date":cf.get_value("service","date",0),"p":p,"d":d,"ent":ent})

static func counter(n) -> bool:
	return n is int and n>=0 and n<=2147483647

static func unpack(raw: String) -> Dictionary:
	if raw.is_empty() or raw.length()>500000:
		return {}
	var data = Marshalls.base64_to_variant(raw,false)
	if not data is Dictionary or data.get("format")!="toy-z/1" or not counter(data.get("date")):
		return {}
	var p = data.get("p")
	var d = data.get("d")
	if not p is Dictionary or not d is Dictionary or not data.get("ent") is Dictionary:
		return {}
	if p.size()!=FIELDS.size() or not p.has_all(FIELDS) or p.campaign_format!=2:
		return {}
	for k in NUMBERS:
		if not counter(p[k]):
			return {}
	if p.level<1 or p.level_top<p.level or p.difficulty>3 or p.hq<1 or p.hq>Cuartel.MAX_LEVEL:
		return {}
	if not p.fails is Array or p.fails.size()!=2 or not counter(p.fails[0]) or not counter(p.fails[1]):
		return {}
	for key in ["arms","specials","stars"]:
		if not p[key] is Dictionary:
			return {}
		for k in p[key]:
			if not counter(p[key][k]):
				return {}
			if key=="stars" and (not counter(k) or k==0 or p[key][k]>3):
				return {}
			if key!="stars" and not k is String:
				return {}
	for key in ["uniforms","corps_owned"]:
		if not p[key] is Array:
			return {}
		for item in p[key]:
			if not item is String:
				return {}
	for key in ["uniform","corps","arm_pick"]:
		if not p[key] is String:
			return {}
	for k in ["wins","streak","sessions","best3d","missions","stars","boss","titan","box","identify","rank","weeks"]:
		if not counter(d.get(k)):
			return {}
	if not d.get("since") is String or not d.get("earned") is Array or not d.get("recent") is Array or not d.get("archive") is Array:
		return {}
	if d.earned.size()>40 or d.recent.size()>20 or d.archive.size()>520 or d.rank>18 or d.identify>1000 or d.best3d>1000:
		return {}
	for a in d.archive:
		if not a is Array or a.size()!=3 or not counter(a[0]) or not counter(a[1]) or not a[2] is String:
			return {}
	for medal in d.earned:
		if not counter(medal) or medal>=40:
			return {}
	for r in d.recent:
		if not r is Array or r.size()!=4 or not counter(r[0]) or not r[1] is bool or not counter(r[2]) or not r[3] is String:
			return {}
	for k in data.ent:
		if not k is String or k.length()>48 or not k.is_valid_identifier():
			return {}
		var prefix: String = k.get_slice("_",0)
		var mode: String = k.trim_prefix(prefix+"_")
		if not prefix in ["lv","xp","best","free"] or not (mode in Entrenamiento.SAVE_KEYS or k=="best_boxeo"):
			return {}
		if k.begins_with("free_"):
			if not data.ent[k] is String:
				return {}
		elif not counter(data.ent[k]):
			return {}
	return data

static func meaningful(x: Dictionary) -> bool:
	if x.is_empty():
		return false
	var p: Dictionary = x.p
	return p.level_top>1 or p.coins>0 or p.merits>0 or x.d.sessions>0 or not p.stars.is_empty() or p.hq>1 or p.uniforms.size()>1 or p.training_claims>0 or p.cuartel+p.taller+p.sarg+p.cap>0 or p.arms.values().any(func(n): return n>0) or p.specials.values().any(func(n): return n>0)

static func backup() -> bool:
	for path in [PATH,TRAIN]:
		if FileAccess.file_exists(path) and DirAccess.copy_absolute(path,path+".bak")!=OK:
			return false
	return true

static func restore(raw: String) -> bool:
	var x := unpack(raw)
	if not meaningful(x) or not backup():
		return false
	var cf := ConfigFile.new()
	cf.load(PATH)
	var old: Dictionary = cf.get_value("service","v1",{})
	for k in x.p:
		cf.set_value("p",k,x.p[k])
	x.d.practice = old.get("practice",{})
	x.d.alias = old.get("alias","")
	cf.set_value("service","v1",x.d)
	cf.set_value("service","date",x.date)
	var ent := ConfigFile.new()
	for k in x.ent:
		ent.set_value("ent",k,x.ent[k])
	if ent.save(TRAIN+".new")!=OK or cf.save(PATH+".new")!=OK:
		return false
	if DirAccess.rename_absolute(TRAIN+".new",TRAIN)!=OK:
		return false
	if DirAccess.rename_absolute(PATH+".new",PATH)!=OK:
		if FileAccess.file_exists(TRAIN+".bak"):
			DirAccess.copy_absolute(TRAIN+".bak",TRAIN)
		else:
			DirAccess.remove_absolute(TRAIN)
		return false
	return true
