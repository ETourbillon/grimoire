class_name CombatEvent
extends RefCounted
## Trace d'un changement d'état, pour l'affichage. Les entités y sont des index de CombatState.entities.

## IGNITE : l'entité prend feu. TERRAIN : des cases changent. TERRAIN_HIT : un obstacle est entamé.
## STEAM : un nuage se forme. SHARDS : un rocher éclate. REVEAL : une entité cachée se montre.
## CORPSE : un mort laisse un cadavre. CORPSE_GONE : il disparaît, ou `source` l'a détruit.
## CONSUME : le héros mange un cadavre. HEAL : l'entité regagne `amount` PV. BOLT : la foudre saute de la première case à la seconde.
## DEVOUR : l'entité le mange et regagne `amount` PV. RAISE : `source` en relève une nouvelle entité, sur la seconde case.
enum Kind { MOVE, PUSH, SKILL, DAMAGE, STATUS, BLAST, DEATH, IGNITE, TERRAIN, TERRAIN_HIT, STEAM, SHARDS, REVEAL,
	CORPSE, CORPSE_GONE, DEVOUR, RAISE, CONSUME, HEAL, BOLT }
## Origine d'un dégât.
enum Cause { HIT, COLLISION, STATUS, BLAST, SHARDS, THORNS, LIGHTNING }

var kind: Kind
## -1 pour ce qui n'arrive qu'au terrain.
var entity: int
## Entité à l'origine de l'événement.
var source: int = -1
## Dégâts infligés, PV rendus, charges posées, ou nombre de cibles touchées pour une compétence.
var amount: int = 0
var skill: SkillData = null
var status: StatusData = null
var cause: Cause = Cause.HIT
## Nouveau terrain des cases, ou null si elles sont dégagées.
var terrain: TerrainData = null
## Le joueur n'en voit rien : l'entité est restée cachée du début à la fin.
var hidden: bool = false
## Cases parcourues, ou cases touchées pour une compétence ou une explosion.
var cells: Array[Vector2i] = []


func _init(event_kind: Kind, entity_index: int) -> void:
	kind = event_kind
	entity = entity_index
