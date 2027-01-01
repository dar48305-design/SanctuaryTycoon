class_name CharacterBase
extends Node2D

## Placeholder 2D character entity driven by StateMachine and synced with GameManager.

const CLASS_COLORS := {
	"nun": Color(0.32, 0.56, 0.92, 1.0),
	"saint": Color(0.95, 0.78, 0.28, 1.0),
	"priest": Color(0.68, 0.42, 0.88, 1.0)
}

const CLASS_BADGES := {
	"nun": "N",
	"saint": "S",
	"priest": "P"
}

const STATE_LABELS_VN := {
	"IDLE": "Chờ",
	"MOVE_TO_ZONE": "Ra bãi",
	"CHASE_ATTACK": "Chiến đấu",
	"COLLECT_LOOT": "Nhặt đồ",
	"RETURN_TO_CHURCH": "Về nhà thờ",
	"REST": "Nghỉ",
	"FLEE": "Bỏ chạy"
}

# Multiple placeholder avatars per class: each character id gets a stable palette (body + veil).
const NUN_AVATAR_VARIANTS := [
	{ "body": Color(0.32, 0.56, 0.92, 1.0), "accent": Color(0.86, 0.92, 1.0, 1.0) },
	{ "body": Color(0.24, 0.68, 0.74, 1.0), "accent": Color(0.82, 0.97, 0.98, 1.0) },
	{ "body": Color(0.45, 0.47, 0.90, 1.0), "accent": Color(0.93, 0.90, 1.0, 1.0) },
	{ "body": Color(0.62, 0.42, 0.86, 1.0), "accent": Color(0.96, 0.88, 1.0, 1.0) },
	{ "body": Color(0.86, 0.44, 0.66, 1.0), "accent": Color(1.0, 0.90, 0.95, 1.0) },
	{ "body": Color(0.28, 0.76, 0.56, 1.0), "accent": Color(0.86, 1.0, 0.92, 1.0) }
]
const SAINT_AVATAR_VARIANTS := [
	{ "body": Color(0.95, 0.78, 0.28, 1.0), "accent": Color(1.0, 0.97, 0.82, 1.0) },
	{ "body": Color(0.98, 0.62, 0.24, 1.0), "accent": Color(1.0, 0.94, 0.80, 1.0) },
	{ "body": Color(0.88, 0.84, 0.40, 1.0), "accent": Color(1.0, 1.0, 0.86, 1.0) }
]
const PRIEST_AVATAR_VARIANTS := [
	{ "body": Color(0.68, 0.42, 0.88, 1.0), "accent": Color(0.95, 0.90, 1.0, 1.0) },
	{ "body": Color(0.52, 0.36, 0.80, 1.0), "accent": Color(0.88, 0.84, 0.98, 1.0) },
	{ "body": Color(0.80, 0.48, 0.72, 1.0), "accent": Color(1.0, 0.90, 0.97, 1.0) }
]

const LOW_STAMINA_RATIO := 0.14
const LOW_HP_RATIO := 0.35
const ARRIVE_DISTANCE := 18.0

var char_id: String = ""
var class_id: String = "nun"
var level: int = 1
var star: int = 1
var assigned_zone: int = 0
var active_area: int = 0
var stamina: float = 100.0
var hp: float = 100.0
var target_believer: BelieverEntity = null
var pending_loot: Array = []
var world: Node = null
var is_focused: bool = false

var _state_label_text: String = "IDLE"
var _bounce_tween: Tween = null
var _focus_tween: Tween = null
var _base_sprite_scale: Vector2 = Vector2.ONE

@onready var body_rect: ColorRect = $BodyRect
@onready var accent_rect: ColorRect = $BodyRect/AccentRect
@onready var badge_label: Label = $BodyRect/BadgeLabel
@onready var sprite: Sprite2D = $Sprite
@onready var name_label: Label = $InfoLabel
@onready var hp_bar: ProgressBar = $HpBar
@onready var stamina_bar: ProgressBar = $StaminaBar
@onready var focus_ring: ReferenceRect = $FocusRing
@onready var state_machine: StateMachine = $StateMachine


