class_name BelieverEntity
extends Node2D

## Corrupted believer (monster) spawned in a zone. It chases characters inside its zone,
## attacks them in range, and yields rewards + exp once purified.

signal purified(believer: BelieverEntity)

# Several corrupted patient types: different look, badge, HP, rewards, speed, aggro and damage.
const BELIEVER_TYPES := [
	{ "label": "Bị xâm lấn", "badge": "B", "body": Color(0.58, 0.22, 0.36, 1.0), "accent": Color(0.80, 0.34, 0.50, 1.0), "hp_mult": 1.0, "reward_mult": 1.0, "speed": 62.0, "aggro": 210.0, "damage": 5.0, "attack_interval": 1.25 },
	{ "label": "Cuồng loạn", "badge": "C", "body": Color(0.48, 0.24, 0.62, 1.0), "accent": Color(0.74, 0.44, 0.88, 1.0), "hp_mult": 1.25, "reward_mult": 1.2, "speed": 86.0, "aggro": 300.0, "damage": 7.0, "attack_interval": 1.05 },
	{ "label": "Bóng tối", "badge": "T", "body": Color(0.24, 0.20, 0.44, 1.0), "accent": Color(0.44, 0.38, 0.78, 1.0), "hp_mult": 1.55, "reward_mult": 1.45, "speed": 72.0, "aggro": 260.0, "damage": 10.0, "attack_interval": 1.35 },
	{ "label": "Lạc lối", "badge": "L", "body": Color(0.62, 0.34, 0.18, 1.0), "accent": Color(0.88, 0.58, 0.30, 1.0), "hp_mult": 1.15, "reward_mult": 1.1, "speed": 94.0, "aggro": 240.0, "damage": 6.0, "attack_interval": 0.95 }
]
const CHASE_SPEED_MULT := 1.2
const ATTACK_RANGE := 56.0

var zone_id: int = 1
var max_corruption_hp: float = 60.0
var corruption_hp: float = 60.0
var reward_gold: int = 15
var reward_faith: int = 8
var reward_materials: int = 1
var exp_reward: int = 12
var is_purified: bool = false
var type_index: int = 0
var type_label: String = "Bị xâm lấn"
var move_speed: float = 62.0
var aggro_radius: float = 210.0
var attack_damage: float = 5.0
var attack_interval: float = 1.2
var is_chasing: bool = false
var is_boss: bool = false
var boss_name: String = ""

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
var _attack_timer: float = 0.0
var _flash_tween: Tween = null


func setup(p_zone_id: int, hp_mult: float, reward_mult: float, damage_mult: float = 1.0) -> void:
	zone_id = p_zone_id
	is_boss = false
	boss_name = ""
	var cls := DataLoader.get_class_data("believer")
	var base_hp := float(cls.get("base_hp", 60.0))

	# Higher zones unlock stronger patient types.
	var type_pool := clampi(zone_id, 1, BELIEVER_TYPES.size() - 1)
	type_index = randi_range(0, type_pool)
	var type_data: Dictionary = BELIEVER_TYPES[type_index]
	type_label = str(type_data.get("label", "Bị xâm lấn"))
	move_speed = float(type_data.get("speed", 62.0))
	aggro_radius = float(type_data.get("aggro", 210.0))
	attack_interval = maxf(0.5, float(type_data.get("attack_interval", 1.2)))
	attack_damage = float(type_data.get("damage", 5.0)) * pow(maxf(0.5, hp_mult), 0.6) * maxf(0.5, damage_mult)
	_base_color = type_data.get("body", Color(0.58, 0.22, 0.36, 1.0))

	max_corruption_hp = maxf(10.0, base_hp * hp_mult * float(type_data.get("hp_mult", 1.0)))
	corruption_hp = max_corruption_hp
	var total_reward_mult := reward_mult * float(type_data.get("reward_mult", 1.0))
	reward_gold = int(round(float(cls.get("reward_gold", 15)) * total_reward_mult))
	reward_faith = int(round(float(cls.get("reward_faith", 8)) * total_reward_mult))
	reward_materials = maxi(1, int(round(float(cls.get("reward_materials", 1.0)) * total_reward_mult)))
	exp_reward = maxi(1, int(round(float(cls.get("reward_exp", 12)) * reward_mult * float(type_data.get("reward_mult", 1.0)))))
	is_purified = false
	is_chasing = false
	_attack_timer = 0.3
	_wander_target = position
	_wander_timer = 0.0
	_apply_local_sprite()
	_update_visuals()
	_apply_type_look(type_data)


