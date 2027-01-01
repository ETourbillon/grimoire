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
const CAMERA_TIME: float = 0.25
const MAX_ZOOM: float = 1.4
const WHEEL_RATIO: float = 1.1
## Bords de l'écran occupés par l'interface : gauche et droite, haut, bas.
const HUD_SIDES: float = 200.0
const HUD_TOP: float = 110.0
const HUD_BOTTOM: float = 200.0
## Marge autour du board quand on le montre en entier.
const WHOLE_MARGIN: Vector2 = Vector2(48, 80)

const COLORS_GROUND: Array[Color] = [Color("2f2740"), Color("372e4b"), Color("292238")]
const COLOR_EDGE: Color = Color("5b4d78")
const CORPSE: Texture2D = preload("res://assets/terrain/corpse.svg")
const COLOR_CORPSE: Color = Color("e8d9c0")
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
const COLOR_BOLT: Color = Color("c79bf2")
const COLOR_GAIN: Color = Color("9fdc7c")
## Une élite se reconnaît à sa taille.
const ELITE_SCALE: float = 1.28
const STRIKE_TIME: float = 0.28
## Bras au repos : où pointe la main, dans le repère de `ArmPainter`, et son extension.
const ARM_IDLE: Array[Vector2] = [Vector2(1.5, 0.35)]
const ARM_IDLE_EXTENSION: float = 0.75

var state: CombatState
## Largeur que l'écran perd à droite, sous un panneau.
var covered_width: float = 0.0
## Cases à colorer : déplacements ou cibles possibles.
var options: Array[Vector2i] = []
var options_color: Color = COLOR_MOVE
var selected: Array[Vector2i] = []
var fallout: Array[Vector2i] = []
## Cases que l'ennemi étudié peut frapper à son prochain tour.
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
## Tours qu'il reste à chaque cadavre affiché.
var _shown_corpses: Dictionary[Vector2i, int] = {}
var _flash: Array[Vector2i] = []
var _flash_color: Color = COLOR_SELECTED
## Éclair en train de sauter.
var _bolt: PackedVector2Array = []
var _arm: Arm
## Points du board que le bras est en train de frapper. Vide : il est au repos.
var _arm_targets: Array[Vector2] = []
var _arm_extension: float = ARM_IDLE_EXTENSION
var _font: Font = ThemeDB.fallback_font
## Point du board montré au centre de l'écran, et son grossissement.
var _focus: Vector2 = Vector2.ZERO
var _zoom: float = 1.0
var _camera: Tween
var _gesture: TouchGesture = TouchGesture.new()


func _ready() -> void:
	get_viewport().size_changed.connect(func() -> void: _set_view(_focus, _zoom))
	_gesture.tapped.connect(_on_tapped)
	_gesture.dragged.connect(func(motion: Vector2) -> void: _set_view(_focus - motion / _zoom, _zoom))
	_gesture.pinched.connect(_zoom_around)


func show_state(new_state: CombatState) -> void:
	state = new_state
	sync()
	frame()


## Recale tout ce qui est affiché sur l'état.
func sync() -> void:
	_arm = Arm.of_entity(state.player())
	_positions.clear()
	_shown_hp.clear()
	for entity: CombatEntity in state.entities:
		_positions.append(state.grid.cell_to_local(entity.cell))
		_shown_hp.append(entity.hp)
	_shown_terrain = state.terrain.duplicate()
	_shown_steam = state.steam.keys()
	_shown_corpses.clear()
	for cell: Vector2i in state.corpses:
		_shown_corpses[cell] = state.corpses[cell].turns
	_shown_hidden.clear()
	for i: int in state.entities.size():
		_shown_hidden.append(not state.entities[i].is_player and state.is_hidden(i))
	queue_redraw()


