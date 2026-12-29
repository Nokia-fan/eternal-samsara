extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	var s := set_state()
	arena.ai_opponent_toggle.button_pressed = true
	s.graveyard[0] = [card("M12-02")]
	s.hand[0] = [card("M1-16")]
	for id: String in ["MS-WATER","MS-WATER","MS-FIRE","MS-FIRE","MS-FIRE"]: s.add_stone(0,card(id))
	for p in 2: s.deck[p] = [card("M1-65"),card("M1-04")]
	arena._refresh_ui()
	await frame()
	await _open()
	await _choose("从手牌放置水族")
	await _choose("防守区1")
	await _choose("攻击区1")
	await frame()
	assert(s.boards[0].defense_slots[0].card_data == card("M12-02"))
	assert(s.boards[0].attack_slots[0].card_data == card("M1-16"))
	assert(s.graveyard[0].is_empty() and s.hand[0].is_empty())
	print("PASS 触控 · 墓地起动海渊并依次放置两张战魂")
	arena.queue_free()
	await frame()
	quit()

func _open() -> void:
	await press(arena.pile_buttons[0],true)
	var layer := arena.get_node("PileView")
	await press(layer.find_child("ActivatePileSkill",true,false),true)

func _choose(fragment: String) -> void:
	for i in 80:
		await process_frame
		var picker := arena.get_node_or_null("EffectPicker")
		if not picker or picker.is_queued_for_deletion(): continue
		for b: Button in picker.find_children("*","Button",true,false):
			if fragment in b.text and b.is_visible_in_tree():
				await press(b,true)
				return
	assert(false,"没有出现选项 "+fragment)
