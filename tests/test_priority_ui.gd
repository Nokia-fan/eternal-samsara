extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	await _formation("M1-145")
	await _formation("G2-257")
	await _formation("WD-96")
	await _first_strike(true)
	await _first_strike(false)
	await _damage_window(true)
	await _damage_window(false)
	arena.queue_free()
	await frame()
	quit()

func _formation(id: String) -> void:
	var s := set_state()
	var form := card(id)
	s.extra_deck[0] = [form]
	var foe := UnitInstance.new(card("M1-08"),1,0,ATK)
	assert(s.boards[1].place_unit(foe,ATK,0))
	assert(s.boards[0].place_unit(UnitInstance.new(card("M1-21"),0,0,ATK),ATK,0))
	assert(s.boards[0].place_unit(UnitInstance.new(card("M1-79"),0,0,DEF),DEF,0))
	for side in 2:
		for i in 8: s.deck[side].append(card("M1-07"))
	arena._refresh_ui()
	await frame()
	await press(arena.pile_buttons[2],true)
	await create_timer(0.32).timeout
	await press(button(arena.get_node("PileView"),"使用阵型"),true)
	if id in ["M1-145","G2-257"]:
		await press(button(arena.get_node("EffectPicker"),"使用阵型"),true)
	assert(s.boards[0].formation_slot == null and s.effect_chain.items.size() == 1)
	await both_pass()
	assert(s.boards[0].formation_slot == form and s.extra_deck[0].is_empty())
	await press(arena.foundations[0].get_node("FieldPreview"),true)
	assert(arena.inspected_card == form and arena.inspected_zone == "formation")
	var shot := button(arena.activation_panel,foe.card_data.card_name)
	# 我方的候选较多时，对方战魂的按钮可能完全位于裁切区外。
	await frame()
	arena.activation_scroll.ensure_control_visible(shot)
	await frame()
	assert(arena.activation_scroll.get_global_rect().has_point(shot.get_global_rect().get_center()))
	await press(shot,true)
	assert(s.effect_chain.items.size() == 1 and foe in s.boards[1].face_up_units())
	assert(s.effect_chain.items[0].source_zone == "formation")
	await both_pass()
	assert(s.removed[0] == [form] and s.boards[0].formation_slot == null)
	assert(foe.card_data in s.graveyard[1])
	print("PASS ",id," 触控额外卡组使用阵型、双方让过、场上阵型选择对方战魂、射击进墓")

func _pass_combat_windows(s: GameState) -> void:
	for stage: String in ["before","first","second"]:
		for side in 2:
			assert(s.pending_combat.get("stage") == stage,stage)
			await pass_priority(s.response_player)

func _first_strike(save: bool) -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M13-40"),0,0,ATK)
	var defender := UnitInstance.new(card("M14-40"),1,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	assert(s.boards[1].place_unit(defender,ATK,0))
	s.mana_zone[1] = [Enums.Element.EARTH,Enums.Element.EARTH,Enums.Element.NEUTRAL]
	assert(not DamageResolver.deal(s,defender,5))
	arena.log_text.clear()
	arena._refresh_ui()
	await frame()
	arena._resolve_player_attack(arena.p0_atk_slots[0],Enums.TargetType.ATTACK_ZONE,0)
	await frame()
	await _pass_combat_windows(s)
	var picker: Node = arena.get_node_or_null("EffectPicker")
	assert(picker)
	assert("战斗结算" not in arena.log_text.get_parsed_text())
	await press(button(picker,"无效此次破坏" if save else "不发动"),true)
	await frame()
	var log_lines := arena.log_text.get_parsed_text()
	assert(("承受 %d 点反击" % (9 if save else 0)) in log_lines,log_lines)
	assert(("敌方单位被击破" in log_lines) != save)
	assert(("己方单位被击破" in log_lines) == save)
	assert((attacker.card_data in s.graveyard[0]) == save)
	assert((defender.card_data in s.graveyard[1]) != save)
	print("PASS 先攻破坏选择后记录实际反击与击破，选择保护 ",save)

func _touch_effect(label: String) -> void:
	await frame()
	var option := button(arena,label)
	var scroll := option.find_parent("EffectScroll") as ScrollContainer
	if scroll:
		scroll.ensure_control_visible(option)
		await frame()
	await press(option,true)
	await frame()

func _damage_window(arm: bool) -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M1-77"),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	for id: String in ["MS-WIND","MS-WIND","MS-WATER","MS-WATER"]: s.add_stone(1,card(id))
	if arm:
		s.hand[1] = [card("SP-21")]
		s.graveyard[1] = [card("KS-34")]
	else:
		var guard := UnitInstance.new(card("M14-18"),1,2,ATK)
		guard.face_down = true
		assert(s.boards[1].place_unit(guard,ATK,2))
		s.extra_deck[1] = [card("M14-19")]
		s.graveyard[1] = [card("SP-155")]
		s.deck[1] = [card("M1-08")]
	arena.log_text.clear()
	arena._refresh_ui()
	await frame()
	arena._resolve_player_attack(arena.p0_atk_slots[0],Enums.TargetType.PLAYER,0)
	await frame()
	# 苍雷可以在战斗时点起动先攻。依次让过前置优先权和两次自由时机，再进入防伤。
	await _pass_combat_windows(s)
	assert(s.player_hp[1]==30 and "直击" not in arena.log_text.get_parsed_text())
	if arm:
		await _touch_effect("永生之鞘 · 墓地")
		await _touch_effect("防守区2")
		assert(s.player_hp[1]==30 and s.hand[1].size()==1)
		await _touch_effect("对方承受 4 点")
		assert(s.boards[1].defense_slots[1].attached_arms.size()==1)
		assert(s.player_hp[1]==29 and s.player_hp[0]==26 and "直击 1 点" in arena.log_text.get_parsed_text())
	else:
		await _touch_effect("翻开攻击区")
		await _touch_effect("移出洛克")
		await _touch_effect("沧龙进入防守区 1")
		await _touch_effect("破坏攻1")
		assert(s.player_hp[1]==30 and s.hand[1]==[card("M1-08")] and card("M1-77") in s.graveyard[0])
	assert(s.pending_leave_triggers.is_empty() and not arena.effect_choice_open and not arena.leave_trigger_window_open)
	print("PASS 双人触控伤害前选择、结算后更新战报 ",arm)
