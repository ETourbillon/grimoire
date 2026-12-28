class_name TreeNodeData
extends Resource
## Un nœud de l'arbre de progression.

## Petit gain, gain marquant, ou règle changée contre un prix.
enum Kind { SMALL, NOTABLE, KEYSTONE }

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var kind: Kind = Kind.SMALL
## Direction depuis le centre de l'arbre, en degrés : 0 à droite, 90 en bas.
@export_range(-180.0, 180.0) var angle: float = 0.0
## Anneau, à partir du centre : 1 pour les gains de base, le dernier pour les plus spécialisés.
@export_range(1, 3) var ring: int = 1
## Un seul de ces nœuds suffit pour atteindre celui-ci. Vide : accessible depuis le centre.
@export var reached_from: Array[TreeNodeData] = []
@export var modifiers: Array[StatModifier] = []
