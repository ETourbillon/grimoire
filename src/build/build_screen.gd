class_name BuildScreen
extends CanvasLayer
## Ce que le héros est devenu, et l'arbre où dépenser ses points. S'ouvre à tout moment de la run.

## Un nœud est pris, ou le bras a changé de forme.
signal changed
signal closed

const COLOR_MUTED: String = "#8f84a3"
const COLOR_TITLE: String = "#c9a45c"
const KIND_NAMES: Dictionary[TreeNodeData.Kind, String] = {
	TreeNodeData.Kind.SMALL: "Petit nœud",
	TreeNodeData.Kind.NOTABLE: "Notable",
	TreeNodeData.Kind.KEYSTONE: "Clé de voûte",
}
const DEVOTIONS: Array[StringName] = [StatModifier.FAITH, StatModifier.REVELATION, StatModifier.SILENCE, StatModifier.BEATITUDE]

var _run: RunState

@onready var _tree: TreeView = $Background/Tree
@onready var _points: Label = $Background/Detail/Points
@onready var _node_name: Label = $Background/Detail/NodeName
@onready var _node_kind: Label = $Background/Detail/NodeKind
@onready var _node_text: Label = $Background/Detail/NodeText
@onready var _node_note: RichTextLabel = $Background/Detail/NodeNote
@onready var _take: Button = $Background/Detail/Take
@onready var _arm_name: Label = $Background/Side/ArmName
@onready var _arm: ArmView = $Background/Side/Arm
@onready var _figures: ArmFigures = $Background/Side/Figures
@onready var _forms: HBoxContainer = $Background/Side/Forms
@onready var _stats: Label = $Background/Side/Stats
@onready var _summary: RichTextLabel = $Background/Side/Summary


func _ready() -> void:
	_tree.node_tapped.connect(_on_node_tapped)
	_tree.void_tapped.connect(func() -> void:
		_tree.selected = null
		_refresh())
	_take.pressed.connect(func() -> void: _take_node(_tree.selected))
	$Background/Detail/Close.pressed.connect(func() -> void:
		hide()
		closed.emit())


func open(run: RunState) -> void:
	_run = run
	_tree.selected = null
	_refresh()
	show()


## Un premier toucher montre le nœud, un second le prend, comme en combat.
func _on_node_tapped(node: TreeNodeData) -> void:
	if node == _tree.selected:
		_take_node(node)
		return
	_tree.selected = node
	_refresh()


func _take_node(node: TreeNodeData) -> void:
	if _run.invest(node):
		changed.emit()
	_refresh()


func _hero(build: CharacterBuild) -> CombatEntity:
	return CombatEntity.new(_run.data.encounter.player, Vector2i.ZERO, true, build)


func _refresh() -> void:
	var build: CharacterBuild = _run.build
	var hero: CombatEntity = _hero(build)
	var next: CombatEntity = _refresh_detail(hero)
	_tree.show_build(build)
	_points.text = "%d point%s à dépenser" % [build.points_left(), "s" if build.points_left() > 1 else ""]
	_arm.arm = Arm.of_entity(hero)
	_arm_name.text = _arm.arm.title()
	_figures.show_change(_arm.arm, Arm.of_entity(next))
	_refresh_forms()
	_stats.text = "PV %d / %d    PA %d    PM %d" % [_run.hp, hero.max_hp(), hero.ap, hero.mp]
	_summary.text = _summary_text(build, hero)


