extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	for id: String in ["M7-71","P3-X31"]:
		var s := set_state()
		var spell := card(id)
		for side in 2:
			var unit := UnitInstance.new(card("M10-01" if side == 0 and id == "P3-X31" else "M1-32"),side,0,ATK)
			s.boards[side].place_unit(unit,ATK,0)
		s.hand[0] = [spell]
		for e in 6: s.mana_zone[0].append_array([e,e,e,e,e,e])
		arena._refresh_ui()
		await frame()
		await press(arena.hand_container.get_child(0),true)
		assert(arena.btn_direct_attack.text == "施放魔法" and not arena.btn_direct_attack.disabled,id)
		await capture(id+"-ready")
		await press(arena.btn_direct_attack,true)
		await capture(id+"-targets")
		await press(button(arena.get_node("EffectPicker"),"结界于对方"),true)
		await frame()
		assert(not s.effect_chain.is_open and s.boards[0].magic_slots[0] == spell and s.hand[0].is_empty(),id)
		assert(s.boards[0].shield_targets[0] == s.boards[1].attack_slots[0])
		await capture(id+"-field")
		print("PASS touch ",id)
	arena.queue_free()
	await frame()
	quit()
