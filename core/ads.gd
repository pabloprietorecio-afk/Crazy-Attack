class_name Ads
extends RefCounted
## Toy Soldier Z conserva sus reglas de frecuencia en Monetizacion.
const BRIDGE := "res://core/ads_admob.gd"
const CONFIG := "res://data/ads.json"
var cfg := {}
var _bridge: RefCounted = null
var _started := false

## Hay plugin y estamos en Android (si no, nada de lo demás se carga).
static func available() -> bool:
	return OS.has_feature("android") and Engine.has_singleton("PoingGodotAdMob") and ResourceLoader.exists(BRIDGE)


func load_config() -> void:
	if not FileAccess.file_exists(CONFIG):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	if parsed is Dictionary:
		for k in (parsed as Dictionary):
			cfg[k] = parsed[k]


## ¿Ya se ha arrancado (y pedido el consentimiento)?
func started() -> bool:
	return _started


func start() -> void:
	if _started or not available():
		return
	_started = true
	load_config()
	var script: GDScript = load(BRIDGE)
	_bridge = script.new()
	_bridge.start(cfg)


func prepare(interstitial_due: bool) -> void:
	if _bridge != null:
		_bridge.call("prepare", interstitial_due)


func show(done: Callable) -> bool:
	return _bridge != null and bool(_bridge.call("show", done))


func reward_ready(kind: String) -> bool:
	return _bridge != null and bool(_bridge.call("reward_ready", kind))


func show_reward(kind: String, account: String, earned: Callable, finished: Callable) -> bool:
	return _bridge != null and bool(_bridge.call("show_reward", kind, account, earned, finished))


## Opciones de privacidad de los anuncios (Opciones → «Privacidad de los anuncios»): solo si hay plugin y Google
## dice que este jugador necesita poder cambiar su consentimiento (UE, Reino Unido, Suiza).
func privacy_required() -> bool:
	return _bridge != null and bool(_bridge.call("privacy_required"))


func show_privacy() -> void:
	if _bridge != null:
		_bridge.call("show_privacy")
