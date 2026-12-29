extends SceneTree

const ATTACK := Enums.ZoneType.ATTACK_ZONE
const DEFENSE := Enums.ZoneType.DEFENSE_ZONE
const Inventory := preload("res://tests/PrintInventory.gd")

func _init() -> void:
	run.call_deferred()

func pass_priority(arena:DuelArena,player:int) -> void:
	var panel:PanelContainer = null
	for i in 64:
		await process_frame
		panel = arena.get_node_or_null("InstantResponse") as PanelContainer
		if panel and arena.game_state.response_player==player: break
	assert(panel!=null and arena.game_state.response_player==player,"P%d must receive response priority" % player)
	(panel.find_child("PassPriority",true,false) as Button).pressed.emit()

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	seed(81)
	CardDatabase.initialize()
	var count := 0
	for c: CardData in CardDatabase.get_all_cards():
		if CardData.is_print_id(c.id):
			if c.art_source != "archive" or c.has_archive_art:
				assert(ResourceLoader.exists(c.art_path) or FileAccess.file_exists(c.art_path), "missing art: %s (%s)" % [c.id, c.art_path])
			count += 1
	assert(count >= 2400)
	var presets := DeckManager.get_preset_decks()
	var invalid: Array = presets["M1 · 赤炎"].main.duplicate()
	invalid[0] = "EL-G1-BS-001"
	assert(not DeckManager.validate_deck(invalid,[]).is_legal)
	for title: String in presets:
		if not title.begins_with("M"): continue
		for game in 10:
			var state := GameState.new()
			var rival := PrintDuel.start(state,presets[title].main)
			assert(state.hand[0].size()==5 and state.hand[1].size()==5 and state.deck[0].size()==46)
			var initial := Inventory.capture(state)
			for player in 2:
				var expected := (presets[title].main if player == 0 else presets[rival].main) as Array
				assert(expected.size() == 51)
				var ids := expected.duplicate()
				if player == 1: ids.append_array(presets[rival].extra)
				var physical := {}
				for id: String in ids: physical[id] = int(physical.get(id,0))+1
				assert(physical == initial[player],Inventory.difference(physical,initial[player]))
				state.choose_opening_hand(player,BattleAI.wants_opening_redraw(state.hand[player]))
			TurnSteps.pass_start(state)
			assert(state.current_phase == Enums.Phase.ACTION)
			while not state.is_game_over and state.current_turn < 120:
				var p := state.active_player_id
				BattleAI.take_ai_turn(state,p)
				var now := Inventory.capture(state)
				for side in 2:
					var report := "conservation fail %s game=%d turn=%d side=%d" % [title,game,state.current_turn,side]
					assert(initial[side] == now[side],report+" "+Inventory.difference(initial[side],now[side]))
					assert(state.stones[side].size()+state.free_mana_count[side] == state.mana_zone[side].size(),report+" 法力石与法力记录不符")
				TurnSteps.end_turn(state)
				TurnSteps.pass_start(state)
			assert(state.is_game_over and state.winner_id in [0,1])
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.ai_opponent_toggle.button_pressed = false
	var s := GameState.new()
	arena.game_state = s
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3
	var fire := CardDatabase.get_card("M1-07")
	var spell := CardDatabase.get_card("M1-98")
	var relic := CardDatabase.get_card("M1-77")
	var pilot := CardDatabase.get_card("M1-149")
	s.hand[0] = [fire,spell,relic,pilot]
	s.mana_zone[0] = [0,0,4]
	assert(s.place_card_as_mana(0,relic) and not s.place_card_as_mana(0,pilot))
	arena._refresh_ui()
	arena._deploy_card_to_slot(fire,arena.p0_atk_slots[0])
	assert(s.player_hp[1]==30)
	assert(s.boards[0].attack_slots[0]==null and s.effect_chain.items.size()==1,"deployment must wait in the chain")
	await pass_priority(arena,1)
	await pass_priority(arena,0)
	for i in 64:
		await process_frame
		if arena.effect_choice_open: break
	var overlay := arena.get_node("EffectPicker")
	assert(overlay is ColorRect and arena.effect_choice_open)
	var targets := overlay.find_child("EffectScroll",true,false).find_children("*","Button",true,false).filter(func(node: Node) -> bool:
		var button := node as Button
		return button.is_visible_in_tree() and "对手" in button.text)
	assert(targets.size() == 1)
	targets[0].pressed.emit()
	for i in 32:
		await process_frame
		if not s.effect_chain.is_resolving: break
	assert(s.player_hp[1]==27)
	assert(not PrintDuel.deploy(s,0,pilot,ATTACK,1))
	assert(PrintDuel.cast(s,0,spell) and s.player_hp[1]==24 and s.mana_zone[0].size()==4)
	var guard := UnitInstance.new(fire,1,0,DEFENSE)
	s.boards[1].place_unit(guard,DEFENSE,0)
	arena._refresh_ui()
	var u: UnitInstance = s.boards[0].attack_slots[0]
	assert(ActionValidator.can_declare_attack(s,u,Enums.TargetType.PLAYER,0)==Enums.ActionResult.FAIL_GUARD_BLOCKED)
	arena._on_slot_clicked(arena.p0_atk_slots[0])
	arena._on_slot_clicked(arena.p1_def_slots[0])
	for stage: String in ["before","first","second"]:
		for player in 2:
			await process_frame
			assert(not s.pending_combat.is_empty() and s.pending_combat.get("stage","second") == stage)
			assert(s.player_hp[1] == 24)
			await pass_priority(arena,player)
	await process_frame
	assert(s.player_hp[1]==23 and s.graveyard[1].has(fire) and s.graveyard[0].has(fire))
	s.has_summoned_spirit_this_turn = false
	assert(PrintDuel.deploy(s,0,pilot,ATTACK,1))
	var options := PrintDuel.activation_options(s,s.boards[0].attack_slots[1])
	# 601.4。旧场景仍选原格，还能选择其他任一空位。
	assert(options.size()==6)
	var selected := ""
	for label: String in options:
		if label.ends_with("攻击区2"): selected = label
	assert(not selected.is_empty())
	PrintDuel.resolve(options[selected])
	assert(s.stones[0][0]==pilot and s.boards[0].attack_slots[1].card_data==relic)
	var machine := UnitInstance.new(CardDatabase.get_card("M8-32"),0,1,DEFENSE)
	s.boards[0].place_unit(machine,DEFENSE,1)
	s.deck[0] = [fire,spell]
	PrintDuel.activate(s,machine)
	PrintDuel.activate(s,machine)
	assert(s.deck[0].size()==1)
	machine.take_damage(2)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.is_game_over and s.winner_id==0 and machine.current_dp==machine.max_dp)
	arena.queue_free()
	await process_frame
	print("PASS prints, 90 AI duels, scene targets, triggered and activated effects")
	quit()