func setup(p_char_id: String, p_world: Node) -> void:
	char_id = p_char_id
	world = p_world
	sync_from_save()
	active_area = assigned_zone
	_apply_visuals()
	if state_machine != null:
		state_machine.setup(self)
	_update_bars()


func sync_from_save() -> void:
	var entry := GameManager.get_character(char_id)
	if entry.is_empty():
		return
	class_id = str(entry.get("class", "nun"))
	level = maxi(1, int(entry.get("level", 1)))
	star = maxi(1, int(entry.get("star", 1)))
	assigned_zone = int(entry.get("current_zone", 0))
	var eff := get_effective_stats()
	var max_stam := float(eff.get("max_stamina", 100.0))
	var max_hp := float(eff.get("max_hp", 100.0))
	stamina = clampf(float(entry.get("stamina", max_stam)), 0.0, max_stam)
	hp = clampf(float(entry.get("hp", max_hp)), 0.0, max_hp)
	if hp <= 0.0:
		hp = max_hp
	_apply_visuals()
	_update_bars()


func on_zone_assigned(new_zone: int) -> void:
	assigned_zone = new_zone
	target_believer = null
	if state_machine == null:
		return
	if assigned_zone == 0:
		if active_area != 0:
			state_machine.transition_to("RETURN_TO_CHURCH")
		elif stamina < get_max_stamina() * 0.98 or get_hp_ratio() < 0.9:
			state_machine.transition_to("REST")
		else:
			state_machine.transition_to("IDLE")
	else:
		# Allow immediate dispatch when stamina >= 25% and HP is safe; otherwise finish resting first.
		if get_stamina_ratio() >= 0.25 and not is_hp_low():
			state_machine.transition_to("MOVE_TO_ZONE")


func _process(delta: float) -> void:
	if state_machine != null:
		state_machine.update(delta)


func get_effective_stats() -> Dictionary:
	var buff_zone := active_area if active_area > 0 else assigned_zone
	var priest_buff := GameManager.get_priest_buff_multiplier(buff_zone) if buff_zone > 0 else 1.0
	return GameManager.get_character_effective_stats(char_id, priest_buff)


func get_max_stamina() -> float:
	return maxf(1.0, float(get_effective_stats().get("max_stamina", 100.0)))


func get_max_hp() -> float:
	return maxf(1.0, float(get_effective_stats().get("max_hp", 100.0)))


func get_stamina_ratio() -> float:
	return stamina / get_max_stamina()


func get_hp_ratio() -> float:
	return hp / get_max_hp()


func is_stamina_low() -> bool:
	return get_stamina_ratio() <= LOW_STAMINA_RATIO


func is_hp_low() -> bool:
	return get_hp_ratio() <= LOW_HP_RATIO


func get_purify_range() -> float:
	return float(get_effective_stats().get("purify_range", 75.0))


func get_area_exit_point() -> Vector2:
	if world == null:
		return position
	if active_area == 0:
		return world.get_church_gate_point() as Vector2
	return world.get_zone_exit_point(active_area) as Vector2


func has_valid_target() -> bool:
	return is_instance_valid(target_believer) and not target_believer.is_purified and target_believer.zone_id == active_area


func has_pending_loot() -> bool:
	return not pending_loot.is_empty()


func move_toward_point(target_pos: Vector2, delta: float, speed_mult: float = 1.0) -> bool:
	var to_target := target_pos - position
	var dist := to_target.length()
	if dist <= ARRIVE_DISTANCE:
		position = target_pos
		return true
	var speed := float(get_effective_stats().get("move_speed", 180.0)) * speed_mult
	var step := minf(dist, speed * delta)
	position += to_target.normalized() * step
	return dist - step <= ARRIVE_DISTANCE


func consume_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	GameManager.set_character_stamina(char_id, stamina)
	_update_bars()


func restore_stamina(amount: float) -> void:
	stamina = minf(get_max_stamina(), stamina + amount)
	GameManager.set_character_stamina(char_id, stamina)
	_update_bars()


