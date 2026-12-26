extends SceneTree

const Entry = preload("res://core/PrintStoneEntry.gd")
const Responses = preload("res://core/PrintResponse.gd")
const COLORS := "火水风地光暗无"
const TARGETS := ["M9-05","M8-19","M8-36","M9-24","M9-51","M8-57"]
const DEVICES := {
	"M8-74":"水","M8-79":"风","M8-91":"暗","M9-70":"火","M9-83":"地","M9-95":"光",
	"G2-224":"光","M10-64":"火风","M10-73":"水暗","SP-90":"火地","SP-91":"风暗",
	"SP-101":"光暗","SP-102":"水地","SP-136":"火暗","SP-137":"火光",
	"GG2015-04":COLORS,"GG2015-04v2":COLORS,"GG2015-09":COLORS,"GG2015-09v2":COLORS
}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	seed(2718)
	for id: String in DEVICES:
		var c := _card(id)
		_test_elements(c)
		_test_limits(c)
		_test_spell(c)
	_test_window()
	_test_immunity()
	_test_deck()
	print("PASS 19 Fantasy Device prints, spell and stone entry, searches, protection and deck limits")
	quit()

func _card(id: String) -> CardData:
	var c := CardDatabase.get_card(id)
	assert(c != null,id)
	return c

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = 0
	s.current_turn = 5
	for i in range(1,13): s.deck[0].append(_card("M1-%02d" % i))
	return s

func _play(s: GameState, c: CardData, as_stone: bool) -> Dictionary:
	s.hand[0] = [c]
	var action: Callable
	var label := "充能"
	if as_stone:
		action = s.mana_placement(0,c)
	else:
		var slots := PrintDuel.player_choices(s,0,c,null)
		assert(slots.size() == 3,c.id)
		label = slots.keys()[0]
		action = slots[label]
	assert(s.queue_chain_effect(0,c,"hand_stone" if as_stone else "hand",label,action,s.response_player >= 0))
	assert(s.hand[0].is_empty() and s.pending_leave_triggers.is_empty())
	assert(not s.pass_response_priority(1) and s.pass_response_priority(0))
	var choices := PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	if as_stone:
		assert(s.stones[0].has(c) and choices.is_empty() and s.pending_leave_triggers.size() == 1)
		return PrintDuel.leave_trigger_options(s)
	assert(s.boards[0].magic_slots[0] == c and s.pending_leave_triggers.is_empty())
	assert(c not in s.graveyard[0])
	return choices

func _pick(options: Dictionary, text: String) -> Dictionary:
	for label: String in options:
		if text in label: return PrintDuel.resolve(options[label])
	assert(false,"未找到%s %s" % [text,options.keys()])
	return {}

func _test_elements(c: CardData) -> void:
	assert(Entry.is_device(c) and c.card_type == Enums.CardType.CONTINUOUS_SPELL,c.id)
	var s := _state()
	var neutral := _card("M9-05").duplicate() as CardData
	neutral.primary_element = Enums.Element.NEUTRAL
	neutral.id = "neutral"
	s.deck[0].push_front(neutral)
	for id: String in TARGETS: s.deck[0].push_front(_card(id))
	var options := _pick(_play(s,c,true),"检视牌库顶 10 张")
	if c.id == "SP-136":
		assert(options.is_empty(),"幻具战灵异文不可检索幻典战灵")
		return
	var expected: String = DEVICES[c.id]
	assert(options.size() == expected.length(),c.id)
	for name: String in options:
		var id := name.get_slice(" · ",2)
		var hit := neutral if id == "neutral" else _card(id)
		assert("幻典战灵" in hit.subtypes and COLORS[hit.primary_element] in expected,c.id)

func _test_limits(c: CardData) -> void:
	var target := _card(TARGETS[COLORS.find(DEVICES[c.id][0])])
	if c.id == "SP-136":
		# 没有已确认的幻具战灵实卡，隔离副本仅验证字面条件。
		target = target.duplicate() as CardData
		target.subtypes = ["幻具战灵"]
	var normal := 3 if c.id in ["SP-90","SP-101","SP-102","SP-136"] else 2
	var behind := 6 if c.id in ["GG2015-04","GG2015-04v2"] else 4
	for opponent in 3:
		var s := _state()
		for i in opponent: s.add_stone(1,_card("MS-WATER"))
		for i in 7: s.deck[0].push_front(target)
		var options := _pick(_play(s,c,true),"检视牌库顶 10 张")
		assert(not options.has("结束检视并洗牌"))
		while not options.is_empty():
			options = _pick(options,"展示并加入手牌")
			if not options.is_empty(): assert(options.has("结束检视并洗牌"))
		assert(s.hand[0].size() == (behind if opponent == 2 else normal),c.id)
		assert(s.deck[0].size()+s.hand[0].size() == 19 and PrintDuel.stone_options(s,0,0).is_empty())

