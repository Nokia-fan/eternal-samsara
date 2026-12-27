extends "res://tests/test_feedback_ui.gd"

const Deck := preload("res://tests/test_rune_deck.gd")
const Order := preload("res://scenes/EffectOrder.gd")
const Priority := preload("res://scenes/PriorityPanel.gd")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(844,390)
		await create_timer(0.3).timeout
	await _search_deck()
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(640,360)
		await create_timer(0.3).timeout
	await _optional()
	await _order()
	await _response_strip()
	await _pile()
	await _inspector()
	arena.queue_free()
	await frame()
	print("PASS effect lists, cancel, resolution order and horizontal response choices")
	quit()

func _pointer(pos: Vector2, down: bool, mouse: bool, canceled: bool = false) -> void:
	if mouse:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = pos
		click.global_position = pos
		click.pressed = down
		click.canceled = canceled
		root.push_input(click,true)
	else:
		var finger := InputEventScreenTouch.new()
		finger.position = pos
		finger.pressed = down
		finger.canceled = canceled
		root.push_input(finger,true)
	await process_frame

func _drag(pos: Vector2, delta: Vector2, mouse: bool = false, return_to_start: bool = false) -> void:
	await _pointer(pos,true,mouse)
	for step: Vector2 in [delta,-delta] if return_to_start else [delta]:
		pos += step
		if mouse:
			var motion := InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			motion.position = pos
			motion.global_position = pos
			motion.relative = step
			root.push_input(motion,true)
		else:
			var motion := InputEventScreenDrag.new()
			motion.position = pos
			motion.relative = step
			root.push_input(motion,true)
		await process_frame
	await _pointer(pos,false,mouse)
	await frame()

## 直接从按钮表面开始滑动，不设置滚动偏移，也不直接调用选牌回调。
func _search_deck() -> void:
	var s := set_state()
	s.mana_zone[0] = [Enums.Element.LIGHT,Enums.Element.LIGHT,Enums.Element.DARK,Enums.Element.DARK]
	for id: String in Deck.example().main: s.deck[0].append(card(id))
	for id: String in ["S9-111","S11-C07","G1-52"]:
		s.deck[0].erase(card(id))
		s.hand[0].append(card(id))
	arena._refresh_ui()
	await frame()
	await press(arena.hand_container.get_child(0),true)
	await press(arena.btn_direct_attack,true)
	await press(button(arena.get_node("EffectPicker"),"舍弃其余全部手牌"),true)
	await frame()
	var scroll := arena.find_child("EffectScroll",true,false) as ScrollContainer
	var buttons := scroll.find_children("*","Button",true,false)
	assert(buttons.size() == 18 and s.hand[0].is_empty() and s.deck[0].size() == 47)
	assert(s.effect_chain.is_resolving and s.graveyard[0].size() == 2)
	var last := buttons.back() as Button
	var area := scroll.get_global_rect()
	assert("S12-C05" in last.text and not area.intersects(last.get_global_rect()))
	await capture("search-start")
	var start := (buttons[2] as Button).get_global_rect().get_center()
	await _drag(start,Vector2(0,-90))
	assert(scroll.scroll_vertical > 0 and arena.effect_choice_open)
	await _drag(area.get_center(),Vector2(0,120))
	assert(scroll.scroll_vertical == 0)
	await _drag(start,Vector2(0,-48),false,true)
	assert(scroll.scroll_vertical == 0 and s.hand[0].is_empty() and arena.effect_choice_open)
	await _pointer(start,true,false)
	await _pointer(start,false,false,true)
	await frame()
	for i in 16:
		if area.encloses(last.get_global_rect()): break
		var before := scroll.scroll_vertical
		await _drag(area.get_center()+Vector2(0,area.size.y*0.4),Vector2(0,-area.size.y*0.8))
		assert(scroll.scroll_vertical > before and s.hand[0].is_empty())
	assert(area.encloses(last.get_global_rect()) and s.effect_chain.is_resolving)
	await capture("search-end")
	await press(last,true)
	await frame()
	assert(s.hand[0] == [card("S12-C05")] and s.deck[0].size() == 46)
	assert(s.graveyard[0].size() == 3 and s.graveyard[0].back() == card("S9-111"))
	assert(not s.effect_chain.is_open and not arena.effect_choice_open and not arena.find_child("EffectScroll",true,false))
	print("PASS search 47 cards, 18 choices, selected last exactly once")

func _optional() -> void:
	set_state()
	var options := {}
	var picked: Array[int] = []
	for i in 20: options["目标 %d"%i] = picked.append.bind(i)
	arena._choose_effect(card("S11-C02"),options)
	await frame()
	await frame()
	var panel := arena.get_node("EffectPicker")
	var scroll := panel.find_child("EffectScroll",true,false) as ScrollContainer
	var cancel := button(panel,"放弃")
	var rect := cancel.get_global_rect()
	var pos := button(scroll,"目标 2").get_global_rect().get_center()
	await _drag(pos,Vector2(0,-50),true,true)
	assert(arena.effect_choice_open and picked.is_empty())
	await _drag(pos,Vector2(0,-180),true)
	assert(scroll.scroll_vertical > 0 and cancel.get_global_rect() == rect and picked.is_empty())
	await press(cancel,true)
	assert(picked.is_empty() and not arena.effect_choice_open)

