class_name EffectChain
extends RefCounted

const MAX_ITEMS := 32

var items: Array[Dictionary] = []
var priority_player: int = -1
var consecutive_passes: int = 0
var is_open: bool = false
var is_resolving: bool = false
var current_controller: int = -1
var current_is_response_action: bool = false

func begin(first_player: int) -> bool:
	if first_player not in [0,1] or is_open or is_resolving or not items.is_empty(): return false
	is_open = true
	priority_player = first_player
	consecutive_passes = 0
	return true

func queue(controller: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool, source_unit: UnitInstance = null) -> bool:
	if not is_open or is_resolving or controller != priority_player or not effect.is_valid() or items.size() >= MAX_ITEMS: return false
	if has_pending(card,label,controller): return false
	items.push_back({
		"controller":controller,
		"card":card,
		"source_zone":source_zone,
		"source_unit":source_unit,
		"label":label,
		"effect":effect,
		"response_action":response_action
	})
	consecutive_passes = 0
	priority_player = 1-controller
	return true

func pass_priority(player: int) -> bool:
	if not is_open or is_resolving or player != priority_player: return false
	if consecutive_passes == 0:
		consecutive_passes = 1
		priority_player = 1-player
		return false
	consecutive_passes = 0
	priority_player = -1
	if items.is_empty():
		is_open = false
		return false
	is_resolving = true
	return true

func pop_top() -> Dictionary:
	if not is_resolving or items.is_empty(): return {}
	var item: Dictionary = items.pop_back()
	current_controller = int(item.get("controller",-1))
	current_is_response_action = bool(item.get("response_action",false))
	return item

func has_pending(card: Variant, label: String = "", controller: int = -1) -> bool:
	for item: Dictionary in items:
		# 两位玩家的同名牌共用 CardData。对方声明的牌不占用本方来源。
		if controller >= 0 and item.controller != controller: continue
		if item.get("card") == card and (label.is_empty() or str(item.get("label","")) == label): return true
	return false

func finish() -> void:
	items.clear()
	priority_player = -1
	consecutive_passes = 0
	is_open = false
	is_resolving = false
	current_controller = -1
	current_is_response_action = false
