class_name BattleAI
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const BoardState = preload("res://core/BoardState.gd")
const GameState = preload("res://core/GameState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")
const CombatResolver = preload("res://core/CombatResolver.gd")
const EffectResolver = preload("res://core/EffectResolver.gd")
const PrintDuel = preload("res://core/PrintDuel.gd")
const PrintResponse = preload("res://core/PrintResponse.gd")

## 只看自己的起手牌。没有三费以内可部署的单位时，尝试一次整手重抽。
static func wants_opening_redraw(cards: Array) -> bool:
	for card: CardData in cards:
		if card.card_type not in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE]: continue
		if card.is_extra_deck or card.variable_cost: continue
		if card.defense_power > 0 and card.total_cost <= 3: return false
	return true

## Choose one useful legal response, or pass. Level 0 never chains; level 1
## reserves responses for direct pressure; level 2 also uses tactical answers.
static func choose_response(s:GameState,p:int,level:int) -> Dictionary:
	if level <= 0 or s.is_game_over or s.response_player != p: return {}
	var candidates:Array[Dictionary] = []
	var hand_actions := PrintResponse.options(s,p)
	for card:CardData in hand_actions:
		var choices:Dictionary = hand_actions[card]
		for label:Variant in choices:
			candidates.append({"card":card,"source":"hand","label":str(label),"effect":choices[label],"source_label":"手牌"})
	for action:Dictionary in PrintResponse.activated_effect_options(s,p):
		if action.get("immediate",false): continue
		if action.source == "extra" and PrintDuel.Formations.handles(action.card) and PrintDuel.Formations.active(s,p): continue
		var choices:Dictionary = action.options
		for label:Variant in choices:
			if EffectChain.is_immediate_rule(choices[label]): continue
			candidates.append({"card":action.card,"source_unit":action.get("source_unit"),"source":str(action.source),"label":str(label),"effect":choices[label],"source_label":str(action.get("source_label",action.label))})
	var best:Dictionary = {}
	var best_score := -INF
	for candidate:Dictionary in candidates:
		var score := _response_score(candidate)
		if candidate.source == "hand" and PrintDuel.EffectRuntime.can_deploy_combat_magic(s,p,candidate.card):
			score += 10.0
		if score > best_score:
			best_score = score
			best = candidate
	var depth := 0
	while not best.is_empty() and EffectChain.awaiting_targets(best.effect):
		depth += 1
		if depth > 64: return {}
		var next := choose_resolution_option(p,EffectChain.additional_choices(best.effect))
		if next.is_empty(): return {}
		best.merge(next,true)
	var threshold := 10.0 if level == 1 else 4.0
	return best if best_score >= threshold else {}

static func _response_score(candidate:Dictionary) -> float:
	var label := str(candidate.label)
	if label.begins_with("不发动") or label == "放弃": return -INF
	var score := 0.0
	if "对方" in label or "敌方" in label or "对手" in label: score += 10.0
	if "伤害" in label or "破坏" in label or "移出" in label or "压制" in label: score += 4.0
	if "防守区" in label: score += 3.0
	if "己方" in label or "自己" in label: score -= 1.0
	if str(candidate.source) == "field": score += 1.0
	if str(candidate.source) == "extra" and PrintDuel.Formations.handles(candidate.card): score += 4.0
	if str(candidate.card.id) == "S12-C04" and "对方" in label: score += 2.0
	return score

## Pick a legal next choice while one of this AI's links is resolving. This
## only chooses among options already built by the card's rule implementation.
static func choose_resolution_option(player_id:int,options:Dictionary) -> Dictionary:
	var best:Dictionary = {}
	var best_score := -INF
	for label_variant:Variant in options:
		var label := str(label_variant)
		var score := 0.0
		if label == "放弃" or label.begins_with("不发动"): score -= 100.0
		if "敌方" in label or "对方" in label or "对手" in label: score += 12.0
		if "己方" in label or "自己" in label: score -= 5.0
		if "伤害" in label or "破坏" in label or "移出" in label or "移回" in label: score += 3.0
		if "展示并加入手牌" in label or "检索" in label: score += 5.0
		if "返底第" in label: score += 1.0
		# Stable first option tie-break keeps multi-step choices deterministic.
		if score > best_score:
			best_score = score
			best = {"label":label,"effect":options[label_variant]}
	return best

