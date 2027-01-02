class_name ZoneManager
extends Node

## Coordinates live simulation across Church (0) and Zones (1..3), character transfers, AoE purify, and loot drops.

signal loot_collected(zone_id: int, summary: String)
signal zone_stats_updated(zone_id: int, stats: Dictionary)
signal field_boss_spawned(zone_id: int, boss_name: String)
signal field_boss_defeated(zone_id: int, boss_name: String, summary: String)

const CHARACTER_SCENE := preload("res://scenes/characters/character.tscn")
const BELIEVER_SCENE := preload("res://scenes/characters/believer.tscn")

const ZONE_IDS := [1, 2, 3]
const ARENA_WIDTH := 960.0
const ARENA_HEIGHT := 760.0
const GATE_POINT := Vector2(480.0, 710.0)
const ENTRY_POINT := Vector2(480.0, 640.0)

var inventory_manager: InventoryManager = null

var _church_actor_layer: Node2D = null
var _zone_actor_layers: Dictionary = {}
var _zone_believer_layers: Dictionary = {}
var _zone_loot_layers: Dictionary = {}

var _spawners: Dictionary = {}
var _believers_by_zone: Dictionary = { 1: [], 2: [], 3: [] }
var _boss_by_zone: Dictionary = {}
var _characters_by_id: Dictionary = {}
var _is_initialized: bool = false


func configure_layers(
	p_church_actors: Node2D,
	p_zone_actor_layers: Dictionary,
	p_zone_believer_layers: Dictionary,
	p_zone_loot_layers: Dictionary,
	p_inventory_manager: InventoryManager
) -> void:
	_church_actor_layer = p_church_actors
	_zone_actor_layers = p_zone_actor_layers
	_zone_believer_layers = p_zone_believer_layers
	_zone_loot_layers = p_zone_loot_layers
	inventory_manager = p_inventory_manager

	if _is_initialized:
		return
	_is_initialized = true

	_setup_spawners()
	sync_roster()
	if not GameManager.characters_changed.is_connected(_on_characters_changed):
		GameManager.characters_changed.connect(_on_characters_changed)

	# Seed initial believers so each zone immediately feels alive when opened.
	for z_id in ZONE_IDS:
		var mods := GameManager.get_zone_modifiers(z_id)
		var hp_mult := float(mods.get("hp_mult", 1.0))
		var rw_mult := float(mods.get("reward_mult", 1.0))
		var dmg_mult := float(mods.get("monster_damage_mult", 1.0))
		_spawn_believer(z_id, hp_mult, rw_mult, dmg_mult)
		_spawn_believer(z_id, hp_mult, rw_mult, dmg_mult)


func _process(delta: float) -> void:
	if not _is_initialized:
		return
	for z_id in ZONE_IDS:
		_prune_believers(z_id)
		var spawner: WaveSpawner = _spawners.get(z_id, null)
		if spawner != null:
			var active_list: Array = _believers_by_zone.get(z_id, [])
			spawner.tick(delta, active_list.size())
		_update_believer_ai(z_id, delta)


func _update_believer_ai(zone_id: int, delta: float) -> void:
	var list: Array = _believers_by_zone.get(zone_id, [])
	if list.is_empty():
		return
	var chars: Array = []
	for c in _characters_by_id.values():
		if is_instance_valid(c) and (c as CharacterBase).active_area == zone_id:
			chars.append(c)
	var bounds := Rect2(70.0, 110.0, 820.0, 500.0)
	for b in list:
		if is_instance_valid(b):
			(b as BelieverEntity).advance(delta, chars, bounds)


func _setup_spawners() -> void:
	for z_id in ZONE_IDS:
		var spawner := WaveSpawner.new()
		spawner.name = "WaveSpawner_%d" % z_id
		add_child(spawner)
		spawner.setup(z_id)
		spawner.spawn_requested.connect(_on_spawn_requested)
		_spawners[z_id] = spawner


func _on_spawn_requested(zone_id: int, hp_mult: float, reward_mult: float, damage_mult: float) -> void:
	_spawn_believer(zone_id, hp_mult, reward_mult, damage_mult)


