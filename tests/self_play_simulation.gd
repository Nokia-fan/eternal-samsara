extends SceneTree

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const BoardState = preload("res://core/BoardState.gd")
const GameState = preload("res://core/GameState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")
const CombatResolver = preload("res://core/CombatResolver.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")

func _init() -> void:
	print("\n=======================================================")
	print("   【永恒之轮】双人自我对局演练 (AI vs AI 规则实机走查)")
	print("=======================================================\n")
	
	CardDatabase.initialize()
	var game := GameState.new()
	
	# 构筑双方卡组 (50张)
	var all_cards: Array = CardDatabase.get_all_cards()
	for p in range(2):
		for i in range(50):
			game.deck[p].append(all_cards[i % all_cards.size()])
		game.deck[p].shuffle()
	
	# 起始手牌各抽 5 张
	for p in range(2):
		for i in range(5):
			game.draw_card(p)
	
	print("[对决就绪] 玩家 0 (希望反抗军) vs 玩家 1 (坏灭军团)")
	print("双方初始生命值: 30 点 | 手牌: 各 5 张 | 牌库: 各 45 张\n")
	
	# 启动第 1 回合
	game.start_turn()
	TurnSteps.pass_start(game)
	
	var max_turns: int = 12
	while not game.is_game_over and game.current_turn <= max_turns:
		_play_player_turn(game)
		if game.is_game_over:
			break
		TurnSteps.end_turn(game)
		TurnSteps.pass_start(game)
	
	print("\n=======================================================")
	if game.is_game_over:
		print("【对决终局】获胜方: 玩家 %d !" % game.winner_id)
		print("终局原因: %s" % game.game_over_reason)
	else:
		print("【对决演练结束】达到最大推演回合数 (%d 回合)" % max_turns)
	print("最终生命值: P0=%d / 30 | P1=%d / 30" % [game.player_hp[0], game.player_hp[1]])
	print("墓地卡牌数: P0=%d 张 | P1=%d 张" % [game.graveyard[0].size(), game.graveyard[1].size()])
	print("=======================================================\n")
	
	quit()

## 模拟单个玩家的回合思考与决策行为
func _play_player_turn(game: GameState) -> void:
	var p: int = game.active_player_id
	var opp: int = game.get_opponent_id(p)
	var turn: int = game.current_turn
	var p_name: String = "玩家 0 (反抗军)" if p == 0 else "玩家 1 (坏灭军)"
	
	print("-------------------------------------------------------")
	print("【第 %d 回合】%s 行动开始 (HP: %d/30, 手牌: %d 张)" % [
		turn, p_name, game.player_hp[p], game.hand[p].size()
	])
	
	# 1. 充能阶段：从手牌或属性池充能 1 张法力石
	var elem: Enums.Element = Enums.Element.FIRE if p == 0 else Enums.Element.EARTH
	if game.place_mana(p, elem):
		print("  ⚡ [法力充能] 充能 1 张法力石 (当前法力石: %d 张)" % game.mana_zone[p].size())
	
	# 2. 部署阶段：遍历手牌寻找满足门槛的战魂打出
	var summoned: bool = false
	for card in game.hand[p]:
		if card.card_type == Enums.CardType.BATTLE_SPIRIT:
			# 决策部署区域：如果防守区无护卫，优先布防防守区以开启屏障；否则部署攻击区
			var target_zone: Enums.ZoneType = Enums.ZoneType.DEFENSE_ZONE
			var target_slot: int = -1
			
			if not game.boards[p].has_guard_units():
				for i in range(3):
					if game.boards[p].is_slot_empty(Enums.ZoneType.DEFENSE_ZONE, i):
						target_slot = i
						break
			else:
				target_zone = Enums.ZoneType.ATTACK_ZONE
				for i in range(3):
					if game.boards[p].is_slot_empty(Enums.ZoneType.ATTACK_ZONE, i):
						target_slot = i
						break
			
			if target_slot != -1:
				var res: Enums.ActionResult = ActionValidator.can_play_card(game, p, card, target_zone, target_slot)
				if res == Enums.ActionResult.SUCCESS:
					var unit := UnitInstance.new(card, p, target_slot, target_zone)
					game.boards[p].place_unit(unit, target_zone, target_slot)
					game.hand[p].erase(card)
					game.has_summoned_spirit_this_turn = true
					print("  🛡️ [单位部署] 打出【%s】(费用:%d, AP:%d, DP:%d) 至 %s %d" % [
						card.card_name, card.total_cost, card.attack_power, card.defense_power,
						"防守区" if target_zone == Enums.ZoneType.DEFENSE_ZONE else "攻击区",
						target_slot + 1
					])
					summoned = true
					break
	
	if not summoned:
		print("  ℹ️ [跳过部署] 手牌战魂法力门槛不足或槽位已满")
	
	# 3. 战斗阶段：指挥攻击区的单位发起攻击
	if turn == 1 and p == 0:
		print("  ⚔️ [先攻禁令] 先手第 1 回合依规则禁止发动攻击")
	else:
		_execute_combat_phase(game, p, opp)

## 战斗子流程决策
func _execute_combat_phase(game: GameState, p: int, opp: int) -> void:
	var atk_slots: Array = game.boards[p].attack_slots
	for i in range(3):
		var attacker: UnitInstance = atk_slots[i]
		if attacker == null or attacker.has_attacked_this_turn or attacker.is_destroyed():
			continue
		
		# 寻找攻击目标：受护卫拦截器限制
		var opp_board: BoardState = game.boards[opp]
		if opp_board.has_guard_units():
			# 必须锁定敌方防守区单位
			for def_idx in range(3):
				var defender: UnitInstance = opp_board.defense_slots[def_idx]
				if defender != null:
					print("  🎯 [锁定目标] 敌方防守区存在护卫！锁定目标: 【%s】" % defender.card_data.card_name)
					var report: Dictionary = CombatResolver.resolve_combat(
						game, attacker, Enums.TargetType.DEFENSE_ZONE, def_idx
					)
					if report.success:
						print("     💥 战果: 对【%s】造成 %d 伤害 (反弹承受 %d 伤害)" % [
							defender.card_data.card_name,
							report.damage_to_defender,
							report.counter_damage_to_attacker
						])
						if report.defender_destroyed:
							print("     ☠️ 敌方护卫【%s】被击破送入墓地！" % defender.card_data.card_name)
						if report.attacker_destroyed:
							print("     ☠️ 己方攻击单位【%s】阵亡送入墓地！" % attacker.card_data.card_name)
					break
		else:
			# 防守区全空：优先直接攻击玩家本体 (削减 30 点生命值)
			print("  🔥 [直击破防] 敌方防守区全空！【%s】(AP:%d) 直接攻击对手本体！" % [
				attacker.card_data.card_name, attacker.current_ap
			])
			var report: Dictionary = CombatResolver.resolve_combat(
				game, attacker, Enums.TargetType.PLAYER, 0
			)
			if report.success:
				print("     🩸 扣血: 造成 %d 点本体伤害！对手剩余 HP: %d / 30" % [
					report.damage_dealt, report.opponent_remaining_hp
				])
				if game.is_game_over:
					print("     🏆 致命一击！对手生命值归零！")
					return
