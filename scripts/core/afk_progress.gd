class_name AfkProgress
extends RefCounted

## Offline / time-skip simulation: follows the live loop (characters on zones purify
## monsters, rest, purify again) and adds gold, faith, materials, items and exp.

const MAX_OFFLINE_SECONDS := 12.0 * 3600.0
const BELIEVER_AVG_HP_MULT := 1.25
const BELIEVER_AVG_REWARD_MULT := 1.2
const BASE_EXP_PER_KILL := 12.0
const MIN_SECONDS := 30.0
# Monster threat model for offline simulation (matches BelieverEntity averages).
const BELIEVER_AVG_DAMAGE := 7.0
const BELIEVER_AVG_ATTACK_INTERVAL := 1.15
const BELIEVER_AVG_ATTACKERS := 1.5
const HP_FLEE_RATIO := 0.35
const HP_REST_TARGET_RATIO := 0.9
const FLEE_EXTRA_TIME := 4.0


static func simulate(seconds: float, apply: bool = true) -> Dictionary:
	var summary := {
		"seconds": seconds,
		"gold": 0,
		"faith": 0,
		"materials": 0,
		"items": {},
		"exp": 0,
		"levels": 0,
		"stars": 0,
		"kills": 0,
		"characters": 0
	}
	if seconds < MIN_SECONDS:
		return summary
	var gm: Node = _gm()
	if gm == null:
		return summary

	var unlocked: Array = gm.unlocked_zones
	var auto_dispatch := bool((gm.meta as Dictionary).get("auto_dispatch", false))
	var entries: Array = gm.characters

	var assign: Dictionary = {}
	var zone_counts: Dictionary = {}
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var zid := int((entry as Dictionary).get("current_zone", 0))
		if zid > 0 and unlocked.has(zid):
			var cid := str((entry as Dictionary).get("id", ""))
			assign[cid] = zid
			zone_counts[zid] = int(zone_counts.get(zid, 0)) + 1

	if auto_dispatch:
		for entry in entries:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var cid := str((entry as Dictionary).get("id", ""))
			if assign.has(cid):
				continue
			if int((entry as Dictionary).get("current_zone", 0)) != 0:
				continue
			var best := -1
			var best_cnt := 9999
			for zid_raw in unlocked:
				var zid := int(zid_raw)
				var cnt := int(zone_counts.get(zid, 0))
				if cnt < best_cnt:
					best_cnt = cnt
					best = zid
			if best > 0:
				assign[cid] = best
				zone_counts[best] = best_cnt + 1

	var dl: Node = _autoload("DataLoader")
	if dl == null:
		return summary
	var believer_cls: Dictionary = dl.get_class_data("believer")
	var base_hp := float(believer_cls.get("base_hp", 60.0))
	var base_gold := float(believer_cls.get("reward_gold", 15))
	var base_faith := float(believer_cls.get("reward_faith", 8))
	var base_mats := float(believer_cls.get("reward_materials", 1))
	var base_exp := float(believer_cls.get("reward_exp", BASE_EXP_PER_KILL))
	var church_mult: float = float(gm.get_church_reward_multiplier())

	var total_gold := 0.0
	var total_faith := 0.0
	var total_mats := 0.0
	var total_exp := 0.0
	var item_expected: Dictionary = {}
	var exp_by_char: Dictionary = {}

	for cid_raw in assign.keys():
		var cid := str(cid_raw)
		var zid := int(assign[cid])
		var zone_data: Dictionary = dl.get_zone_data(zid)
		if zone_data.is_empty():
			continue
		var mods: Dictionary = gm.get_zone_modifiers(zid)
		var reward_mult := float(mods.get("reward_mult", 1.0))
		var hp_mult := float(mods.get("hp_mult", 1.0))
		var kill_rate_mult := float(mods.get("kill_rate_mult", 1.0))
		var loot_chance_mult := float(mods.get("loot_chance_mult", 1.0))
		var eff: Dictionary = gm.get_character_effective_stats(cid, gm.get_priest_buff_multiplier(zid))
		if eff.is_empty():
			continue

		var power := maxf(1.0, float(eff.get("purify_power", 15.0)))
		var dps := power
		if float(eff.get("aoe_radius", 0.0)) > 0.0:
			dps *= 1.45
		var avg_hp := base_hp * hp_mult * BELIEVER_AVG_HP_MULT
		var kill_time := maxf(0.8, avg_hp / dps)
		var max_hp := maxf(1.0, float(eff.get("max_hp", 100.0)))
		# Incoming damage per second from the zone's monsters (same formula as BelieverEntity).
		var monster_dps := BELIEVER_AVG_DAMAGE * pow(maxf(0.5, hp_mult), 0.6) * float(mods.get("monster_damage_mult", 1.0)) / BELIEVER_AVG_ATTACK_INTERVAL * BELIEVER_AVG_ATTACKERS
		var hp_budget := max_hp * (1.0 - HP_FLEE_RATIO)
		var hp_active_time := hp_budget / maxf(0.01, monster_dps)
		var max_stam := maxf(1.0, float(eff.get("max_stamina", 100.0)))
		var rest_rate := maxf(1.0, float(eff.get("rest_rate", 14.0)))
		var drain := float(zone_data.get("stamina_drain_per_purify", 12.0))
		# Live loop drains about 0.28 * drain every 0.55s attack.
		var stam_per_kill := maxf(2.0, kill_time / 0.55 * drain * 0.28)
		var kills_per_bar := maxf(1.0, max_stam / stam_per_kill)
		var active_time := kills_per_bar * kill_time
		# A weak character flees at low HP before the stamina bar is empty.
		var active_limit := minf(active_time, hp_active_time)
		var hp_limited := hp_active_time < active_time
		var heal_time := max_hp * (HP_REST_TARGET_RATIO - HP_FLEE_RATIO) / maxf(1.0, rest_rate * 0.8)
		var rest_time := max_stam / rest_rate
		if hp_limited:
			rest_time = maxf(rest_time, heal_time) + FLEE_EXTRA_TIME
		var cycle := maxf(1.0, active_limit + rest_time)

		var full_cycles: float = floor(seconds / cycle)
		var kills_f: float = full_cycles * (active_limit / kill_time)
		var leftover: float = seconds - full_cycles * cycle
		kills_f += floor(minf(leftover, active_limit) / kill_time)

		# Extra helpers share one zone: small penalty so stacking is not free.
		var n_chars := int(zone_counts.get(zid, 1))
		kills_f *= 1.0 / (1.0 + 0.15 * float(n_chars - 1))
		# Higher density means more monsters reachable in the same time.
		kills_f *= kill_rate_mult
		var kills_done: float = floor(kills_f)
		if kills_done <= 0.0:
			continue

		summary["kills"] = int(summary["kills"]) + int(kills_done)
		summary["characters"] = int(summary["characters"]) + 1

		var reward_scale: float = kills_done * BELIEVER_AVG_REWARD_MULT
		total_gold += reward_scale * base_gold * reward_mult * church_mult
		total_faith += reward_scale * base_faith * reward_mult * church_mult
		total_mats += reward_scale * base_mats * reward_mult * church_mult
		total_exp += reward_scale * base_exp * reward_mult

		var loot_table: Variant = zone_data.get("loot_table", [])
		if typeof(loot_table) == TYPE_ARRAY:
			for drop in (loot_table as Array):
				if typeof(drop) != TYPE_DICTIONARY:
					continue
				var item_id := str((drop as Dictionary).get("item_id", ""))
				if item_id.is_empty():
					continue
				var chance := clampf(float((drop as Dictionary).get("chance", 0.0)) * loot_chance_mult, 0.0, 0.95)
				var min_q := float((drop as Dictionary).get("min_qty", 1))
				var max_q := float((drop as Dictionary).get("max_qty", 1))
				var avg_q := (min_q + max_q) * 0.5
				item_expected[item_id] = float(item_expected.get(item_id, 0.0)) + kills_done * chance * avg_q

		exp_by_char[cid] = reward_scale * base_exp * reward_mult

	var final_items: Dictionary = {}
	for item_id_raw in item_expected.keys():
		var item_id := str(item_id_raw)
		var expect_qty := float(item_expected[item_id])
		var qty := int(floor(expect_qty))
		if randf() < (expect_qty - float(qty)):
			qty += 1
		if qty > 0:
			final_items[item_id] = qty

	summary["gold"] = int(round(total_gold))
	summary["faith"] = int(round(total_faith))
	summary["materials"] = int(round(total_mats))
	summary["items"] = final_items
	summary["exp"] = int(round(total_exp))

	if not apply:
		return summary

	if int(summary["gold"]) > 0:
		gm.add_resource("gold", int(summary["gold"]))
	if int(summary["faith"]) > 0:
		gm.add_resource("faith", int(summary["faith"]))
	if int(summary["materials"]) > 0:
		gm.add_resource("materials", int(summary["materials"]))
	for item_id_raw in final_items.keys():
		gm.add_item(str(item_id_raw), int(final_items[item_id_raw]))
	for cid_raw in exp_by_char.keys():
		var exp_amount := float(exp_by_char[cid_raw])
		if exp_amount < 1.0:
			continue
		var res: Dictionary = gm.add_character_exp(str(cid_raw), exp_amount)
		summary["levels"] = int(summary["levels"]) + int(res.get("levels", 0))
		summary["stars"] = int(summary["stars"]) + int(res.get("stars", 0))
	if int(summary["kills"]) > 0:
		gm.add_quest_progress("purify", int(summary["kills"]))
	if int(summary["gold"]) > 0:
		gm.add_quest_progress("gold_earned", int(summary["gold"]))
	if auto_dispatch:
		# Auto-dispatch only moves characters on the map; it must not farm the
		# daily "dispatch" quest while the app is closed.
		var moved := false
		for entry in entries:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var cid := str((entry as Dictionary).get("id", ""))
			if not assign.has(cid):
				continue
			if int((entry as Dictionary).get("current_zone", 0)) == 0:
				(entry as Dictionary)["current_zone"] = int(assign[cid])
				moved = true
		if moved:
			gm.characters_changed.emit(gm.characters)
	gm.mark_dirty()
	return summary


