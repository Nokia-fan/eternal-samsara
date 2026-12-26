class_name GameState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const EffectChainModel = preload("res://core/EffectChain.gd")
const HAND_LIMIT := 8
const StartEffects = preload("res://core/TurnStartEffects.gd")

## 玩家生命值 (标准为各 30 点生命值)
var print_mode := false
## 双通道自由法力规则：true 时每回合可二选一（直接挑选属性 +1 或手牌倒置作法力石），共享 1 次上限
var allow_free_mana := false
## 额外法力石规则（白皮书 206.6）：true 时每回合可从额外卡组置入纯法力石或用手牌当灵石（必须用卡当灵石）
var allow_extra_stone := false
var free_mana_count: Array[int] = [0, 0]
## 0 跟随法力规则。发牌后锁定本局张数，整手洗回后等量重抽。
var opening_hand_size := 0
## 白皮书 840：命运之海（非公开区域，不视为魔法区）
var destiny_sea_active: Array[bool] = [false, false]
var destiny_sea: Array[Array] = [[], []]
var response_player := -1
var effect_chain: EffectChainModel

func has_instant(p: int,c: CardData) -> bool:
	if c.is_instant: return true
	if print_mode:
		for unit: UnitInstance in boards[p].face_up_units():
			if unit.card_data == c and unit.effects_suppressed_this_turn: return false
	if c.id == "M1-22":
		for unit: UnitInstance in boards[p].face_up_units():
			if "人鱼" in unit.card_data.subtypes or "水族" in unit.card_data.subtypes: return true
	return false

func permits_card(p: int,c: CardData) -> bool:
	if is_game_over: return false
	if effect_chain and effect_chain.is_resolving:
		if p != effect_chain.current_controller: return false
		return not effect_chain.current_is_response_action or has_instant(p,c)
	if print_mode and response_player >= 0:
		return p == response_player and has_instant(p,c) and current_phase in [Enums.Phase.TURN_START,Enums.Phase.ACTION,Enums.Phase.END]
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
	if is_game_over or current_phase in [Enums.Phase.OPENING,Enums.Phase.END_EFFECTS,Enums.Phase.HAND_ADJUST] or not pending_turn_start.is_empty(): return false
	if effect_chain == null: effect_chain = EffectChainModel.new()
	if not effect_chain.begin(first_player): return false
	response_player = first_player
	return true

func queue_chain_effect(player: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool = false, source_unit: UnitInstance = null) -> bool:
	if is_game_over: return false
	if is_turn_window():
		if not has_priority(player): return false
		if source_zone == "hand" and (card not in hand[player] or not permits_card(player,card)): return false
		response_action = true
	if effect_chain == null: effect_chain = EffectChainModel.new()
	var opened_here := false
	if not effect_chain.is_open:
		if not has_priority(player) or not effect_chain.begin(player): return false
		response_player = player
		opened_here = true
	if not effect_chain.queue(player,card,source_zone,label,effect,response_action,source_unit):
		if opened_here:
			effect_chain.finish()
			response_player = -1
		return false
	response_player = effect_chain.priority_player
	return true

func pass_response_priority(player: int) -> bool:
	if is_game_over or effect_chain == null or not effect_chain.is_open or not has_priority(player): return false
	var should_resolve := effect_chain.pass_priority(player)
	response_player = effect_chain.priority_player
	# 只有空连锁上的第二次连续让过会关闭窗口。有连锁时先结算。
	if not effect_chain.is_open:
		match current_phase:
			Enums.Phase.TURN_START: _finish_turn_start()
			Enums.Phase.END: _finish_turn_end()
	return should_resolve

## 规则效果立即生效，不移交优先权，但之前的让过不再连续。
func rule_action_resolved(player: int) -> void:
	if effect_chain.is_open and has_priority(player):
		effect_chain.consecutive_passes = 0

func pop_chain_effect() -> Dictionary:
	if effect_chain == null: return {}
	return effect_chain.pop_top()

func finish_chain_resolution() -> void:
	if effect_chain: effect_chain.finish()
	response_player = -1
	if is_turn_window() and not is_game_over:
		begin_priority_window(active_player_id)

func spirit_used(p: int) -> bool:
	return has_summoned_spirit_this_turn if p == active_player_id else used.has("spirit%d" % p)

func shift_used(p: int) -> bool:
	return used.has("shift%d" % p)

func record_shift(p: int) -> void:
	used["shift%d" % p] = true
	rule_action_resolved(p)

