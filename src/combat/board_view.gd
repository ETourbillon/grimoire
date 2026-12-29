class_name BoardView
extends Node2D
## Affiche le combat et anime ses événements. Ne contient aucune règle de jeu.

signal cell_tapped(cell: Vector2i)
## Émis au moment où l'événement s'affiche.
signal event_shown(event: CombatEvent)

const NO_CELL: Vector2i = Vector2i(-1, -1)
const STEP_TIME: float = 0.09
const IMPACT_TIME: float = 0.28
const FONT_SIZE: int = 20

const COLORS_GROUND: Array[Color] = [Color("2f2740"), Color("372e4b"), Color("292238")]
const COLOR_EDGE: Color = Color("5b4d78")
const COLOR_STEAM: Color = Color(0.86, 0.9, 0.96, 0.5)
const COLOR_TRACKS: Color = Color("d6d2e0")
const COLOR_FLAME: Color = Color("ff7a2e")
## Part de la hauteur d'une case dont le haut d'un rocher est décalé.
const OBSTACLE_LIFT: Vector2 = Vector2(0, -30)
const COLOR_MOVE: Color = Color(0.36, 0.58, 0.85, 0.4)
const COLOR_AIM: Color = Color(0.79, 0.64, 0.36, 0.45)
const COLOR_SELECTED: Color = Color(1, 0.93, 0.7, 0.75)
const COLOR_DANGER: Color = Color(0.9, 0.2, 0.22, 0.38)
const COLOR_BLAST: Color = Color(1, 0.45, 0.25, 0.8)
## Explosions et éclats que l'action en préparation déclenchera.
const COLOR_FALLOUT: Color = Color(1, 0.45, 0.25, 0.5)
const COLOR_HP: Color = Color("7fc46b")
const COLOR_LOSS: Color = Color("ff6b5e")

var state: CombatState
## Cases à colorer : déplacements ou cibles possibles.
var options: Array[Vector2i] = []
var options_color: Color = COLOR_MOVE
var selected: Array[Vector2i] = []
var fallout: Array[Vector2i] = []
## Cases que chaque attaque annoncée touchera. Une case peut y figurer plusieurs fois.
var danger: Array[Vector2i] = []
## Zone où s'attarder brûle les ennemis, et sa couleur.
var aura: Array[Vector2i] = []
var aura_color: Color = Color.WHITE
## PV perdus par entité si l'action en préparation est confirmée.
var predicted_losses: Dictionary[int, int] = {}
## Case où l'entité se trouvera si l'action en préparation est confirmée.
var predicted_cells: Dictionary[int, Vector2i] = {}

## États de chaque entité si l'action en préparation est confirmée.
var predicted_statuses: Dictionary[int, Dictionary] = {}

var _positions: Array[Vector2] = []
var _shown_hp: Array[int] = []
## Terrain et cachettes tels qu'affichés : ils suivent les événements, l'état a déjà leur résultat.
var _shown_terrain: Dictionary[Vector2i, TerrainData] = {}
var _shown_steam: Array[Vector2i] = []
var _shown_hidden: Array[bool] = []
var _flash: Array[Vector2i] = []
var _flash_color: Color = COLOR_SELECTED
var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	get_viewport().size_changed.connect(_center)


func show_state(new_state: CombatState) -> void:
	state = new_state
	_positions.clear()
	_shown_hp.clear()
	for entity: CombatEntity in state.entities:
		_positions.append(state.grid.cell_to_local(entity.cell))
		_shown_hp.append(entity.hp)
	_sync()
	_center()
	queue_redraw()


## Recale le terrain et les cachettes sur l'état.
func _sync() -> void:
	_shown_terrain = state.terrain.duplicate()
	_shown_steam = state.steam.keys()
	_shown_hidden.clear()
	for i: int in state.entities.size():
		_shown_hidden.append(not state.entities[i].is_player and state.is_hidden(i))
	queue_redraw()


func clear_overlays() -> void:
	_sync()
	fallout = []
	options = []
	selected = []
	danger = []
	aura = []
	predicted_losses = {}
	predicted_cells = {}
	predicted_statuses = {}
	queue_redraw()


