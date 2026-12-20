extends RefCounted
## DCSS owns .cs files. A turn in the field journal alone is not a save.
## All writes to the game itself run at the core's next safe command prompt.
const QUIET_MS := 750
const SERIES_MS := 6000
const RETRY_MS := 1600
const MAX_HASH_BYTES := 16 * 1024 * 1024
var _committed := -1
var _observed := -1
var _quiet_until := 0
var _deadline := 0
var _retry_at := 0
var _after_save := false

func begin(turn:int) -> void:
	# DCSS already checkpoints the initial state of a new or restored game.
	_committed = turn
	_observed = turn
	_quiet_until = 0
	_deadline = 0
	_retry_at = 0
	_after_save = false

func due(turn:int, now:int, urgent:bool) -> bool:
	if _committed < 0 or turn <= _committed:
		return false
	if _observed != turn:
		_observed = turn
		_quiet_until = now + QUIET_MS
		_retry_at = 0
		if _deadline == 0:
			_deadline = now + SERIES_MS
	if now < _retry_at or (not urgent and now < mini(_quiet_until, _deadline)):
		return false
	_retry_at = now + RETRY_MS
	return true

func poll(game, urgent := false) -> void:
	if not OS.has_feature("android") or not game._in_game or game._is_dead or game._returning_to_lobby:
		return
	if game._input_mode != 1 or not game._journal.active() or int(game._p_state.hp) <= 0:
		return
	var turn := int(game._p_state.turn)
	if due(turn, Time.get_ticks_msec(), urgent):
		game._client.send_raw({"msg":"haoke_checkpoint", "turn":turn, "name":str(game._p_state.name)})

func received(game, id:String, turn:int) -> void:
	if not game._in_game or game._is_dead or game._returning_to_lobby or not game._journal.active():
		return
	if id != game._journal.run.name or turn != int(game._p_state.turn) or turn != int(game._journal.run.turn):
		return
	_committed = turn
	_deadline = 0
	_stamp(game)

func leaving() -> void:
	_after_save = true

func lobby(game) -> void:
	# The native "saved" notice precedes the final commit. Wait for the
	# startup menu, after the package has closed, to fingerprint it.
	if _after_save and game._journal.active():
		_stamp(game)
	begin(-1)

static func _digest(dir:String, id:String) -> String:
	if dir.is_empty() or id.is_empty() or id != id.get_file() or id.contains("\\"):
		return ""
	var path := dir.path_join(id + ".cs")
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var size := file.get_length()
	file.close()
	if size <= 0 or size > MAX_HASH_BYTES:
		return ""
	return FileAccess.get_sha256(path)

static func _stamp(game) -> void:
	var run:Dictionary = game._journal.run
	var digest := _digest(str(game._client.save_dir), str(run.name))
	if digest.is_empty():
		return
	run["checkpoint_sha256"] = digest
	run["checkpoint_turn"] = int(run.turn)
	game._journal.flush()

static func verified(dir:String, id:String, run:Dictionary) -> bool:
	var stamp = run.get("checkpoint_sha256")
	return stamp is String and stamp.length() == 64 and run.get("name") == id \
		and run.get("checkpoint_turn") == run.get("turn") and stamp == _digest(dir, id)