var stones: Array[Array] = [[], []]
## 方尖碑沙虫的延迟效果跟随被移入战区的单位，不能收回原本就在墓地的同名牌。
var returning_stones: Array[UnitInstance] = []
var stone_modifiers: Dictionary[int, Dictionary] = {}
var prior_stone_colors: Dictionary[int, int] = {}
var damage_transfers: Dictionary[UnitInstance, UnitInstance] = {}
var battle_attacker: UnitInstance
var battle_defender: UnitInstance
## 同名实卡共享 CardData。进区流水号绑定这一次进区，不随槽位、同名副本移动。
var _stone_ids: Array[Array] = [[], []]
var _next_stone_id := 1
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
var opening_player_id: int = -1
var pending_turn_start: Array[Dictionary] = []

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
	free_mana_count = [0, 0]
	destiny_sea_active = [false, false]
	destiny_sea = [[], []]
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

## 两种对局沿用各自的起手张数。先手与后手依次确认，不移交回合或优先权。
func deal_opening_hands(count: int = 0) -> void:
	if count == 0: count = 5 if allow_extra_stone or allow_free_mana else 7
	if is_game_over or current_turn != 1 or current_phase != Enums.Phase.DRAW: return
	if count <= 0 or not hand[0].is_empty() or not hand[1].is_empty(): return
	opening_hand_size = count
	for p in 2:
		for i in count:
			if not draw_card(p): return
	opening_player_id = active_player_id
	current_phase = Enums.Phase.OPENING

func can_mulligan(player: int = 0) -> bool:
	return not is_game_over and current_phase == Enums.Phase.OPENING and player in [0,1] and player == opening_player_id

func keep_opening_hand(player: int = 0) -> void:
	choose_opening_hand(player,false)

func mulligan(player: int = 0) -> bool:
	return choose_opening_hand(player,true)

func choose_opening_hand(player_id: int, redraw: bool) -> bool:
	if not can_mulligan(player_id):
		return false
	if redraw:
		# 先洗回整手再抽，可以再次抽中原牌。这里没有舍弃或送墓事件。
		var count := hand[player_id].size()
		deck[player_id].append_array(hand[player_id])
		hand[player_id].clear()
		deck[player_id].shuffle()
		for i in count:
			_draw_to_hand(player_id)
	if player_id == active_player_id:
		opening_player_id = get_opponent_id(player_id)
	else:
		opening_player_id = -1
		current_phase = Enums.Phase.DRAW
		start_turn()
	return true

## 抽牌：如果牌库为空需要抽牌，立即判负 (Deck Out)
func draw_card(player_id: int) -> CardData:
	if is_game_over or current_phase == Enums.Phase.OPENING:
		return null
	return _draw_to_hand(player_id)

func _draw_to_hand(player_id: int) -> CardData:
	if deck[player_id].is_empty():
		trigger_loss(player_id, "牌库耗尽，无法抽牌 (Deck Out)")
		return null
	
	var card: CardData = deck[player_id].pop_front()
	hand[player_id].append(card)
	return card

## 将一张手牌/牌库卡舍弃进墓地，并登记明确的舍弃触发。
func discard_card(player_id:int,card:CardData,source_zone:String="hand") -> bool:
	if current_phase == Enums.Phase.OPENING: return false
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
	if current_phase == Enums.Phase.OPENING: return false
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

## 约定 mana_zone 前段与实体法力石一一对应，末段为无卡的自由法力。
func stone_id(p: int, index: int) -> int:
	if index < 0 or index >= stones[p].size(): return -1
	# 兼容直接导入实卡阵面的测试和练习局。
	while _stone_ids[p].size() < stones[p].size():
		_stone_ids[p].append(_next_stone_id)
		_next_stone_id += 1
	return _stone_ids[p][index]

func stone_index(p: int, serial: int) -> int:
	if serial < 0: return -1
	var index := _stone_ids[p].find(serial)
	return index if index < stones[p].size() else -1

func can_target_stone(p: int, serial: int, controller: int) -> bool:
	if stone_index(p,serial) < 0: return false
	return p == controller or not stone_modifiers.get(serial,{}).get("immune",false)

## 303.4、831 清雪仙姬保护的是手牌区域。抽牌、回手和通常置石不受影响。
func hand_for_stone(p: int) -> Array:
	if used.has("stone_hand_immunity_%d" % p): return []
	return hand[p]

func change_stone_color(p: int, serial: int, element: int) -> void:
	var index := stone_index(p,serial)
	if index < 0: return
	if not prior_stone_colors.has(serial): prior_stone_colors[serial] = mana_zone[p][index]
	mana_zone[p][index] = element

