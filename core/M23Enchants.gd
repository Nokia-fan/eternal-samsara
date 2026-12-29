extends RefCounted
## 405.2、802。结界在基础卡下，保留实际拥有者和副本序号。
## 907.3 对比场上名称，913.4 变幻比较本来名称。构筑仍然使用印名。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Early := preload("res://core/EarlyAuras.gd")
const Costs := preload("res://core/HandCost.gd")
const Rule := preload("res://core/StoneRules.gd")
const Galaxy := preload("res://core/GalaxyExtra.gd")
const BLADES := ["M3-104","M3-116","M4-95","M8-95"]

static func blade(c: CardData) -> bool:
	return R.sid(c) in BLADES

static func field_name(c: CardData) -> String:
	return "魔剑—古尔达雷·血" if blade(c) else c.card_name

static func available(s: GameState,p: int,c: CardData,except: Dictionary = {}) -> bool:
	var name := field_name(c)
	if c.card_name in s.boards[p].forbidden_names or name in s.boards[p].forbidden_names: return false
	if s.sea_blocks_card(p,c): return false
	for item: Dictionary in Magic.entries(s,p,false):
		if item.zone == "enchant" and is_same(item.attachment,except): continue
		if field_name(item.card) == name and (c.is_unique_on_field or item.card.is_unique_on_field): return false
	for link: Dictionary in s.effect_chain.items:
		if link.controller != p or link.source_zone != "hand" or link.face_down: continue
		if field_name(link.card) == name and (c.is_unique_on_field or link.card.is_unique_on_field): return false
	return true

## 通过武将和魔法效果结界也需遵守该魔法自身的基础卡限制。
static func fits(s: GameState,p: int,c: CardData,u: UnitInstance,except: Dictionary = {}) -> bool:
	if not A.face_up(s,u) or not available(s,p,c,except): return false
	if c.id == "SP-164":
		return s.boards[p].sanctuary_available() and preload("res://core/DiyWei.gd").fits(p,c,u)
	if PrintDuel.M1Spells.Enchants.handles(c): return PrintDuel.M1Spells.Enchants.valid_host(s,p,c,u)
	if R.is_enchant(c): return R.enchant_fits(s,p,c,u)
	if c.id in Early.ENCHANTS: return Early.valid_host(p,c,u)
	if c.id in ["S7-123","S7-124"]:
		return p == u.owner_id and A.spirit(u.card_data,"银鬃") and u.allows_enchant(p,c)
	if c.id in PrintDuel.Runes.ATTACHED: return PrintDuel.Runes.can_attach(s,p,c,u)
	return false

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	var result := {}
	if not PrintDuel.Spells.legal(s,p,c): return result
	for side: int in [p,1-p]:
		for u: UnitInstance in A.Members.all_units(s.boards[side],true):
			if preferred and u != preferred: continue
			if not fits(s,p,c,u): continue
			result["结界 · "+A.place_label(p,u,s)] = _cast.bind(s,p,c,u)
	return result

