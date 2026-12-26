extends SceneTree

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const BoardState = preload("res://core/BoardState.gd")
const GameState = preload("res://core/GameState.gd")
const ActionValidator = preload("res://core/ActionValidator.gd")
const CombatResolver = preload("res://core/CombatResolver.gd")
const EffectResolver = preload("res://core/EffectResolver.gd")
const BattleAI = preload("res://core/BattleAI.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")
const DeckManager = preload("res://core/DeckManager.gd")

var total_tests: int = 0
var passed_tests: int = 0
var failed_tests: int = 0

func _init() -> void:
	run.call_deferred()

func run() -> void:
	print("\n=======================================================")
	print("  《永恒之轮》纯逻辑规则引擎 自动化测试运行器 (Headless) ")
	print("=======================================================\n")
	
	test_mana_threshold_verification()
	test_guard_interception_enforcement()
	test_combat_resolution_and_graveyard()
	test_victory_conditions_hp_zero()
	test_victory_conditions_deck_out()
	test_turn_and_phase_flow()
	test_card_effects_and_custom_hooks()
	test_ai_opponent_decision()
	test_official_keywords_and_extra_deck()
	test_story_flow_and_ui_binding()
	test_piercing_sniper_and_multi_attack()
	test_deck_builder_and_persistence()
	test_continuous_spells_and_formations()
	
	print("\n-------------------------------------------------------")
	print("测试汇总: 总共 %d 项测试 | 通过: %d | 失败: %d" % [total_tests, passed_tests, failed_tests])
	print("-------------------------------------------------------\n")
	
	if failed_tests == 0:
		print("✅ [全部通过] 所有规则逻辑与边界用例核验无误！\n")
		quit(0)
	else:
		print("❌ [测试失败] 存在未通过的断言，请检查！\n")
		quit(1)

func assert_true(condition: bool, test_name: String) -> void:
	total_tests += 1
	if condition:
		passed_tests += 1
		print("  ✔ [PASS] %s" % test_name)
	else:
		failed_tests += 1
		printerr("  ✖ [FAIL] %s" % test_name)

func assert_eq(actual: Variant, expected: Variant, test_name: String) -> void:
	total_tests += 1
	if actual == expected:
		passed_tests += 1
		print("  ✔ [PASS] %s (值: %s)" % [test_name, str(actual)])
	else:
		failed_tests += 1
		printerr("  ✖ [FAIL] %s - 预期: %s, 实际: %s" % [test_name, str(expected), str(actual)])

## 测试 1: 法力门槛判定机制 (非消耗制，总数+颜色达标比对)
func test_mana_threshold_verification() -> void:
	print("[测试组 1] 法力石门槛判定机制 (Threshold System)")
	var saka: CardData = CardDatabase.get_card("EL-G1-BS-001") # 2 费: 1红1黑
	var lux: CardData = CardDatabase.get_card("EL-G1-BS-020")  # 6 费: 3白3黑
	
	# 空法力区
	assert_true(not ActionValidator.check_mana_threshold(saka, []), "空法力区不能使用萨卡")
	
	# 只有 1 张红法力石 (不足总费用 2)
	assert_true(not ActionValidator.check_mana_threshold(saka, [Enums.Element.FIRE]), "1张红法力石不足2总费用")
	
	# 2 张蓝法力石 (总费用够，但无火属性)
	assert_true(not ActionValidator.check_mana_threshold(saka, [Enums.Element.WATER, Enums.Element.WATER]), "2张蓝法力石缺失红属性要求")
	
	# 1 张红 + 1 张任意属性 (满足 1红1黑)
	assert_true(ActionValidator.check_mana_threshold(saka, [Enums.Element.FIRE, Enums.Element.WATER]), "1红+1蓝满足萨卡门槛(蓝充抵黑)")
	assert_true(ActionValidator.check_mana_threshold(saka, [Enums.Element.FIRE, Enums.Element.NEUTRAL]), "1红+1黑满足萨卡门槛")
	
	# 6 费路希菲尔德 (3白3黑)
	var mana_6_not_enough_white: Array = [
		Enums.Element.LIGHT, Enums.Element.LIGHT, # 2白
		Enums.Element.FIRE, Enums.Element.WATER, Enums.Element.EARTH, Enums.Element.NEUTRAL # 4张其他
	]
	assert_true(not ActionValidator.check_mana_threshold(lux, mana_6_not_enough_white), "6张法力石但仅2白，无法满足3白门槛")
	
	var mana_6_valid: Array = [
		Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.LIGHT, # 3白
		Enums.Element.FIRE, Enums.Element.WATER, Enums.Element.DARK    # 3张其他充抵黑
	]
	assert_true(ActionValidator.check_mana_threshold(lux, mana_6_valid), "3白+3任意色完全满足路希菲尔德门槛")

