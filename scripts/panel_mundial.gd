extends ColorRect

const W = preload("res://scripts/mundial.gd")
const S = preload("res://scripts/expediente.gd")
const Cup = preload("res://scripts/copa.gd")
const TABS = ["Expediente","Medallas","Escalafón","Recientes","Campeonatos","Nube"]
const BOSS = {"cuarto":"OSO GORDINFLÓN","bano":"PATITO GIGANTE","cocina":"HUEVO GIGANTE"}
var m
var body: VBoxContainer
var scroll: ScrollContainer
var banner: Button
var thumb: TextureRect
var clock: Label
var heading: Label
var tabs: GridContainer
var page := -1
var stamp := -1
var week := -1
var play_button: Button

func install(game) -> void:
	m = game
	m.cloud.result.connect(cloud_result)
	var h = game.hud
	var menu: VBoxContainer = h.menu_box
	menu.get_child(0).custom_minimum_size.y = 185
	menu.add_theme_constant_override("separation",12)
	var history := Hud.btn("Mi historial militar",Hud.C_CARD,27)
	history.pressed.connect(open.bind(0))
	menu.add_child(history)
	menu.move_child(history,2)
	var badge := Button.new()
	badge.flat = true
	badge.pressed.connect(open.bind(0))
	h.rank_card.add_child(badge)
	banner = Hud.btn("",Color("7342b8"),27)
	banner.custom_minimum_size.y = 104
	banner.pressed.connect(open.bind(-1))
	menu.add_child(banner)
	menu.move_child(banner,menu.get_child_count()-2)
	var cup := Cup.new()
	cup.mouse_filter = MOUSE_FILTER_IGNORE
	cup.position = Vector2(10,4)
	cup.size = Vector2(90,90)
	banner.add_child(cup)
	thumb = picture(82)
	banner.add_child(thumb)
	thumb.set_anchors_preset(PRESET_CENTER_RIGHT)
	thumb.offset_left = -103
	thumb.offset_right = -16
	thumb.offset_top = -45
	thumb.offset_bottom = 37
	h.root.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("101d38")
	var v := VBoxContainer.new()
	add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.offset_left = 28+h._safe_side
	v.offset_right = -v.offset_left
	v.offset_top = 25+h._safe_top
	v.offset_bottom = -25-h._safe_bottom
	v.add_theme_constant_override("separation",14)
	heading = Hud.lbl("",40,Hud.C_YELLOW)
	v.add_child(heading)
	tabs = GridContainer.new()
	tabs.columns = 3
	v.add_child(tabs)
	for i in TABS.size():
		var b := Hud.btn(TABS[i],Hud.C_CARD,22)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 64
		b.pressed.connect(open.bind(i))
		tabs.add_child(b)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",16)
	scroll.add_child(body)
	var back := Hud.btn("VOLVER",Hud.C_CARD,30)
	back.custom_minimum_size.y = 82
	back.pressed.connect(hide)
	v.add_child(back)
	hide()
	refresh()

func picture(height: int) -> TextureRect:
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size.y = height
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	return pic

func _process(_delta: float) -> void:
	if (visible or banner.is_visible_in_tree()) and W.now()!=stamp:
		refresh()

func refresh() -> void:
	stamp = W.now()
	var changed := W.period(stamp)!=week
	week = W.period(stamp)
	var left := W.remaining(stamp)
	var time := "%02d:%02d:%02d" % [left/3600,left/60%60,left%60]
	banner.text = tr("Campeonato mundial")+"\n"+time
	if changed:
		thumb.texture = load("res://assets/dioramas/"+W.room(week)+".webp")
		if visible and page == -1:
			open(-1)
	if is_instance_valid(play_button):
		play_button.disabled = not m.games.ready_for_week() or left<=420
	if is_instance_valid(clock):
		clock.text = time

func line(value: String, pixels:=28, tint:=Color.WHITE) -> Label:
	var label := Hud.lbl(value,pixels,tint,5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)
	return label

func button(title: String, action: Callable, enabled:=true) -> Button:
	var b := Hud.btn(title,Hud.C_GREEN if enabled else Hud.C_OFF,27)
	b.disabled = not enabled
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 82
	if action.is_valid():
		b.pressed.connect(action)
	body.add_child(b)
	return b

