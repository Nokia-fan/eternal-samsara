class_name GameState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const EffectChainModel = preload("res://core/EffectChain.gd")
const StartEffects = preload("res://core/TurnStartEffects.gd")

var print_mode := false
## 实卡对局发牌时锁定规则。换牌、回合交接和设置变化均不改动本局。
var opening_hand_size := 0
var rules := DuelRules.new():
	set(value):
		if opening_hand_size == 0 and value != null: rules = value
var hand_limit: int:
	get: return rules.hand_limit
var allow_extra_stone: bool:
	get: return rules.mode == DuelRules.MODERN
var allow_free_mana: bool:
	get: return rules.mode == DuelRules.PRACTICE
var free_mana_count: Array[int] = [0, 0]
## 白皮书 840：命运之海（非公开区域，不视为魔法区）
var destiny_sea_active: Array[bool] = [false, false]
var destiny_sea: Array[Array] = [[], []]
var response_player := -1
var effect_chain: EffectChainModel
## 304.3 每个手牌连锁项持有一个副本。只有当前项的施放/部署可以取走它。
var _resolving_play: Dictionary = {}
var _hand_play_succeeded := false
## 自由时机二只绑定本次实际的攻击者和被攻击者，槽号不能替代单位实例。
var pending_combat: Dictionary = {}

func has_instant(p: int,c: CardData) -> bool:
	if c.is_instant: return true
	if print_mode:
		for unit: UnitInstance in boards[p].face_up_units():
			if unit.card_data == c and unit.effects_suppressed_this_turn: return false
	if c.id == "M1-22":
		for unit: UnitInstance in boards[p].face_up_units():
			if "人鱼" in unit.card_data.subtypes or "水族" in unit.card_data.subtypes: return true
	return false

func _seal_blocks(p: int) -> bool:
	var active := false
	for b: BoardState in boards:
		for magic: CardData in b.magic_slots:
			if magic and magic.id == "M4-69":
				active = true
				break
	if not active: return false
	if used.has("spell_played:%d" % p): return true
	for link: Dictionary in effect_chain.items:
		if link.controller == p and link.source_zone == "hand" and not link.face_down and link.card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return true
	return false

func permits_card(p: int,c: CardData,face_down: bool = false) -> bool:
	if is_game_over or not c: return false
	if boards[p].sea_replaces_magic and c.card_type in [Enums.CardType.CONTINUOUS_SPELL,Enums.CardType.FORMATION]: return false
	if effect_chain and effect_chain.is_resolving:
		if p != effect_chain.current_controller: return false
		return has_play_source(p,c) and _resolving_play.face_down == face_down
	if print_mode and used.has("cao:%d" % p) and c.card_type == Enums.CardType.BATTLE_SPIRIT and not c.variable_cost and c.total_cost <= 3: return false
	if print_mode and not face_down and c.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		if used.has("ru_%d_%s" % [p,c.card_name]): return false
		if used.has("silence%d" % p) or _seal_blocks(p): return false
		if not CardEffectRuntime.permits_timing(self,p,c,"PLAY"): return false
	if print_mode and response_player >= 0:
		if _conflicts_with_pending_play(p,c,face_down): return false
		return p == response_player and has_instant(p,c) and current_phase in [Enums.Phase.TURN_START,Enums.Phase.ACTION,Enums.Phase.COMBAT_SUB,Enums.Phase.END]
	return current_phase == Enums.Phase.ACTION and active_player_id == p

