class_name TerrainData
extends Resource
## Ce qui occupe une case du board : herbes, rocher, eau, ronces, flammes, cendre.
## Chaque élément ne remplit que les propriétés dont il a besoin.

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## Dessiné sur la case, sauf pour ce qui la bloque.
@export var sprite: Texture2D
## Le visuel se dresse devant les pieds des entités, au lieu d'être à plat sous elles.
@export var stands: bool = false

## Réserve propre à chaque case : résistance d'un rocher, brûlures que l'eau absorbe, tours de vie des flammes.
@export var gauge: int = 0
## Écart au hasard autour de `gauge`, tiré à la création du board.
@export var gauge_spread: int = 0

@export_group("Obstacle")
## Personne n'y passe. Les attaques entament sa jauge, et il casse à 0.
@export var blocks: bool = false
## Dégâts des éclats, quand un coup contondant dépasse le double de la résistance restante. 0 : aucun éclat.
@export var shard_damage: int = 0
@export var shard_reach: int = 2

@export_group("Passage")
## Les petites entités y sont invisibles pour leurs adversaires.
@export var hides_small: bool = false
## Dégâts en y entrant de soi-même, puis en y étant poussé.
@export var entry_damage: int = 0
@export var push_damage: int = 0
## Un coup portant ce tag dégage la case.
@export var cut_by: StringName = &""
## Nombre de cases où celui qui sort d'ici laisse des traces.
@export var tracks: int = 0

@export_group("Feu et eau")
## Ce que la case devient quand le feu l'atteint. Vide : ininflammable.
@export var burns_into: TerrainData
## Charges de `entry_status` reçues en étant sur la case quand elle s'enflamme, ou en y entrant.
@export var entry_status: StatusData
@export var entry_charges: int = 0
## La case s'use d'un point de jauge par tour, puis devient ceci. Vide : elle ne s'use pas.
@export var fades_into: TerrainData
## Rayon du nuage de vapeur quand les brûlures épuisent la jauge. 0 : n'éteint rien.
@export var steam_radius: int = 0


func is_hazard() -> bool:
	return entry_damage > 0 or entry_charges > 0
