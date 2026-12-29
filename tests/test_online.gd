extends SceneTree
## 无网络复测。手牌、动作、盖放和回答权都在此核对。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const NEW := {"opening":5,"limit":8,"draw":true,"extra":true}
const OLD := {"opening":7,"limit":7,"draw":false,"extra":false}
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
var games := 0
var steps := 0
var presets := {}
var kinds := {}

func _initialize() -> void:
	seed(583107)
	CardDatabase.initialize()
	for name: String in DeckManager.get_preset_decks():
		var deck: Dictionary = DeckManager.get_preset_decks()[name]
		if not CardData.is_print_id(deck.main[0]): continue
		var reason := Duel.validate(deck)
		if reason:
			print("不合法的预组 ",name, " ",reason)
			continue
		presets[name] = deck
	assert(presets.has("M1 · 赤炎") and presets.has("M8 · 星武装机"))
	print("实卡预组 ", presets.size())
	_test_secrets()
	_test_wing_with_sea()
	_test_priority()
	_test_guard()
	_test_damage()
	_test_ambush()
	_test_charging_and_move()
	_test_ending()
	_test_formation_chain("M1-145","WD-96")
	_test_formation_chain("WD-96","M1-145")
	for i in presets.size():
		for j in 2:
			_game(i,(i+1+j*3) % presets.size(), NEW if j == 0 else OLD)
	print("ONLINE PASS ",games," 局，",steps," 个决定，",kinds)
	quit()

func _test_secrets() -> void:
	var d := Duel.new()
	var setup := {"opening":6,"limit":10,"draw":false,"extra":true}
	d.start([presets.values()[0],presets.values()[1]],setup)
	assert(d.s.hand_limit == 10 and d.s.allow_extra_stone)
	for p in [0,1,-1]:
		var snapshot := d.view(p)
		assert(snapshot.sides[0].handCount == 6)
		for seat in 2:
			assert(snapshot.sides[seat].has("hand") == (p == seat))
			assert(snapshot.sides[seat].has("extra") == (p == seat))
			assert(snapshot.sides[seat].deck is int)
		assert(snapshot.actions.is_empty() == (p != 0))
	assert(d.play(-1,0,0) != "" and d.play(1,0,0) != "" and d.play(0,0,9) != "")
	assert(d.step == 0 and d.play(0,0,0) == "")
	assert(d.play(0,0,0) != "" and d.play(1,0,0) != "" and d.play(1,1,1) == "")
	assert(d.s.hand[0].size() == 6)
	assert(d.s.hand[1].size() == 6)
	d.dispose()
	var covered := _fresh()
	var hidden := _unit(covered.s,1,"P3-S01",DEF)
	hidden.face_down = true
	covered.advance()
	for p in [-1,0]:
		assert(covered.view(p).sides[1].defense[0] == {"covered":true})
		assert("P3-S01" not in JSON.stringify(covered.view(p)))
	assert(covered.view(1).sides[1].defense[0].id == "P3-S01")
	covered.dispose()

func _fresh() -> Duel:
	var d := Duel.new()
	d.s.current_phase = Enums.Phase.ACTION
	d.s.print_mode = true
	d.s.manual_damage_queue = true
	d.s.current_turn = 3
	return d

func _unit(s: GameState,p: int,id: String,z: Enums.ZoneType) -> UnitInstance:
	var u := UnitInstance.new(CardDatabase.get_card(id),p,0,z)
	assert(s.boards[p].place_unit(u,z,0))
	return u

func _test_wing_with_sea() -> void:
	for p in 2:
		var d := _fresh()
		var s := d.s
		s.active_player_id = p
		s.extra_deck[p] = [CardDatabase.get_card("M11-80")]
		assert(PrintDuel.activate_destiny_sea(s,p))
		s.destiny_sea[p].append(CardDatabase.get_card("M11-23"))
		s.hand[p] = [CardDatabase.get_card("SP-146")]
		for id: String in ["MS-WIND","MS-WIND","MS-FIRE","MS-FIRE"]: s.add_stone(p,CardDatabase.get_card(id))
		_unit(s,p,"M1-16",ATK)
		_unit(s,p,"M1-65",DEF)
		_unit(s,1-p,"M1-04",ATK)
		d.advance()
		var targets := 0
		var chosen := -1
		for i in d.actions.size():
			var a := d.actions[i]
			if a.kind != "play" or a.get("id") != "SP-146": continue
			targets += 1
			if "神眷骑士" in a.text: chosen = i
		assert(targets == 2 and chosen >= 0 and d.play(p,d.step,chosen) == "")
		while _first(d,"pass") >= 0: assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
		for viewer in [p,1-p,-1]:
			var side: Dictionary = d.view(viewer).sides[p]
			assert(side.sea == 1 and side.seaActive and "M11-23" not in JSON.stringify(side))
			assert(not side.attack[0].has("enchantments"))
			assert(side.defense[0].enchantments[0].id == "SP-146")
			assert(side.defense[0].ap == 3 and side.defense[0].dp == 5)
		d.dispose()

