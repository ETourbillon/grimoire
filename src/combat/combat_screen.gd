extends Node2D
## Relie le doigt du joueur aux règles. Un premier toucher montre l'effet, un second confirme.

const NO_CELL: Vector2i = BoardView.NO_CELL
const LOG_MAX_HEIGHT: float = 200.0

@export var encounter: EncounterData
@export var catalog: BuildCatalog
## Réglages proposés au lancement.
@export var settings: FightSettings

var _state: CombatState
## Le combat sans les ennemis cachés. Tout ce qui s'affiche avant d'agir vient de lui, pour ne rien trahir.
var _seen: CombatState
var _seed: int = 0
var _build: CharacterBuild
var _busy: bool = false
var _enemy_phase: bool = false
var _skill: SkillData = null
## Déplacement ou visée en attente de confirmation.
var _pending_cell: Vector2i = NO_CELL
var _pending_direction: Vector2i = Vector2i.ZERO
var _inspected: int = -1
## Case dont le terrain est décrit.
var _inspected_cell: Vector2i = NO_CELL
## Dégâts reçus par le joueur, par origine.
var _damage_received: Dictionary[String, int] = {}
var _log: CombatLog = CombatLog.new()
var _skill_buttons: Array[Button] = []

@onready var _board: BoardView = $Board
@onready var _stats: Label = $Ui/Stats
@onready var _log_panel: ScrollContainer = $Ui/Log
@onready var _log_text: RichTextLabel = $Ui/Log/Text
@onready var _info: Label = $Ui/Info
@onready var _forecast: Label = $Ui/EndTurn/Forecast
@onready var _end_turn: Button = $Ui/EndTurn/Button
@onready var _skills: GridContainer = $Ui/Skills
@onready var _order: TurnOrderView = $Ui/Order
@onready var _change_build: Button = $Ui/Menu/ChangeBuild
@onready var _change_map: Button = $Ui/Menu/ChangeMap
@onready var _map_panel: MapPanel = $MapPanel
@onready var _build_screen: BuildScreen = $BuildScreen
@onready var _version: Label = $Ui/Version
@onready var _result: Control = $Ui/Result
@onready var _result_title: Label = $Ui/Result/Box/Title
@onready var _result_details: Label = $Ui/Result/Box/Details


func _ready() -> void:
	_board.cell_tapped.connect(_on_cell_tapped)
	_board.event_shown.connect(_on_event_shown)
	_end_turn.pressed.connect(_on_end_turn_pressed)
	_order.follow(_board)
	_order.entity_tapped.connect(_on_entity_tapped)
	_change_build.pressed.connect(_open_build_screen)
	_change_map.pressed.connect(_open_map_panel)
	_map_panel.settings_changed.connect(_draw_map.bind(false))
	_map_panel.new_map_asked.connect(_draw_map.bind(true))
	_map_panel.closed.connect(_close_map_panel)
	$Ui/Result/Box/Map.pressed.connect(_open_map_panel)
	_build_screen.confirmed.connect(_on_build_confirmed)
	$Ui/Result/Box/Build.pressed.connect(_open_build_screen)
	$Ui/Result/Box/Retry.pressed.connect(func() -> void: _start(_seed))
	$Ui/Result/Box/New.pressed.connect(func() -> void: _start(_random_seed()))
	settings = settings.duplicate()
	_build = CharacterBuild.new(catalog)
	_start(_random_seed())
	_open_build_screen(false)


## Une compétence, un bouton : à refaire quand l'arme change.
func _create_skill_buttons() -> void:
	for button: Button in _skill_buttons:
		button.queue_free()
	_skill_buttons.clear()
	var selected_style: StyleBoxFlat = StyleBoxFlat.new()
	selected_style.bg_color = encounter.player.color
	selected_style.set_corner_radius_all(3)
	var skills: Array[SkillData] = _state.player().skills
	# Au-delà de quatre boutons, trois colonnes plus étroites pour ne pas mordre sur le board.
	_skills.columns = 2 if skills.size() <= 4 else 3
	for skill: SkillData in skills:
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(226 if skills.size() <= 4 else 150, 72)
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 20 if skills.size() <= 4 else 16)
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_color_override("font_pressed_color", Color.BLACK)
		button.pressed.connect(_on_skill_pressed.bind(skill))
		_skills.add_child(button)
		_skill_buttons.append(button)