func _order() -> void:
	var order := Order.new()
	arena.add_child(order)
	var labels: Array[String] = []
	for i in 16: labels.append("结算 %d"%i)
	var picked: Array[String] = []
	order.chosen.connect(picked.append)
	order.present(0,labels)
	await frame()
	await frame()
	var scroll := order.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
	await _drag(button(order,"结算 2").get_global_rect().get_center(),Vector2(0,-290))
	assert(scroll.scroll_vertical > 0 and picked.is_empty())
	await press(button(order,"结算 3"),true)
	assert(picked == ["结算 3"])
	order.queue_free()
	await frame()

func _response_strip() -> void:
	var s := set_state()
	for i in 15: s.hand[0].append(card("M1-04"))
	var strip := Priority.new()
	var picked: Array[Dictionary] = []
	strip.selected.connect(picked.append)
	arena.add_child(strip)
	strip.show_adjustment(s)
	await frame()
	await frame()
	var item := strip._list.get_child(4) as Button
	await _drag(item.get_global_rect().get_center(),Vector2(-420,0))
	assert(strip._scroll.scroll_horizontal > 0 and picked.is_empty())
	await press(item,true)
	assert(picked.size() == 1 and picked[0].index == 4)
	strip.queue_free()
	await frame()

func _inspector() -> void:
	var s := set_state()
	var ids := ["M2-54","M1-04","M1-07","M1-04","M1-07","M1-04"]
	for i in ids.size():
		var zone := ATK if i < 3 else DEF
		var unit := UnitInstance.new(card(ids[i]),0,i%3,zone)
		assert(s.boards[0].place_unit(unit,zone,i%3))
	arena._refresh_ui()
	await frame()
	await press(arena.p0_atk_slots[0],true)
	var scroll := arena.activation_scroll
	var area := scroll.get_global_rect()
	var options := arena.activation_panel.find_children("*","Button",true,false)
	assert(scroll.is_visible_in_tree() and options.size() == 12)
	var last := options.back() as Button
	assert(not area.intersects(last.get_global_rect()))
	for i in 24:
		if area.has_point(last.get_global_rect().get_center()): break
		var before := scroll.scroll_vertical
		await _drag(area.get_center()+Vector2(0,area.size.y*0.4),Vector2(0,-area.size.y*0.8))
		assert(scroll.scroll_vertical > before and s.graveyard[0].is_empty() and not s.effect_chain.is_open)
	assert(area.has_point(last.get_global_rect().get_center()))
	await capture("inspector-end")
	await press(last,true)
	await frame()
	assert(s.boards[0].face_up_units().size() == 5 and s.graveyard[0] == [card("M1-04")])
	print("PASS sidebar activation scrolled and selected last target")

func _pile() -> void:
	var s := set_state()
	for id: String in ["MS-LIGHT","MS-DARK","MS-EARTH","MS-WIND","MS-FIRE"]:
		for i in 2: s.add_stone(0,card(id))
	s.add_stone(0,card("P1-26"))
	s.graveyard[0] = [card("P1-31")]
	s.deck[0] = [card("M1-07")]
	arena._refresh_ui()
	await frame()
	await press(arena.p0_mana_panel_label,true)
	await create_timer(0.3).timeout
	var panel := arena.get_node("PileView")
	var first := panel.find_child("PileCard0",true,false) as Button
	var last := panel.find_child("PileCard10",true,false) as Button
	var scroll := panel.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
	var start := panel.find_child("PileCard2",true,false) as Button
	var area := scroll.get_global_rect()
	var title := panel.find_child("PileCardTitle",true,false) as Label
	assert(scroll.is_ancestor_of(last) and first.button_pressed and not area.intersects(last.get_global_rect()))
	await _drag(start.get_global_rect().get_center(),Vector2(-210,0),false,true)
	assert(first.button_pressed and "MS-LIGHT" in title.text)
	for i in 6:
		if area.has_point(last.get_global_rect().get_center()): break
		var before := scroll.scroll_horizontal
		await _drag(area.get_center()+Vector2(area.size.x*0.25,0),Vector2(-area.size.x*0.5,0))
		assert(scroll.scroll_horizontal > before and first.button_pressed)
	assert(area.has_point(last.get_global_rect().get_center()))
	await press(last,true)
	assert(last.button_pressed and "P1-26" in title.text)
	await press(button(panel,"起动灵石"),true)
	await press(button(arena.get_node("EffectPicker"),"回卡组底"),true)
	assert(s.hand[0] == [card("M1-07")] and s.deck[0] == [card("P1-31")])
	print("PASS scrolled to stone 11, kept selection during drag and activated it once")