func add_stone(p: int, card: CardData, played: bool = false, from_field: bool = false) -> void:
	var index := stones[p].size()
	mana_zone[p].insert(index,card.primary_element)
	stones[p].append(card)
	var serial := stone_id(p,index)
	# 601.1、601.8 场内换区不属于进场，效果从场外放置也不属于使用进场。
	if print_mode and not from_field and not preload("res://core/PrintStoneEntry.gd").entry_line(card,played).is_empty():
		pending_leave_triggers.append({"kind":"stone_enter", "owner_id":p, "card":card, "stone_id":serial, "played":played})

func take_stone(p: int, index: int, moving_to: UnitInstance = null) -> CardData:
	if index < 0 or index >= stones[p].size() or index >= mana_zone[p].size(): return null
	var serial := stone_id(p,index)
	var board := boards[p]
	prior_stone_colors.erase(serial)
	if stone_modifiers.has(serial):
		var mods := stone_modifiers[serial]
		stone_modifiers.erase(serial)
		if moving_to:
			PrintDuel._m1_apply_temp_stats(self,moving_to,mods.ap,mods.dp)
			if mods.get("immune",false): moving_to.temporary_opponent_immunity = true
	for slot: int in board.shield_stones.keys():
		if board.shield_stones[slot] != serial: continue
		if moving_to and "遗迹兽" in moving_to.card_data.subtypes:
			board.shield_stones.erase(slot)
			board.shield_targets[slot] = moving_to
		else:
			send_magic_to_grave(p,board.remove_magic(slot))
	_stone_ids[p].remove_at(index)
	mana_zone[p].remove_at(index)
	return stones[p].pop_at(index)

func can_place_mana(player_id: int) -> bool:
	if is_game_over or normal_actions_blocked() or player_id != active_player_id or has_placed_mana_this_turn: return false
	return not print_mode or (current_phase == Enums.Phase.ACTION and response_player < 0 and not effect_chain.is_open and not effect_chain.is_resolving)

## 判断当前是否可直接挑选属性增加法力（双通道自由法力规则下每回合限 1 次，与手牌作灵石共享次数）
func can_use_free_mana(player_id: int) -> bool:
	return allow_free_mana and can_place_mana(player_id)

