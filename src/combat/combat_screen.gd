extends Node2D
## Relie le doigt du joueur aux règles. Un premier toucher montre l'effet, un second confirme.

## Action en attente de confirmation.
enum Action { NONE, MOVE, SKILL, CONSUME }

const NO_CELL: Vector2i = BoardView.NO_CELL
const LOG_MAX_HEIGHT: float = 200.0

@export var run_data: RunData
## Réglages proposés au lancement.
@export var settings: FightSettings

var _run: RunState
var _state: CombatState
## Le combat sans les ennemis cachés. Tout ce qui s'affiche avant d'agir vient de lui, pour ne rien trahir.
var _seen: CombatState
var _busy: bool = false
var _enemy_phase: bool = false
## Compétence choisie par son bouton, ou consommation.
var _skill: SkillData = null
var _consuming: bool = false
var _pending: Action = Action.NONE
var _pending_cell: Vector2i = NO_CELL
var _pending_skill: SkillData = null
var _pending_direction: Vector2i = Vector2i.ZERO
var _inspected: int = -1
## Case dont le terrain ou le cadavre est décrit.
var _inspected_cell: Vector2i = NO_CELL
var _log: CombatLog = CombatLog.new()
var _skill_buttons: Array[Button] = []
var _consume_button: Button

@onready var _board: BoardView = $Board
@onready var _stats: Label = $Ui/Stats
@onready var _log_panel: ScrollContainer = $Ui/Log
@onready var _log_text: RichTextLabel = $Ui/Log/Text
@onready var _info: Label = $Ui/Info
@onready var _forecast: Label = $Ui/EndTurn/Forecast
@onready var _end_turn: Button = $Ui/EndTurn/Button
@onready var _skills: GridContainer = $Ui/Skills
@onready var _order: TurnOrderView = $Ui/Order
@onready var _open_tree: Button = $Ui/Menu/Tree
@onready var _change_map: Button = $Ui/Menu/ChangeMap
@onready var _map_panel: MapPanel = $MapPanel
@onready var _build_screen: BuildScreen = $BuildScreen
@onready var _run_screen: RunScreen = $RunScreen
@onready var _version: Label = $Ui/Version


func _ready() -> void:
	_board.cell_tapped.connect(_on_cell_tapped)
	_board.event_shown.connect(_on_event_shown)
	_end_turn.pressed.connect(_on_end_turn_pressed)
	_order.follow(_board)
	_order.entity_tapped.connect(_on_entity_tapped)
	_open_tree.pressed.connect(_open_build_screen)
	_change_map.pressed.connect(_open_map_panel)
	_map_panel.settings_changed.connect(_draw_map.bind(false))
	_map_panel.new_map_asked.connect(_draw_map.bind(true))
	_map_panel.closed.connect(_close_map_panel)
	_run_screen.tree_asked.connect(_open_build_screen)
	_run_screen.offer_chosen.connect(_on_offer_chosen)
	_run_screen.mutation_chosen.connect(_on_mutation_chosen)
	_run_screen.new_run_asked.connect(func(same: bool) -> void: _start_run(_run.run_seed if same else _random_seed()))
	_build_screen.changed.connect(_on_build_changed)
	_build_screen.closed.connect(_on_build_closed)
	settings = settings.duplicate()
	_run = RunSave.read(run_data)
	if _run == null:
		_start_run(_random_seed())
	else:
		_show_run()


func _start_run(run_seed: int) -> void:
	_run = RunState.new(run_data, run_seed)
	RunSave.write(_run)
	_show_run()


## Seul hasard hors graine : le choix de la graine elle-même.
func _random_seed() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, 99999)


## Le combat, ou ce qui l'entoure, selon ce que la run attend.
func _show_run() -> void:
	_run_screen.show_run(_run)
	$Ui.visible = _run.phase == RunState.Phase.FIGHT
	_board.visible = _run.phase == RunState.Phase.FIGHT


func _on_offer_chosen(index: int) -> void:
	_run.begin(index, settings)
	_show_fight()
	_show_run()


func _on_mutation_chosen(mutation: MutationData) -> void:
	_run.mutate(mutation)
	_board.sync()
	_show_run()
	_after_events()


