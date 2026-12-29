extends SceneTree
const ATTACK := Enums.ZoneType.ATTACK_ZONE
const DEFENSE := Enums.ZoneType.DEFENSE_ZONE

func _init() -> void:
	run.call_deferred()

func shot(title: String) -> void:
	var directory := OS.get_environment("EW_DUEL_SHOTS")
	if not directory.is_empty() and DisplayServer.get_name() != "headless":
		await create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(directory.path_join("ew-"+title+".png")) == OK)

func state() -> GameState:
	var s := GameState.new()
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	s.print_mode = true
	return s

func unit(s: GameState, p: int, id: String,z: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,i,z)
	assert(s.boards[p].place_unit(u,z,i))
	return u

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	for code in ["M1-41","M1-42"]:
		var s := state()
		var c := CardDatabase.get_card(code)
		s.stones[0].append(c)
		s.mana_zone[0].append(c.primary_element)
		assert(PrintDuel.stone_options(s,0,0).is_empty())
		var times := 2 if code == "M1-41" else 3
		for n in times:
			s.graveyard[0].append(c)
		var enemy := unit(s,1,"M1-07",ATTACK,0)
		unit(s,1,"M1-07",DEFENSE,0)
		var placement := PrintDuel.stone_options(s,0,0)
		assert(placement.size()==6)
		var targets := PrintDuel.resolve(placement.values()[0])
		assert(s.stones[0]==[c] and s.boards[0].attack_slots[0]==null)
		assert(not s.queue_chain_effect(0,c,"mana","未指定对象",placement.values()[0]))
		if code=="M1-42":
			assert(targets.size()==2 and str(targets.keys()[-1]).begins_with("不造成伤害"))
			for key: String in targets:
				assert(not key.begins_with("敌方防"))
		else:
			assert(targets.size()==2, "跳雷在法力区，不是场上的战魂。")
		for key: String in targets:
			if key.begins_with("敌方攻"):
				PrintDuel.resolve(targets[key])
				break
		assert(s.stones[0].is_empty() and s.mana_zone[0].is_empty())
		assert(s.boards[0].attack_slots[0].card_data==c and not s.has_summoned_spirit_this_turn)
		assert(PrintDuel.resolve(placement.values()[0]).is_empty())
		assert(enemy.is_destroyed() and s.graveyard[1].size()==1)
	var duel := state()
	var weak := unit(duel,0,"M1-07",ATTACK,0)
	weak.current_ap = 1
	var wall := unit(duel,1,"M1-77",DEFENSE,0)
	wall.current_dp = 6
	assert(BattleAI.choose_attack(duel,0,2).is_empty())
	assert(BattleAI.choose_attack(duel,0,1).kind == Enums.TargetType.DEFENSE_ZONE)
	duel.boards[1].remove_unit(DEFENSE,0)
	duel.player_hp[1] = 1
	assert(BattleAI.choose_attack(duel,0,2).kind == Enums.TargetType.PLAYER)
	print("PASS stones and tactical choices")
	var home := load("res://scenes/Home.tscn").instantiate() as Control
	home.album_path = "user://pack-check-%d.cfg" % Time.get_ticks_usec()
	root.add_child(home)
	await process_frame
	home._packs()
	for topic in home.Scans.THEMES:
		var pool: Array = home.Scans.related(topic)
		print(topic," ",pool.size())
		assert(pool.size()>=5)
		home._draw_pack(topic)
		assert(home.results.get_child_count()==5)
	await shot("theme-pack")
	DirAccess.remove_absolute(home.album_path)
	home.queue_free()
	await process_frame
	var builder: DeckBuilder = load("res://scenes/DeckBuilder.tscn").instantiate()
	root.add_child(builder)
	await process_frame
	builder.filter_type = Enums.CardType.MANA_STONE
	builder._refresh_catalog()
	await process_frame
	assert(builder._active_cards.size() == 6)
	for stone: CardData in builder._active_cards:
		assert(stone.card_type == Enums.CardType.MANA_STONE and CardDatabase.get_art_texture(stone))
	builder.extra_deck_ids.clear()
	builder._inspect_card(CardDatabase.get_card("MS-WATER"))
	assert(builder.btn_add_main.disabled and not builder.btn_add_extra.disabled)
	for n in 4: builder._on_add_to_extra_pressed()
	assert(builder.extra_deck_ids.count("MS-WATER") == 4)
	for n in 22: builder._quick_add_card(CardDatabase.get_card("MS-FIRE"))
	assert(builder.extra_deck_ids.count("MS-FIRE") == 21 and builder.extra_deck_ids.size() == 25)
	builder.filter_type = -1
	builder.series.select(builder.indexed.find("M1"))
	builder.threshold.select(4)
	builder.ordering.select(3)
	builder._refresh_catalog()
	await process_frame
	assert(builder.catalog_grid.get_child_count()>0)
	for b: Button in builder.catalog_grid.get_children():
		assert(b.tooltip_text.begins_with("M1-"))
	await shot("search")
	builder.threshold.select(0)
	# 二重命运是跨系列主题，在现行图鉴按实卡特征与卡文搜索。
	builder._mode_switch.pressed.emit()
	builder.search_edit.text = "二重命运"
	builder.search_edit.text_changed.emit("二重命运")
	await create_timer(0.55).timeout
	assert(builder._archive_mode and builder._active_scan_ids.size() >= 5)
	for id: String in preload("res://scenes/ScanArt.gd").related("二重命运"):
		assert(id in builder._active_scan_ids,"主题索引应检索到 "+id)
	var chosen_id := "M11-81"
	var index := builder._active_scan_ids.find(chosen_id)
	assert(index >= 0 and index < builder.catalog_grid.get_child_count())
	var chosen := builder.catalog_grid.get_child(index) as Button
	assert(chosen and chosen.tooltip_text.begins_with(chosen_id))
	chosen.pressed.emit()
	await process_frame
	assert(builder.preview.is_visible_in_tree() and builder.preview.texture and builder.preview.get_meta("scan") == chosen_id)
	assert(FileAccess.file_exists("res://archive/"+chosen_id+".webp"))
	var scan := CardDatabase.get_card(chosen_id)
	assert(scan and not CardData.is_catalog_card(scan))
	var zones := DeckManager.card_zone_permission(scan,builder.main_deck_ids + builder.extra_deck_ids)
	assert(builder.btn_add_main.disabled == not zones.can_main and builder.btn_add_extra.disabled == not zones.can_extra)
	await shot("pdf")
	builder.queue_free()
	await process_frame
	var arena: DuelArena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	arena.game_state = state()
	unit(arena.game_state,0,"M1-07",ATTACK,0)
	unit(arena.game_state,1,"M1-07",ATTACK,1)
	arena._refresh_ui()
	arena.ai_opponent_toggle.button_pressed = false
	arena.game_state.deck[1] = [CardDatabase.get_card("M1-07")]
	arena._run_ai_turn(0)
	var battle_windows: Array[String] = []
	var deadline := Time.get_ticks_msec() + 15000
	while arena.game_state.current_phase != Enums.Phase.END and Time.get_ticks_msec() < deadline:
		await process_frame
		var panel := arena.get_node_or_null("InstantResponse") as Control
		if not panel or arena.game_state.pending_combat.is_empty(): continue
		var player := arena.game_state.response_player
		assert(arena.game_state.has_priority(player))
		battle_windows.append("%s%d" % [arena.game_state.pending_combat.get("stage","second"),player])
		(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	assert(battle_windows == ["before0","before1","first0","first1","second0","second1"],str(battle_windows))
	assert(arena.game_state.current_phase == Enums.Phase.END)
	for p in 2:
		assert(arena.game_state.has_priority(p))
		var panel := arena.get_node("InstantResponse")
		(panel.find_child("PassPriority",true,false) as Button).pressed.emit()
	TurnSteps.pass_start_ui(arena)
	assert(not arena.ai_busy and arena.game_state.active_player_id == 1 and arena.game_state.player_hp[1]<30)
	print("PASS deck filters, scan pack, animated turn")
	var s12: Dictionary = DeckManager.get_preset_decks()["S12 · 迪亚比露（项目试玩）"]
	assert(s12.main.size() == 50)
	assert(s12.main.count("S12-C01") == 3 and s12.main.count("S12-C09") == 3 and s12.main.count("M9-64") == 3)
	assert(CardData.is_print_id("S12-C01"))
	for code: String in ["S12-C01","S12-C02","S12-C03","S12-C04","S12-C05","S12-C06","S12-C07","S12-C08","S12-C09","M9-64"]:
		var card: CardData = CardDatabase.get_card(code)
		assert(card != null and card.art_path != "")
		assert(FileAccess.file_exists(card.art_path))
	var legality := DeckManager.validate_deck(s12.main, s12.extra)
	assert(legality.errors.is_empty(), str(legality.errors))
	var print_game := GameState.new()
	PrintDuel.start(print_game, s12.main)
	assert(print_game.print_mode and print_game.deck[0].size() == 45)
	assert(print_game.deck[1].size() == 46)
	assert(print_game.hand[0].size() == 5 and print_game.hand[1].size() == 5)
	print("PASS S12 library, art, legal 50-card preset, print duel startup")
	var s12_state := state()
	s12_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var c01: CardData = CardDatabase.get_card("S12-C01")
	var c02: CardData = CardDatabase.get_card("S12-C02")
	s12_state.hand[0].append_array([c01,c02])
	var transform := PrintDuel.player_choices(s12_state,0,c01,null)
	assert(not transform.is_empty())
	var place := PrintDuel.resolve(transform.values()[0])
	assert(place.is_empty(),"C01 cost and field slot resolve atomically")
	assert(s12_state.removed[0].has(c02) and s12_state.boards[0].get_attack_units().size()+s12_state.boards[0].get_guard_units().size()==1)
	var c02_state := state()
	c02_state.mana_zone[0] = [Enums.Element.DARK,Enums.Element.DARK,Enums.Element.NEUTRAL]
	var c02_unit := unit(c02_state,0,"S12-C02",ATTACK,0)
	c02_state.hand[0].append(CardDatabase.get_card("M1-90"))
	c02_state.deck[0].append(CardDatabase.get_card("S12-C04"))
	var search := PrintDuel.activation_options(c02_state,c02_unit)
	var reveal := PrintDuel.resolve(search.values()[0])
	assert(not reveal.is_empty())
	PrintDuel.resolve(reveal.values()[0])
	assert(c02_state.hand[0].has(CardDatabase.get_card("S12-C04")))
	var c04_state := state()
	var c04_unit := unit(c04_state,0,"S12-C04",ATTACK,0)
	PrintDuel.resolve(PrintDuel.activation_options(c04_state,c04_unit).values()[0])
	assert(c04_state.player_hp[1] == 28)
	var c03: UnitInstance = unit(c04_state,1,"S12-C03",ATTACK,0)
	assert(c03.immune_to_opponent_battle_spirit_effects())
	var c07_state := state()
	var c07_unit := unit(c07_state,0,"S12-C07",ATTACK,0)
	var demon := CardDatabase.get_card("M1-96")
	c07_state.hand[0].append(demon)
	var c07_target := unit(c07_state,1,"M1-07",ATTACK,0)
	var c07_choices := PrintDuel.activation_options(c07_state,c07_unit)
	for label: String in c07_choices:
		if c07_target.card_data.card_name in label:
			PrintDuel.resolve(c07_choices[label])
			break
	assert(demon in c07_state.removed[0] and c07_target.is_destroyed())
	var c09_state := state()
	for n in 4: c09_state.mana_zone[0].append(Enums.Element.DARK)
	for n in 3: c09_state.mana_zone[0].append(Enums.Element.NEUTRAL)
	var c09_unit := unit(c09_state,0,"S12-C09",ATTACK,0)
	unit(c09_state,0,"M1-90",ATTACK,1)
	unit(c09_state,1,"M1-90",ATTACK,0)
	var c09_chain := PrintDuel.attack_trigger_options(c09_state,c09_unit)
	for step in 3:
		assert(not c09_chain.is_empty())
		c09_chain = PrintDuel.resolve(c09_chain.values()[0])
	assert(c09_state.removed[0].size()+c09_state.removed[1].size()==3)
	assert(BoardState.new().immune_to_opponent_magic_effects(unit(c09_state,1,"S12-C09",ATTACK,1)))
	assert(PrintDuel.zone_activation_options(c07_state,0,CardDatabase.get_card("S12-C07"),"field").is_empty())
	assert(PrintDuel.zone_activation_options(c07_state,0,CardDatabase.get_card("S12-C01"),"removed").is_empty())
	print("PASS S12 transform, search, direct damage, immunity, hand-cost removal")
	quit()
