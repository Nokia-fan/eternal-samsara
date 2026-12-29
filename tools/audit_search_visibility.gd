extends "res://tools/audit_priority_rules.gd"

## 白皮书 303.4、806、807.1。分开验证实际入手、已选牌展示和未选信息保密。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const PRIVATE := ["G1-52","S9-111"]
## 牌库顶范围的最后一张和范围外的第一张均符合特征。只能选前者。
const ENTRY := {
	"P1-103":[8,"P1-21","P1-20"],
	"M5-66":[7,"M5-13","M5-25"], "M5-66v1":[7,"M5-13","M5-25"],
	"M8-01":[10,"M8-66","M8-75"], "M8-02":[10,"M8-40","M8-31"],
	"M9-12":[10,"M8-67","M8-68"], "M9-17":[10,"M8-66","M8-75"],
	"M9-47":[10,"M8-67","M8-68"]
}
const IDS := PRIVATE + ["M1-108","G2-178","M3-89","G2-196","S11-C00"]

func run() -> void:
	CardDatabase.initialize()
	seed(8071)
	for id: String in IDS + ENTRY.keys():
		for p in 2:
			online(p,id)
			if id in ENTRY: online(p,id,true)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await process_frame
	for id: String in IDS + ENTRY.keys():
		await local(arena,id)
		if id in ENTRY: await local(arena,id,true)
	for id: String in IDS + ENTRY.keys():
		await robot(arena,id)
		if id in ENTRY: await robot(arena,id,true)
	arena.queue_free()
	await process_frame
	print("SEARCH ",checked," 差异 ",failed)
	quit(2 if checked != IDS.size()*12+ENTRY.size()*24 else (1 if failed else 0))

func setup(p: int,id: String) -> GameState:
	var s := state(p)
	s.manual_damage_queue = true
	s.hand[p] = [c(id)]
	if id == "S9-111": s.hand[p].append_array([c("M1-04"),c("M1-65")])
	var deck := ["M1-08","M1-03","M1-19","M1-44","M1-07","M1-15"]
	if id in ["M1-108","G2-178"]:
		deck[1] = "M1-23"
		deck[3] = "M1-27"
	if id in ["M3-89","G2-196"]: deck[1] = "M1-97"
	if id == "S11-C00":
		deck = ["S11-C03","S11-C02","S11-C07","M8-100","S11-C06","M1-15"]
	if id in ENTRY:
		deck = ["M1-08","M1-03","M1-19","M1-44","M1-07","M1-15","M1-24","M1-27","M1-65"]
		deck.resize(ENTRY[id][0]-1)
		deck.append(ENTRY[id][1])
		deck.append(ENTRY[id][2])
	s.deck[p].clear()
	for code: String in deck: s.deck[p].append(c(code))
	return s

func wanted(id: String,deck: Array) -> Array:
	if id in ENTRY: return [c(ENTRY[id][1])]
	return deck.slice(0,4) if id == "S11-C00" else [deck[1]]

func next_label(id: String,deck: Array,step: int) -> String:
	if id in ENTRY: return "检视牌库顶" if step == 0 else c(ENTRY[id][1]).card_name
	if id == "S11-C00": return deck[step].card_name
	if id == "G1-52": return deck[1].card_name if step == 0 else deck[2].card_name+" →"
	if id == "S9-111": return deck[1].card_name
	if step == 0: return "继续"
	if step == 1: return deck[1].card_name
	if id in ["M1-108","G2-178"]: return "结束选择"
	return deck[6-step].card_name if step < 5 else ""

func contains_card(content: String,card: CardData) -> bool:
	return card.card_name in content or card.id in content

func observed(content: String,deck: Array) -> Array:
	var names := []
	for card: CardData in deck:
		if contains_card(content,card): names.append(card.id)
	return names

