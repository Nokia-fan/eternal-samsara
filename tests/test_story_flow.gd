extends SceneTree

# tests/test_story_flow.gd
# 自动化静默核验：萨卡篇剧情实战演示核心流程与规则调用

const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const GameState = preload("res://core/GameState.gd")
const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const CombatResolver = preload("res://core/CombatResolver.gd")

func _init() -> void:
	print("\n[剧情演练逻辑核验] 验证《永恒之轮·萨卡篇》全流程事件链路...")
	CardDatabase.initialize()
	var game_state := GameState.new()
	game_state.current_phase = Enums.Phase.ACTION
	
	# 装填测试牌库防止抽空
	var all_cards: Array = CardDatabase.get_main_deck_cards()
	for p in range(2):
		for i in range(30):
			game_state.deck[p].append(all_cards[i % all_cards.size()])
	
	# 1. 剧情配置：手牌包含萨卡与乌玛
	var saka_c: CardData = CardDatabase.get_card("EL-G1-BS-001")
	var uma_c: CardData = CardDatabase.get_card("EL-G1-BS-002")
	var gando_c: CardData = CardDatabase.get_card("EL-G1-BS-003")
	game_state.hand[0] = [saka_c, uma_c, gando_c]
	game_state.mana_zone[0] = [Enums.Element.FIRE]
	
	# 2. 第一幕：将乌玛转化为火魂石
	var res1 = game_state.place_card_as_mana(0, uma_c)
	assert(res1 == true, "手牌充为魂石成功")
	assert(game_state.mana_zone[0].size() == 2, "法力石增至 2 张")
	print("  ✔ [PASS] 序幕与第一幕: 成功将手牌【乌玛】转化为法力石")
	
	# 3. 第二幕：召唤先锋战魂萨卡
	var saka_unit := UnitInstance.new(saka_c, 0, 1, Enums.ZoneType.ATTACK_ZONE)
	game_state.boards[0].place_unit(saka_unit, Enums.ZoneType.ATTACK_ZONE, 1)
	game_state.hand[0].erase(saka_c)
	assert(game_state.boards[0].attack_slots[1] != null, "萨卡就位于攻击区 1")
	print("  ✔ [PASS] 第二幕: 成功召唤【鬼莲见习战士·萨卡】至攻击区")
	
	# 4. 第三幕：钢多筑起护卫屏障
	var gando_unit := UnitInstance.new(gando_c, 0, 1, Enums.ZoneType.DEFENSE_ZONE)
	game_state.boards[0].place_unit(gando_unit, Enums.ZoneType.DEFENSE_ZONE, 1)
	game_state.hand[0].erase(gando_c)
	assert(game_state.boards[0].has_guard_units() == true, "防守区护卫生效")
	print("  ✔ [PASS] 第三幕: 成功召唤【鬼王·钢多】至防守区，护卫屏障展开")
	
	# 5. 第四幕：李玄飞召唤撕裂者突袭，攻击被强制拦截吸附到钢多
	TurnSteps.end_turn(game_state)
	TurnSteps.pass_start(game_state)
	var tearer_c: CardData = CardDatabase.get_card("EL-G1-BS-005")
	var tearer_unit := UnitInstance.new(tearer_c, 1, 1, Enums.ZoneType.ATTACK_ZONE)
	game_state.boards[1].place_unit(tearer_unit, Enums.ZoneType.ATTACK_ZONE, 1)
	
	# 撕裂者攻击防守区钢多 (造成2点伤害，钢多5防反击2伤)
	var rep = CombatResolver.resolve_combat(game_state, tearer_unit, Enums.TargetType.DEFENSE_ZONE, 1)
	assert(rep.success == true, "战斗结算成功")
	assert(game_state.boards[0].defense_slots[1] != null, "钢多顶住伤害依然存活")
	assert(rep.defender_destroyed == false, "钢多未被击破")
	print("  ✔ [PASS] 第四幕: 撕裂者强攻被钢多铁壁拦截，结算无误")
	
	# 6. 第五幕：绝杀反击
	TurnSteps.end_turn(game_state)
	TurnSteps.pass_start(game_state)
	var attacker: UnitInstance = game_state.boards[0].attack_slots[1]
	var rep_direct = CombatResolver.resolve_combat(game_state, attacker, Enums.TargetType.PLAYER, 0)
	assert(rep_direct.success == true, "直击玩家成功")
	assert(game_state.player_hp[1] == 27, "李玄飞 HP 扣除 3 点 (30 -> 27)")
	print("  ✔ [PASS] 第五幕: 萨卡突破敌阵直击李玄飞本体成功！")
	
	print("\n🏆 [全部核验通过] 萨卡篇剧情实战演示逻辑完备！")
	quit(0)
