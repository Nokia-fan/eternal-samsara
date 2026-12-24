class_name GameState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const EffectChainModel = preload("res://core/EffectChain.gd")

## 玩家生命值 (标准为各 30 点生命值)
var print_mode := false
var response_player := -1
var effect_chain: EffectChainModel

func has_instant(p: int,c: CardData) -> bool:
	if c.is_instant: return true
	if print_mode:
		for unit: UnitInstance in boards[p].get_guard_units()+boards[p].get_attack_units():
			if unit.card_data == c and unit.effects_suppressed_this_turn: return false
	if c.id == "M1-22":
		for unit: UnitInstance in boards[p].get_guard_units()+boards[p].get_attack_units():
			if "人鱼" in unit.card_data.subtypes or "水族" in unit.card_data.subtypes: return true
	return false

func permits_card(p: int,c: CardData) -> bool:
	if is_game_over: return false
	if effect_chain and effect_chain.is_resolving:
		if p != effect_chain.current_controller: return false
		return not effect_chain.current_is_response_action or has_instant(p,c)
	if print_mode and response_player >= 0:
		return p == response_player and has_instant(p,c) and current_phase in [Enums.Phase.ACTION,Enums.Phase.END]
	return current_phase == Enums.Phase.ACTION and active_player_id == p

## Priority belongs to the response player during a response window and to the
## active player during an ordinary action phase. Card effects use this gate so
## an effect can be started without changing the turn owner.
func has_priority(player_id: int) -> bool:
	if is_game_over or player_id < 0 or player_id > 1: return false
	if effect_chain and effect_chain.is_resolving: return false
	if effect_chain and effect_chain.is_open: return response_player == player_id
	if response_player >= 0: return response_player == player_id
	return current_phase == Enums.Phase.ACTION and active_player_id == player_id

## Effect Callables run only after both players pass. During that window there
## is no priority, but the controller of the resolving link must still be
## allowed to finish its own validation and nested target choices.
func can_resolve_effect_for(player_id: int) -> bool:
	if is_game_over or player_id < 0 or player_id > 1: return false
	if effect_chain and effect_chain.is_resolving:
		return effect_chain.current_controller == player_id
	return has_priority(player_id)

func begin_priority_window(first_player: int) -> bool:
	if effect_chain == null: effect_chain = EffectChainModel.new()
	if not effect_chain.begin(first_player): return false
	response_player = first_player
	return true

func queue_chain_effect(player: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool = false) -> bool:
	if effect_chain == null: effect_chain = EffectChainModel.new()
	var opened_here := false
	if not effect_chain.is_open:
		if not has_priority(player) or not effect_chain.begin(player): return false
		response_player = player
		opened_here = true
	if not effect_chain.queue(player,card,source_zone,label,effect,response_action):
		if opened_here:
			effect_chain.finish()
			response_player = -1
		return false
	response_player = effect_chain.priority_player
	return true

func pass_response_priority(player: int) -> bool:
	if effect_chain == null or not effect_chain.is_open or player != response_player: return false
	var should_resolve := effect_chain.pass_priority(player)
	response_player = effect_chain.priority_player
	return should_resolve

func pop_chain_effect() -> Dictionary:
	if effect_chain == null: return {}
	return effect_chain.pop_top()

func finish_chain_resolution() -> void:
	if effect_chain: effect_chain.finish()
	response_player = -1

func spirit_used(p: int) -> bool:
	return has_summoned_spirit_this_turn if p == active_player_id else used.has("spirit%d" % p)

var stones: Array[Array] = [[], []]
var used: Dictionary = {}
var player_hp: Array[int] = [30, 30]
var pending_unit_damage_triggers: Array[Dictionary] = []
var pending_damage_prevention_triggers: Array[Dictionary] = []
## 实卡离场触发按发生顺序暂存，由对局界面在当前效果结算后处理。
var pending_leave_triggers: Array[Dictionary] = []

## 牌库 (P0 / P1)
var deck: Array[Array] = [[], []]

## 额外牌库 (P0 / P1, 存放法力石等)
var extra_deck: Array[Array] = [[], []]

## 手牌 (P0 / P1)
var hand: Array[Array] = [[], []]

## 法力区：存放已激活的法力石属性枚举 Array[Enums.Element]
var mana_zone: Array[Array] = [[], []]

## 墓地
var graveyard: Array[Array] = [[], []]

## 双方阵地模型 (P0 / P1)
var boards: Array[BoardState] = []

## 对局流转
var current_turn: int = 1
var active_player_id: int = 0
var current_phase: Enums.Phase = Enums.Phase.DRAW

## 每回合频率限制
var has_placed_mana_this_turn: bool = false
var has_summoned_spirit_this_turn: bool = false

## 胜负状态
var is_game_over: bool = false
var winner_id: int = -1
var game_over_reason: String = ""