func _start(new_seed: int) -> void:
	_seed = new_seed
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _seed
	_state = EncounterBuilder.build(encounter, rng, _build, settings)
	_create_skill_buttons()
	_damage_received.clear()
	_log = CombatLog.new()
	_log.start_turn(_state.turn)
	_refresh_log()
	_version.text = "Version %s · combat n° %d · carte %d × %d · monstres à %d %%" % [
		ProjectSettings.get_setting("application/config/version"), _seed, settings.map_size, settings.map_size, settings.monster_power]
	_result.hide()
	_busy = false
	_order.active = CombatState.PLAYER
	_board.show_state(_state)
	_reset_selection()


## Seul hasard hors graine : le choix de la graine elle-même.
func _random_seed() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, 9999)


func _open_build_screen(can_go_back: bool = true) -> void:
	_build_screen.open(_build, encounter.player, can_go_back)


## Rejoue le même combat, pour comparer les builds sur le même terrain.
func _on_build_confirmed(build: CharacterBuild) -> void:
	_build = build
	_start(_seed)


## Laisse la place au board, que le panneau redessine en direct.
func _open_map_panel() -> void:
	if not _busy:
		_reset_selection()
	$Ui.hide()
	_map_panel.open(settings, encounter)
	_map_panel.refresh(_seed)
	_board.covered_width = MapPanel.WIDTH
	_board.frame()


func _draw_map(new_seed: bool) -> void:
	_start(_random_seed() if new_seed else _seed)
	_map_panel.refresh(_seed)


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
	var next: SkillData = null if _skill == skill else skill
	_reset_selection()
	_skill = next
	_refresh()


func _on_cell_tapped(cell: Vector2i) -> void:
	if _busy or _map_panel.visible:
		return
	_inspected = -1
	_inspected_cell = cell
	if _skill != null:
		_aim(cell)
	elif cell != NO_CELL and cell == _pending_cell:
		_perform(_state.move(CombatState.PLAYER, cell))
	else:
		_pending_cell = NO_CELL
		_inspected = _seen.entity_at(cell)
		if _inspected == -1 and _state.reachable_paths(CombatState.PLAYER).has(cell):
			_pending_cell = cell
		_refresh()


func _aim(cell: Vector2i) -> void:
	for direction: Vector2i in _state.aim_directions(_skill):
		var cells: Array[Vector2i] = _affected(_skill, direction)
		if cell not in cells:
			continue
		# Viser un terrain est permis : un ennemi peut s'y cacher, et le terrain lui-même réagit.
		if not cells.any(func(hit: Vector2i) -> bool:
			return _seen.entity_at(hit) != -1 or _seen.terrain.has(hit) or _seen.steam.has(hit) \
				or _seen.corpses.has(hit)):
			_pending_cell = NO_CELL
			_refresh()
			return
		if _pending_cell != NO_CELL and _pending_direction == direction:
			_perform(_state.use_skill(CombatState.PLAYER, _skill, direction))
			return
		_pending_cell = cell
		_pending_direction = direction
		_refresh()
		return
	_reset_selection()


func _on_end_turn_pressed() -> void:
	if _busy:
		return
	_busy = true
	_reset_selection()
	_board.clear_overlays()
	_enemy_phase = true
	_board.follow_entity(CombatState.PLAYER)
	await _board.play(_state.play_enemies())
	if _state.outcome() == CombatState.Outcome.ONGOING:
		_state.start_next_turn()
		_order.active = CombatState.PLAYER
		_log.start_turn(_state.turn)
		_refresh_log()
	_enemy_phase = false
	_after_events()