func _show_fight() -> void:
	_state = _run.combat
	_create_buttons()
	_log = CombatLog.new()
	_log.start_turn(_state.turn)
	_refresh_log()
	_version.text = "Version %s · run n° %d · carte %d × %d · monstres à %d %%" % [
		ProjectSettings.get_setting("application/config/version"), _run.run_seed, settings.map_size, settings.map_size, settings.monster_power]
	_busy = false
	_order.active = CombatState.PLAYER
	_board.show_state(_state)
	_reset_selection()


## Une compétence, un bouton. Consommer vient en dernier.
func _create_buttons() -> void:
	for child: Node in _skills.get_children():
		child.queue_free()
	_skill_buttons.clear()
	var skills: Array[SkillData] = _state.player().skills
	# Au-delà de quatre boutons, trois colonnes plus étroites pour ne pas mordre sur le board.
	_skills.columns = 2 if skills.size() < 4 else 3
	for skill: SkillData in skills:
		var button: Button = _create_button()
		button.pressed.connect(_on_skill_pressed.bind(skill))
		_skill_buttons.append(button)
	_consume_button = _create_button()
	_consume_button.pressed.connect(_on_consume_pressed)


func _create_button() -> Button:
	var selected_style: StyleBoxFlat = StyleBoxFlat.new()
	selected_style.bg_color = run_data.encounter.player.color
	selected_style.set_corner_radius_all(3)
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(226 if _skills.columns == 2 else 150, 72)
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20 if _skills.columns == 2 else 16)
	button.add_theme_stylebox_override("pressed", selected_style)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	_skills.add_child(button)
	return button


func _open_build_screen() -> void:
	_build_screen.open(_run)


## Investir ou changer de forme en plein combat agit aussitôt. Entre deux combats, la run est à sauver.
func _on_build_changed() -> void:
	if _run.phase == RunState.Phase.MAP:
		RunSave.write(_run)
	elif _run.phase == RunState.Phase.FIGHT:
		_create_buttons()
		_board.sync()
		_reset_selection()


func _on_build_closed() -> void:
	if _run.phase == RunState.Phase.MAP:
		_run_screen.show_run(_run)


## Laisse la place au board, que le panneau redessine en direct.
func _open_map_panel() -> void:
	_reset_selection()
	$Ui.hide()
	_map_panel.open(settings, run_data.encounter, _run.group_size())
	_map_panel.refresh(_run.fight_seed())
	_board.covered_width = MapPanel.WIDTH
	_board.frame()


func _draw_map(new_map: bool) -> void:
	_run.restart_fight(settings, new_map)
	_show_fight()
	_map_panel.refresh(_run.fight_seed())


func _close_map_panel() -> void:
	_board.covered_width = 0.0
	_board.frame()
	$Ui.show()


## Toucher une vignette de l'ordre du tour montre l'entité, où qu'elle soit sur la carte.
func _on_entity_tapped(index: int) -> void:
	_board.follow_entity(index)
	if _busy:
		return
	_reset_selection()
	if index != CombatState.PLAYER:
		_inspected = index
		_refresh()


func _on_skill_pressed(skill: SkillData) -> void:
	# Le bouton confirme aussi ce qui est visé.
	if _pending == Action.SKILL and _pending_skill == skill:
		_confirm()
		return
	var next: SkillData = null if _skill == skill else skill
	_reset_selection()
	_skill = next
	_refresh()


func _on_consume_pressed() -> void:
	if _pending == Action.CONSUME:
		_confirm()
		return
	var next: bool = not _consuming
	_reset_selection()
	_consuming = next
	var corpses: Array[Vector2i] = _consumable()
	if next and corpses.size() == 1:
		_prepare(Action.CONSUME, corpses[0])
		_inspected_cell = corpses[0]
	_refresh()


func _consumable() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in _state.corpses:
		if _state.can_consume(cell):
			result.append(cell)
	return result


