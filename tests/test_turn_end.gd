extends "res://tests/test_feedback_ui.gd"

## 复用实机场景和鼠标/触屏输入。每次交接都经过真正的卡牌、目标及让过按钮。
const Responses := preload("res://core/PrintResponse.gd")

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	set_meta("auto_rival",true)
	set_meta("difficulty",0)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	_repeated_chains()
	_delayed_cards()
	for owner in 2:
		await _two_players(owner)
	await _p3_spells()
	await _field_activation()
	await _rule_responses()
	await _rampage_before_end_response()
	await _trigger_before_cleanup()
	for mode: String in [DuelRules.CLASSIC,DuelRules.MODERN]:
		await _adjust_hand(mode)
	await _ai_end()
	arena.queue_free()
	await frame()
	print("PASS turn-end priority, real clicks and touches, cleanup, AI and next turn")
	quit()

func _state(owner: int = 0) -> GameState:
	var s := set_state()
	s.active_player_id = owner
	s.current_turn = 3+owner
	for p in 2:
		s.deck[p] = [card("M1-07"),card("M1-08"),card("M1-09")]
	return s

func _repeated_chains() -> void:
	var s := _state()
	var quake := card("M1-122")
	s.hand[0] = [quake]
	s.mana_zone[0] = [3,3,3]
	s.deck[0].clear()
	s.next_turn()
	for i in 40:
		s.deck[0].append(quake)
		var choices: Dictionary = Responses.options(s,0)[quake]
		assert(s.queue_chain_effect(0,quake,"hand",choices.keys()[0],choices.values()[0]))
		s.next_turn()
		s.start_turn()
		assert(s.current_phase == Enums.Phase.END and s.has_priority(1))
		assert(not s.pass_response_priority(0) and s.effect_chain.consecutive_passes == 0)
		assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(s.has_priority(0) and s.current_turn == 3 and s.hand[0] == [quake])
		assert(s.deck[0].is_empty() and s.graveyard[0].size() == i+1)
	assert(not s.can_use_free_mana(0) and not s.place_card_as_mana(0,quake))
	s.pass_response_priority(0)
	s.next_turn()
	assert(s.has_priority(1) and s.effect_chain.consecutive_passes == 1)
	s.pass_response_priority(1)
	assert(s.current_phase == Enums.Phase.TURN_START and s.has_priority(1) and s.current_turn == 4)
	print("PASS 40 consecutive chains and two passes on an empty chain")

func _delayed_cards() -> void:
	var s := _state()
	var firefly := card("G1-07")
	for p in 2:
		s.mana_zone[p] = [0,1,2,3,4,5,6]
		s.hand[p] = [firefly]
	s.next_turn()
	for p in 2:
		var opts: Dictionary = Responses.options(s,p)[firefly]
		assert(s.queue_chain_effect(p,firefly,"hand","萤火虫",opts["防守区 1"]))
	s.pass_response_priority(0)
	assert(s.pass_response_priority(1))
	for i in 2:
		assert(PrintDuel.resolve(s.pop_chain_effect().effect).is_empty())
	s.finish_chain_resolution()
	s.leave_field(s.boards[1].defense_slots[0],s.graveyard[1])
	s.pass_response_priority(0)
	assert(s.hand[0].is_empty() and s.hand[1].is_empty())
	s.pass_response_priority(1)
	assert(s.hand[0] == [card("M1-07")] and s.hand[1] == [card("M1-07")])
	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	assert(s.hand[0].size() == 1 and s.hand[1].size() == 2)
	s = _state()
	s.mana_zone[0] = [0,1,2,3,4,5,6]
	var meeting := card("G1-08")
	s.hand[0] = [meeting,firefly]
	s.next_turn()
	var choices: Dictionary = Responses.options(s,0)[meeting]
	assert(s.queue_chain_effect(0,meeting,"hand","命运的相会",choices.values()[0]))
	s.pass_response_priority(1)
	assert(s.pass_response_priority(0))
	# 303.4.b。手牌中的战魂和空位在命运的相会结算时选择。
	var places := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(places.size() == 6 and firefly in s.hand[0] and s.boards[0].face_up_units().is_empty())
	PrintDuel.resolve(places.values()[0])
	s.finish_chain_resolution()
	assert(s.boards[0].face_up_units().size() == 1 and s.removed[0].is_empty())
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	assert(s.removed[0] == [firefly] and s.hand[0].is_empty())
	s = _state()
	s.mana_zone[0] = [0,1,2,3,4,5,6]
	s.hand[0] = [card("SA-50")]
	assert(PrintDuel.deploy(s,0,card("SA-50"),ATK,0))
	assert(s.hand[0].is_empty() and s.deck[0].size() == 3)
	TurnSteps.end_turn(s)
	assert(s.hand[0] == [card("M1-07")])
	s = _state()
	s.deck[1].clear()
	s.schedule_end_draw(1)
	s.next_turn()
	s.pass_response_priority(0)
	assert(not s.is_game_over)
	s.pass_response_priority(1)
	assert(s.is_game_over and s.winner_id == 0 and s.current_turn == 3)
	print("PASS delayed draws for both players, leaving play and temporary placement")