static func format_duration(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	var hours := int(total / 3600)
	var minutes := int((total % 3600) / 60)
	var secs := total % 60
	if hours > 0:
		return "%dg %02dp" % [hours, minutes]
	if minutes > 0:
		return "%d phút" % minutes
	return "%d giây" % secs


static func format_summary(summary: Dictionary) -> String:
	if summary.is_empty() or float(summary.get("seconds", 0.0)) < MIN_SECONDS:
		return ""
	var duration := format_duration(float(summary.get("seconds", 0.0)))
	var item_count := 0
	var items: Variant = summary.get("items", {})
	if typeof(items) == TYPE_DICTIONARY:
		for k in (items as Dictionary).keys():
			item_count += int((items as Dictionary)[k])
	var text := "AFK %s: +%dV +%dTN +%dNL" % [
		duration,
		int(summary.get("gold", 0)),
		int(summary.get("faith", 0)),
		int(summary.get("materials", 0))
	]
	if item_count > 0:
		text += " +%d đồ" % item_count
	if int(summary.get("exp", 0)) > 0:
		text += " +%d EXP" % int(summary.get("exp", 0))
	if int(summary.get("levels", 0)) > 0:
		text += " (+%d cấp)" % int(summary.get("levels", 0))
	if int(summary.get("stars", 0)) > 0:
		text += " (thăng sao!)"
	return text


static func _gm() -> Node:
	return _autoload("GameManager")


static func _autoload(node_name: String) -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	var root: Node = (loop as SceneTree).root
	if root == null:
		return null
	return root.get_node_or_null("/root/" + node_name)
