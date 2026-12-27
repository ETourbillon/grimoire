class_name BuildCatalog
extends Resource
## Tout ce qu'un joueur peut assembler, et le nombre de points à dépenser.

@export var points: int = 7
@export var weapons: Array[WeaponData] = []
## Titre de chaque colonne de l'arbre.
@export var branches: Array[String] = []
@export var nodes: Array[TreeNodeData] = []
@export var affinities: Array[AffinityData] = []