func _pick(label: String,touch: bool = false) -> void:
	var panel := arena.get_node_or_null("InstantResponse")
	if not panel: panel = arena.get_child(-1)
	await press(button(panel,label),touch)

func _two_players(owner: int) -> void:
	var s := _state(owner)
	var other := 1-owner
	for p in 2:
		s.mana_zone[p] = [0,0,0]
		s.hand[p] = [card("M1-04"),card("M1-07"),card("M1-04")]
	arena._refresh_ui()
	await press(arena.btn_end_turn,owner==1)
	assert(s.current_phase == Enums.Phase.END and s.has_priority(owner))
	await _pick("爆锤力士",true)
	var status := arena.get_node("InstantResponse").find_child("PriorityStatus",true,false) as Label
	assert("不是瞬间" in status.text and s.has_priority(owner))
	await pass_priority(owner)
	await _pick("炎马斥候",true)
	await _pick("放弃",true)
	assert(s.has_priority(other) and s.effect_chain.consecutive_passes == 1)
	for p: int in [other,owner]:
		assert(s.has_priority(p))
		await _pick("炎马斥候",p==1)
		await _pick("防守区 1",p==1)
		assert(s.boards[p].defense_slots[0] == null and s.effect_chain.consecutive_passes == 0)
	assert(s.effect_chain.items.size() == 2)
	await pass_priority(other)
	await pass_priority(owner)
	for p in 2: assert(s.boards[p].defense_slots[0].card_data == card("M1-04"))
	assert(s.current_phase == Enums.Phase.END and s.has_priority(owner) and s.current_turn == 3+owner)
	await pass_priority(owner)
	await pass_priority(other)
	assert(s.current_phase == Enums.Phase.TURN_START and s.has_priority(other))
	assert(s.hand[other].size() == 2 and not arena.has_node("TurnEndBlocker"))
	# 抽牌之前，下一位回合玩家和对手也都能选择目标并宣告。
	for p: int in [other,owner]:
		await _pick("炎马斥候",p==0)
		await _pick("攻击区 1",p==0)
	await pass_priority(other)
	await pass_priority(owner)
	for p in 2: assert(s.boards[p].attack_slots[0].card_data == card("M1-04"))
	assert(s.hand[other].size() == 1 and s.has_priority(other))
	await pass_priority(other)
	await pass_priority(owner)
	assert(s.current_phase == Enums.Phase.ACTION and s.hand[other].size() == 2)
	assert(not arena.response_window_running and not arena.has_node("TurnStartBlocker"))
	print("PASS P%d end and next start, both seats played and selected targets" % owner)

