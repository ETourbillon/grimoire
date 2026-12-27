class_name EncounterData
extends Resource

@export var board_size: Vector2i = Vector2i(8, 8)
@export var obstacle_count: int = 7
@export var player: EntityData
@export var enemies: Array[EntityData] = []
## Distance minimale entre le joueur et un ennemi au départ.
@export var min_enemy_distance: int = 5
