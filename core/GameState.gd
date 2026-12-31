class_name GameState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const EffectChainModel = preload("res://core/EffectChain.gd")
const Formations := preload("res://core/Formations.gd")
const GraveReferences := preload("res://core/GraveReferences.gd")
const Activated := preload("res://core/ActivatedEffect.gd")
const Early := preload("res://core/EarlyRules.gd")
const Packs := preload("res://core/PackEvents.gd")
const StartEffects = preload("res://core/TurnStartEffects.gd")

var print_mode := false
## 双人裁判按触发所属方逐次询问，避免单机的非本机玩家自动代选。
var manual_damage_queue := false

## 关卡只监听已落地的事件。普通对局没有监听者，也没有场外攻击者。
signal action_began(state: GameState)
signal end_effects_completed(state: GameState)
signal mana_committed(state: GameState)
signal life_reduced(state: GameState, player: int)
## 只发送实际展示的卡。检视范围和候选列表由当前操作者单独查看。
signal card_revealed(player: int, card: CardData)
var guest_attacker: UnitInstance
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
var end_after_chain := false
var after_draw_window := false
## 自由时机二只绑定本次实际的攻击者和被攻击者，槽号不能替代单位实例。
var pending_combat: Dictionary = {}
var battle_intent_cancelled := false

var next_attachment_serial := 1
## 206.1.d、828。战区内指示物用正序号，其他区域新放置的指示物用负序号。
var next_field_mark := -1
var stone_marks: Dictionary[int,Array] = {}
## 圣诞卡以开局月份为准。对局中不反复读取系统时间，回放可恢复此值。
var calendar_month: int = int(Time.get_date_dict_from_system().month)
var _refreshing_print_effects := false

## 209.3–6、831。当前查询/结算的来源只在这一层生效，不能凭卡面含「起动」判断所有效果。
var _scope_kind := ""
var _scope_controller := -1
var _scope_card: CardData
var _scope_unit: UnitInstance
var _scope_from_stone := false
var current_effect_card: CardData:
	get:
		if not _scope_kind.is_empty(): return _scope_card
		return effect_chain.current_card if effect_chain and effect_chain.is_resolving else null

var current_effect_controller: int:
	get:
		if not _scope_kind.is_empty(): return _scope_controller
		return effect_chain.current_controller if effect_chain and effect_chain.is_resolving else -1

var current_effect_kind: String:
	get:
		if not _scope_kind.is_empty(): return _scope_kind
		if not effect_chain or not effect_chain.is_resolving: return ""
		match effect_chain.current_source_zone:
			"field","arm","magic","formation","mana","graveyard","grave","removed","hand_effect","hand_skill": return "activation"
			"hand":
				var card := effect_chain.current_card
				if card and card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return "spell"
			"extra","extra_deck","removed": return "rule"
		return ""

var current_effect_from_stone: bool:
	get:
		if not _scope_kind.is_empty(): return _scope_from_stone
		return effect_chain and effect_chain.is_resolving and effect_chain.current_source_zone in ["mana","hand_stone"]

## 查询起动选项只标记目标检验，保留原付费命令。触发式跨步骤选择时每次恢复对应标记。
func with_effect_scope(kind: String, controller: int, builder: Callable, wrap_followups: bool = false,
		origin: CardData = null, unit: UnitInstance = null, from_stone: bool = false) -> Dictionary:
	var saved_from_stone := _scope_from_stone
	_scope_from_stone = from_stone
	var saved_unit := _scope_unit
	_scope_unit = unit
	var saved_card := _scope_card
	_scope_card = origin
	var saved_kind := _scope_kind
	var saved_controller := _scope_controller
	_scope_kind = kind
	_scope_controller = controller
	var options: Dictionary = builder.call()
	_scope_from_stone = saved_from_stone
	_scope_unit = saved_unit
	_scope_card = saved_card
	_scope_kind = saved_kind
	_scope_controller = saved_controller
	if not wrap_followups or options.is_empty(): return options
	var out := {}
	for label: String in options:
		var next := preload("res://core/PrintDuel.gd").resolve.bind(options[label])
		out[label] = with_effect_scope.bind(kind,controller,next,true,origin,unit,from_stone)
	return out

func refresh_print_effects() -> void:
	if not print_mode or _refreshing_print_effects: return
	_refreshing_print_effects = true
	var saved_kind := _scope_kind
	var saved_controller := _scope_controller
	_scope_kind = "automatic"
	_scope_controller = -1
	for _round in 16:
		preload("res://core/EarlyAuras.gd").refresh(self)
		if not Packs.M23.refresh(self): break
	preload("res://core/G2Silo.gd").stat_changes(self)
	_scope_kind = saved_kind
	_scope_controller = saved_controller
	_refreshing_print_effects = false
	if not _protected_zero.is_empty(): _check_protected_zero()

func can_pay_hand(p: int, card: CardData, x: int = -1) -> bool:
	return preload("res://core/HandCost.gd").met(self,p,card,x)

func hand_total(p: int, card: CardData, x: int = -1) -> int:
	const Cost := preload("res://core/HandCost.gd")
	return Cost.total(Cost.amounts(self,p,card,x))

func free_deployment(c: CardData,p: int = -1) -> bool:
	return c.has_flash or (print_mode and (c.id == "S2-02" or (p >= 0 and preload("res://core/DiyWei.gd").flash(self,p,c))))

func has_instant(p: int,c: CardData) -> bool:
	if c.is_instant: return true
	if print_mode and c.id == "FH-19" and preload("res://core/HandPlacements.gd").has_fairy(self,p): return true
	if print_mode and preload("res://core/M23Auras.gd").hand_instant(self,p,c): return true
	if print_mode and c.card_type == Enums.CardType.BATTLE_SPIRIT and "鸟" in c.subtypes and hand_total(p,c) <= 4:
		if preload("res://core/EarlyAuras.gd").in_slot(self,p,"S1-04"): return true
	if print_mode:
		for unit: UnitInstance in boards[p].face_up_units():
			if unit.card_data == c and unit.effects_suppressed_this_turn: return false
	if CardDatabase.canonical_id(c) == "M1-22": return preload("res://core/M1Units.gd").has_merfolk(boards[p])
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

## 405.2、840.2。命运之海替代魔法区，结界仍可放在基础卡下。
func sea_blocks_card(p: int,c: CardData) -> bool:
	return boards[p].sea_replaces_magic and (c.card_type == Enums.CardType.FORMATION \
		or (c.card_type == Enums.CardType.CONTINUOUS_SPELL and not c.is_enchant))

func permits_card(p: int,c: CardData,face_down: bool = false) -> bool:
	if is_game_over or not c: return false
	if sea_blocks_card(p,c): return false
	if effect_chain and effect_chain.is_resolving:
		if p != effect_chain.current_controller: return false
		return has_play_source(p,c) and _resolving_play.face_down == face_down
	if print_mode and used.has("no_hand:%d" % p): return false
	if c.is_round_unique and used.has("ru_%d_%s" % [p,c.card_name]): return false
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
			if not free_deployment(c,p) and not free_deployment(other,p): return true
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

