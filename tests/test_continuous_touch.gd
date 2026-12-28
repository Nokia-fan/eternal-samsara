extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	for id: String in ["M4-76","M8-78","P3-X29","S11-C07"]:
		var s := set_state()
		var spell := card(id)
		s.hand[0] = [spell]
		for e in 6: s.mana_zone[0].append_array([e,e])
		arena._refresh_ui()
		await frame()
		await press(arena.hand_container.get_child(0),true)
		assert(arena.btn_direct_attack.text == "施放魔法" and not arena.btn_direct_attack.disabled,id)
		await capture(id+"-ready")
		await press(arena.btn_direct_attack,true)
		await press(button(arena.get_node("EffectPicker"),"魔法区"),true)
		await frame()
		assert(not s.effect_chain.is_open and s.boards[0].magic_slots[0] == spell and s.hand[0].is_empty(),id)
		await capture(id+"-field")
		print("PASS touch ",id)
	arena.queue_free()
	await frame()
	quit()
