class_name EffectChain
extends RefCounted

const MAX_ITEMS := 32
const Runes := preload("res://core/PrintRunes.gd")
const Arms := preload("res://core/SoulArms.gd")
const StoneAction = preload("res://core/StoneAction.gd")
const StoneRules = preload("res://core/StoneRules.gd")
const FantasyActions = preload("res://core/FantasyActions.gd")

## 925.2 盖放在宣言时即确定，费用校验不依赖按钮文案。
class CoveredPlay extends RefCounted:
	var action: Callable

	func resolve(_play: RefCounted) -> Variant:
		return action.call()

static func covered(action: Callable) -> Callable:
	if not action.is_valid(): return Callable()
	var play := CoveredPlay.new()
	play.action = action
	# Callable 对目标是弱引用，绑定实例让它存活到结算结束。
	return play.resolve.bind(play)

var items: Array[Dictionary] = []
var priority_player: int = -1
var consecutive_passes: int = 0
var is_open: bool = false
var is_resolving: bool = false
var current_controller: int = -1
var current_card: CardData
var current_is_response_action: bool = false

func begin(first_player: int) -> bool:
	if first_player not in [0,1] or is_open or is_resolving or not items.is_empty(): return false
	is_open = true
	priority_player = first_player
	consecutive_passes = 0
	return true

## 盖放和主动翻开在连锁结算前均保密，包括响应时由 AI 提交的盖放。
static func public_name(card: CardData, label: String) -> String:
	if "埋伏盖放" in label or "翻开埋伏" in label: return "盖放卡牌"
	return card.card_name if card else "效果"

## 荀彧等效果在选择时要让操作者看见手牌名称，公开记录只显示目的格。
static func public_label(label: String) -> String:
	if label.begins_with("检视 · "): return "已完成卡组检视"
	if label.begins_with("盖放") and not label.begins_with("盖放后翻开") and " · " in label:
		return "埋伏盖放 · " + label.get_slice(" · ",1)
	# M9-18 放回的手牌无需展示。M8-40 的费用则须公开卡名。
	if label.ends_with("回卡组底 · 此卡本回合+0/+6"):
		return "一张手牌回卡组底 · 此卡本回合+0/+6"
	return label

static func is_immediate_rule(action: Callable) -> bool:
	return action.get_object() is StoneRules.Command

static func additional_choices(action: Callable) -> Dictionary:
	var rule := action.get_object() as StoneRules.Command
	if rule and rule.extend_targets.is_valid(): return rule.extend_targets.call()
	var command := action.get_object() as StoneAction
	if command and command.extend_targets.is_valid(): return command.extend_targets.call()
	return {}

func queue(controller: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool, source_unit: UnitInstance = null) -> bool:
	if not is_open or is_resolving or controller != priority_player or not effect.is_valid() or items.size() >= MAX_ITEMS: return false
	if is_immediate_rule(effect): return false
	var command := effect.get_object() as StoneAction
	if command:
		if source_zone != "mana" or not command.declare(controller,card): return false
	elif source_zone != "hand" and has_pending(card,label,controller,source_zone,source_unit):
		return false
	var activation := effect.get_object() as Runes.Activation
	if activation and not activation.declare(controller,card,source_zone,source_unit): return false
	var arm := effect.get_object() as Arms.Command
	if arm and (source_zone != "field" or not arm.declare(controller,card,source_unit)): return false
	var cost := effect.get_object() as FantasyActions.ChangjinCost
	if cost and (source_zone != "field" or not cost.declare(controller,card,source_unit)): return false
	items.push_back({
		"chain_index":items.size()+1,
		"controller":controller,
		"card":card,
		"source_zone":source_zone,
		"source_unit":source_unit,
		"face_down":effect.get_object() is CoveredPlay,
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
	current_card = item.get("card") as CardData
	current_is_response_action = bool(item.get("response_action",false))
	return item

func has_pending(card: Variant, label: String = "", controller: int = -1, zone: String = "", unit: UnitInstance = null) -> bool:
	for item: Dictionary in items:
		if controller >= 0 and item.controller != controller: continue
		if not zone.is_empty() and item.source_zone != zone: continue
		if unit and item.source_unit and unit != item.source_unit: continue
		if item.get("card") == card and (label.is_empty() or str(item.get("label","")) == label): return true
	return false

func finish() -> void:
	items.clear()
	priority_player = -1
	consecutive_passes = 0
	is_open = false
	is_resolving = false
	current_controller = -1
	current_card = null
	current_is_response_action = false