func queue_chain_effect(player: int, card: Variant, source_zone: String, label: String, effect: Callable, response_action: bool = false, source_unit: UnitInstance = null, source_slot: int = -1) -> bool:
	if not effect.is_valid() or not has_priority(player): return false
	var from_extra_spell := source_zone == "extra_spell"
	if from_extra_spell:
		if not card is CardData or not preload("res://core/GalaxyExtra.gd").can_use(self,player,card): return false
		source_zone = "hand"
	var formation := effect.get_object() as Formations.Declaration
	if formation and source_zone == "extra_formation": source_zone = "extra"
	if formation and (not formation.valid(self,player,card,source_zone) or not Formations.available(self,player,card)): return false
	if source_zone in ["extra","extra_deck"] and card is CardData and card.card_type == Enums.CardType.FORMATION and not formation: return false
	if EffectChainModel.awaiting_targets(effect): return false
	var attached := effect.get_object() as Activated
	if attached and attached.pile_context and (card != attached.pile_context.card or source_zone != attached.pile_context.zone): return false
	if attached and attached.magic_source:
		card = attached.magic_source
		source_zone = "magic"
		source_unit = null
	elif attached and attached.arm_source:
		source_unit = attached.unit_source
		if not source_unit or source_unit.owner_id != player or source_unit.face_down: return false
		card = attached.arm_source
		source_zone = "arm"
	elif attached and attached.unit_source:
		source_unit = attached.unit_source
		if source_unit.owner_id != player or source_unit.face_down: return false
		card = source_unit.card_data
		source_zone = "field"
	if source_zone == "field" and card is CardData and card.card_type == Enums.CardType.CONTINUOUS_SPELL:
		source_zone = "magic"
	var covered := effect.get_object() is EffectChainModel.CoveredPlay
	var variable := effect.get_object() as EffectChainModel.XPlay
	if from_extra_spell and (source_zone != "hand" or covered): return false
	var declared_x := variable.x if variable else -1
	if variable and (source_zone != "hand" or not card is CardData or not card.variable_cost or declared_x < 0): return false
	if source_zone in ["hand","hand_stone"] and not from_extra_spell and (not card is CardData or card not in hand[player]): return false
	if source_zone == "hand_stone" and (not can_place_mana(player) or used.has("no_hand:%d" % player)): return false
	if source_zone == "extra_formation" and (not card is CardData or card not in extra_deck[player] or card.card_type != Enums.CardType.FORMATION): return false
	if source_zone == "extra_stone" and (not card is CardData or not can_use_extra_stone(player,card)): return false
	if source_zone == "hand":
		if not permits_card(player,card,covered): return false
		if print_mode:
			if covered:
				if not ActionValidator.can_pay_ambush(card,available_mana(player)): return false
			elif (card.variable_cost and not variable) or not can_pay_hand(player,card,declared_x):
				return false
			if card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and used.has("silence%d" % player): return false
	var activation := effect.get_object() as Activated
	var declaration := effect.get_object() as Activated.Declaration
	if declaration and declaration.validate.is_valid() and declaration.validate.call() != true: return false
	if activation and (activation.owner != player or not activation.legal()): return false
	if is_turn_window() or current_phase == Enums.Phase.COMBAT_SUB: response_action = true
	if effect_chain == null: effect_chain = EffectChainModel.new()
	var opened_here := false
	if not effect_chain.is_open:
		if not effect_chain.begin(player): return false
		response_player = player
		opened_here = true
	if not effect_chain.queue(player,card,source_zone,label,effect,response_action,source_unit,source_slot):
		if opened_here:
			effect_chain.finish()
			response_player = -1
		return false
	if source_zone == "hand":
		var link: Dictionary = effect_chain.items.back()
		link["x"] = declared_x
		link["total_cost"] = hand_total(player,card,declared_x)
		if from_extra_spell: link["source_origin"] = "extra_deck"
	elif print_mode and card is CardData:
		var token: Variant = preload("res://core/DamageReplacements.gd").source_token(self,player,card,source_zone,source_unit,source_slot,effect)
		if token != null: effect_chain.items.back()["damage_source"] = token
	if activation: activation.declare()
	if declaration and declaration.prepare.is_valid(): declaration.prepare.call()
	if formation: formation.reserve()
	# 入链成功后才移出一张。取消、失去优先权和连锁已满都不影响手牌。
	if from_extra_spell:
		preload("res://core/GalaxyExtra.gd").record_origin(self,player,card)
		extra_deck[player].erase(card)
	elif source_zone in ["hand","hand_stone"]: hand[player].erase(card)
	if source_zone == "extra_formation": extra_deck[player].erase(card)
	response_player = effect_chain.priority_player
	return true

## 304.3。仅取消指定的「使用中的卡牌」。同一 CardData 的别份使用不受影响。
## 取消既不算手牌舍弃，也不算进场后离场，不占通常部署及回合唯一次数。
func cancel_hand_link(link: Dictionary,destination: String = "grave") -> bool:
	if is_game_over or not effect_chain.is_resolving or link.get("source_zone") != "hand" or link.get("face_down",false): return false
	if destination not in ["grave","removed","bottom","top","hand"]: return false
	for i in effect_chain.items.size():
		if not is_same(effect_chain.items[i],link): continue
		var p: int = link.controller
		var c: CardData = link.card
		# 911.3。进入连锁后仍是「使用中」，对手不能取消具有圣域的魔法。
		if current_effect_controller == 1-p and c.is_sanctuary and preload("res://core/FieldMagic.gd").is_spell(c):
			return false
		effect_chain.items.remove_at(i)
		if link.get("source_origin") == "extra_deck" and destination in ["bottom","top","hand"]:
			destination = "removed"
		match destination:
			"grave":
				graveyard[p].append(c)
				record_grave(p,c,"chain",true)
			"removed":
				removed[p].append(c)
				queue_banish_trigger(p,c,"chain")
			"bottom": deck[p].append(c)
			"top": deck[p].push_front(c)
			"hand": hand[p].append(c)
		return true
	return false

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
	GraveReferences.release_finished(self)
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
	refresh_print_effects()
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
	if not has_play_source(player,card):
		return not effect_chain.is_resolving and preload("res://core/GalaxyExtra.gd").can_use(self,player,card)
	if _resolving_play.get("source_origin") == "extra_deck" and not can_enter_from(player,card,"extra_deck"): return false
	if print_mode and not preload("res://core/GalaxyExtra.gd").can_enter(self,player,card): return false
	if print_mode and not effect_chain.is_resolving and (_seal_blocks(player) or used.has("ru_%d_%s" % [player,card.card_name])): return false
	return effect_chain.is_resolving or (not used.has("silence%d" % player) and can_pay_hand(player,card))

func consume_play_source(player: int, card: CardData, as_stone: bool = false) -> void:
	if effect_chain.is_resolving:
		assert(has_play_source(player,card,as_stone))
		_hand_play_succeeded = true
	else:
		if not as_stone and card not in hand[player] and preload("res://core/GalaxyExtra.gd").can_use(self,player,card):
			preload("res://core/GalaxyExtra.gd").record_origin(self,player,card)
			extra_deck[player].erase(card)
		else:
			hand[player].erase(card)
		if not as_stone and card.card_type == Enums.CardType.CONTINUOUS_SPELL:
			Packs.used(self,player,card,hand_total(player,card))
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
		record_grave(item.controller,item.card,"chain",false)
		return null
	_hand_play_succeeded = false
	# 盖放及作为灵石使用的卡没有可公开的原卡名。
	if item.face_down or item.source_zone == "hand_stone": return null
	Packs.used(self,item.controller,item.card,int(item.get("total_cost",item.card.total_cost)))
	return item.card

func finish_chain_resolution() -> void:
	complete_chain_card()
	GraveReferences.release_finished(self,true)
	if effect_chain:
		# 对局在连锁中途结束时，仍需回收尚未弹出的使用中副本。
		for link: Dictionary in effect_chain.items:
			if link.source_zone in ["hand","hand_stone","extra_formation"]: graveyard[link.controller].append(link.card)
		effect_chain.finish()
	response_player = -1
	# 进入战斗前仅提出攻击意向。连锁已结清，回到行动阶段重新选择，不登记攻次。
	if pending_combat.get("stage","") == "before":
		pending_combat = {}
		battle_intent_cancelled = true
	if end_after_chain:
		end_after_chain = false
		if not is_game_over and current_phase == Enums.Phase.ACTION:
			next_turn(true)
			return
	if not is_game_over and (is_turn_window() or has_valid_combat_target()):
		begin_priority_window(active_player_id)

## 同行指令只在该次战斗内登记一个代理。不能被列举为场上单位或空位。
func can_join_combat(unit: UnitInstance) -> bool:
	if not unit or unit.owner_id != active_player_id: return false
	if unit == guest_attacker:
		return unit.owner_id == 0 and not unit.face_down and not unit.is_destroyed()
	return unit in boards[active_player_id].face_up_units()

