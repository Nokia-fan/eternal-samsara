class_name ActionValidator
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const GameState = preload("res://core/GameState.gd")
const BoardState = preload("res://core/BoardState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

## 1. 检验法力门槛 (非消耗制)
static func check_mana_threshold(card: CardData, mana_zone: Array) -> bool:
	if card == null or card.variable_cost:
		return false
	
	# 法力石总数必须满足最低门槛
	if mana_zone.size() < card.total_cost:
		return false
	
	# 统计法力区中各属性法力石数量
	var counts: Dictionary = {}
	for elem in mana_zone:
		var e: int = elem as int
		counts[e] = counts.get(e, 0) + 1
	
	# 校验特定属性要求 (黑色无属性由总费用涵盖，其余特定颜色必须达标)
	for req_key in card.element_cost:
		var req_elem: int = req_key as int
		var req_num: int = card.element_cost[req_key]
		if counts.get(req_elem, 0) < req_num:
			return false
	
	return true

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
	if not game_state.permits_card(player_id,card) and not (m1_11_special_deploy and game_state.has_priority(player_id)):
		return Enums.ActionResult.FAIL_INVALID_TARGET
	
	if game_state.print_mode:
		var unit_play := card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]
		var magic_play := card.card_type == Enums.CardType.CONTINUOUS_SPELL and target_zone == Enums.ZoneType.MAGIC_ZONE
		if not game_state.hand[player_id].has(card) or not (unit_play or magic_play) or target_slot < 0 or target_slot >= 3:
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
	
	# 法力门槛核验
	if face_down:
		# 925.2 盖放只核对合计费用。明置及翻开触发仍各自核对属性。
		if card.variable_cost or game_state.mana_zone[player_id].size() < card.total_cost:
			return Enums.ActionResult.FAIL_MANA_INSUFFICIENT
	elif not m1_11_special_deploy and not check_mana_threshold(card, game_state.mana_zone[player_id]):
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
	if not game_state.print_mode or not card or card.id != "M1-11" or not game_state.hand[player_id].has(card): return false
	var count := 0
	for dead: CardData in game_state.graveyard[player_id]:
		if dead.card_type == Enums.CardType.BATTLE_SPIRIT and "赤炎" in dead.subtypes:
			count += 1
	return count >= 4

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
	if attacker.current_zone != Enums.ZoneType.ATTACK_ZONE:
		if not (attacker.card_data != null and not attacker.effects_suppressed_this_turn and (attacker.card_data.has_advance or attacker.temporary_attack_from_defense)):
			return Enums.ActionResult.FAIL_INVALID_TARGET
	
	# 铁律：每回合限攻击次数达到上限则禁止再攻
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