## Field Boss: a big, tough version of the zone monster with large rewards.
func setup_boss(p_zone_id: int, boss_data: Dictionary, hp_mult: float, reward_mult: float, damage_mult: float = 1.0) -> void:
	zone_id = p_zone_id
	is_boss = true
	var cls := DataLoader.get_class_data("believer")
	var base_hp := float(cls.get("base_hp", 60.0))
	boss_name = str(boss_data.get("name", "Trùm hiện trường"))
	type_index = -1
	type_label = boss_name
	move_speed = float(boss_data.get("speed", 54.0))
	aggro_radius = float(boss_data.get("aggro", 400.0))
	attack_interval = maxf(0.5, float(boss_data.get("attack_interval", 1.4)))
	var zone_data := DataLoader.get_zone_data(p_zone_id)
	attack_damage = float(zone_data.get("monster_damage", 10.0)) * pow(maxf(0.5, hp_mult), 0.6) * maxf(0.5, damage_mult) * float(boss_data.get("damage_mult", 1.5))
	_base_color = _array_to_color(boss_data.get("body", [0.44, 0.12, 0.20]), Color(0.44, 0.12, 0.20, 1.0))

	var boss_hp_mult := maxf(1.0, float(boss_data.get("hp_mult", 8.0)))
	max_corruption_hp = maxf(10.0, base_hp * hp_mult * boss_hp_mult)
	corruption_hp = max_corruption_hp
	var total_reward_mult := reward_mult * float(boss_data.get("reward_mult", 8.0))
	reward_gold = int(round(float(cls.get("reward_gold", 15)) * total_reward_mult))
	reward_faith = int(round(float(cls.get("reward_faith", 8)) * total_reward_mult))
	reward_materials = maxi(1, int(round(float(cls.get("reward_materials", 1.0)) * total_reward_mult)))
	exp_reward = maxi(1, int(round(float(cls.get("reward_exp", 12)) * reward_mult * float(boss_data.get("exp_mult", 10.0)))))
	is_purified = false
	is_chasing = false
	_attack_timer = 0.4
	_wander_target = position
	_wander_timer = 0.0
	_apply_local_sprite()
	_apply_boss_look(boss_data)
	_update_visuals()


func _apply_boss_look(boss_data: Dictionary) -> void:
	if badge_label != null:
		badge_label.text = str(boss_data.get("badge", "V"))
	if accent_rect != null:
		accent_rect.color = _array_to_color(boss_data.get("accent", [0.95, 0.38, 0.38]), Color(0.95, 0.38, 0.38, 1.0))
	# Boss is drawn bigger (parent is Node2D, so scale is the size control).
	scale = Vector2(1.45, 1.45)
	if status_label != null:
		status_label.add_theme_font_size_override("font_size", 24)
		status_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 1.0))


func _array_to_color(raw: Variant, fallback: Color) -> Color:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 3:
		var a: Array = raw
		return Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	return fallback


func _apply_type_look(type_data: Dictionary) -> void:
	if badge_label != null:
		badge_label.text = str(type_data.get("badge", "B"))
	if accent_rect != null:
		accent_rect.color = type_data.get("accent", Color(0.8, 0.34, 0.5, 1.0))


## characters: CharacterBase nodes currently inside this zone. Bounds keep the monster inside its zone.
func advance(delta: float, characters: Array, bounds: Rect2) -> void:
	if is_purified:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)

	var target: CharacterBase = null
	var nearest_dist := INF
	for raw in characters:
		if not is_instance_valid(raw):
			continue
		var c := raw as CharacterBase
		if c == null:
			continue
		if c.active_area != zone_id or c.hp <= 0.0:
			continue
		var d := position.distance_to(c.position)
		if d < nearest_dist:
			nearest_dist = d
			target = c

	if target != null and nearest_dist <= aggro_radius:
		_set_chasing(true)
		if nearest_dist > ATTACK_RANGE:
			var dir := (target.position - position).normalized()
			position = _clamp_to_bounds(position + dir * move_speed * CHASE_SPEED_MULT * delta, bounds)
			_wander_timer = 0.0
			return
		# In attack range: hit the character. Never leaves the zone bounds.
		position = _clamp_to_bounds(position, bounds)
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			target.take_damage(attack_damage)
			_flash_attack()
		return

	_set_chasing(false)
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
		if is_purified:
			status_label.text = "Đã tịnh"
		elif is_boss:
			status_label.text = "TRÙM: %s" % boss_name
		else:
			status_label.text = "Đuổi theo" if is_chasing else type_label


func _set_chasing(value: bool) -> void:
	if is_chasing == value:
		return
	is_chasing = value
	_update_visuals()


func _flash_scale(peak: float, in_time: float, out_time: float) -> void:
	var target: Node = sprite if (sprite != null and sprite.visible) else body_rect
	if target == null:
		return
	var base_scale: Vector2 = _base_sprite_scale if target == sprite else Vector2.ONE
	# Kill the running tween first so rapid hits do not stack scale offsets.
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	target.scale = base_scale
	_flash_tween = create_tween()
	_flash_tween.tween_property(target, "scale", base_scale * peak, in_time)
	_flash_tween.tween_property(target, "scale", base_scale, out_time)


func _flash_hit() -> void:
	_flash_scale(1.12, 0.07, 0.1)


func _flash_attack() -> void:
	_flash_scale(1.22, 0.09, 0.14)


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
