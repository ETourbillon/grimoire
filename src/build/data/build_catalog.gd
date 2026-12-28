class_name BuildCatalog
extends Resource
## Tout ce qu'un joueur peut assembler, et le nombre de points à dépenser.

@export var points: int = 7
@export var weapons: Array[WeaponData] = []
## Titre de chaque secteur de l'arbre, dans le sens horaire depuis le haut à gauche.
@export var branches: Array[String] = []
@export var nodes: Array[TreeNodeData] = []
@export var affinities: Array[AffinityData] = []


## Direction du milieu d'un secteur, en degrés, comme `TreeNodeData.angle`.
func branch_angle(index: int) -> float:
	return -135.0 + 360.0 / branches.size() * index
