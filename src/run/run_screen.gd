class_name RunScreen
extends CanvasLayer
## Entre deux combats : choix de la rencontre, choix de la mutation, et bilan de la run.

signal offer_chosen(index: int)
signal mutation_chosen(mutation: MutationData)
signal tree_asked
## `same` : rejouer la même run.
signal new_run_asked(same: bool)

const COLOR_MUTED: Color = Color("8f84a3")
const COLOR_CARD: Color = Color("241d2f")
const COLOR_CARD_EDGE: Color = Color("5b4d78")
const RULES: String = "Un monstre tué laisse un cadavre pendant 3 tours. Consomme-le à 3 cases ou moins, et ton bras prend sa forme. Laisse-le disparaître ou détruis-le, et tu gagnes son expérience pour l'arbre des dévotions. Un seul corps par combat. Les monstres n'annoncent rien : touche-les pour voir où ils peuvent frapper, et apprends ce qu'ils préfèrent."

var _run: RunState
## Recommencer efface la run en cours : il faut le demander deux fois.
var _restart_armed: bool = false

@onready var _title: Label = $Background/Box/Title
@onready var _text: Label = $Background/Box/Text
@onready var _cards: HBoxContainer = $Background/Box/Cards
@onready var _tree: Button = $Background/Box/Actions/Tree
@onready var _restart: Button = $Background/Box/Actions/Restart
@onready var _again: Button = $Background/Box/Actions/Again
@onready var _copy: Button = $Background/Box/Actions/Copy


func _ready() -> void:
	_tree.pressed.connect(tree_asked.emit)
	_restart.pressed.connect(_on_restart_pressed)
	_again.pressed.connect(func() -> void: new_run_asked.emit(true))
	_copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(report())
		_copy.text = "Bilan copié")


## Affiche ce que la run attend du joueur, ou disparaît pendant un combat.
func show_run(run: RunState) -> void:
	_run = run
	visible = run.phase != RunState.Phase.FIGHT
	if not visible:
		return
	_restart_armed = false
	for card: Node in _cards.get_children():
		card.queue_free()
	_tree.visible = run.phase == RunState.Phase.MAP
	var points: int = run.build.points_left()
	_tree.text = "Arbre et bras" if points == 0 else "Arbre : %d point%s à placer" % [points, "s" if points > 1 else ""]
	_restart.visible = run.phase == RunState.Phase.OVER or (run.phase == RunState.Phase.MAP and run.stage > 0)
	_restart.text = "Nouvelle run"
	_again.visible = run.phase == RunState.Phase.OVER
	_copy.visible = run.phase == RunState.Phase.OVER
	_copy.text = "Copier le bilan"
	match run.phase:
		RunState.Phase.MAP:
			_show_offers()
		RunState.Phase.MUTATION:
			_show_mutations()
		RunState.Phase.OVER:
			_show_summary()


func _show_offers() -> void:
	_title.text = "Combat %d sur %d : choisis ta proie" % [_run.stage + 1, _run.data.fights]
	_text.text = RULES if _run.stage == 0 else "Il te reste %d PV sur %d. Niveau %d, %d / %d d'expérience." % [
		_run.hp, _run.max_hp(), _run.build.level, _run.experience, _run.next_level_at()]
	for i: int in _run.offers.size():
		var box: VBoxContainer = _add_card(offer_chosen.emit.bind(i))
		var group: Array = _run.offers[i]
		var monsters: HBoxContainer = HBoxContainer.new()
		monsters.custom_minimum_size = Vector2(0, 120)
		monsters.alignment = BoxContainer.ALIGNMENT_CENTER
		monsters.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(monsters)
		for foe: Foe in group:
			monsters.add_child(_portrait(foe))
		_add_text(box, ", ".join(group.map(func(foe: Foe) -> String: return foe.label())), 24, Color.WHITE)
		var families: Array[String] = []
		for foe: Foe in group:
			var family: String = "[color=#%s]%s[/color]" % [MutationData.FAMILY_COLORS[foe.data.family].to_html(false), MutationData.FAMILIES[foe.data.family]]
			if family not in families:
				families.append(family)
		_add_text(box, "À consommer : " + ", ".join(families), 21, Color.WHITE)
		var worth: int = group.reduce(func(total: int, foe: Foe) -> int: return total + foe.experience(), 0)
		var elite: bool = group.any(func(foe: Foe) -> bool: return foe.elite)
		_add_text(box, "%d d'expérience si tu tues tout.%s" % [worth, " L'élite donne une mutation majeure." if elite else ""], 19, COLOR_MUTED)
		var grave: Array[EntityData] = []
		for foe: Foe in group:
			if foe.data.corpse_use != EntityData.CorpseUse.NONE and foe.data not in grave:
				grave.append(foe.data)
				_add_text(box, "%s : %s" % [foe.data.display_name, foe.data.description], 19, COLOR_MUTED)