func _on_event_shown(event: CombatEvent) -> void:
	if _enemy_phase and _is_own_turn(event):
		_order.active = event.entity
	_count_damage(event, _state, _damage_received)
	_log.add(event, _state)
	_refresh_log()


## Vrai si l'événement n'arrive qu'au tour de son entité : elle agit, ou subit ses propres états.
func _is_own_turn(event: CombatEvent) -> bool:
	return event.kind in [CombatEvent.Kind.MOVE, CombatEvent.Kind.SKILL] \
		or (event.kind == CombatEvent.Kind.DAMAGE and event.cause == CombatEvent.Cause.STATUS and event.source == -1)


## Ajoute à `totals` les PV perdus par le joueur, par origine.
func _count_damage(event: CombatEvent, state: CombatState, totals: Dictionary[String, int]) -> void:
	if event.kind != CombatEvent.Kind.DAMAGE or event.entity != CombatState.PLAYER:
		return
	var source: String = "Ronces"
	if event.cause == CombatEvent.Cause.STATUS:
		source = event.status.display_name
	elif event.cause == CombatEvent.Cause.SHARDS:
		source = "Éclats"
	elif event.source == CombatState.PLAYER:
		source = "Tes explosions"
	elif event.source >= 0:
		source = state.entities[event.source].data.display_name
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
	await _board.play(events)
	_after_events()


func _after_events() -> void:
	_busy = false
	_reset_selection()
	if _state.outcome() != CombatState.Outcome.ONGOING:
		_busy = true
		_board.clear_overlays()
		_show_result()


func _show_result() -> void:
	var won: bool = _state.outcome() == CombatState.Outcome.VICTORY
	_result_title.text = "Victoire au tour %d" % _state.turn if won else "Vaincu au tour %d" % _state.turn
	var lines: PackedStringArray = []
	if won:
		lines.append("PV restants : %d / %d" % [_state.player().hp, _state.player().max_hp()])
	for source: String in _damage_received:
		lines.append("%s : %d dégâts reçus" % [source, _damage_received[source]])
	if _damage_received.is_empty():
		lines.append("Aucun dégât reçu")
	_result_details.text = "\n".join(lines)
	_result.show()


func _reset_selection() -> void:
	_skill = null
	_pending_cell = NO_CELL
	_inspected = -1
	_inspected_cell = NO_CELL
	_refresh()


func _affected(skill: SkillData, direction: Vector2i) -> Array[Vector2i]:
	return _seen.affected_cells(CombatState.PLAYER, skill, direction, _state.player().cell)


## Joue l'action en préparation sur une copie du combat.
func _play_pending(preview: CombatState) -> Array[CombatEvent]:
	if _pending_cell == NO_CELL:
		return []
	if _skill != null:
		return preview.use_skill(CombatState.PLAYER, _skill, _pending_direction)
	return preview.move(CombatState.PLAYER, _pending_cell)


