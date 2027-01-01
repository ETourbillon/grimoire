class_name AffinityData
extends Resource
## Un élément éveillé par une dévotion, ou par plusieurs. Il transforme toutes les attaques de son porteur.

@export var display_name: String = ""
## `%d` y est remplacé par la puissance.
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## Points nécessaires dans chaque dévotion. Leur somme fixe la puissance.
@export var needs: Dictionary[StringName, int] = {}
@export var power_per_point: float = 0.5
## Affinités qui se fondent dans celle-ci quand elle s'éveille.
@export var replaces: Array[AffinityData] = []
## État posé par chaque coup, à raison d'une charge par point de puissance.
@export var status: StatusData
## Faux : seule l'aura pose l'état.
@export var status_on_hit: bool = true
## Rayon de l'explosion autour de chaque cible touchée. 0 : aucune.
@export var blast_radius: int = 0
@export var blast_spares_caster: bool = false
## Rayon de l'aura : qui y finit son tour reçoit `status`. 0 : aucune.
@export var aura_radius: int = 0
## Une cible touchée qui porte plus de brûlures que ce nombre les ajoute à l'explosion. 0 : jamais.
@export var detonates_above: int = 0
## Éclairs qui sautent de cible en cible. Chacun inflige la puissance, multipliée par le nombre de coups, 3 au plus.
@export var chain_jumps: int = 0
## Dégâts en plus, en pourcentage, sur une cible qui porte cet état.
@export var shatters: StatusData
@export var shatter_percent: int = 0
## PV rendus par une attaque qui touche.
@export var heal_base: int = 0
@export var heal_per_target: int = 0
@export var heal_max: int = 0
## Capacités offertes par l'affinité, et jauge qu'elles remplissent ou dépensent.
@export var skills: Array[SkillData] = []
@export var gauge_name: String = ""
@export var gauge_max: int = 0


func is_awakened(modifiers: Array[StatModifier]) -> bool:
	return needs.keys().all(func(stat: StringName) -> bool:
		return StatModifier.resolve(0, stat, modifiers, []) >= needs[stat])


## Vrai si ses attaques et son aura mettent le feu au terrain.
func is_fire() -> bool:
	return status != null and status.is_burn()


func power(modifiers: Array[StatModifier]) -> int:
	var points: float = 0.0
	for stat: StringName in needs:
		points += StatModifier.resolve(0, stat, modifiers, [])
	# Un tiers de 3 points vaut 1, malgré les arrondis.
	return ceili(points * power_per_point - 0.001)


func text(modifiers: Array[StatModifier]) -> String:
	return description.replace("%d", str(power(modifiers)))


## Affinités actives pour ces modificateurs, sans celles qui se fondent dans une autre.
static func awakened(candidates: Array[AffinityData], modifiers: Array[StatModifier]) -> Array[AffinityData]:
	var active: Array[AffinityData] = candidates.filter(func(affinity: AffinityData) -> bool:
		return affinity.is_awakened(modifiers))
	return active.filter(func(affinity: AffinityData) -> bool:
		return not active.any(func(other: AffinityData) -> bool: return affinity in other.replaces))