func _portrait(foe: Foe) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.texture = foe.data.sprite
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2.ONE * (110 if foe.elite else 82)
	picture.size_flags_vertical = Control.SIZE_SHRINK_END
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _show_mutations() -> void:
	_title.text = "%s consommé : que devient ton bras ?" % _run.consumed.label()
	_text.text = "Son expérience est perdue. La nouvelle forme garde tout ce que ton bras a déjà appris."
	var hero: EntityData = _run.data.encounter.player
	var now: Arm = Arm.of(hero, _run.build)
	for mutation: MutationData in _run.options:
		var build: CharacterBuild = _run.build.copy()
		build.mutate(mutation)
		var next: Arm = Arm.of(hero, build)
		var box: VBoxContainer = _add_card(mutation_chosen.emit.bind(mutation))
		var view: ArmView = ArmView.new()
		view.custom_minimum_size = Vector2(0, 190)
		view.arm = next
		box.add_child(view)
		_add_text(box, mutation.display_name + (" (majeure)" if mutation.rank == MutationData.Rank.MAJOR else ""), 26, Color.WHITE)
		_add_text(box, mutation.description.replace("\n", ", "), 20, COLOR_MUTED)
		var figures: ArmFigures = ArmFigures.new()
		figures.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		figures.show_change(now, next)
		box.add_child(figures)


func _show_summary() -> void:
	_title.text = "Tu sors vivant" if _run.won else "Tu tombes au combat %d sur %d" % [_run.stage + 1, _run.data.fights]
	var box: VBoxContainer = _add_card(Callable())
	var arm: Arm = Arm.of(_run.data.encounter.player, _run.build)
	var view: ArmView = ArmView.new()
	view.custom_minimum_size = Vector2(0, 220)
	view.arm = arm
	box.add_child(view)
	_add_text(box, arm.title(), 30, Color.WHITE)
	var figures: ArmFigures = ArmFigures.new()
	figures.show_change(arm, arm)
	box.add_child(figures)
	_text.text = "Niveau %d, %d monstre%s tué%s. %s" % [_run.build.level, _run.kills, _plural(_run.kills), _plural(_run.kills), _eaten_text()]


func _eaten_text() -> String:
	if _run.eaten.is_empty():
		return "Tu n'as consommé personne."
	var parts: PackedStringArray = []
	for family: StringName in _run.eaten:
		parts.append("%d %s" % [_run.eaten[family], MutationData.FAMILIES[family]])
	var text: String = "Corps consommés : %s, pour %d d'expérience perdue." % [", ".join(parts), _run.experience_lost]
	if _run.corpses_stolen > 0:
		text += " %d cadavre%s pris par les monstres." % [_run.corpses_stolen, _plural(_run.corpses_stolen)]
	return text


## Le bilan en une ligne, à coller ailleurs.
func report() -> String:
	var arm: Arm = Arm.of(_run.data.encounter.player, _run.build)
	var names: Callable = func(list: Array) -> String:
		return ", ".join(list.map(func(item: Resource) -> String: return item.get("display_name"))) if not list.is_empty() else "aucun"
	return "%s, run %d. %s : %d × %d, portée %d, zone %d, recul %d, %d PA. Mutations : %s. Niveau %d, arbre : %s. Expérience perdue : %d. Cadavres pris par les monstres : %d." % [
		"Gagnée" if _run.won else "Perdue au combat %d" % (_run.stage + 1), _run.run_seed, arm.title(), arm.hits, arm.hit, arm.reach, arm.zone,
		arm.push, arm.cost, names.call(_run.build.mutations), _run.build.level, names.call(_run.build.nodes), _run.experience_lost, _run.corpses_stolen]


func _plural(count: int) -> String:
	return "s" if count > 1 else ""


func _on_restart_pressed() -> void:
	if _run.phase == RunState.Phase.OVER or _restart_armed:
		new_run_asked.emit(false)
		return
	_restart_armed = true
	_restart.text = "Touche encore pour tout effacer"


## Une carte à toucher, ou un simple cadre sans action. Renvoie la boîte à remplir.
func _add_card(on_pressed: Callable) -> VBoxContainer:
	var card: Button = Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = COLOR_CARD.lightened(0.08) if state == "pressed" else COLOR_CARD
		style.border_color = TreeView.COLOR_TAKEN if state in ["hover", "pressed"] else COLOR_CARD_EDGE
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		card.add_theme_stylebox_override(state, style)
	card.disabled = not on_pressed.is_valid()
	if on_pressed.is_valid():
		card.pressed.connect(on_pressed)
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	_cards.add_child(card)
	return box


func _add_text(box: VBoxContainer, text: String, font_size: int, color: Color) -> void:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_color_override("default_color", color)
	box.add_child(label)