## 测试 2: 防守区强制护卫拦截屏障 (Guard Interception)
func test_guard_interception_enforcement() -> void:
	print("\n[测试组 2] 防守区护卫强制拦截 (Guard Lock)")
	var game := GameState.new()
	game.current_phase = Enums.Phase.ACTION
	game.current_turn = 2 # 避开首回合不能攻击限制
	game.active_player_id = 0
	
	var saka_card: CardData = CardDatabase.get_card("EL-G1-BS-001") # AP:3, DP:2
	var gando_card: CardData = CardDatabase.get_card("EL-G1-BS-003") # AP:3, DP:5
	
	# P0 攻击区放置萨卡 (进攻者)
	var attacker := UnitInstance.new(saka_card, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	game.boards[0].place_unit(attacker, Enums.ZoneType.ATTACK_ZONE, 0)
	
	# P1 攻击区放置 1 个单位，防守区放置钢多 (护卫屏障)
	var p1_attacker := UnitInstance.new(saka_card, 1, 0, Enums.ZoneType.ATTACK_ZONE)
	var p1_guard := UnitInstance.new(gando_card, 1, 1, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[1].place_unit(p1_attacker, Enums.ZoneType.ATTACK_ZONE, 0)
	game.boards[1].place_unit(p1_guard, Enums.ZoneType.DEFENSE_ZONE, 1)
	
	# 场景 A: 防守区存在护卫时，尝试直接攻击对手玩家
	var attack_player_res: Enums.ActionResult = ActionValidator.can_declare_attack(game, attacker, Enums.TargetType.PLAYER, 0)
	assert_eq(attack_player_res, Enums.ActionResult.FAIL_GUARD_BLOCKED, "防守区有护卫时直接打脸必须被拦截")
	
	# 场景 B: 防守区存在护卫时，尝试攻击对手攻击区单位
	var attack_atkzone_res: Enums.ActionResult = ActionValidator.can_declare_attack(game, attacker, Enums.TargetType.ATTACK_ZONE, 0)
	assert_eq(attack_atkzone_res, Enums.ActionResult.FAIL_GUARD_BLOCKED, "防守区有护卫时攻击前排攻击区必须被拦截")
	
	# 场景 C: 攻击对手防守区单位 (合法目标)
	var attack_guard_res: Enums.ActionResult = ActionValidator.can_declare_attack(game, attacker, Enums.TargetType.DEFENSE_ZONE, 1)
	assert_eq(attack_guard_res, Enums.ActionResult.SUCCESS, "以防守区护卫单位为目标完全合法")
	
	# 场景 D: 击破/清除防守区单位后，再次尝试直击玩家
	game.boards[1].remove_unit(Enums.ZoneType.DEFENSE_ZONE, 1) # 清除防守区
	var attack_player_unblocked: Enums.ActionResult = ActionValidator.can_declare_attack(game, attacker, Enums.TargetType.PLAYER, 0)
	assert_eq(attack_player_unblocked, Enums.ActionResult.SUCCESS, "防守区全空后直接攻击玩家本体合法")

## 测试 3: 战斗对撞、反击结算与进墓地 (Combat & Graveyard)
func test_combat_resolution_and_graveyard() -> void:
	print("\n[测试组 3] 战斗攻防数值比对、反击与进墓 (Combat & Graveyard)")
	var game := GameState.new()
	game.current_phase = Enums.Phase.ACTION
	game.current_turn = 2
	game.active_player_id = 0
	
	var saka_card: CardData = CardDatabase.get_card("EL-G1-BS-001") # AP:3, DP:2
	var eva_card: CardData = CardDatabase.get_card("EL-G1-BS-004")  # AP:1, DP:3
	
	# P0 萨卡 (AP:3, DP:2) 攻击 P1 防守区 伊娃 (AP:1, DP:3)
	var attacker := UnitInstance.new(saka_card, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	var defender := UnitInstance.new(eva_card, 1, 0, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[0].place_unit(attacker, Enums.ZoneType.ATTACK_ZONE, 0)
	game.boards[1].place_unit(defender, Enums.ZoneType.DEFENSE_ZONE, 0)
	
	var report: Dictionary = CombatResolver.resolve_combat(game, attacker, Enums.TargetType.DEFENSE_ZONE, 0)
	assert_true(report.success, "战斗结算成功执行")
	assert_eq(report.damage_to_defender, 3, "攻击者造成 3 点伤害")
	assert_eq(report.counter_damage_to_attacker, 1, "防御者造成 1 点反击伤害")
	assert_true(report.defender_destroyed, "防御方伊娃承受 3 点伤害被击破")
	assert_true(not report.attacker_destroyed, "攻击方萨卡承受 1 点反击伤害尚存活 (剩余 1 DP)")
	
	# 检查墓地：伊娃必须移入 P1 墓地
	assert_eq(game.boards[1].defense_slots[0], null, "被击破的防御者已从棋盘槽位移除")
	assert_eq(game.graveyard[1].size(), 1, "防御者卡牌进入 P1 墓地")
	assert_eq(game.graveyard[1][0].card_name, "异端学者 · 伊娃", "墓地中的卡牌正是伊娃")
	assert_true(attacker.has_attacked_this_turn, "攻击者标记本回合已攻击")
	
	# 同一回合再次攻击必须失败 (每回合限攻击 1 次)
	var repeat_attack: Enums.ActionResult = ActionValidator.can_declare_attack(game, attacker, Enums.TargetType.PLAYER, 0)
	assert_eq(repeat_attack, Enums.ActionResult.FAIL_ALREADY_ATTACKED, "当回合已攻击过的单位无法重复发起攻击")

## 测试 4: 胜负判定 - 30 点生命值归零
func test_victory_conditions_hp_zero() -> void:
	print("\n[测试组 4] 胜负判定 (生命值归零)")
	var game := GameState.new()
	assert_eq(game.player_hp[1], 30, "玩家初始生命值为 30 点")
	assert_true(not game.is_game_over, "开局未结束")
	
	# 造成 20 点伤害
	game.apply_damage_to_player(1, 20)
	assert_eq(game.player_hp[1], 10, "扣除 20 点后剩余 10 点生命值")
	assert_true(not game.is_game_over, "剩余 10 点时游戏未结束")
	
	# 再造成 10 点伤害 (累计满 30 点)
	game.apply_damage_to_player(1, 10)
	assert_eq(game.player_hp[1], 0, "生命值归零")
	assert_true(game.is_game_over, "生命值归零立即触发对局结束")
	assert_eq(game.winner_id, 0, "对手生命归零，P0 获胜")

## 测试 5: 胜负判定 - 牌库摸空 (Deck Out)
func test_victory_conditions_deck_out() -> void:
	print("\n[测试组 5] 胜负判定 (牌库摸空 Deck Out)")
	var game := GameState.new()
	game.deck[0] = [] # P0 牌库清空
	
	var drawn: CardData = game.draw_card(0)
	assert_true(drawn == null, "牌库空时抽牌返回 null")
	assert_true(game.is_game_over, "牌库空且抽牌时立即判负")
	assert_eq(game.winner_id, 1, "P0 牌库摸空，P1 获胜")

## 测试 6: 回合与阶段流转限制 (出牌频率限制)
func test_turn_and_phase_flow() -> void:
	print("\n[测试组 6] 回合流转与出牌频率限制")
	var game := GameState.new()
	game.current_phase = Enums.Phase.ACTION
	
	# 充能法力石 (限 1 次/回合)
	var mana_1: bool = game.place_mana(0, Enums.Element.FIRE)
	assert_true(mana_1, "每回合第一次放置法力石成功")
	var mana_2: bool = game.place_mana(0, Enums.Element.WATER)
	assert_true(not mana_2, "每回合第二次放置法力石被规则禁止")
	
	# 部署战魂 (限 1 张/回合)
	var saka: CardData = CardDatabase.get_card("EL-G1-BS-001")
	# 给予充足法力
	game.mana_zone[0] = [Enums.Element.FIRE, Enums.Element.FIRE]
	
	var can_summon_1: Enums.ActionResult = ActionValidator.can_play_card(game, 0, saka, Enums.ZoneType.ATTACK_ZONE, 0)
	assert_eq(can_summon_1, Enums.ActionResult.SUCCESS, "第一只战魂允许打出")
	
	# 模拟打出并设置标记
	game.has_summoned_spirit_this_turn = true
	var can_summon_2: Enums.ActionResult = ActionValidator.can_play_card(game, 0, saka, Enums.ZoneType.ATTACK_ZONE, 1)
	assert_eq(can_summon_2, Enums.ActionResult.FAIL_LIMIT_REACHED, "同一回合打出手牌第二只战魂被规则禁止")
	
	# 铁律：先攻方第 1 回合绝对禁止发起攻击
	var unit := UnitInstance.new(saka, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	game.boards[0].place_unit(unit, Enums.ZoneType.ATTACK_ZONE, 0)
	var first_turn_atk: Enums.ActionResult = ActionValidator.can_declare_attack(game, unit, Enums.TargetType.PLAYER, 0)
	assert_eq(first_turn_atk, Enums.ActionResult.FAIL_LIMIT_REACHED, "先手方第1回合严禁发起任何攻击")
	
	# 进入下一回合后，限制自动重置，双方连续让过后抽一张牌
	var test_card: CardData = saka
	game.deck[1] = [test_card]
	var p1_hand_before: int = game.hand[1].size()
	TurnSteps.end_turn(game) # 轮到 P1 (第 2 回合)
	TurnSteps.pass_start(game)
	assert_eq(game.active_player_id, 1, "成功移交控制权给 P1")
	assert_eq(game.current_turn, 2, "推进到第 2 回合")
	assert_eq(game.current_phase, Enums.Phase.ACTION, "抽牌前双方让过后进入行动阶段")
	assert_eq(game.hand[1].size(), p1_hand_before + 1, "P1 抽牌阶段自动从牌库抽入 1 张卡牌")
	assert_true(not game.has_placed_mana_this_turn, "新回合开始后放置法力限制重置")
	assert_true(not game.has_summoned_spirit_this_turn, "新回合开始后召唤战魂限制重置")

## 测试 7: 卡牌数据驱动原子效果与特殊异能钩子 (Effect System)
func test_card_effects_and_custom_hooks() -> void:
	print("\n[测试组 7] 卡牌数据驱动原子效果与异能钩子 (Effect Engine)")
	var game := GameState.new()
	CardDatabase.initialize()
	
	# 1. 测试魔法卡【圣光裁决】：对敌方防守区全体战魂造成 3 点伤害
	var judgment: CardData = CardDatabase.get_card("EL-G1-SP-040")
	assert_true(judgment != null, "成功加载魔法卡【圣光裁决】")
	
	# 在 P1 防守区布置 2 只单位 (伊娃 DP 3，钢多 DP 5)
	var eva_card: CardData = CardDatabase.get_card("EL-G1-BS-004")
	var gando_card: CardData = CardDatabase.get_card("EL-G1-BS-003")
	var eva := UnitInstance.new(eva_card, 1, 0, Enums.ZoneType.DEFENSE_ZONE)
	var gando := UnitInstance.new(gando_card, 1, 1, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[1].place_unit(eva, Enums.ZoneType.DEFENSE_ZONE, 0)
	game.boards[1].place_unit(gando, Enums.ZoneType.DEFENSE_ZONE, 1)
	
	# 施放【圣光裁决】
	var logs: Array[String] = EffectResolver.resolve_triggers(game, "ON_PLAY", judgment)
	assert_true(logs.size() > 0, "成功执行魔法卡效果")
	assert_eq(game.boards[1].defense_slots[0], null, "伊娃受到 3 点伤害被全额击破送入墓地")
	assert_eq(game.graveyard[1].size(), 1, "伊娃卡牌进入 P1 墓地")
	assert_true(game.boards[1].defense_slots[1] != null, "钢多承受 3 点伤害后仍存活 (原DP 5 -> 剩余 2 DP)")
	assert_eq(gando.current_dp, 2, "钢多剩余 DP 准确记录为 2 点")
	
	# 2. 测试魔法卡【治愈灵泉】：回复玩家生命值
	var spring: CardData = CardDatabase.get_card("EL-G1-SP-041")
	game.player_hp[0] = 20 # 预设扣血至 20
	var heal_logs: Array[String] = EffectResolver.resolve_triggers(game, "ON_PLAY", spring)
	assert_true(heal_logs.size() > 0, "成功执行治愈魔法")
	assert_eq(game.player_hp[0], 25, "己方生命值成功回复 5 点 (20 -> 25)")
	
	# 3. 测试特殊自定义脚本钩子 (Custom Script Hook)
	var custom_card := CardData.new("CUSTOM-001", "因果回溯者", Enums.CardType.BATTLE_SPIRIT, Enums.Element.DARK, 4, 3, 3)
	var hook_tracker: Array[bool] = [false]
	custom_card.custom_effect_hook = func(state: GameState, ctx: Dictionary) -> void:
		hook_tracker[0] = true
		state.player_hp[0] += 1
	
	EffectResolver.resolve_triggers(game, "ON_ENTER_BOARD", custom_card)
	assert_true(hook_tracker[0], "特殊自定义脚本钩子成功被引擎捕获并执行")
	assert_eq(game.player_hp[0], 26, "脚本钩子逻辑成功修改游戏状态")

## 测试 8: 独立人机对手 AI 决策引擎 (BattleAI System)
func test_ai_opponent_decision() -> void:
	print("\n[测试组 8] 独立人机对手 AI 决策引擎 (BattleAI Engine)")
	var game := GameState.new()
	CardDatabase.initialize()
	
	# 设置当前行动方为 P1 (人机对手)
	game.active_player_id = 1
	game.current_phase = Enums.Phase.ACTION
	game.current_turn = 2 # 第2回合，允许发起攻击
	
	# 给 P1 预设 2 张地法力石和手牌【鬼莲见习战士 萨卡】(2费火) 以及【燧族爆锤力士 查查】(3费地)
	game.mana_zone[1] = [Enums.Element.EARTH, Enums.Element.EARTH]
	var chacha: CardData = CardDatabase.get_card("EL-G1-BS-006")
	game.hand[1] = [chacha]
	
	# 在 P1 攻击区预设 1 个存活未攻击的单位 (怒帝李玄飞 8 AP)
	var li_card: CardData = CardDatabase.get_card("EL-G1-BS-030")
	var li_unit := UnitInstance.new(li_card, 1, 0, Enums.ZoneType.ATTACK_ZONE)
	game.boards[1].place_unit(li_unit, Enums.ZoneType.ATTACK_ZONE, 0)
	
	# 运行 AI 决策
	var logs: Array[String] = BattleAI.take_ai_turn(game, 1)
	assert_true(logs.size() > 0, "AI 决策成功运行并输出日志")
	
	# 校验 1: AI 自动执行法力充能，法力石从 2 张变为 3 张
	assert_eq(game.mana_zone[1].size(), 3, "AI 成功执行法力充能，法力石增至 3 张")
	
	# 校验 2: 充能后满足【燧族爆锤力士 查查】的 3 费门槛，查查被自动打出
	assert_true(game.has_summoned_spirit_this_turn, "AI 成功部署手牌中的强力战魂")
	assert_eq(game.hand[1].size(), 0, "手牌中的查查已成功下场")
	
	# 校验 3: P0 防守区全空，攻击区的李玄飞发动直接攻击，造成 8 点直击伤害
	assert_eq(game.player_hp[0], 22, "AI 攻击区战魂直击敌方玩家本体造成 8 点伤害 (30 -> 22)")

## 测试 9: 进阶词条验证：额外卡组分类、【场上唯一】、【闪现】与【进击/护盾】
func test_official_keywords_and_extra_deck() -> void:
	print("\n[测试组 9] 进阶词条验证 (场上唯一 / 闪现 / 进击 / 护盾 / 额外卡组)")
	var game := GameState.new()
	CardDatabase.initialize()
	
	# 1. 额外卡组分类核验
	var main_cards: Array = CardDatabase.get_main_deck_cards()
	var extra_cards: Array = CardDatabase.get_extra_deck_cards()
	assert_true(main_cards.size() > 0, "主卡组卡牌池加载成功")
	assert_true(extra_cards.size() >= 8, "额外卡组卡牌池加载成功(含法力石与阵型)")
	for mc in main_cards:
		var c: CardData = mc as CardData
		assert_true(c.card_type != Enums.CardType.MANA_STONE, "主卡组绝无任何法力石: " + c.card_name)
		assert_true(c.card_type != Enums.CardType.FORMATION, "主卡组绝无法力阵型卡: " + c.card_name)
	
	# 2. 【场上唯一】拦截校验 (圣童·宙)
	game.current_phase = Enums.Phase.ACTION
	game.mana_zone[0] = [Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.LIGHT]
	var zhou_card: CardData = CardDatabase.get_card("EL-G1-BS-022")
	assert_true(zhou_card.is_unique_on_field, "圣童·宙具备【场上唯一】标识")
	
	# 放置第一张宙进入防守区
	var zhou_unit := UnitInstance.new(zhou_card, 0, 0, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[0].place_unit(zhou_unit, Enums.ZoneType.DEFENSE_ZONE, 0)
	
	# 尝试放置第二张同名宙进入防守区第 2 格 -> 必须被 FAIL_UNIQUE_RESTRICTION 拦截
	var unique_check: Enums.ActionResult = ActionValidator.can_play_card(game, 0, zhou_card, Enums.ZoneType.DEFENSE_ZONE, 1)
	assert_eq(unique_check, Enums.ActionResult.FAIL_UNIQUE_RESTRICTION, "【场上唯一】禁止己方场上存在第二张完全同名卡")
	
	# 3. 【闪现】战魂词条核验 (坏灭狂暴撕裂者)
	var ripper_card: CardData = CardDatabase.get_card("EL-G1-BS-031")
	assert_true(ripper_card.has_flash, "坏灭狂暴撕裂者具备【闪现】标识")
	game.has_summoned_spirit_this_turn = true # 标记本回合已出过战魂
	game.mana_zone[0].append(Enums.Element.DARK)
	var flash_check: Enums.ActionResult = ActionValidator.can_play_card(game, 0, ripper_card, Enums.ZoneType.ATTACK_ZONE, 1)
	assert_eq(flash_check, Enums.ActionResult.SUCCESS, "具备【闪现】的战魂豁免每回合 1 战魂限制允许出场")
	
	# 4. 【进击】防守区主动发起攻击核验 (女武神·奥尔露恩)
	var valkyrie_card: CardData = CardDatabase.get_card("EL-G1-BS-040")
	var valkyrie_unit := UnitInstance.new(valkyrie_card, 0, 2, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[0].place_unit(valkyrie_unit, Enums.ZoneType.DEFENSE_ZONE, 2)
	game.current_turn = 2 # 非先攻第 1 回合
	game.active_player_id = 0
	
	# 敌方防守区全空，女武神从防守区发起攻击
	var advance_atk_check: Enums.ActionResult = ActionValidator.can_declare_attack(game, valkyrie_unit, Enums.TargetType.PLAYER, 0)
	assert_eq(advance_atk_check, Enums.ActionResult.SUCCESS, "具备【进击】的单位在防守区亦可发起攻击")
	
	# 5. 【护盾 1】伤害减免核验 (徘徊之菲朵拉)
	var fedora_card: CardData = CardDatabase.get_card("EL-G1-BS-042")
	var fedora_unit := UnitInstance.new(fedora_card, 1, 0, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[1].place_unit(fedora_unit, Enums.ZoneType.DEFENSE_ZONE, 0) # 8 DP, 护盾 1
	
	# 6. 【核心手牌充能】任意手牌转化为对应属性法力石核验
	var hand_saka: CardData = CardDatabase.get_card("EL-G1-BS-001") # 火属性萨卡
	game.hand[0] = [hand_saka]
	game.has_placed_mana_this_turn = false # 重置放置标记
	var mana_count_before: int = game.mana_zone[0].size()
	var charge_success: bool = game.place_card_as_mana(0, hand_saka)
	assert_true(charge_success, "手牌中的战魂成功作为法力石充能进入法力区")
	assert_eq(game.hand[0].size(), 0, "充能后手牌中的卡牌已消耗离手")
	assert_eq(game.mana_zone[0].size(), mana_count_before + 1, "法力区总法力石数量 +1")
	assert_eq(game.mana_zone[0].back(), Enums.Element.FIRE, "转化的法力石准确继承了萨卡的火属性")
	var second_charge: bool = game.place_card_as_mana(0, hand_saka)
	assert_true(not second_charge, "同一回合不能进行第二次手牌法力充能")

## 测试 10: 萨卡篇剧情对决链路与 UI 场景挂载
func test_story_flow_and_ui_binding() -> void:
	print("\n[测试组 10] 萨卡篇剧情对决演示链路与 UI 场景挂载 (Story Mode)")
	var arena_scene: PackedScene = load("res://scenes/DuelArena.tscn")
	assert_true(arena_scene != null, "DuelArena.tscn 场景加载成功")
	
	var arena := arena_scene.instantiate() as DuelArena
	root.add_child(arena)
	assert_true(arena.is_node_ready(), "战场已随场景树挂载完成初始化")
	
	assert_true(arena.get_node("Background") != null, "奇幻映界星轨背景 ArenaBackground 成功挂载")
	assert_true(arena.get_node("StoryBanner") != null, "剧情对白弹幕框 StoryBanner 正常就绪")
	assert_true(arena.get_node("DragOverlay") != null, "顶层置顶拖拽图层 DragOverlay 正常就绪")
	assert_true(arena.get_node("ActionControls/BottomActions/BtnStoryDemo") != null, "【🎬 萨卡篇实战演示】交互按钮绑定无误")
	
	# 核验剧情流程中的规则闭环
	var game: GameState = arena.game_state
	assert_true(game != null, "对决状态机初始化成功")
	assert_eq(game.player_hp[0], 30, "己方初始生命值 30")
	assert_eq(game.player_hp[1], 30, "对手初始生命值 30")
	
	arena.queue_free()

## 测试 11: 进阶核心词条机制 (烈刃穿透 / 长距狙击 / 怒帝双重攻击)
func test_piercing_sniper_and_multi_attack() -> void:
	print("\n[测试组 11] 进阶核心词条机制 (Piercing / Sniper / Multi-Attack)")
	var game := GameState.new()
	game.current_phase = Enums.Phase.ACTION
	game.current_turn = 2 # 避免首回合攻击限制
	game.active_player_id = 0
	
	# 1. 【烈刃穿透】：蒙·轰巴消灭防守区 1 DP 单位，溢出 2 点伤害直接打脸
	var hongba: CardData = CardDatabase.get_card("EL-G1-BS-005") # 3 AP / 1 DP, has_piercing
	assert_true(hongba.has_piercing, "蒙·轰巴具备【穿透】标识")
	var hongba_unit := UnitInstance.new(hongba, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	game.boards[0].place_unit(hongba_unit, Enums.ZoneType.ATTACK_ZONE, 0)
	
	# 放置敌方防守区 1 DP 脆弱单位 (1 DP 假人)
	var dummy_card := CardData.new("DUMMY", "守卫假人", Enums.CardType.BATTLE_SPIRIT, Enums.Element.EARTH, 1, 0, 1)
	var dummy_unit := UnitInstance.new(dummy_card, 1, 0, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[1].place_unit(dummy_unit, Enums.ZoneType.DEFENSE_ZONE, 0)
	
	var pierce_rep: Dictionary = CombatResolver.resolve_combat(game, hongba_unit, Enums.TargetType.DEFENSE_ZONE, 0)
	assert_true(pierce_rep.success, "穿透攻击成功发起")
	assert_true(pierce_rep.defender_destroyed, "敌方防守区单位被消灭")
	assert_eq(pierce_rep.piercing_damage_dealt, 2, "计算出 2 点穿透溢出伤害 (3 AP - 1 DP)")
	assert_eq(game.player_hp[1], 28, "敌方玩家 HP 扣除 2 点溢出伤害 (30 -> 28)")
	
	# 2. 【长距狙击】：死神·乌玛越过敌方防守区护卫直接狙击敌方攻击区
	var uma: CardData = CardDatabase.get_card("EL-G1-BS-002") # 4 AP / 1 DP, has_sniper
	assert_true(uma.has_sniper, "死神·乌玛具备【长距狙击】标识")
	var uma_unit := UnitInstance.new(uma, 0, 1, Enums.ZoneType.ATTACK_ZONE)
	game.boards[0].place_unit(uma_unit, Enums.ZoneType.ATTACK_ZONE, 1)
	
	# 重新给敌方防守区布置重甲护卫 (钢多: 5 DP)
	var gando: CardData = CardDatabase.get_card("EL-G1-BS-003")
	var gando_guard := UnitInstance.new(gando, 1, 1, Enums.ZoneType.DEFENSE_ZONE)
	game.boards[1].place_unit(gando_guard, Enums.ZoneType.DEFENSE_ZONE, 1)
	
	# 在敌方攻击区放置一个战魂 (伊娃: 1 AP / 3 DP)
	var eva: CardData = CardDatabase.get_card("EL-G1-BS-004")
	var eva_atk := UnitInstance.new(eva, 1, 1, Enums.ZoneType.ATTACK_ZONE)
	game.boards[1].place_unit(eva_atk, Enums.ZoneType.ATTACK_ZONE, 1)
	
	# 常规战魂 (如萨卡) 此时绝对无法选定攻击区
	var saka: CardData = CardDatabase.get_card("EL-G1-BS-001")
	var saka_unit := UnitInstance.new(saka, 0, 2, Enums.ZoneType.ATTACK_ZONE)
	game.boards[0].place_unit(saka_unit, Enums.ZoneType.ATTACK_ZONE, 2)
	var saka_check: Enums.ActionResult = ActionValidator.can_declare_attack(game, saka_unit, Enums.TargetType.ATTACK_ZONE, 1)
	assert_eq(saka_check, Enums.ActionResult.FAIL_GUARD_BLOCKED, "防守区有护卫时，非狙击单位无法攻击攻击区")
	
	# 具备【长距狙击】的乌玛则可突破防守区直接狙击攻击区
	var uma_check: Enums.ActionResult = ActionValidator.can_declare_attack(game, uma_unit, Enums.TargetType.ATTACK_ZONE, 1)
	assert_eq(uma_check, Enums.ActionResult.SUCCESS, "具备【长距狙击】的乌玛成功锁定敌方攻击区单位！")
	
	var sniper_rep: Dictionary = CombatResolver.resolve_combat(game, uma_unit, Enums.TargetType.ATTACK_ZONE, 1)
	assert_true(sniper_rep.success, "狙击战斗结算成功")
	assert_true(sniper_rep.defender_destroyed, "敌方攻击区的伊娃被狙击消灭")
	
	# 3. 【怒帝双重攻击】：李玄飞每回合可攻击 2 次
	var xuanfei: CardData = CardDatabase.get_card("EL-G1-BS-030")
	assert_eq(xuanfei.max_attacks_per_turn, 2, "怒帝·李玄飞每回合最大攻击次数为 2")
	var xuanfei_unit := UnitInstance.new(xuanfei, 0, 0, Enums.ZoneType.ATTACK_ZONE)
	assert_true(xuanfei_unit.can_attack(), "登场后拥有攻击资格")
	
	# 第一次攻击
	xuanfei_unit.record_attack()
	assert_true(xuanfei_unit.can_attack(), "第一次攻击后仍可进行第二次攻击！")
	assert_true(not xuanfei_unit.has_attacked_this_turn, "第一次攻击后未耗尽攻击频次")
	
	# 第二次攻击
	xuanfei_unit.record_attack()
	assert_true(not xuanfei_unit.can_attack(), "第二次攻击后攻击频次耗尽")
	assert_true(xuanfei_unit.has_attacked_this_turn, "已耗尽本回合所有攻击频次")
	
	# 新回合重置
	xuanfei_unit.reset_turn_flags()
	assert_true(xuanfei_unit.can_attack(), "新回合后攻击频次成功重置为 2 次")

## 测试 12: 卡组构筑器与持久化机制 (DeckBuilder & Persistence)
func test_deck_builder_and_persistence() -> void:
	print("\n[测试组 12] 卡组构筑器与持久化机制 (DeckBuilder & Persistence)")
	var presets: Dictionary = DeckManager.get_preset_decks()
	assert_eq(presets.size(), 21, "当前主分支的实卡与旧版预设（含 S12 迪亚比露）")
	
	for deck_name in presets:
		var deck: Dictionary = presets[deck_name]
		var val: Dictionary = DeckManager.validate_deck(deck.main, deck.extra)
		assert_true(val.is_legal, "预设卡组【%s】合法性 100%% 达标 (主卡: %d / 额外: %d)" % [deck_name, val.main_count, val.extra_count])
		
		# 代码导出与导入闭环核验
		var code: String = DeckManager.export_deck_to_code(deck_name, deck.main, deck.extra)
		assert_true(code.begins_with("ES://"), "卡组代码包含 ES:// 协议头")
		var imp: Dictionary = DeckManager.import_deck_from_code(code)
		assert_true(imp.success, "卡组代码解析成功")
		assert_eq(imp.deck_name, deck_name, "代码导入还原卡组名称准确")
		assert_eq(imp.main.size(), deck.main.size(), "代码导入主卡组张数完全吻合")
		assert_eq(imp.extra.size(), deck.extra.size(), "代码导入额外卡组张数完全吻合")
		
		# user://decks/ 原子存储与恢复核验
		var save_ok: bool = DeckManager.save_deck_to_file(deck_name, deck.main, deck.extra)
		assert_true(save_ok, "卡组安全原子保存成功")
		var load_ok: Dictionary = DeckManager.load_deck_from_file(deck_name)
		assert_true(load_ok.success, "从 user://decks/ 读取卡组成功")
		assert_eq(load_ok.main.size(), deck.main.size(), "读盘主卡组张数无损恢复")
	
	# 边界测试：非法构筑拦截
	var short_deck: Array = ["EL-G1-BS-001"] # 仅 1 张
	var short_val: Dictionary = DeckManager.validate_deck(short_deck, [])
	assert_true(not short_val.is_legal, "不足 50 张的主卡组必须判定不合法")
	
	var overflow_copies: Array = []
	for i in range(50):
		overflow_copies.append("EL-G1-BS-001") # 同名卡 50 张，远远超出 3 张上限
	var over_val: Dictionary = DeckManager.validate_deck(overflow_copies, [])
	assert_true(not over_val.is_legal, "同名卡超出 3 张限制必须被严格拦截")
	
	var mana_in_main: Array = []
	for i in range(49):
		mana_in_main.append("EL-G1-BS-001")
	mana_in_main.append("EL-G1-MS-001") # 把法力石混入主卡组
	var mana_val: Dictionary = DeckManager.validate_deck(mana_in_main, [])
	assert_true(not mana_val.is_legal, "主卡组混入法力石必须被严格拦截")

## 测试 13: 持续魔法与阵型区落场机制 (Continuous Spells & Formations)
func test_continuous_spells_and_formations() -> void:
	print("\n[测试组 13] 持续魔法与阵型区落场机制 (Continuous Spells & Formations)")
	var game := GameState.new()
	game.current_phase = Enums.Phase.ACTION
	game.mana_zone[0] = [Enums.Element.LIGHT, Enums.Element.LIGHT, Enums.Element.LIGHT]
	
	# 1. 持续魔法【真理太阳】入驻持续魔法区
	var sun: CardData = CardDatabase.get_card("EL-G1-CSP-010")
	assert_true(sun != null, "成功加载持续魔法【真理太阳】")
	assert_eq(sun.card_type, Enums.CardType.CONTINUOUS_SPELL, "卡类为持续魔法")
	
	var can_play_sun: Enums.ActionResult = ActionValidator.can_play_card(game, 0, sun, Enums.ZoneType.MAGIC_ZONE, 0)
	assert_eq(can_play_sun, Enums.ActionResult.SUCCESS, "法力达标且槽位为空时，允许打入持续魔法区")
	
	var place_sun: bool = game.boards[0].place_magic(sun, 0)
	assert_true(place_sun, "成功落入持续魔法区 0 号槽位")
	assert_true(not game.boards[0].is_slot_empty(Enums.ZoneType.MAGIC_ZONE, 0), "持续魔法区 0 号槽位已被占领")
	
	# 2. 战场阵型【铁壁护卫阵】展开
	var shield_fm: CardData = CardDatabase.get_card("EL-G1-FM-002")
	assert_true(shield_fm != null, "成功加载阵型【铁壁护卫阵】")
	assert_true(shield_fm.is_extra_deck, "阵型卡归属额外卡组")
	
	var old_fm: CardData = game.boards[0].deploy_formation(shield_fm)
	assert_eq(old_fm, null, "展开首个阵型，原阵型为空")
	assert_eq(game.boards[0].formation_slot.card_name, "铁壁护卫阵", "己方阵型区已成功展开【铁壁护卫阵】")