## 判断当前是否可从额外卡组置入纯法力石（白皮书 206.6：必须用卡当灵石，与手牌作灵石共享每回合 1 次）
func get_extra_mana_stones(player_id: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for c: CardData in extra_deck[player_id]:
		if c != null and c.card_type == Enums.CardType.MANA_STONE:
			out.append(c)
	return out

func can_use_extra_stone(player_id: int) -> bool:
	return allow_extra_stone and can_place_mana(player_id) and not get_extra_mana_stones(player_id).is_empty()

func place_extra_mana_stone(player_id: int, stone_card: CardData) -> bool:
	if not can_use_extra_stone(player_id): return false
	return _place_physical_stone(player_id,stone_card,true)

## 206.6.c 宣言时要求空连锁，305.5 结算时再移动对应实体卡并触发进场。
func mana_placement(p: int, card: CardData, from_extra: bool = false) -> Callable:
	if not print_mode or not card or not can_place_mana(p): return Callable()
	if from_extra:
		if not allow_extra_stone or card not in get_extra_mana_stones(p): return Callable()
	elif card not in hand[p]: return Callable()
	return _resolve_mana_placement.bind(p,card,from_extra,current_turn)

func _resolve_mana_placement(p: int, card: CardData, from_extra: bool, turn: int) -> void:
	if not effect_chain.is_resolving or effect_chain.current_is_response_action or not can_resolve_effect_for(p): return
	if current_turn != turn or has_placed_mana_this_turn or p != active_player_id: return
	_place_physical_stone(p,card,from_extra)

func _place_physical_stone(p: int, card: CardData, from_extra: bool) -> bool:
	var source := extra_deck[p] if from_extra else hand[p]
	if not card or card not in source or (from_extra and card.card_type != Enums.CardType.MANA_STONE): return false
	source.erase(card)
	if print_mode or from_extra: add_stone(p,card,true)
	else: mana_zone[p].append(card.primary_element)
	has_placed_mana_this_turn = true
	return true

## 放置法力石进入法力区 (每回合限 1 次)
func place_mana(player_id: int, element: Enums.Element) -> bool:
	if not can_place_mana(player_id) or (print_mode and not allow_free_mana) or element not in Enums.Element.values():
		return false
	mana_zone[player_id].append(element)
	free_mana_count[player_id] += 1
	has_placed_mana_this_turn = true
	return true

## 【核心机制】将手牌中的任意卡牌直接作为法力石充能进入法力区 (每回合限 1 次)
func place_card_as_mana(player_id: int, card: CardData) -> bool:
	if not can_place_mana(player_id): return false
	return _place_physical_stone(player_id,card,false)

## 扣减生命值并判定胜负
func apply_damage_to_player(player_id: int, amount: int, unpreventable: bool = false) -> void:
	if is_game_over or amount <= 0:
		return
	if not unpreventable and used.has("prevent_player_dmg%d" % player_id):
		return
	player_hp[player_id] = max(0, player_hp[player_id] - amount)
	if player_hp[player_id] <= 0:
		trigger_loss(player_id, "生命值归零")
		return
	# 白皮书 840 & M11-80 生命之泉：玩家受伤害后从命运之海随机翻开 1 张尝试入场
	if destiny_sea_active[player_id] and not destiny_sea[player_id].is_empty():
		flip_destiny_sea(player_id)

## 白皮书 840.3：从命运之海随机翻开 1 张；若因场上唯一/满场无法入场则还原盖放且不触发效果
func flip_destiny_sea(player_id: int) -> CardData:
	if destiny_sea[player_id].is_empty():
		return null
	var idx := randi() % destiny_sea[player_id].size()
	var card: CardData = destiny_sea[player_id][idx]
	var board := boards[player_id]
	var can_enter := card.card_type in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE]
	if can_enter and card.is_unique_on_field and board.has_unit_named(card.card_name):
		can_enter = false
	if can_enter and not card.unique_group.is_empty() and board.has_card_name_containing(card.unique_group):
		can_enter = false
	if can_enter and card.is_sanctuary and board.has_sanctuary():
		can_enter = false
	if can_enter:
		for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE, Enums.ZoneType.ATTACK_ZONE]:
			for slot in 3:
				if board.is_slot_empty(zone, slot):
					var unit := UnitInstance.new(card, player_id, slot, zone)
					if board.place_unit(unit, zone, slot):
						destiny_sea[player_id].remove_at(idx)
						return card
	# 无法进场：原位还原盖放，不触发任何其他效果
	return null

## 宣告失败
func trigger_loss(loser_id: int, reason: String) -> void:
	is_game_over = true
	winner_id = get_opponent_id(loser_id)
	game_over_reason = reason

func is_turn_window() -> bool:
	return current_phase in [Enums.Phase.TURN_START,Enums.Phase.END]

func normal_actions_blocked() -> bool:
	return is_turn_window() or current_phase in [Enums.Phase.OPENING,Enums.Phase.END_EFFECTS,Enums.Phase.HAND_ADJUST]

func skips_turn_draw() -> bool:
	return print_mode and current_turn == 1

## 501.3 回合开始触发只处理一次。连锁结算完毕时只重新分配优先权。
func start_turn() -> void:
	if is_game_over or normal_actions_blocked() or effect_chain.is_open or effect_chain.is_resolving:
		return
	
	response_player = -1
	if effect_chain: effect_chain.finish()
	current_phase = Enums.Phase.TURN_START
	if print_mode:
		var other := 1-active_player_id
		for unit: UnitInstance in boards[other].face_up_units():
			if unit.card_data.id in ["M1-50","M1-51","M1-52","M1-53","M1-54","M1-55"]:
				leave_field(unit,hand[other])
				if is_game_over: return
	has_placed_mana_this_turn = false
	has_summoned_spirit_this_turn = false
	
	# 重置当回合行动方所有单位的攻击标记
	for unit in boards[active_player_id].attack_slots:
		if unit != null:
			unit.reset_turn_flags()
	for unit in boards[active_player_id].defense_slots:
		if unit != null:
			unit.reset_turn_flags()
	
	pending_turn_start = StartEffects.collect(self)
	if pending_turn_start.is_empty():
		begin_priority_window(active_player_id)

func turn_start_options() -> Dictionary:
	return StartEffects.options(self)

func complete_start_effect(event: Dictionary) -> void:
	if pending_turn_start.is_empty() or not is_same(pending_turn_start[0],event): return
	pending_turn_start.pop_front()
	# 同一时点的前一个效果可能已占用最后的空位、用掉费用或触发唯一限制。
	while not pending_turn_start.is_empty() and not is_game_over and turn_start_options().is_empty():
		pending_turn_start.pop_front()
	if pending_turn_start.is_empty() and current_phase == Enums.Phase.TURN_START and not is_game_over:
		begin_priority_window(active_player_id)