## Toucher un ennemi le décrit, et le vise s'il est à portée. Toucher encore la même case confirme.
func _on_cell_tapped(cell: Vector2i) -> void:
	if _busy or _map_panel.visible or _run.phase != RunState.Phase.FIGHT:
		return
	if _pending != Action.NONE and cell == _pending_cell:
		_confirm()
		return
	_prepare(Action.NONE, NO_CELL)
	if cell == NO_CELL:
		_reset_selection()
		return
	var enemy: int = maxi(0, _seen.entity_at(cell))
	var walkable: bool = cell != _state.player().cell and _state.reachable_paths(CombatState.PLAYER).has(cell)
	# En préparant un déplacement, on garde sous les yeux où l'ennemi étudié peut frapper.
	if enemy != CombatState.PLAYER or not walkable or _seen.corpses.has(cell):
		_inspected = enemy if enemy != CombatState.PLAYER else -1
	_inspected_cell = cell
	if _skill != null:
		if not _aim(_skill, cell):
			_reset_selection()
	elif _state.can_consume(cell) and (_consuming or enemy == CombatState.PLAYER):
		_prepare(Action.CONSUME, cell)
	elif _consuming:
		_reset_selection()
	elif enemy != CombatState.PLAYER:
		_aim(_state.player().skills[0], cell)
	elif walkable:
		_prepare(Action.MOVE, cell)
	_refresh()


func _prepare(action: Action, cell: Vector2i) -> void:
	_pending = action
	_pending_cell = cell


## Vise cette case. Faux si la compétence ne peut pas l'atteindre.
func _aim(skill: SkillData, cell: Vector2i) -> bool:
	if not _state.can_pay(CombatState.PLAYER, skill):
		return false
	for direction: Vector2i in _state.aims(CombatState.PLAYER, skill, _state.player().cell):
		var aimed: bool = direction == cell - _state.player().cell if skill.shape == SkillData.Shape.TARGET \
			else cell in _affected(skill, direction)
		if aimed:
			_prepare(Action.SKILL, cell)
			_pending_skill = skill
			_pending_direction = direction
			return true
	return false


func _confirm() -> void:
	match _pending:
		Action.MOVE:
			_perform(_state.move(CombatState.PLAYER, _pending_cell))
		Action.SKILL:
			_perform(_state.use_skill(CombatState.PLAYER, _pending_skill, _pending_direction))
		Action.CONSUME:
			_perform(_state.consume(_pending_cell))


func _on_end_turn_pressed() -> void:
	if _busy:
		return
	if _state.outcome() == CombatState.Outcome.VICTORY:
		_leave_fight()
		return
	_busy = true
	_reset_selection()
	_board.clear_overlays()
	_enemy_phase = true
	_board.follow_entity(CombatState.PLAYER)
	await _play(_state.play_enemies())
	if _state.outcome() == CombatState.Outcome.ONGOING:
		_state.start_next_turn()
		_order.active = CombatState.PLAYER
		_log.start_turn(_state.turn)
		_refresh_log()
	_enemy_phase = false
	_after_events()


## Montre les événements, puis en tire les conséquences pour la run.
func _play(events: Array[CombatEvent]) -> void:
	await _board.play(events)
	var level: int = _run.build.level
	_run.absorb(events)
	if _run.build.level > level:
		_board.announce(CombatState.PLAYER, "Niveau %d !" % _run.build.level)
		_log.add_level(_run.build.level)
		_refresh_log()


func _leave_fight() -> void:
	_run.leave_fight()
	if _run.phase == RunState.Phase.OVER:
		RunSave.erase()
	else:
		RunSave.write(_run)
	_show_run()


func _on_event_shown(event: CombatEvent) -> void:
	if _enemy_phase and _is_own_turn(event):
		_order.active = event.entity
	_log.add(event, _state)
	_refresh_log()


## Vrai si l'événement n'arrive qu'au tour de son entité : elle agit, ou subit ses propres états.
func _is_own_turn(event: CombatEvent) -> bool:
	return event.kind in [CombatEvent.Kind.MOVE, CombatEvent.Kind.SKILL] \
		or (event.kind == CombatEvent.Kind.DAMAGE and event.cause == CombatEvent.Cause.STATUS and event.source == -1)


## Ajoute à `totals` les PV perdus par le joueur, par origine.
func _count_damage(event: CombatEvent, totals: Dictionary[String, int]) -> void:
	if event.kind != CombatEvent.Kind.DAMAGE or event.entity != CombatState.PLAYER:
		return
	var source: String = "Ronces"
	if event.cause == CombatEvent.Cause.STATUS:
		source = event.status.display_name
	elif event.cause == CombatEvent.Cause.SHARDS:
		source = "Éclats"
	elif event.source == CombatState.PLAYER:
		source = "Tes explosions"
	totals[source] = totals.get(source, 0) + event.amount


