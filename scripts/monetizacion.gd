class_name Monetizacion
extends Node
## Anuncios con recompensa y compra de botones (6 dic, Pablo: «metemos ya publicidad para
## desbloquear armas, soldados y posibilidad de comprar monedas»).
##
## Anuncios: plugin propio CrazyAnuncios (android_plugins/anuncios, AdMob + consentimiento UMP).
## Compras: plugin oficial GodotGooglePlayBilling 3.3.0 (addons/GodotGooglePlayBilling).
## Los dos solo existen en el APK/AAB compilado con Gradle. Sin ellos (ordenador, pruebas o un APK
## sin plugins) y con monetizacion/simular = true, se simulan: un «anuncio de prueba» de 3 s y una
## «compra de prueba» que no cobra nada, para poder probar el flujo entero.
##
## Ajustes del proyecto (project.godot, sección [monetizacion]):
##   admob_app_id       ID de la app en AdMob (ca-app-pub-XXXX~YYYY). Vacío = el de prueba de Google
##   admob_rewarded_id  bloque de anuncios con recompensa (ca-app-pub-XXXX/ZZZZ). Vacío = el de prueba
##   simular            true mientras no estén los plugins de verdad (poner false al publicar)
## Los paquetes de botones se dan de alta en Play Console con los mismos ID que PACKS.

signal coins_granted(amount: int, why: String)   # why: "compra" o "anuncio:<etiqueta>"
signal ad_rewarded(tag: String)                    # el anuncio se vio entero: dar el premio
signal notice(text: String)                        # aviso corto para el jugador
signal changed                                     # precios o disponibilidad nuevos: repintar

const TEST_REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"   # anuncio con recompensa de prueba de Google
const TEST_INTER_ID := "ca-app-pub-3940256099942544/1033173712"      # intersticial de prueba de Google
## Anuncios normales (6 dic, Pablo: «también hay que meter publicidad»): uno a pantalla completa cada
## INTER_EVERY misiones terminadas, solo al salir de la pantalla de resultado (nunca en partida), no en
## las primeras INTER_FROM misiones, no si se acaba de ver uno con premio y nunca tras cualquier compra.
const INTER_EVERY := 3
const INTER_FROM := 3
const INTER_GAP_MS := 120000
const ADS_PER_DAY := 12        # tope de anuncios con premio al día (excepto entrenamientos)
const AD_COINS := 150          # «botones gratis» de la pestaña BOTONES
const AD_SOLDIERS := 10        # reintentar con más soldados
## Paquetes de botones (consumibles de Play). price: el que se enseña hasta que Play diga el suyo.
const PACKS := [
	{"id": "botones_1500", "coins": 1500, "price": "0,99 €", "name": "PUÑADO DE BOTONES", "extra": ""},
	{"id": "botones_4000", "coins": 4000, "price": "1,99 €", "name": "SACO DE BOTONES", "extra": "+33 % más botones por euro"},
	{"id": "botones_11000", "coins": 11000, "price": "4,99 €", "name": "COFRE DE BOTONES", "extra": "+47 % más botones por euro"},
	{"id": "botones_25000", "coins": 25000, "price": "9,99 €", "name": "ARCÓN DEL GENERAL", "extra": "+67 % más botones por euro"},
]
const STATE_PATH := "user://monetizacion.cfg"

var simulate: bool = true
var skip_save: bool = false
var _ads = null        # singleton CrazyAnuncios (JNISingleton) o null
var _billing = null    # BillingClient o null
var _billing_ok: bool = false
var _prices: Dictionary = {}       # id -> precio de Play ya formateado («0,99 €»)
var _granted: Array = []           # compras ya entregadas (purchase_token), para no darlas dos veces
var _ad_day: String = ""
var _ad_count: int = 0
var _ad_tag: String = ""           # recompensa del anuncio en pantalla
var _ad_earned: bool = false
var _ad_busy: bool = false
var _fake: CanvasLayer = null
var no_ads: bool = false          # cualquier compra quita los anuncios normales para siempre
var _missions: int = 0            # misiones terminadas (para los intersticiales)
var _last_ad_ms: int = -INTER_GAP_MS
var _inter_done: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	simulate = bool(ProjectSettings.get_setting("monetizacion/simular", true))
	_load_state()
	if Engine.has_singleton("CrazyAnuncios"):
		_ads = Engine.get_singleton("CrazyAnuncios")
		_ads.connect("listo", func() -> void: _emit_changed.call_deferred())
		_ads.connect("fallo_carga", func(msg: String) -> void: print("Anuncios: no carga (", msg, ")"))
		_ads.connect("recompensa", func(_t: String, _n: int) -> void: _ad_earned = true)
		_ads.connect("cerrado", func() -> void: _ad_closed.call_deferred())
		_ads.connect("fallo_mostrar", func(msg: String) -> void: _ad_failed.call_deferred(msg))
		_ads.connect("inter_cerrado", func() -> void: _inter_closed.call_deferred())
		var unit: String = str(ProjectSettings.get_setting("monetizacion/admob_rewarded_id", ""))
		_ads.iniciar(unit if unit != "" else TEST_REWARDED_ID, unit == "")
		var iu: String = str(ProjectSettings.get_setting("monetizacion/admob_interstitial_id", ""))
		_ads.iniciar_intersticial(iu if iu != "" else TEST_INTER_ID)
	if Engine.has_singleton("GodotGooglePlayBilling"):
		var bc_script = load("res://addons/GodotGooglePlayBilling/BillingClient.gd")
		if bc_script:
			_billing = bc_script.new()
			add_child(_billing)
			_billing.connected.connect(_on_billing_connected)
			_billing.disconnected.connect(func() -> void: _billing_ok = false)
			_billing.connect_error.connect(func(code: int, msg: String) -> void:
				_billing_ok = false
				print("Compras: sin conexión con Play (", code, " ", msg, ")"))
			_billing.query_product_details_response.connect(_on_details)
			_billing.query_purchases_response.connect(_on_purchases)
			_billing.on_purchase_updated.connect(_on_purchase_updated)
			_billing.consume_purchase_response.connect(_on_consumed)
			_billing.start_connection()