func has_attacking_unit(include_intent: bool = false) -> bool:
	if pending_combat.is_empty() or is_game_over: return false
	if current_phase != Enums.Phase.COMBAT_SUB and (not include_intent or pending_combat.get("stage","") not in ["before","declare"]): return false
	var attacker: UnitInstance = pending_combat.attacker
	if not can_join_combat(attacker) or not attacker.can_attack(): return false
	return boards[active_player_id].in_attack_zone(attacker) or ActionValidator.has_advance(self,attacker)

## 503.7.b–d 原目标失效时先结清栈，随后直接退回选择攻击对象。
func has_valid_combat_target(include_intent: bool = false) -> bool:
	if not has_attacking_unit(include_intent): return false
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
## 829。键是原受击的玩家编号或战场实例，值是代受下一次伤害的实例。
var damage_transfers: Dictionary[Variant, UnitInstance] = {}
var battle_attacker: UnitInstance:
	get: return pending_combat.get("attacker")
var battle_defender: UnitInstance:
	get: return pending_combat.get("defender")
## 同名实卡共享 CardData。进区流水号绑定这一次进区，不随槽位、同名副本移动。
var _stone_ids: Array[Array] = [[], []]
## 600.3。只有拥有者与法力区控制者不一致时才登记，键用实体序号而非共享 CardData。
var _stone_owners: Dictionary[int,int] = {}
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
var galaxy_extra_origins: Array[Dictionary] = [{},{}]

## 手牌 (P0 / P1)
var hand: Array[Array] = [[], []]

## 法力区：存放已激活的法力石属性枚举 Array[Enums.Element]
var mana_zone: Array[Array] = [[], []]

## 墓地
var graveyard: Array[Array] = [[], []]
var grave_references: Dictionary = {}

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
	galaxy_extra_origins = [{},{}]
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
	for board: BoardState in boards:
		board.bind_duel(self)
		board.layout_changed.connect(refresh_print_effects)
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

## 503.8.a。战斗自由时机结束后，战斗伤害及其触发仍在同一战斗阶段内。
## 只在实际执行和枚举该批选择时生效，不影响下一次行动或另一局。
var during_battle := false

func resolve_battle_step(action: Callable) -> Dictionary:
	var saved := during_battle
	var previous := pending_leave_triggers.duplicate()
	during_battle = true
	var result: Dictionary = action.call()
	during_battle = saved
	for event: Dictionary in pending_leave_triggers:
		var existed := false
		for known: Dictionary in previous:
			if is_same(known,event):
				existed = true
				break
		if not existed: event["in_battle"] = true
	return result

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

const DrawReplacement := preload("res://core/M1Portal.gd")

## 103.2。先检查抽牌是否替代。需要选择移出牌时返回空，排入玩家的待决选择。
func draw_card(player_id: int) -> CardData:
	if is_game_over or current_phase == Enums.Phase.OPENING:
		return null
	var source := DrawReplacement.source(self,player_id)
	if source: return DrawReplacement.single(self,player_id,source)
	return _draw_to_hand(player_id)

func draw_batch(p: int,count: int) -> void:
	DrawReplacement.batch(self,p,count)

func draw_then(p: int,count: int,after: Callable = Callable()) -> Dictionary:
	return DrawReplacement.sequence(self,p,count,after)

func _draw_to_hand(player_id: int) -> CardData:
	if deck_immune_to_effect(player_id): return null
	if deck[player_id].is_empty():
		trigger_loss(player_id, "牌库耗尽，无法抽牌 (Deck Out)",true)
		return null
	
	var card: CardData = deck[player_id].pop_front()
	hand[player_id].append(card)
	return card

# 选择权只属于当前这一步。卡牌的控制者和效果来源仍为原连锁环的控制者。
class PlayerChoice extends RefCounted:
	var player: int
	var action: Callable

	func execute(_keep: RefCounted) -> Variant:
		return action.call()

func with_choice_player(player: int,options: Dictionary) -> Dictionary:
	assert(player in [0,1])
	var out := {}
	for key: String in options:
		var entry := PlayerChoice.new()
		entry.player = player
		entry.action = options[key]
		out[key] = entry.execute.bind(entry)
	return out

func choice_player(options: Dictionary,fallback: int = -1) -> int:
	if options.is_empty(): return fallback
	var effect: Callable = options.values()[0]
	var choice := effect.get_object() as PlayerChoice
	return choice.player if choice else fallback

## 仅记录触发来源和快照。取到队首时才查询合法选择，不在事件中强引用局面。
## builder(s, event) 返回选项字典。PrintDuel 负责验证队首并只消费一次。
func queue_card_event(p: int, card: CardData, builder: Callable, detail: Dictionary = {}) -> void:
	if not print_mode or is_game_over or p not in [0,1] or not card or not builder.is_valid(): return
	var event := detail.duplicate()
	event.merge({"kind":"card_event","owner_id":p,"card":card,"builder":builder},true)
	pending_leave_triggers.append(event)

## 将一张手牌/牌库卡舍弃进墓地，并登记明确的舍弃触发。
## 400.3。场外送墓的去向替代先于送墓通知，不能取走墓地中已有的同名副本。
## 静默舍弃和回合末调整同样适用，但不额外产生舍弃事件。
func outside_to_grave(p: int,c: CardData) -> bool:
	c = GraveReferences.printed_card(self,c)
	if print_mode and c.id == "M14-52":
		deck[p].append(c)
		return false
	graveyard[p].append(c)
	return true

func discard_card(player_id:int,card:CardData,source_zone:String="hand",index:int = -1) -> bool:
	if current_phase == Enums.Phase.OPENING: return false
	if card == null or player_id < 0 or player_id > 1: return false
	if source_zone == "deck" and deck_immune_to_effect(player_id): return false
	var source: Array
	match source_zone:
		"hand": source = hand[player_id]
		"extra_deck":
			if not preload("res://core/GalaxyExtra.gd").is_available(self,player_id,card): return false
			source = extra_deck[player_id]
		_: source = deck[player_id]
	if index < 0: index = source.find(card)
	if index < 0 or index >= source.size() or source[index] != card: return false
	if source_zone == "extra_deck": preload("res://core/GalaxyExtra.gd").record_origin(self,player_id,card)
	source.remove_at(index)
	card = GraveReferences.printed_card(self,card)
	# 同印卡共用资源，给刚舍弃的兰摧玉折保留可辨认的实体。
	if print_mode and card.id == "JX-14" and card in graveyard[player_id]: card = card.duplicate() as CardData
	if not outside_to_grave(player_id,card): return true
	if print_mode and source_zone == "deck": preload("res://core/AkuniDeck.gd").sent(self,player_id,card)
	record_grave(player_id,card,source_zone,false)
	if print_mode and card.id == "JX-14":
		preload("res://core/JianxiaAdjustments.gd").magic_discarded(self,player_id,card)
	if print_mode and card.id == "M1-84":
		pending_leave_triggers.append({"kind":"discard","owner_id":player_id,"card":card})
	return true

func blocks_effect_move(unit: UnitInstance, controller: int, source: CardData = null) -> bool:
	if controller == 1-unit.owner_id and (unit.wei_protected or unit.has_skill("M14-52")): return true
	if source and preload("res://core/FieldMagic.gd").is_spell(source) and unit.card_data.immune_to_magic_move and not unit.effects_suppressed_this_turn: return true
	if preload("res://core/M1Formation.gd").protected(self,unit,controller,source): return true
	if controller == 1-unit.owner_id and (unit.has_skill("S2-01") or unit.temporary_enemy_move_protection): return true
	if unit.blocks_effect_move() or _wind_pressure_blocks(unit): return true
	if preload("res://core/VehicleGroups.gd").movement_protected(unit,controller): return true
	var p := unit.owner_id
	if p == controller or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if mana_count(p,Enums.Element.DARK) < 2: return false
	for ally: UnitInstance in boards[p].face_up_units():
		if ally.card_data.id == "M8-59" and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(self,ally) and unit.allows_effect(p,ally.card_data): return true
	return false

