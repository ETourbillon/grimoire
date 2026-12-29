class_name TerrainPatch
extends Resource
## Des groupes de cases voisines du même terrain, à placer sur le board.

@export var terrain: TerrainData
@export var patches: int = 1
@export var size: int = 1
## Écart au hasard autour de `size`, tiré pour chaque groupe.
@export var size_spread: int = 0