## Call after difficulty or density of a zone changed.
func refresh_zone_modifiers(zone_id: int) -> void:
	var spawner: WaveSpawner = _spawners.get(zone_id, null)
	if spawner != null:
		spawner.refresh()
	_emit_zone_stats(zone_id)


func _spawn_believer(zone_id: int, hp_mult: float, reward_mult: float, damage_mult: float = 1.0) -> void:
	var layer: Node2D = _zone_believer_layers.get(zone_id, null)
	if layer == null:
		return
	var believer := BELIEVER_SCENE.instantiate() as BelieverEntity
	if believer == null:
		return
	layer.add_child(believer)
	believer.position = _pick_believer_spawn_pos(zone_id)
	believer.setup(zone_id, hp_mult, reward_mult, damage_mult)
	var list: Array = _believers_by_zone.get(zone_id, [])
	list.append(believer)
	_believers_by_zone[zone_id] = list
	_emit_zone_stats(zone_id)


func _pick_believer_spawn_pos(zone_id: int) -> Vector2:
	var active_list: Array = _believers_by_zone.get(zone_id, [])
	var candidate := Vector2(ARENA_WIDTH * 0.5, 260.0)
	for _attempt in range(10):
		candidate = Vector2(
			randf_range(120.0, ARENA_WIDTH - 120.0),
			randf_range(120.0, ARENA_HEIGHT - 220.0)
		)
		var too_close := false
		for b in active_list:
			if is_instance_valid(b) and (b as Node2D).position.distance_to(candidate) < 95.0:
				too_close = true
				break
		if not too_close:
			return candidate
	return candidate


func _prune_believers(zone_id: int) -> void:
	var list: Array = _believers_by_zone.get(zone_id, [])
	var kept: Array = []
	var changed := false
	for b in list:
		if is_instance_valid(b) and not (b as BelieverEntity).is_purified:
			kept.append(b)
		else:
			changed = true
	if changed:
		_believers_by_zone[zone_id] = kept
		var boss: Variant = _boss_by_zone.get(zone_id, null)
		if boss != null and (not is_instance_valid(boss) or (boss as BelieverEntity).is_purified):
			_boss_by_zone.erase(zone_id)
		_emit_zone_stats(zone_id)


# --- Field Boss ---------------------------------------------------------------

func has_active_boss(zone_id: int) -> bool:
	var boss: Variant = _boss_by_zone.get(zone_id, null)
	return boss != null and is_instance_valid(boss) and not (boss as BelieverEntity).is_purified


func _spawn_field_boss(zone_id: int) -> void:
	if has_active_boss(zone_id):
		return
	var boss_data := DataLoader.get_field_boss_data(zone_id)
	if boss_data.is_empty():
		return
	var layer: Node2D = _zone_believer_layers.get(zone_id, null)
	if layer == null:
		return
	var boss := BELIEVER_SCENE.instantiate() as BelieverEntity
	if boss == null:
		return
	layer.add_child(boss)
	boss.position = Vector2(ARENA_WIDTH * 0.5, ARENA_HEIGHT * 0.45)
	var mods := GameManager.get_zone_modifiers(zone_id)
	boss.setup_boss(
		zone_id,
		boss_data,
		float(mods.get("hp_mult", 1.0)),
		float(mods.get("reward_mult", 1.0)),
		float(mods.get("monster_damage_mult", 1.0))
	)
	var list: Array = _believers_by_zone.get(zone_id, [])
	list.append(boss)
	_believers_by_zone[zone_id] = list
	_boss_by_zone[zone_id] = boss
	_spawn_floating_text(zone_id, boss.position, "TRÙM XUẤT HIỆN!")
	field_boss_spawned.emit(zone_id, str(boss_data.get("name", "Trùm")))
	_emit_zone_stats(zone_id)


## Called after a normal monster is purified. Spawns the boss when the kill goal is reached.
func _on_normal_kill(zone_id: int) -> void:
	var boss_data := DataLoader.get_field_boss_data(zone_id)
	if boss_data.is_empty():
		return
	var kills := GameManager.add_field_boss_kill(zone_id, 1)
	var need := maxi(1, int(boss_data.get("spawn_kills", 15)))
	if kills >= need and not has_active_boss(zone_id):
		_spawn_field_boss(zone_id)