func restore_hp(amount: float) -> void:
	hp = minf(get_max_hp(), hp + amount)
	GameManager.set_character_hp(char_id, hp)
	_update_bars()


## Called by a monster attack. HP never drops to 0: at very low HP the character flees.
func take_damage(amount: float) -> void:
	if amount <= 0.0 or active_area == 0:
		return
	hp = maxf(1.0, hp - amount)
	GameManager.set_character_hp(char_id, hp)
	_update_bars()
	_flash_hit()


func set_focused(focused: bool) -> void:
	is_focused = focused
	if focus_ring == null:
		return
	focus_ring.visible = focused
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	_focus_tween = null
	if focused:
		_focus_tween = create_tween().set_loops()
		_focus_tween.tween_property(focus_ring, "modulate:a", 0.35, 0.5)
		_focus_tween.tween_property(focus_ring, "modulate:a", 1.0, 0.5)
	else:
		focus_ring.modulate.a = 1.0


func set_state_display(state_name: String) -> void:
	_state_label_text = state_name
	_update_info_label()


func get_state_label_vn() -> String:
	var key := get_state_name()
	return str(STATE_LABELS_VN.get(key, key))


func get_state_name() -> String:
	return state_machine.current_state_name if state_machine != null else _state_label_text


static func get_avatar_palette(p_class_id: String, p_char_id: String) -> Dictionary:
	var variants: Array = NUN_AVATAR_VARIANTS
	if p_class_id == "saint":
		variants = SAINT_AVATAR_VARIANTS
	elif p_class_id == "priest":
		variants = PRIEST_AVATAR_VARIANTS
	var idx := absi(p_char_id.hash()) % variants.size()
	return variants[idx] as Dictionary


func get_avatar_palette_local() -> Dictionary:
	return CharacterBase.get_avatar_palette(class_id, char_id)


func play_action_bounce() -> void:
	var target: Node = sprite if (sprite != null and sprite.visible) else body_rect
	if target == null:
		return
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	var base_scale: Vector2 = _base_sprite_scale if target == sprite else Vector2.ONE
	if target == sprite:
		sprite.scale = Vector2(base_scale.x * 1.16, base_scale.y * 0.88)
	else:
		body_rect.scale = Vector2(1.16, 0.88)
	_bounce_tween = create_tween()
	_bounce_tween.tween_property(target, "scale", base_scale, 0.18)


func _flash_hit() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.0, 0.45, 0.45, 1.0), 0.08)
	tween.tween_property(self, "modulate", Color.WHITE, 0.16)


func _apply_visuals() -> void:
	if body_rect == null:
		return
	var palette := CharacterBase.get_avatar_palette(class_id, char_id)
	body_rect.color = palette.get("body", Color(0.5, 0.5, 0.8, 1.0))
	if accent_rect != null:
		accent_rect.color = palette.get("accent", Color(0.95, 0.95, 1.0, 1.0))
	if badge_label != null:
		badge_label.text = str(CLASS_BADGES.get(class_id, "?"))

	if sprite != null:
		var tex := LocalAssetLoader.get_texture("sprites/%s.png" % class_id)
		if tex != null:
			sprite.texture = tex
			var max_dim := maxf(1.0, maxf(float(tex.get_width()), float(tex.get_height())))
			var s := 78.0 / max_dim
			_base_sprite_scale = Vector2(s, s)
			sprite.scale = _base_sprite_scale
			sprite.visible = true
			body_rect.visible = false
		else:
			sprite.visible = false
			body_rect.visible = true

	_update_info_label()


func _update_info_label() -> void:
	if name_label == null:
		return
	var cls_data := DataLoader.get_class_data(class_id)
	var cls_name := str(cls_data.get("name", class_id.capitalize()))
	var star_text := "*".repeat(clampi(star, 1, 7))
	name_label.text = "%s Lv.%d %s\n%s" % [cls_name, level, star_text, get_state_label_vn()]


func _update_bars() -> void:
	if hp_bar != null:
		hp_bar.max_value = get_max_hp()
		hp_bar.value = hp
	if stamina_bar != null:
		stamina_bar.max_value = get_max_stamina()
		stamina_bar.value = stamina
