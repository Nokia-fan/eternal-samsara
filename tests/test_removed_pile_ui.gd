extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	var s := set_state()
	if OS.get_environment("EW_REMOVED_BASELINE") != "1":
		await _empty_piles()
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(640,360)
			await create_timer(0.25).timeout
			await _empty_piles()
	for c: CardData in CardDatabase.get_all_playable_cards():
		if c.art_source == "archive" and c.has_archive_art: s.removed[0].append(c)
		if s.removed[0].size() == 120: break
	assert(s.removed[0].size() == 120)
	assert(s.removed[0][0] != s.removed[0][6])
	arena._refresh_ui()
	await frame()
	var start := Time.get_ticks_msec()
	arena._show_pile(0,false,"移出游戏")
	var elapsed := Time.get_ticks_msec()-start
	await frame()
	var layer := arena.get_node("PileView")
	assert(layer.find_child("PileCardTitle",true,false).text.begins_with(s.removed[0][0].id))
	await capture("removed-large-first-page")
	var buttons := layer.find_children("PileCard*","Button",true,false)
	print("Removed pile open ",elapsed," ms; cards built ",buttons.size())
	# 允许同脚本测旧版构建耗时和数量。
	if OS.get_environment("EW_REMOVED_BASELINE") != "1":
		assert(buttons.size() <= 6)
		await press(layer.find_child("RemovedNext",true,false),true)
		assert(layer.find_child("PileCardTitle",true,false).text.begins_with(s.removed[0][6].id))
		await press(layer.find_child("PileCard7",true,false),true)
		assert(layer.find_child("PileCardTitle",true,false).text.begins_with(s.removed[0][7].id))
		await press(layer.find_child("RemovedPrev",true,false),true)
		assert(layer.find_child("PileCardTitle",true,false).text.begins_with(s.removed[0][0].id))
	await press(layer.find_child("ClosePile",true,false),true)
	assert(not arena.has_node("PileView"))
	arena.queue_free()
	await frame()
	print("PASS removed pile")
	quit()

func _empty_piles() -> void:
	arena._refresh_ui()
	await frame()
	for p in 2:
		await press(arena.pile_buttons[3*p+1],true)
		var layer := arena.get_node("PileView")
		var close := layer.find_child("ClosePile",true,false) as Button
		assert(close.is_visible_in_tree() and not close.disabled)
		assert(close.get_global_rect().end.y <= arena.size.y)
		await capture("removed-empty-seat%d-%d" % [p,root.size.x])
		await press(close,true)
		assert(not arena.has_node("PileView"))
		await press(arena.pile_buttons[3*p+1],true)
		assert(arena.has_node("PileView"))
		for down: bool in [true,false]:
			var finger := InputEventScreenTouch.new()
			finger.position = Vector2(12,12)
			finger.pressed = down
			root.push_input(finger,true)
		await frame()
		assert(not arena.has_node("PileView"))
		await press(arena.pile_buttons[3*p],true)
		assert(arena.has_node("PileView"))
		await press(arena.get_node("PileView").find_child("ClosePile",true,false),true)
		assert(not arena.has_node("PileView"))
