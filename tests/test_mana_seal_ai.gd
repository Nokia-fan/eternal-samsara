extends SceneTree

const IDS := ["M12-68","SP-67","SP-99","SP-100","SP-132"]
const ATK := Enums.ZoneType.ATTACK_ZONE
const FIRE := Enums.Element.FIRE

func _initialize() -> void:
	CardDatabase.initialize()
	var failures: Array[String] = []
	assert(_probe("SP-67",0,9,true,true),"普通水法力应让 AI 使用同一张瞬间")
	assert(_probe("M12-68",0,9,true,true),"普通地法力应让 AI 使用同一张瞬间")
	for seal_id: String in IDS:
		for p in 2:
			for turn: int in [1,7,9]:
				for second: bool in [true,false]:
					if _probe(seal_id,p,turn,second) != (second and turn < 9):
						failures.append("%s seat=%d turn=%d second=%s" % [seal_id,p,turn,second])
	if not failures.is_empty():
		printerr("FAIL mana seal AI ",failures)
		quit(1)
		return
	print("PASS 五种法力之印 · 双席 60 个瞬间响应场景")
	quit()

func _probe(id: String,p: int,turn: int,second: bool,physical_earth: bool = false) -> bool:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = turn if second else turn+1
	s.active_player_id = 1-p
	var seal := CardDatabase.get_card(id)
	var water_seal := id == "SP-67"
	var spell := CardDatabase.get_card("G2-185" if water_seal else "SP-150")
	var target := CardDatabase.get_card("M1-44")
	var star := CardDatabase.get_card("M14-36")
	s.removed[p] = [star]
	s.extra_deck[p] = [seal]
	s.hand[p] = [spell]
	var starting_mana: Array = [] if water_seal else [FIRE if id == "M12-68" else Enums.Element.EARTH]
	if physical_earth: starting_mana.append(Enums.Element.WATER if water_seal else Enums.Element.EARTH)
	s.mana_zone[p] = starting_mana.duplicate()
	var victim := UnitInstance.new(target,1-p,0,ATK)
	assert(s.boards[1-p].place_unit(victim,ATK,0))
	if water_seal: assert(s.boards[p].place_unit(UnitInstance.new(target,p,0,ATK),ATK,0))
	assert(s.begin_priority_window(p))
	var action := BattleAI.choose_response(s,p,2)
	if action.is_empty(): return false
	assert(action.card == spell and action.source == "hand")
	assert(s.queue_chain_effect(p,spell,action.source,action.label,action.effect,true))
	assert(not s.pass_response_priority(1-p) and s.pass_response_priority(p))
	var choice := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not choice.is_empty():
		var next := BattleAI.choose_resolution_option(p,choice)
		assert(next.has("effect"))
		choice = PrintDuel.resolve(next.effect)
	s.finish_chain_resolution()
	assert(spell in s.graveyard[p])
	if water_seal:
		assert(victim.current_dp == target.defense_power-2)
	else:
		assert(target in s.graveyard[1-p] and star in s.hand[p])
	assert(s.extra_deck[p] == [seal] and s.mana_zone[p] == starting_mana)
	return true