## Affiche le nœud touché, et renvoie le héros tel qu'il serait une fois ce nœud pris.
func _refresh_detail(hero: CombatEntity) -> CombatEntity:
	var node: TreeNodeData = _tree.selected
	_take.visible = node != null and node not in _run.build.nodes
	_tree.route = []
	if node == null:
		_node_name.text = "L'arbre des dévotions"
		_node_kind.text = ""
		_node_text.text = "À 2 points, la foi éveille le feu, la révélation la foudre, le silence le froid et la béatitude l'eau. À 6, l'élément prend sa forme forte."
		_node_note.text = "[color=%s]Chaque niveau donne 1 point. Un nœud pris ne se rend pas. Touche un nœud pour le lire.[/color]" % COLOR_MUTED
		return hero
	_node_name.text = node.display_name
	_node_kind.text = KIND_NAMES[node.kind]
	_node_text.text = node.description
	if node in _run.build.nodes:
		_node_note.text = "[color=%s]Déjà pris.[/color]" % COLOR_MUTED
		return hero
	var route: Array[TreeNodeData] = _run.build.route_to(node)
	_tree.route = route
	var missing: int = route.size() - _run.build.points_left()
	_take.disabled = missing > 0
	if missing > 0:
		_take.text = "Il manque %d point%s" % [missing, "s" if missing > 1 else ""]
	else:
		_take.text = "Investir %d point%s" % [route.size(), "s" if route.size() > 1 else ""]
	var build: CharacterBuild = _run.build.copy()
	build.nodes.append_array(route)
	var next: CombatEntity = _hero(build)
	_node_note.text = _awakening_text(hero, next, route.size())
	return next


## Ce que le chemin vers le nœud touché éveille ou remplace.
func _awakening_text(hero: CombatEntity, next: CombatEntity, steps: int) -> String:
	var lines: PackedStringArray = []
	if steps > 1:
		lines.append("[color=%s]Chemin : %d nœuds.[/color]" % [COLOR_MUTED, steps])
	for affinity: AffinityData in next.affinities:
		if affinity not in hero.affinities:
			lines.append("Éveille %s : %s" % [_affinity_name(affinity), affinity.text(next.modifiers)])
	for affinity: AffinityData in hero.affinities:
		if affinity not in next.affinities:
			lines.append("%s disparaît dans le mélange." % _affinity_name(affinity))
	return "\n".join(lines)


func _affinity_name(affinity: AffinityData) -> String:
	return "[color=#%s]%s[/color]" % [affinity.color.lightened(0.2).to_html(false), affinity.display_name]


## Un bouton par forme apprise, dès qu'il y en a deux.
func _refresh_forms() -> void:
	for child: Node in _forms.get_children():
		child.free()
	var forms: Array[SkillData.Form] = _run.build.forms()
	_forms.visible = forms.size() > 1
	for form: SkillData.Form in forms:
		var button: Button = Button.new()
		button.text = Arm.FORM_NAMES[form]
		button.toggle_mode = true
		button.button_pressed = form == _run.build.form
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 56)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 20)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = TreeView.COLOR_TAKEN
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_color_override("font_pressed_color", Color.BLACK)
		button.pressed.connect(_choose_form.bind(form))
		_forms.add_child(button)


func _choose_form(form: SkillData.Form) -> void:
	_run.set_form(form)
	changed.emit()
	# Le bouton touché va disparaître : on le laisse finir.
	_refresh.call_deferred()


func _summary_text(build: CharacterBuild, hero: CombatEntity) -> String:
	var lines: PackedStringArray = ["[color=%s]Pouvoirs[/color]" % COLOR_TITLE]
	for affinity: AffinityData in hero.affinities:
		lines.append("%s : %s" % [_affinity_name(affinity), affinity.text(hero.modifiers)])
	if hero.affinities.is_empty():
		lines.append("[color=%s]Aucun pour l'instant.[/color]" % COLOR_MUTED)
	var devotions: PackedStringArray = []
	for i: int in DEVOTIONS.size():
		devotions.append("%s %d" % [build.catalog.branches[i].to_lower(), hero.stat(DEVOTIONS[i], 0)])
	lines.append("[color=%s]%s[/color]" % [COLOR_MUTED, ", ".join(devotions)])
	lines.append("[color=%s]Mutations[/color]" % COLOR_TITLE)
	for mutation: MutationData in build.mutations:
		lines.append("%s : %s" % [mutation.display_name, mutation.description.replace("\n", ", ")])
	if build.flesh > 0:
		lines.append("Chair des corps mangés : +%d puissance" % build.flesh)
	if build.mutations.is_empty():
		lines.append("[color=%s]Consomme un cadavre pour faire muter ton bras.[/color]" % COLOR_MUTED)
	return "\n".join(lines)