func _on_field_boss_defeated(zone_id: int, boss: BelieverEntity) -> void:
	var summary := "+%dV +%dTN" % [boss.reward_gold, boss.reward_faith]
	GameManager.reset_field_boss_kills(zone_id)
	_boss_by_zone.erase(zone_id)
	field_boss_defeated.emit(zone_id, boss.boss_name, summary)


func sync_roster() -> void:
	var valid_ids: Array = []
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var char_id := str(entry.get("id", ""))
		if char_id.is_empty():
			continue
		valid_ids.append(char_id)
		if _characters_by_id.has(char_id):
			var existing: CharacterBase = _characters_by_id[char_id]
			if is_instance_valid(existing):
				var new_zone := int(entry.get("current_zone", 0))
				var old_zone := existing.assigned_zone
				existing.sync_from_save()
				if new_zone != old_zone:
					existing.on_zone_assigned(new_zone)
		else:
			_spawn_character(char_id, int(entry.get("current_zone", 0)))

	for z_id in ZONE_IDS:
		_emit_zone_stats(z_id)


func _spawn_character(char_id: String, start_area: int) -> void:
	var parent_layer := _get_actor_layer(start_area)
	if parent_layer == null:
		parent_layer = _church_actor_layer
		start_area = 0
	if parent_layer == null:
		return

	var char_node := CHARACTER_SCENE.instantiate() as CharacterBase
	if char_node == null:
		return
	parent_layer.add_child(char_node)
	char_node.position = get_church_rest_point(char_id) if start_area == 0 else get_zone_patrol_point(start_area, char_id)
	char_node.setup(char_id, self)
	char_node.active_area = start_area
	_characters_by_id[char_id] = char_node


func _on_characters_changed(_chars: Array) -> void:
	sync_roster()


func assign_character_zone(char_id: String, zone_id: int) -> bool:
	# GameManager emits characters_changed, so sync_roster() applies the new zone to the node once.
	var ok := GameManager.assign_character_zone(char_id, zone_id)
	if not ok:
		return false
	GameManager.save_game()
	return true


func notify_character_stats_updated(char_id: String) -> void:
	var node := get_character_node(char_id)
	if node != null:
		node.sync_from_save()


func get_character_node(char_id: String) -> CharacterBase:
	var node: Variant = _characters_by_id.get(char_id, null)
	if node != null and is_instance_valid(node):
		return node as CharacterBase
	return null


func transfer_character_to_area(character: CharacterBase, target_area: int) -> void:
	if character == null or not is_instance_valid(character):
		return
	var target_layer := _get_actor_layer(target_area)
	if target_layer == null:
		return
	var prev_area := character.active_area
	if prev_area != target_area and character.has_pending_loot():
		while not character.pending_loot.is_empty():
			var pkt: Dictionary = character.pending_loot.pop_front()
			collect_loot_packet(character, prev_area, pkt)
	if character.get_parent() != target_layer:
		if character.get_parent() != null:
			character.get_parent().remove_child(character)
		target_layer.add_child(character)
	character.active_area = target_area
	character.target_believer = null
	character.position = ENTRY_POINT
	_emit_zone_stats(prev_area)
	_emit_zone_stats(target_area)


func find_nearest_believer(zone_id: int, from_pos: Vector2) -> BelieverEntity:
	var list: Array = _believers_by_zone.get(zone_id, [])
	var nearest: BelieverEntity = null
	var best_dist := INF
	for b in list:
		if not is_instance_valid(b):
			continue
		var believer := b as BelieverEntity
		if believer.is_purified:
			continue
		var dist := from_pos.distance_to(believer.position)
		if dist < best_dist:
			best_dist = dist
			nearest = believer
	return nearest


