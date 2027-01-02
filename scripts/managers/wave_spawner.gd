class_name WaveSpawner
extends Node

## Timer-driven corrupted believer spawner configured by res://data/zones.json.

signal spawn_requested(zone_id: int, hp_mult: float, reward_mult: float, damage_mult: float)

const BELIEVERS_PER_WAVE := 5
## Wave difficulty keeps growing within a session; HP and reward both scale with it.
const WAVE_SCALE_STEP := 0.08

var zone_id: int = 1
var spawn_interval: float = 4.0
var max_believers: int = 4
var corruption_hp_mult: float = 1.0
var reward_mult: float = 1.0
var monster_damage_mult: float = 1.0

var wave_number: int = 1
var total_purified: int = 0
var active_count: int = 0

var _spawn_timer: float = 0.0
var _initialized: bool = false


func setup(p_zone_id: int) -> void:
	zone_id = p_zone_id
	refresh()
	wave_number = 1
	total_purified = 0
	active_count = 0
	_spawn_timer = 0.2
	_initialized = true


## Re-reads zone data combined with the saved difficulty and density.
func refresh() -> void:
	var mods: Dictionary = GameManager.get_zone_modifiers(zone_id)
	spawn_interval = maxf(0.8, float(mods.get("spawn_interval", 4.0)))
	max_believers = maxi(1, int(mods.get("max_believers", 4)))
	corruption_hp_mult = maxf(0.5, float(mods.get("hp_mult", 1.0)))
	reward_mult = maxf(0.5, float(mods.get("reward_mult", 1.0)))
	monster_damage_mult = maxf(0.5, float(mods.get("monster_damage_mult", 1.0)))


func tick(delta: float, current_active: int) -> void:
	if not _initialized:
		return
	active_count = current_active
	if active_count >= max_believers:
		_spawn_timer = minf(_spawn_timer, spawn_interval * 0.5)
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		var wave_scale := 1.0 + float(wave_number - 1) * WAVE_SCALE_STEP
		# Reward grows with the wave too, so tougher waves are worth fighting.
		spawn_requested.emit(zone_id, corruption_hp_mult * wave_scale, reward_mult * wave_scale, monster_damage_mult)


func register_purified() -> void:
	total_purified += 1
	wave_number = 1 + int(total_purified / BELIEVERS_PER_WAVE)
