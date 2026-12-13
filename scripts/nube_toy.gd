extends Node
const Copy = preload("res://scripts/copia_toy.gd")
## One owner for manual and automatic snapshots, even across scene changes.
## Only fingerprints and the retry flag are local. Never put them in Copy.pack().
signal result(event: String, value: String)
signal status_changed

const PATH := "user://toy_cloud.cfg"
const RETRY_SECONDS := 90.0
const TIMEOUT_SECONDS := 45.0
var _games: Object
var _state := ConfigFile.new()
var _timer: Timer
var _request := 0
var _operation := ""
var _sent := ""
var _preview_player := ""
var _open_after_sync := false
var _revision := 0
var _sending_revision := 0
var _blocked := false
var _preview_raw := ""
var _preview_base := ""
var bound := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_timeout)
	_state.load(PATH)
	if Engine.has_singleton("ToyGames"):
		_attach(Engine.get_singleton("ToyGames"))

func _attach(plugin: Object) -> void:
	_games = plugin
	_state.load(PATH)
	_games.connect("cloud_result", _receive)
	_games.connect("games_result", _login_result)
	_schedule(3.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _games:
		_schedule(1.0)

func _login_result(event: String, _value: String) -> void:
	if event == "ready":
		_schedule(1.0)

func available() -> bool:
	return _games != null

func enabled() -> bool:
	return _state.get_value("sync", "enabled", true)

func pending() -> bool:
	return _state.get_value("sync", "pending", false)

func set_enabled(active: bool) -> void:
	_state.set_value("sync", "enabled", active)
	_state.save(PATH)
	if active:
		queue_save()
	elif _operation.is_empty():
		_timer.stop()
	status_changed.emit()

func queue_save() -> void:
	if (not enabled() and _operation != "manual"):
		return
	_revision += 1
	_state.set_value("sync", "pending", true)
	_state.save(PATH)
	# Defer packing until end-of-battle rewards (including CTF merits) are on disk.
	_schedule(0.5)
	status_changed.emit()

func _schedule(delay: float) -> void:
	if _games and _operation.is_empty() and enabled() and pending() and not _blocked:
		_timer.start(delay)

func _timeout() -> void:
	if not _operation.is_empty():
		_finish("error")
	elif enabled() and pending() and not _blocked:
		_begin("auto_read")

func preview() -> void:
	if _operation.begins_with("auto"):
		_open_after_sync = true
	elif _operation.is_empty():
		_preview_player = ""
		_begin("preview")

func save_manual(expected: String) -> void:
	if not confirmed(expected) or not Copy.backup():
		result.emit("error", "")
		return
	_write("manual", _preview_player, expected)

func confirmed(raw: String) -> bool:
	return _operation.is_empty() and owns(_preview_player) and raw==_preview_raw and Copy.pack()==_preview_base

func restore(raw: String) -> bool:
	if not confirmed(raw) or not Copy.restore(raw):
		return false
	_timer.stop()
	_remember(_preview_player, raw, false)
	return true

func _write(operation: String, player: String, expected: String) -> void:
	_sent = Copy.pack()
	if not Copy.meaningful(Copy.unpack(_sent)):
		_operation = operation
		_finish("error")
		return
	_sending_revision = _revision
	_begin(operation, player, expected, _sent)

func _begin(operation: String, player := "", expected := "", replacement := "") -> void:
	_operation = operation
	_request += 1
	_timer.start(TIMEOUT_SECONDS)
	_games.snapshot(str(_request), operation == "preview", player, expected, replacement)

func _remember(player: String, raw: String, dirty: bool) -> void:
	_blocked = false
	_state.set_value("sync", "player", player.sha256_text())
	_state.set_value("sync", "base", raw.sha256_text())
	_state.set_value("sync", "pending", dirty)
	_state.save(PATH)
	status_changed.emit()

func _receive(request: String, event: String, player: String, raw: String) -> void:
	if request != str(_request) or _operation.is_empty():
		return
	if event == "error" or event == "conflict" or player.is_empty():
		_finish("conflict" if event == "conflict" else "error")
		return
	if not owns(player):
		_preview_player = ""
		_finish("conflict")
		return
	if _operation == "auto_read" and event == "preview":
		if not enabled():
			_finish("disabled")
			return
		var owner: String = _state.get_value("sync", "player", "")
		var base: String = _state.get_value("sync", "base", "")
		if not owner.is_empty() and owner != player.sha256_text():
			_finish("conflict")
		elif not raw.is_empty() and raw == Copy.pack() and not Copy.unpack(raw).is_empty():
			_remember(player, raw, false)
			_finish("saved")
		elif (raw.is_empty() and base.is_empty()) or raw.sha256_text() == base:
			_write("auto_write", player, raw)
		else:
			_finish("conflict")
	elif _operation == "preview" and event == "preview":
		_preview_player = player
		_preview_raw = raw
		_preview_base = Copy.pack()
		if not raw.is_empty() and raw == Copy.pack() and not Copy.unpack(raw).is_empty():
			_remember(player, raw, false)
		_finish("preview", raw)
	elif event == "saved" and _operation in ["manual", "auto_write"]:
		_remember(player, _sent, _revision != _sending_revision)
		_finish("saved", _sent)
	else:
		# The remote was modified between read and commit.
		_finish("conflict")

func _finish(event: String, value := "") -> void:
	var automatic := _operation.begins_with("auto")
	_operation = ""
	_sent = ""
	_timer.stop()
	if event == "conflict":
		_blocked = true
		_preview_player = ""
	if not automatic:
		result.emit(event, value)
	status_changed.emit()
	if _open_after_sync:
		_open_after_sync = false
		preview()
	else:
		_schedule(RETRY_SECONDS if event == "error" else 1.0)

func owns(player: String) -> bool:
	var owner: String = _state.get_value("sync","player","")
	return not player.is_empty() and (bound.is_empty() or bound==player.sha256_text()) and (owner.is_empty() or owner==player.sha256_text())
