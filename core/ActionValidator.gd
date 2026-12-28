class_name ActionValidator
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const GameState = preload("res://core/GameState.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")

## 1. 检验法力门槛 (非消耗制)
## 206.6.f 孙尚香的一点水法力也可以充抵风，混合门槛必须先为水留足份数。
static func mana_count(mana: Array, stones: Array, element: int, reserved_water: int = 0) -> int:
	var result := mana.count(element)
	if element != Enums.Element.WIND: return result
	var convertible := 0
	for i in mini(mana.size(),stones.size()):
		if mana[i] == Enums.Element.WATER and stones[i] and stones[i].id == "P3-S09":
			convertible += 1
	return result + mini(convertible,maxi(0,mana.count(Enums.Element.WATER)-reserved_water))

static func check_mana_threshold(card: CardData, mana_zone: Array, stones: Array = []) -> bool:
	if card == null or card.variable_cost:
		return false
	
	# 法力石总数必须满足最低门槛
	if mana_zone.size() < card.total_cost:
		return false
	
	var water := int(card.element_cost.get(Enums.Element.WATER,0))
	for element: int in card.element_cost:
		if mana_count(mana_zone,stones,element,water) < card.element_cost[element]:
			return false
	return true

## 925.2 盖放只核对合计费用，明置和翻开另查属性。
static func can_pay_ambush(card: CardData,mana: Array) -> bool:
	return card.has_ambush and card.card_type == Enums.CardType.BATTLE_SPIRIT and not card.variable_cost and mana.size() >= card.total_cost

## 2. 检验出牌/下怪合法性
static func can_play_card(
	game_state: GameState,
	player_id: int,
	card: CardData,
	target_zone: Enums.ZoneType,
	target_slot: int,
	face_down: bool = false
) -> Enums.ActionResult:
	if game_state.is_game_over or not card or player_id not in [0,1]:
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	if face_down and (not game_state.print_mode or not card.has_ambush or card.card_type != Enums.CardType.BATTLE_SPIRIT):
		return Enums.ActionResult.FAIL_INVALID_TARGET
	var m1_11_special_deploy := is_m1_11_special_deploy(game_state,player_id,card)
	if not game_state.permits_card(player_id,card,face_down) and not (m1_11_special_deploy and game_state.has_priority(player_id)):
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	if game_state.print_mode:
		if not face_down and card.card_name in game_state.boards[player_id].forbidden_names: return Enums.ActionResult.FAIL_INVALID_TARGET
		var unit_play := card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]
		var magic_play := card.card_type == Enums.CardType.CONTINUOUS_SPELL and target_zone == Enums.ZoneType.MAGIC_ZONE
		if not game_state.has_play_source(player_id,card) or not (unit_play or magic_play) or target_slot < 0 or (unit_play and target_slot >= 3):
			return Enums.ActionResult.FAIL_INVALID_TARGET
		if unit_play and (card.defense_power <= 0 or target_zone not in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]):
			return Enums.ActionResult.FAIL_INVALID_TARGET
		if card.card_type == Enums.CardType.VEHICLE and game_state.used.has("vehicle_%d" % player_id) and not card.has_flash:
			return Enums.ActionResult.FAIL_LIMIT_REACHED
	# 战魂每回合限部署 1 张 (【闪现】词条可豁免一回合一战魂限制)
	if card.card_type == Enums.CardType.BATTLE_SPIRIT and game_state.spirit_used(player_id):
		if not card.has_flash and not m1_11_special_deploy:
			return Enums.ActionResult.FAIL_LIMIT_REACHED
	
	# 白皮书 909【回合唯一】
	if card.is_round_unique and game_state.used.has("ru_%d_%s" % [player_id, card.card_name]):
		return Enums.ActionResult.FAIL_UNIQUE_RESTRICTION
	# 白皮书 911【圣域】
	if not face_down and card.is_sanctuary and game_state.boards[player_id].has_sanctuary():
		return Enums.ActionResult.FAIL_UNIQUE_RESTRICTION
	# 白皮书 922【『A』唯一】：己方对应区域若存在名称含有『A』的卡牌（即使对方不带『A』唯一）
	if not face_down and not card.unique_group.is_empty():
		var include_magic := card.card_type in [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]
		if game_state.boards[player_id].has_card_name_containing(card.unique_group, include_magic):
			return Enums.ActionResult.FAIL_UNIQUE_RESTRICTION
	# 【场上唯一】核验：己方战场若已存在完全同名卡，禁止重复登场（白皮书 907.2–3：战区与魔法区）
	if not face_down and card.is_unique_on_field:
		if card.card_type in [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]:
			if game_state.boards[player_id].has_magic_named(card.card_name):
				return Enums.ActionResult.FAIL_UNIQUE_RESTRICTION
		elif game_state.boards[player_id].has_unit_named(card.card_name):
			return Enums.ActionResult.FAIL_UNIQUE_RESTRICTION
	
	# 304.1.f 已入链的使用动作不重复支付。
	if not (game_state.print_mode and game_state.effect_chain.is_resolving):
		if face_down:
			if not can_pay_ambush(card,game_state.mana_zone[player_id]):
				return Enums.ActionResult.FAIL_MANA_INSUFFICIENT
		elif card.id == "M12-44" and card in game_state.hand[player_id]:
			var discount := 0
			for removed: CardData in game_state.removed[player_id]:
				if removed.card_type == Enums.CardType.BATTLE_SPIRIT and "恶魔" in removed.subtypes: discount += 1
			var mana := game_state.mana_zone[player_id]
			if mana.count(Enums.Element.DARK) < 2 or mana.size()+discount < card.total_cost: return Enums.ActionResult.FAIL_MANA_INSUFFICIENT
		elif not m1_11_special_deploy and not game_state.meets_mana(player_id,card):
			return Enums.ActionResult.FAIL_MANA_INSUFFICIENT

	# 槽位空余核验 (战魂可进攻或防，载具进攻，持续魔法入魔法区)
	if target_zone == Enums.ZoneType.ATTACK_ZONE or target_zone == Enums.ZoneType.DEFENSE_ZONE:
		if not game_state.boards[player_id].is_slot_empty(target_zone, target_slot):
			return Enums.ActionResult.FAIL_ZONE_FULL
	elif target_zone == Enums.ZoneType.MAGIC_ZONE:
		if not game_state.boards[player_id].is_slot_empty(target_zone, target_slot):
			return Enums.ActionResult.FAIL_ZONE_FULL
	
	return Enums.ActionResult.SUCCESS