## 使用中的卡已占用这次通常使用名额。结算失败后释放，闪现不占名额。
func _conflicts_with_pending_play(p: int,c: CardData,face_down: bool) -> bool:
	for link: Dictionary in effect_chain.items:
		if link.controller != p or link.source_zone != "hand": continue
		var other: CardData = link.card
		if (c.is_round_unique or other.is_round_unique) and other.card_name == c.card_name: return true
		if not face_down and not link.face_down:
			if c.is_unique_on_field and other.card_name == c.card_name: return true
			if c.is_sanctuary and other.is_sanctuary: return true
		if c.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] and c.card_type == other.card_type:
			if not c.has_flash and not other.has_flash: return true
	return false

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
	if not effect.is_valid() or not has_priority(player): return false
	if source_zone == "field" and card is CardData and card.card_type == Enums.CardType.CONTINUOUS_SPELL:
		source_zone = "magic"
	var covered := effect.get_object() is EffectChainModel.CoveredPlay
	if source_zone in ["hand","hand_stone"] and (not card is CardData or card not in hand[player]): return false
	if source_zone == "hand_stone" and not can_place_mana(player): return false
	if source_zone == "extra_formation" and (not card is CardData or card not in extra_deck[player] or card.card_type != Enums.CardType.FORMATION): return false
	if source_zone == "extra_stone" and (not card is CardData or not can_use_extra_stone(player,card)): return false
	if source_zone == "hand":
		if not permits_card(player,card,covered): return false
		if print_mode:
			if covered:
				if not ActionValidator.can_pay_ambush(card,mana_zone[player]): return false
			elif not meets_mana(player,card):
				return false
			if card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and used.has("silence%d" % player): return false
	if is_turn_window() or current_phase == Enums.Phase.COMBAT_SUB: response_action = true
	if effect_chain == null: effect_chain = EffectChainModel.new()
	var opened_here := false
	if not effect_chain.is_open:
		if not effect_chain.begin(player): return false
		response_player = player
		opened_here = true
	if not effect_chain.queue(player,card,source_zone,label,effect,response_action,source_unit):
		if opened_here:
			effect_chain.finish()
			response_player = -1
		return false
	# 入链成功后才移出一张。取消、失去优先权和连锁已满都不影响手牌。
	if source_zone in ["hand","hand_stone"]: hand[player].erase(card)
	if source_zone == "extra_formation": extra_deck[player].erase(card)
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
	if not effect_chain or not effect_chain.is_resolving: return {}
	complete_chain_card()
	var item := effect_chain.pop_top()
	if item.get("source_zone","") in ["hand","hand_stone","extra_formation"]:
		_resolving_play = item
	return item

## 206.5.e–h。条件仅约束使用和起动，响应中失去条件仍会进场。
func resolve_formation(p: int,c: CardData) -> void:
	if _resolving_play.get("source_zone") != "extra_formation" or _resolving_play.controller != p or _resolving_play.card != c: return
	if boards[p].sea_replaces_magic or _hand_play_succeeded: return
	var old := boards[p].deploy_formation(c)
	if old: extra_deck[p].append(old)
	_hand_play_succeeded = true

## 仅供通常使用/施放查询。展示、变幻、舍弃和手牌费用始终只读 hand。
func has_play_source(player: int, card: CardData, as_stone: bool = false) -> bool:
	if effect_chain.is_resolving:
		if _resolving_play.is_empty() or _hand_play_succeeded: return false
		var zone := "hand_stone" if as_stone else "hand"
		return _resolving_play.controller == player and _resolving_play.card == card and _resolving_play.source_zone == zone
	return card in hand[player]

## 304.1.f 入链前校验门槛。当前结算的魔法已在使用时支付，不重复校验。
func has_spell_source(player: int, card: CardData) -> bool:
	if not has_play_source(player,card): return false
	if print_mode and not effect_chain.is_resolving and (_seal_blocks(player) or used.has("ru_%d_%s" % [player,card.card_name])): return false
	return effect_chain.is_resolving or (not used.has("silence%d" % player) and meets_mana(player,card))

func consume_play_source(player: int, card: CardData, as_stone: bool = false) -> void:
	if effect_chain.is_resolving:
		assert(has_play_source(player,card,as_stone))
		_hand_play_succeeded = true
	else:
		hand[player].erase(card)
	if print_mode and not as_stone and card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		used["spell_played:%d" % player] = true
	if print_mode and not as_stone and card.is_round_unique:
		used["ru_%d_%s" % [player,card.card_name]] = true

## 305.7 结算失败时将本次使用的副本送墓。成功事件只能领取一次。
func complete_chain_card() -> CardData:
	refresh_colonies()
	if _resolving_play.is_empty(): return null
	var item := _resolving_play
	_resolving_play = {}
	if not _hand_play_succeeded:
		graveyard[item.controller].append(item.card)
		return null
	_hand_play_succeeded = false
	# 盖放及作为灵石使用的卡没有可公开的原卡名。
	if item.face_down or item.source_zone == "hand_stone": return null
	return item.card

func finish_chain_resolution() -> void:
	complete_chain_card()
	if effect_chain:
		# 对局在连锁中途结束时，仍需回收尚未弹出的使用中副本。
		for link: Dictionary in effect_chain.items:
			if link.source_zone in ["hand","hand_stone","extra_formation"]: graveyard[link.controller].append(link.card)
		effect_chain.finish()
	response_player = -1
	if not is_game_over and (is_turn_window() or has_valid_combat_target()):
		begin_priority_window(active_player_id)

