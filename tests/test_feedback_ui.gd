extends SceneTree

const DEF := Enums.ZoneType.DEFENSE_ZONE
const ATK := Enums.ZoneType.ATTACK_ZONE
const Settings = preload("res://scenes/SettingsDialog.gd")
var arena: DuelArena
var capture_dir := OS.get_environment("EW_FEEDBACK_SHOTS")

func _init() -> void:
	run.call_deferred()

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func frame() -> void:
	await process_frame
	await process_frame

func capture(label: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(capture_dir.path_join(label+".png")) == OK)

func button(parent: Node, fragment: String) -> Button:
	for b: Button in parent.find_children("*","Button",true,false):
		if fragment in b.text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	assert(false,"button missing: "+fragment)
	return null

func press(control: Control, touch: bool = false) -> void:
	assert(control and control.is_visible_in_tree())
	await frame()
	var pos := control.get_global_rect().get_center()
	for down: bool in [true,false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.pressed = down
			finger.position = pos
			root.push_input(finger,true)
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = pos
			click.global_position = pos
			click.pressed = down
			root.push_input(click,true)
		await process_frame
	await frame()

func pass_priority(player: int) -> void:
	var panel: Control
	for i in 64:
		await process_frame
		panel = arena.get_node_or_null("InstantResponse")
		if panel and arena.game_state.response_player == player: break
	assert(panel and arena.game_state.response_player == player,"priority P%d" % player)
	await press(button(panel,"让过优先权"))

func both_pass() -> void:
	await pass_priority(1)
	await pass_priority(0)
	await frame()

func set_state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	arena.game_state = s
	arena.ai_opponent_toggle.button_pressed = false
	return s

func run() -> void:
	seed(1026)
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	GameSettings.set_val("auto_pass_empty",false,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	await opening()
	await mana_area()
	await respond_from_stones()
	await stone_targets()
	await immediate_rules()
	await battle_stones()
	await trigger_on_placement()
	await hidden_deployment()
	await extra()
	arena.queue_free()
	await frame()
	print("PASS actual duel controls, starting hand, mana pile, chain, trigger and ambush visibility")
	quit()

func opening() -> void:
	var s := arena.game_state
	assert(s.allow_free_mana and s.hand[0].size() == 5 and s.hand[1].size() == 5)
	var start := arena.opening_panel
	assert(start.is_visible_in_tree() and not arena.hand_container.is_visible_in_tree())
	assert(start.find_child("Cards",true,false).get_child_count() == 5)
	await capture("opening")
	await press(button(start,"重抽"))
	assert(s.hand[0].size() == 5 and not s.can_mulligan() and not arena.opening_panel)
	await pass_priority(0)
	await press(button(arena,"挑选法力"))
	await press(button(arena.get_node("FreeManaPickerOverlay"),"水 (蓝)"))
	assert(s.hand[0].size() == 5 and s.mana_zone[0] == [Enums.Element.WATER] and s.stones[0].is_empty())
	assert(not s.can_place_mana(0))
	GameSettings.set_val("mana_rule_mode",DuelRules.CLASSIC,false)
	arena._init_new_game()
	await frame()
	assert(arena.game_state.hand[0].size() == 7 and arena.game_state.hand[1].size() == 7 and arena.opening_panel.visible)
	start = arena.opening_panel
	await press(button(start,"保留手牌"))
	assert(not arena.opening_panel and not arena.game_state.can_mulligan())
	await pass_priority(0)
	var settings := Settings.open(arena)
	await frame()
	var tabs := settings.find_children("*","TabContainer",true,false)[0] as TabContainer
	tabs.current_tab = 1
	await frame()
	var classic := settings.find_child(DuelRules.CLASSIC,true,false) as Button
	assert(classic.button_pressed and "手牌上限 7 张" in settings.find_child("RuleSummary",true,false).text)
	await capture("settings")
	settings.queue_free()
	await frame()
	print("PASS real human vs AI opening and refresh")

func mana_area() -> void:
	var s := set_state()
	var boat := card("P1-31")
	var sun := card("P1-26")
	var jump := card("M1-41")
	s.rules = DuelRules.new(DuelRules.PRACTICE)
	s.place_mana(0,Enums.Element.WIND)
	s.add_stone(0,card("MS-LIGHT"))
	s.add_stone(0,sun)
	s.add_stone(0,jump)
	s.graveyard[0] = [boat,jump,jump]
	var visible := UnitInstance.new(card("M1-07"),1,0,ATK)
	assert(s.boards[1].place_unit(visible,ATK,0))
	s.deck[0] = [card("M1-07")]
	s.add_stone(1,sun)
	s.graveyard[1] = [boat]
	arena._refresh_ui()
	await frame()
	await capture("mana-field")
	await press(arena.p0_mana_panel_label,true)
	var pile := arena.get_node("PileView")
	assert(pile.find_child("StoneHint",true,false) and not pile.find_child("ActivateStone",true,false))
	await press(pile.find_child("PileCard2",true,false))
	assert(jump.card_name in button(pile,"起动灵石").text)
	await press(pile.find_child("PileCard1",true,false))
	assert(sun.card_name in button(pile,"起动灵石").text)
	await capture("mana")
	await press(button(pile,"起动灵石"))
	assert(arena.effect_choice_open)
	await press(button(arena,"回卡组底"))
	assert(s.hand[0].is_empty() and s.effect_chain.items.size() == 1)
	assert(s.effect_chain.items[0].source_zone == "mana")
	await both_pass()
	assert(s.deck[0] == [boat] and s.hand[0].size() == 1)
	await press(arena.p0_mana_label)
	pile = arena.get_node("PileView")
	await press(pile.find_child("PileCard1",true,false))
	assert(not pile.find_child("ActivateStone",true,false))
	await press(button(pile,"返回对局"))
	await press(arena.p1_mana_panel_label)
	pile = arena.get_node("PileView")
	assert(not pile.find_child("ActivateStone",true,false))
	await press(button(pile,"返回对局"))
	print("PASS touch mana panel, selected stone only, priority and opponent read-only")

func respond_from_stones() -> void:
	var s := set_state()
	s.active_player_id = 1
	var sun := card("P1-26")
	for i in 6: s.add_stone(0,sun)
	s.graveyard[0] = [card("P1-31")]
	s.deck[0] = [card("M1-07")]
	arena._refresh_ui()
	assert(s.begin_priority_window(0))
	arena._response_window("对手行动")
	await frame()
	var panel := arena.get_node("InstantResponse") as Control
	assert(panel.find_child("ResponseScroll",true,false) and panel.get_global_rect().end.x <= arena.size.x)
	await press(button(panel,"法力石1"))
	await press(button(arena.get_node("EffectPicker"),"放弃"))
	assert(not s.used and s.response_player == 0 and arena.get_node("InstantResponse").visible)
	await press(arena.p0_mana_panel_label,true)
	var pile := arena.get_node("PileView")
	await press(pile.find_child("PileCard1",true,false))
	await press(button(pile,"起动灵石"))
	await press(button(arena.get_node("EffectPicker"),"回卡组底"))
	assert(s.response_player == 1 and s.hand[0].is_empty() and s.effect_chain.items[0].response_action)
	await both_pass()
	assert(s.hand[0] == [card("M1-07")] and s.active_player_id == 1 and not arena.response_window_running)
	print("PASS response scroll, cancel, select a stone and resolve on opponent turn")

func stone_targets() -> void:
	var s := set_state()
	var roar := card("S9-84")
	s.add_stone(0,roar)
	for p in 2:
		for slot in 2:
			var unit := UnitInstance.new(card("M1-07" if p else "G1-34"),p,slot,ATK)
			assert(s.boards[p].place_unit(unit,ATK,slot))
	arena._refresh_ui()
	await frame()
	for cancel: bool in [true,false]:
		await press(arena.p0_mana_panel_label)
		await press(button(arena.get_node("PileView"),"起动灵石"))
		await press(button(arena,"敌方攻1"))
		assert(not s.used and not s.effect_chain.is_open)
		if cancel:
			await press(button(arena,"放弃"))
			assert(not s.used and s.stones[0] == [roar])
			continue
		await press(button(arena,"敌方攻2"))
		assert(s.effect_chain.items.is_empty() and s.hand[1].is_empty())
		await press(button(arena,"确认回手"))
		assert(s.effect_chain.items.size() == 1 and s.stones[0] == [roar])
		await both_pass()
		assert(s.hand[1].size() == 2 and s.graveyard[0] == [roar])
	print("PASS multi-target selection, cancellation before declaration and joint resolution")

func immediate_rules() -> void:
	var s := set_state()
	var map := card("M8-75")
	s.add_stone(0,map)
	s.add_stone(0,card("MS-WIND"))
	s.mana_zone[0].append_array([Enums.Element.WATER,Enums.Element.WATER])
	s.deck[0] = [card("M8-32"),card("M1-01")]
	arena._refresh_ui()
	await frame()
	for cancel: bool in [true,false]:
		await press(arena.p0_mana_panel_label)
		await press(button(arena.get_node("PileView"),"立即结算"))
		await press(button(arena.get_node("EffectPicker"),"第一张 · 法力石1"))
		assert(s.graveyard[0].is_empty() and not s.effect_chain.is_open)
		if cancel:
			await press(button(arena,"放弃"))
			assert(s.stones[0].size() == 2)
			continue
		await press(button(arena,"第二张 · 法力石2"))
		assert(s.stones[0].is_empty() and s.graveyard[0].size() == 2)
		await capture("map")
		await press(button(arena,"放置天机 · 防守区2"))
		assert(s.boards[0].defense_slots[1].card_data == card("M8-32"))
		assert(not s.effect_chain.is_open and s.has_priority(0) and not arena.effect_choice_open)
	s = set_state()
	s.active_player_id = 1
	s.add_stone(0,card("M9-11"))
	s.hand[0] = [card("M9-13")]
	s.deck[0] = [card("M1-01")]
	arena._refresh_ui()
	assert(s.begin_priority_window(0))
	arena._response_window("灵石规则效果")
	await frame()
	await press(button(arena.get_node("InstantResponse"),"立即结算"))
	await press(button(arena.get_node("EffectPicker"),"天同"))
	assert(s.hand[0] == [card("M1-01")] and s.effect_chain.items.is_empty())
	assert(s.response_player == 0 and arena.get_node("InstantResponse").visible)
	await pass_priority(0)
	await pass_priority(1)
	assert(not arena.response_window_running)
	print("PASS 灵石规则效果取消、选择两张法力石、放置天机及对手回合保留优先权")

func battle_stones() -> void:
	var s := set_state()
	var mine := card("FH-60")
	var attacker := UnitInstance.new(card("P1-15"),1,0,ATK)
	assert(s.boards[1].place_unit(attacker,ATK,0))
	s.active_player_id = 1
	s.add_stone(0,mine)
	arena._refresh_ui()
	await frame()
	assert(PrintDuel.stone_options(s,0,0).is_empty())
	arena._resolve_player_attack(arena.p1_atk_slots[0],Enums.TargetType.PLAYER,0)
	await pass_priority(1)
	var panel := arena.get_node("InstantResponse")
	await press(button(panel,"法力石1"))
	await press(button(arena,"攻击战魂造成"))
	await both_pass()
	assert(s.battle_attacker == null and s.battle_defender == null and not arena.response_window_running)
	assert(s.player_hp[0] == 30 and s.graveyard[1] == [attacker.card_data])
	assert(s.removed[0] == [mine] and s.graveyard[0].is_empty() and s.stones[0].is_empty())
	assert(s.current_phase == Enums.Phase.ACTION and s.active_player_id == 1 and s.pending_combat.is_empty())
	assert(attacker.attacks_performed_this_turn == 0 and s.battle_intent_cancelled)
	assert("前置连锁已结算，返回行动阶段" in arena.log_text.get_parsed_text())
	print("PASS stone response removes the attacker before combat and returns to action without damage")

func trigger_on_placement() -> void:
	var s := set_state()
	var zhu := card("P1-103")
	s.hand[0] = [zhu]
	s.deck[0] = [card("P1-34"),card("P1-21"),card("P1-20")]
	arena._refresh_ui()
	await frame()
	arena._on_hand_card_selected(arena.hand_container.get_child(0))
	arena._on_hand_to_mana_pressed()
	assert(s.stones[0].is_empty() and s.effect_chain.items.size() == 1)
	await both_pass()
	assert(s.stones[0] == [zhu] and arena.effect_choice_open)
	await capture("zhu-trigger")
	await press(button(arena,"检视牌库顶 8 张"))
	assert(arena.effect_choice_open and s.pending_leave_triggers.is_empty())
	await capture("zhu-selection")
	await press(button(arena,card("P1-21").card_name))
	assert(s.hand[0] == [card("P1-21")] and s.deck[0].size() == 2)
	assert(not arena.effect_choice_open and not arena.response_window_running and not s.effect_chain.is_resolving)
	await press(arena.p0_mana_label)
	assert(not arena.get_node("PileView").find_child("ActivateStone",true,false))
	await press(button(arena,"返回对局"))
	print("PASS 朱然 triggered after placement only, manual selection and return to game")

func hidden_deployment() -> void:
	var s := set_state()
	var c := card("P3-S33")
	s.hand[0] = [c]
	s.deck[0] = [card("M1-07")]
	s.mana_zone[0] = [0,0]
	arena._refresh_ui()
	await frame()
	var hand_card := arena.hand_container.get_child(0) as CardView
	await create_timer(0.45).timeout
	await press(hand_card)
	await press(arena.p0_def_slots[1])
	assert(arena.effect_choice_open and button(arena,"埋伏盖放"))
	await press(button(arena,"放弃"))
	assert(not arena.effect_choice_open and not s.spirit_used(0) and s.hand[0] == [c])
	hand_card = arena.hand_container.get_child(0) as CardView
	arena._on_hand_card_selected(hand_card)
	arena._on_hand_card_dropped(hand_card,arena.p0_def_slots[1].get_global_rect().get_center())
	assert(arena.effect_choice_open)
	await press(button(arena,"埋伏盖放"))
	assert(c.card_name not in arena._effect_chain_summary())
	assert(c.card_name not in arena.log_text.get_parsed_text())
	await both_pass()
	var unit: UnitInstance = s.boards[0].defense_slots[1]
	assert(unit.face_down)
	var enemy := UnitInstance.new(card("P3-S29"),1,1,DEF)
	enemy.face_down = true
	s.boards[1].place_unit(enemy,DEF,1)
	s.current_turn += 2
	arena._refresh_ui()
	await frame()
	await press(arena.p1_def_slots[1])
	assert(arena.inspected_card == null and not arena.p1_def_slots[1].badge.visible)
	assert(arena.p1_def_slots[1].art.texture == BoardSlot.CARD_BACK)
	await press(arena.p0_def_slots[1])
	assert(arena.inspected_card == c and arena.selected_attacker_slot == null)
	await capture("ambush")
	await press(button(arena.activation_panel,"翻开埋伏"))
	assert(unit.face_down and c.card_name not in arena._effect_chain_summary())
	await both_pass()
	assert(not unit.face_down and arena.p0_def_slots[1].badge.visible and arena.p0_def_slots[1].art.texture != BoardSlot.CARD_BACK)
	await press(button(arena,"翻开 · 抽一张牌"))
	assert(s.hand[0].size() == 1 and not arena.response_window_running)
	print("PASS click/cancel, drag cover, hidden public chain, click to reveal and draw")

func extra() -> void:
	var s := set_state()
	s.rules = DuelRules.new(DuelRules.MODERN)
	s.extra_deck[0] = [card("MS-FIRE"),card("MS-WATER"),card("MS-WATER"),card("MS-LIGHT")]
	arena._refresh_ui()
	await frame()
	await press(button(arena,"额外下石"))
	await capture("extra")
	await press(button(arena,"水属性法力石"))
	assert(s.extra_deck[0].size() == 4)
	await both_pass()
	assert(s.stones[0] == [card("MS-WATER")] and s.extra_deck[0].size() == 3)
	print("PASS actual extra selector, duplicate count and settlement")
