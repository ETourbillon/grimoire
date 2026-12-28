class_name StatModifier
extends Resource
## Format unique des modificateurs, quelle que soit leur source (arbre, objet, pouvoir, terrain).

enum Kind { FLAT, PERCENT }

const DAMAGE_DEALT: StringName = &"damage_dealt"
const DAMAGE_TAKEN: StringName = &"damage_taken"
const MAX_HP: StringName = &"max_hp"
const MAX_AP: StringName = &"max_ap"
const MAX_MP: StringName = &"max_mp"
## Propriétés d'une compétence.
const AP_COST: StringName = &"ap_cost"
const MP_COST: StringName = &"mp_cost"
const REACH: StringName = &"reach"
const HITS: StringName = &"hits"
const PUSH: StringName = &"push"
const COLLISION_DAMAGE: StringName = &"collision_damage"
## Statistiques qui éveillent les affinités.
const INTELLIGENCE: StringName = &"intelligence"
const CHANCE: StringName = &"chance"

@export var stat: StringName = DAMAGE_DEALT
@export var kind: Kind = Kind.FLAT
@export var value: float = 0.0
## Le modificateur ne s'active que si l'action porte tous ces tags.
@export var required_tags: Array[StringName] = []


func scaled(factor: float) -> StatModifier:
	var result: StatModifier = StatModifier.new()
	result.stat = stat
	result.kind = kind
	result.value = value * factor
	result.required_tags = required_tags
	return result


## Additionne les bonus fixes, puis applique la somme des pourcentages. Jamais négatif.
static func resolve(base: float, target_stat: StringName, modifiers: Array[StatModifier], tags: Array[StringName]) -> float:
	var flat: float = 0.0
	var percent: float = 0.0
	for modifier: StatModifier in modifiers:
		if modifier.stat != target_stat:
			continue
		if not modifier.required_tags.all(func(tag: StringName) -> bool: return tag in tags):
			continue
		if modifier.kind == Kind.FLAT:
			flat += modifier.value
		else:
			percent += modifier.value
	return maxf(0.0, (base + flat) * (1.0 + percent / 100.0))
