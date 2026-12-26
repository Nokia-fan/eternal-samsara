extends "res://tests/test_feedback_ui.gd"
## 根据修复版本，构造受控场面并通过实际对战节点的按钮操作。全程离线。
func _unit(s: GameState, name_id: String, p: int, z: Enums.ZoneType) -> UnitInstance:
	var u := UnitInstance.new(card(name_id),p,0,z)
	u.entered_turn = 1
	assert(s.boards[p].place_unit(u,z,0))
	return u

func _step(p: int, cid: String, label: String) -> void:
	await frame()
	var panel: Control = arena.get_node("InstantResponse")
	assert(panel and arena.game_state.response_player == p)
	for b: Button in panel.find_children("*","Button",true,false):
		if b.text.begins_with(card(cid).card_name+"\n"):
			await press(b)
			await press(button(arena.get_node("EffectPicker"),label))
			print("Added ",cid," ",arena._effect_chain_summary())
			return
	assert(false, "response missing "+cid)

func run() -> void:
	seed(1226)
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	await press(button(arena.get_node("OpeningHand"),"保留手牌"))
	TurnSteps.pass_start_ui(arena)
	for cid: String in ["M8-19","M8-22","M13-37"]:
		var st := set_state()
		st.current_turn = 7
		arena.log_text.clear()
		st.deck[0] = [card("M1-07"),card("M1-03")]
		st.deck[1] = [card("M1-04"),card("M1-01")]
		_unit(st,cid,0,ATK)
		var key := ""
		match cid:
			"M8-19":
				_unit(st,"M1-03",1,DEF)
				_unit(st,"M1-06",1,ATK)
				st.mana_zone[0] = [1,1,0]
				key = "破坏岳飞 · 我方玩家"
			"M8-22":
				st.player_hp[0] = 14
				st.mana_zone[0] = [1,1,0,0]
				st.graveyard[0] = [card("M8-19")]
				key = "替换"
			"M13-37":
				st.hand[0] = [card("M10-17")]
				st.mana_zone[0] = [4,4]
				key = "展示手牌中的战魂"
		arena._refresh_ui()
		await frame()
		await press(arena.p0_atk_slots[0])
		await capture(cid+"-before")
		await press(button(arena.activation_panel,key))
		await both_pass()
		await frame()
		if cid=="M13-37":
			await press(button(arena.get_node("EffectPicker"),"赵云"))
			await frame()
		if arena.inspected_card: arena._show_journal()
		await capture(cid+"-after")
		print("RESULT ",cid," hp=",st.player_hp," hand=",st.hand[0].size()," enemyGY=",st.graveyard[1].size()," allies=",st.boards[0].face_up_units().size()," log=",arena.log_text.get_parsed_text().strip_edges())
		assert(st.boards[0].face_up_units().size()==(0 if cid=="M8-19" else 1))
		match cid:
			"M8-19": assert(st.graveyard[1].is_empty() and st.graveyard[0]==[card("M8-19")])
			"M8-22": assert(st.player_hp[0]==24)
			"M13-37": assert(st.player_hp[1]==30 and st.boards[0].attack_slots[0].current_ap==10)
	var s := set_state()
	s.current_turn = 7
	arena.log_text.clear()
	s.hand[0] = [card("M1-122"),card("M1-01")]
	s.hand[1] = [card("M1-04"),card("G1-55")]
	s.mana_zone[0] = [3,3,0,0]
	s.mana_zone[1] = [4,4,0]
	s.deck[0] = [card("M1-07"),card("M1-03")]
	s.deck[1] = [card("M1-06"),card("M1-03")]
	assert(s.boards[0].place_magic(card("M1-140"),0))
	arena._refresh_ui()
	await frame()
	var spell := card("M1-122")
	var options := PrintDuel.player_choices(s,0,spell,null)
	assert(arena._queue_chain_callable(spell,options.keys()[0],options.values()[0],0,"hand"))
	await _step(1,"M1-04","防守区 1")
	await _step(0,"M1-01","防守区 1")
	await _step(1,"G1-55","连锁 1")
	await capture("G1-55-before")
	await pass_priority(0)
	await pass_priority(1)
	await frame()
	arena._show_journal()
	await frame()
	await capture("G1-55-after")
	print("CHAIN ",arena.log_text.get_parsed_text().strip_edges())
	print("M1-07 drawn=",card("M1-07") in s.hand[0]," M1-140 is in grave=",card("M1-140") in s.graveyard[0])
	assert(card("M1-07") not in s.hand[0] and card("M1-140") not in s.graveyard[0] and s.graveyard[0]==[spell])
	assert(s.boards[0].face_up_units().size()==1 and s.boards[1].face_up_units().size()==1)
	arena.queue_free()
	await frame()
	print("PASS fantasy action buttons and four-link response UI")
	quit()
