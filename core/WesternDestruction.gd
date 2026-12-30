extends RefCounted

const R := preload("res://core/EarlyRules.gd")
const SLEEPING := "M7-55"
const END_RETURNS := "sleeping_grave_returns"

static func sleeping(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var out := {}
	for target: UnitInstance in R.field_units(s,p,u.card_data,[1-p]):
		if target.current_zone == R.ATK:
			out["破坏 · "+R.label(p,target)] = _sleep_destroy.bind(s,p,u,target)
	return R.Members.activation(s,u,"sleeping",out)

static func _sleep_destroy(s: GameState,p: int,source: UnitInstance,old: UnitInstance) -> void:
	var u := old.current_target()
	if not u or u.owner_id == p or u.current_zone != R.ATK or not R.target(s,p,source.card_data,u): return
	var owner := u.true_owner()
	var card := GameState.GraveReferences.printed_card(s,u.card_data)
	var count := s.graveyard[owner].count(card)
	R.Members.leave(s,u,s.graveyard[u.owner_id],source,true,false,p,false,true,_mark_grave.bind(s,p,owner,card,count))

static func _mark_grave(s: GameState,p: int,owner: int,card: CardData,count: int) -> void:
	var pile := s.graveyard[owner]
	if pile.count(card) <= count: return
	var index := pile.rfind(card)
	var reference := GameState.GraveReferences.track_until_end(s,owner,index,card)
	var pending: Array = s.used.get(END_RETURNS,[])
	pending.append({"actor":p,"owner":owner,"reference":reference})
	s.used[END_RETURNS] = pending

static func finish_turn(s: GameState) -> void:
	for entry: Dictionary in s.used.get(END_RETURNS,[]):
		var owner: int = entry.owner
		var ref: CardData = entry.reference
		var index := s.graveyard[owner].find(ref)
		if index >= 0 and s.can_move_grave(owner,ref,"hand",entry.actor):
			if ref.is_extra_deck: s.move_card_to_removed(owner,ref,"graveyard",index)
			else: s.hand[owner].append(s.take_grave_entry({"owner":owner,"index":index,"card":ref}))
		GameState.GraveReferences.release_delayed(s,ref)
	s.used.erase(END_RETURNS)