func source_arrived(s: GameState,p: int,id: String,stone: bool) -> bool:
	if stone: return c(id) in s.stones[p]
	if id not in ENTRY: return c(id) in s.graveyard[p]
	for host: UnitInstance in s.boards[p].face_up_units():
		if host.card_data == c(id): return true
	return false

func valid_finish(s: GameState,p: int,id: String,deck: Array,stone: bool = false) -> bool:
	if s.hand[p] != wanted(id,deck) or not source_arrived(s,p,id,stone): return false
	if s.effect_chain.is_resolving or not s.effect_chain.items.is_empty(): return false
	if id == "G1-52":
		return s.deck[p] == deck.slice(3) + [deck[2],deck[0]]
	if id in ["M3-89","G2-196"]:
		return s.deck[p] == deck.slice(5) + [deck[4],deck[3],deck[2],deck[0]]
	var rest := deck.duplicate()
	for card: CardData in s.hand[p]: rest.erase(card)
	for card: CardData in s.deck[p]:
		if card not in rest: return false
		rest.erase(card)
	return rest.is_empty()

func online(p: int,id: String,stone: bool = false) -> void:
	var route := "灵石" if stone else ("战魂" if id in ENTRY else "魔法")
	var d := Duel.new()
	d.s = setup(p,id)
	var deck := d.s.deck[p].duplicate()
	var taken := wanted(id,deck)
	var calls := 0
	var played := false
	var leaks := {}
	var shown := {1-p:{},-1:{}}
	var error := ""
	d.advance()
	for iteration in 20:
		for viewer: int in [1-p,-1]:
			var frame := JSON.stringify(d.view(viewer))
			for card: CardData in deck:
				if not contains_card(frame,card): continue
				if id in PRIVATE or card not in taken or card not in d.s.hand[p]:
					leaks[card.id] = true
				else: shown[viewer][card.id] = true
		if played and source_arrived(d.s,p,id,stone) and not d.s.effect_chain.is_resolving:
			var choosing := d.actions.any(func(a: Dictionary) -> bool: return a.kind == "choose")
			if d.s.pending_leave_triggers.is_empty() and not choosing: break
		var idx := -1
		var offered: Array = d.view(d.actor).actions
		for i in offered.size():
			var action: Dictionary = offered[i]
			if action.kind == "pass":
				idx = i
				break
			if not played and d.actor == p and action.kind == ("charge" if stone else "play") and action.id == id:
				idx = i
				played = true
				break
			if d.actor == p and action.kind == "choose" and next_label(id,deck,calls) in action.text:
				idx = i
				calls += 1
				break
		if idx < 0:
			error = "找不到动作 "+str(d.actions.map(func(a: Dictionary) -> String: return a.text))
			break
		error = d.play(d.actor,d.step,idx)
		if not error.is_empty(): break
	var done := error.is_empty() and calls > 0 and valid_finish(d.s,p,id,deck,stone)
	check(p,id+" "+route+"联机入手",done,[calls,error])
	check(p,id+" "+route+"联机保密",done and leaks.is_empty(),leaks.keys())
	var expected_count := 0 if id in PRIVATE else taken.size()
	check(p,id+" "+route+"对手与观战可见",done and shown[1-p].size() == expected_count and shown[-1].size() == expected_count,[shown,d.view(1-p).history])
	d.dispose()

func queue_source(s: GameState,p: int,id: String,stone: bool) -> bool:
	if stone:
		var action := s.mana_placement(p,c(id))
		return action.is_valid() and s.queue_chain_effect(p,c(id),"hand_stone","手牌充能",action)
	return queue(s,p,id,Responses.options(s,p,true).get(c(id),{}))

