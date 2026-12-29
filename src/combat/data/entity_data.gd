class_name EntityData
extends Resource

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var max_hp: int = 10
@export var max_ap: int = 0
@export var max_mp: int = 3
@export var weapon: WeaponData
@export var skills: Array[SkillData] = []
@export var modifiers: Array[StatModifier] = []
## Distance au joueur que l'IA cherche à tenir.
@export var preferred_distance: int = 1
## Assez petite pour disparaître dans les herbes hautes.
@export var small: bool = false
@export var color: Color = Color.WHITE
## Visuel tourné vers la droite, les pieds au bas de l'image.
@export var sprite: Texture2D
## Hauteur du visuel sur le board, en pixels. Au-delà de 60, il masque la case de derrière.
@export var sprite_height: float = 60.0
