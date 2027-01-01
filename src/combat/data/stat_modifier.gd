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
## Étendue de la zone touchée, selon la forme de l'attaque.
const ZONE: StringName = &"zone"
const PUSH: StringName = &"push"
const COLLISION_DAMAGE: StringName = &"collision_damage"
## Statistiques qui éveillent les affinités.
const FAITH: StringName = &"faith"
const BEATITUDE: StringName = &"beatitude"
const SILENCE: StringName = &"silence"
const REVELATION: StringName = &"revelation"
## PV rendus par chaque attaque qui touche.
const HEAL_ON_HIT: StringName = &"heal_on_hit"
## Part des dégâts de chaque coup, en pourcentage, ajoutée en charges de `status`.
const INFLICT: StringName = &"inflict"

@export var stat: StringName = DAMAGE_DEALT
@export var kind: Kind = Kind.FLAT
@export var value: float = 0.0
## Le modificateur ne s'active que si l'action porte tous ces tags.
@export var required_tags: Array[StringName] = []
## État posé, pour `INFLICT` seulement.
@export var status: StatusData


static func flat(target_stat: StringName, amount: float) -> StatModifier:
	var result: StatModifier = StatModifier.new()
	result.stat = target_stat
	result.value = amount
	return result


static func percent(target_stat: StringName, amount: float) -> StatModifier:
	var result: StatModifier = flat(target_stat, amount)
	result.kind = Kind.PERCENT
	return result


func scaled(factor: float) -> StatModifier:
	var result: StatModifier = StatModifier.new()
	result.stat = stat
	result.kind = kind
	result.value = value * factor
	result.required_tags = required_tags
	result.status = status
	return result


func applies_to(tags: Array[StringName]) -> bool:
	return required_tags.all(func(tag: StringName) -> bool: return tag in tags)


## Additionne les bonus fixes, puis applique la somme des pourcentages. Jamais négatif.
static func resolve(base: float, target_stat: StringName, modifiers: Array[StatModifier], tags: Array[StringName]) -> float:
	var flat: float = 0.0
	var percent: float = 0.0
	for modifier: StatModifier in modifiers:
		if modifier.stat != target_stat:
			continue
		if not modifier.applies_to(tags):
			continue
		if modifier.kind == Kind.FLAT:
			flat += modifier.value
		else:
			percent += modifier.value
	return maxf(0.0, (base + flat) * (1.0 + percent / 100.0))