func open(index: int) -> void:
	page = index
	show()
	move_to_front()
	clock = null
	play_button = null
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()
	scroll.scroll_vertical = 0
	tabs.visible = index>=0
	heading.text = "Campeonato mundial" if index<0 else "Mi historial militar"
	for b in tabs.get_children():
		Hud._style_btn(b,Hud.C_BLUE if b.get_index()==index else Hud.C_CARD)
	var d: Dictionary = m.record
	match index:
		-1: competition()
		0: profile(d)
		1: medals(d)
		2:
			for i in Grados.RANKS.size():
				var h := row()
				var badge := Grados.Divisa.new()
				badge.rank = i
				badge.custom_minimum_size = Vector2(54,85)
				h.add_child(badge)
				h.add_child(Hud.lbl(tr(Grados.rank_name(i))+"  ·  "+str(Grados.RANKS[i][1]),26,Hud.C_YELLOW if i==d.rank else Color.WHITE))
		3:
			line(tr("Desde %s") % d.since)
			for r in d.recent:
				line("%s   ·   %s   ·   %s   %d/3" % [r[3],tr("MISIÓN %d")%r[0],tr("Victoria" if r[1] else "Derrota"),r[2]],23)
		4:
			button("Campeonato mundial",open.bind(-1))
			for a in d.archive:
				line("%s   ·   %d" % [week_title(a[0]),a[1]],28,Hud.C_YELLOW)
				if a[2]!="":
					line(tr("Último puesto provisional")+"  "+a[2])
			line("Práctica local",32,Hud.C_CYAN)
			for key in d.practice:
				line("%s    ·    %d" % [week_title(int(key.get_slice("-",1))),d.practice[key]],26)
		5: cloud()
		-2: breakdown()
	body.modulate.a = 0.4
	create_tween().tween_property(body,"modulate:a",1.0,0.16)

func row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation",18)
	body.add_child(h)
	return h

func week_title(w: int) -> String:
	return tr("Semana del %s") % Time.get_date_string_from_unix_time(w*W.PERIOD-W.OFFSET)

func competition() -> void:
	var scene := W.room(week)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",Hud.flat(Hud.C_CARD,28,Hud.NAVY,4))
	body.add_child(card)
	var h := HBoxContainer.new()
	card.add_child(h)
	var pic := picture(158)
	pic.custom_minimum_size.x = 170
	pic.texture = thumb.texture
	h.add_child(pic)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(details)
	for title in [Scenery.NAMES[scene],BOSS[scene]]:
		var label := Hud.lbl(title,29,Hud.C_YELLOW if title==Scenery.NAMES[scene] else Color.WHITE,5)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(label)
	clock = Hud.lbl("",36,Hud.C_CYAN,5)
	details.add_child(clock)
	refresh()
	line("Misma misión y mismo pelotón para todos. Cuenta tu mejor intento de la semana.")
	line(tr("Pesadilla")+"   ·   "+tr("15 soldados prestados · Taller 4"),26,Hud.C_LIME)
	line("Vence al jefe en 5 min. Gana el más rápido. En caso de empate cuentan los supervivientes.",24)
	line("En las derrotas cuenta primero la distancia y después el daño al jefe.",22)
	line("Google Play Games recibiría tu puntuación y la asociaría a tu perfil público.",22)
	var online: bool = m.games.ready_for_week()
	play_button = button("Participar y jugar",m.games.attempt.bind("play"),online and W.remaining(W.now())>420)
	if not online:
		line("Google Play Games sin configurar",24,Hud.C_PINK)
	button("Practicar sin enviar puntuación",practice)
	line(tr("Práctica local")+"   ·   "+str(m.record.practice.get("%d-%d"%[W.VERSION,week],"—")),28,Hud.C_YELLOW)
	line(tr("Mejor marca oficial")+"   "+(str(m.games.best()) if m.games.best()>0 else "—"))
	if m.games.week==week and m.games.rank!="":
		line(tr("Último puesto provisional")+"  "+m.games.rank)
	var boards := row()
	for key in ["position","board"]:
		var b := Hud.btn("Mi posición" if key=="position" else "Clasificación mundial",Hud.C_BLUE,23)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 80
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not online
		b.pressed.connect(m.games.attempt.bind(key))
		boards.add_child(b)

func practice() -> void:
	if week != W.period(W.now()):
		refresh()
		return
	hide()
	m.hud.load_screen(func():
		if week == W.period(W.now()):
			m.weekly.begin(m,W.now())
		else:
			refresh()
			open(-1))

func show_result() -> void:
	open(-2)

func breakdown() -> void:
	var r: Dictionary = m.weekly.result
	line("Campeonato mundial" if r.official else "Práctica local",32,Hud.C_CYAN)
	line("Victoria" if r.win else "Derrota",46,Hud.C_YELLOW)
	line("%d" % r.score,58)
	line("%.2f s   ·   %s   %d" % [r.ticks/30.0,tr("Supervivientes"),r.alive])
	line("%s  %.1f %%    ·    %s  %.1f %%" % [tr("Marcha"),100.0*r.route/999,tr("Jefe"),r.damage/10.0])
	if r.official:
		if m.games.best():
			line(tr("Mejor marca oficial")+"  "+str(m.games.best())+"  (+%d)"%maxi(m.games.best()-r.before,0))
			if m.games.rank!="":
				line(tr("Último puesto provisional")+"  "+m.games.rank)
		if r.score>m.games.best():
			line("Pendiente" if m.games.request!="" else "Solo local")
	elif r.valid:
		line("%s   %d    (+%d)" % [tr("Práctica local"),r.best,r.best-r.before],32,Hud.C_LIME)
	else:
		line("Cambio de semana o de reloj. Intento sin registrar.")
	button("Practicar sin enviar puntuación",practice)
	button("Campeonato mundial",open.bind(-1))

