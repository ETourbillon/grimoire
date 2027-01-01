class_name EncounterData
extends Resource
## Une rencontre de référence. `FightSettings` en tire des cartes plus grandes, plus peuplées ou plus encombrées.

@export var board_size: Vector2i = Vector2i(8, 8)
## Terrains du board, dans l'ordre où ils sont placés.
@export var terrain: Array[TerrainPatch] = []
@export var player: EntityData
## Ennemis des tests et des cartes sans run. Une carte plus grande y repioche.
@export var enemies: Array[EntityData] = []
## Distance minimale entre le joueur et un ennemi au départ.
@export var min_enemy_distance: int = 5
