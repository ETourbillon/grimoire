class_name CombatEvent
extends RefCounted
## Trace d'un changement d'état, pour l'affichage. Les entités y sont des index de CombatState.entities.

enum Kind { MOVE, PUSH, SKILL, DAMAGE, STATUS, BLAST, EXPOSURE, DEATH }
## Origine d'un dégât.
enum Cause { HIT, COLLISION, STATUS, BLAST }

var kind: Kind
var entity: int
## Entité à l'origine de l'événement.
var source: int = -1
## Dégâts infligés, charges posées, tours passés dans une aura, ou nombre de cibles touchées pour une compétence.
var amount: int = 0
var skill: SkillData = null
var status: StatusData = null
var cause: Cause = Cause.HIT
## Cases parcourues, ou cases touchées pour une compétence ou une explosion.
var cells: Array[Vector2i] = []


func _init(event_kind: Kind, entity_index: int) -> void:
	kind = event_kind
	entity = entity_index