## M1-11 explicitly permits placement from hand after four Redflame battle
## spirits reach the owner's graveyard; treat that route as a special summon.
static func is_m1_11_special_deploy(game_state: GameState,player_id: int,card: CardData) -> bool:
	if not game_state.print_mode or game_state.effect_chain.is_resolving: return false
	if not card or card.id != "M1-11" or card not in game_state.hand[player_id]: return false
	var count := 0
	for dead: CardData in game_state.graveyard[player_id]:
		if dead.card_type == Enums.CardType.BATTLE_SPIRIT and "赤炎" in dead.subtypes:
			count += 1
	return count >= 4

## 进击只允许从防守区出击，仍按目标方护卫限制选择对象。
static func has_advance(s: GameState, u: UnitInstance) -> bool:
	if not u or not u.card_data or u.face_down or u.effects_suppressed_this_turn or Fantasy.david_blocks(s,u): return false
	var advance := u.card_data.has_advance
	if advance and u.card_data.id == "G2-133" and s.mana_zone[u.owner_id].count(Enums.Element.LIGHT) < 2:
		advance = false
	return advance or u.temporary_attack_from_defense or Fantasy.hannibal_applies(s,u)

## 余太君只在己方回合且水2无2成立时可攻击十次，法力改变后即时重算。
static func refresh_attack_limit(s: GameState, u: UnitInstance) -> void:
	if not u or not u.card_data or u.card_data.id != "SP-29": return
	var mana := s.mana_zone[u.owner_id]
	var active := u.owner_id == s.active_player_id and not u.face_down and not Fantasy.non_keyword_suppressed(s,u)
	if active and mana.size() >= 4 and mana.count(Enums.Element.WATER) >= 2:
		u.temporary_max_attacks_per_turn = 10
	elif u.temporary_max_attacks_per_turn == 10:
		u.temporary_max_attacks_per_turn = 0
	u.has_attacked_this_turn = u.attacks_performed_this_turn >= u.get_max_attacks_per_turn()