## Suit la dernière ligne, sauf si le joueur est remonté lire plus haut.
func _refresh_log() -> void:
	var bar: VScrollBar = _log_panel.get_v_scroll_bar()
	var follows: bool = bar.value >= bar.max_value - bar.page - 4.0
	_log_text.text = "\n".join(_log.lines)
	await get_tree().process_frame
	_fit_log()
	if follows:
		await get_tree().process_frame
		_log_panel.scroll_vertical = int(bar.max_value)


## Le journal grandit avec son texte, puis défile : il cache ainsi le moins possible du board.
func _fit_log() -> void:
	_log_panel.size.y = minf(_log_text.get_content_height() + _log_panel.get_theme_stylebox(&"panel").get_minimum_size().y, LOG_MAX_HEIGHT)


func _perform(events: Array[CombatEvent]) -> void:
	_busy = true
	_reset_selection()
	_board.clear_overlays()
	await _play(events)
	_after_events()


func _after_events() -> void:
	_busy = false
	_board.sync()
	_reset_selection()
	if _run.phase == RunState.Phase.OVER:
		RunSave.erase()
		_show_run()
	elif _run.phase == RunState.Phase.MUTATION:
		_show_run()
	elif _run.is_fight_over():
		_leave_fight()


func _reset_selection() -> void:
	_skill = null
	_consuming = false
	_prepare(Action.NONE, NO_CELL)
	_inspected = -1
	_inspected_cell = NO_CELL
	_refresh()


func _affected(skill: SkillData, direction: Vector2i) -> Array[Vector2i]:
	return _seen.affected_cells(CombatState.PLAYER, skill, direction, _state.player().cell)


## Joue l'action en préparation sur une copie du combat.
func _play_pending(preview: CombatState) -> Array[CombatEvent]:
	match _pending:
		Action.MOVE:
			return preview.move(CombatState.PLAYER, _pending_cell)
		Action.SKILL:
			return preview.use_skill(CombatState.PLAYER, _pending_skill, _pending_direction)
		Action.CONSUME:
			return preview.consume(_pending_cell)
	return []


func _refresh() -> void:
	_seen = _state.seen_by_player()
	var player: CombatEntity = _state.player()
	var won: bool = _state.outcome() == CombatState.Outcome.VICTORY
	_stats.text = "PV %d / %d   PA %d / %d   PM %d / %d" % [
		player.hp, player.max_hp(), player.ap, player.max_ap(), player.mp, player.max_mp()]
	for affinity: AffinityData in player.affinities:
		if affinity.gauge_max > 0:
			_stats.text += "   %s %d / %d" % [affinity.gauge_name, player.gauge, affinity.gauge_max]
	_stats.text += "\nCombat %d / %d   Niveau %d   Exp. %d / %d" % [
		_run.stage + 1, run_data.fights, _run.build.level, _run.experience, _run.next_level_at()]
	for i: int in _skill_buttons.size():
		var skill: SkillData = player.skills[i]
		_skill_buttons[i].text = "%s\n%s" % [skill.display_name, _cost_text(skill)]
		_skill_buttons[i].disabled = _busy or won or not _state.can_pay(CombatState.PLAYER, skill)
		_skill_buttons[i].set_pressed_no_signal(skill in [_skill, _pending_skill if _pending == Action.SKILL else null])
	_consume_button.text = "Consommer\n%s" % ("déjà fait" if _state.has_consumed else "%d PA" % CombatState.CONSUME_AP)
	_consume_button.disabled = _busy or _consumable().is_empty()
	_consume_button.set_pressed_no_signal(_consuming or _pending == Action.CONSUME)
	_end_turn.text = "Partir" if won else "Fin de tour"
	_end_turn.disabled = _busy
	var points: int = _run.build.points_left()
	_open_tree.text = "Arbre" if points == 0 else "Arbre (%d)" % points
	_open_tree.modulate = Color.WHITE if points == 0 else Color(1.0, 0.85, 0.5)
	_open_tree.disabled = _busy
	_change_map.disabled = _busy
	_order.inspected = _inspected
	if _busy:
		_forecast.text = ""
		_info.text = ""
		_forecast.hide()
		_info.hide()
		return
	_info.show()
	var preview: CombatState = _seen.copy()
	var events: Array[CombatEvent] = _play_pending(preview)
	_refresh_board(preview, events)
	_refresh_forecast(preview, events)
	_refresh_info()