func _finish_turn_start() -> void:
	current_phase = Enums.Phase.DRAW
	if not skips_turn_draw():
		draw_card(active_player_id)
	if not is_game_over:
		current_phase = Enums.Phase.ACTION

## 504.2 请求结束回合只会开启自由时机。不能跳过响应、重复清理或抢走优先权。
func next_turn() -> void:
	if is_game_over or current_phase != Enums.Phase.ACTION or effect_chain.is_open: return
	if begin_priority_window(active_player_id):
		current_phase = Enums.Phase.END

## 已登记的待机效果独立于来源卡，直到本回合的自由时机结束。
func schedule_end_draw(player: int,amount: int = 1) -> void:
	var key := "pending_end_draw_%d" % player
	used[key] = int(used.get(key,0)) + amount

## 504.3 仅在空连锁上双方依次让过后执行一次，手牌调整之前仍是原玩家的回合。
func _finish_turn_end() -> void:
	current_phase = Enums.Phase.END_EFFECTS
	if print_mode:
		# 待机效果跟随发动者，非回合玩家在自由时机登记的抽牌也在本回合兑现。
		for p: int in [active_player_id,1-active_player_id]:
			for i in int(used.get("pending_end_draw_%d" % p, 0)):
				if not draw_card(p): return
		for board in boards:
			for unit: UnitInstance in board.face_up_units():
				if used.has("banish_at_end_%d" % unit.get_instance_id()):
					leave_field(unit,removed[unit.owner_id])
				elif used.has("destroy_at_end_%d" % unit.get_instance_id()):
					leave_field(unit,graveyard[unit.owner_id],null,false,true)
				elif unit.card_data.id == "P3-S33" and not unit.effects_suppressed_this_turn:
					leave_field(unit,hand[unit.owner_id])
		for unit: UnitInstance in returning_stones.duplicate():
			var p := unit.owner_id
			if unit in boards[p].face_up_units():
				leave_field(unit,stones[p])
			elif unit.card_data in graveyard[p]:
				graveyard[p].erase(unit.card_data)
				add_stone(p,unit.card_data)
		returning_stones.clear()
		if not pending_leave_triggers.is_empty(): return
	complete_end_effects()

## 离场触发（如锐刺抽牌）仍属于本回合，可改变需要调整的手牌数量。
func complete_end_effects() -> void:
	if is_game_over or current_phase != Enums.Phase.END_EFFECTS or not pending_leave_triggers.is_empty(): return
	if print_mode:
		for p in 2:
			for serial: int in prior_stone_colors:
				var slot := stone_index(p,serial)
				if slot >= 0: mana_zone[p][slot] = prior_stone_colors[serial]
		prior_stone_colors.clear()
		damage_transfers.clear()
		battle_attacker = null
		battle_defender = null
		stone_modifiers.clear()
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
					unit.clear_stone_effects()
					unit.rider_bonuses.clear()
					unit.has_stealth = false
					unit.effects_suppressed_this_turn = false
					unit.cannot_be_moved_by_card_effect_this_turn = false
					unit.temporary_element = -1
					unit.has_defended_this_turn = false
					if unit.owner_id == active_player_id:
						unit.is_frozen = false
		if hand[active_player_id].size() > HAND_LIMIT:
			current_phase = Enums.Phase.HAND_ADJUST
			return
	_advance_turn()

## 504.3.e 手动调整只把选中的那一张移至墓地，不触发通常舍弃效果。
func adjust_hand(player: int,index: int) -> bool:
	if is_game_over or current_phase != Enums.Phase.HAND_ADJUST or player != active_player_id: return false
	if index < 0 or index >= hand[player].size() or hand[player].size() <= HAND_LIMIT: return false
	graveyard[player].append(hand[player].pop_at(index))
	if hand[player].size() == HAND_LIMIT:
		_advance_turn()
	return true

func _advance_turn() -> void:
	active_player_id = get_opponent_id(active_player_id)
	current_turn += 1
	current_phase = Enums.Phase.DRAW
	start_turn()

# 实卡的区域移动统一应用离场替代，按单位实例记录到回合结束。
var removed: Array[Array] = [[], []]
var exile_on_leave: Dictionary = {}

