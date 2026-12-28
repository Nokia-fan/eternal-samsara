extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	for id: String in ["M14-74","M2-93","M10-98"]:
		await _from_pile(id)
	arena.queue_free()
	await frame()
	print("PASS extra magic touch")
	quit()

func _from_pile(id: String) -> void:
	var s := set_state()
	var spell := card(id)
	s.extra_deck[0] = [spell]
	s.mana_zone[0] = [Enums.Element.LIGHT,Enums.Element.LIGHT,Enums.Element.DARK,Enums.Element.DARK]
	if id == "M10-98": s.hand[0].append(card("M10-54"))
	if id == "M2-93":
		s.extra_deck[0].append(card("SP-154"))
		assert(s.boards[0].place_unit(UnitInstance.new(card("M2-48"),0,0,ATK),ATK,0))
	arena._refresh_ui()
	await frame()
	assert("可用魔法" in arena.pile_buttons[2].accessibility_name,id)
	await press(arena.pile_buttons[2],true)
	var pile := arena.get_node("PileView")
	await press(pile.find_child("PileCard0",true,false),true)
	var label: String = PrintDuel.zone_activation_options(s,0,spell,"extra").keys()[0]
	await capture(id+"-options")
	await press(button(pile,label),true)
	for i in 20:
		await frame()
		if not arena.response_window_running and not s.effect_chain.is_open: break
	assert(spell not in s.extra_deck[0] and not s.effect_chain.is_open,id)
	if id == "M2-93":
		assert(s.boards[0].face_up_units()[0].attached_enchantments[0].card == spell)
	else: assert(s.boards[0].has_magic_named(spell.card_name))
	await capture(id+"-field")
	print("OK touch ",id)