func clear_overlays() -> void:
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
## Ce qui se passe hors de l'écran ne prend pas de temps.
func play(events: Array[CombatEvent]) -> void:
	for event: CombatEvent in events:
		event_shown.emit(event)
		match event.kind:
			CombatEvent.Kind.MOVE when event.hidden:
				_positions[event.entity] = state.grid.cell_to_local(event.cells[-1])
			CombatEvent.Kind.MOVE, CombatEvent.Kind.PUSH:
				_shown_hidden[event.entity] = false
				for cell: Vector2i in event.cells:
					var target: Vector2 = state.grid.cell_to_local(cell)
					if not _is_on_screen(_positions[event.entity]) and not _is_on_screen(target):
						_place(target, event.entity)
						continue
					var tween: Tween = create_tween()
					tween.tween_method(_place.bind(event.entity), _positions[event.entity], target, STEP_TIME)
					await tween.finished
				if event.entity == CombatState.PLAYER:
					follow_entity(event.entity)
			CombatEvent.Kind.SKILL, CombatEvent.Kind.BLAST, CombatEvent.Kind.SHARDS:
				if event.kind == CombatEvent.Kind.BLAST:
					# Une explosion emporte la vapeur qu'elle touche.
					_shown_steam = _shown_steam.filter(func(cell: Vector2i) -> bool: return cell not in event.cells or state.steam.has(cell))
				if event.kind == CombatEvent.Kind.SKILL and event.entity == CombatState.PLAYER and not event.cells.is_empty():
					await _stretch_arm(event.cells)
				_flash = event.cells
				_flash_color = COLOR_SELECTED if event.kind == CombatEvent.Kind.SKILL else COLOR_BLAST
				queue_redraw()
				await _pause(event, IMPACT_TIME)
				_flash = []
				_rest_arm()
			CombatEvent.Kind.DAMAGE:
				_shown_hp[event.entity] -= event.amount
				_spawn_text(_positions[event.entity], "-%d" % event.amount, event.status.color if event.status != null else COLOR_LOSS)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.STATUS:
				_spawn_text(_positions[event.entity], event.status.display_name if event.status.skips_turn else "%s %d" % [event.status.display_name, event.amount], event.status.color)
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.BOLT:
				_bolt = _zigzag(state.grid.cell_to_local(event.cells[0]), state.grid.cell_to_local(event.cells[1]))
				queue_redraw()
				await _pause(event, IMPACT_TIME)
				_bolt = []
			CombatEvent.Kind.HEAL:
				_shown_hp[event.entity] += event.amount
				_spawn_text(_positions[event.entity], "+%d" % event.amount, COLOR_HP)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.CONSUME:
				await _stretch_arm(event.cells)
				_shown_corpses.erase(event.cells[0])
				_spawn_text(state.grid.cell_to_local(event.cells[0]), "Consommé", COLOR_LOSS)
				await _pause(event, IMPACT_TIME)
				_rest_arm()
			CombatEvent.Kind.IGNITE:
				_spawn_text(_positions[event.entity], "En feu !", COLOR_FLAME)
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.REVEAL:
				_shown_hidden[event.entity] = false
				queue_redraw()
			CombatEvent.Kind.TERRAIN_HIT:
				_spawn_text(state.grid.cell_to_local(event.cells[0]), "-%d" % event.amount, Color.WHITE)
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.TERRAIN:
				if event.terrain == null:
					_shown_terrain.erase(event.cells[0])
				else:
					_shown_terrain[event.cells[0]] = event.terrain
				queue_redraw()
				await _pause(event, STEP_TIME)
			CombatEvent.Kind.STEAM:
				_shown_steam.append_array(event.cells)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.DEATH:
				queue_redraw()
			CombatEvent.Kind.CORPSE:
				_shown_corpses[event.cells[0]] = CombatState.CORPSE_TURNS
				queue_redraw()
			CombatEvent.Kind.CORPSE_GONE:
				_shown_corpses.erase(event.cells[0])
				_spawn_text(state.grid.cell_to_local(event.cells[0]), "+%d exp." % event.amount, COLOR_GAIN)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.DEVOUR:
				_shown_corpses.erase(event.cells[0])
				_shown_hp[event.entity] += event.amount
				_spawn_text(_positions[event.entity], "+%d" % event.amount, COLOR_HP)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
			CombatEvent.Kind.RAISE:
				_shown_corpses.erase(event.cells[0])
				# L'état la contient déjà : l'affichage la découvre maintenant.
				_positions.append(state.grid.cell_to_local(event.cells[1]))
				_shown_hp.append(state.entities[event.entity].max_hp())
				_shown_hidden.append(false)
				_spawn_text(_positions[event.entity], "Relevé !", COLOR_LOSS)
				queue_redraw()
				await _pause(event, IMPACT_TIME)
	sync()


## Annonce un fait qui n'est pas un événement du combat, comme un niveau gagné.
func announce(index: int, text: String) -> void:
	_spawn_text(_positions[index], text, COLOR_GAIN)


