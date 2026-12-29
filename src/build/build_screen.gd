class_name BuildScreen
extends CanvasLayer
## Choix de l'arme et des nœuds avant un combat. Travaille sur une copie, rendue par `confirmed`.

signal confirmed(build: CharacterBuild, monster_power: int)

const COLOR_MUTED: String = "#8f84a3"
const KIND_NAMES: Dictionary[TreeNodeData.Kind, String] = {
	TreeNodeData.Kind.SMALL: "Petit nœud",
	TreeNodeData.Kind.NOTABLE: "Notable",
	TreeNodeData.Kind.KEYSTONE: "Clé de voûte",
}

## Force des monstres, en pourcentage.
const POWER_MIN: int = 50
const POWER_MAX: int = 300
const POWER_STEP: int = 25

var _build: CharacterBuild
var _monster_power: int = 100
var _hero: EntityData
var _weapon_buttons: Array[Button] = []

@onready var _tree: TreeView = $Background/Tree
@onready var _points: Label = $Background/Detail/Points
@onready var _reset: Button = $Background/Detail/Reset
@onready var _node_name: Label = $Background/Detail/NodeName
@onready var _node_kind: Label = $Background/Detail/NodeKind
@onready var _node_text: Label = $Background/Detail/NodeText
@onready var _node_note: Label = $Background/Detail/NodeNote
@onready var _toggle: Button = $Background/Detail/Toggle
@onready var _weapons: HBoxContainer = $Background/Side/Weapons
@onready var _weapon_text: Label = $Background/Side/WeaponText
@onready var _stats: Label = $Background/Side/Stats
@onready var _grimoire: RichTextLabel = $Background/Side/Grimoire
@onready var _power: ProgressBar = $Background/Side/Power/Gauge
@onready var _power_text: Label = $Background/Side/Power/Gauge/Text
@onready var _power_less: Button = $Background/Side/Power/Less
@onready var _power_more: Button = $Background/Side/Power/More
@onready var _back: Button = $Background/Side/Actions/Back


func _ready() -> void:
	_tree.node_tapped.connect(_on_node_tapped)
	_tree.void_tapped.connect(func() -> void:
		_tree.selected = null
		_refresh())
	_toggle.pressed.connect(func() -> void: _toggle_node(_tree.selected))
	_reset.pressed.connect(func() -> void:
		_build.nodes.clear()
		_refresh())
	_power.min_value = POWER_MIN - POWER_STEP
	_power.max_value = POWER_MAX
	_power_less.pressed.connect(_change_power.bind(-POWER_STEP))
	_power_more.pressed.connect(_change_power.bind(POWER_STEP))
	_back.pressed.connect(hide)
	$Background/Side/Actions/Fight.pressed.connect(func() -> void:
		hide()
		confirmed.emit(_build, _monster_power))


func open(build: CharacterBuild, hero: EntityData, can_go_back: bool, monster_power: int) -> void:
	_monster_power = monster_power
	_build = build.copy()
	_hero = hero
	_back.visible = can_go_back
	if _weapon_buttons.is_empty():
		_create_weapon_buttons()
	_refresh()
	show()


func _change_power(step: int) -> void:
	_monster_power = clampi(_monster_power + step, POWER_MIN, POWER_MAX)
	_refresh()


func _create_weapon_buttons() -> void:
	for weapon: WeaponData in _build.catalog.weapons:
		var button: Button = Button.new()
		button.text = weapon.display_name
		button.icon = weapon.wielder_sprite
		button.add_theme_constant_override("icon_max_width", 36)
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 88)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 20)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = TreeView.COLOR_TAKEN
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_color_override("font_pressed_color", Color.BLACK)
		button.pressed.connect(func() -> void:
			_build.weapon = weapon
			_refresh())
		_weapons.add_child(button)
		_weapon_buttons.append(button)


## Un premier toucher montre le nœud, un second le prend ou le rend, comme en combat.
func _on_node_tapped(node: TreeNodeData) -> void:
	if node == _tree.selected:
		_toggle_node(node)
		return
	_tree.selected = node
	_refresh()


func _toggle_node(node: TreeNodeData) -> void:
	if node in _build.nodes:
		_build.give_back(node)
	else:
		_build.take_route(node)
	_refresh()


func _refresh() -> void:
	for i: int in _weapon_buttons.size():
		_weapon_buttons[i].set_pressed_no_signal(_build.catalog.weapons[i] == _build.weapon)
	_power.value = _monster_power
	_power_text.text = "Monstres %d %%" % _monster_power
	_power_less.disabled = _monster_power == POWER_MIN
	_power_more.disabled = _monster_power == POWER_MAX
	_refresh_detail()
	_tree.show_build(_build)
	var left: int = _build.points_left()
	_points.text = "%d point%s à dépenser" % [left, "s" if left > 1 else ""]
	_reset.disabled = _build.nodes.is_empty()
	var hero: CombatEntity = CombatEntity.new(_hero, Vector2i.ZERO, true, _build)
	_weapon_text.text = "%d dégâts. %s\n%s" % [_build.weapon.power, _build.weapon.description,
		", ".join(hero.skills.map(func(skill: SkillData) -> String: return skill.display_name))]
	_stats.text = "PV %d    PA %d    PM %d\nFoi %d    Béatitude %d" % [hero.hp, hero.ap, hero.mp,
		hero.stat(StatModifier.FAITH, 0), hero.stat(StatModifier.BEATITUDE, 0)]
	var pages: PackedStringArray = []
	for affinity: AffinityData in _build.catalog.affinities:
		pages.append(_page(affinity, hero))
	_grimoire.text = "\n".join(pages)


func _refresh_detail() -> void:
	var node: TreeNodeData = _tree.selected
	_toggle.visible = node != null
	_tree.route = []
	if node == null:
		_node_name.text = "Ton arbre"
		_node_kind.text = ""
		_node_text.text = "Pars du centre. Plus tu t'en éloignes, plus tu te spécialises."
		_node_note.text = "Touche un nœud pour le lire. Pince ou fais glisser pour explorer."
		return
	var route: Array[TreeNodeData] = _build.route_to(node)
	var affordable: bool = route.size() <= _build.points_left()
	if affordable:
		_tree.route = route
	_node_name.text = node.display_name
	_node_kind.text = KIND_NAMES[node.kind]
	_node_text.text = node.description
	_node_note.text = "" if _build.is_useful(node) else "Sans effet avec cette arme."
	_toggle.disabled = not affordable
	if node in _build.nodes:
		_toggle.text = "Rendre"
	else:
		_toggle.text = "Prendre (%d point%s)" % [route.size(), "s" if route.size() > 1 else ""]


## Une page se lit à mesure qu'on investit : rien, puis un indice, puis l'effet.
func _page(affinity: AffinityData, hero: CombatEntity) -> String:
	if affinity in hero.affinities:
		return "[color=#%s]%s %d[/color]. %s" % [affinity.color.lightened(0.2).to_html(false),
			affinity.display_name, affinity.power(hero.modifiers), affinity.description]
	for other: AffinityData in hero.affinities:
		if affinity in other.replaces:
			return "[color=%s]%s, fondu dans : %s.[/color]" % [COLOR_MUTED, affinity.display_name, other.display_name]
	if affinity.needs.keys().all(func(stat: StringName) -> bool: return hero.stat(stat, 0) * 2 >= affinity.needs[stat]):
		return "[i]%s[/i]" % affinity.hint
	return "[color=%s]Une page illisible.[/color]" % COLOR_MUTED
