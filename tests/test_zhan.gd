extends "res://tests/test_grave_actions.gd"

const ID := "M14-27"

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		for source: String in ["graveyard","removed"]:
			_check_zhan(p,source)
	print("PASS 绽六双席 · 墓地与移出、所有权、响应、复数副本及失效")
	quit()

func _check_zhan(p: int,source: String) -> void:
	var s := state(p)
	var pile: Array = s.graveyard[p] if source == "graveyard" else s.removed[p]
	pile.append_array([c(ID),c(ID)])
	var other := put(s,1-p,"M1-04")
	assert(options(s,p,ID,source).is_empty())
	var own := put(s,p,"M1-65")
	var action := pick(PrintDuel.zone_activation_options(s,p,c(ID),source,0),"防守区1")
	assert(s.queue_chain_effect(p,c(ID),source,"绽六",action))
	assert(pile.size() == 2 and own.current_zone == ATK)
	resolve(s,p)
	assert(pile.size() == 1 and s.deck[p].back() == c(ID) and own.current_zone == DEF)
	queue(s,p,ID,["攻击区1"],source)
	put(s,p,"M1-04",ATK,0)
	resolve(s,p)
	assert(pile.is_empty() and own.current_zone == DEF)
	s = state(1-p)
	pile = s.graveyard[p] if source == "graveyard" else s.removed[p]
	pile.append(c(ID))
	other = put(s,1-p,"M1-04")
	other.original_owner_id = p
	assert(s.begin_priority_window(p))
	queue(s,p,ID,["攻击区2"],source)
	resolve(s,p)
	assert(other.owner_id == p and s.boards[p].attack_slots[1] == other)
	assert(s.boards[1-p].attack_slots[0] == null and pile.is_empty())