## Le bras se ramasse, puis se détend sur ces cases.
func _stretch_arm(cells: Array[Vector2i]) -> void:
	_arm_targets.clear()
	if _arm.form == SkillData.Form.ARC:
		_arm_targets.assign(cells.map(state.grid.cell_to_local))
	else:
		# Une ligne part de sa première case, un cercle est centré sur la case visée.
		var middle: Vector2 = Vector2.ZERO
		for cell: Vector2i in cells:
			middle += state.grid.cell_to_local(cell) / cells.size()
		_arm_targets.append(middle if _arm.form == SkillData.Form.DISC else state.grid.cell_to_local(cells[0]))
	if not _is_on_screen(_positions[CombatState.PLAYER]):
		return
	var tween: Tween = create_tween()
	tween.tween_method(_set_arm_extension, 0.6, 0.25, STRIKE_TIME * 0.35)
	tween.tween_method(_set_arm_extension, 0.25, 1.0, STRIKE_TIME * 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await tween.finished


func _rest_arm() -> void:
	_arm_targets.clear()
	_set_arm_extension(ARM_IDLE_EXTENSION)


func _set_arm_extension(extension: float) -> void:
	_arm_extension = extension
	queue_redraw()


func _zigzag(from: Vector2, to: Vector2) -> PackedVector2Array:
	var lift: Vector2 = Vector2(0, -28)
	return [from + lift, from.lerp(to, 0.33) + lift * 1.7, from.lerp(to, 0.66) + lift * 0.5, to + lift]


func _pause(event: CombatEvent, time: float) -> void:
	var points: Array = event.cells.map(state.grid.cell_to_local)
	if event.entity >= 0:
		points.append(_positions[event.entity])
	if points.any(_is_on_screen):
		await get_tree().create_timer(time).timeout


func _is_on_screen(point: Vector2) -> bool:
	return get_viewport_rect().has_point(to_global(point))


## Vrai tant que l'entité est debout à l'écran, même cachée.
func stands(index: int) -> bool:
	return index < _shown_hp.size() and _shown_hp[index] > 0


## Vrai si le joueur ne doit pas savoir qui est là.
func conceals(index: int) -> bool:
	return _shown_hidden[index]


func _unhandled_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventScreenTouch and event.pressed and _camera != null:
		_camera.kill()
	if _gesture.handle(event):
		return
	var wheel: InputEventMouseButton = event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_around(wheel.position, WHEEL_RATIO if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_RATIO)


func _on_tapped(point: Vector2) -> void:
	var cell: Vector2i = state.grid.local_to_cell(to_local(point))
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
	for cell: Vector2i in _shown_corpses:
		# Couché, il reste visible dans les herbes, mais sous les pieds de qui s'y tient.
		order.append({"y": state.grid.cell_to_local(cell).y + (1.5 if state.entity_at(cell) == -1 else -0.5), "corpse": cell})
	for i: int in state.entities.size():
		if _is_shown(i):
			order.append({"y": _positions[i].y, "entity": i})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] < b["y"])
	for item: Dictionary in order:
		if item.has("entity"):
			_draw_token(item["entity"])
		elif item.has("corpse"):
			_draw_corpse(item["corpse"])
		else:
			_draw_terrain(item["cell"])
	for cell: Vector2i in _shown_steam:
		draw_colored_polygon(state.grid.cell_polygon(cell), COLOR_STEAM)
	for i: int in state.entities.size():
		if _is_shown(i):
			_draw_hp(i)
	if not _bolt.is_empty():
		draw_polyline(_bolt, COLOR_BOLT, 6.0, true)
	# Par-dessus toutes les barres, pour qu'aucune menace ne soit cachée.
	for i: int in state.entities.size():
		if _is_shown(i):
			_draw_marks(i)


func _is_shown(index: int) -> bool:
	return stands(index) and not _shown_hidden[index]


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
	if cell in danger:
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


