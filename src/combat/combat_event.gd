class_name CombatEvent
extends RefCounted
## Trace d'un changement d'état, pour l'affichage. Les entités y sont des index de CombatState.entities.

enum Kind { MOVE, PUSH, SKILL, DAMAGE, DEATH }

var kind: Kind
var entity: int
## Entité à l'origine de l'événement.
var source: int = -1
var amount: int = 0
## Cases parcourues, ou cases touchées pour une compétence.
var cells: Array[Vector2i] = []


func _init(event_kind: Kind, entity_index: int) -> void:
	kind = event_kind
	entity = entity_index
