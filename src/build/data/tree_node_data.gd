class_name TreeNodeData
extends Resource
## Un nœud de l'arbre de progression.

@export var display_name: String = ""
@export_multiline var description: String = ""
## Place dans l'arbre, en colonne et rangée.
@export var place: Vector2i = Vector2i.ZERO
## Un seul de ces nœuds suffit pour atteindre celui-ci. Vide : accessible dès le départ.
@export var reached_from: Array[TreeNodeData] = []
@export var modifiers: Array[StatModifier] = []
