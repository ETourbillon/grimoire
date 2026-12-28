class_name AffinityData
extends Resource
## Un élément éveillé par une dévotion, ou par plusieurs. Il transforme toutes les attaques de son porteur.

@export var display_name: String = ""
## Ce que le grimoire laisse lire avant l'éveil.
@export_multiline var hint: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## Points nécessaires dans chaque dévotion. Leur somme fixe la puissance.
@export var needs: Dictionary[StringName, int] = {}
@export var power_per_point: float = 0.5
## Affinités qui se fondent dans celle-ci quand elle s'éveille.
@export var replaces: Array[AffinityData] = []
## État posé par chaque coup, à raison d'une charge par point de puissance.
@export var status: StatusData
## Rayon de l'explosion autour de chaque cible touchée. 0 : aucune. Elle n'épargne pas le lanceur.
@export var blast_radius: int = 0
## Rayon de l'aura : qui y finit `aura_delay` tours de suite reçoit `status`. 0 : aucune.
@export var aura_radius: int = 0
@export var aura_delay: int = 2


func is_awakened(modifiers: Array[StatModifier]) -> bool:
	return needs.keys().all(func(stat: StringName) -> bool:
		return StatModifier.resolve(0, stat, modifiers, []) >= needs[stat])


func power(modifiers: Array[StatModifier]) -> int:
	var points: float = 0.0
	for stat: StringName in needs:
		points += StatModifier.resolve(0, stat, modifiers, [])
	return ceili(points * power_per_point)


## Affinités actives pour ces modificateurs, sans celles qui se fondent dans une autre.
static func awakened(candidates: Array[AffinityData], modifiers: Array[StatModifier]) -> Array[AffinityData]:
	var active: Array[AffinityData] = candidates.filter(func(affinity: AffinityData) -> bool:
		return affinity.is_awakened(modifiers))
	return active.filter(func(affinity: AffinityData) -> bool:
		return not active.any(func(other: AffinityData) -> bool: return affinity in other.replaces))