func _init() -> void:
	player_hp = [30, 30]
	deck = [[], []]
	extra_deck = [[], []]
	hand = [[], []]
	mana_zone = [[], []]
	graveyard = [[], []]
	pending_unit_damage_triggers = []
	pending_damage_prevention_triggers = []
	pending_leave_triggers = []
	boards = [BoardState.new(), BoardState.new()]
	current_turn = 1
	active_player_id = 0
	response_player = -1
	effect_chain = EffectChainModel.new()
	current_phase = Enums.Phase.DRAW
	has_placed_mana_this_turn = false
	has_summoned_spirit_this_turn = false
	is_game_over = false
	winner_id = -1
	game_over_reason = ""

## 获取对手 ID
func get_opponent_id(player_id: int) -> int:
	return 1 if player_id == 0 else 0

## 抽牌：如果牌库为空需要抽牌，立即判负 (Deck Out)
func draw_card(player_id: int) -> CardData:
	if is_game_over:
		return null
	
	if deck[player_id].is_empty():
		trigger_loss(player_id, "牌库耗尽，无法抽牌 (Deck Out)")
		return null
	
	var card: CardData = deck[player_id].pop_front()
	hand[player_id].append(card)
	return card

## 将一张手牌/牌库卡舍弃进墓地，并登记明确的舍弃触发。
func discard_card(player_id:int,card:CardData,source_zone:String="hand") -> bool:
	if card == null or player_id < 0 or player_id > 1: return false
	var source:Array = hand[player_id] if source_zone == "hand" else deck[player_id]
	if card not in source: return false
	source.erase(card)
	graveyard[player_id].append(card)
	if print_mode and card.id == "M1-84":
		pending_leave_triggers.append({"kind":"discard","owner_id":player_id,"card":card})
	return true

## Move a card from a supported non-field zone to the removed-from-game zone.
## S12 leave triggers are queued here and resolved after the current effect.
func move_card_to_removed(player_id:int,card:CardData,source_zone:String="hand") -> bool:
	if card == null or player_id < 0 or player_id > 1: return false
	var source:Array
	match source_zone:
		"hand": source = hand[player_id]
		"deck": source = deck[player_id]
		"graveyard": source = graveyard[player_id]
		_: return false
	if card not in source: return false
	source.erase(card)
	removed[player_id].append(card)
	queue_banish_trigger(player_id,card,source_zone)
	return true

## Record an actual banish event from any zone, including the battlefield.
func queue_banish_trigger(player_id:int,card:CardData,source_zone:String) -> void:
	if not print_mode or card == null: return
	var has_dark_two := mana_zone[player_id].count(Enums.Element.DARK) >= 2
	if card.id == "M9-64" or (has_dark_two and source_zone == "hand" and card.id in ["S12-C03","S12-C04","S12-C05","S12-C06"]):
		pending_leave_triggers.append({"kind":"banish","owner_id":player_id,"card":card,"from_zone":source_zone})

## 放置法力石进入法力区 (每回合限 1 次)
func place_mana(player_id: int, element: Enums.Element) -> bool:
	if player_id != active_player_id or has_placed_mana_this_turn:
		return false
	mana_zone[player_id].append(element)
	has_placed_mana_this_turn = true
	return true

## 【核心机制】将手牌中的任意卡牌直接作为法力石充能进入法力区 (每回合限 1 次)
func place_card_as_mana(player_id: int, card: CardData) -> bool:
	if is_game_over: return false

	if player_id != active_player_id or has_placed_mana_this_turn:
		return false
	if card == null or not hand[player_id].has(card):
		return false
	
	hand[player_id].erase(card)
	mana_zone[player_id].append(card.primary_element)
	if print_mode: stones[player_id].append(card)
	has_placed_mana_this_turn = true
	return true

## 扣减生命值并判定胜负
func apply_damage_to_player(player_id: int, amount: int) -> void:
	if is_game_over or amount <= 0:
		return
	player_hp[player_id] = max(0, player_hp[player_id] - amount)
	if player_hp[player_id] <= 0:
		trigger_loss(player_id, "生命值归零")

## 宣告失败
func trigger_loss(loser_id: int, reason: String) -> void:
	is_game_over = true
	winner_id = get_opponent_id(loser_id)
	game_over_reason = reason

## 开启新回合：进入抽牌阶段 -> 自动抽牌 -> 流转至行动阶段
func start_turn() -> void:
	if is_game_over:
		return
	
	response_player = -1
	if effect_chain: effect_chain.finish()
	if print_mode:
		var other := 1-active_player_id
		for unit: UnitInstance in boards[other].get_guard_units()+boards[other].get_attack_units():
			if unit.card_data.id in ["M1-50","M1-51","M1-52","M1-53","M1-54","M1-55"]:
				leave_field(unit,hand[other])
	current_phase = Enums.Phase.DRAW
	has_placed_mana_this_turn = false
	has_summoned_spirit_this_turn = false
	
	# 重置当回合行动方所有单位的攻击标记
	for unit in boards[active_player_id].attack_slots:
		if unit != null:
			unit.reset_turn_flags()
	for unit in boards[active_player_id].defense_slots:
		if unit != null:
			unit.reset_turn_flags()
	
	# 执行抽牌阶段自动抽牌
	var drawn: CardData = draw_card(active_player_id)
	if is_game_over:
		return
	
	# 抽牌完毕，平滑切入行动阶段 (Main Action Phase)
	current_phase = Enums.Phase.ACTION

