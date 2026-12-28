extends SceneTree

const Match := preload("res://tools/wheel/engine/Match.gd")
const WINDS := ["G1-25","WD-88","S11-A18","S8-87","S9-69","ST2-48","S7-86"]

func _initialize() -> void:
	CardDatabase.initialize()
	var failed := 0
	for id: String in WINDS:
		for seat in 2:
			if not _run(id,seat): failed += 1
	if failed > 0:
		printerr("FAIL 信风：",failed," 席位用例")
		quit(1)
		return
	print("PASS 信风七印号双席 · 抽二、必弃、手牌副本顺序与结算去向")
	quit()

func _run(id: String, seat: int) -> bool:
	var duel := Match.new()
	var s := duel.s
	s.print_mode = true
	s.active_player_id = seat
	s.current_phase = Enums.Phase.ACTION
	var wind := CardDatabase.get_card(id)
	var repeated := CardDatabase.get_card("M1-01")
	var other := CardDatabase.get_card("M1-02")
	s.hand[seat] = [wind,repeated,other]
	s.deck[seat] = [repeated,other]
	s.mana_zone[seat] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.WIND]
	duel.advance()
	var use := _find(duel,"play",id)
	assert(use >= 0,id+str(duel.actions))
	assert(duel.play(seat,duel.step,use).is_empty())
	var discard := _find(duel,"choose","手牌3")
	if discard < 0:
		print(id," seat=",seat," 抽牌后没有弃牌菜单，手牌数=",s.hand[seat].size())
		duel.dispose()
		return false
	assert(duel.actor == seat and s.hand[seat] == [repeated,other,repeated,other])
	assert(wind not in s.graveyard[seat] and _find(duel,"choose","不") < 0)
	assert(duel.play(seat,duel.step,discard).is_empty())
	assert(s.hand[seat] == [repeated,other,other] and s.graveyard[seat] == [repeated,wind])
	assert(s.effect_chain.items.is_empty() and s.deck[seat].is_empty())
	duel.dispose()
	return true

func _find(duel: RefCounted, kind: String, clue: String) -> int:
	for i in duel.actions.size():
		var action: Dictionary = duel.actions[i]
		if action.kind != kind: continue
		if clue in str(action.get("id","")) or clue in action.text: return i
	return -1