## 3. 核心护卫校验：发起攻击与目标锁敌合法性
static func can_declare_attack(
	game_state: GameState,
	attacker: UnitInstance,
	target_type: Enums.TargetType,
	target_slot: int
) -> Enums.ActionResult:
	if game_state.is_game_over or game_state.normal_actions_blocked():
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	if attacker == null or attacker.face_down or attacker.is_destroyed():
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	if attacker.owner_id != game_state.active_player_id:
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	# 铁律：只有处于攻击区的单位能主动发起攻击；例外：具备【进击】关键字的防守区单位亦可攻击
	if not game_state.boards[attacker.owner_id].in_attack_zone(attacker) and not has_advance(game_state,attacker):
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	# 铁律：每回合限攻击次数达到上限则禁止再攻
	refresh_attack_limit(game_state,attacker)
	if not attacker.can_attack():
		return Enums.ActionResult.FAIL_ALREADY_ATTACKED
	
	# 铁律：先攻方第一回合不能发动攻击
	if game_state.current_turn == 1 and game_state.active_player_id == 0:
		return Enums.ActionResult.FAIL_LIMIT_REACHED
	
	var opponent_id: int = game_state.get_opponent_id(attacker.owner_id)
	var opponent_board: BoardState = game_state.boards[opponent_id]
	# 实卡练习局的护卫优先约定同样适用于盖放防守位，旧版演练保留原有词条。
	if game_state.print_mode and opponent_board.has_guard_units() and target_type in [Enums.TargetType.PLAYER,Enums.TargetType.ATTACK_ZONE]:
		return Enums.ActionResult.FAIL_GUARD_BLOCKED
	
	# 【飞翔】关键字：无视防守区护卫屏障，直接穿透攻击玩家本体！
	var has_flying: bool = attacker.card_data != null and (attacker.card_data.has_flying or attacker.temporary_flying) and not attacker.effects_suppressed_this_turn
	if has_flying and target_type == Enums.TargetType.PLAYER:
		return Enums.ActionResult.SUCCESS
	
	# 【长距狙击】关键字：可越过防守区护卫直接狙击敌方攻击区单位
	var has_sniper: bool = attacker.card_data != null and attacker.card_data.has_sniper
	if has_sniper and target_type == Enums.TargetType.ATTACK_ZONE:
		if target_slot < 0 or target_slot > 2 or opponent_board.attack_slots[target_slot] == null:
			return Enums.ActionResult.FAIL_INVALID_TARGET
		if opponent_board.attack_slots[target_slot].has_stealth:
			return Enums.ActionResult.FAIL_INVALID_TARGET
		return Enums.ActionResult.SUCCESS
	
	# 【核心护卫铁律】只要防守区存在存活单位，禁止直击玩家，禁止攻击攻击区！
	if opponent_board.has_guard_units():
		if target_type == Enums.TargetType.PLAYER or target_type == Enums.TargetType.ATTACK_ZONE:
			return Enums.ActionResult.FAIL_GUARD_BLOCKED
		
		if target_type == Enums.TargetType.DEFENSE_ZONE:
			if target_slot < 0 or target_slot > 2 or opponent_board.defense_slots[target_slot] == null:
				return Enums.ActionResult.FAIL_INVALID_TARGET
			if opponent_board.defense_slots[target_slot].has_stealth:
				return Enums.ActionResult.FAIL_INVALID_TARGET
	else:
		# 防守区全空时：白皮书 503.4.c——当我方防守区存在战魂或载具且对方防守区为空时，只能攻击对方玩家
		if target_type == Enums.TargetType.DEFENSE_ZONE:
			return Enums.ActionResult.FAIL_INVALID_TARGET
		elif target_type == Enums.TargetType.ATTACK_ZONE:
			if game_state.boards[attacker.owner_id].has_guard_units():
				return Enums.ActionResult.FAIL_GUARD_BLOCKED
			if target_slot < 0 or target_slot > 2 or opponent_board.attack_slots[target_slot] == null:
				return Enums.ActionResult.FAIL_INVALID_TARGET
			if opponent_board.attack_slots[target_slot].has_stealth:
				return Enums.ActionResult.FAIL_INVALID_TARGET
	
	return Enums.ActionResult.SUCCESS