## Joue les événements l'un après l'autre. L'état contient déjà leur résultat.
func play(events: Array[CombatEvent]) -> void:
	for event: CombatEvent in events:
		event_shown.emit(event)
		match event.kind:
			CombatEvent.Kind.MOVE when event.hidden:
				_positions[event.entity] = state.grid.cell_to_local(event.cells[-1])
			CombatEvent.Kind.MOVE, CombatEvent.Kind.PUSH:
				_shown_hidden[event.entity] = false
				for cell: Vector2i in event.cells:
					var tween: Tween = create_tween()
					tween.tween_method(_place.bind(event.entity), _positions[event.entity], state.grid.cell_to_local(cell), STEP_TIME)
					await tween.finished
			CombatEvent.Kind.SKILL, CombatEvent.Kind.BLAST, CombatEvent.Kind.SHARDS:
				if event.kind == CombatEvent.Kind.BLAST:
					# Une explosion emporte la vapeur qu'elle touche.
					_shown_steam = _shown_steam.filter(func(cell: Vector2i) -> bool: return cell not in event.cells or state.steam.has(cell))
				_flash = event.cells
				_flash_color = COLOR_SELECTED if event.kind == CombatEvent.Kind.SKILL else COLOR_BLAST
				queue_redraw()
				await get_tree().create_timer(IMPACT_TIME).timeout
				_flash = []
			CombatEvent.Kind.DAMAGE:
				_shown_hp[event.entity] -= event.amount
				_spawn_text(_positions[event.entity], "-%d" % event.amount, event.status.color if event.status != null else COLOR_LOSS)
				queue_redraw()
				await get_tree().create_timer(IMPACT_TIME).timeout
			CombatEvent.Kind.STATUS:
				_spawn_text(_positions[event.entity], "%s %d" % [event.status.display_name, event.amount], event.status.color)
				await get_tree().create_timer(IMPACT_TIME).timeout
			CombatEvent.Kind.EXPOSURE:
				if not event.hidden:
					_spawn_text(_positions[event.entity], "%d" % event.amount, event.status.color)
			CombatEvent.Kind.IGNITE:
				_spawn_text(_positions[event.entity], "En feu !", COLOR_FLAME)
				await get_tree().create_timer(IMPACT_TIME).timeout
			CombatEvent.Kind.REVEAL:
				_shown_hidden[event.entity] = false
				queue_redraw()
			CombatEvent.Kind.TERRAIN_HIT:
				_spawn_text(state.grid.cell_to_local(event.cells[0]), "-%d" % event.amount, Color.WHITE)
				await get_tree().create_timer(IMPACT_TIME).timeout
			CombatEvent.Kind.TERRAIN:
				if event.terrain == null:
					_shown_terrain.erase(event.cells[0])
				else:
					_shown_terrain[event.cells[0]] = event.terrain
				queue_redraw()
				await get_tree().create_timer(STEP_TIME).timeout
			CombatEvent.Kind.STEAM:
				_shown_steam.append_array(event.cells)
				queue_redraw()
				await get_tree().create_timer(IMPACT_TIME).timeout
			CombatEvent.Kind.DEATH:
				queue_redraw()
	_sync()


func _unhandled_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if state == null or touch == null or not touch.pressed or touch.index != 0:
		return
	var cell: Vector2i = state.grid.local_to_cell(to_local(touch.position))
	cell_tapped.emit(cell if state.grid.contains(cell) else NO_CELL)


func _draw() -> void:
	if state == null:
		return
	for cell: Vector2i in state.grid.cells():
		_draw_ground(cell)
	# Du fond vers l'avant, pour que les volumes se recouvrent correctement.
	var order: Array[Dictionary] = []
	for cell: Vector2i in _shown_terrain:
		# Ce qui se dresse passe devant les pieds de l'entité, le reste dessous.
		order.append({"y": state.grid.cell_to_local(cell).y + (1.0 if _shown_terrain[cell].stands else -1.0), "cell": cell})
	for i: int in state.entities.size():
		if _is_shown(i):
			order.append({"y": _positions[i].y, "entity": i})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] < b["y"])
	for item: Dictionary in order:
		if item.has("entity"):
			_draw_token(item["entity"])
		else:
			_draw_terrain(item["cell"])
	for cell: Vector2i in _shown_steam:
		draw_colored_polygon(state.grid.cell_polygon(cell), COLOR_STEAM)
	for i: int in state.entities.size():
		if _is_shown(i):
			_draw_hp(i)
	# Par-dessus toutes les barres, pour qu'aucune menace ne soit cachée.
	for i: int in state.entities.size():
		if _is_shown(i):
			_draw_marks(i)


