extends RefCounted

const ID := "M11-44"
const Magic := preload("res://core/FieldMagic.gd")

static func magic_entered(s: GameState, owner: int, magic: CardData) -> void:
	preload("res://core/JourneyCharacters.gd").entered(s,owner,magic)
	if not s or not s.print_mode or owner not in [0,1] or not Magic.is_spell(magic): return
	var p := 1-owner
	for c: CardData in s.hand[p]:
		if c.id != ID: continue
		var event := {"owner_id":p,"card":c}
		if not _place_options(s,event).is_empty():
			s.queue_card_event(p,c,_place_options,{"effect_kind":"rule"})
		return

static func _place_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if s.mana_count(p) < 4 or s.mana_count(p,Enums.Element.LIGHT) < 2: return {}
	var options := PrintDuel.placement_options(s,p,event.card,s.hand[p])
	if not options.is_empty(): options["不放置 · 保留邪道骑士"] = _pass
	return options

static func entry(s: GameState,unit: UnitInstance) -> Dictionary:
	return _magic_options(s,unit.owner_id,unit.card_data,{})

static func _magic_options(s: GameState,p: int,c: CardData,first: Dictionary) -> Dictionary:
	var options := {}
	for q: int in [1-p,p]:
		for item: Dictionary in Magic.entries(s,q,true,c,q!=p):
			if item.card.magic_resist > 0 or (q == first.get("owner",-1) and item == first.get("item")): continue
			var title := "破坏魔法 · "+Magic.target_label(p,q,item)
			options[title] = _select.bind(s,p,c,first,item,q)
	if not first.is_empty(): options["只破坏已选的魔法"] = _destroy.bind(s,p,c,first,{},-1)
	elif not options.is_empty(): options["不发动 · 保留场上魔法"] = _pass
	return options

static func _select(s: GameState,p: int,c: CardData,first: Dictionary,item: Dictionary,q: int) -> Dictionary:
	if first.is_empty():
		return _magic_options(s,p,c,{"owner":q,"item":item})
	_destroy(s,p,c,first,item,q)
	return {}

static func _destroy(s: GameState,p: int,c: CardData,first: Dictionary,second: Dictionary,side: int) -> void:
	var item: Dictionary = first.item
	if item.card.magic_resist <= 0: Magic.destroy_target(s,first.owner,item,p,c)
	if not second.is_empty() and second.card.magic_resist <= 0: Magic.destroy_target(s,side,second,p,c)

static func _pass() -> void:
	pass
