extends TestSuite
## Ce qui permet de jouer sur une grande carte : gestes et ordre du tour.

const PROWLER: EntityData = preload("res://data/entities/prowler.tres")

var _heard: Array = []


func _gesture() -> TouchGesture:
	_heard.clear()
	var gesture: TouchGesture = TouchGesture.new()
	gesture.tapped.connect(func(_point: Vector2) -> void: _heard.append("touché"))
	gesture.dragged.connect(func(motion: Vector2) -> void: _heard.append(motion))
	gesture.pinched.connect(func(_center: Vector2, ratio: float) -> void: _heard.append(ratio))
	return gesture


func _touch(at: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	event.index = index
	return event


func _drag(to: Vector2, index: int = 0) -> InputEventScreenDrag:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.position = to
	event.index = index
	return event


func test_a_shaky_finger_still_taps() -> void:
	var gesture: TouchGesture = _gesture()
	for event: InputEvent in [_touch(Vector2.ZERO, true), _drag(Vector2(5, 0)), _touch(Vector2(5, 0), false)]:
		gesture.handle(event)
	check_eq(_heard, ["touché"])


func test_dragging_moves_without_tapping() -> void:
	var gesture: TouchGesture = _gesture()
	for event: InputEvent in [_touch(Vector2.ZERO, true), _drag(Vector2(40, 0)), _drag(Vector2(60, 0)), _touch(Vector2(60, 0), false)]:
		gesture.handle(event)
	check_eq(_heard, [Vector2(40, 0), Vector2(20, 0)])


func test_two_fingers_pinch() -> void:
	var gesture: TouchGesture = _gesture()
	for event: InputEvent in [_touch(Vector2.ZERO, true), _touch(Vector2(100, 0), true, 1), _drag(Vector2(200, 0), 1),
			_touch(Vector2(200, 0), false, 1), _touch(Vector2.ZERO, false)]:
		gesture.handle(event)
	check_eq(_heard, [2.0])


## De la plus petite rencontre à la plus grande, toutes les vignettes tiennent, dans l'ordre, sans les morts.
func test_turn_order_shows_everyone_standing() -> void:
	for enemies: int in [1, 7, 12, 36]:
		var board: BoardView = BoardView.new()
		board.state = CombatState.new()
		for _i: int in enemies + 2:
			board.state.entities.append(CombatEntity.new(PROWLER, Vector2i.ZERO, false))
			board._shown_hp.append(10)
			board._shown_hidden.append(false)
		board._shown_hp[1] = 0
		var order: TurnOrderView = TurnOrderView.new()
		order.size = Vector2(406, 120)
		order.follow(board)
		var slots: Dictionary[int, Rect2] = order.slots()
		check_eq(slots.keys(), [0] + range(2, enemies + 2), "ordre, %d ennemis" % enemies)
		for slot: Rect2 in slots.values():
			check_eq(Rect2(Vector2.ZERO, order.size).grow(0.1).encloses(slot), true, "dans la bande, %d ennemis" % enemies)
			check_eq(slot.size.x >= 24.0, true, "lisible, %d ennemis : %s" % [enemies, slot.size.x])
		order.free()
		board.free()