func can_move_grave(p: int,c: CardData,destination: String = "",controller: int = -1) -> bool:
	if not preload("res://core/G2Zones.gd").can_move_grave(self,p,c,destination): return false
	if controller < 0: controller = current_effect_controller
	return not Packs.M23.grave_protected(self,p,c,controller)

func can_enter_from(p: int,c: CardData,origin: String) -> bool:
	return preload("res://core/G2Zones.gd").can_enter_from(self,p,c,origin)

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
		"deck":
			if deck_immune_to_effect(player_id): return false
			source = deck[player_id]
		"extra": source = extra_deck[player_id]
		"graveyard":
			if not can_exile_grave(player_id) or not can_move_grave(player_id,card): return false
			source = graveyard[player_id]
		_: return false
	if source_zone == "graveyard":
		index = GraveReferences.grave_move_index(self,source,card,index)
	else:
		if index < 0: index = source.find(card)
		if index >= source.size() or (index >= 0 and source[index] != card): return false
	if index < 0: return false
	card = GraveReferences.printed_card(self,source.pop_at(index))
	removed[player_id].append(card)
	if source_zone == "graveyard":
		preload("res://core/ExtraMagicEvents.gd").departed(self,player_id,card)
	queue_banish_trigger(player_id,card,source_zone)
	refresh_print_effects()
	return true

## Record an actual banish event from any zone, including the battlefield.
func queue_banish_trigger(player_id:int,card:CardData,source_zone:String) -> void:
	if not print_mode or card == null: return
	if quiet_departure and source_zone in ["field","magic","arm"]: return
	preload("res://core/WesternForms.gd").on_banish(self,card)
	Packs.M23.on_banish(self,player_id,card,source_zone)
	var dark := mana_count(player_id,Enums.Element.DARK)
	var hand_draw := source_zone == "hand" and ((dark >= 2 and card.id in ["S12-C03","S12-C04","S12-C05","S12-C06"]) or (dark >= 1 and card.id == "S6-02"))
	var any_banish := card.id in ["M9-64","S6-03","S7-58","S8-45","S9-46","S11-C09","S9-121","S7-41"]
	if hand_draw or any_banish:
		var event := {"kind":"banish","owner_id":player_id,"card":card,"from_zone":source_zone}
		if card.id == "M9-64": event.effect_kind = "rule"
		pending_leave_triggers.append(event)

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
	if east_wind_blocks(p,controller): return false
	if current_effect_kind == "activation" and used.has("g2_aim_stone:%d" % serial): return false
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
	refresh_print_effects()

func add_stone(p: int, card: CardData, played: bool = false, from_field: bool = false, source_zone: String = "", owner: int = -1) -> void:
	var index := stones[p].size()
	mana_zone[p].insert(index,card.produced_mana())
	stones[p].append(card)
	var serial := stone_id(p,index)
	if owner in [0,1] and owner != p: _stone_owners[serial] = owner
	refresh_print_effects()
	if not from_field: Packs.stone(self,p,card,source_zone)
	if print_mode: preload("res://core/WesternEntryEvents.gd").stone_increased(self,p,played,_scope_unit)
	# 601.1、601.8 场内换区不属于进场，效果从场外放置也不属于使用进场。
	if print_mode and not from_field and not preload("res://core/PrintStoneEntry.gd").entry_line(card,played).is_empty():
		pending_leave_triggers.append({"kind":"stone_enter", "owner_id":p, "card":card, "stone_id":serial, "played":played})

func stone_owner(p: int,index: int) -> int:
	return _stone_owners.get(stone_id(p,index),p)

## 601.1、602.1。处于法力区的卡牌已在场上，移到战区不重复进场。
func stone_to_unit(p: int,serial: int,zone: Enums.ZoneType,slot: int) -> UnitInstance:
	if p not in [0,1] or is_game_over or zone not in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]: return null
	var i := stone_index(p,serial)
	if i < 0 or i >= mana_zone[p].size() or not can_target_stone(p,serial,p): return null
	var c: CardData = stones[p][i]
	var b := boards[p]
	if not b.allows_unit(c) or not b.is_slot_empty(zone,slot): return null
	var unit := UnitInstance.new(c,p,slot,zone)
	unit.entered_turn = current_turn
	unit.original_owner_id = stone_owner(p,i)
	if not b.place_unit(unit,zone,slot): return null
	take_stone(p,i,unit)
	return unit

func _replace_stone_face(p: int,i: int,incoming: CardData,owner: int) -> void:
	var serial := stone_id(p,i)
	if owner == p: _stone_owners.erase(serial)
	else: _stone_owners[serial] = owner
	stones[p][i] = incoming
	if prior_stone_colors.has(serial): prior_stone_colors[serial] = incoming.produced_mana()
	else: mana_zone[p][i] = incoming.produced_mana()
	var board := boards[p]
	for slot: int in board.shield_stones.keys():
		if board.shield_stones[slot] == serial and "遗迹兽" not in incoming.subtypes:
			send_magic_to_grave(p,board.remove_magic(slot),false,false)

## 804.2–7。法力区与战区各自保留目标、指示物、已结算的效果，持有者随实物交换。
func swap_stone_unit(p: int,serial: int,target: UnitInstance) -> bool:
	var i := stone_index(p,serial)
	if i < 0 or i >= mana_zone[p].size() or not can_target_stone(p,serial,p): return false
	if target not in boards[p].face_up_units() or target.card_data.id.begins_with("TOKEN-"): return false
	var stone: CardData = stones[p][i]
	if stone.card_name == target.card_data.card_name: return false
	var owner := stone_owner(p,i)
	_replace_stone_face(p,i,target.card_data,target.true_owner())
	target.original_owner_id = owner
	preload("res://core/PrintStones.gd").replace_print(self,target,stone)
	refresh_colonies()
	refresh_print_effects()
	return true

## 600.3、601.1、804.4–8。替换继承原位的序号、修正、已指定对象及符合条件的结界。
## 离场实物回原主区域。传入卡来自当前法力区一方自己的手牌、卡组或墓地。
func replace_stone(p: int,serial: int,incoming: CardData,source_zone: String,index: int = -1,controller: int = -1) -> bool:
	if p not in [0,1] or not incoming or is_game_over: return false
	if controller < 0: controller = p
	var i := stone_index(p,serial)
	if i < 0 or i >= mana_zone[p].size() or not can_target_stone(p,serial,controller): return false
	if not preload("res://core/M23Field.gd").stone_can_move(self,controller,p,serial): return false
	var old: CardData = stones[p][i]
	if source_zone == "deck" and deck_immune_to_effect(p): return false
	if old.card_name == incoming.card_name: return false
	var source: Array
	match source_zone:
		"hand": source = hand_for_stone(p) if effect_chain.current_source_zone == "mana" else hand[p]
		"deck": source = deck[p]
		"grave":
			if not can_move_grave(p,incoming,"stone",controller): return false
			source = graveyard[p]
		_: return false
	if index < 0: index = source.find(incoming)
	if index < 0 or index >= source.size() or source[index] != incoming: return false
	var owner := stone_owner(p,i)
	source.remove_at(index)
	_replace_stone_face(p,i,incoming,p)
	if used.has("exile_stone:%d" % serial) or (old.is_extra_deck and source_zone != "grave"):
		removed[owner].append(old)
		queue_banish_trigger(owner,old,"field")
	elif source_zone == "deck":
		deck[owner].insert(index if p == owner else 0,old)
	elif source_zone == "hand":
		hand[owner].append(old)
	else:
		graveyard[owner].append(old)
		record_grave(owner,old,"stone",false)
	refresh_colonies()
	refresh_print_effects()
	Packs.stone(self,p,incoming,source_zone)
	var muted := source_zone == "grave" and Packs.M23.grave_muted(self)
	if print_mode and not muted and not preload("res://core/PrintStoneEntry.gd").entry_line(incoming,false).is_empty():
		pending_leave_triggers.append({"kind":"stone_enter","owner_id":p,"card":incoming,"stone_id":serial,"played":false})
	return true