func local(arena: DuelArena,id: String,stone: bool = false) -> void:
	var route := "灵石" if stone else ("战魂" if id in ENTRY else "魔法")
	var s := setup(0,id)
	var deck := s.deck[0].duplicate()
	arena.ai_opponent_toggle.button_pressed = false
	arena.game_state = s
	arena._refresh_ui()
	arena.log_text.clear()
	if not queue_source(s,0,id,stone): return
	s.pass_response_priority(1)
	if not s.pass_response_priority(0): return
	arena.call_deferred("_resolve_effect_chain")
	var calls := 0
	var expected := wanted(id,deck)
	var leaked := {}
	var shown := {}
	for frame in 42:
		await process_frame
		var log := arena.log_text.get_parsed_text()
		for card: CardData in deck:
			if not contains_card(log,card): continue
			if id in PRIVATE or card not in expected or card not in s.hand[0]:
				leaked[card.id] = true
			else: shown[card.id] = true
		if not s.effect_chain.is_resolving: break
		var picker := arena.get_node_or_null("EffectPicker")
		if not picker: continue
		for node: Node in picker.find_children("*","Button",true,false):
			var button := node as Button
			if button.is_visible_in_tree() and not button.disabled and next_label(id,deck,calls) in button.text:
				calls += 1
				button.pressed.emit()
				break
	var done := calls > 0 and valid_finish(s,0,id,deck,stone)
	check(0,id+" "+route+"单机入手",done,[calls,s.hand[0].size()])
	check(0,id+" "+route+"单机保密",done and leaked.is_empty(),leaked.keys())
	check(0,id+" "+route+"单机公开记录",done and shown.size() == (0 if id in PRIVATE else expected.size()),shown.keys())

## AI 主动检索时，人类对手只能从公共信息得到应展示的牌。
func robot(arena: DuelArena,id: String,stone: bool = false) -> void:
	var route := "灵石" if stone else ("战魂" if id in ENTRY else "魔法")
	var s := setup(1,id)
	var deck := s.deck[1].duplicate()
	arena.ai_opponent_toggle.set_pressed_no_signal(true)
	arena.game_state = s
	arena._refresh_ui()
	arena.log_text.clear()
	if not queue_source(s,1,id,stone): return
	s.pass_response_priority(0)
	if not s.pass_response_priority(1): return
	await arena._resolve_effect_chain()
	var log := arena.log_text.get_parsed_text()
	var found := observed(log,deck)
	var private_ok := true
	var public_ok := true
	for card: CardData in deck:
		if id in PRIVATE or card not in s.hand[1]:
			if card.id in found: private_ok = false
		elif card.id not in found: public_ok = false
	var taken := s.hand[1].size()
	var done := not s.effect_chain.is_resolving and source_arrived(s,1,id,stone)
	done = done and taken + s.deck[1].size() == deck.size()
	if id in ["M1-108","G2-178"]:
		done = done and taken in [1,2]
		for card: CardData in s.hand[1]:
			if "黑潮" not in card.subtypes: done = false
	elif id in ENTRY: done = done and s.hand[1] == wanted(id,deck)
	elif id == "G1-52": done = done and taken == 1 and s.hand[1][0] in deck.slice(0,3)
	elif id == "S9-111": done = done and taken == 1 and s.hand[1][0] in deck
	elif id == "S11-C00":
		done = done and taken == 4
		for card: CardData in s.hand[1]:
			if "符文" not in card.subtypes: done = false
	else:
		var actual_bottom: Array = s.deck[1].slice(deck.size()-5)
		var expected_bottom: Array = [deck[0],deck[2],deck[3],deck[4]]
		actual_bottom.sort_custom(func(a: CardData,b: CardData) -> bool: return a.id < b.id)
		expected_bottom.sort_custom(func(a: CardData,b: CardData) -> bool: return a.id < b.id)
		done = done and s.hand[1] == [c("M1-97")] and s.deck[1].slice(0,deck.size()-5) == deck.slice(5) and actual_bottom == expected_bottom
	check(1,id+" "+route+"人机入手",done,taken)
	check(1,id+" "+route+"人机保密",done and private_ok,found)
	check(1,id+" "+route+"人机公开记录",done and public_ok,found)
