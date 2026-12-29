extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	if not await _check():
		quit(1)
		return
	print("PASS 触屏查看己方手牌、保留多步选择与优先权")
	quit()

func _check() -> bool:
	var s := set_state()
	s.hand[0] = [card("M1-04"),card("M1-08")]
	s.hand[1] = [card("M14-28")]
	var step := [false,false]
	var finish := func() -> Dictionary:
		step[1] = true
		return {}
	var next := func() -> Dictionary:
		step[0] = true
		return {"确认已选目标":finish}
	arena._choose_effect(card("M1-04"),{"选择目标":next},false)
	await frame()
	await press(button(arena,"选择目标"),true)
	assert(step[0] and not step[1])
	var picker := arena.get_node("EffectPicker") as Control
	await _view(picker)
	assert(picker == arena.get_node("EffectPicker") and picker.visible and step[0] and not step[1])
	await press(button(picker,"确认已选目标"),true)
	assert(step[1])

	assert(s.begin_priority_window(0))
	arena._response_window("查看测试")
	await frame()
	var panel := arena.get_node("InstantResponse") as Control
	var passes := s.effect_chain.consecutive_passes
	await _view(panel)
	assert(s.has_priority(0) and s.effect_chain.consecutive_passes == passes)
	assert(panel == arena.get_node("InstantResponse") and panel.visible)
	await pass_priority(0)
	panel = arena.get_node("InstantResponse") as Control
	assert(s.has_priority(1) and not panel.find_child("InspectHand",true,false))
	await pass_priority(1)
	assert(s.hand[0] == [card("M1-04"),card("M1-08")] and s.hand[1] == [card("M14-28")])
	return true

func _view(origin: Control) -> void:
	await press(origin.find_child("InspectHand",true,false) as Button,true)
	var view := arena.get_node("HandInspection") as Control
	assert(not origin.visible)
	var own_card := button(view,card("M1-08").card_name)
	for candidate: Button in view.find_children("*","Button",true,false):
		assert(candidate.get_meta("card_id","") != "M14-28")
	await press(own_card,true)
	var description := view.find_child("HandCardText",true,false) as RichTextLabel
	var art := view.find_child("HandCardArt",true,false) as TextureRect
	assert("M1-08" in description.text)
	assert(art.texture or art.get_meta("scan","") == "M1-08")
	await press(view.find_child("CloseHandInspection",true,false) as Button,true)
	assert(not arena.has_node("HandInspection") and origin.visible)