func has_attacking_unit() -> bool:
	if current_phase != Enums.Phase.COMBAT_SUB or pending_combat.is_empty() or is_game_over: return false
	var attacker: UnitInstance = pending_combat.attacker
	var board := boards[active_player_id]
	if attacker not in board.face_up_units() or not attacker.can_attack(): return false
	return board.in_attack_zone(attacker) or ActionValidator.has_advance(self,attacker)

## 503.7.b–d 原目标失效时先结清栈，随后直接退回选择攻击对象。
func has_valid_combat_target() -> bool:
	if not has_attacking_unit(): return false
	var b := pending_combat
	var board := boards[1-active_player_id]
	if b.kind == Enums.TargetType.ATTACK_ZONE and b.defender != board.attack_slots[b.slot]: return false
	if b.kind == Enums.TargetType.DEFENSE_ZONE and b.defender != board.defense_slots[b.slot]: return false
	return ActionValidator.can_declare_attack(self,b.attacker,b.kind,b.slot) == Enums.ActionResult.SUCCESS

func spirit_used(p: int) -> bool:
	return has_summoned_spirit_this_turn if p == active_player_id else used.has("spirit%d" % p)

func shift_used(p: int) -> bool:
	var key := "shift" if p == active_player_id else "shift_%d" % p
	if not used.has(key): return false
	if int(used[key]) >= 2: return true
	var board := boards[p]
	for slot: int in board.shield_targets:
		var target: UnitInstance = board.shield_targets[slot]
		var magic: CardData = board.magic_slots[slot]
		if magic and magic.id == "MR-65" and target in board.face_up_units() and "炎空" in target.card_data.card_name:
			return false
	return true

func record_shift(p: int) -> void:
	var key := "shift" if p == active_player_id else "shift_%d" % p
	used[key] = int(used.get(key,0)) + 1
	rule_action_resolved(p)

var stones: Array[Array] = [[], []]
## 方尖碑沙虫的延迟效果跟随被移入战区的单位，不能收回原本就在墓地的同名牌。
var returning_stones: Array[UnitInstance] = []
var stone_modifiers: Dictionary[int, Dictionary] = {}
var colony_stones: Dictionary[int,int] = {}
var prior_stone_colors: Dictionary[int, int] = {}
var damage_transfers: Dictionary[UnitInstance, UnitInstance] = {}
var battle_attacker: UnitInstance:
	get: return pending_combat.get("attacker")
var battle_defender: UnitInstance:
	get: return pending_combat.get("defender")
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
var current_turn: int = 1:
	set(value):
		current_turn = value
		for board: BoardState in boards: board.current_turn = value
var active_player_id: int = 0
var current_phase: Enums.Phase = Enums.Phase.DRAW
var opening_player_id: int = -1
var curse_counters: Array[int] = [0,0]
var pending_turn_start: Array[Dictionary] = []
var turn_start_sides_ordered := false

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
	for p in 2:
		boards[p].duel = weakref(self)
		boards[p].side = p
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
	if print_mode or count == 0: count = rules.opening_count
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

func blocks_effect_move(unit: UnitInstance, controller: int) -> bool:
	if unit.blocks_effect_move() or _wind_pressure_blocks(unit): return true
	var p := unit.owner_id
	if p == controller or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if mana_zone[p].count(Enums.Element.DARK) < 2: return false
	for ally: UnitInstance in boards[p].face_up_units():
		if ally.card_data.id == "M8-59" and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(self,ally) and unit.allows_effect(p,ally.card_data): return true
	return false

func can_exile_grave(p: int, controller: int = -1) -> bool:
	if controller < 0 and effect_chain.is_resolving: controller = effect_chain.current_controller
	if controller == 1-p and used.has("M13-51:grave:%d" % p): return false
	for u: UnitInstance in boards[p].face_up_units():
		if u.card_data.id == "M9-28" and not u.effects_suppressed_this_turn: return false
	return true

## Move a card from a supported non-field zone to the removed-from-game zone.
## S12 leave triggers are queued here and resolved after the current effect.
func move_card_to_removed(player_id:int,card:CardData,source_zone:String="hand",index:int = -1) -> bool:
	if current_phase == Enums.Phase.OPENING: return false
	if card == null or player_id < 0 or player_id > 1: return false
	var source:Array
	match source_zone:
		"hand": source = hand[player_id]
		"deck": source = deck[player_id]
		"extra": source = extra_deck[player_id]
		"graveyard":
			if not can_exile_grave(player_id): return false
			source = graveyard[player_id]
		_: return false
	if index < 0: index = source.find(card)
	if index < 0 or index >= source.size() or source[index] != card: return false
	source.remove_at(index)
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