func _emit_changed() -> void:
	changed.emit()


# ------------------------------------------------------------ anuncios

## Quedan anuncios con premio hoy
func ads_left() -> int:
	_roll_day()
	return maxi(ADS_PER_DAY - _ad_count, 0)


func _training_ad(tag: String) -> bool:
	return tag.begins_with("entreno:") or tag.begins_with("continuar_entreno:")


func ads_available(tag: String = "") -> bool:
	return (_ads != null or simulate) and (_training_ad(tag) or ads_left() > 0)


## Enseña un anuncio con recompensa; si se ve entero, emite ad_rewarded(tag)
func show_ad(tag: String) -> void:
	if _ad_busy:
		return
	if not _training_ad(tag) and ads_left() <= 0:
		notice.emit("Ya has visto todos los anuncios de hoy. ¡Mañana más!")
		return
	_ad_tag = tag
	_ad_earned = false
	if _ads != null:
		if not bool(_ads.esta_listo()):
			_ads.cargar()
			notice.emit("El anuncio aún se está cargando. Prueba en unos segundos.")
			return
		_ad_busy = true
		if not bool(_ads.mostrar()):
			_ad_busy = false
			notice.emit("El anuncio aún se está cargando. Prueba en unos segundos.")
	elif simulate:
		_ad_busy = true
		_show_fake_ad()
	else:
		notice.emit("Los anuncios no están disponibles.")


func _ad_closed() -> void:
	if not _ad_busy:
		return
	_ad_busy = false
	if not _ad_earned:
		notice.emit("Hay que ver el anuncio entero para llevarse el premio.")
		return
	if not _training_ad(_ad_tag):
		_roll_day()
		_ad_count += 1
	_last_ad_ms = Time.get_ticks_msec()
	_save_state()
	ad_rewarded.emit(_ad_tag)
	changed.emit()


func _ad_failed(msg: String) -> void:
	_ad_busy = false
	print("Anuncios: no se pudo enseñar (", msg, ")")
	notice.emit("No se ha podido cargar el anuncio. Prueba en un rato.")


## Se ha terminado una misión: cuenta para el próximo anuncio normal
func mission_done() -> void:
	_missions += 1
	_save_state()


## Toca anuncio normal al salir de esta pantalla de resultado
func interstitial_due() -> bool:
	if no_ads or _ad_busy or (_ads == null and not simulate):
		return false
	if _missions < INTER_FROM or _missions % INTER_EVERY != 0:
		return false
	return Time.get_ticks_msec() - _last_ad_ms >= INTER_GAP_MS


## Enseña un anuncio normal si toca y después llama a done (si no toca o no hay, enseguida)
func interstitial_then(done: Callable) -> void:
	if not interstitial_due():
		done.call()
		return
	_inter_done = done
	if _ads != null:
		if bool(_ads.intersticial_listo()) and bool(_ads.mostrar_intersticial()):
			_ad_busy = true
			return
		_inter_closed()
	else:
		_ad_busy = true
		_show_fake_ad(false)


func _inter_closed() -> void:
	_ad_busy = false
	_last_ad_ms = Time.get_ticks_msec()
	var d: Callable = _inter_done
	_inter_done = Callable()
	if d.is_valid():
		d.call()


## Anuncio simulado: pantalla oscura con una cuenta atrás de 3 s
func _show_fake_ad(rewarded: bool = true) -> void:
	_fake = CanvasLayer.new()
	_fake.layer = 90
	_fake.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_fake)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.1, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_fake.add_child(bg)
	var title: String = "ANUNCIO DE PRUEBA" if rewarded else "ANUNCIO NORMAL\nDE PRUEBA"
	var l := Hud.lbl(title + "\n3", Hud.F_H1, Hud.C_YELLOW, 12)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bg.add_child(l)
	var tw := create_tween()
	for i in [2, 1]:
		tw.tween_interval(1.0)
		tw.tween_callback(func() -> void: l.text = title + "\n%d" % i)
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void:
		_fake.queue_free()
		_fake = null
		if not rewarded:
			_inter_closed()
			return
		_ad_earned = true
		_ad_closed())