static func choose_turn_start_order(s: GameState) -> void:
	if s.turn_start_order_player() >= 0:
		PrintDuel.resolve(s.turn_start_options().values()[0])

static func resolve_turn_start_effect(s: GameState) -> void:
	if s.pending_turn_start.is_empty(): return
	# 同分时沿用收集顺序。决定双方次序后交还界面，不能替另一位玩家选目标。
	if s.turn_start_order_player() >= 0:
		var player := s.turn_start_order_player()
		choose_turn_start_order(s)
		if s.pending_turn_start.is_empty() or s.turn_start_order_player() >= 0 or s.pending_turn_start[0].owner_id != player: return
	var event := s.pending_turn_start[0]
	var choices := s.turn_start_options()
	while not choices.is_empty() and not s.is_game_over:
		var selected := choose_resolution_option(event.owner_id,choices)
		choices = PrintDuel.resolve(selected.effect)

## 实机和离线演练都先宣言。保留已生效的阵型，场上阵型失效时才另选。
static func queue_formation(s: GameState,p: int) -> CardData:
	if not s.has_priority(p) or s.normal_actions_blocked() or PrintDuel.Formations.active(s,p): return null
	for c: CardData in s.extra_deck[p]:
		if c.card_type != Enums.CardType.FORMATION: continue
		var options := PrintDuel.zone_activation_options(s,p,c,"extra")
		if options.is_empty(): continue
		var zone := "extra" if PrintDuel.Formations.handles(c) else "extra_formation"
		if s.queue_chain_effect(p,c,zone,options.keys()[0],options.values()[0]): return c
	return null

## 执行完整的 AI 回合行动决策
## 返回执行步骤的文本日志列表 Array[String]
static func take_ai_turn(game_state: GameState, ai_player_id: int,level: int = 1) -> Array[String]:
	if game_state.normal_actions_blocked(): return []
	if game_state.print_mode:
		var actions: Array[String] = []
		if ai_player_id == game_state.active_player_id and not game_state.is_game_over:
			# 无界面对打时由模拟器处理两方选择，实机回合交接由战场分别询问。
			while not game_state.pending_turn_start.is_empty() and not game_state.is_game_over:
				resolve_turn_start_effect(game_state)
			if game_state.is_game_over: return actions
			PrintDuel.prepare(game_state,ai_player_id,actions,level)
			var formation := queue_formation(game_state,ai_player_id)
			if formation:
				# 离线演练中的无响应路径。实机持有者仍可选响应。
				game_state.pass_response_priority(1-ai_player_id)
				if game_state.pass_response_priority(ai_player_id):
					var item := game_state.pop_chain_effect()
					PrintDuel.resolve(item.effect)
					game_state.finish_chain_resolution()
					actions.append("展开阵型 · "+formation.card_name)
			while not game_state.is_game_over:
				var move := choose_attack(game_state,ai_player_id,level)
				if move.is_empty() or not execute_attack(game_state,move,actions).success:
					break
		return actions
	var logs: Array[String] = []
	if game_state.is_game_over or game_state.active_player_id != ai_player_id:
		return logs
	
	var opp_id: int = game_state.get_opponent_id(ai_player_id)
	
	# -------------------------------------------------------------
	# 阶段 1: 充能法力石 (优先分析手牌中最高频缺失属性)
	# -------------------------------------------------------------
	var chosen_elem: Enums.Element = _choose_mana_to_charge(game_state, ai_player_id)
	if game_state.place_mana(ai_player_id, chosen_elem):
		logs.append("⚡ [AI充能] 充能 1 张法力石 (当前法力石: %d 张)" % game_state.mana_zone[ai_player_id].size())
	
	# -------------------------------------------------------------
	# 阶段 2: 施放战术魔法 (若手牌中有可用魔法且收益明确)
	# -------------------------------------------------------------
	_try_cast_spells(game_state, ai_player_id, logs)
	
	# -------------------------------------------------------------
	# 阶段 3: 部署战魂/载具 (防守区无护卫先筑墙，否则铺攻击区)
	# -------------------------------------------------------------
	_try_deploy_units(game_state, ai_player_id, logs)
	
	# -------------------------------------------------------------
	# 阶段 4: 战斗决策 (防守区拦截/直接打脸/攻防交换比计算)
	# -------------------------------------------------------------
	if game_state.current_turn == 1 and ai_player_id == 0:
		logs.append("⚔️ [先攻禁令] 先手第 1 回合依规则禁止发动攻击")
	else:
		_execute_ai_combat(game_state, ai_player_id, opp_id, logs)
	
	return logs

