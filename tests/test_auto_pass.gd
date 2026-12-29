extends "res://tests/test_feedback_ui.gd"

## 用真实优先权循环验证空窗、可选响应和必须由人决定的操作。
const Responses := preload("res://core/PrintResponse.gd")
const ResponsePanel := preload("res://scenes/PriorityPanel.gd")
const MENU := "DuelMenu/Center/Plate/Rows/"
var _prompts := 0
var _write_prefs := OS.get_environment("EW_DUEL_PREF_TEST") == "1"

func run() -> void:
	CardDatabase.initialize()
	if not FileAccess.file_exists(GameSettings.CONFIG_PATH):
		assert(GameSettings.get_val("auto_pass_empty") == true)
	GameSettings.set_val("auto_pass_empty", true, false)
	GameSettings.set_val("mana_rule_mode", DuelRules.MODERN, false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	arena.child_entered_tree.connect(func(node: Node) -> void:
		if node is ResponsePanel: _prompts += 1
	)
	await _empty_start()
	await _toggle_during_priority()
	await _open_dialogs()
	await _only_effects()
	await _chain_and_ai()
	await _combat_instant()
	await _instant_guard()
	await _combat_and_cleanup()
	arena.queue_free()
	await frame()
	print("PASS default auto-pass, live settings, legal responses, AI, chains and mandatory actions")
	quit()

func _empty_start() -> void:
	for mode: String in [DuelRules.MODERN, DuelRules.CLASSIC]:
		var s := set_state()
		s.rules = DuelRules.new(mode)
		s.current_turn = 1
		s.current_phase = Enums.Phase.TURN_START
		s.hand[0] = [card("M1-04")] # 有瞬间牌，但法力门槛不足。
		s.hand[1] = [card("M1-07")]
		s.deck[0] = [card("M1-08")]
		arena.ai_opponent_toggle.button_pressed = mode == DuelRules.MODERN
		arena._show_turn_start()
		await frame()
		assert(s.current_phase == Enums.Phase.ACTION and not s.is_game_over)
		assert(s.hand[0].size() == (2 if mode == DuelRules.MODERN else 1))
		assert(not arena.response_window_running and not s.effect_chain.is_open)
		assert(not arena.has_node("TurnStartBlocker") and _prompts == 0, "空窗不应创建面板")
	print("PASS no empty prompt, normal draw and classic first-turn exception")

func _switch(toggle: CheckButton, enabled: bool) -> void:
	assert(toggle.is_visible_in_tree() and toggle.button_pressed != enabled)
	# 只有独立测试存档才通过真实按钮写盘，平时仅在当前进程内切换。
	if _write_prefs:
		await press(toggle, true)
		var saved := ConfigFile.new()
		assert(saved.load(GameSettings.CONFIG_PATH) == OK)
		assert(saved.get_value("prefs", "auto_pass_empty") == enabled)
	else:
		GameSettings.set_val("auto_pass_empty", enabled, false)
		await frame()
	assert(GameSettings.get_val("auto_pass_empty") == enabled)
	assert(arena.get_node(MENU + "AutoPassEmpty").button_pressed == enabled)

func _toggle_during_priority() -> void:
	var s := set_state()
	s.hand[0] = [card("M1-07")]
	arena._refresh_ui()
	await press(arena.get_node("SidePanel/Toolbar/BtnMenu"), true)
	await _switch(arena.get_node(MENU + "AutoPassEmpty"), false)
	await press(arena.get_node(MENU + "BtnClose"))
	var settings := Settings.open(arena)
	await frame()
	assert(not settings.find_child("auto_pass_empty", true, false).button_pressed)
	settings.queue_free()
	await frame()
	arena._response_window("手动模式")
	await pass_priority(0)
	await pass_priority(1)
	assert(not arena.response_window_running and _prompts == 2)
	s.hand[1] = [card("M1-04")]
	s.mana_zone[1] = [0, 0, 2, 2]
	s.current_phase = Enums.Phase.TURN_START
	s.deck[0] = [card("M1-08")]
	arena._show_turn_start()
	await frame()
	var panel := arena.get_node("InstantResponse") as ResponsePanel
	if DisplayServer.get_name() != "headless":
		var original := root.size
		for size: Vector2i in [Vector2i(844, 390), Vector2i(640, 360), original]:
			root.size = size
			await create_timer(0.2).timeout
			await frame()
			var rect := panel.get_global_rect()
			assert(Rect2(Vector2.ZERO, arena.size).grow(1).encloses(rect))
			assert(not rect.intersects(arena.get_node("SidePanel").get_global_rect()))
			var quick := panel.find_child("AutoPassResponse", true, false) as CheckButton
			assert(quick.size.y * root.size.x / arena.size.x >= 47.5)
			assert(button(panel, "查看原因").get_global_rect().end.y <= arena.size.y)
	await press(button(panel, "查看原因"))
	assert(s.has_priority(0))
	await _switch(panel.find_child("AutoPassResponse", true, false), true)
	assert(s.has_priority(1) and s.effect_chain.consecutive_passes == 1)
	panel = arena.get_node("InstantResponse") as ResponsePanel
	assert(Responses.options(s, 1).has(card("M1-04")))
	var toggle := panel.find_child("AutoPassResponse", true, false) as CheckButton
	assert(toggle.size.y >= 48 and not toggle.get_global_rect().intersects(button(panel, "让过优先权").get_global_rect()))
	await _switch(toggle, false)
	await _switch(toggle, true)
	assert(s.has_priority(1) and arena.get_node("InstantResponse") == panel)
	await pass_priority(1)
	assert(not arena.response_window_running and not s.effect_chain.is_open)
	print("PASS manual passes, unavailable reasons, live switch and opponent response")

func _open_dialogs() -> void:
	var s := set_state()
	s.print_mode = false
	arena._response_window("演示模式")
	await frame()
	assert(s.has_priority(0) and not arena.get_node("InstantResponse").find_child("AutoPassResponse", true, false))
	await pass_priority(0)
	await pass_priority(1)
	s = set_state()
	arena._refresh_ui()
	for menu in [true, false]:
		GameSettings.set_val("auto_pass_empty", false, false)
		arena._response_window("行动响应")
		await frame()
		if menu:
			await press(arena.get_node("SidePanel/Toolbar/BtnMenu"), true)
			await _switch(arena.get_node(MENU + "AutoPassEmpty"), true)
			assert(s.has_priority(0) and arena.response_window_running, "菜单尚未关闭")
			await press(arena.get_node(MENU + "BtnClose"), true)
		else:
			var settings := Settings.open(arena)
			await frame()
			GameSettings.set_val("auto_pass_empty", true, false)
			await frame()
			assert(s.has_priority(0) and arena.response_window_running, "设置尚未关闭")
			settings.queue_free()
		await frame()
		assert(not arena.response_window_running and not s.effect_chain.is_open)
	print("PASS legacy and suspended priority under duel menu and settings")

func _only_effects() -> void:
	var s := set_state()
	s.active_player_id = 1
	assert(s.boards[0].place_unit(UnitInstance.new(card("M1-01"), 0, 0, ATK), ATK, 0))
	assert(s.boards[1].place_unit(UnitInstance.new(card("M1-07"), 1, 0, ATK), ATK, 0))
	s.hand[0] = [card("M1-02")]
	arena._response_window("场上起动")
	await frame()
	assert(s.has_priority(0) and Responses.options(s, 0).is_empty())
	assert(button(arena.get_node("InstantResponse"), "起动效果"))
	await pass_priority(0)
	s = set_state()
	s.active_player_id = 1
	s.add_stone(0, card("P1-26"))
	s.graveyard[0] = [card("P1-31")]
	s.deck[0] = [card("M1-07")]
	arena._refresh_ui()
	arena._response_window("灵石响应")
	await frame()
	assert(s.has_priority(0) and s.hand[0].is_empty())
	await press(button(arena.get_node("InstantResponse"), "法力石1"), true)
	await press(button(arena.get_node("EffectPicker"), "放弃"))
	assert(s.has_priority(0) and s.effect_chain.items.is_empty())
	await press(button(arena.get_node("InstantResponse"), "法力石1"), true)
	await press(button(arena.get_node("EffectPicker"), "回卡组底"))
	assert(s.hand[0] == [card("M1-07")] and not arena.response_window_running)
	print("PASS field-only and stone-only response, cancellation and resolution")

func _chain_and_ai() -> void:
	var s := set_state()
	s.current_phase = Enums.Phase.TURN_START
	s.deck[0] = [card("M1-04"), card("M1-08")]
	s.mana_zone[0] = [0, 0, 2, 2]
	assert(s.begin_priority_window(0))
	assert(s.queue_chain_effect(0, card("M1-01"), "field", "抽到瞬间牌", s.draw_card.bind(0), false))
	arena._show_turn_start()
	await frame()
	assert(s.has_priority(0) and s.hand[0] == [card("M1-04")] and s.effect_chain.items.is_empty())
	assert(arena.has_node("InstantResponse") and Responses.options(s, 0).has(s.hand[0][0]))
	await pass_priority(0)
	assert(s.current_phase == Enums.Phase.ACTION and s.hand[0].size() == 2 and not s.is_game_over)
	s = set_state()
	assert(s.boards[1].place_unit(UnitInstance.new(card("S12-C04"), 1, 0, ATK), ATK, 0))
	assert(s.begin_priority_window(0))
	assert(s.queue_chain_effect(0, card("M1-01"), "field", "原效果", s.apply_damage_to_player.bind(1, 1), false))
	arena.ai_opponent_toggle.button_pressed = true
	arena._response_window("AI 连锁")
	await frame()
	assert(not arena.response_window_running and not s.effect_chain.is_open)
	assert(s.player_hp[0] == 28 and s.player_hp[1] == 29)
	print("PASS fresh options after resolution and AI field response")

func _pass_prebattle(s: GameState) -> void:
	assert(s.pending_combat.get("stage") == "before")
	for i in 2:
		var panel := arena.get_node("InstantResponse") as ResponsePanel
		assert(not panel.find_child("AutoPassResponse",true,false))
		await pass_priority(s.response_player)

func _finish_battle(s: GameState) -> void:
	for i in 12:
		if s.pending_combat.is_empty(): return
		await pass_priority(s.response_player)
	assert(false,"未完成战斗优先权")

## 即使已开启空窗让过，战斗阶段也须由真人在界面确认。
func _combat_instant() -> void:
	for p in 2:
		var s := set_state()
		var attacker := UnitInstance.new(card("M1-04"),0,0,ATK)
		assert(s.boards[0].place_unit(attacker,ATK,0))
		s.hand[p] = [card("M3-96")]
		s.deck[p] = [card("S11-C07"),card("G1-78")]
		s.mana_zone[p] = [Enums.Element.LIGHT,Enums.Element.LIGHT]
		arena._refresh_ui()
		_prompts = 0
		arena.selected_attacker_slot = arena.p0_atk_slots[0]
		arena._on_direct_attack_pressed()
		await frame()
		await _pass_prebattle(s)
		if s.response_player != p: await pass_priority(s.response_player)
		assert(s.has_priority(p) and s.current_phase == Enums.Phase.COMBAT_SUB and s.player_hp[1] == 30)
		assert(_prompts == 3 + p and s.effect_chain.consecutive_passes == p)
		await capture("battle-instant-%d" % p)
		await press(button(arena.get_node("InstantResponse"),"虚幻的现世"),true)
		await press(button(arena,"结算时手牌不足"),true)
		await _finish_battle(s)
		assert(s.hand[p] == [card("S11-C07"),card("G1-78")] and s.graveyard[p] == [card("M3-96")])
		assert(s.player_hp[1] == 30-attacker.current_ap and attacker.attacks_performed_this_turn == 1)
		assert(s.current_phase == Enums.Phase.ACTION and s.has_priority(0))
		assert(not arena.response_window_running and not arena.has_node("CombatBlocker") and s.pending_combat.is_empty())

## 503.7.b 直击时以瞬间放入防守区，原目标失效，改打唯一护卫。
func _instant_guard() -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M1-04"),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	s.mana_zone[1] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.DARK,Enums.Element.LIGHT,Enums.Element.LIGHT]
	s.hand[1] = [card("S12-C04")]
	arena._refresh_ui()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	arena._on_direct_attack_pressed()
	await frame()
	await _pass_prebattle(s)
	if s.response_player != 1: await pass_priority(s.response_player)
	assert(s.has_priority(1) and s.current_phase == Enums.Phase.COMBAT_SUB and s.player_hp[1] == 30)
	await press(button(arena.get_node("InstantResponse"),"迪亚比露"),true)
	await press(button(arena,"防守区 1"),true)
	await frame()
	assert(s.hand[1].is_empty() and s.player_hp[1] == 30)
	await _finish_battle(s)
	assert(s.spirit_used(1))
	assert(attacker.attacks_performed_this_turn == 1 and s.current_phase == Enums.Phase.ACTION)
	assert(s.has_priority(0) and not s.effect_chain.is_open and s.pending_combat.is_empty())
	assert(not arena.response_window_running and not arena.has_node("CombatBlocker"))
	var guard: UnitInstance = s.boards[1].defense_slots[0]
	assert((guard and guard.card_data.id == "S12-C04" and guard.current_dp < guard.card_data.defense_power) or s.graveyard[1].has(card("S12-C04")))
	await capture("instant-guard")

func _combat_and_cleanup() -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M1-01"), 0, 0, ATK)
	assert(s.boards[0].place_unit(attacker, ATK, 0))
	arena._refresh_ui()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	arena._on_direct_attack_pressed()
	await frame()
	await _pass_prebattle(s)
	await _finish_battle(s)
	assert(s.player_hp[1] < 30 and s.current_phase == Enums.Phase.ACTION)
	assert(not arena.has_node("CombatBlocker") and not arena.response_window_running)
	s = set_state()
	s.deck[1] = [card("M1-08")]
	for i in s.hand_limit + 1: s.hand[0].append(card("M1-07"))
	arena._refresh_ui()
	await press(arena.btn_end_turn)
	var panel := arena.get_node("HandAdjustment")
	assert(s.current_phase == Enums.Phase.HAND_ADJUST and not panel.find_child("AutoPassResponse", true, false))
	await press(button(panel, "爆锤力士"), true)
	assert(s.hand[0].size() == s.hand_limit and s.graveyard[0] == [card("M1-07")])
	assert(s.active_player_id == 1 and s.current_phase == Enums.Phase.ACTION and s.hand[1].size() == 1)
	assert(not arena.has_node("TurnEndBlocker") and not arena.has_node("TurnStartBlocker"))
	s = set_state()
	s.deck[1] = [card("M1-08")]
	arena._refresh_ui()
	await press(arena.btn_end_turn, true)
	assert(s.active_player_id == 1 and s.current_phase == Enums.Phase.ACTION and s.hand[1].size() == 1)
	assert(not arena.response_window_running and not s.effect_chain.is_open and not s.is_game_over)
	print("PASS combat and turn handoff with and without mandatory hand adjustment")
