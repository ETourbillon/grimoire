class_name MapPanel
extends CanvasLayer
## Réglages du combat tiré au hasard, à côté du board : chaque changement le redessine aussitôt.

signal settings_changed
signal new_map_asked
signal closed

const WIDTH: float = 388.0

var _settings: FightSettings
var _encounter: EncounterData
## Monstres prévus par la run, à densité normale.
var _group_size: int = 0
var _size: StepGauge = StepGauge.new(FightSettings.SIZE_MIN, FightSettings.SIZE_MAX, FightSettings.SIZE_STEP)
var _enemies: StepGauge = StepGauge.new(FightSettings.ENEMIES_MIN, FightSettings.ENEMIES_MAX, FightSettings.PERCENT_STEP)
var _terrain: StepGauge = StepGauge.new(FightSettings.TERRAIN_MIN, FightSettings.TERRAIN_MAX, FightSettings.PERCENT_STEP)
var _power: StepGauge = StepGauge.new(FightSettings.POWER_MIN, FightSettings.POWER_MAX, FightSettings.PERCENT_STEP)

@onready var _gauges: VBoxContainer = $Panel/Box/Gauges
@onready var _number: Label = $Panel/Box/Number


func _ready() -> void:
	_add_gauge(_size, &"map_size")
	_add_gauge(_enemies, &"enemy_density")
	_add_gauge(_terrain, &"terrain_density")
	_add_gauge(_power, &"monster_power")
	$Panel/Box/NewMap.pressed.connect(new_map_asked.emit)
	$Panel/Box/Play.pressed.connect(func() -> void:
		hide()
		closed.emit())


func _add_gauge(gauge: StepGauge, setting: StringName) -> void:
	_gauges.add_child(gauge)
	gauge.changed.connect(func(value: int) -> void:
		_settings.set(setting, value)
		settings_changed.emit())


## Modifie directement `settings`.
func open(settings: FightSettings, encounter: EncounterData, group_size: int) -> void:
	_settings = settings
	_encounter = encounter
	_group_size = group_size
	show()


func refresh(fight_seed: int) -> void:
	_size.value = _settings.map_size
	_size.text = "Taille %d × %d" % [_settings.map_size, _settings.map_size]
	_enemies.value = _settings.enemy_density
	var count: int = _settings.enemy_count(_encounter, _group_size)
	_enemies.text = "Ennemis %d %% (%d)" % [_settings.enemy_density, count]
	_terrain.value = _settings.terrain_density
	_terrain.text = "Décor %d %%" % _settings.terrain_density
	_power.value = _settings.monster_power
	_power.text = "Force %d %%" % _settings.monster_power
	_number.text = "Carte n° %d. Un réglage relance ce combat depuis son début." % fight_seed
