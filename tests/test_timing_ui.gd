extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	await _cancelled_intent()
	await _normal_attack()
	await _blade_attack()
	await _declaration_attack()
	arena.queue_free()
	await frame()
	print("PASS 本地战斗前置、两次自由时机、触屏防守与青龙偃月")
	quit()

func _start(id: String,guard: bool) -> GameState:
	var s := set_state()
	var attacker := UnitInstance.new(card(id),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	if guard:
		assert(s.boards[1].place_unit(UnitInstance.new(card("M1-03"),1,0,ATK),ATK,0))
	arena._refresh_ui()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	arena._on_direct_attack_pressed()
	await frame()
	assert(s.pending_combat.get("stage") == "before")
	return s

func _pass_prebattle(s: GameState) -> void:
	for i in 2:
		var panel := arena.get_node("InstantResponse") as Control
		assert(not panel.find_child("AutoPassResponse",true,false))
		assert(s.pending_combat.get("stage") == "before" and s.player_hp[1] == 30)
		assert("即将进入战斗阶段" in (panel.find_children("*","Label",true,false)[0] as Label).text)
		await pass_priority(s.response_player)

func _cancelled_intent() -> void:
	var s := set_state()
	var attacker := UnitInstance.new(card("M1-04"),0,0,ATK)
	assert(s.boards[0].place_unit(attacker,ATK,0))
	s.hand[1] = [card("M3-96")]
	s.deck[1] = [card("S11-C07"),card("G1-78")]
	s.mana_zone[1] = [Enums.Element.LIGHT,Enums.Element.LIGHT]
	arena._refresh_ui()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	arena._on_direct_attack_pressed()
	await frame()
	await pass_priority(0)
	assert(s.pending_combat.get("stage") == "before" and s.has_priority(1))
	await press(button(arena.get_node("InstantResponse"),"虚幻的现世"),true)
	await press(button(arena,"结算时手牌不足"),true)
	await pass_priority(0)
	await pass_priority(1)
	assert(s.current_phase == Enums.Phase.ACTION and s.pending_combat.is_empty())
	assert(not attacker.has_attacked_this_turn and s.player_hp[1] == 30)
	assert(not arena.has_node("CombatBlocker") and not arena.response_window_running)
	await press(arena.p0_atk_slots[0],true)
	await press(arena._hero_target_btn,true)
	await _pass_prebattle(s)
	for i in 4: await pass_priority(s.response_player)
	assert(attacker.attacks_performed_this_turn == 1 and s.player_hp[1] < 30)

func _normal_attack() -> void:
	var s := await _start("M1-04",true)
	await _pass_prebattle(s)
	assert(s.pending_combat.get("stage") == "first")
	while s.has_priority(0): await pass_priority(0)
	assert(s.has_priority(1))
	var panel := arena.get_node("InstantResponse")
	await press(button(panel,"防守"),true)
	assert(s.has_priority(0))
	while s.pending_combat.get("stage") == "first": await pass_priority(s.response_player)
	assert(s.pending_combat.get("stage") == "second")
	assert(arena.has_node("InstantResponse"))
	for i in 2: await pass_priority(s.response_player)
	assert(s.player_hp[1] == 30 and s.pending_combat.is_empty())
	assert(not arena.has_node("CombatBlocker"))

func _blade_attack() -> void:
	var s := await _start("M14-28",true)
	await _pass_prebattle(s)
	assert(s.pending_combat.is_empty() and s.player_hp[1] < 30)
	assert(not arena.has_node("CombatBlocker") and not arena.has_node("InstantResponse"))

func _declaration_attack() -> void:
	var s := set_state()
	s.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL,Enums.Element.NEUTRAL]
	assert(s.boards[0].place_unit(UnitInstance.new(card("S12-C09"),0,0,ATK),ATK,0))
	for slot in [1,2]:
		assert(s.boards[0].place_unit(UnitInstance.new(card("M1-90"),0,slot,ATK),ATK,slot))
	assert(s.boards[1].place_unit(UnitInstance.new(card("M1-90"),1,0,ATK),ATK,0))
	arena._refresh_ui()
	arena.selected_attacker_slot = arena.p0_atk_slots[0]
	arena._on_direct_attack_pressed()
	await frame()
	assert(not arena.has_node("EffectPicker"))
	await _pass_prebattle(s)
	assert(s.pending_combat.get("stage") == "declare")
	for target: String in ["己方攻2","己方攻3","对方攻1"]:
		await press(button(arena.get_node("EffectPicker"),target))
	assert(s.removed[0].size() + s.removed[1].size() == 3)
	for stage: String in ["first","second"]:
		for i in 2:
			assert(s.pending_combat.get("stage") == stage)
			await pass_priority(s.response_player)
	assert(s.pending_combat.is_empty())