func apply_purify_pulse(
	character: CharacterBase,
	zone_id: int,
	primary_target: BelieverEntity,
	damage: float,
	aoe_radius: float
) -> int:
	if not is_instance_valid(primary_target):
		return 0

	var targets: Array = [primary_target]
	if aoe_radius > 0.0:
		_spawn_aoe_pulse(zone_id, primary_target.position, aoe_radius, character.class_id)
		var list: Array = _believers_by_zone.get(zone_id, [])
		for b in list:
			if not is_instance_valid(b) or b == primary_target:
				continue
			var other := b as BelieverEntity
			if not other.is_purified and other.position.distance_to(primary_target.position) <= aoe_radius:
				targets.append(other)

	var purified_count := 0
	for t in targets:
		var believer := t as BelieverEntity
		var exp_gain := believer.exp_reward
		var believer_pos: Vector2 = believer.position
		var did_purify := believer.apply_purify(damage)
		if did_purify:
			purified_count += 1
			var spawner: WaveSpawner = _spawners.get(zone_id, null)
			if spawner != null:
				spawner.register_purified()
			var was_boss := believer.is_boss
			if was_boss:
				_queue_boss_loot_drop(character, zone_id, believer)
			else:
				_queue_loot_drop(character, zone_id, believer)
			if exp_gain > 0:
				GameManager.add_character_exp(character.char_id, float(exp_gain))
				character.sync_from_save()
				_spawn_floating_text(zone_id, believer_pos, "+%d EXP" % exp_gain)
			if was_boss:
				_on_field_boss_defeated(zone_id, believer)
			else:
				_on_normal_kill(zone_id)

	if purified_count > 0:
		GameManager.add_quest_progress("purify", purified_count)
		_prune_believers(zone_id)
		_emit_zone_stats(zone_id)
	return purified_count


func _spawn_aoe_pulse(zone_id: int, center: Vector2, radius: float, class_id: String) -> void:
	var layer: Node2D = _zone_loot_layers.get(zone_id, null)
	if layer == null:
		return
	var ring := ColorRect.new()
	var base_color := Color(0.98, 0.84, 0.32, 0.35) if class_id == "saint" else Color(0.74, 0.48, 0.96, 0.30)
	var diameter := radius * 1.4
	ring.color = base_color
	ring.size = Vector2(diameter, diameter)
	ring.position = center - Vector2(diameter * 0.5, diameter * 0.5)
	ring.pivot_offset = Vector2(diameter * 0.5, diameter * 0.5)
	ring.scale = Vector2(0.35, 0.35)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ring)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE, 0.28)
	tw.tween_property(ring, "modulate:a", 0.0, 0.30)
	tw.set_parallel(false)
	tw.tween_callback(ring.queue_free)


func _queue_loot_drop(character: CharacterBase, zone_id: int, believer: BelieverEntity) -> void:
	var dropped_items: Array = []
	if inventory_manager != null:
		dropped_items = inventory_manager.roll_zone_loot(zone_id)

	var marker := _create_loot_marker(zone_id, believer.position)
	var packet := {
		"position": believer.position,
		"gold": believer.reward_gold,
		"faith": believer.reward_faith,
		"materials": believer.reward_materials,
		"items": dropped_items,
		"marker": marker
	}
	character.pending_loot.append(packet)


func _queue_boss_loot_drop(character: CharacterBase, zone_id: int, believer: BelieverEntity) -> void:
	var dropped_items: Array = []
	if inventory_manager != null:
		dropped_items = inventory_manager.roll_boss_loot(zone_id)
	var marker := _create_loot_marker(zone_id, believer.position)
	var packet := {
		"position": believer.position,
		"gold": believer.reward_gold,
		"faith": believer.reward_faith,
		"materials": believer.reward_materials,
		"items": dropped_items,
		"marker": marker
	}
	character.pending_loot.append(packet)


func _create_loot_marker(zone_id: int, pos: Vector2) -> Node2D:
	var layer: Node2D = _zone_loot_layers.get(zone_id, null)
	if layer == null:
		return null
	var root := Node2D.new()
	root.position = pos
	var rect := ColorRect.new()
	rect.color = Color(0.98, 0.85, 0.25, 1.0)
	rect.size = Vector2(28.0, 28.0)
	rect.position = Vector2(-14.0, -14.0)
	root.add_child(rect)
	var lbl := Label.new()
	lbl.text = "+"
	lbl.position = Vector2(-10.0, -16.0)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(0.15, 0.1, 0.05, 1.0))
	root.add_child(lbl)
	layer.add_child(root)
	return root