func refresh_colonies() -> void:
	if colony_stones.is_empty(): return
	preload("res://core/FantasyBattleActions.gd").refresh_colonies(self)
	for p in 2: check_arm_hosts(p)

## 801.1.b。失去玄武修正后要从实际战位检查，存活单位列表已过滤防御归零者。
func check_arm_hosts(p: int) -> void:
	if not print_mode: return
	var board := boards[p]
	for host: UnitInstance in board.attack_slots + board.defense_slots:
		if not host or host.face_down or host.attached_arms.is_empty() or not host.is_destroyed(): continue
		if host.attached_arms.any(func(arm: Dictionary) -> bool: return arm.card.is_xuanwu_arm()):
			leave_field(host,graveyard[p])

func change_stone_color(p: int, serial: int, element: int) -> void:
	var index := stone_index(p,serial)
	if index < 0: return
	if not prior_stone_colors.has(serial): prior_stone_colors[serial] = mana_zone[p][index]
	mana_zone[p][index] = element
	# 殖民仍生效时，改色不改变实际产水。先更新属性，再判定玄武修正。
	if colony_stones.has(serial): refresh_colonies()
	else: check_arm_hosts(p)

func add_stone(p: int, card: CardData, played: bool = false, from_field: bool = false) -> void:
	var index := stones[p].size()
	mana_zone[p].insert(index,card.primary_element)
	stones[p].append(card)
	var serial := stone_id(p,index)
	# 601.1、601.8 场内换区不属于进场，效果从场外放置也不属于使用进场。
	if print_mode and not from_field and not preload("res://core/PrintStoneEntry.gd").entry_line(card,played).is_empty():
		pending_leave_triggers.append({"kind":"stone_enter", "owner_id":p, "card":card, "stone_id":serial, "played":played})

func take_stone(p: int, index: int, moving_to: UnitInstance = null, defer_arm_check: bool = false) -> CardData:
	if index < 0 or index >= stones[p].size() or index >= mana_zone[p].size(): return null
	var serial := stone_id(p,index)
	var board := boards[p]
	prior_stone_colors.erase(serial)
	colony_stones.erase(serial)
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
	var stone: CardData = stones[p].pop_at(index)
	if not defer_arm_check: check_arm_hosts(p)
	return stone

func mana_count(p: int, element: int, reserved_water: int = 0) -> int:
	return ActionValidator.mana_count(mana_zone[p],stones[p],element,reserved_water)

func meets_mana(p: int, card: CardData) -> bool:
	return ActionValidator.check_mana_threshold(card,mana_zone[p],stones[p])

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

## 指定卡牌时按当前玩家额外卡组中的实体副本检查。其他属性的余量不能替代它。
func _has_extra_stone(p: int, card: CardData) -> bool:
	return allow_extra_stone and card != null and card.card_type == Enums.CardType.MANA_STONE and card in extra_deck[p]

func can_use_extra_stone(player_id: int, card: CardData = null) -> bool:
	if not allow_extra_stone or not can_place_mana(player_id): return false
	return _has_extra_stone(player_id,card) if card else not get_extra_mana_stones(player_id).is_empty()

func place_extra_mana_stone(player_id: int, stone_card: CardData) -> bool:
	if not can_use_extra_stone(player_id,stone_card): return false
	return _place_physical_stone(player_id,stone_card,true)

## 206.6.c 宣言时要求空连锁，手牌入链即离手，305.5 结算成功才进入法力区。
func mana_placement(p: int, card: CardData, from_extra: bool = false) -> Callable:
	if not print_mode or not card or not can_place_mana(p): return Callable()
	if from_extra:
		if not _has_extra_stone(p,card): return Callable()
	elif card not in hand[p]: return Callable()
	return _resolve_mana_placement.bind(p,card,from_extra,current_turn)

func _resolve_mana_placement(p: int, card: CardData, from_extra: bool, turn: int) -> void:
	if not effect_chain.is_resolving or effect_chain.current_is_response_action or not can_resolve_effect_for(p): return
	if current_turn != turn or has_placed_mana_this_turn or p != active_player_id: return
	_place_physical_stone(p,card,from_extra)

func _place_physical_stone(p: int, card: CardData, from_extra: bool) -> bool:
	if not card: return false
	if from_extra:
		if not _has_extra_stone(p,card): return false
		extra_deck[p].erase(card)
	else:
		if not has_play_source(p,card,true): return false
		consume_play_source(p,card,true)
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

func player_immune_to(p: int, controller: int) -> bool:
	return controller == 1-p and used.has("player_opponent_immunity_%d" % p)

