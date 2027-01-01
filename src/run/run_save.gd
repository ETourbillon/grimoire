class_name RunSave
extends RefCounted
## Garde la run entre deux parties. Un combat en cours reprend au choix de la rencontre.

const PATH: String = "user://run.json"


static func write(run: RunState) -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(run.to_dict()))


## La run sauvegardée, ou null s'il n'y en a pas de lisible.
static func read(data: RunData) -> RunState:
	if not FileAccess.file_exists(PATH):
		return null
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or not json.data is Dictionary:
		return null
	return RunState.from_dict(data, json.data)


static func erase() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
