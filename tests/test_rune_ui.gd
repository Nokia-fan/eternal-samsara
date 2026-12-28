extends "res://tests/test_feedback_ui.gd"

const L := Enums.Element.LIGHT
const D := Enums.Element.DARK
const Deck := preload("res://tests/test_rune_deck.gd")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	GameSettings.set_val("mana_rule_mode",DuelRules.MODERN,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	await _cast_and_activate()
	await _drag_runes()
	await _extra(true)
	await _priority()
	await _hand_materials()
	await _combat_sp48_priority()
	if DisplayServer.get_name() != "headless":
		for size: Vector2i in [Vector2i(844,390),Vector2i(640,360)]:
			root.size = size
			await create_timer(0.25).timeout
			await frame()
			await _hand_controls()
			await _extra(false)
	arena.queue_free()
	await frame()
	print("PASS touch rune buttons, placement, cancellation and responsive extra-deck actions")
	quit()

func _present(s: GameState) -> void:
	arena._refresh_ui()
	await frame()
	await frame()
	assert(not arena.response_window_running and not arena.effect_choice_open and arena.game_state == s)

func _hand_controls() -> void:
	var s := set_state()
	s.hand[0] = [card("S11-C03"),card("S11-C07"),card("S11-C02"),card("M8-100"),card("M1-98")]
	s.mana_zone[0] = [L,L,D]
	await _present(s)
	var left := Rect2()
	var right := Rect2()
	for i in s.hand[0].size():
		await press(arena.hand_container.get_child(i),true)
		assert(arena.inspected_card == s.hand[0][i])
		assert(arena.btn_hand_to_mana.is_visible_in_tree() and arena.btn_direct_attack.is_visible_in_tree())
		# 火球术需两火。门槛不足时原位解释原因，不能误导为可施放。
		var expected := "查看原因" if s.hand[0][i].id == "M1-98" else "施放魔法"
		assert(not arena.btn_charge_mana.is_visible_in_tree() and arena.btn_direct_attack.text == expected)
		if i == 0:
			left = arena.btn_hand_to_mana.get_global_rect()
			right = arena.btn_direct_attack.get_global_rect()
			assert(left.end.x <= right.position.x and right.end.x <= arena.size.x+1)
			assert(left.size.y*float(root.size.x)/arena.size.x >= 47.5)
			assert("需要一张可结界" in arena.details.get_parsed_text())
			await capture("enchant-%d" % root.size.x)
		else:
			assert(left.is_equal_approx(arena.btn_hand_to_mana.get_global_rect()))
			assert(right.is_equal_approx(arena.btn_direct_attack.get_global_rect()))
			if i == 1: await capture("rune-%d" % root.size.x)
	s.mana_zone[0].append_array([Enums.Element.FIRE,Enums.Element.FIRE])
	await press(arena.hand_container.get_child(0),true)
	await press(arena.hand_container.get_child(4),true)
	assert(arena.inspected_card == card("M1-98") and arena.btn_direct_attack.text == "施放魔法")
	assert(arena.btn_direct_attack.is_visible_in_tree() and right.is_equal_approx(arena.btn_direct_attack.get_global_rect()))
	await press(arena.get_node("SidePanel/Toolbar/BtnBattleLog"),true)

func _cast_and_activate() -> void:
	var s := set_state()
	s.hand[0] = [card("S11-C07"),card("S11-C02")]
	s.mana_zone[0] = [L,L,D]
	await _present(s)
	for i in 2:
		await press(arena.hand_container.get_child(0),true)
		assert(arena.btn_hand_to_mana.position.x < arena.btn_direct_attack.position.x)
		await press(arena.btn_direct_attack,true)
		if i == 0: await capture("empty-field")
		await press(button(arena,"魔法区"),true)
		await frame()
		assert(not s.effect_chain.is_open and s.boards[0].magic_slots[i])
	var rival := UnitInstance.new(card("S12-C03"),1,0,DEF)
	assert(s.boards[1].place_unit(rival,DEF,0))
	arena._refresh_ui()
	await frame()
	await press(arena.magic_zones[0],true)
	await press(button(arena.get_node("PileView"),"起动魔法"),true)
	await press(button(arena,"对方防1"),true)
	await frame()
	assert(rival.current_ap == 0 and not s.effect_chain.is_open)
	s.hand[0] = [card("S11-C06")]
	await _present(s)
	await press(arena.hand_container.get_child(0),true)
	await press(arena.p1_def_slots[0],true)
	await press(button(arena,"结界于对方"),true)
	await frame()
	assert(rival.attached_enchantments.size() == 1 and s.boards[0].magic_slots[2] == null)

func _drag_card(control: Control, destination: Control) -> void:
	var start := control.get_global_rect().get_center()
	var end := destination.get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = start
	touch.pressed = true
	root.push_input(touch,true)
	await frame()
	var motion := InputEventScreenDrag.new()
	motion.index = 1
	motion.position = end
	motion.relative = end-start
	root.push_input(motion,true)
	await frame()
	touch = InputEventScreenTouch.new()
	touch.index = 1
	touch.position = end
	root.push_input(touch,true)
	await frame()
	assert(arena.effect_choice_open)

func _drag_runes() -> void:
	var s := set_state()
	s.hand[0] = [card("S11-C07"),card("S11-C06")]
	s.mana_zone[0] = [L,L,D]
	await _present(s)
	await _drag_card(arena.hand_container.get_child(0),arena.magic_zones[0])
	await press(button(arena,"魔法区"),true)
	await frame()
	assert(s.boards[0].magic_slots[0] == card("S11-C07"))
	var host := UnitInstance.new(card("S12-C03"),0,1,DEF)
	assert(s.boards[0].place_unit(host,DEF,1))
	await _present(s)
	await _drag_card(arena.hand_container.get_child(0),arena.p0_def_slots[1])
	await press(button(arena,"结界于我方防2"),true)
	await frame()
	assert(s.hand[0].is_empty() and host.attached_enchantments[0].card == card("S11-C06"))

func _extra(blocked: bool) -> void:
	var s := set_state()
	for id: String in Deck.example().extra: s.extra_deck[0].append(card(id))
	s.mana_zone[0] = [D,L,L]
	if not blocked:
		for i in 3: s.boards[0].place_magic(card("S11-C07"),i)
	await _present(s)
	if not blocked:
		assert("可放置" in arena.pile_buttons[2].accessibility_name)
		await capture("ready-%d" % root.size.x)
	await press(arena.pile_buttons[2],true)
	var pile := arena.get_node("PileView")
	# 缺少原图时，横向列表中的屏外卡片也会带印号。按节点名选可见的条件按钮。
	var shortcut := pile.find_child("ExtraSP-48",true,false) as Button
	assert(shortcut and shortcut.is_visible_in_tree())
	await press(shortcut,true)
	if blocked:
		assert("还缺3张" in pile.find_child("ActionReason",true,false).text)
		await capture("need-magic")
		await press(button(pile,"返回对局"),true)
		return
	var place := button(pile,"额外放置")
	assert(place.get_global_rect().end.y <= arena.size.y and "光2 暗1" in place.text)
	await capture("extra-%d" % root.size.x)
	await press(place,true)
	for i in 3: await press(button(arena,"破坏 %d/3" % (i+1)),true)
	assert(s.graveyard[0].is_empty() and s.boards[0].magic_slots.count(null) == 0)
	var attack := button(arena,"攻击区3")
	var guard := button(arena,"防守区3")
	assert(attack.get_global_rect().end.y < guard.get_global_rect().position.y)
	assert(guard.get_global_rect().end.y <= button(arena,"放弃").get_global_rect().position.y)
	if root.size.x == 844:
		await capture("slots-%d" % root.size.x)
		await press(button(arena,"放弃"),true)
		assert(s.extra_deck[0].size() == 12 and s.graveyard[0].is_empty() and s.has_priority(0))
	else:
		await press(button(arena,"攻击区1"),true)
		assert(s.extra_deck[0].size() == 11 and s.graveyard[0].size() == 3)
		assert(s.boards[0].attack_slots[0].card_data == card("SP-48") and not s.spirit_used(0))
		await capture("placed-%d" % root.size.x)

func _priority() -> void:
	var s := set_state()
	s.active_player_id = 1
	s.extra_deck[0] = [card("SP-47"),card("SP-47")]
	s.mana_zone[0] = [D,D,L,L]
	s.graveyard[0] = [card("S12-C03"),card("S12-C04"),card("S12-C05")]
	await _present(s)
	assert(s.begin_priority_window(1))
	arena._response_window("对方行动 · 额外放置")
	await frame()
	assert(s.effect_chain.consecutive_passes == 1)
	await capture("response")
	for cancel: bool in [true,false]:
		await press(button(arena.get_node("InstantResponse"),"规则放置"),true)
		await press(button(arena,"移出 1/3"),true)
		if cancel:
			await press(button(arena,"放弃"),true)
			assert(s.has_priority(0) and s.graveyard[0].size() == 3 and s.effect_chain.consecutive_passes == 1)
			continue
		await press(button(arena,"移出 2/3"),true)
		await press(button(arena,"移出 3/3"),true)
		await press(button(arena,"防守区2"),true)
		await frame()
	assert(s.removed[0].size() == 3 and s.boards[0].defense_slots[1].card_data == card("SP-47"))
	assert(not arena.response_window_running and not s.effect_chain.is_open and s.active_player_id == 1)

func _hand_materials() -> void:
	# 规则放置后先逐张处理手牌移出触发。自动让过必须等待最后一张结算。
	var s := set_state()
	s.active_player_id = 1
	s.extra_deck[0] = [card("SP-47")]
	s.mana_zone[0] = [D,D,L,L]
	s.hand[0] = [card("S12-C03"),card("S12-C04"),card("S12-C05")]
	for i in 4: s.deck[0].append(card("S11-C07"))
	await _present(s)
	assert(s.begin_priority_window(1))
	arena._response_window("对方行动 · 移出手牌")
	await frame()
	await press(button(arena.get_node("InstantResponse"),"规则放置"),true)
	for i in 3: await press(button(arena,"移出 %d/3" % (i+1)),true)
	await press(button(arena,"攻击区1"),true)
	for left in [3,2,1]:
		await frame()
		assert(s.has_priority(0) and arena.response_window_running and arena.leave_trigger_window_open)
		assert(s.pending_leave_triggers.size() == left and not arena.has_node("InstantResponse"))
		await press(button(arena,"从手牌移出"),true)
	await frame()
	assert(s.removed[0].size() == 3 and s.hand[0].size() == 4 and s.deck[0].is_empty())
	assert(not arena.response_window_running and not s.effect_chain.is_open and s.pending_leave_triggers.is_empty())

## 交战中选三张同名结界，中途取消后重新放置。
func _combat_sp48_priority() -> void:
	var s := set_state()
	s.mana_zone[0] = [D,D,L,L,L]
	var host := UnitInstance.new(card("S12-C03"),0,1,DEF)
	assert(s.boards[0].place_unit(host,DEF,1))
	for i in 3:
		s.hand[0] = [card("S11-C03")]
		await _present(s)
		await _drag_card(arena.hand_container.get_child(0),arena.p0_def_slots[1])
		await press(button(arena,"结界于我方防2"),true)
		await frame()
	assert(s.hand[0].is_empty() and host.attached_enchantments.size() == 3)
	for i in 3:
		assert(host.attached_enchantments[i].card == card("S11-C03"))
	s.active_player_id = 1
	s.extra_deck[0] = [card("SP-48")]
	var attacker := UnitInstance.new(card("M1-04"),1,0,ATK)
	assert(s.boards[1].place_unit(attacker,ATK,0))
	await _present(s)
	var hit := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,1,null,false,true)
	assert(hit.get("awaiting_response",false) and s.current_phase == Enums.Phase.COMBAT_SUB)
	arena._response_window("战斗中 · " + attacker.card_data.card_name)
	await frame()
	assert(arena.response_window_running and s.has_priority(0))
	assert(s.effect_chain.consecutive_passes == 1 and arena.has_node("InstantResponse"))
	for cancel: bool in [true,false]:
		await press(button(arena.get_node("InstantResponse"),"规则放置"),true)
		await press(button(arena,"破坏 1/3"),true)
		await press(button(arena,"破坏 2/3"),true)
		if cancel:
			await press(button(arena,"放弃"),true)
			assert(s.has_priority(0) and s.effect_chain.consecutive_passes == 1)
			assert(host.attached_enchantments.size() == 3 and s.graveyard[0].is_empty())
			assert(s.extra_deck[0].size() == 1 and arena.response_window_running)
			assert(not arena.effect_choice_open and arena.has_node("InstantResponse"))
			continue
		await capture("battle-materials")
		await press(button(arena,"破坏 3/3"),true)
		await press(button(arena,"攻击区1"),true)
		await frame()
	assert(host.attached_enchantments.is_empty() and s.graveyard[0].count(card("S11-C03")) == 3)
	assert(s.graveyard[0].size() == 3 and s.extra_deck[0].is_empty())
	assert(s.boards[0].attack_slots[0].card_data == card("SP-48") and not s.spirit_used(0))
	assert(not arena.response_window_running and not arena.effect_choice_open)
	assert(not s.effect_chain.is_open and s.response_player == -1 and s.active_player_id == 1)
	assert(CombatResolver.resume_combat(s).success and attacker.attacks_performed_this_turn == 1)
