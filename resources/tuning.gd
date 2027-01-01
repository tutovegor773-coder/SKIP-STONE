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
@export var wave_height := PackedFloat32Array([0.025, 0.038, 0.05, 0.019, 0.032, 0.028])
@export var water_drag := PackedFloat32Array([0.0, 0.006, 0.012, -0.003, 0.003, 0.002])
@export_range(100.0, 800.0) var course_length := 800.0

@export_group("Stone Surf")
@export_range(0.1, 0.15) var surf_buffer := 0.135
@export_range(0.02, 0.12) var surf_hold := 0.075
@export_range(0.05, 0.3) var surf_enter := 0.12
@export_range(0.0, 0.04) var surf_ride_height := 0.018
@export_range(1.0, 2.2) var surf_multiplier := 2.2
@export_range(35.0, 65.0) var surf_speed_limit := 52.0
@export_range(3.0, 12.0) var surf_min_speed := 5.2
@export_range(2.0, 3.0) var surf_ramp := 2.5
@export_range(1.0, 4.0) var surf_seconds := 4.0
@export_range(0.0, 0.4) var surf_recharge := 0.115
@export_range(0.05, 0.4) var surf_min_charge := 0.15
@export_range(0.0, 2.0) var surf_cooldown := 0.45
@export_range(5, 12) var surf_limit := 8
@export_range(0.7, 1.0) var surf_retention := 0.95
@export_range(1.5, 4.0) var surf_jump := 2.45
@export_range(0.0, 4.0) var surf_jump_bonus := 2.8

@export_group("Scoring")
@export var skip_points := 12
@export var good_bonus := 6
@export var perfect_bonus := 18
@export var combo_limit := 12
@export var starting_balance := 35
@export var location_prices := PackedInt32Array([0, 75, 135, 205, 290, 0])
@export var stone_prices := PackedInt32Array([22, 46, 85, 145, 215])
@export var base_reward := 3
@export var meters_per_coin := 20.0
@export var daily_reward := 30
@export var streak_limit := 30
