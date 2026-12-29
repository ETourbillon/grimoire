class_name SkillData
extends Resource
## Le motif d'une attaque. Une compétence se vise par une direction, jamais par une case,
## pour rester valable quand son lanceur est déplacé.

enum Shape {
	LINE, ## Une ligne depuis le lanceur, dans la direction visée.
	AROUND, ## Toutes les cases autour du lanceur, sans direction.
}

## Familles de capacités, telles que l'arbre les nomme. Un nœud vise une famille, jamais une compétence.
const FAMILIES: Dictionary[StringName, String] = {
	&"melee": "Mêlée",
	&"thrust": "Allonge",
	&"multi_hit": "Rafale",
	&"impact": "Choc",
	&"shot": "Tir",
}

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var ap_cost: int = 2
@export var mp_cost: int = 0
@export var tags: Array[StringName] = []
@export var shape: Shape = Shape.LINE
@export var reach: int = 1
## Une ligne perçante touche toutes les entités, sinon elle s'arrête à la première.
@export var piercing: bool = false
## Part de la puissance de l'arme infligée par chaque coup.
@export var power_ratio: float = 1.0
@export var hits: int = 1
## Nombre de cases de recul.
@export var push: int = 0
## Dégâts par case de recul empêchée, pour la cible et pour l'entité percutée.
@export var collision_damage: int = 0
## Le lanceur court vers le joueur au moment de frapper, au lieu de se placer à l'avance.
@export var pursues: bool = false
@export var hits_own_side: bool = false
## Inflige tout de suite les brûlures des cibles et les retire. Chacune remplit la jauge du lanceur.
@export var consumes_burns: bool = false
## Points de jauge dépensés, pour les capacités d'une affinité.
@export var gauge_cost: int = 0


func family_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for tag: StringName in tags:
		if FAMILIES.has(tag):
			names.append(FAMILIES[tag])
	return names