func _test_priority() -> void:
	var d := _fresh()
	var s := d.s
	var card := CardDatabase.get_card("M1-04")
	s.hand[1].append(card)
	for i in 7: s.add_stone(1,card)
	s.hand[0].append(CardDatabase.get_card("M1-01"))
	d.advance()
	var item := _first(d,"charge")
	assert(item >= 0 and d.play(0,0,item) == "")
	assert(d.actor == 1 and not d.view(1).actions.is_empty() and d.view(0).actions.is_empty())
	assert(d.view(-1).chain[0].name == "充能")
	assert("M1-01" not in JSON.stringify(d.view(-1)))
	assert(d.play(1,d.step,_first(d,"play")) == "")
	if _first(d,"pass") >= 0: d.play(d.actor,d.step,_first(d,"pass"))
	assert(s.boards[1].defense_slots[0].card_data == card and s.stones[0].size() == 1 and s.hand[1].is_empty())
	d.dispose()

func _test_guard() -> void:
	var d := _fresh()
	_unit(d.s,0,"M1-02",ATK)
	var guard := _unit(d.s,1,"M1-01",DEF)
	guard.current_dp = 1
	d.advance()
	var attacks := d.actions.filter(func(a: Dictionary) -> bool: return a.kind == "attack")
	assert(attacks.size() == 1 and "防守区" in attacks[0].text)
	assert(d.play(0,0,_first(d,"attack")) == "")
	while _first(d,"pass") >= 0:
		assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
	assert(d.s.graveyard[1].size() == 1 and d.s.player_hp[1] == 30)
	d.dispose()

func _test_damage() -> void:
	var d := _fresh()
	for player: int in [1,0]:
		d.s.pending_unit_damage_triggers.append({"owner_id":player,"card_name":"受伤战魂"})
	assert(DamageResolver.choices(d.s,0).is_empty())
	d.advance()
	assert(d.actor == 1 and d.play(1,0,0) == "")
	assert(d.s.player_hp[0] == 29 and d.actor == 0)
	assert(d.play(0,1,0) == "" and d.s.player_hp[1] == 29)
	d.dispose()

func _test_ending() -> void:
	var d := _fresh()
	d.advance()
	assert(d.play(0,0,_first(d,"end")) == "")
	assert(d.s.is_game_over and d.s.winner_id == 0)
	d.dispose()
	d = _fresh()
	d.s.player_hp[1] = 1
	_unit(d.s,0,"M1-01",ATK)
	d.advance()
	assert(d.play(0,0,_first(d,"attack")) == "")
	while _first(d,"pass") >= 0:
		assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
	assert(d.s.is_game_over and d.s.winner_id == 0 and d.view(-1).actions.is_empty())
	d.dispose()

func _test_ambush() -> void:
	var d := _fresh()
	var c := CardDatabase.get_card("P3-S33")
	d.s.mana_zone[0] = [0,0]
	d.s.hand[0].append(c)
	d.advance()
	var position := -1
	for i in d.actions.size():
		if d.actions[i].text == "埋伏盖放 · 防守区 1": position = i
	assert(position >= 0 and d.play(0,0,position) == "")
	assert(d.s.boards[0].defense_slots[0].face_down)
	for player in [1,-1]:
		var public := JSON.stringify(d.view(player))
		assert(c.id not in public and c.card_name not in public)
	assert(d.view(0).sides[0].defense[0].id == c.id)
	d.dispose()
	d = _fresh()
	var u := _unit(d.s,0,"P3-S33",DEF)
	u.face_down = true
	u.entered_turn = 1
	d.s.mana_zone[0] = [0,0]
	d.advance()
	assert(_first(d,"skill") >= 0)
	assert(d.play(0,0,_first(d,"skill")) == "")
	assert(not u.face_down and d.view(-1).sides[0].defense[0].id == c.id)
	d.dispose()