func _is_shown(index: int) -> bool:
	return _shown_hp[index] > 0 and not _shown_hidden[index]


func _draw_ground(cell: Vector2i) -> void:
	var outline: PackedVector2Array = state.grid.cell_polygon(cell)
	var ground: Color = COLORS_GROUND[state.grid.shade(cell)]
	if _shown_terrain.has(cell):
		ground = ground.lerp(_shown_terrain[cell].color, 0.6)
	draw_colored_polygon(outline, ground)
	_draw_overlays(cell, outline)
	outline.append(outline[0])
	draw_polyline(outline, COLOR_EDGE, 2.0, true)
	if state.tracks.has(cell):
		for foot: Vector2 in [Vector2(-9, 4), Vector2(7, -5)]:
			draw_set_transform(state.grid.cell_to_local(cell) + foot, 0.3, Vector2(1.0, 0.55))
			draw_circle(Vector2.ZERO, 7, COLOR_TRACKS)
			draw_circle(Vector2(9, -3), 3.5, COLOR_TRACKS)
		draw_set_transform(Vector2.ZERO)


func _draw_overlays(cell: Vector2i, outline: PackedVector2Array) -> void:
	if cell in aura:
		draw_colored_polygon(outline, Color(aura_color, 0.16))
	for _hit: int in danger.count(cell):
		draw_colored_polygon(outline, COLOR_DANGER)
	if cell in options:
		draw_colored_polygon(outline, options_color)
	if cell in selected:
		draw_colored_polygon(outline, COLOR_SELECTED)
	if cell in fallout:
		draw_colored_polygon(outline, COLOR_FALLOUT)
	if cell in _flash:
		draw_colored_polygon(outline, _flash_color)


func _draw_terrain(cell: Vector2i) -> void:
	var terrain: TerrainData = _shown_terrain[cell]
	if terrain.blocks:
		_draw_obstacle(cell, terrain)
	elif terrain.sprite != null:
		draw_texture(terrain.sprite, state.grid.cell_to_local(cell) - terrain.sprite.get_size() / 2.0)


func _draw_obstacle(cell: Vector2i, terrain: TerrainData) -> void:
	var base: PackedVector2Array = state.grid.cell_polygon(cell)
	for i: int in base.size():
		var next: Vector2 = base[(i + 1) % base.size()]
		draw_colored_polygon(PackedVector2Array([base[i], next, next + OBSTACLE_LIFT, base[i] + OBSTACLE_LIFT]), terrain.color.darkened(0.35))
	var top: PackedVector2Array = Transform2D(0, OBSTACLE_LIFT) * base
	draw_colored_polygon(top, terrain.color)
	_draw_overlays(cell, top)
	# La résistance ne s'affiche qu'une fois le rocher entamé.
	if state.gauges.get(cell, terrain.gauge) < terrain.gauge:
		_draw_text(state.grid.cell_to_local(cell) + OBSTACLE_LIFT + Vector2(0, 7), str(state.gauges[cell]), Color.WHITE, FONT_SIZE, 5)


func _draw_token(index: int) -> void:
	var entity: CombatEntity = state.entities[index]
	if predicted_cells.has(index):
		_draw_body(state.grid.cell_to_local(predicted_cells[index]), entity, 0.45)
	_draw_body(_positions[index], entity, 1.0)