func _p3_spells() -> void:
	var s := _state(1)
	s.hand[0] = [card("P3-S38"),card("P3-X35")]
	s.mana_zone[0] = [2,2,2,2]
	var strategist := UnitInstance.new(card("P3-S07"),0,0,ATK)
	var monkey := UnitInstance.new(card("P3-X01"),0,1,ATK)
	var immune := UnitInstance.new(card("M3-47"),1,0,ATK)
	var hidden := UnitInstance.new(card("M13-14"),1,0,DEF)
	hidden.face_down = true
	for u: UnitInstance in [strategist,monkey,immune,hidden]:
		assert(s.boards[u.owner_id].place_unit(u,u.current_zone,u.slot_index))
	arena._refresh_ui()
	await press(arena.btn_end_turn,true)
	await pass_priority(1)
	await _pick("借刀杀人",true)
	await _pick("周瑜攻击力",true)
	await both_pass()
	assert(immune.current_dp == 1 and s.graveyard[0] == [card("P3-S38")])
	await both_pass()
	assert(s.current_phase == Enums.Phase.TURN_START and immune.current_dp == 4)
	await _pick("大闹天宫",true)
	await _pick("移出此卡",true)
	await both_pass()
	assert(s.removed[0] == [card("P3-X35")] and s.graveyard[1] == [immune.card_data])
	assert(hidden.face_down and hidden.current_dp == hidden.max_dp and s.hand[0].is_empty())
	await pass_priority(0)
	await pass_priority(1)
	assert(s.current_phase == Enums.Phase.ACTION and s.hand[0].size() == 1)
	print("PASS touch P3-S38 at opponent end and P3-X35 before draw")

func _field_activation() -> void:
	var s := _state(1)
	var unit := UnitInstance.new(card("S12-C04"),0,0,ATK)
	assert(s.boards[0].place_unit(unit,ATK,0))
	unit.current_dp -= 1
	unit.temporary_ap_bonus = 2
	unit.current_ap += 2
	var attack := unit.current_ap
	arena._refresh_ui()
	await press(arena.btn_end_turn)
	await pass_priority(1)
	await _pick("起动效果",true)
	await _pick("起动 · 对方受到2点暗伤",true)
	assert(s.player_hp[1] == 30 and s.effect_chain.items.size() == 1)
	await both_pass()
	assert(s.player_hp[1] == 28 and s.has_priority(1))
	assert(unit.current_dp == unit.max_dp-1 and unit.current_ap == attack)
	await both_pass()
	assert(s.has_priority(0) and unit.current_dp == unit.max_dp and unit.current_ap == attack-2)
	await pass_priority(0)
	await pass_priority(1)
	print("PASS field activation, response and cleanup order")

func _rule_responses() -> void:
	var s := _state()
	s.mana_zone[1] = [5,5,6]
	s.hand[1] = [card("S12-C01"),card("S12-C04")]
	s.add_stone(0,card("M9-11"))
	s.hand[0] = [card("M9-13")]
	arena._refresh_ui()
	await press(arena.btn_end_turn)
	await pass_priority(0)
	await _pick("手牌规则")
	await _pick("手牌→攻1")
	await _pick("规则触发")
	assert(s.has_priority(1) and s.effect_chain.items.is_empty() and s.effect_chain.consecutive_passes == 0)
	assert(s.hand[1] == [card("M1-07")])
	await pass_priority(1)
	await _pick("立即结算",true)
	await _pick("天同",true)
	assert(s.has_priority(0) and s.hand[0] == [card("M1-07")] and s.effect_chain.consecutive_passes == 0)
	await pass_priority(0)
	assert(s.current_phase == Enums.Phase.END)
	await pass_priority(1)
	await both_pass()
	print("PASS hand and mana rules keep priority and invalidate the previous pass")

func _rampage_before_end_response() -> void:
	for owner in 2:
		var s := _state(owner)
		var spell := card("KS-86")
		var unit := UnitInstance.new(card("M2-118"),owner,0,ATK)
		assert(s.boards[owner].place_unit(unit,ATK,0))
		s.hand[owner] = [spell]
		s.mana_zone[owner] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.FIRE]
		var actions := PrintDuel.player_choices(s,owner,spell,null)
		assert(actions.size() == 1)
		PrintDuel.resolve(actions.values()[0])
		assert(unit.current_ap == 7 and s.boards[owner].attack_slots[0] == unit)
		arena._refresh_ui()
		await press(arena.btn_end_turn,owner == 1)
		assert(unit.card_data in s.graveyard[owner] and s.hand[owner].is_empty())
		assert(arena.leave_trigger_window_open and not arena.has_node("InstantResponse"))
		await _pick("卡牌效果离场",owner == 1)
		assert(s.hand[owner] == [card("M1-07")] and s.pending_leave_triggers.is_empty())
		assert(s.current_phase == Enums.Phase.END and s.has_priority(owner))
		await pass_priority(owner)
		await pass_priority(1-owner)
		await pass_priority(1-owner)
		await pass_priority(owner)
	print("PASS KS-86 resolves leave triggers before the end response on both seats")

