extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
var s := GameState.new()
var arena: DuelArena

func _init() -> void:
	run.call_deferred()

func card(n: int) -> CardData:
	return CardDatabase.get_card("M1-%02d" % n)

func place(n: int,side: int,zone: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(card(n),side,i,zone)
	assert(s.boards[side].place_unit(u,zone,i))
	return u

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://" + name + ".png")

func choose(label: String) -> void:
	var overlay := arena.get_child(-1)
	for node: Node in overlay.find_children("*","Button",true,false):
		var button := node as Button
		if button.text.contains(label):
			button.pressed.emit()
			return
	assert(false,"missing " + label)

func pass_chain() -> void:
	assert(s.effect_chain.items.size() == 1)
	for player in [1,0]:
		await process_frame
		assert(s.response_player == player)
		choose("让过优先权")
	await process_frame

func select_spell(n: int) -> void:
	for v: CardView in arena.hand_container.get_children():
		if v.card_data == card(n):
			arena._on_hand_card_selected(v)
			assert(arena.btn_direct_attack.visible)
			arena.btn_direct_attack.pressed.emit()
			return
	assert(false,"missing card")

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	arena.ai_opponent_toggle.button_pressed = false
	arena.game_state = s
	s.current_turn = 11
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.has_placed_mana_this_turn = true
	s.has_summoned_spirit_this_turn = true
	s.deck[0] = [card(80),card(83),card(76)]
	s.hand[0] = [card(132),card(133),card(81)]
	for n: int in [149,65,66,67,68]:
		s.add_stone(0,card(n))
	s.graveyard[0] = [card(77)]
	place(75,0,ATK,0)
	place(9,1,DEF,0)
	arena._refresh_ui()
	await process_frame
	select_spell(132)
	choose("放弃")
	assert(s.hand[0].has(card(132)) and s.stones[0].size()==5)
	await process_frame
	select_spell(132)
	choose("萨卡")
	assert(s.stones[0].size() == 5 and card(132) not in s.hand[0] and s.effect_chain.has_pending(card(132)))
	await pass_chain()
	assert(s.stones[0].size()==4 and s.hand[0].has(card(149)) and s.deck[0].size()==1)
	await capture("M1-recover")
	choose("乌玛")
	await process_frame
	assert(s.stones[0].size()==5 and s.stones[0].back()==card(80) and s.has_placed_mana_this_turn)
	await process_frame
	select_spell(133)
	await capture("M1-revive")
	choose("防守区 2")
	assert(s.boards[0].defense_slots[1] == null)
	await pass_chain()
	assert(s.boards[0].defense_slots[1].card_data==card(77) and s.deck[0].is_empty() and not s.is_game_over)
	assert(s.has_summoned_spirit_this_turn and not s.graveyard[0].has(card(77)))
	arena._on_slot_clicked(arena.p0_atk_slots[0])
	arena._on_slot_clicked(arena.p1_def_slots[0])
	# 苍雷从墓地进场后能在伤害前起动，仍须先走前置和防守两个时机。
	for stage: String in ["before","first","second"]:
		for player in 2:
			await process_frame
			assert(not s.pending_combat.is_empty() and s.pending_combat.get("stage","second") == stage)
			assert(s.response_player == player and s.player_hp[1] == 30)
			var panel := arena.get_node("InstantResponse")
			(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	await process_frame
	assert(s.pending_combat.is_empty())
	assert(s.player_hp[1]==28) # 4 攻突袭击破 2 防，溢出两点。
	assert(s.removed[1]==[card(9)] and not s.graveyard[1].has(card(9)))
	arena._show_pile(0,true)
	await capture("M1-stones")
	arena.get_child(-1).queue_free()
	s.hand[0] = [card(102),card(103),card(105),card(112),card(122),card(98),card(118)]
	s.mana_zone[0] = [0,0,1,1,2,2,3,3]
	var target := place(75,1,ATK,1)
	place(3,1,ATK,2)
	var outside := place(3,1,DEF,0)
	var choices := PrintDuel.player_choices(s,0,card(102),null)
	PrintDuel.resolve(choices.values()[0])
	assert(outside.current_dp==3 and target.current_dp==1 and s.graveyard[1].has(card(3)))
	assert(PrintDuel.cast(s,0,card(105),target) and s.removed[1].has(card(75)))
	assert(not PrintDuel.cast(s,0,card(112),target))
	var other := place(76,1,ATK,1)
	var before := other.current_dp
	s.hand[0].append(card(105))
	assert(PrintDuel.cast(s,0,card(105),other))
	# 不破的护盾(2)使极寒冰枪只命中一点。826.1 的后段没有登记，仍能回手。
	assert(other.current_dp == before-1 and not s.exile_on_leave.has(other))
	assert(PrintDuel.cast(s,0,card(112),other))
	assert(not s.removed[1].has(card(76)) and s.hand[1].has(card(76)))
	PrintDuel.resolve(PrintDuel.player_choices(s,0,card(98),null).values()[1])
	PrintDuel.resolve(PrintDuel.player_choices(s,0,card(118),outside).values()[1])
	assert(s.player_hp[0]==23 and s.hand[1].has(card(3)))
	assert(s.pending_unit_damage_triggers.is_empty())
	PrintDuel.resolve(PrintDuel.player_choices(s,0,card(103),null).values()[0])
	assert(s.player_hp[1]==26 and s.used.has("silence1"))
	s.boards[1].formation_slot = card(144)
	PrintDuel.resolve(PrintDuel.player_choices(s,0,card(122),null).values()[0])
	# 白皮书 206.5.f。阵型被效果移动时移出游戏。
	assert(s.removed[1].has(card(144)) and not s.graveyard[1].has(card(144)))
	assert(s.is_game_over and s.winner_id==1)
	s = GameState.new()
	s.print_mode = true
	s.current_turn = 5
	s.current_phase = Enums.Phase.ACTION
	s.deck[0] = [card(9),card(75)]
	s.deck[1] = [card(3)]
	var shaman := place(5,0,DEF,2)
	var inspect := PrintDuel.entry_options(s,shaman)
	assert(inspect.size()==2 and inspect.keys()[-1].begins_with("不发动"))
	var search := PrintDuel.resolve(inspect.values()[0])
	assert(search.size()==1)
	PrintDuel.resolve(search.values()[0])
	assert(s.deck[0]==[card(75)] and s.graveyard[0]==[card(9)])
	var thunder := place(77,0,ATK,0)
	var ally := place(7,0,ATK,1)
	place(7,1,DEF,1)
	var buff := PrintDuel.activation_options(s,thunder)
	var allies := buff.keys().filter(func(label: String) -> bool: return ("己方攻2 · "+ally.card_data.card_name) in label)
	assert(allies.size() == 1)
	PrintDuel.resolve(buff[allies[0]])
	assert(ally.strikes_first() and PrintDuel.activation_options(s,thunder).is_empty())
	var combat := CombatResolver.resolve_combat(s,ally,Enums.TargetType.DEFENSE_ZONE,1)
	assert(combat.success and combat.defender_destroyed and not combat.attacker_destroyed)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not ally.strikes_first() and thunder.strikes_first())
	s = GameState.new()
	s.print_mode = true
	s.current_turn = 5
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 1
	var attacker := UnitInstance.new(card(4),1,0,ATK)
	var hot_guard := UnitInstance.new(card(3),0,0,DEF)
	assert(s.boards[1].place_unit(attacker,ATK,0) and s.boards[0].place_unit(hot_guard,DEF,0))
	arena.game_state = s
	arena._refresh_ui()
	var hot_combat := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,0)
	assert(hot_combat.success and s.pending_unit_damage_triggers.size()==1)
	arena._resolve_damage_trigger_window()
	await process_frame
	choose("对手玩家")
	await process_frame
	assert(s.player_hp[1]==29 and s.pending_unit_damage_triggers.is_empty())
	var leave_state := GameState.new()
	leave_state.print_mode = true
	leave_state.current_turn = 7
	leave_state.current_phase = Enums.Phase.ACTION
	var leaver := UnitInstance.new(card(36),0,0,ATK)
	assert(leave_state.boards[0].place_unit(leaver,ATK,0))
	var leave_draw := card(5)
	leave_state.deck[0] = [leave_draw]
	leave_state.leave_field(leaver,leave_state.graveyard[0])
	arena.game_state = leave_state
	arena._refresh_ui()
	arena._resolve_leave_trigger_window()
	await process_frame
	choose("抽一张牌")
	await process_frame
	assert(leave_state.hand[0].has(leave_draw) and leave_state.pending_leave_triggers.is_empty())
	arena.queue_free()
	await process_frame
	print("PASS M1 spells, recovery, revival, banishment and UI")
	quit()