func _draw_body(at: Vector2, entity: CombatEntity, alpha: float) -> void:
	var texture: Texture2D = entity.sprite()
	var size: Vector2 = texture.get_size() * entity.data.sprite_height / texture.get_height()
	draw_set_transform(at, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, size.x * 0.42, Color(0, 0, 0, 0.45 * alpha))
	draw_set_transform(at, 0.0, Vector2(_facing(entity, at), 1.0))
	draw_texture_rect(texture, Rect2(Vector2(-size.x / 2.0, 6.0 - size.y), size), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


## 1 vers la droite, -1 vers la gauche. Les ennemis regardent le joueur.
func _facing(entity: CombatEntity, at: Vector2) -> float:
	return -1.0 if not entity.is_player and _positions[CombatState.PLAYER].x < at.x else 1.0


func _draw_hp(index: int) -> void:
	var entity: CombatEntity = state.entities[index]
	var hp: int = _shown_hp[index]
	var loss: int = mini(predicted_losses.get(index, 0), hp)
	# Sous le pion, pour ne pas masquer celui de derrière.
	var bar: Rect2 = Rect2(_positions[index] + Vector2(-30, 6), Vector2(60, 15))
	var hp_width: float = bar.size.x / entity.max_hp()
	draw_rect(bar.grow(2), Color(0, 0, 0, 0.85))
	draw_rect(Rect2(bar.position, Vector2(hp_width * hp, bar.size.y)), COLOR_LOSS.darkened(0.2))
	draw_rect(Rect2(bar.position, Vector2(hp_width * (hp - loss), bar.size.y)), COLOR_HP.darkened(0.35))
	# Part des PV que les états prendront à la fin du tour.
	var statuses: Dictionary = predicted_statuses.get(index, entity.statuses)
	var remaining: int = hp - loss
	for status: StatusData in statuses:
		var pending: int = mini(status.damage_per_charge * statuses[status], remaining)
		remaining -= pending
		draw_rect(Rect2(bar.position + Vector2(hp_width * remaining, 0), Vector2(hp_width * pending, bar.size.y)), status.color.darkened(0.15))
	var label: String = str(hp)
	if loss > 0:
		label = "%d → %d" % [hp, hp - loss] if loss < hp else "mort"
	_draw_text(bar.get_center() + Vector2(0, 6), label, Color.WHITE, FONT_SIZE - 2, 5)


## Numéro de l'entité et dégâts annoncés, dans le dos pour laisser voir la tête.
func _draw_marks(index: int) -> void:
	var entity: CombatEntity = state.entities[index]
	var at: Vector2 = _positions[index]
	var back: float = -_facing(entity, at)
	if entity.number > 0:
		_draw_text(at + Vector2(39.0 * back, 20), str(entity.number), entity.data.color.lightened(0.4), FONT_SIZE, 6)
	var statuses: Dictionary = predicted_statuses.get(index, entity.statuses)
	var row: int = 0
	for status: StatusData in statuses:
		var spot: Vector2 = at + Vector2(-32.0 * back, -24 - 28 * row)
		if status.is_burn() and (entity.on_fire or statuses[status] > status.ignites_above):
			draw_circle(spot, 17, COLOR_FLAME, true, -1.0, true)
		draw_circle(spot, 13, status.color.darkened(0.45), true, -1.0, true)
		_draw_text(spot + Vector2(0, 7), str(statuses[status]), Color.WHITE, FONT_SIZE - 1, 0)
		row += 1
	if entity.exposure > 0:
		# Autant de braises que de tours passés dans l'aura.
		for i: int in entity.exposure:
			draw_circle(at + Vector2(-9 + 18 * i, 32), 6, Color.BLACK, true, -1.0, true)
			draw_circle(at + Vector2(-9 + 18 * i, 32), 4.5, aura_color, true, -1.0, true)
	if entity.intent != null:
		var badge: Vector2 = at + Vector2(32.0 * back, -24)
		draw_circle(badge, 13, COLOR_LOSS.darkened(0.35), true, -1.0, true)
		_draw_text(badge + Vector2(0, 7), str(state.hit_damage(entity, entity.intent, state.player())), Color.WHITE, FONT_SIZE - 1, 0)
		var repeats: int = state.intent_repeats(index)
		if repeats > 1:
			_draw_text(badge + Vector2(0, -15), "×%d" % repeats, COLOR_LOSS.lightened(0.3), FONT_SIZE - 1, 6)


func _draw_text(at: Vector2, text: String, color: Color, size: int, outline: int) -> void:
	var origin: Vector2 = at - Vector2(100, 0)
	if outline > 0:
		draw_string_outline(_font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, outline, Color(0, 0, 0, 0.9))
	draw_string(_font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, color)


func _place(at: Vector2, index: int) -> void:
	_positions[index] = at
	queue_redraw()


func _spawn_text(at: Vector2, text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.position = at + Vector2(20, -80)
	add_child(label)
	var tween: Tween = create_tween()
	tween.tween_property(label, "position:y", label.position.y - 40, 0.7)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)


func _center() -> void:
	if state == null:
		return
	var grid: HexGrid = state.grid
	var board_center: Vector2 = (grid.cell_to_local(Vector2i.ZERO) + grid.cell_to_local(grid.size - Vector2i.ONE)) / 2.0
	position = get_viewport_rect().size / 2.0 - board_center
