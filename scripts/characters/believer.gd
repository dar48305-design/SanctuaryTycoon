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
@onready var sprite: Sprite2D = $Sprite
@onready var status_label: Label = $StatusLabel
@onready var hp_bar: ProgressBar = $HpBar

var _base_sprite_scale: Vector2 = Vector2.ONE


func setup(p_zone_id: int, hp_mult: float, reward_mult: float) -> void:
	zone_id = p_zone_id
	var cls := DataLoader.get_class_data("believer")
	var base_hp := float(cls.get("base_hp", 60.0))
	max_corruption_hp = maxf(10.0, base_hp * hp_mult)
	corruption_hp = max_corruption_hp
	reward_gold = int(round(float(cls.get("reward_gold", 15)) * reward_mult))
	reward_faith = int(round(float(cls.get("reward_faith", 8)) * reward_mult))
	reward_materials = maxi(1, int(round(float(cls.get("reward_materials", 1.0)) * reward_mult)))
	is_purified = false
	_apply_local_sprite()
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


func _apply_local_sprite() -> void:
	if sprite == null:
		return
	var tex := LocalAssetLoader.get_texture("sprites/believer.png")
	if tex != null:
		sprite.texture = tex
		var max_dim := maxf(1.0, maxf(float(tex.get_width()), float(tex.get_height())))
		var s := 64.0 / max_dim
		_base_sprite_scale = Vector2(s, s)
		sprite.scale = _base_sprite_scale
		sprite.visible = true
		if body_rect != null:
			body_rect.visible = false
	else:
		sprite.visible = false
		if body_rect != null:
			body_rect.visible = true


func _update_visuals() -> void:
	if hp_bar != null:
		hp_bar.max_value = max_corruption_hp
		hp_bar.value = corruption_hp
	if body_rect != null and not is_purified:
		var ratio := corruption_hp / maxf(1.0, max_corruption_hp)
		body_rect.color = Color(0.58, 0.22, 0.36, 1.0).lerp(Color(0.92, 0.85, 0.45, 1.0), 1.0 - ratio)
	if sprite != null and sprite.visible and not is_purified:
		var ratio := corruption_hp / maxf(1.0, max_corruption_hp)
		sprite.modulate = Color(0.85, 0.6, 0.72, 1.0).lerp(Color(1.0, 0.96, 0.75, 1.0), 1.0 - ratio)
	if status_label != null:
		status_label.text = "Đã tịnh" if is_purified else "Bị xâm lấn"


func _flash_hit() -> void:
	var target: Node = sprite if (sprite != null and sprite.visible) else body_rect
	if target == null:
		return
	var base_scale: Vector2 = _base_sprite_scale if target == sprite else Vector2.ONE
	var tween := create_tween()
	tween.tween_property(target, "scale", base_scale * 1.12, 0.07)
	tween.tween_property(target, "scale", base_scale, 0.1)


func _play_purified_effect() -> void:
	LocalAssetLoader.play_sfx("purify")
	if body_rect != null:
		body_rect.color = Color(0.98, 0.92, 0.55, 1.0)
	_spawn_purify_particles()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


func _spawn_purify_particles() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var fx := CPUParticles2D.new()
	fx.position = position
	fx.amount = 10
	fx.lifetime = 0.45
	fx.one_shot = true
	fx.explosiveness = 0.9
	fx.spread = 180.0
	fx.gravity = Vector2(0.0, -35.0)
	fx.initial_velocity_min = 45.0
	fx.initial_velocity_max = 115.0
	fx.scale_amount_min = 4.0
	fx.scale_amount_max = 7.0
	fx.color = Color(1.0, 0.9, 0.42, 1.0)
	parent_node.add_child(fx)
	fx.emitting = true
	var cleanup := fx.create_tween()
	cleanup.tween_interval(0.6)
	cleanup.tween_callback(fx.queue_free)
