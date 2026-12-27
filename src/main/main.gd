extends Node2D

@onready var _board: BoardView = $Board
@onready var _status: Label = $Ui/Status
@onready var _version: Label = $Ui/Version


func _ready() -> void:
	_version.text = "Version %s" % ProjectSettings.get_setting("application/config/version")
	_board.cell_tapped.connect(_on_cell_tapped)


func _on_cell_tapped(cell: Vector2i) -> void:
	_status.text = "Case %d, %d" % [cell.x, cell.y]