func _trigger_before_cleanup() -> void:
	var s := _state(1)
	s.rules = DuelRules.new(DuelRules.MODERN)
	var unit := UnitInstance.new(card("M1-36"),1,0,ATK)
	assert(s.boards[1].place_unit(unit,ATK,0))
	s.used["destroy_at_end_%d" % unit.get_instance_id()] = true
	for i in 8: s.hand[1].append(card("M1-07"))
	arena._refresh_ui()
	await press(arena.btn_end_turn)
	await both_pass()
	assert(s.current_phase == Enums.Phase.END_EFFECTS and s.active_player_id == 1)
	assert(not s.has_priority(1) and not s.begin_priority_window(0))
	assert(s.graveyard[1] == [unit.card_data] and s.hand[1].size() == 8)
	await _pick("离场触发 · 抽一张牌")
	assert(s.current_phase == Enums.Phase.HAND_ADJUST and s.hand[1].size() == 9)
	await press(button(arena.get_node("HandAdjustment"),"爆锤力士"))
	assert(s.has_priority(0) and s.hand[1].size() == 8 and s.pending_leave_triggers.is_empty())
	await pass_priority(0)
	await pass_priority(1)
	print("PASS resolve leave trigger before hand adjustment and handoff")

func _adjust_hand(mode: String) -> void:
	var s := _state()
	s.rules = DuelRules.new(mode)
	var limit := 7 if mode == DuelRules.CLASSIC else 8
	s.mana_zone[0] = [4,4]
	for i in 9:
		s.hand[0].append(card("M1-07"))
		s.hand[1].append(card("M1-07"))
	s.hand[0].append(card("M1-84"))
	arena._refresh_ui()
	await press(arena.btn_end_turn)
	await pass_priority(0)
	await pass_priority(1)
	assert(s.current_phase == Enums.Phase.HAND_ADJUST and s.active_player_id == 0)
	assert(not s.adjust_hand(1,0) and not s.adjust_hand(0,10))
	var panel := arena.get_node("HandAdjustment")
	assert(not panel.find_child("PassPriority",true,false))
	assert("手牌上限 %d 张" % limit in panel.find_child("PriorityStatus",true,false).text)
	var scroll := panel.find_child("ResponseScroll",true,false) as ScrollContainer
	await press(panel.find_child("NextCards",true,false),true)
	await press(panel.find_child("NextCards",true,false),true)
	assert(scroll.scroll_horizontal > 0)
	await press(button(panel,"原型工程机兵"),true)
	assert(s.graveyard[0] == [card("M1-84")] and s.pending_leave_triggers.is_empty())
	assert(s.active_player_id == 0 and s.boards[0].face_up_units().is_empty())
	for i in 9-limit:
		await press(button(arena.get_node("HandAdjustment"),"爆锤力士"))
	assert(s.hand[0].size() == limit and s.hand[1].size() == 9 and s.has_priority(1))
	await both_pass()
	print("PASS active player trims to %d without discard triggers" % limit)

func _ai_end() -> void:
	var s := _state(1)
	s.mana_zone[0] = [0,0,0]
	s.hand[0] = [card("M1-04")]
	arena.ai_opponent_toggle.button_pressed = true
	arena._refresh_ui()
	arena._run_ai_turn(1)
	for i in 120:
		await process_frame
		if s.has_priority(0): break
	assert(s.has_priority(0) and s.current_phase == Enums.Phase.END and arena.ai_busy)
	await _pick("炎马斥候",true)
	await _pick("防守区 1",true)
	await pass_priority(0)
	assert(s.boards[0].defense_slots[0] and s.current_phase == Enums.Phase.END)
	await pass_priority(0)
	assert(s.current_phase == Enums.Phase.TURN_START and s.hand[0].is_empty())
	await pass_priority(0)
	assert(s.current_phase == Enums.Phase.ACTION and not arena.ai_busy and s.hand[0].size() == 1)