## 只用于离场。法力区移至战区时用 take_stone 交接给新实例。
func move_stone_out(p: int,index: int,destination: String) -> CardData:
	if destination not in ["hand","deck","grave","removed"]: return null
	var owner := stone_owner(p,index)
	if used.has("exile_stone:%d" % stone_id(p,index)): destination = "removed"
	var card := take_stone(p,index)
	if not card: return null
	if card.is_extra_deck and destination in ["hand","deck"]: destination = "removed"
	match destination:
		"hand": hand[owner].append(card)
		"deck": deck[owner].append(card)
		"removed":
			removed[owner].append(card)
			queue_banish_trigger(owner,card,"field")
		"grave":
			const BullReturn := preload("res://core/BullReturn.gd")
			var returns := BullReturn.caused_by_resonance(self,card)
			if returns: card = card.duplicate() as CardData
			graveyard[owner].append(card)
			record_grave(owner,card,"stone",true)
			if returns: BullReturn.sent(self,p,owner,card,Enums.ZoneType.MANA_ZONE)
	return card

func take_stone(p: int, index: int, moving_to: UnitInstance = null, defer_arm_check: bool = false) -> CardData:
	if index < 0 or index >= stones[p].size() or index >= mana_zone[p].size(): return null
	var serial := stone_id(p,index)
	var board := boards[p]
	var carried := preload("res://core/FieldCounters.gd").take_stone(self,p,serial)
	if moving_to: moving_to.receive_counters(carried)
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
	if moving_to: moving_to.original_owner_id = stone_owner(p,index)
	preload("res://core/FieldDelays.gd").to_unit(self,serial,moving_to)
	_stone_owners.erase(serial)
	_stone_ids[p].remove_at(index)
	mana_zone[p].remove_at(index)
	var taken: CardData = stones[p].pop_at(index)
	refresh_print_effects()
	if moving_to and moving_to.is_destroyed():
		preload("res://core/M1Units.gd").leave(self,moving_to,graveyard[p],null,true)
	if not defer_arm_check: check_arm_hosts(p)
	return taken


## 额外构筑的法力之印只改变产出。实体石下标及自由法力保留在 mana_zone。
## 对局每次交接切换座位并递增回合，因此奇数回合的非行动方为后手。
func available_mana(p: int) -> Array:
	var pool := mana_zone[p]
	var temporary: Array = used.get("turn_mana:%d" % p,[])
	if not temporary.is_empty(): pool = pool + temporary
	if not print_mode or current_turn < 1 or current_turn >= 8: return pool
	var opponent_turn := active_player_id != p
	if opponent_turn != (current_turn % 2 == 1): return pool
	for seal: CardData in extra_deck[p]:
		if not seal or seal.id not in ["M12-68","SP-67","SP-99","SP-100","SP-132"]: continue
		if seal.id == "SP-67":
			pool = pool.duplicate()
			for i in mini(stones[p].size(),pool.size()):
				if pool[i] == Enums.Element.NEUTRAL: pool[i] = -1
		elif not opponent_turn: return pool
		else: pool = pool.duplicate()
		if opponent_turn: pool.append(int(seal.primary_element))
		break
	return pool

func gain_turn_mana(p: int,element: Enums.Element) -> void:
	var key := "turn_mana:%d" % p
	if not used.has(key): used[key] = []
	used[key].append(element)

func mana_count(p: int, element: int = -1, reserved_water: int = 0) -> int:
	var pool := available_mana(p)
	if element < 0: return pool.size()-pool.count(-1)
	return ActionValidator.mana_count(pool,stones[p],element,reserved_water)

func meets_mana(p: int, card: CardData) -> bool:
	return ActionValidator.check_mana_threshold(card,available_mana(p),stones[p])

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
	elif card not in hand[p] or used.has("no_hand:%d" % p): return Callable()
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
	else: mana_zone[p].append(card.produced_mana())
	has_placed_mana_this_turn = true
	mana_committed.emit(self)
	return true

## 放置法力石进入法力区 (每回合限 1 次)
func place_mana(player_id: int, element: Enums.Element) -> bool:
	if not can_place_mana(player_id) or (print_mode and not allow_free_mana) or element not in Enums.Element.values():
		return false
	mana_zone[player_id].append(element)
	free_mana_count[player_id] += 1
	has_placed_mana_this_turn = true
	mana_committed.emit(self)
	return true

## 【核心机制】将手牌中的任意卡牌直接作为法力石充能进入法力区 (每回合限 1 次)
func place_card_as_mana(player_id: int, card: CardData) -> bool:
	if not can_place_mana(player_id) or used.has("no_hand:%d" % player_id): return false
	return _place_physical_stone(player_id,card,false)

## 卡组免疫只检查受到操作的一方。玩家本人和其他区域保留各自的免疫规则。
func deck_immune_to_effect(p: int,origin: CardData = null,actor: int = -1) -> bool:
	if not print_mode: return false
	var source := origin if origin else current_effect_card
	var controller := actor if actor >= 0 else current_effect_controller
	return preload("res://core/OfficialDamageRules.gd").deck_blocked(self,p,source) \
		or preload("res://core/AkuniDeck.gd").protected_deck(self,p,controller,source)

func deck_immune_to_activation(p: int) -> bool:
	return current_effect_kind == "activation" and used.has("g2_aim:%d" % p)

## M8-78 按实际受伤的战魂记录，不连带封锁同印号的另一只。
func east_wind_blocks(p: int, controller: int, source: CardData = null) -> bool:
	if controller != 1-p or not used.has("east_wind"): return false
	var unit := _scope_unit if not _scope_kind.is_empty() else effect_chain.current_unit
	if not unit or (source and source != unit.card_data): return false
	return used.has("east_wind:%d:%d" % [p,unit.get_instance_id()])

func player_immune_to(p: int, controller: int) -> bool:
	if east_wind_blocks(p,controller): return true
	if deck_immune_to_activation(p): return true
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
func apply_damage_to_player(player_id: int, amount: int, unpreventable: bool = false, source_owner: int = -1, adjusted: bool = false, divine: bool = false, after: Callable = Callable()) -> void:
	if not _apply_player_damage(player_id,amount,unpreventable,source_owner,adjusted,divine,after) and after.is_valid():
		after.call()

## 返回 true 表示转交伤害结算和后续动作。
func _apply_player_damage(player_id: int, amount: int, unpreventable: bool, source_owner: int, adjusted: bool, divine: bool, after: Callable) -> bool:
	if is_game_over or amount <= 0:
		return false
	if source_owner < 0: source_owner = current_effect_controller
	if print_mode and not adjusted and source_owner >= 0 and player_immune_to(player_id,source_owner): return false
	if not adjusted:
		if not unpreventable and print_mode and preload("res://core/EarlyCombat.gd").protected_side(self,player_id,current_effect_card,source_owner): return false
		if print_mode and preload("res://core/DamageResolver.gd").redirect_player_damage(self,player_id,amount,unpreventable,source_owner,divine,after): return true
		divine = divine or preload("res://core/G2Divine.gd").identify(self)
		if divine and preload("res://core/G2Divine.gd").forbidden(self,player_id): return false
		amount += preload("res://core/DamageResolver.gd").special_damage_bonus(self,player_id)
		amount = preload("res://core/DamageResolver.gd").player_amount(self,player_id,amount,unpreventable,true)
		if amount <= 0: return false
		# 法力、来源、转移和常驻防止已处理。玩家作出选择后使用同一次调整的结果。
		if print_mode:
			var hit := DamageResolver.Hit.new()
			hit.target = player_id
			hit.amount = amount
			hit.unpreventable = unpreventable
			hit.divine = divine
			var complete := DamageResolver._finish_player.bind(hit,after) if after.is_valid() else Callable()
			DamageResolver.apply_hit(self,player_id,hit,null,false,source_owner,complete)
			return true
	var before := player_hp[player_id]
	player_hp[player_id] = max(0, player_hp[player_id] - amount)
	if player_hp[player_id] < before:
		var source := _scope_unit if not _scope_kind.is_empty() else effect_chain.current_unit
		preload("res://core/OfficialDamageRules.gd").player_hit(self,source,false)
	if player_hp[player_id] <= 0:
		trigger_loss(player_id, "生命值归零",true)
		if is_game_over: return false
	preload("res://core/EarlyCombat.gd").hurt_player(self,player_id)
	preload("res://core/M1Dark.gd").hurt(self,player_id)
	life_reduced.emit(self, player_id)
	if is_game_over: return false
	if print_mode and source_owner == 1-player_id:
		preload("res://core/G2Relics.gd").player_hit(self,player_id)
	# 生命之泉只响应对方卡牌造成的实际伤害。此时不查看、抽取或移动盖牌。
	if source_owner == 1-player_id and destiny_sea_active[player_id] and not destiny_sea[player_id].is_empty():
		pending_leave_triggers.append({"kind":"sea","owner_id":player_id,"card":CardDatabase.get_card("M11-80")})
	return false