func collect_loot_packet(_character: CharacterBase, zone_id: int, packet: Dictionary) -> void:
	var marker: Variant = packet.get("marker", null)
	if marker != null and is_instance_valid(marker):
		(marker as Node).queue_free()

	var church_mult := GameManager.get_church_reward_multiplier()
	var gold := int(round(float(packet.get("gold", 0)) * church_mult))
	var faith := int(round(float(packet.get("faith", 0)) * church_mult))
	var mats := int(round(float(packet.get("materials", 0)) * church_mult))
	var items: Array = packet.get("items", [])

	GameManager.add_resource("gold", gold)
	GameManager.add_resource("faith", faith)
	GameManager.add_resource("materials", mats)
	if gold > 0:
		GameManager.add_quest_progress("gold_earned", gold)
	if inventory_manager != null and not items.is_empty():
		inventory_manager.grant_loot_items(items)

	var summary := "+%dV +%dTN +%dNL" % [gold, faith, mats]
	if not items.is_empty():
		summary += " (+%d đồ)" % items.size()
	var loot_pos: Vector2 = packet.get("position", GATE_POINT)
	_spawn_floating_text(zone_id, loot_pos, summary)
	LocalAssetLoader.play_sfx("loot")
	loot_collected.emit(zone_id, summary)


func _spawn_floating_text(zone_id: int, pos: Vector2, text: String) -> void:
	var layer: Node2D = _zone_loot_layers.get(zone_id, null)
	if layer == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos + Vector2(-70.0, -34.0)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45, 1.0))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 56.0, 0.9)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9)
	tw.set_parallel(false)
	tw.tween_callback(lbl.queue_free)


func get_church_rest_point(char_id: String) -> Vector2:
	var idx := 0
	for entry in GameManager.characters:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == char_id:
			break
		idx += 1
	var col := idx % 4
	var row := int(idx / 4)
	var x := 180.0 + float(col) * 200.0
	var y := 240.0 + float(row) * 180.0
	return Vector2(clampf(x, 120.0, ARENA_WIDTH - 120.0), clampf(y, 180.0, 560.0))


func get_church_gate_point() -> Vector2:
	return GATE_POINT


func get_zone_exit_point(_zone_id: int) -> Vector2:
	return GATE_POINT


func get_zone_patrol_point(_zone_id: int, char_id: String) -> Vector2:
	var h := absi(char_id.hash()) % 5
	var x := 180.0 + float(h) * 150.0
	return Vector2(clampf(x, 140.0, ARENA_WIDTH - 140.0), 380.0)


func get_zone_stats(zone_id: int) -> Dictionary:
	var spawner: WaveSpawner = _spawners.get(zone_id, null)
	var believers: Array = _believers_by_zone.get(zone_id, [])
	var char_count := 0
	for c in _characters_by_id.values():
		if is_instance_valid(c) and (c as CharacterBase).assigned_zone == zone_id:
			char_count += 1
	return {
		"wave": spawner.wave_number if spawner != null else 1,
		"believers": believers.size(),
		"purified": spawner.total_purified if spawner != null else 0,
		"characters": char_count,
		"max_believers": spawner.max_believers if spawner != null else 0,
		"difficulty": GameManager.get_zone_difficulty(zone_id),
		"density": GameManager.get_zone_density(zone_id),
		"boss_active": has_active_boss(zone_id),
		"boss_name": str(DataLoader.get_field_boss_data(zone_id).get("name", "")),
		"boss_kills": GameManager.get_field_boss_kills(zone_id),
		"boss_kills_needed": maxi(1, int(DataLoader.get_field_boss_data(zone_id).get("spawn_kills", 15)))
	}


func _get_actor_layer(area_id: int) -> Node2D:
	if area_id == 0:
		return _church_actor_layer
	return _zone_actor_layers.get(area_id, null)


func _emit_zone_stats(zone_id: int) -> void:
	if not ZONE_IDS.has(zone_id):
		return
	zone_stats_updated.emit(zone_id, get_zone_stats(zone_id))