func prevents_player_damage(p: int) -> bool:
	if used.has("prevent_player_dmg%d" % p): return true
	if print_mode:
		for u: UnitInstance in boards[p].get_guard_units(false):
			if u.card_data.id == "M10-02" and not u.effects_suppressed_this_turn: return true
	return false

func heal_by_magic(p: int, amount: int) -> void:
	if amount <= 0 or is_game_over: return
	if print_mode and preload("res://core/FantasyEvents.gd").prevents_magic_healing(self,p): return
	player_hp[p] = mini(30,player_hp[p]+amount)

## 扣减生命值并判定胜负
func apply_damage_to_player(player_id: int, amount: int, unpreventable: bool = false, source_owner: int = -1) -> void:
	if is_game_over or amount <= 0:
		return
	if print_mode and effect_chain.is_resolving and player_immune_to(player_id,effect_chain.current_controller): return
	if source_owner < 0 and effect_chain.is_resolving: source_owner = effect_chain.current_controller
	if print_mode:
		if DamageResolver.redirect_player_damage(self,player_id,amount,unpreventable,source_owner): return
		var hit := DamageResolver.Hit.new()
		hit.target = player_id
		hit.amount = amount
		hit.unpreventable = unpreventable
		DamageResolver.apply_hit(self,player_id,hit,null,false,source_owner)
		return
	receive_player_damage(player_id,amount,unpreventable,source_owner)

## 承受对象和伤害已确定，不再重复转移或询问。
func receive_player_damage(player_id: int, amount: int, unpreventable: bool, source_owner: int) -> int:
	if is_game_over or amount <= 0: return 0
	if print_mode and effect_chain.is_resolving and player_immune_to(player_id,effect_chain.current_controller): return 0
	if not unpreventable and (prevents_player_damage(player_id) or used.erase("M13-27:next:%d" % player_id)):
		return 0
	var applied := mini(player_hp[player_id],amount)
	player_hp[player_id] -= applied
	if player_hp[player_id] <= 0:
		trigger_loss(player_id, "生命值归零")
		return applied
	if print_mode and _wolf_blood(player_id): heal_by_magic(player_id,2)
	# 生命之泉只响应对方卡牌造成的实际伤害。此时不查看、抽取或移动盖牌。
	if source_owner == 1-player_id and destiny_sea_active[player_id] and not destiny_sea[player_id].is_empty():
		pending_leave_triggers.append({"kind":"sea","owner_id":player_id,"card":CardDatabase.get_card("M11-80")})
	return applied

func _wolf_blood(p: int) -> bool:
	for magic: CardData in boards[p].magic_slots:
		if magic and magic.id == "M1-135": return true
	return false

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
	return print_mode and current_turn == 1 and not rules.first_draw

## 501.3 回合开始触发只处理一次。连锁结算完毕时只重新分配优先权。
func start_turn() -> void:
	if is_game_over or not pending_combat.is_empty() or normal_actions_blocked() or effect_chain.is_open or effect_chain.is_resolving:
		return

	response_player = -1
	if effect_chain: effect_chain.finish()
	current_phase = Enums.Phase.TURN_START
	has_placed_mana_this_turn = false
	has_summoned_spirit_this_turn = false
	
	# 已搭载的战魂仍在场，解放后不应恢复上一回合的攻击标记。
	var board := boards[active_player_id]
	for unit: UnitInstance in board.units_with_mounted(board.attack_slots + board.defense_slots):
		unit.reset_turn_flags()
	
	turn_start_sides_ordered = false
	pending_turn_start = StartEffects.collect(self)
	refresh_start_effects()

func turn_start_options() -> Dictionary:
	return StartEffects.options(self)

func turn_start_order_player() -> int:
	return StartEffects.order_player(self)

func complete_start_effect(event: Dictionary) -> void:
	if pending_turn_start.is_empty() or not is_same(pending_turn_start[0],event) or turn_start_order_player() >= 0: return
	pending_turn_start.pop_front()
	refresh_start_effects()

func refresh_start_effects() -> void:
	if is_game_over or current_phase != Enums.Phase.TURN_START or effect_chain.is_open: return
	StartEffects.advance(self)
	if not pending_turn_start.is_empty() or is_game_over: return
	begin_priority_window(active_player_id)

func _finish_turn_start() -> void:
	current_phase = Enums.Phase.DRAW
	if not skips_turn_draw():
		draw_card(active_player_id)
	if not is_game_over:
		current_phase = Enums.Phase.ACTION