func _refresh_board(preview: CombatState, events: Array[CombatEvent]) -> void:
	_board.clear_overlays()
	for affinity: AffinityData in preview.player().affinities:
		if affinity.aura_radius > 0:
			_board.aura = _state.grid.area(preview.player().cell, affinity.aura_radius)
			_board.aura_color = affinity.color
	if _skill != null:
		_board.options_color = BoardView.COLOR_AIM
		for direction: Vector2i in _state.aims(CombatState.PLAYER, _skill, _state.player().cell):
			if _skill.shape == SkillData.Shape.TARGET:
				_board.options.append(_state.player().cell + direction)
			else:
				_board.options.append_array(_affected(_skill, direction))
	elif _consuming:
		_board.options_color = BoardView.COLOR_AIM
		_board.options = _consumable()
	elif _pending in [Action.NONE, Action.MOVE]:
		_board.options_color = BoardView.COLOR_MOVE
		_board.options.assign(_state.reachable_paths(CombatState.PLAYER).keys())
		_board.options.erase(_state.player().cell)
	if _pending == Action.SKILL:
		_board.selected = _affected(_pending_skill, _pending_direction)
	elif _pending != Action.NONE:
		_board.selected = [_pending_cell]
	for event: CombatEvent in events:
		if event.kind in [CombatEvent.Kind.BLAST, CombatEvent.Kind.SHARDS]:
			_board.fallout.append_array(event.cells)
	for i: int in preview.entities.size():
		var before: CombatEntity = _state.entities[i]
		var after: CombatEntity = preview.entities[i]
		if after.hp < before.hp:
			_board.predicted_losses[i] = before.hp - after.hp
		_board.predicted_statuses[i] = after.statuses.duplicate()
		if after.is_alive() and after.cell != before.cell:
			_board.predicted_cells[i] = after.cell
	if _inspected > CombatState.PLAYER:
		_board.danger = CombatAi.threatened_cells(_seen, _inspected)


func _refresh_forecast(preview: CombatState, events: Array[CombatEvent]) -> void:
	# Les ennemis n'annoncent rien : on ne prévoit que les auras et les états.
	var turn_end: Array[CombatEvent] = preview.end_player_turn()
	# Les états reçus d'ici la fin du tour s'ajoutent à ceux que montre le board.
	for event: CombatEvent in turn_end:
		if event.kind == CombatEvent.Kind.STATUS:
			var statuses: Dictionary = _board.predicted_statuses[event.entity]
			statuses[event.status] = statuses.get(event.status, 0) + event.amount
	events.append_array(turn_end)
	var by_source: Dictionary[String, int] = {}
	var total: int = 0
	for event: CombatEvent in events:
		_count_damage(event, by_source)
	for source: String in by_source:
		total += by_source[source]
	if _state.outcome() == CombatState.Outcome.VICTORY:
		_forecast.text = ""
	elif preview.outcome() == CombatState.Outcome.VICTORY and _state.hidden_enemies() == 0:
		_forecast.text = "Victoire !"
	elif total == 0:
		_forecast.text = ""
	else:
		var parts: PackedStringArray = []
		for source: String in by_source:
			parts.append("%s %d" % [source, by_source[source]])
		_forecast.text = "%s-%d PV avant le tour des ennemis\n%s" % [
			"" if preview.player().is_alive() else "MORTEL : ", total, ", ".join(parts)]
	var hidden: int = _state.hidden_enemies()
	if hidden > 0:
		_forecast.text += "%s%d ennemi%s" % ["" if _forecast.text.is_empty() else "\n", hidden, "s cachés" if hidden > 1 else " caché"]
	_forecast.modulate = BoardView.COLOR_LOSS if total > 0 else Color.WHITE
	_forecast.visible = not _forecast.text.is_empty()