## 智能选择充能属性
static func _choose_mana_to_charge(game_state: GameState, p: int) -> Enums.Element:
	# 统计手牌中需要但法力区缺少的属性
	var needed_elements: Dictionary = {}
	for card in game_state.hand[p]:
		for elem_key in card.element_cost:
			var elem: int = elem_key as int
			needed_elements[elem] = needed_elements.get(elem, 0) + card.element_cost[elem_key]
	
	# 找出权重最高的属性
	var best_elem: Enums.Element = Enums.Element.EARTH if p == 1 else Enums.Element.FIRE
	var max_weight: int = -1
	for elem in needed_elements:
		if needed_elements[elem] > max_weight:
			max_weight = needed_elements[elem]
			best_elem = elem as Enums.Element
	
	return best_elem

## 尝试使用魔法卡
static func _try_cast_spells(game_state: GameState, p: int, logs: Array[String]) -> void:
	var hand_copy: Array = game_state.hand[p].duplicate()
	for card in hand_copy:
		if card.card_type == Enums.CardType.SPELL:
			if game_state.can_pay_hand(p,card):
				# 满足使用门槛，施放魔法
				game_state.hand[p].erase(card)
				game_state.graveyard[p].append(card)
				var fx_logs: Array[String] = EffectResolver.resolve_triggers(game_state, "ON_PLAY", card)
				logs.append("🔮 [AI施法] 打出魔法卡【%s】！" % card.card_name)
				for l in fx_logs:
					logs.append("   " + l)
				break

## 尝试部署单位 (每回合手牌限 1 只战魂)
static func _try_deploy_units(game_state: GameState, p: int, logs: Array[String]) -> void:
	if game_state.has_summoned_spirit_this_turn:
		return
	
	# 挑选满足门槛且 AP/DP 综合价值最高的战魂
	var best_card: CardData = null
	var best_score: int = -1
	
	for card in game_state.hand[p]:
		if card.card_type == Enums.CardType.BATTLE_SPIRIT or card.card_type == Enums.CardType.VEHICLE:
			if game_state.can_pay_hand(p,card):
				var score: int = card.attack_power + card.defense_power
				if score > best_score:
					best_score = score
					best_card = card
	
	if best_card == null:
		return
	
	# 决定摆放槽位：若防守区无护卫，且自身 DP 较高，优先放防守区启动屏障；否则下攻击区
	var target_zone: Enums.ZoneType = Enums.ZoneType.ATTACK_ZONE
	var target_slot: int = -1
	
	if not game_state.boards[p].has_guard_units() and best_card.defense_power >= 3:
		target_zone = Enums.ZoneType.DEFENSE_ZONE
		for i in range(3):
			if game_state.boards[p].is_slot_empty(Enums.ZoneType.DEFENSE_ZONE, i):
				target_slot = i
				break
	
	# 若防守区已有护卫或未选出，选攻击区
	if target_slot == -1:
		target_zone = Enums.ZoneType.ATTACK_ZONE
		for i in range(3):
			if game_state.boards[p].is_slot_empty(Enums.ZoneType.ATTACK_ZONE, i):
				target_slot = i
				break
	
	# 若攻击区也满，回退找防守区
	if target_slot == -1:
		target_zone = Enums.ZoneType.DEFENSE_ZONE
		for i in range(3):
			if game_state.boards[p].is_slot_empty(Enums.ZoneType.DEFENSE_ZONE, i):
				target_slot = i
				break
	
	if target_slot != -1:
		var check_res: Enums.ActionResult = ActionValidator.can_play_card(
			game_state, p, best_card, target_zone, target_slot
		)
		if check_res == Enums.ActionResult.SUCCESS:
			var unit := UnitInstance.new(best_card, p, target_slot, target_zone)
			game_state.boards[p].place_unit(unit, target_zone, target_slot)
			game_state.hand[p].erase(best_card)
			if best_card.card_type == Enums.CardType.BATTLE_SPIRIT:
				game_state.has_summoned_spirit_this_turn = true
			logs.append("🛡️ [AI部署] 打出【%s】(AP:%d/DP:%d) 进驻%s %d" % [
				best_card.card_name, best_card.attack_power, best_card.defense_power,
				"防守区" if target_zone == Enums.ZoneType.DEFENSE_ZONE else "攻击区",
				target_slot + 1
			])