func profile(d: Dictionary) -> void:
	var alias := LineEdit.new()
	alias.placeholder_text = tr("Nombre")
	alias.max_length = 22
	alias.text = d.alias
	alias.alignment = HORIZONTAL_ALIGNMENT_CENTER
	alias.add_theme_font_size_override("font_size",32)
	alias.text_changed.connect(func(value): d.alias = value)
	alias.focus_exited.connect(m._save)
	body.add_child(alias)
	var badge := Grados.Divisa.new()
	badge.rank = d.rank
	badge.custom_minimum_size.y = 125
	body.add_child(badge)
	line(Grados.rank_name(d.rank),34,Hud.C_YELLOW)
	line(m.hud._next_text(m.merits),25)
	for u in m.UNIFORMS:
		if u.key == m.uniform:
			line(tr("UNIFORME · %s") % tr(u.name))
	line(tr("Méritos")+"   ·   "+str(m.merits))
	line(tr("Desde %s") % d.since,24,Hud.C_CYAN)
	for key in ["missions","stars","wins","streak","boss","titan","sessions","box","identify","weeks"]:
		var title: String = {"wins":"Victorias","streak":"Racha","sessions":"Entrenamientos"}.get(key,"")
		if title.is_empty():
			title = S.TITLES[S.KEYS.find(key)]
		line(tr(title)+"    ·    "+str(d[key]),27)

func medals(d: Dictionary) -> void:
	line("%d / 40" % d.earned.size(),36,Hud.C_YELLOW)
	for i in S.KEYS.size():
		line(S.TITLES[i],29,Hud.C_CYAN)
		var h := row()
		for j in 5:
			var v := VBoxContainer.new()
			h.add_child(v)
			var cup := Cup.new()
			cup.tier = j
			cup.earned = d.earned.has(i*5+j)
			cup.custom_minimum_size = Vector2(94,94)
			v.add_child(cup)
			var goal: int = S.GOALS[i][j]
			v.add_child(Hud.lbl("%d/%d"%[mini(d[S.KEYS[i]],goal),goal],20))

var manual := ""

func cloud() -> void:
	var link = m.cloud
	var toggle := CheckButton.new()
	toggle.text = tr("Guardado automático")
	toggle.button_pressed = link.enabled()
	toggle.add_theme_font_size_override("font_size",27)
	toggle.custom_minimum_size.y = 80
	toggle.toggled.connect(link.set_enabled)
	body.add_child(toggle)
	if not link.available():
		line("Google Play Games sin configurar",27,Hud.C_PINK)
	elif link._blocked:
		line("Partidas distintas",27,Hud.C_PINK)
	if link.available() and link.pending():
		line("Pendiente")
	button("Guardar",preview.bind("save"),link.available())
	button("Restaurar",preview.bind("restore"),link.available())

func preview(op: String) -> void:
	if not m.cloud._operation.is_empty():
		return
	manual = op
	m.cloud.preview()

func cloud_result(event: String, raw: String) -> void:
	if not visible or page!=5:
		return
	open(5)
	if event!="preview":
		line("Guardado" if event=="saved" else ("Partidas distintas" if event=="conflict" else "Sin conexión"))
		return
	var local: String = m.cloud.Copy.pack()
	var remote: Dictionary = m.cloud.Copy.unpack(raw)
	if raw!="" and remote.is_empty():
		line("Partidas distintas")
		return
	for entry in [["Dispositivo",m.cloud.Copy.unpack(local)],["Nube",remote]]:
		var x: Dictionary = entry[1]
		if not x.is_empty():
			line(tr(entry[0])+" · "+Time.get_datetime_string_from_unix_time(x.date,true)+" UTC",24)
			line(tr("MISIÓN %d")%x.p.level_top+"  ·  "+tr("Méritos")+" "+str(x.p.merits))
	var op := manual
	button(tr("Confirmar")+" · "+tr("Guardar" if op=="save" else "Restaurar"),func():
		if local!=m.cloud.Copy.pack() or not m.cloud._operation.is_empty():
			open(5)
			return
		if op=="save":
			m.cloud.save_manual(raw)
		elif m.cloud.restore(raw):
			m.best_stars.clear()
			m._load()
			m.entreno._load()
			m.hud.set_difficulty(m.difficulty)
			m._on_menu()
			open(5)
			line("Guardado")
		else:
			line("Partidas distintas"),m.cloud.Copy.meaningful(m.cloud.Copy.unpack(local) if op=="save" else remote))
