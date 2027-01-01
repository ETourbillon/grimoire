class_name Foe
extends RefCounted
## Un monstre prévu dans une rencontre.

var data: EntityData
var elite: bool


func _init(entity_data: EntityData, is_elite: bool = false) -> void:
	data = entity_data
	elite = is_elite


func experience() -> int:
	return data.experience * (CombatEntity.ELITE_EXPERIENCE if elite else 1)


func label() -> String:
	return data.display_name + (" d'élite" if elite else "")
