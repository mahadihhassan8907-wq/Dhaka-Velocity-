extends Node
## Data-driven mission beat runner. Gameplay systems own objective completion; this
## director sequences dialogue, camera intent, objective hand-offs and consequences.
signal beat_started(mission_id: String, beat_index: int, beat: Dictionary)
signal dialogue_requested(speaker: String, line: String, subtitle_duration: float)
signal camera_intent_requested(intent: String, duration: float, focus: Node3D)
signal mission_finished(mission_id: String, success: bool)

var mission_id := ""
var beats: Array[Dictionary] = []
var beat_index := -1
var beat_elapsed := 0.0
var active := false
var awaiting_objective := false
var completed := false
var focus_target: Node3D


func begin(mission_key: String, authored_beats: Array[Dictionary], focus: Node3D = null) -> bool:
	if authored_beats.is_empty() or active:
		return false
	for beat in authored_beats:
		if not beat.has("kind") or not beat.has("duration"):
			return false
	mission_id = mission_key
	beats = authored_beats.duplicate(true)
	focus_target = focus
	beat_index = -1
	beat_elapsed = 0.0
	completed = false
	active = true
	_advance()
	return true


func tick(delta: float) -> void:
	if not active or awaiting_objective or beat_index < 0:
		return
	beat_elapsed += maxf(delta, 0.0)
	var beat := beats[beat_index]
	if beat_elapsed >= float(beat.get("duration", 0.0)):
		_advance()


func resolve_objective(success: bool) -> void:
	if not active or not awaiting_objective:
		return
	awaiting_objective = false
	if not success:
		active = false
		completed = true
		mission_finished.emit(mission_id, false)
		return
	_advance()


func force_finish(success: bool) -> void:
	if not active:
		return
	active = false
	awaiting_objective = false
	completed = true
	mission_finished.emit(mission_id, success)


func skip_dialogue() -> bool:
	if not active or beat_index < 0:
		return false
	var beat := beats[beat_index]
	if String(beat.get("kind", "")) != "dialogue":
		return false
	beat_elapsed = float(beat.get("duration", 0.0))
	return true


func _advance() -> void:
	beat_index += 1
	beat_elapsed = 0.0
	if beat_index >= beats.size():
		active = false
		completed = true
		mission_finished.emit(mission_id, true)
		return
	var beat := beats[beat_index]
	beat_started.emit(mission_id, beat_index, beat)
	match String(beat.get("kind", "")):
		"dialogue":
			dialogue_requested.emit(String(beat.get("speaker", "UNKNOWN")), String(beat.get("line", "")), float(beat.get("duration", 3.0)))
		"camera":
			camera_intent_requested.emit(String(beat.get("intent", "establishing")), float(beat.get("duration", 2.0)), focus_target)
		"objective":
			awaiting_objective = true
		"wait":
			pass
		_:
			push_warning("Unknown cinematic mission beat: " + String(beat.get("kind", "")))


func get_audit() -> Dictionary:
	return {"mission_id": mission_id, "active": active, "beat_index": beat_index, "beat_count": beats.size(), "awaiting_objective": awaiting_objective, "completed": completed}
