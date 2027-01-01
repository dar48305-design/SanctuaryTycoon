class_name BelieverEntity
extends Node2D

## Corrupted believer spawned in a zone; wanders/flees from characters and yields rewards once purified.

signal purified(believer: BelieverEntity)

# Several corrupted patient types: different look, badge, HP and reward scaling.
const BELIEVER_TYPES := [
	{ "label": "Bị xâm lấn", "badge": "B", "body": Color(0.58, 0.22, 0.36, 1.0), "accent": Color(0.80, 0.34, 0.50, 1.0), "hp_mult": 1.0, "reward_mult": 1.0, "speed": 62.0 },
	{ "label": "Cuồng loạn", "badge": "C", "body": Color(0.48, 0.24, 0.62, 1.0), "accent": Color(0.74, 0.44, 0.88, 1.0), "hp_mult": 1.25, "reward_mult": 1.2, "speed": 78.0 },
	{ "label": "Bóng tối", "badge": "T", "body": Color(0.24, 0.20, 0.44, 1.0), "accent": Color(0.44, 0.38, 0.78, 1.0), "hp_mult": 1.55, "reward_mult": 1.45, "speed": 68.0 },
	{ "label": "Lạc lối", "badge": "L", "body": Color(0.62, 0.34, 0.18, 1.0), "accent": Color(0.88, 0.58, 0.30, 1.0), "hp_mult": 1.15, "reward_mult": 1.1, "speed": 92.0 }
]
const FLEE_RADIUS := 190.0

var zone_id: int = 1
var max_corruption_hp: float = 60.0
var corruption_hp: float = 60.0
var reward_gold: int = 15
var reward_faith: int = 8
var reward_materials: int = 1
var is_purified: bool = false
var type_index: int = 0
var type_label: String = "Bị xâm lấn"
var move_speed: float = 62.0

@onready var body_rect: ColorRect = $BodyRect
@onready var accent_rect: ColorRect = $BodyRect/AccentRect
@onready var badge_label: Label = $BodyRect/BadgeLabel
@onready var sprite: Sprite2D = $Sprite
@onready var status_label: Label = $StatusLabel
@onready var hp_bar: ProgressBar = $HpBar

var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_color: Color = Color(0.58, 0.22, 0.36, 1.0)
var _wander_target: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0


func setup(p_zone_id: int, hp_mult: float, reward_mult: float) -> void:
	zone_id = p_zone_id
	var cls := DataLoader.get_class_data("believer")
	var base_hp := float(cls.get("base_hp", 60.0))

	# Higher zones unlock stronger patient types.
	var type_pool := clampi(zone_id, 1, BELIEVER_TYPES.size() - 1)
	type_index = randi_range(0, type_pool)
	var type_data: Dictionary = BELIEVER_TYPES[type_index]
	type_label = str(type_data.get("label", "Bị xâm lấn"))
	move_speed = float(type_data.get("speed", 62.0))
	_base_color = type_data.get("body", Color(0.58, 0.22, 0.36, 1.0))

	max_corruption_hp = maxf(10.0, base_hp * hp_mult * float(type_data.get("hp_mult", 1.0)))
	corruption_hp = max_corruption_hp
	var total_reward_mult := reward_mult * float(type_data.get("reward_mult", 1.0))
	reward_gold = int(round(float(cls.get("reward_gold", 15)) * total_reward_mult))
	reward_faith = int(round(float(cls.get("reward_faith", 8)) * total_reward_mult))
	reward_materials = maxi(1, int(round(float(cls.get("reward_materials", 1.0)) * total_reward_mult)))
	is_purified = false
	_wander_target = position
	_wander_timer = 0.0
	_apply_local_sprite()
	_update_visuals()
	_apply_type_look(type_data)


func _apply_type_look(type_data: Dictionary) -> void:
	if badge_label != null:
		badge_label.text = str(type_data.get("badge", "B"))
	if accent_rect != null:
		accent_rect.color = type_data.get("accent", Color(0.8, 0.34, 0.5, 1.0))


func advance(delta: float, threats: Array, bounds: Rect2) -> void:
	if is_purified:
		return
	var nearest_pos := Vector2.ZERO
	var nearest_dist := INF
	for raw in threats:
		var threat_pos: Vector2 = raw
		var d := position.distance_to(threat_pos)
		if d < nearest_dist:
			nearest_dist = d
			nearest_pos = threat_pos

	if nearest_dist < FLEE_RADIUS and nearest_dist > 0.01:
		# Run away from the nearest character.
		var away := (position - nearest_pos).normalized()
		position = _clamp_to_bounds(position + away * move_speed * 1.35 * delta, bounds)
		_wander_timer = 0.0
		return

	_wander_timer -= delta
	if _wander_timer <= 0.0 or position.distance_to(_wander_target) < 14.0:
		_wander_timer = randf_range(1.8, 3.4)
		_wander_target = Vector2(
			randf_range(bounds.position.x, bounds.end.x),
			randf_range(bounds.position.y, bounds.end.y)
		)
	var to_target := _wander_target - position
	if to_target.length() > 4.0:
		position = _clamp_to_bounds(position + to_target.normalized() * move_speed * delta, bounds)


func _clamp_to_bounds(pos: Vector2, bounds: Rect2) -> Vector2:
	return Vector2(
		clampf(pos.x, bounds.position.x, bounds.end.x),
		clampf(pos.y, bounds.position.y, bounds.end.y)
	)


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
		body_rect.color = _base_color.lerp(Color(0.92, 0.85, 0.45, 1.0), 1.0 - ratio)
	if sprite != null and sprite.visible and not is_purified:
		var ratio := corruption_hp / maxf(1.0, max_corruption_hp)
		sprite.modulate = Color(0.85, 0.6, 0.72, 1.0).lerp(Color(1.0, 0.96, 0.75, 1.0), 1.0 - ratio)
	if status_label != null:
		status_label.text = "Đã tịnh" if is_purified else type_label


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