## 切换回合
func next_turn() -> void:
	if is_game_over:
		return
	
	# 结束阶段清理
	current_phase = Enums.Phase.END
	if print_mode:
		used.clear()
		exile_on_leave.clear()
		pending_unit_damage_triggers.clear()
		pending_damage_prevention_triggers.clear()
		for board in boards:
			for unit: UnitInstance in board.attack_slots + board.defense_slots:
				if unit:
					unit.max_dp -= unit.temporary_dp_bonus
					unit.temporary_dp_bonus = 0
					unit.current_dp = unit.max_dp
					unit.temporary_first_strike = false
					unit.current_ap -= unit.temporary_ap_bonus
					unit.temporary_ap_bonus = 0
					unit.temporary_piercing = false
					unit.temporary_max_attacks_per_turn = 0
					unit.temporary_defense = false
					unit.temporary_attack_from_defense = false
					unit.has_stealth = false
					unit.effects_suppressed_this_turn = false
					unit.cannot_be_moved_by_card_effect_this_turn = false
					if unit.owner_id == active_player_id:
						unit.is_frozen = false
	
	# 换人并推进回合数
	active_player_id = get_opponent_id(active_player_id)
	current_turn += 1
	
	# 启动新回合
	start_turn()

# 实卡的区域移动统一应用离场替代，按单位实例记录到回合结束。
var removed: Array[Array] = [[], []]
var exile_on_leave: Dictionary = {}

func leave_field(unit: UnitInstance, destination: Array, source: UnitInstance = null, top: bool = false, effect_destroyed: bool = false) -> bool:
	var p := unit.owner_id
	var board := boards[p]
	if unit not in board.attack_slots + board.defense_slots: return false
	board.remove_unit(unit.current_zone,unit.slot_index)
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] == unit:
			var shield := board.remove_magic(slot)
			send_magic_to_grave(p,shield)
			if shield.id in ["M2-94","G2-211"]: draw_card(p)
			elif shield.id in ["M2-93","G2-213"]: player_hp[p] = mini(30,player_hp[p]+3)
	var banished := exile_on_leave.has(unit) or (effect_destroyed and unit.card_data.id == "M1-96" and destination == graveyard[p])
	if source and source.card_data.id in ["M1-09","M1-23","M1-24","M1-75"] and unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
		banished = true
	if banished:
		removed[p].append(unit.card_data)
		queue_banish_trigger(p,unit.card_data,"field")
	elif is_same(destination,removed[p]):
		removed[p].append(unit.card_data)
		queue_banish_trigger(p,unit.card_data,"field")
	elif top:
		destination.push_front(unit.card_data)
	else:
		destination.append(unit.card_data)
	if print_mode and unit.card_data.id in ["M1-34","M1-35","M1-36","M1-37"]:
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	return not banished

func send_magic_to_grave(owner_id: int,card: CardData) -> void:
	if not card: return
	graveyard[owner_id].append(card)
	if not print_mode or card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or "木灵" not in card.subtypes: return
	for unit: UnitInstance in boards[owner_id].get_guard_units()+boards[owner_id].get_attack_units():
		if unit.card_data.id == "M1-44" and not unit.effects_suppressed_this_turn:
			pending_leave_triggers.append({"kind":"magic","owner_id":owner_id,"card":card,"source":unit})
			return

## Move a field unit between attack and defense rows and record M1 zone-change triggers.
func move_unit(unit: UnitInstance,destination: Enums.ZoneType,slot: int) -> bool:
	if unit == null or destination not in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]: return false
	var owner := unit.owner_id
	var board := boards[owner]
	if unit not in board.attack_slots+board.defense_slots or destination == unit.current_zone or not board.is_slot_empty(destination,slot): return false
	var from_zone := unit.current_zone
	board.remove_unit(from_zone,unit.slot_index)
	if not board.place_unit(unit,destination,slot):
		board.place_unit(unit,from_zone,unit.slot_index)
		return false
	if print_mode and unit.card_data.id in ["M1-59","M1-60","M1-61","M1-62"] and not unit.effects_suppressed_this_turn:
		pending_leave_triggers.append({"kind":"zone","owner_id":owner,"card":unit.card_data,"unit":unit,"from_zone":from_zone,"to_zone":destination})
	return true
