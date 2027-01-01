class_name SkillData
extends Resource
## Le motif d'une attaque. Elle se vise toujours par un écart depuis son lanceur : une direction, ou la case visée pour TARGET.

enum Shape {
	LINE, ## Une ligne depuis le lanceur, dans la direction visée.
	AROUND, ## Toutes les cases autour du lanceur, sans direction.
	TARGET, ## Une case à portée, où qu'elle soit, puis la zone autour. Rien ne l'arrête en chemin.
}

## Étendue d'une attaque TARGET autour de la case visée. Une seule à la fois, sinon la zone s'étend en ligne.
enum Form {
	NONE,
	LINE, ## La case visée et celles de derrière.
	ARC, ## Un arc autour du lanceur, à la distance de la case visée.
	DISC, ## Tout autour de la case visée.
}

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var ap_cost: int = 2
@export var mp_cost: int = 0
@export var tags: Array[StringName] = []
@export var shape: Shape = Shape.LINE
@export var reach: int = 1
## Étendue de la zone d'une attaque TARGET : 1 pour la seule case visée.
@export var zone: int = 1
## Une attaque TARGET qui ne part qu'en ligne droite.
@export var straight: bool = false
## Une ligne perçante touche toutes les entités, sinon elle s'arrête à la première.
@export var piercing: bool = false
## Part de la puissance de l'arme infligée par chaque coup.
@export var power_ratio: float = 1.0
@export var hits: int = 1
## Les coups se partagent la puissance, et une grande zone l'affaiblit : la règle du bras du héros.
@export var shares_power: bool = false
## Nombre de cases de recul.
@export var push: int = 0
## Dégâts par case de recul empêchée, pour la cible et pour l'entité percutée.
@export var collision_damage: int = 0
@export var hits_own_side: bool = false
## Inflige tout de suite les brûlures des cibles et les retire. Chacune remplit la jauge du lanceur.
@export var consumes_burns: bool = false
## Points de jauge dépensés, pour les capacités d'une affinité.
@export var gauge_cost: int = 0