func _test_spell(c: CardData) -> void:
	var s := _state()
	s.hand[0] = [c]
	assert(PrintDuel.has_menu(c) and PrintDuel.player_choices(s,0,c,null).is_empty(),c.id)
	s.mana_zone[0] = [0,1,2,3,4,5]
	assert(PrintDuel.player_choices(s,0,c,null).size() == 3,c.id)
	s.active_player_id = 1
	assert(s.begin_priority_window(0))
	assert(Responses.options(s,0).get(c,{}).size() == 3,c.id)
	var before := s.deck[0].duplicate()
	var menu := _play(s,c,false)
	assert(menu.size() == 2,c.id)
	_pick(menu,"不发动")
	assert(s.deck[0] == before and s.hand[0].is_empty())
	s = _state()
	s.add_stone(0,c)
	s.add_stone(0,c,false,true)
	assert(s.pending_leave_triggers.is_empty() and Entry.choices(s,0,c,false).is_empty())

func _test_window() -> void:
	var c := _card("M8-74")
	var s := _state()
	s.deck[0][9] = _card("M8-19")
	s.deck[0][10] = _card("M8-20")
	var options := _pick(_play(s,c,true),"检视牌库顶")
	assert(options.size() == 1)
	_pick(options,"M8-19")
	assert(s.hand[0] == [_card("M8-19")] and _card("M8-20") in s.deck[0])
	s = _state()
	var before := s.deck[0].duplicate()
	_pick(_play(s,c,true),"不发动")
	assert(s.deck[0] == before)
	s = _state()
	before = s.deck[0].duplicate()
	assert(_pick(_play(s,c,true),"检视牌库顶").is_empty())
	assert(s.deck[0] != before and s.hand[0].is_empty())
	s = _state()
	s.mana_zone[0] = [1,6,6]
	s.deck[0].push_front(_card("M8-19"))
	s.deck[0].push_front(_card("M8-20"))
	options = _pick(_play(s,c,false),"检视牌库顶")
	options = _pick(options,"M8-20")
	before = s.deck[0].duplicate()
	_pick(options,"结束检视并洗牌")
	assert(s.deck[0] != before and s.hand[0] == [_card("M8-20")])

func _test_immunity() -> void:
	var c := _card("M8-74")
	for as_stone: bool in [false,true]:
		for owner in 2:
			var s := _state()
			s.mana_zone[0] = [1,6,6]
			s.deck[0].push_front(_card("M8-19"))
			var before := s.deck[0].duplicate()
			var monk := UnitInstance.new(_card("P2-16"),owner)
			assert(s.boards[owner].place_unit(monk,Enums.ZoneType.DEFENSE_ZONE,0))
			var options := _play(s,c,as_stone)
			if owner == 1:
				assert(options.is_empty())
				PrintDuel.resolve_ai_leave_triggers(s,1)
				assert(s.deck[0] == before and s.hand[0].is_empty() and s.pending_leave_triggers.is_empty())
				monk.suppress_effects_this_turn()
				assert(not Entry.deck_immune_to_magic_and_stones(s,0))
			else:
				_pick(_pick(options,"检视牌库顶"),"M8-19")
				assert(s.hand[0] == [_card("M8-19")])

func _test_deck() -> void:
	var pack: Dictionary = DeckManager.get_preset_decks()["M8 · 天机"]
	assert(DeckManager.validate_deck(pack.main,pack.extra).is_legal)
	for id: String in DEVICES:
		assert("Device" in _card(id).card_name,id)
		var main: Array = pack.main.duplicate()
		main[0] = id
		assert(not DeckManager.validate_deck(main,pack.extra).is_legal,id)
	var emperor: Array = pack.main.duplicate()
	emperor[emperor.find("M8-74")] = "GG2015-04"
	emperor[emperor.find("M8-79")] = "GG2015-04v2"
	assert(not DeckManager.validate_deck(emperor,pack.extra).is_legal)