## 504.2 请求结束回合只会开启自由时机。不能跳过响应、重复清理或抢走优先权。
func next_turn() -> void:
	if is_game_over or not pending_combat.is_empty() or current_phase != Enums.Phase.ACTION or effect_chain.is_open: return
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
		preload("res://core/FantasyEvents.gd").end_turn(self)
		if is_game_over: return
		# 待机效果跟随发动者，非回合玩家在自由时机登记的抽牌也在本回合兑现。
		for p: int in [active_player_id,1-active_player_id]:
			preload("res://core/PrintArms.gd").end_turn(self,p)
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
		preload("res://core/PrintSpells.gd").finish_turn(self)
		if is_game_over: return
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
		stone_modifiers.clear()
		used.clear()
		exile_on_leave.clear()
		pending_unit_damage_triggers.clear()
		pending_damage_prevention_triggers.clear()
		for board in boards:
			board.defense_is_attack = false
			board.forbidden_names.clear()
			for unit: UnitInstance in board.units_with_mounted(board.attack_slots + board.defense_slots):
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
					unit.clear_sealed_turn_stats()
					unit.rider_bonuses.clear()
					unit.has_stealth = false
					unit.effects_suppressed_this_turn = false
					unit.cannot_be_moved_by_card_effect_this_turn = false
					unit.temporary_element = -1
					unit.has_defended_this_turn = false
					if unit.owner_id == active_player_id:
						unit.is_frozen = false
		refresh_colonies()
		if hand[active_player_id].size() > hand_limit:
			current_phase = Enums.Phase.HAND_ADJUST
			return
	_advance_turn()

## 504.3.e 手动调整只把选中的那一张移至墓地，不触发通常舍弃效果。
func adjust_hand(player: int,index: int) -> bool:
	if is_game_over or current_phase != Enums.Phase.HAND_ADJUST or player != active_player_id: return false
	if index < 0 or index >= hand[player].size() or hand[player].size() <= hand_limit: return false
	graveyard[player].append(hand[player].pop_at(index))
	if hand[player].size() == hand_limit:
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

func leave_field(unit: UnitInstance, destination: Array, source: UnitInstance = null, top: bool = false, effect_destroyed: bool = false, allow_save: bool = true, after_destroy: Callable = Callable()) -> bool:
	if not unit or unit.face_down: return false
	var p := unit.owner_id
	var board := boards[p]
	if unit not in board.attack_slots + board.defense_slots: return false
	if print_mode and allow_save and (unit.is_destroyed() or effect_destroyed):
		if preload("res://core/PrintDestruction.gd").offer(self,unit,destination,source,top,effect_destroyed,after_destroy): return false
	# 通过破坏无效检查后才登记蛮牙击破。送墓、移回、载具破坏均不算。
	var draw_for := -1
	if print_mode and unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and (unit.is_destroyed() or effect_destroyed):
		var destroyer := source.card_data if source else (effect_chain.current_card if effect_destroyed and effect_chain.is_resolving else null)
		if destroyer and "蛮牙" in destroyer.subtypes:
			var controller := source.owner_id if source else effect_chain.current_controller
			if controller >= 0 and _wolf_blood(controller): draw_for = controller
	clear_damage_transfer(unit)
	board.remove_unit(unit.current_zone,unit.slot_index)
	if draw_for >= 0: draw_card(draw_for)
	if unit.card_data.id == "SP-95": refresh_colonies()
	if unit.card_data.id == "SX-02":
		for side in 2:
			for ally: UnitInstance in boards[side].attack_slots + boards[side].defense_slots:
				if ally and ally.horn_counters > 0 and ally.is_destroyed(): leave_field(ally,graveyard[side])
	if print_mode and source and (unit.is_destroyed() or effect_destroyed):
		preload("res://core/PrintFormation.gd").on_destroy(self,source,unit)
		preload("res://core/FantasyDamage.gd").on_destroy(self,source,unit)
	clear_attached_enchantments(unit)
	# π 等可结界于对方战魂。由结界的控制者清理对应魔法位。
	var other_board := boards[1-p]
	for slot: int in other_board.shield_targets.keys():
		if other_board.shield_targets[slot] == unit:
			send_magic_to_grave(1-p,other_board.remove_magic(slot))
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
			elif shield.id in ["M2-93","G2-213"]: heal_by_magic(p,3)
			elif print_mode and shield.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(shield, "ON_LEAVE"):
				pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":shield})
	# 白皮书 919 / 842：载具离场时结算搭载的战魂（M1-28 回手，其余送墓）
	if not unit.mounted_spirits.is_empty():
		var return_riders := unit.card_data.id == "M1-28"
		for i in unit.mounted_spirits.size():
			leave_mounted_spirit(p,unit.mounted_spirits[i],unit.mounted_unit(i),return_riders,source)
		unit.mounted_spirits.clear()
		unit.mounted_units.clear()
		unit.rider_bonuses.clear()
		if return_riders and not is_game_over:
			draw_card(p)
	# 白皮书 830：战魂离场时，结界于其上的灵魂武装送往墓地
	if not unit.attached_arms.is_empty():
		for arm_info: Dictionary in unit.attached_arms:
			var arm_card: CardData = arm_info.get("card")
			if arm_card:
				preload("res://core/PrintArms.gd").leave(self,unit,arm_card,source)
		unit.attached_arms.clear()
	if print_mode and unit.card_data.id in ["MR-31","MR-32","MR-33"] and not unit.effects_suppressed_this_turn:
		for side in 2: curse_counters[side] += 1
	if print_mode and unit.card_data.id.begins_with("TOKEN-"):
		preload("res://core/FantasyEvents.gd").on_leave(self,unit,source,false,unit.is_destroyed() or effect_destroyed)
	if unit.card_data.id.begins_with("TOKEN-"):
		if after_destroy.is_valid(): after_destroy.call()
		return true # 828.2 指示物离场即消失。
	# 600.3 控制权转移后，离场的战魂回到其拥有者的场外区域。
	if unit.original_owner_id >= 0 and unit.original_owner_id != p:
		for piles: Array in [hand,deck,graveyard,removed]:
			if is_same(destination,piles[p]):
				p = unit.original_owner_id
				unit.owner_id = p
				destination = piles[p]
				break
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
	if print_mode:
		preload("res://core/FantasyEvents.gd").on_leave(self,unit,source,not banished and is_same(destination,graveyard[p]),unit.is_destroyed() or effect_destroyed)
	if print_mode and unit.card_data.id in ["M1-34","M1-35","M1-36","M1-37","G1-06","G1-24"]:
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	elif print_mode and unit.card_data.id not in preload("res://core/PrintDestruction.gd").PREVENT_ONLY and unit.card_data.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(unit.card_data,"ON_LEAVE"):
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	if not banished and after_destroy.is_valid(): after_destroy.call()
	return not banished

