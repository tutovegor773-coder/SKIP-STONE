extends Resource

@export_group("Launch")
@export_range(1.0, 40.0) var slowest := 9.5
@export_range(1.0, 40.0) var fastest := 32.5
@export_range(0.1, 8.0) var lift := 4.0
@export_range(0.0, 0.13) var spread := 0.129
@export var gravity := 9.81
@export var drag := 0.021
@export var min_spin := 22.0
@export var max_spin := 67.0

@export_group("Water contact")
@export var perfect_seconds := 0.068
@export var good_seconds := 0.16
@export var late_seconds := 0.084
@export var coast := 0.753
@export var tapped := 0.888
@export var perfect := 0.951
@export var stopping_speed := 5.85
@export var min_vertical := 1.48
@export var skip_limit := 42
@export var sink_seconds := 0.54
@export var wave_height := PackedFloat32Array([0.025, 0.038, 0.05, 0.019, 0.032])
@export var water_drag := PackedFloat32Array([0.0, 0.006, 0.012, -0.003, 0.003])

@export_group("Scoring")
@export var skip_points := 12
@export var good_bonus := 6
@export var perfect_bonus := 18
@export var combo_limit := 12
@export var starting_balance := 35
@export var location_prices := PackedInt32Array([0, 75, 135, 205, 290])
@export var stone_prices := PackedInt32Array([22, 46, 85, 145, 215])
@export var base_reward := 3
@export var meters_per_coin := 20.0
@export var daily_reward := 30
@export var streak_limit := 30