## 103.1、103.2 与封印Ⅱ。生命值不回填。空库抽牌被保护时抽不到卡，不记录下一次抽牌失败。
var _protected_zero: Dictionary = {}

func _check_protected_zero() -> void:
	for p: int in _protected_zero.keys():
		if is_game_over: return
		if player_hp[p] > 0:
			_protected_zero.erase(p)
		else:
			trigger_loss(p,"生命值归零",true)

func trigger_loss(loser_id: int, reason: String, by_rule: bool = false) -> void:
	if by_rule and preload("res://core/G2Seals.gd").protects_loss(self,loser_id):
		if player_hp[loser_id] <= 0: _protected_zero[loser_id] = true
		return
	is_game_over = true
	winner_id = get_opponent_id(loser_id)
	game_over_reason = reason

## 保留旧版暗影魔龙与摸卡阶段瞬间的抽牌后响应时点。
func is_draw_response_window() -> bool:
	return current_phase == Enums.Phase.DRAW or (current_phase == Enums.Phase.TURN_START and after_draw_window)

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
	
	# 重置当回合行动方所有单位的攻击标记
	for unit in boards[active_player_id].attack_slots:
		if unit != null:
			unit.reset_turn_flags()
	for unit in boards[active_player_id].defense_slots:
		if unit != null:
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
	# 501.1。抽到只限本方抽牌阶段的牌，也要保留抽牌后的合法窗口。
	if not after_draw_window:
		current_phase = Enums.Phase.DRAW
		if not skips_turn_draw():
			if DrawReplacement.pending_turn(self,active_player_id): return
			draw_card(active_player_id)
	finish_draw_step()

func finish_draw_step() -> void:
	if not after_draw_window:
		if not is_game_over:
			for c: CardData in hand[active_player_id]:
				if c.id == "S1-06" and can_pay_hand(active_player_id,c) and not used.has("no_hand:%d" % active_player_id):
					after_draw_window = true
					current_phase = Enums.Phase.TURN_START
					begin_priority_window(active_player_id)
					return
			for unit: UnitInstance in Early.Members.all_units(boards[1-active_player_id]):
				if preload("res://core/EarlyActions.gd").shadow_dragon_ready(self,unit):
					after_draw_window = true
					current_phase = Enums.Phase.TURN_START
					begin_priority_window(active_player_id)
					return
	after_draw_window = false
	if not is_game_over:
		current_phase = Enums.Phase.ACTION
		if used.has("shadow_dragon_action_player"):
			used["shadow_dragon_turn_owner"] = active_player_id
			active_player_id = used["shadow_dragon_action_player"]
		action_began.emit(self)

func required_attack() -> Dictionary:
	return preload("res://core/M23Spells.gd").required_attack(self)

## 504.2 自主请求结束要先完成强制攻击。卡牌效果直接结束行动时没有再次攻击的机会。
func next_turn(by_effect: bool = false) -> void:
	if is_game_over or not pending_combat.is_empty() or current_phase != Enums.Phase.ACTION or effect_chain.is_open: return
	if not by_effect and not required_attack().is_empty(): return
	var end_player: int = used.get("shadow_dragon_turn_owner",active_player_id)
	if begin_priority_window(end_player):
		active_player_id = end_player
		current_phase = Enums.Phase.END
		if print_mode: preload("res://core/FieldDelays.gd").finish_action(self)

## 已登记的待机效果独立于来源卡，直到本回合的自由时机结束。
func schedule_end_draw(player: int,amount: int = 1) -> void:
	var key := "pending_end_draw_%d" % player
	used[key] = int(used.get(key,0)) + amount

## 504.3 仅在空连锁上双方依次让过后执行一次，手牌调整之前仍是原玩家的回合。
func _finish_turn_end() -> void:
	current_phase = Enums.Phase.END_EFFECTS
	if print_mode:
		preload("res://core/FantasyEvents.gd").end_turn(self)
		preload("res://core/G2Effects.gd").end_turn(self)
		if is_game_over: return
		# 待机效果跟随发动者，非回合玩家在自由时机登记的抽牌也在本回合兑现。
		for p: int in [active_player_id,1-active_player_id]:
			preload("res://core/PrintArms.gd").end_turn(self,p)
			preload("res://core/M1Effects.gd").on_end(self,p)
			Packs.M23.on_end(self,p)
			draw_batch(p,int(used.get("pending_end_draw_%d" % p, 0)))
			if is_game_over: return
		for board in boards:
			for unit: UnitInstance in Early.Members.all_units(board):
				var banish_key := "banish_at_end_%d" % unit.get_instance_id()
				var return_key := "return_at_end_%d" % unit.get_instance_id()
				if used.has(banish_key):
					# 305.6、802.7。跟随搭载和替换，控制者仍为原施放者。
					var caster: int = used[banish_key] if used[banish_key] is int else unit.owner_id
					Early.move(self,caster,CardDatabase.get_card("G1-08"),unit,removed[unit.owner_id])
				elif used.has("destroy_at_end_%d" % unit.get_instance_id()):
					var marker: Variant = used["destroy_at_end_%d"%unit.get_instance_id()]
					Early.Members.leave(self,unit,graveyard[unit.owner_id],null,true,false,marker if marker is int else -1)
				elif used.has(return_key):
					var caster: int = used[return_key] if used[return_key] is int else unit.owner_id
					if not blocks_effect_move(unit,caster): Early.Members.leave(self,unit,hand[unit.owner_id],null,false,false,caster)
				elif unit.card_data.id == "P3-S33" and not unit.effects_suppressed_this_turn:
					Early.Members.leave(self,unit,hand[unit.owner_id])

		for p: int in [active_player_id,1-active_player_id]:
			preload("res://core/FieldDelays.gd").finish_stones(self,p)
			for n in int(used.get("burrow_draw:%d" % p,0)):
				draw_card(p)
				if is_game_over: return
		for unit: UnitInstance in returning_stones.duplicate():
			var p := unit.owner_id
			if unit in boards[p].face_up_units():
				leave_field(unit,stones[p])
			elif unit.card_data in graveyard[p] and can_move_grave(p,unit.card_data,"stone",p):
				graveyard[p].erase(unit.card_data)
				add_stone(p,unit.card_data,false,false,"grave")
		returning_stones.clear()
		preload("res://core/PrintSpells.gd").finish_turn(self)
		if is_game_over: return
		if not pending_leave_triggers.is_empty(): return
	complete_end_effects()