## 802.4、842.1。乘员离场时，武装和魔法跟随其基础战魂。
func leave_mounted_spirit(p: int, card: CardData, rider: UnitInstance, to_hand: bool = false, source: UnitInstance = null) -> void:
	var owner := p
	if rider:
		if rider.original_owner_id >= 0: owner = rider.original_owner_id
		clear_damage_transfer(rider)
		for side in 2:
			var board := boards[side]
			for slot: int in board.shield_targets.keys():
				if board.shield_targets[slot] == rider:
					_move_rider_enchantment(side,board.remove_magic(slot),to_hand)
		for entry: Dictionary in rider.attached_enchantments:
			_move_rider_enchantment(entry.owner_id,entry.card,to_hand)
		rider.attached_enchantments.clear()
		for arm: Dictionary in rider.attached_arms:
			if to_hand: hand[p].append(arm.card)
			else: preload("res://core/PrintArms.gd").leave(self,rider,arm.card,source)
		rider.attached_arms.clear()
	if to_hand: hand[owner].append(card)
	else: graveyard[owner].append(card)

func _move_rider_enchantment(owner: int, card: CardData, to_hand: bool) -> void:
	if not card: return
	if to_hand:
		hand[owner].append(card)
		return
	send_magic_to_grave(owner,card)
	if card.id in ["M2-94","G2-211"]: draw_card(owner)
	elif card.id in ["M2-93","G2-213"]: heal_by_magic(owner,3)
	elif print_mode and card.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(card,"ON_LEAVE"):
		pending_leave_triggers.append({"kind":"magic_leave","owner_id":owner,"card":card})

func clear_damage_transfer(unit: UnitInstance) -> void:
	damage_transfers.erase(unit)
	for target: UnitInstance in damage_transfers.keys():
		if damage_transfers[target] == unit: damage_transfers.erase(target)

func clear_attached_enchantments(unit: UnitInstance) -> void:
	for entry: Dictionary in unit.attached_enchantments:
		send_magic_to_grave(entry.owner_id,entry.card)
	unit.attached_enchantments.clear()