func _refresh_info() -> void:
	var lines: PackedStringArray = []
	if _inspected > CombatState.PLAYER:
		lines.append(_enemy_text(_state.entities[_inspected]))
	elif _inspected_cell != NO_CELL:
		lines.append_array(_cell_lines(_inspected_cell))
	match _pending:
		Action.MOVE:
			if _inspected > CombatState.PLAYER:
				lines = ["%s : %s" % [_state.entities[_inspected].label(),
					"il peut t'y atteindre." if _pending_cell in _board.danger else "il ne peut pas t'y atteindre."]]
			lines.append("Touche encore pour te déplacer.")
		Action.SKILL:
			lines.append("Touche encore pour frapper.")
		Action.CONSUME:
			lines.append("Touche encore pour le consommer.")
		_:
			if _skill != null:
				lines.append(_skill_text(_skill))
			elif _consuming:
				lines.append("Choisis le cadavre à consommer, à %d cases ou moins." % CombatState.CONSUME_REACH)
	if lines.is_empty():
		if _state.outcome() == CombatState.Outcome.VICTORY:
			lines.append("Plus d'ennemi. Consomme un cadavre avant de partir, ou pars avec toute l'expérience.")
		elif not _consumable().is_empty():
			lines.append("Un cadavre est à ta portée : touche-le pour le consommer.")
		else:
			lines.append("Tour %d\nTouche une case pour bouger, un ennemi pour voir où il peut frapper." % _state.turn)
	_info.text = "\n".join(lines)


func _skill_text(skill: SkillData) -> String:
	var lines: PackedStringArray = ["%s (%s)" % [skill.display_name, _cost_text(skill)]]
	if skill.shares_power:
		var arm: Arm = Arm.of_entity(_state.player())
		lines[0] = "%s : %d dégât%s%s, %s" % [arm.title(), arm.hit, "s" if arm.hit > 1 else "",
			" × %d" % arm.hits if arm.hits > 1 else "", _cost_text(skill)]
	else:
		lines.append(skill.description)
	for affinity: AffinityData in _state.player().affinities:
		# Les capacités d'une affinité disent déjà tout elles-mêmes.
		if skill not in affinity.skills:
			lines.append(affinity.text(_state.player().modifiers))
	lines.append("Touche une cible.")
	return "\n".join(lines)


func _enemy_text(enemy: CombatEntity) -> String:
	var lines: PackedStringArray = ["%s, %d / %d PV, %d PM" % [enemy.label(), enemy.hp, enemy.max_hp(), enemy.max_mp()], enemy.data.description]
	for skill: SkillData in enemy.data.skills:
		lines.append("%d dégâts, portée %d" % [CombatState.hit_damage(enemy, skill, _state.player()), enemy.skill_stat(skill, StatModifier.REACH)])
	if enemy.data.leaves_corpse:
		lines.append("À consommer : %s" % MutationData.FAMILIES[enemy.data.family])
	for status: StatusData in enemy.statuses:
		lines.append("%s %d : %s" % [status.display_name, enemy.statuses[status], status.description])
	return "\n".join(lines)


func _cell_lines(cell: Vector2i) -> PackedStringArray:
	var lines: PackedStringArray = []
	if _state.corpses.has(cell):
		var corpse: Corpse = _state.corpses[cell]
		var dead: CombatEntity = _state.entities[corpse.entity]
		lines.append("Cadavre de %s, encore %d tour%s. Donne %s ou %d d'expérience." % [
			dead.label(), corpse.turns, "s" if corpse.turns > 1 else "", MutationData.FAMILIES[dead.data.family], dead.experience()])
		if _state.has_consumed:
			lines.append("Tu as déjà consommé dans ce combat.")
		elif _state.player().ap < CombatState.CONSUME_AP:
			lines.append("Plus assez de PA pour le consommer.")
		elif not _state.can_consume(cell):
			lines.append("Trop loin pour le consommer.")
	if _state.terrain.has(cell):
		var ground: TerrainData = _state.terrain[cell]
		var name_text: String = ground.display_name
		if ground.blocks:
			name_text += " (résistance %d)" % _state.gauges[cell]
		lines.append("%s : %s" % [name_text, ground.description])
	if _state.steam.has(cell):
		lines.append("Vapeur : qui s'y trouve est invisible. Attaquer ou être blessé révèle.")
	return lines


func _cost_text(skill: SkillData) -> String:
	var player: CombatEntity = _state.player()
	var mp_cost: int = player.skill_stat(skill, StatModifier.MP_COST)
	return "%d PA" % player.skill_stat(skill, StatModifier.AP_COST) + (", %d PM" % mp_cost if mp_cost > 0 else "") \
		+ (", %d Éclat" % skill.gauge_cost if skill.gauge_cost > 0 else "")