func _refresh() -> void:
	_seen = _state.seen_by_player()
	var player: CombatEntity = _state.player()
	_stats.text = "PV %d / %d   PA %d / %d   PM %d / %d" % [
		player.hp, player.max_hp(), player.ap, player.max_ap(), player.mp, player.max_mp()]
	for affinity: AffinityData in player.affinities:
		if affinity.gauge_max > 0:
			_stats.text += "   %s %d / %d" % [affinity.gauge_name, player.gauge, affinity.gauge_max]
	for i: int in _skill_buttons.size():
		var skill: SkillData = player.skills[i]
		_skill_buttons[i].text = "%s\n%s" % [skill.display_name, _cost_text(skill)]
		_skill_buttons[i].disabled = _busy or not _state.can_pay(CombatState.PLAYER, skill)
		_skill_buttons[i].set_pressed_no_signal(skill == _skill)
	_end_turn.disabled = _busy
	_change_build.disabled = _busy
	_change_map.disabled = _busy
	_order.inspected = _inspected
	if _busy:
		_forecast.text = ""
		_info.text = ""
		_forecast.hide()
		_info.hide()
		return
	_forecast.show()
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
		for direction: Vector2i in _state.aim_directions(_skill):
			_board.options.append_array(_affected(_skill, direction))
		if _pending_cell != NO_CELL:
			_board.selected = _affected(_skill, _pending_direction)
	elif _inspected == -1:
		_board.options_color = BoardView.COLOR_MOVE
		_board.options.assign(_state.reachable_paths(CombatState.PLAYER).keys())
		_board.options.erase(_state.player().cell)
		if _pending_cell != NO_CELL:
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
		_count_damage(event, preview, by_source)
	for source: String in by_source:
		total += by_source[source]
	if preview.outcome() == CombatState.Outcome.VICTORY and _state.hidden_enemies() == 0:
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
	if _skill != null:
		var effects: PackedStringArray = [_skill.description]
		for affinity: AffinityData in _state.player().affinities:
			# Les capacités d'une affinité disent déjà tout elles-mêmes.
			if _skill not in affinity.skills:
				effects.append(affinity.description)
		var title: PackedStringArray = ["%s (%s)" % [_skill.display_name, _cost_text(_skill)]]
		if not _skill.family_names().is_empty():
			title.append(", ".join(_skill.family_names()))
		_info.text = "%s\n%s\n%s" % [" · ".join(title), "\n".join(effects),
			"Touche une cible." if _pending_cell == NO_CELL else "Touche encore pour confirmer."]
	elif _inspected > CombatState.PLAYER:
		var enemy: CombatEntity = _state.entities[_inspected]
		var lines: PackedStringArray = [enemy.label(), enemy.data.description]
		for skill: SkillData in enemy.data.skills:
			var times: int = _state.attacks_per_turn(_inspected, skill)
			lines.append("%s, %d dégâts%s : %s" % [skill.display_name, _state.hit_damage(enemy, skill, _state.player()),
				" × %d" % times if times > 1 else "", skill.description])
		for status: StatusData in enemy.statuses:
			lines.append("%s %d : %s" % [status.display_name, enemy.statuses[status], status.description])
		_info.text = "\n".join(lines)
	elif _pending_cell != NO_CELL:
		_info.text = "%sTouche encore pour te déplacer." % _terrain_text(_pending_cell)
	elif not _terrain_text(_inspected_cell).is_empty():
		_info.text = _terrain_text(_inspected_cell)
	else:
		_info.text = "Tour %d\nDéplace-toi, choisis une compétence, ou touche un ennemi pour l'étudier." % _state.turn


func _terrain_text(cell: Vector2i) -> String:
	var lines: PackedStringArray = []
	if _state.terrain.has(cell):
		var ground: TerrainData = _state.terrain[cell]
		var name_text: String = ground.display_name
		if ground.blocks:
			name_text += " (résistance %d)" % _state.gauges[cell]
		lines.append("%s : %s\n" % [name_text, ground.description])
	if _state.steam.has(cell):
		lines.append("Vapeur : qui s'y trouve est invisible. Attaquer ou être blessé révèle.\n")
	if _state.corpses.has(cell):
		var corpse: Corpse = _state.corpses[cell]
		lines.append("Cadavre de %s, encore %d tour%s : certains monstres s'en servent. Frappe sa case pour le détruire.\n" % [
			_state.entities[corpse.entity].label(), corpse.turns, "s" if corpse.turns > 1 else ""])
	return "".join(lines)


func _cost_text(skill: SkillData) -> String:
	var player: CombatEntity = _state.player()
	var mp_cost: int = player.skill_stat(skill, StatModifier.MP_COST)
	return "%d PA" % player.skill_stat(skill, StatModifier.AP_COST) + (", %d PM" % mp_cost if mp_cost > 0 else "") \
		+ (", %d Éclat" % skill.gauge_cost if skill.gauge_cost > 0 else "")