func send_magic_to_grave(owner_id: int,card: CardData,by_activation: bool = false) -> void:
	if not card: return
	graveyard[owner_id].append(card)
	if print_mode and by_activation and card.id == "M6-92" and not boards[owner_id].face_up_units().is_empty():
		pending_leave_triggers.append({"kind":"magic_broken","owner_id":owner_id,"card":card})
	if not print_mode or card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or "木灵" not in card.subtypes: return
	for unit: UnitInstance in boards[owner_id].face_up_units():
		if unit.card_data.id == "M1-44" and not unit.effects_suppressed_this_turn:
			pending_leave_triggers.append({"kind":"magic","owner_id":owner_id,"card":card,"source":unit})
			return

## DF-85 只限制对方战魂，主动和效果移动均在操作时重新检查。
func _wind_pressure_blocks(unit: UnitInstance) -> bool:
	if not unit.card_data or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var opponent := boards[1-unit.owner_id]
	for magic: CardData in opponent.magic_slots:
		if not magic or magic.id != "DF-85": continue
		if boards[unit.owner_id].immune_to_opponent_magic_effects(unit,magic): return false
		for ally: UnitInstance in opponent.face_up_units():
			if ally.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "鸟" in ally.card_data.subtypes: return true
		return false
	return false

## 白皮书 502.2、603。检查与实际操作共用，不能把主动移动的限制套到卡牌效果上。
func voluntary_move_error(player: int, unit: UnitInstance, destination: Enums.ZoneType, slot: int) -> String:
	if is_game_over or current_phase != Enums.Phase.ACTION or player != active_player_id or not has_priority(player):
		return "仅能在己方行动阶段持有优先权时移动"
	if response_player >= 0 or effect_chain.is_open or effect_chain.is_resolving or not pending_combat.is_empty():
		return "请等连锁和战斗结束"
	if not pending_leave_triggers.is_empty() or not pending_turn_start.is_empty() or not pending_unit_damage_triggers.is_empty() or not pending_damage_prevention_triggers.is_empty():
		return "请先结算待处理效果"
	if not unit or unit.owner_id != player or unit.face_down or unit.is_destroyed() or not unit.card_data:
		return "请选择己方明置战魂或载具"
	var board := boards[player]
	if unit.card_data.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] or unit not in board.face_up_units():
		return "只能移动战区中的战魂或载具"
	if destination not in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE] or destination == unit.current_zone:
		return "请选择另一战区"
	if not board.is_slot_empty(destination,slot): return "请选择空位"
	if _wind_pressure_blocks(unit): return "风压禁止战魂移动战区"
	if unit.entered_turn >= current_turn: return "进场回合不能主动移动"
	if unit.last_move_turn == current_turn: return "本回合已主动移动"
	if unit.has_attacked_this_turn or unit.attacks_performed_this_turn > 0: return "攻击宣言后不能主动移动"
	if unit.pi_seals > 0 or (not unit.effects_suppressed_this_turn and unit.card_data.id in ["M11-14","M12-16"]):
		return "该单位不能移动"
	for side: BoardState in boards:
		for i: int in side.shield_targets:
			if side.shield_targets[i] == unit and _prevents_voluntary_move(side.magic_slots[i]): return "结界禁止主动移动"
	for entry: Dictionary in unit.attached_enchantments:
		if _prevents_voluntary_move(entry.card): return "结界禁止主动移动"
	return ""

static func _prevents_voluntary_move(c: CardData) -> bool:
	return c != null and c.id in ["SA-95","SA-96","S8-113","S9-40","ST-39","ST-51","M7-67"]

func move_voluntarily(player: int, unit: UnitInstance, destination: Enums.ZoneType, slot: int) -> bool:
	if not voluntary_move_error(player,unit,destination,slot).is_empty(): return false
	if not move_unit(unit,destination,slot): return false
	unit.last_move_turn = current_turn
	return true

## 主动移动与效果移动共用换区及移动触发。
func move_unit(unit: UnitInstance,destination: Enums.ZoneType,slot: int) -> bool:
	if not unit or unit.owner_id < 0 or unit.owner_id >= boards.size() or _wind_pressure_blocks(unit): return false
	var owner := unit.owner_id
	var from_zone := unit.current_zone
	if not boards[owner].move_between_zones(unit,destination,slot): return false
	zone_moved(unit,from_zone)
	return true

func zone_moved(unit: UnitInstance,from_zone: Enums.ZoneType) -> void:
	var owner := unit.owner_id
	var destination := unit.current_zone
	if print_mode and unit.card_data.id in ["M1-59","M1-60","M1-61","M1-62"] and not unit.effects_suppressed_this_turn:
		pending_leave_triggers.append({"kind":"zone","owner_id":owner,"card":unit.card_data,"unit":unit,"from_zone":from_zone,"to_zone":destination})