func _test_charging_and_move() -> void:
	for mode: String in [DuelRules.CLASSIC,DuelRules.MODERN]:
		var d := _fresh()
		d.s.rules = DuelRules.new(mode)
		var stone := CardDatabase.get_card("MS-WATER")
		d.s.extra_deck[0] = [stone,stone]
		var unit := _unit(d.s,0,"M1-01",ATK)
		assert(not d.s.voluntary_move_error(0,unit,DEF,0).is_empty())
		unit.entered_turn = 1
		d.advance()
		if mode == DuelRules.CLASSIC:
			assert(_first(d,"charge") < 0)
		else:
			assert(d.play(0,0,_first(d,"charge")) == "")
			assert(d.s.mana_zone[0] == [Enums.Element.WATER] and d.s.extra_deck[0].size() == 1)
			assert(_first(d,"charge") < 0)
			assert("MS-WATER" not in JSON.stringify(d.view(-1)))
		assert(d.play(0,d.step,_first(d,"move")) == "")
		assert(unit.current_zone == DEF and _first(d,"move") < 0)
		d.dispose()

func _first(d: Duel, kind: String) -> int:
	for i in d.actions.size():
		if d.actions[i].kind == kind: return i
	return -1

func _game(left: int,right: int,rules: Dictionary) -> void:
	var d := Duel.new()
	d.start([presets.values()[left],presets.values()[right]],rules)
	var turn := 0
	var on_turn := 0
	while not d.s.is_game_over and d.step < 3600:
		var actor := d.actor
		if turn != d.s.current_turn:
			turn = d.s.current_turn
			on_turn = 0
		on_turn += 1
		assert(not d.actions.is_empty() and actor in [0,1])
		assert(d.view(-1).actions.is_empty() and d.view(1-actor).actions.is_empty())
		var idx := -1
		var choices := ["keep","adjust","choose","defend","pass","charge","play","attack","end"]
		if on_turn > 14: choices.push_front("end")
		for kind: String in choices:
			idx = _first(d,kind)
			if idx >= 0: break
		if idx < 0: idx = 0
		var action := d.actions[idx]
		kinds[action.kind] = int(kinds.get(action.kind,0)) + 1
		var error := d.play(actor,d.step,idx)
		if error: print("错误 ", presets.keys()[left], " ", presets.keys()[right]," ", d.step," ", action," ",error)
		assert(error.is_empty())
		steps += 1
	assert(d.s.is_game_over)
	d.dispose()
	games += 1

## 206.5.c。联机房间的额外卡组菜单也要走使用阵型的连锁。
func _test_formation_chain(id: String, other_id: String) -> void:
	for p in 2:
		var d := _fresh()
		var s := d.s
		s.active_player_id = p
		_unit(s,p,"M1-21",ATK)
		_unit(s,p,"M1-79",DEF)
		var foe := _unit(s,1-p,"M1-08",ATK)
		var form := CardDatabase.get_card(id)
		var other := CardDatabase.get_card(other_id)
		s.extra_deck[p] = [form,other]
		# 给另一方一个真实响应，避免空窗口被自动让过。
		s.hand[1-p] = [CardDatabase.get_card("M1-04")]
		for i in 4: s.add_stone(1-p,CardDatabase.get_card("MS-FIRE"))
		d.advance()
		assert(form.id not in JSON.stringify(d.view(-1)) and other.id not in JSON.stringify(d.view(-1)))
		assert(not PrintDuel.zone_activation_options(s,p,other,"extra").is_empty())
		var play := -1
		for i in d.actions.size():
			if d.actions[i].get("id") == form.id: play = i
		assert(play >= 0 and d.play(p,d.step,play) == "")
		assert(s.boards[p].formation_slot == null and s.extra_deck[p] == [other])
		assert(d.actor == 1-p and s.effect_chain.items.size() == 1 and _first(d,"pass") >= 0)
		assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
		while _first(d,"pass") >= 0: assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
		assert(s.boards[p].formation_slot == form and d.view(-1).sides[p].formation.id == form.id)
		assert(other.id not in JSON.stringify(d.view(-1)))
		assert(PrintDuel.zone_activation_options(s,p,other,"extra").is_empty())
		var shoot := -1
		for i in d.actions.size():
			if d.actions[i].get("id") == form.id and foe.card_data.card_name in d.actions[i].text: shoot = i
		assert(shoot >= 0 and d.play(p,d.step,shoot) == "")
		while _first(d,"pass") >= 0: assert(d.play(d.actor,d.step,_first(d,"pass")) == "")
		assert(s.boards[p].formation_slot == null and s.removed[p] == [form])
		assert(foe.card_data in s.graveyard[1-p])
		d.dispose()
	print("ONLINE PASS ",id," 双座位额外阵型入链、响应、公开、跨系列次数和射击结算")
