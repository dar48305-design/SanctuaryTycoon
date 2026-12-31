extends VBoxContainer

## Shared parameterized Zone view driven by zone_id (1, 2, 3) from res://data/zones.json.

signal dispatch_requested(zone_id: int)

const TIER_COLORS := {
	"low": Color(0.22, 0.42, 0.30, 1.0),
	"medium": Color(0.50, 0.32, 0.16, 1.0),
	"high": Color(0.40, 0.18, 0.28, 1.0)
}

@export var zone_id: int = 1

@onready var header_rect: ColorRect = $HeaderPanel
@onready var title_label: Label = $HeaderPanel/HeaderMargin/HeaderVBox/TitleLabel
@onready var stats_label: Label = $HeaderPanel/HeaderMargin/HeaderVBox/StatsLabel
@onready var arena_bg: ColorRect = $ArenaBox
@onready var loot_layer: Node2D = $ArenaBox/LootLayer
@onready var believer_layer: Node2D = $ArenaBox/BelieverLayer
@onready var actor_layer: Node2D = $ArenaBox/ActorLayer
@onready var loot_label: Label = $FooterRow/LootLabel
@onready var btn_dispatch: Button = $FooterRow/BtnDispatch


func _ready() -> void:
	btn_dispatch.pressed.connect(func() -> void: dispatch_requested.emit(zone_id))
	configure(zone_id)


func configure(p_zone_id: int) -> void:
	zone_id = p_zone_id
	var data := DataLoader.get_zone_data(zone_id)
	var zone_name := str(data.get("name", "Bãi %d" % zone_id))
	var tier := str(data.get("tier", "low"))
	var base_color: Color = TIER_COLORS.get(tier, Color(0.24, 0.32, 0.38, 1.0))

	if header_rect != null:
		header_rect.color = base_color.lightened(0.08)
	if arena_bg != null:
		arena_bg.color = base_color.darkened(0.25)
	if title_label != null:
		title_label.text = "%s (%s)" % [zone_name, str(data.get("description", ""))]
	update_stats({ "wave": 1, "believers": 0, "purified": 0, "characters": 0 })


func update_stats(stats: Dictionary) -> void:
	if stats_label == null:
		return
	var buff_pct := int(round((GameManager.get_priest_buff_multiplier(zone_id) - 1.0) * 100.0))
	stats_label.text = "Wave %d  •  Con chiên: %d  •  Đã tịnh: %d  •  Nhân vật: %d  •  Buff: +%d%%" % [
		int(stats.get("wave", 1)),
		int(stats.get("believers", 0)),
		int(stats.get("purified", 0)),
		int(stats.get("characters", 0)),
		buff_pct
	]


func show_loot_summary(summary: String) -> void:
	if loot_label != null:
		loot_label.text = "Vừa nhặt: %s" % summary


func get_actor_layer() -> Node2D:
	return actor_layer


func get_believer_layer() -> Node2D:
	return believer_layer


func get_loot_layer() -> Node2D:
	return loot_layer