func leave_field(unit: UnitInstance, destination: Array, source: UnitInstance = null, top: bool = false, effect_destroyed: bool = false) -> bool:
	if not unit or unit.face_down: return false
	var p := unit.owner_id
	var board := boards[p]
	if unit not in board.attack_slots + board.defense_slots: return false
	clear_damage_transfer(unit)
	board.remove_unit(unit.current_zone,unit.slot_index)
	var following: Array[int] = []
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] == unit:
			if is_same(destination,stones[p]) and not exile_on_leave.has(unit) and board.magic_slots[slot].card_name == "传承之心" and "遗迹兽" in unit.card_data.subtypes:
				board.shield_targets.erase(slot)
				following.append(slot)
				continue
			var shield := board.remove_magic(slot)
			send_magic_to_grave(p,shield)
			if shield.id in ["M2-94","G2-211"]: draw_card(p)
			elif shield.id in ["M2-93","G2-213"]: player_hp[p] = mini(30,player_hp[p]+3)
			elif print_mode and shield.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(shield, "ON_LEAVE"):
				pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":shield})
	# 白皮书 919 / 842：载具离场时结算搭载的战魂（M1-28 回手，其余送墓）
	if not unit.mounted_spirits.is_empty():
		var m_dest := hand[p] if unit.card_data.id == "M1-28" else graveyard[p]
		for rider: CardData in unit.mounted_spirits:
			m_dest.append(rider)
		unit.mounted_spirits.clear()
		if unit.card_data.id == "M1-28" and not is_game_over:
			draw_card(p)
	# 白皮书 830：战魂离场时，结界于其上的灵魂武装送往墓地
	if not unit.attached_arms.is_empty():
		for arm_info: Dictionary in unit.attached_arms:
			var arm_card: CardData = arm_info.get("card")
			if arm_card:
				graveyard[p].append(arm_card)
		unit.attached_arms.clear()
	if unit.card_data.id.begins_with("TOKEN-"): return true # 828.2 指示物离场即消失。
	var banished := exile_on_leave.has(unit) or (effect_destroyed and unit.card_data.id == "M1-96" and is_same(destination,graveyard[p]))
	# 白皮书 924.3：在卡组构筑时放入额外卡组的卡牌被移回卡组或手牌时，改为移出游戏
	if unit.card_data.is_extra_deck and (is_same(destination, hand[p]) or is_same(destination, deck[p])):
		banished = true
	if source and source.card_data.id in ["M1-09","M1-23","M1-24","M1-75"] and unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
		banished = true
	if unit in returning_stones:
		if not banished and is_same(destination,graveyard[p]):
			# 同名实卡共用 CardData，在墓地保留本张的独立身份。
			unit.card_data = unit.card_data.duplicate() as CardData
		else:
			returning_stones.erase(unit)
	if banished:
		removed[p].append(unit.card_data)
		queue_banish_trigger(p,unit.card_data,"field")
	elif is_same(destination,removed[p]):
		removed[p].append(unit.card_data)
		queue_banish_trigger(p,unit.card_data,"field")
	elif is_same(destination,stones[p]):
		add_stone(p,unit.card_data,false,true)
		for slot in following: board.shield_stones[slot] = stone_id(p,stones[p].size()-1)
	elif top:
		destination.push_front(unit.card_data)
	else:
		destination.append(unit.card_data)
	if not banished and is_same(destination,stones[p]): return true
	if print_mode and unit.card_data.id in ["M1-34","M1-35","M1-36","M1-37","G1-06","G1-24"]:
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	elif print_mode and unit.card_data.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(unit.card_data,"ON_LEAVE"):
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	return not banished

func clear_damage_transfer(unit: UnitInstance) -> void:
	damage_transfers.erase(unit)
	for target: UnitInstance in damage_transfers.keys():
		if damage_transfers[target] == unit: damage_transfers.erase(target)

func send_magic_to_grave(owner_id: int,card: CardData) -> void:
	if not card: return
	graveyard[owner_id].append(card)
	if not print_mode or card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or "木灵" not in card.subtypes: return
	for unit: UnitInstance in boards[owner_id].face_up_units():
		if unit.card_data.id == "M1-44" and not unit.effects_suppressed_this_turn:
			pending_leave_triggers.append({"kind":"magic","owner_id":owner_id,"card":card,"source":unit})
			return

## Move a field unit between attack and defense rows and record M1 zone-change triggers.
func move_unit(unit: UnitInstance,destination: Enums.ZoneType,slot: int) -> bool:
	if unit == null or unit.face_down or destination not in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]: return false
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
