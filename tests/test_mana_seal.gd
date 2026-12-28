extends SceneTree

const ViewData := preload("res://tools/wheel/engine/Projection.gd")
const Costs := preload("res://core/M23Effects.gd")
const E := Enums.Element
const SEALS := {"M12-68":E.EARTH,"SP-67":E.WATER,"SP-99":E.LIGHT,"SP-100":E.DARK,"SP-132":E.FIRE}

func _initialize() -> void:
	CardDatabase.initialize()
	for id: String in SEALS:
		var seal := CardDatabase.get_card(id)
		var color: int = SEALS[id]
		assert(seal.primary_element == color and seal.is_deck_unique and seal.is_extra_deck,id)
		var permission := DeckManager.card_zone_permission(seal,[])
		assert(permission.can_extra and not permission.can_main)
		for p in 2:
			var s := GameState.new()
			s.print_mode = true
			s.current_phase = Enums.Phase.ACTION
			s.extra_deck[p] = [seal]
			for turn in range(1,11):
				s.active_player_id = 1-p if turn%2 else p
				s.current_turn = turn
				var n := int(turn in [1,3,5,7])
				assert(s.mana_count(p)==n and s.mana_count(p,color)==n,id)
				assert(Costs.meets(s,p,{color:1}) == (n==1))
				assert(not Costs.meets(s,p,{color:1,E.NEUTRAL:1}))
				for viewer in 2:
					var side := ViewData.side(s,p,viewer)
					assert(side.mana == ([color] if n else []) and side.extraCount==1)
					assert(side.has("extra")== (viewer==p))
				assert(s.stones[p].is_empty() and s.mana_zone[p].is_empty())
			s.current_turn = 1
			s.active_player_id = 1-p
			s.extra_deck[p].clear()
			assert(s.mana_count(p)==0)
	var check := DeckManager.validate_deck([],["M12-68","SP-99"])
	assert("卡组唯一" in str(check.errors))
	var water := GameState.new()
	water.print_mode = true
	water.extra_deck[1] = [CardDatabase.get_card("SP-67")]
	water.stones[1] = [CardDatabase.get_card("M1-01"),CardDatabase.get_card("M1-04")]
	water.mana_zone[1] = [E.NEUTRAL,E.FIRE,E.NEUTRAL]
	assert(water.available_mana(1)==[-1,E.FIRE,E.NEUTRAL,E.WATER])
	assert(water.mana_count(1)==3 and water.mana_zone[1].size()==3)
	water.current_turn = 2
	water.active_player_id = 1
	assert(water.available_mana(1)==[-1,E.FIRE,E.NEUTRAL])
	water.current_turn = 8
	assert(water.available_mana(1)==[E.NEUTRAL,E.FIRE,E.NEUTRAL])
	print("PASS 法力之印五色、双席、构筑、联机可见性与水印限制")
	quit()