## 离场触发（如锐刺抽牌）仍属于本回合，可改变需要调整的手牌数量。
func complete_end_effects() -> void:
	if is_game_over or current_phase != Enums.Phase.END_EFFECTS or not pending_leave_triggers.is_empty(): return
	end_effects_completed.emit(self)
	if is_game_over: return
	if print_mode:
		for p in 2:
			for serial: int in prior_stone_colors:
				var slot := stone_index(p,serial)
				if slot >= 0: mana_zone[p][slot] = prior_stone_colors[serial]
		prior_stone_colors.clear()
		damage_transfers.clear()
		stone_modifiers.clear()
		preload("res://core/FieldDelays.gd").clear_turn_usage(self)
		exile_on_leave.clear()
		pending_unit_damage_triggers.clear()
		pending_damage_prevention_triggers.clear()
		for board in boards:
			board.defense_is_attack = false
			board.forbidden_names.clear()
			board.forbidden_unit_names.clear()
			for unit: UnitInstance in board.attack_slots + board.defense_slots:
				if unit:
					unit.max_dp -= unit.temporary_dp_bonus
					unit.temporary_dp_bonus = 0
					unit.current_dp = unit.max_dp - mini(unit.carried_damage,maxi(0,unit.max_dp-unit.current_dp))
					unit.carried_damage = 0
					unit.no_attack_this_turn = false
					unit.untargetable_magic = false
					unit.redirect_next_to_owner = false
					unit.prevent_all_damage = false
					unit.copied_kings.clear()
					unit.temporary_first_strike = false
					unit.current_ap -= unit.temporary_ap_bonus
					unit.temporary_ap_bonus = 0
					unit.temporary_piercing = false
					unit.temporary_max_attacks_per_turn = 0
					unit.temporary_defense = false
					unit.temporary_attack_from_defense = false
					unit.clear_stone_effects()
					unit.restore_printed_traits()
					unit.stats_suppressed_this_turn = false
					unit.rider_bonuses.clear()
					unit.has_stealth = false
					unit.effects_suppressed_this_turn = false
					unit.cannot_be_moved_by_card_effect_this_turn = false
					unit.temporary_enemy_move_protection = false
					unit.temporary_element = -1
					unit.has_defended_this_turn = false
					unit.defenses_this_turn = 0
					if unit.owner_id == active_player_id:
						unit.is_frozen = false
		preload("res://core/VehicleGroups.gd").end_turn(self)
		refresh_colonies()
		if hand[active_player_id].size() > hand_limit:
			current_phase = Enums.Phase.HAND_ADJUST
			return
	_advance_turn()

## 504.3.e 手动调整只把选中的那一张移至墓地，不触发通常舍弃效果。
func adjust_hand(player: int,index: int) -> bool:
	if is_game_over or current_phase != Enums.Phase.HAND_ADJUST or player != active_player_id: return false
	if index < 0 or index >= hand[player].size() or hand[player].size() <= hand_limit: return false
	outside_to_grave(player,hand[player].pop_at(index))
	if hand[player].size() == hand_limit:
		_advance_turn()
	return true

func _advance_turn() -> void:
	active_player_id = get_opponent_id(active_player_id)
	current_turn += 1
	refresh_print_effects()
	current_phase = Enums.Phase.DRAW
	start_turn()

# 实卡的区域移动统一应用离场替代，按单位实例记录到回合结束。
var removed: Array[Array] = [[], []]
var exile_on_leave: Dictionary = {}
## 踏浪履的本次移出不会触发效果。仍按通常过程清理结界、伤害转移及所属关系。
var quiet_departure: UnitInstance

## 600.3 只在实际落入场外区域的那一步改归属。离场触发仍由离场前控制者处理。
func destination_for_owner(unit: UnitInstance, destination: Array) -> Array:
	var q := unit.true_owner()
	for zones: Array in [hand,deck,graveyard,removed]:
		if is_same(destination,zones[1-q]): return zones[q]
	return destination

func leave_field(unit: UnitInstance, destination: Array, source: UnitInstance = null, top: bool = false, effect_destroyed: bool = false, effect_owner: int = -1, combat_destroyed: bool = false, allow_save: bool = true, after_destroy: Callable = Callable()) -> bool:
	if not unit or unit.face_down: return false
	var p := unit.owner_id
	var board := boards[p]
	if unit not in board.attack_slots + board.defense_slots: return false
	if preload("res://core/G2Zones.gd").blocks_return(self,unit,destination): return false
	if print_mode and allow_save and (unit.is_destroyed() or effect_destroyed or combat_destroyed):
		if preload("res://core/PrintDestruction.gd").offer(self,unit,destination,source,top,effect_destroyed,after_destroy,effect_owner,combat_destroyed): return false
	const StarLeave := preload("res://core/StarLodgeLeave.gd")
	const BullReturn := preload("res://core/BullReturn.gd")
	var bull_return := unit.card_data.id == BullReturn.ID \
		and BullReturn.field_snapshot(self,unit,source,effect_destroyed or unit.is_destroyed(),combat_destroyed)
	var by_card := not combat_destroyed and (effect_destroyed or effect_owner >= 0 or current_effect_controller >= 0 or source != null)
	var lodge_active := print_mode and unit.card_data.id in StarLeave.IDS and quiet_departure != unit and not preload("res://core/FantasyEvents.gd").triggers_blocked(self,unit)
	if lodge_active: destination = StarLeave.destination(self,unit,destination,by_card)
	unit.restore_printed_traits()
	unit.card_data = GraveReferences.printed_card(self,unit.card_data)
	clear_damage_transfer(unit)
	if print_mode and (unit.is_destroyed() or effect_destroyed or combat_destroyed):
		Packs.Events.on_destroy(self,p,unit.card_data)
		for rider: CardData in unit.mounted_spirits: Packs.Events.on_destroy(self,p,rider)
	board.remove_unit(unit.current_zone,unit.slot_index)
	if unit.card_data.id == "SX-02":
		for side in 2:
			for ally: UnitInstance in boards[side].attack_slots + boards[side].defense_slots:
				if ally and ally.horn_counters > 0 and ally.is_destroyed(): leave_field(ally,graveyard[side])
	if unit.card_data.id == "SP-95": refresh_colonies()
	if print_mode and source and (unit.is_destroyed() or effect_destroyed):
		preload("res://core/M23Combat.gd").destroyed(self,unit,source)
		preload("res://core/EarlyCombat.gd").destroyed(self,unit,source,combat_destroyed)
		preload("res://core/PrintFormation.gd").on_destroy(self,source,unit)
		preload("res://core/FantasyDamage.gd").on_destroy(self,source,unit)
		if source.get_meta("five_tigers_turn",-1) == current_turn and source.owner_id != p: draw_card(source.owner_id)
	# π 等可结界于对方战魂。由结界的控制者清理对应魔法位。
	var notify_magic := not combat_destroyed and quiet_departure != unit
	var magic_actor := effect_owner if effect_owner >= 0 else (source.owner_id if source else -1)
	var other_board := boards[1-p]
	for slot: int in other_board.shield_targets.keys():
		if other_board.shield_targets[slot] == unit:
			send_magic_to_grave(1-p,other_board.remove_magic(slot,magic_actor,notify_magic))
	var following: Array[int] = []
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] == unit:
			if is_same(destination,stones[p]) and board.magic_slots[slot].card_name == "传承之心" and "遗迹兽" in unit.card_data.subtypes:
				board.shield_targets.erase(slot)
				following.append(slot)
				continue
			var shield := board.remove_magic(slot,magic_actor,notify_magic)
			send_magic_to_grave(p,shield)
			if print_mode and shield.id != "S11-A03" and not Packs.M23.handles(shield) and shield.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(shield, "ON_LEAVE"):
				pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":shield})
	if not unit.attached_arms.is_empty():
		var arms := unit.attached_arms.duplicate()
		unit.attached_arms.clear()
		var zone := "removed" if exile_on_leave.has(unit) and not is_same(destination,stones[p]) else Packs.destination(self,p,destination)
		for arm_info: Dictionary in arms:
			var arm_card: CardData = arm_info.get("card")
			if arm_card:
				preload("res://core/PrintArms.gd").leave(self,unit,arm_card,source,arm_info.get("owner_id",-1),unit.is_destroyed() or effect_destroyed,zone,top)

	if print_mode and unit.card_data.id in ["MR-31","MR-32","MR-33"] and not unit.effects_suppressed_this_turn:
		for side in 2: curse_counters[side] += 1
	if print_mode and unit.card_data.id.begins_with("TOKEN-"):
		Packs.detach(self,unit,destination,unit.is_destroyed() or effect_destroyed,top,magic_actor,notify_magic)
		if quiet_departure == unit: return true
		Packs.leave(self,unit,removed[p],unit.is_destroyed() or effect_destroyed,source,effect_owner,combat_destroyed)
		preload("res://core/FantasyEvents.gd").on_leave(self,unit,source,false,unit.is_destroyed() or effect_destroyed or combat_destroyed,effect_owner)
	if unit.card_data.id.begins_with("TOKEN-"):
		if after_destroy.is_valid(): after_destroy.call()
		return true # 828.2 指示物离场即消失。
	var banished := (exile_on_leave.has(unit) and not is_same(destination,stones[p])) or (effect_destroyed and not combat_destroyed and unit.has_skill("M1-96") and is_same(destination,graveyard[p]))
	if (unit.is_destroyed() or effect_destroyed or combat_destroyed) and Packs.M23.exiles_destroyed(self,source,unit):
		banished = true
	# 白皮书 924.3：在卡组构筑时放入额外卡组的卡牌被移回卡组或手牌时，改为移出游戏
	if unit.card_data.is_extra_deck and (is_same(destination, hand[p]) or is_same(destination, deck[p])):
		banished = true
	if source and not source.effects_suppressed_this_turn and CardDatabase.canonical_id(source.card_data) in ["M1-09","M1-23","M1-24","M1-75"] and unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
		banished = true
	if not unit.attached_enchantments.is_empty():
		Packs.detach(self,unit,removed[p] if banished else destination,unit.is_destroyed() or effect_destroyed,top,magic_actor,notify_magic)
	if not unit.mounted_spirits.is_empty():
		preload("res://core/VehicleGroups.gd").leave(self,unit,destination,top,unit.is_destroyed() or effect_destroyed,banished,combat_destroyed,source,effect_owner)
	if unit in returning_stones:
		if not banished and is_same(destination,graveyard[p]):
			# 同名实卡共用 CardData，在墓地保留本张的独立身份。
			unit.card_data = unit.card_data.duplicate() as CardData
		else:
			returning_stones.erase(unit)
	var landing := destination_for_owner(unit,destination)
	var recipient := unit.true_owner()
	bull_return = bull_return and not banished and is_same(landing,graveyard[recipient])
	if bull_return: unit.card_data = unit.card_data.duplicate() as CardData
	if banished or is_same(landing,removed[recipient]):
		removed[recipient].append(unit.card_data)
		queue_banish_trigger(recipient,unit.card_data,"field")
	elif is_same(destination,stones[p]):
		add_stone(p,unit.card_data,false,true,"field",unit.true_owner())
		preload("res://core/FieldCounters.gd").store_stone(self,p,stone_id(p,stones[p].size()-1),unit.counter_list())
		preload("res://core/FieldDelays.gd").to_stone(self,unit,stone_id(p,stones[p].size()-1))
		for slot in following: board.shield_stones[slot] = stone_id(p,stones[p].size()-1)
	elif top:
		landing.push_front(unit.card_data)
	else:
		landing.append(unit.card_data)
	refresh_print_effects()
	if quiet_departure == unit: return true
	if lodge_active: StarLeave.enqueue(self,unit,removed[recipient] if banished else landing,by_card)
	if not banished and is_same(destination,stones[p]): return true
	preload("res://core/ExtraMagicEvents.gd").departed(self,p,unit.card_data)
	Packs.leave(self,unit,removed[p] if banished else destination,unit.is_destroyed() or effect_destroyed,source,effect_owner,combat_destroyed)
	if bull_return: BullReturn.sent(self,p,recipient,unit.card_data,unit.current_zone)
	if print_mode:
		if unit.is_destroyed() or effect_destroyed or combat_destroyed:
			preload("res://core/WesternEntryEvents.gd").after_destroy(self,unit,source,effect_owner)
		preload("res://core/FantasyEvents.gd").on_leave(self,unit,source,not banished and is_same(destination,graveyard[p]),unit.is_destroyed() or effect_destroyed or combat_destroyed,effect_owner)
	if print_mode and unit.card_data.id in ["P3-X02","P3-X19"]:
		if not unit.effects_suppressed_this_turn:
			preload("res://core/WesternForms.gd").on_leave(self,unit,removed[recipient] if banished else landing,by_card,top)
	elif print_mode and not unit.effects_suppressed_this_turn and not (is_same(destination,graveyard[p]) and not banished and Packs.M23.grave_muted(self)) and CardDatabase.canonical_id(unit.card_data) in ["M1-34","M1-35","M1-36","M1-37"]:
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	elif print_mode and unit.card_data.id not in ["M7-44","P1-32","P3-X03"] and unit.card_data.id not in StarLeave.IDS and unit.card_data.id not in preload("res://core/PrintDestruction.gd").PREVENT_ONLY and not Early.handles(unit.card_data) and unit.card_data.art_source == "archive" and preload("res://core/CardEffectRuntime.gd").has_trigger(unit.card_data,"ON_LEAVE"):
		pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":unit.card_data})
	if not banished and after_destroy.is_valid(): after_destroy.call()
	return not banished

