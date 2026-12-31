class_name BelieverEntity
extends Node2D

## Corrupted believer spawned in a zone; yields rewards and loot once purified.

signal purified(believer: BelieverEntity)

var zone_id: int = 1
var max_corruption_hp: float = 60.0
var corruption_hp: float = 60.0
var reward_gold: int = 15
var reward_faith: int = 8
var reward_materials: int = 1
var is_purified: bool = false

@onready var body_rect: ColorRect = $BodyRect
@onready var status_label: Label = $StatusLabel
@onready var hp_bar: ProgressBar = $HpBar


func setup(p_zone_id: int, hp_mult: float, reward_mult: float) -> void:
	zone_id = p_zone_id
	var cls := DataLoader.get_class_data("believer")
	var base_hp := float(cls.get("base_hp", 60.0))
	max_corruption_hp = maxf(10.0, base_hp * hp_mult)
	corruption_hp = max_corruption_hp
	reward_gold = int(round(float(cls.get("reward_gold", 15)) * reward_mult))
	reward_faith = int(round(float(cls.get("reward_faith", 8)) * reward_mult))
	reward_materials = maxi(1, int(round(0.8 * reward_mult)))
	is_purified = false
	_update_visuals()


func apply_purify(amount: float) -> bool:
	if is_purified:
		return false
	corruption_hp = maxf(0.0, corruption_hp - amount)
	_flash_hit()
	_update_visuals()
	if corruption_hp <= 0.0:
		is_purified = true
		_play_purified_effect()
		purified.emit(self)
		return true
	return false


func _update_visuals() -> void:
	if hp_bar != null:
		hp_bar.max_value = max_corruption_hp
		hp_bar.value = corruption_hp
	if body_rect != null and not is_purified:
		var ratio := corruption_hp / maxf(1.0, max_corruption_hp)
		body_rect.color = Color(0.58, 0.22, 0.36, 1.0).lerp(Color(0.92, 0.85, 0.45, 1.0), 1.0 - ratio)
	if status_label != null:
		status_label.text = "Đã tịnh" if is_purified else "Bị xâm lấn"


func _flash_hit() -> void:
	if body_rect == null:
		return
	var tween := create_tween()
	tween.tween_property(body_rect, "scale", Vector2(1.12, 1.12), 0.07)
	tween.tween_property(body_rect, "scale", Vector2.ONE, 0.1)


func _play_purified_effect() -> void:
	if body_rect != null:
		body_rect.color = Color(0.98, 0.92, 0.55, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)