## Le cadavre et les tours qu'il lui reste.
func _draw_corpse(cell: Vector2i) -> void:
	var at: Vector2 = state.grid.cell_to_local(cell)
	draw_texture(CORPSE, at - CORPSE.get_size() / 2.0)
	_draw_text(at + Vector2(24, -6), str(_shown_corpses[cell]), COLOR_CORPSE, FONT_SIZE, 6)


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
	var texture: Texture2D = entity.data.sprite
	var height: float = entity.data.sprite_height * (ELITE_SCALE if entity.elite else 1.0)
	var size: Vector2 = texture.get_size() * height / texture.get_height()
	draw_set_transform(at, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, size.x * 0.42, Color(0, 0, 0, 0.45 * alpha))
	var facing: float = _facing(entity, at)
	draw_set_transform(at, 0.0, Vector2(facing, 1.0))
	draw_texture_rect(texture, Rect2(Vector2(-size.x / 2.0, 6.0 - size.y), size), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)
	if entity.is_player:
		_draw_arm(at, facing, ArmPainter.unit(height), alpha)


func _draw_arm(at: Vector2, facing: float, unit: float, alpha: float) -> void:
	var targets: Array[Vector2] = []
	for point: Vector2 in _arm_targets:
		targets.append((point - at) * Vector2(facing, 1.0) / unit)
	ArmPainter.draw(self, _arm, Transform2D(0.0, Vector2(facing, 1.0) * unit, 0.0, at), ARM_IDLE if targets.is_empty() else targets,
		_arm_extension, alpha)


## 1 vers la droite, -1 vers la gauche. Les ennemis regardent le joueur, qui regarde sa cible ou l'ennemi le plus proche.
func _facing(entity: CombatEntity, at: Vector2) -> float:
	if not entity.is_player:
		return -1.0 if _positions[CombatState.PLAYER].x < at.x else 1.0
	var seen: Array[Vector2] = _arm_targets.slice(0, 1)
	if seen.is_empty():
		for i: int in range(1, state.entities.size()):
			if _is_shown(i) and (seen.is_empty() or _positions[i].distance_to(at) < seen[0].distance_to(at)):
				seen = [_positions[i]]
	return -1.0 if not seen.is_empty() and seen[0].x < at.x else 1.0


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


## Numéro de l'entité et ses états, dans le dos pour laisser voir la tête.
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
		# Un état qui fait passer son tour n'a pas de charges à compter.
		_draw_text(spot + Vector2(0, 7), "!" if status.skips_turn else str(statuses[status]), Color.WHITE, FONT_SIZE - 1, 0)
		row += 1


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


## Cadre de départ : le board entier s'il tient entre les commandes ou si un panneau le règle, sinon le joueur.
func frame() -> void:
	if _camera != null:
		_camera.kill()
	var whole: Vector2 = state.grid.bounds().get_center()
	if covered_width > 0.0:
		_set_view(whole, _whole_zoom())
	elif _whole_zoom() == 1.0:
		_set_view(whole, 1.0)
	else:
		_set_view(_positions[CombatState.PLAYER], 1.0)


## Ramène l'entité à l'écran si elle est au bord ou sous l'interface.
func follow_entity(index: int) -> void:
	var clear: Rect2 = get_viewport_rect().grow_individual(-HUD_SIDES, -HUD_TOP, -HUD_SIDES, -HUD_BOTTOM)
	if clear.has_point(to_global(_positions[index])):
		return
	if _camera != null:
		_camera.kill()
	_camera = create_tween()
	_camera.tween_method(func(point: Vector2) -> void: _set_view(point, _zoom), _focus, _positions[index], CAMERA_TIME)


func _view_center() -> Vector2:
	return (get_viewport_rect().size - Vector2(covered_width, 0)) / 2.0


## Grossissement qui montre tout le board, sans dépasser sa taille normale.
func _whole_zoom() -> float:
	var room: Vector2 = _view_center() * 2.0 - WHOLE_MARGIN * 2.0
	var ratio: Vector2 = room / state.grid.bounds().size
	return minf(1.0, minf(ratio.x, ratio.y))


func _zoom_around(point: Vector2, ratio: float) -> void:
	var fixed: Vector2 = to_local(point)
	var zoom: float = clampf(_zoom * ratio, _whole_zoom(), MAX_ZOOM)
	_set_view(fixed - (point - _view_center()) / zoom, zoom)


func _set_view(focus: Vector2, zoom: float) -> void:
	if state == null:
		return
	var limits: Rect2 = state.grid.bounds()
	_focus = focus.clamp(limits.position, limits.end)
	_zoom = zoom
	scale = Vector2.ONE * zoom
	position = _view_center() - _focus * zoom
