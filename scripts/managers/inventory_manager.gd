class_name InventoryManager
extends Node

## Manages loot rolling, selling, equipping, and consumable usage via GameManager & DataLoader.

signal inventory_action(message: String)

const RARITY_COLORS := {
	"common": Color(0.85, 0.87, 0.9, 1.0),
	"uncommon": Color(0.45, 0.86, 0.56, 1.0),
	"rare": Color(0.98, 0.78, 0.28, 1.0)
}


func roll_zone_loot(zone_id: int) -> Array:
	var zone_data := DataLoader.get_zone_data(zone_id)
	var loot_chance_mult := float(GameManager.get_zone_modifiers(zone_id).get("loot_chance_mult", 1.0))
	return roll_loot_table(zone_data.get("loot_table", []), loot_chance_mult)


func roll_boss_loot(zone_id: int) -> Array:
	var boss_data := DataLoader.get_field_boss_data(zone_id)
	var loot_chance_mult := float(GameManager.get_zone_modifiers(zone_id).get("loot_chance_mult", 1.0))
	return roll_loot_table(boss_data.get("loot_table", []), loot_chance_mult)


## Rolls each entry of a loot table. chance_mult is multiplied into each chance (clamped at 0.95).
func roll_loot_table(loot_table: Variant, chance_mult: float = 1.0) -> Array:
	var drops: Array = []
	if typeof(loot_table) != TYPE_ARRAY:
		return drops
	for entry in (loot_table as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var chance := clampf(float(entry.get("chance", 0.0)) * chance_mult, 0.0, 0.95)
		if randf() <= chance:
			var item_id := str(entry.get("item_id", ""))
			if item_id.is_empty():
				continue
			var min_qty := maxi(1, int(entry.get("min_qty", 1)))
			var max_qty := maxi(min_qty, int(entry.get("max_qty", min_qty)))
			var qty := randi_range(min_qty, max_qty)
			drops.append({
				"item_id": item_id,
				"quantity": qty
			})
	return drops


func grant_loot_items(drops: Array) -> void:
	for drop in drops:
		if typeof(drop) != TYPE_DICTIONARY:
			continue
		var item_id := str(drop.get("item_id", ""))
		var qty := int(drop.get("quantity", 1))
		if not item_id.is_empty() and qty > 0:
			GameManager.add_item(item_id, qty)


func sell_item(item_id: String, quantity: int = 1) -> int:
	var item_data := DataLoader.get_item_data(item_id)
	if item_data.is_empty() or quantity <= 0:
		return 0
	if not GameManager.remove_item(item_id, quantity):
		return 0
	var unit_value := int(item_data.get("sell_value", 5))
	var total_gold := unit_value * quantity
	GameManager.add_resource("gold", total_gold)
	var item_name := str(item_data.get("name", item_id))
	inventory_action.emit("Đã bán %dx %s (+%d vàng)" % [quantity, item_name, total_gold])
	GameManager.save_game()
	return total_gold


func use_consumable(item_id: String, char_id: String, zone_manager: Node = null) -> bool:
	var item_data := DataLoader.get_item_data(item_id)
	if str(item_data.get("type", "")) != "consumable":
		return false
	var char_entry := GameManager.get_character(char_id)
	if char_entry.is_empty():
		return false
	var effect: Dictionary = item_data.get("effect", {})
	var restore_amt := float(effect.get("stamina_restore", 0.0))
	if restore_amt <= 0.0:
		return false
	if not GameManager.remove_item(item_id, 1):
		return false

	var eff := GameManager.get_character_effective_stats(char_id)
	var max_stam := float(eff.get("max_stamina", 100.0))
	var cur_stam := float(char_entry.get("stamina", 0.0))
	GameManager.set_character_stamina(char_id, minf(max_stam, cur_stam + restore_amt))
	if zone_manager != null and zone_manager.has_method("notify_character_stats_updated"):
		zone_manager.notify_character_stats_updated(char_id)

	var item_name := str(item_data.get("name", item_id))
	inventory_action.emit("Dùng %s (+%.0f thể lực)" % [item_name, restore_amt])
	GameManager.save_game()
	return true


func equip_item(item_id: String, char_id: String, zone_manager: Node = null) -> bool:
	var item_data := DataLoader.get_item_data(item_id)
	if str(item_data.get("type", "")) != "equipment":
		return false
	var char_entry := GameManager.get_character(char_id)
	if char_entry.is_empty():
		return false
	var equipped: Array = char_entry.get("equipped_items", [])
	if equipped.size() >= GameManager.MAX_EQUIP_SLOTS:
		inventory_action.emit("Đã đầy %d ô trang bị" % GameManager.MAX_EQUIP_SLOTS)
		return false
	if not GameManager.remove_item(item_id, 1):
		return false

	equipped.append(item_id)
	char_entry["equipped_items"] = equipped
	GameManager.characters_changed.emit(GameManager.characters)
	if zone_manager != null and zone_manager.has_method("notify_character_stats_updated"):
		zone_manager.notify_character_stats_updated(char_id)

	var item_name := str(item_data.get("name", item_id))
	var cls_name := str(DataLoader.get_class_data(str(char_entry.get("class", "nun"))).get("name", ""))
	inventory_action.emit("Đã trang bị %s cho %s (%s)" % [item_name, cls_name, char_id])
	GameManager.save_game()
	return true


func unequip_item(item_id: String, char_id: String, zone_manager: Node = null) -> bool:
	var char_entry := GameManager.get_character(char_id)
	if char_entry.is_empty():
		return false
	var equipped: Array = char_entry.get("equipped_items", [])
	var idx := equipped.find(item_id)
	if idx == -1:
		return false
	equipped.remove_at(idx)
	char_entry["equipped_items"] = equipped
	GameManager.add_item(item_id, 1)
	GameManager.characters_changed.emit(GameManager.characters)
	var unequip_name := str(DataLoader.get_item_data(item_id).get("name", item_id))
	var unequip_cls := str(DataLoader.get_class_data(str(char_entry.get("class", "nun"))).get("name", ""))
	inventory_action.emit("Đã tháo %s khỏi %s (%s)" % [unequip_name, unequip_cls, char_id])
	if zone_manager != null and zone_manager.has_method("notify_character_stats_updated"):
		zone_manager.notify_character_stats_updated(char_id)
	GameManager.save_game()
	return true


func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, Color.WHITE)
