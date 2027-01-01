class_name FightSettings
extends Resource
## Réglages d'un combat tiré au hasard. Par défaut, ceux pour lesquels la run est équilibrée.

const SIZE_MIN: int = 8
const SIZE_MAX: int = 16
const SIZE_STEP: int = 2
const PERCENT_STEP: int = 25
const ENEMIES_MIN: int = 25
const ENEMIES_MAX: int = 150
const TERRAIN_MIN: int = 0
const TERRAIN_MAX: int = 200
const POWER_MIN: int = 50
const POWER_MAX: int = 300

## Nombre de cases d'un côté du board.
@export_range(SIZE_MIN, SIZE_MAX, SIZE_STEP) var map_size: int = 8
## En pourcentage du groupe prévu par la run : à densité égale, une carte plus grande porte plus de monde.
@export_range(ENEMIES_MIN, ENEMIES_MAX, PERCENT_STEP) var enemy_density: int = 100
@export_range(TERRAIN_MIN, TERRAIN_MAX, PERCENT_STEP) var terrain_density: int = 100
## Force des monstres, en pourcentage.
@export_range(POWER_MIN, POWER_MAX, PERCENT_STEP) var monster_power: int = 100


func board_size() -> Vector2i:
	return Vector2i(map_size, map_size)


func enemy_count(encounter: EncounterData, group_size: int) -> int:
	return maxi(1, _scaled(group_size, enemy_density, encounter))


func patch_count(patch: TerrainPatch, encounter: EncounterData) -> int:
	return _scaled(patch.patches, terrain_density, encounter)


## Rapporte un nombre prévu pour le board de la rencontre à la surface de celui-ci.
func _scaled(count: int, density: int, encounter: EncounterData) -> int:
	var area: float = float(map_size * map_size) / (encounter.board_size.x * encounter.board_size.y)
	return roundi(count * area * density / 100.0)
