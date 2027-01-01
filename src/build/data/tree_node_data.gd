class_name TreeNodeData
extends Resource
## Un nœud de l'arbre de progression.

## Petit gain, gain marquant, ou règle changée contre un prix.
enum Kind { SMALL, NOTABLE, KEYSTONE }

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
## Couleur de sa dévotion.
@export var color: Color = Color.WHITE
@export var kind: Kind = Kind.SMALL
## Direction depuis le centre de l'arbre, en degrés : 0 à droite, 90 en bas.
@export_range(-180.0, 180.0) var angle: float = 0.0
## Anneau, à partir du centre : 1 pour les gains de base, le dernier pour les plus spécialisés.
@export_range(1, 5) var ring: int = 1
## Accessible directement depuis le centre.
@export var is_root: bool = false
## Passages vers d'autres nœuds, valables dans les deux sens. Les écrire d'un seul côté, celui du nœud le plus au bord.
@export var links: Array[TreeNodeData] = []
@export var modifiers: Array[StatModifier] = []