## Opciones de privacidad de los anuncios (la UE obliga a ofrecerlas si el formulario lo pide)
func privacy_required() -> bool:
	return _ads != null and bool(_ads.pide_privacidad())


func open_privacy() -> void:
	if _ads != null:
		_ads.privacidad()


func _roll_day() -> void:
	var d: Dictionary = Time.get_date_dict_from_system()
	var today: String = "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
	if today != _ad_day:
		_ad_day = today
		_ad_count = 0


# ------------------------------------------------------------ compras

## Precio que se enseña de un paquete (el de Play si ya ha contestado)
func price_of(id: String) -> String:
	if _prices.has(id):
		return String(_prices[id])
	for p in PACKS:
		if String(p["id"]) == id:
			return String(p["price"])
	return ""


func can_buy() -> bool:
	return _billing_ok or simulate


func buy(id: String) -> void:
	if _billing != null and _billing_ok:
		var r: Dictionary = _billing.purchase(id)
		var code: int = int(r.get("response_code", 0))
		if code != 0:
			print("Compras: no arranca la compra de ", id, " (", code, " ", r.get("debug_message", ""), ")")
			notice.emit("No se puede comprar ahora mismo. Prueba en un rato.")
	elif simulate:
		# compra de prueba: no cobra nada
		_grant_pack(id, 1, "")
		notice.emit("Compra de prueba: no se ha cobrado nada.")
	else:
		notice.emit("La tienda de Google Play no responde. Prueba en un rato.")


func _on_billing_connected() -> void:
	_billing_ok = true
	var ids := PackedStringArray()
	for p in PACKS:
		ids.append(String(p["id"]))
	_billing.query_product_details(ids, 0)   # BillingClient.ProductType.INAPP
	# compras pagadas que no se llegaron a entregar (cierre a medias, pago pendiente que ya entró)
	_billing.query_purchases(0)
	changed.emit()


func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != 0:
		print("Compras: sin precios (", r.get("debug_message", ""), ")")
		return
	for d in r.get("product_details", []):
		var offers = d.get("one_time_purchase_offer_details_list", null)
		if offers is Array and offers.size() > 0:
			_prices[String(d.get("product_id", ""))] = String(offers[0].get("formatted_price", ""))
	changed.emit()


func _on_purchases(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) == 0:
		for p in r.get("purchases", []):
			_handle_purchase(p)


func _on_purchase_updated(r: Dictionary) -> void:
	var code: int = int(r.get("response_code", -1))
	if code == 0:
		for p in r.get("purchases", []):
			_handle_purchase(p)
	elif code == 1:
		notice.emit("Compra cancelada.")
	elif code == 7:
		# ya «tenía» el paquete: una compra anterior sin consumir; se entrega y se consume
		_billing.query_purchases(0)
	else:
		notice.emit("La compra no se ha completado.")


func _handle_purchase(p: Dictionary) -> void:
	var token: String = String(p.get("purchase_token", ""))
	var st: int = int(p.get("purchase_state", 0))
	if st == 2:
		notice.emit("Pago pendiente: los botones llegarán cuando se confirme.")
		return
	if st != 1 or token == "":
		return
	if not _granted.has(token):
		var qty: int = maxi(int(p.get("quantity", 1)), 1)
		for id in p.get("product_ids", []):
			_grant_pack(String(id), qty, token)
	# consumir el paquete deja volver a comprarlo
	_billing.consume_purchase(token)


func _on_consumed(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != 0:
		print("Compras: no se pudo consumir (", r.get("debug_message", ""), ")")


func _grant_pack(id: String, qty: int, token: String) -> void:
	for p in PACKS:
		if String(p["id"]) == id:
			if token != "":
				_granted.append(token)
				while _granted.size() > 100:
					_granted.pop_front()
				_save_state()
			# 6 dic: quien compra cualquier paquete deja de ver anuncios normales
			no_ads = true
			_save_state()
			coins_granted.emit(int(p["coins"]) * qty, "compra")
			return


# ------------------------------------------------------------ guardado propio

func _load_state() -> void:
	var cf := ConfigFile.new()
	if not skip_save and cf.load(STATE_PATH) == OK:
		_ad_day = String(cf.get_value("ads", "day", ""))
		_ad_count = int(cf.get_value("ads", "count", 0))
		no_ads = bool(cf.get_value("buy", "no_ads", false))
		_missions = int(cf.get_value("ads", "missions", 0))
		var g = cf.get_value("buy", "granted", [])
		if g is Array:
			_granted = g.duplicate()
	_roll_day()


func _save_state() -> void:
	if skip_save:
		return
	var cf := ConfigFile.new()
	cf.set_value("ads", "day", _ad_day)
	cf.set_value("ads", "count", _ad_count)
	cf.set_value("buy", "granted", _granted)
	cf.set_value("buy", "no_ads", no_ads)
	cf.set_value("ads", "missions", _missions)
	cf.save(STATE_PATH)