## 战斗子流程决策
static func _execute_ai_combat(game_state: GameState, p: int, opp_id: int, logs: Array[String]) -> void:
	var atk_slots: Array = game_state.boards[p].attack_slots.duplicate()
	if game_state.print_mode: atk_slots.append_array(game_state.boards[p].defense_slots)
	for i in atk_slots.size():
		if game_state.is_game_over:
			break
		
		var attacker: UnitInstance = atk_slots[i]
		if attacker == null or attacker.has_attacked_this_turn or attacker.is_destroyed():
			continue
		
		if game_state.print_mode and ((not game_state.boards[p].in_attack_zone(attacker) and not ActionValidator.has_advance(game_state,attacker)) or game_state.current_turn == 1): continue
		var opp_board: BoardState = game_state.boards[opp_id]
		
		var direct := CombatResolver.preview_attack(game_state,attacker,Enums.TargetType.PLAYER,0)
		# 攻击玩家受阻时，选择防守区目标。
		if not direct.success and opp_board.has_guard_units():
			# 挑选最优目标：优先攻击自身能一击击破的防守单位
			var target_idx: int = -1
			for def_idx in range(3):
				var def_unit: UnitInstance = opp_board.defense_slots[def_idx]
				if def_unit != null and not def_unit.is_destroyed():
					if attacker.current_ap >= def_unit.current_dp:
						target_idx = def_idx
						break
			# 如果没有能击破的，选第一个存活单位
			if target_idx == -1:
				for def_idx in range(3):
					if opp_board.defense_slots[def_idx] != null:
						target_idx = def_idx
						break
			
			if target_idx != -1:
				var def_target: UnitInstance = opp_board.defense_slots[target_idx]
				logs.append("🎯 [AI锁敌] 突破防守区护卫！锁定目标: 【%s】" % def_target.card_data.card_name)
				var report: Dictionary = CombatResolver.resolve_combat(
					game_state, attacker, Enums.TargetType.DEFENSE_ZONE, target_idx
				)
				if report.success:
					logs.append("   💥 战果: 造成 %d 伤害 (反弹 %d)" % [
						report.damage_to_defender, report.counter_damage_to_attacker
					])
					if report.defender_destroyed:
						logs.append("   ☠️ 敌方护卫【%s】被击破！" % def_target.card_data.card_name)
					if report.attacker_destroyed:
						logs.append("   ☠️ 己方单位【%s】阵亡进墓！" % attacker.card_data.card_name)
		elif direct.success:
			logs.append("🔥 [AI直击]【%s】直接攻击玩家本体！" % attacker.card_data.card_name)
			var report: Dictionary = CombatResolver.resolve_combat(
				game_state, attacker, Enums.TargetType.PLAYER, 0
			)
			if report.success:
				logs.append("   🩸 造成 %d 点伤害！对手剩余生命值: %d / 30" % [
					report.damage_dealt, report.opponent_remaining_hp
				])
				if game_state.is_game_over:
					logs.append("🏆 [AI斩杀] 达成终局胜负条件！")
					break

