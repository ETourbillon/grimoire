class_name BuildCatalog
extends Resource
## Tout ce qui peut faire évoluer le héros : l'arbre, les mutations et les affinités.

## Titre de chaque dévotion de l'arbre, dans le sens horaire depuis le haut.
@export var branches: Array[String] = []
@export var nodes: Array[TreeNodeData] = []
@export var mutations: Array[MutationData] = []
## Proposée quand il n'y a plus assez de mutations.
@export var fallback_mutation: MutationData
@export var affinities: Array[AffinityData] = []


## Voisins d'un nœud : un passage se parcourt dans les deux sens, mais n'est écrit que d'un côté.
func neighbors(node: TreeNodeData) -> Array[TreeNodeData]:
	return nodes.filter(func(other: TreeNodeData) -> bool: return other in node.links or node in other.links)


## Direction d'une dévotion, en degrés, comme `TreeNodeData.angle`.
func branch_angle(index: int) -> float:
	return -90.0 + 360.0 / branches.size() * index