func clear_damage_transfer(unit: UnitInstance) -> void:
	damage_transfers.erase(unit)
	for target: Variant in damage_transfers.keys():
		if damage_transfers[target] == unit: damage_transfers.erase(target)

func clear_attached_enchantments(unit: UnitInstance) -> void:
	# 802.8、925.9。种类改变后失去合法基础卡，或盖放，结界破坏。
	Packs.detach(self,unit,graveyard[unit.owner_id],true)

## 两个送墓触发指向具体位置，已回收前一张时调整其余待决事件。
func matches_grave_entry(entry: Dictionary) -> bool:
	var p: int = entry.owner
	var index: int = entry.index
	return index >= 0 and index < graveyard[p].size() and graveyard[p][index] == entry.card

func take_grave_entry(entry: Dictionary) -> CardData:
	if not matches_grave_entry(entry): return null
	var p: int = entry.owner
	var index: int = entry.index
	var card: CardData = graveyard[p].pop_at(index)
	for event: Dictionary in pending_leave_triggers:
		var pending: Dictionary = event.get("grave_entry",{})
		if pending.is_empty() or pending.owner != p: continue
		if pending.index == index: pending.index = -1
		elif pending.index > index: pending.index -= 1
	return GraveReferences.printed_card(self,card)

func record_grave(p: int,c: CardData,zone: String,destroyed: bool = false,source: UnitInstance = null) -> void:
	var original := GraveReferences.printed_card(self,c)
	if original != c:
		# 同一实体离墓再送墓也是新的区域对象。先还原卡牌定义，再登记送墓。
		var index := graveyard[p].rfind(c)
		if index >= 0: graveyard[p][index] = original
	Packs.grave(self,p,original,zone,destroyed,source,true)

func send_spell_to_grave(p: int,c: CardData) -> void:
	if not c: return
	send_magic_to_grave(p,c,false,false,"chain")
	if not effect_chain.is_resolving and c.card_type != Enums.CardType.CONTINUOUS_SPELL: Packs.used(self,p,c,hand_total(p,c))

func send_magic_to_grave(owner_id: int,card: CardData,by_activation: bool = false,destroyed: bool = true,zone: String = "magic") -> void:
	if not card: return
	# 蒲公英公主与心灵绞杀只回收刚移到墓地的那张牌。多份同名魔法不能借用旧副本替代。
	if print_mode and zone == "magic" and ("木灵" in card.subtypes or card.id in ["M1-141","S11-A03"]) and card in graveyard[owner_id]:
		card = card.duplicate() as CardData
	graveyard[owner_id].append(card)
	record_grave(owner_id,card,zone,destroyed)
	if print_mode and zone == "magic" and card.id == "S11-A03":
		pending_leave_triggers.append({"kind":"lance_return","owner_id":owner_id,"card":card})

	if print_mode and by_activation and card.id == "M6-92" and not boards[owner_id].face_up_units().is_empty():
		pending_leave_triggers.append({"kind":"magic_broken","owner_id":owner_id,"card":card})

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
	if unit.temporary_move_prohibition or preload("res://core/M23Spells.gd").marked(self,unit): return "本回合受效果限制，不能主动移动战区"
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

func zone_moved(unit: UnitInstance,_from_zone: Enums.ZoneType) -> void:
	Packs.M23.on_move(self,unit)
	preload("res://core/M1Wind.gd").on_move(self,unit)
