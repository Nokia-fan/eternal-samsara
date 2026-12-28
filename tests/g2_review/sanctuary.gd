extends "res://tests/g2_review/basis.gd"
const Ambush := preload("res://core/PrintAmbush.gd")
const Fantasy := preload("res://core/FantasyEntry.gd")
const Counter := preload("res://core/PrintG1G2.gd")

func _init() -> void:
	CardDatabase.initialize()
	_reservation()
	_pending()
	_field()
	_grave()
	print("G2_SANCTUARY_OK")
	quit()

func _reservation() -> void:
	var ids := ["G2-166","G2-199","G2-200","G2-221","G2-232"]
	for id: String in ids:
		var s := state()
		var c := card(id)
		assert(c.is_sanctuary,id)
		var board := s.boards[0]
		s.add_stone(0,c)
		assert(board.sanctuary_available())
		assert(board.place_magic(c,1))
		assert(not board.sanctuary_available())
		assert(not board.place_magic(card("G2-200"),0))
		assert(board.place_magic(card("G2-205"),0))
		assert(s.boards[1].place_magic(c,1))
		assert(board.remove_magic(1) == c and board.sanctuary_available())
	print("G2-166/199/200/221/232 PASS 己方圣域占位、双方独立、置石不占位、离场释放")

func _pending() -> void:
	var s := state()
	var c := card("G2-200")
	var other := card("G2-221")
	var counter := card("G1-55")
	var instant := card("M1-04")
	s.hand = [[c,other,counter],[counter,instant]]
	s.mana_zone = [[EARTH,EARTH,LIGHT,LIGHT,LIGHT,FIRE],[LIGHT,LIGHT,LIGHT,FIRE]]
	var choices := PrintDuel.player_choices(s,0,c,null)
	assert(s.queue_chain_effect(0,c,"hand",choices.keys()[0],choices.values()[0]))
	var link: Dictionary = s.effect_chain.items[0]
	assert(not s.boards[0].has_sanctuary() and not s.boards[0].sanctuary_available())
	assert(not s.boards[0].place_magic(other,1))
	assert(s.boards[1].sanctuary_available())
	assert(not Counter._pending_magic(s,1,link) and Counter._pending_magic(s,0,link))
	assert(counter not in RESPONSE.options(s,1))
	var next: Dictionary = RESPONSE.options(s,1)[instant]
	assert(s.queue_chain_effect(1,instant,"hand",next.keys()[0],next.values()[0],true))
	assert(counter in RESPONSE.options(s,0))
	assert(not s.pass_response_priority(0))
	assert(s.pass_response_priority(1))
	var top := s.pop_chain_effect()
	assert(not s.cancel_hand_link(link,"grave"))
	PrintDuel.resolve(top.effect)
	PrintDuel.complete_link_options(s)
	var original := s.pop_chain_effect()
	PrintDuel.resolve(original.effect)
	PrintDuel.complete_link_options(s)
	s.finish_chain_resolution()
	assert(c in s.boards[0].magic_slots and counter in s.hand[1])
	print("G2-200 PASS 使用中预留圣域位置，敌方谴责不可选，己方可选，连锁结算前再核")

func _field() -> void:
	var s := state()
	var c := card("G2-200")
	var spell := card("M1-117")
	for p in 2:
		assert(s.boards[p].place_magic(c,0))
		assert(s.boards[p].place_magic(card("G2-205"),1))
	assert(Magic.entries(s,1,true,spell,true).size() == 1)
	assert(Magic.entries(s,1,true,spell,false).size() == 2)
	s.hand[0] = [spell]
	s.mana_zone[0] = [WIND,WIND,WIND,WIND,WIND,EARTH,EARTH,WATER,WATER]
	var choices := PrintDuel.player_choices(s,0,spell,null)
	assert(labels(choices,"末地虫巢").size() == 1 and not labels(choices,"己方1").is_empty())
	assert(labels(choices,"神恩之地").size() == 2)
	assert(labels(Fantasy._magic_choices(s,0,true),"末地虫巢").is_empty())
	assert(labels(Ambush._remove_magic_options(s,0,3),"末地虫巢").size() == 1)
	Ambush._banish_opposing_cards(s,1)
	assert(s.boards[1].magic_slots[0] == c and s.removed[1] == [card("G2-205")])
	print("G2-200 PASS 限定对象及全场移出均保护对方圣域，己方可指定，普通魔法可照常移动")

func _grave() -> void:
	var s := state()
	s.graveyard[1] = [card("G2-200")]
	s.deck[0] = [card("G2-04")]
	var choices := Ambush._remove_magic_options(s,0,3)
	pick(choices,"末地虫巢")
	assert(s.removed[1] == [card("G2-200")] and s.hand[0] == [card("G2-04")])
	print("G2-200 PASS 已在墓地的圣域魔法没有使用中或在场的保护")
