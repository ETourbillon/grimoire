class_name Corpse
extends RefCounted
## Ce qu'une entité laisse en mourant. On marche dessus et on tire par-dessus.

## Index du mort dans `CombatState.entities`.
var entity: int
## Fins de tour avant de disparaître.
var turns: int


func _init(entity_index: int, turns_left: int) -> void:
	entity = entity_index
	turns = turns_left


func copy() -> Corpse:
	return Corpse.new(entity, turns)