static func _cast(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	var u := target.current_target()
	if not PrintDuel.Spells.legal(s,p,c) or not fits(s,p,c,u): return
	s.consume_play_source(p,c)
	attach(s,p,c,u)

static func attach(s: GameState,p: int,c: CardData,u: UnitInstance,applied_bonus: Vector2i = Vector2i.ZERO) -> void:
	if c.id in Early.ENCHANTS:
		Early.attach(s,p,c,u)
		return
	var entry := {"card":c,"owner_id":p,"serial":s.next_attachment_serial}
	if applied_bonus != Vector2i.ZERO: entry.applied_bonus = applied_bonus
	u.attached_enchantments.append(entry)
	Galaxy.entered(s,p,c)
	s.next_attachment_serial += 1
	s.refresh_print_effects()
	arrived(s,p,c)

static func arrived(s: GameState,p: int,c: CardData) -> void:
	if s.is_game_over: return
	preload("res://core/HeresyKnight.gd").magic_entered(s,p,c)
	if PrintDuel.M1Spells.Enchants.handles(c): PrintDuel.M1Spells.Enchants.arrived(s,p,c)
	if R.sid(c) in ["M2-81","M2-83"] and not Costs.muted(s):
		s.queue_card_event(p,c,_on_arrival)
	if "灵魂" not in c.subtypes: return
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if not R.has_ability(u,"M2-58") or not A.triggers(s,u): continue
		var key := "m23_soul_draw_%d"%u.get_instance_id()
		if int(s.used.get(key,0)) < 2:
			s.queue_card_event(p,u.card_data,_soul,{"limit_key":key})

static func _soul(s: GameState,e: Dictionary) -> Dictionary:
	if int(s.used.get(e.limit_key,0)) >= 2: return {}
	return A.optional({"灵魂魔法进场 · 我方抽一张牌":_soul_draw.bind(s,e)})

static func _soul_draw(s: GameState,e: Dictionary) -> void:
	var count := int(s.used.get(e.limit_key,0))
	if count >= 2: return
	s.used[e.limit_key] = count+1
	A.draw(s,e.owner_id)

static func _on_arrival(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if s.deck[p].is_empty(): return {}
	if R.sid(e.card) == "M2-83":
		return {"把我方卡组底一张牌加入手牌":_bottom.bind(s,p)}
	return A.optional({"展示我方卡组顶三张 · 搭载黑潮":_reveal.bind(s,p)})

static func _bottom(s: GameState,p: int) -> void:
	if not s.deck[p].is_empty(): s.hand[p].append(s.deck[p].pop_back())

static func _reveal(s: GameState,p: int) -> Dictionary:
	var cards: Array = s.deck[p].slice(0,3)
	if cards.is_empty(): return {}
	var labels := PackedStringArray()
	for card: CardData in cards: labels.append(card.card_name)
	return A.once({"展示 · "+"、".join(labels)+" · 继续":_choose_rider.bind(s,p,cards)})

static func _choose_rider(s: GameState,p: int,cards: Array) -> Dictionary:
	if s.deck[p].slice(0,cards.size()) != cards: return {}
	var options := {}
	for i in cards.size():
		var c: CardData = cards[i]
		if not A.spirit(c,"黑潮") or not s.can_enter_from(p,c,"deck"): continue
		for host: UnitInstance in s.boards[p].face_up_units():
			if not A.Groups.can_attach(s,host,c): continue
			var title := "搭载%s [%d] · %s"%[c.card_name,i+1,A.place_label(p,host)]
			options[title] = _mount.bind(s,p,cards,i,host)
	if options.is_empty(): return A.top(s,p,cards.size())
	return A.once(options)

static func _mount(s: GameState,p: int,cards: Array,i: int,host: UnitInstance) -> void:
	if s.deck[p].slice(0,cards.size()) != cards or not s.can_enter_from(p,cards[i],"deck"): return
	if not A.Groups.attach(s,host,cards[i]): return
	s.deck[p].remove_at(i)
	PrintDuel.queue_placement_entry(s,A.Groups.passenger(host,host.mounted_spirits.size()-1))
	A.top(s,p,cards.size()-1)

static func shift_options(s: GameState,p: int,c: CardData) -> Dictionary:
	if not blade(c) or c not in s.hand[p] or s.shift_used(p) or not s.has_priority(p): return {}
	if not R.meets(s,p,{Enums.Element.DARK:2, Enums.Element.NEUTRAL:3}): return {}
	var options := {}
	for item: Dictionary in Magic.entries(s,p):
		if item.zone != "enchant" or not blade(item.card) or c.card_name == item.card.card_name: continue
		if not fits(s,p,c,item.host,item.attachment): continue
		var action := _shift.bind(s,p,c,item,s.current_turn)
		options["变幻 · "+item.label+" → "+c.card_name] = Rule.Command.new(action).as_callable()
	return options

static func _shift(s: GameState,p: int,c: CardData,item: Dictionary,turn: int) -> void:
	if s.current_turn != turn or not Magic.present(s,p,item) or c not in s.hand[p]: return
	if not s.has_priority(p) or s.shift_used(p) or not R.meets(s,p,{Enums.Element.DARK:2, Enums.Element.NEUTRAL:3}): return
	var u: UnitInstance = item.host.current_target()
	if not fits(s,p,c,u,item.attachment): return
	s.record_shift(p)
	s.hand[p].erase(c)
	s.hand[p].append(item.card)
	# 原位替换。待结算的对象由同一份附件记录继承。
	item.attachment.shifted = true
	item.attachment.card = c
	s.refresh_print_effects()
	arrived(s,p,c)