# Every candidate is checked by the same resolver as the human player's preview.
static func choose_attack(s: GameState,p: int,level: int) -> Dictionary:
	if s.is_game_over or s.active_player_id != p:
		return {}
	var best := {}
	var best_score := -INF
	var enemy := s.boards[1-p]
	for u: UnitInstance in s.boards[p].get_attack_units()+s.boards[p].get_guard_units():
		if not u.can_attack():
			continue
		for index in 7:
			var kind := Enums.TargetType.PLAYER if index == 0 else (Enums.TargetType.DEFENSE_ZONE if index <= 3 else Enums.TargetType.ATTACK_ZONE)
			var slot := maxi(0,index-1)%3
			var prediction := CombatResolver.preview_attack(s,u,kind,slot)
			if not prediction.success:
				continue
			if index == 0 and prediction.damage_dealt <= 0 and PrintDuel.attack_trigger_options(s,u).is_empty():
				continue
			var move := {"unit":u,"kind":kind,"slot":slot}
			if level == 0:
				return move
			var score := 0.0
			if index == 0:
				score = 10000.0 if prediction.opponent_remaining_hp <= 0 else prediction.damage_dealt*3.0
			elif prediction.get("defender_hidden",false):
				# 和玩家看到的预估一致，不读盖放战魂的攻防。
				score = float(u.current_ap) if index <= 3 else 0.0
			else:
				var target: UnitInstance = (enemy.defense_slots if index<=3 else enemy.attack_slots)[slot]
				var player_damage := int(prediction.get("damage_to_defending_player",0))
				if level == 1 and index > 3 and player_damage < s.player_hp[1-p]:
					continue
				score = minf(prediction.damage_to_defender,target.current_dp) + player_damage * 3.0
				score -= int(prediction.get("damage_to_attacking_player",0)) * 3.0
				if player_damage >= s.player_hp[1-p]: return move
				if prediction.defender_destroyed:
					score += 10 + target.current_ap*2
				if prediction.attacker_destroyed:
					score -= 6 + u.current_ap
				elif level == 2:
					score += 2 - prediction.counter_damage_to_attacker*0.3
				if level == 2 and prediction.attacker_destroyed and not prediction.defender_destroyed:
					var support := 0
					for other: UnitInstance in s.boards[p].get_attack_units():
						if other != u and other.can_attack():
							support += other.current_ap
					if support + prediction.damage_to_defender < target.current_dp:
						continue
			if score > best_score:
				best_score = score
				best = move
	# 不能因为预计亏损或零伤而跳过强制攻击。
	return best if not best.is_empty() else s.required_attack()

static func execute_attack(s: GameState,move: Dictionary,logs: Array[String],defender_choice: UnitInstance = null,manual_defense := false,interactive := false) -> Dictionary:
	var u: UnitInstance = move.unit
	var trigger_options := PrintDuel.attack_trigger_options(s,u)
	while not trigger_options.is_empty():
		var selected := str(trigger_options.keys()[0])
		for label: String in trigger_options:
			if "对方" in label:
				selected = label
				break
		logs.append(u.card_data.card_name + " · AI 触发移出 · " + selected)
		trigger_options = PrintDuel.resolve(trigger_options[selected])
	PrintDuel.resolve_ai_leave_triggers(s,1-u.owner_id)
	var result := CombatResolver.resolve_combat(s,u,move.kind,move.slot,defender_choice,not manual_defense,interactive)
	# 交互对战由战场等响应和破坏无效选择全部完成后记入日志。
	if result.success and not interactive:
		log_attack(u,result,logs)
	return result

static func log_attack(u: UnitInstance,result: Dictionary,logs: Array[String]) -> void:
	if result.get("battle_cancelled",false):
		logs.append(u.card_data.card_name + " · 攻击终止")
	else:
		var damage: int = result.get("damage_dealt",result.get("damage_to_defender",0))
		logs.append("%s  ·  %s  %d%s" % [u.card_data.card_name,"直击" if result.target_type == "PLAYER" else "交战",damage," · 防守词条拦截" if result.get("target_unit") else ""])
		if result.target_type == "UNIT" and int(result.get("damage_to_defending_player",0)) > 0:
			logs.append("防守方玩家受到 %d 点伤害" % result.damage_to_defending_player)
		if int(result.get("damage_to_attacking_player",0)) > 0:
			logs.append("攻击方玩家受到 %d 点伤害" % result.damage_to_attacking_player)
