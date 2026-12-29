class_name BuildCatalog
extends Resource
## Tout ce qu'un joueur peut assembler, et le nombre de points à dépenser.

@export var points: int = 8
@export var weapons: Array[WeaponData] = []
## Compétences disponibles avec toute arme, en attendant celles des autres pièces d'équipement.
@export var common_skills: Array[SkillData] = []
## Titre de chaque secteur de l'arbre, dans le sens horaire depuis le haut à gauche.
@export var branches: Array[String] = []
@export var nodes: Array[TreeNodeData] = []
@export var affinities: Array[AffinityData] = []


## Voisins d'un nœud : un passage se parcourt dans les deux sens, mais n'est écrit que d'un côté.
func neighbors(node: TreeNodeData) -> Array[TreeNodeData]:
	return nodes.filter(func(other: TreeNodeData) -> bool: return other in node.links or node in other.links)


## Direction du milieu d'un secteur, en degrés, comme `TreeNodeData.angle`.
func branch_angle(index: int) -> float:
	return -135.0 + 360.0 / branches.size() * index
