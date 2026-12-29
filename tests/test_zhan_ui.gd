extends "res://tests/test_feedback_ui.gd"

const Match := preload("res://tools/wheel/engine/Match.gd")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	for p in 2:
		_online(p,"removed")
		_online(p,"graveyard")
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	await _touch()
	arena.queue_free()
	await frame()
	print("PASS 绽六 · 双席可见动作、旁观不可操作、移出区触屏")
	quit()

func _prepare(s: GameState,p: int,zone: String) -> UnitInstance:
	s.print_mode = true
	s.current_turn = 4
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	var pile := s.removed[p] if zone == "removed" else s.graveyard[p]
	pile.append_array([card("M14-27"),card("M1-12"),card("M14-27")])
	var target := UnitInstance.new(card("M1-01"),p,0,ATK)
	assert(s.boards[p].place_unit(target,ATK,0))
	return target

func _online(p: int,zone: String) -> void:
	var duel := Match.new()
	var s := duel.s
	var target := _prepare(s,p,zone)
	duel.advance()
	var own := duel.view(p)
	var remote := duel.view(1-p)
	var watcher := duel.view(-1)
	assert(own.sides[p][zone][0].id == "M14-27")
	assert(remote.sides[p][zone][0].id == "M14-27" and remote.actions.is_empty())
	assert(watcher.actions.is_empty())
	var action_index := -1
	for i in own.actions.size():
		var action: Dictionary = own.actions[i]
		var exact_copy: bool = action.get("slot") == 2
		if action.kind == "skill" and action.get("zone") == zone and action.get("id") == "M14-27" and "防守区1" in action.text and exact_copy:
			action_index = i
			break
	assert(action_index >= 0,str(own.actions))
	assert(duel.play(p,duel.step,action_index).is_empty())
	for i in duel.actions.size():
		if duel.actions[i].kind != "pass": continue
		assert(duel.play(p,duel.step,i).is_empty())
		break
	_result(s,p,target,zone)
	duel.dispose()

func _touch() -> void:
	var s := set_state()
	var target := _prepare(s,0,"removed")
	arena._refresh_ui()
	await frame()
	await press(arena.pile_buttons[1],true)
	var pile := arena.get_node("PileView")
	await press(pile.find_child("PileCard2",true,false),true)
	var activate := pile.find_child("ActivatePileSkill",true,false) as Button
	assert(activate != null and "移出区起动" in activate.text)
	await press(activate,true)
	await press(button(arena,"防守区1"),true)
	await pass_priority(0)
	for i in 36:
		await frame()
		if s.boards[0].defense_slots[0] == target: break
	_result(s,0,target,"removed")

func _result(s: GameState,p: int,target: UnitInstance,zone: String) -> void:
	assert(s.boards[p].attack_slots[0] == null and s.boards[p].defense_slots[0] == target)
	assert(s.deck[p] == [card("M14-27")])
	var pile := s.removed[p] if zone == "removed" else s.graveyard[p]
	assert(pile == [card("M14-27"),card("M1-12")])
