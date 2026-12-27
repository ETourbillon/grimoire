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
@export var color: Color = Color.WHITE
## Taille du pion à l'écran, en pixels.
@export var token_radius: float = 22.0
