class_name EffectChain
extends RefCounted

const MAX_ITEMS := 32
const Runes := preload("res://core/PrintRunes.gd")
const Arms := preload("res://core/SoulArms.gd")
const StoneAction = preload("res://core/StoneAction.gd")
const StoneRules = preload("res://core/StoneRules.gd")
const FantasyActions = preload("res://core/FantasyActions.gd")

## 宣言的 X 跟随这一项，不能从菜单文案解析，也不能污染同名副本。
class XPlay extends RefCounted:
	var x: int
	var action: Callable

	func resolve(_keep: RefCounted) -> Variant:
		return action.call()

static func with_x(x: int,action: Callable) -> Callable:
	if x < 0 or not action.is_valid(): return Callable()
	var play := XPlay.new()
	play.x = x
	play.action = action
	return play.resolve.bind(play)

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
var current_unit: UnitInstance
var current_damage_source: Variant
var current_total := -1
var current_x := -1
var current_source_zone := ""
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

const PRIVATE_DETAIL := " · 仅自己可见 · "

## 检视时允许操作者看清牌名，公开记录仍可保留需要展示的牌。
static func private_detail(label: String, detail: String) -> String:
	return label + PRIVATE_DETAIL + detail

## 荀彧等效果在选择时要让操作者看见手牌名称，公开记录只显示目的格。
static func public_label(label: String) -> String:
	if PRIVATE_DETAIL in label: label = label.get_slice(PRIVATE_DETAIL,0)
	if label.begins_with("检视 · "): return "已完成卡组检视"
	if label.begins_with("盖放") and not label.begins_with("盖放后翻开") and " · " in label:
		return "埋伏盖放 · " + label.get_slice(" · ",1)
	# M9-18 放回的手牌无需展示。M8-40 的费用则须公开卡名。
	if label.ends_with("回卡组底 · 此卡本回合+0/+6"):
		return "一张手牌回卡组底 · 此卡本回合+0/+6"
	return label

static func is_immediate_rule(action: Callable) -> bool:
	return action.get_object() is StoneRules.Command

const ActivatedModel := preload("res://core/ActivatedEffect.gd")
class TargetStep extends RefCounted:
	var build: Callable

	func follow(_ref: RefCounted) -> Dictionary:
		return build.call() if build.is_valid() else {}

## 303.2.b。先选完公开对象，最终的操作才可以入链。中间一步不能消耗费用。
static func preselect(builder: Callable) -> Callable:
	if not builder.is_valid(): return Callable()
	var step := TargetStep.new()
	step.build = builder
	return step.follow.bind(step)

static func awaiting_targets(action: Callable) -> bool:
	var activation := action.get_object() as ActivatedModel
	if activation: action = activation.effect
	return action.get_object() is TargetStep

static func additional_choices(action: Callable) -> Dictionary:
	var activation := action.get_object() as ActivatedModel
	if activation and awaiting_targets(action): return activation.next_targets()
	if action.get_object() is TargetStep: return action.call()

	var rule := action.get_object() as StoneRules.Command
	if rule and rule.extend_targets.is_valid(): return rule.extend_targets.call()
	var command := action.get_object() as StoneAction
	if command and command.extend_targets.is_valid(): return command.extend_targets.call()
	return {}

func queue(controller: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool, source_unit: UnitInstance = null, source_slot: int = -1) -> bool:
	if not is_open or is_resolving or controller != priority_player or not effect.is_valid() or items.size() >= MAX_ITEMS: return false
	if is_immediate_rule(effect) or awaiting_targets(effect): return false
	var command := effect.get_object() as StoneAction
	if command:
		if source_zone != "mana" or not command.declare(controller,card): return false
	elif source_zone != "hand" and not (effect.get_object() is ActivatedModel) and has_pending(card,label,controller,source_zone,source_unit,source_slot):
		return false
	var activation := effect.get_object() as Runes.Activation
	if activation and not activation.declare(controller,card,source_zone,source_unit): return false
	var arm := effect.get_object() as Arms.Command
	if arm and (source_zone != "field" or not arm.declare(controller,card,source_unit)): return false
	var cost := effect.get_object() as FantasyActions.ChangjinCost
	if cost and (source_zone != "field" or not cost.declare(controller,card,source_unit)): return false
	items.push_back({
		"chain_index":1 if items.is_empty() else int(items.back().chain_index)+1,
		"controller":controller,
		"card":card,
		"source_zone":source_zone,
		"source_unit":source_unit,
		"source_slot":source_slot,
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
	current_unit = item.get("source_unit") as UnitInstance
	current_damage_source = item.get("damage_source")
	current_total = int(item.get("total_cost",-1))
	current_x = int(item.get("x",-1))
	current_source_zone = str(item.get("source_zone",""))
	current_is_response_action = bool(item.get("response_action",false))
	return item

func has_pending(card: Variant, label: String = "", controller: int = -1, zone: String = "", unit: UnitInstance = null, slot: int = -1) -> bool:
	for item: Dictionary in items:
		if controller >= 0 and item.controller != controller: continue
		if not zone.is_empty() and item.source_zone != zone: continue
		if unit and item.source_unit and unit != item.source_unit: continue
		var item_slot := int(item.get("source_slot",-1))
		if slot >= 0 and item_slot >= 0 and item_slot != slot: continue
		if item.get("card") == card and (label.is_empty() or str(item.get("label","")) == label): return true
	return false

func pending_count(card: Variant, controller: int = -1, zone: String = "") -> int:
	var count := 0
	for item: Dictionary in items:
		if controller >= 0 and item.controller != controller: continue
		if not zone.is_empty() and item.source_zone != zone: continue
		if item.get("card") == card: count += 1
	return count

func finish() -> void:
	items.clear()
	priority_player = -1
	consecutive_passes = 0
	is_open = false
	is_resolving = false
	current_controller = -1
	current_card = null
	current_unit = null
	current_damage_source = null
	current_total = -1
	current_x = -1
	current_source_zone = ""
	current_is_response_action = false
