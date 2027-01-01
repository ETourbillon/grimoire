class_name EntityData
extends Resource

## Ce qu'un ennemi fait d'un cadavre à sa portée.
enum CorpseUse { NONE, DEVOUR, RAISE }

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var max_hp: int = 10
@export var max_ap: int = 0
@export var max_mp: int = 3
@export var weapon: WeaponData
@export var skills: Array[SkillData] = []
@export var modifiers: Array[StatModifier] = []
## Expérience gagnée quand son cadavre disparaît sans avoir servi.
@export var experience: int = 0
## Famille de mutations que donne son cadavre, parmi `MutationData.FAMILIES`.
@export var family: StringName = &""
## Assez petite pour disparaître dans les herbes hautes.
@export var small: bool = false
## Faux pour les sbires : ils ne laissent rien.
@export var leaves_corpse: bool = true
@export var corpse_use: CorpseUse = CorpseUse.NONE
## Distance à laquelle il peut s'en servir.
@export var corpse_reach: int = 1
## Part de ses PV rendue par un cadavre dévoré, en pourcentage.
@export var devour_heal: int = 50
## Ce qu'il relève.
@export var raises: EntityData
@export var color: Color = Color.WHITE
## Visuel tourné vers la droite, les pieds au bas de l'image.
@export var sprite: Texture2D
## Hauteur du visuel sur le board, en pixels. Au-delà de 60, il masque la case de derrière.
@export var sprite_height: float = 60.0
