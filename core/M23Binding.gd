extends RefCounted
## 802.8、830。牌效把现有魔法结界到另一个合法基础卡，与重新从墓地进场分开。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const E := preload("res://core/M23Enchants.gd")
const Rule := preload("res://core/StoneRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Field := preload("res://core/M23Field.gd")
const Galaxy := preload("res://core/GalaxyExtra.gd")

static func _available(s: GameState,p: int,c: CardData,item: Dictionary) -> bool:
	var card: CardData = item.card
	match item.zone:
		"grave":
			return s.can_move_grave(p,card,"field",p) and s.graveyard[p].count(card) >= item.copy
		"hand": return card in s.hand[p]
		"extra_deck": return Galaxy.is_available(s,p,card)
		"field": return Magic.present(s,p,item.entry,c,false)
	return false

static func _fits(s: GameState,p: int,c: CardData,item: Dictionary,u: UnitInstance,kind: int) -> bool:
	if not A.affects(s,p,c,u,kind) or u.owner_id != p: return false
	if not _available(s,p,c,item): return false
	if item.zone == "extra_deck" and not s.can_enter_from(p,item.card,"extra_deck"): return false
	if item.zone != "field" and not Galaxy.can_enter(s,p,item.card): return false
	var except := {}
	if item.zone == "field" and item.entry.zone == "enchant":
		if item.entry.host.current_target() == u: return false
		except = item.entry.attachment
	return E.fits(s,p,item.card,u,except)

static func _list(s: GameState,p: int,c: CardData,marker: String,field: bool,hand: bool = false) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var pile: Array = s.hand[p] if hand else s.graveyard[p]
	var count := {}
	for i in pile.size():
		var card: CardData = pile[i]
		if not A.spell(card,marker): continue
		count[card] = int(count.get(card,0))+1
		var label := "%s%d · %s"%["手牌" if hand else "墓地",i+1,card.card_name]
		var item := {"zone":"hand" if hand else "grave","card":card,"copy":count[card],"index":i,"label":label}
		if _available(s,p,c,item): found.append(item)
	if hand and A.spirit(c,"神眷") and Galaxy.active(s,p):
		for i in s.extra_deck[p].size():
			var card: CardData = s.extra_deck[p][i]
			if Galaxy.is_key(card):
				found.append({"zone":"extra_deck","card":card,"label":"额外卡组%d · %s"%[i+1,card.card_name]})
	if field:
		for old: Dictionary in Magic.entries(s,p,true,c,false):
			if A.spell(old.card,marker):
				found.append({"zone":"field","entry":old,"card":old.card,"label":"场上 · "+old.label})
	return found

static func equip_options(s: GameState,source: UnitInstance,soul: bool) -> Dictionary:
	var p := source.owner_id
	var c := source.card_data
	var choices := {}
	var kind := A.SPIRIT if soul else A.VEHICLE
	for item: Dictionary in _list(s,p,c,"灵魂" if soul else "结界",soul):
		if _targets(s,p,c,item,kind).is_empty(): continue
		var title: String = "起动 · "+("灵魂结界" if soul else "载具结界")+" · "+item.label
		choices[title] = EffectChain.preselect(_targets.bind(s,p,c,item,kind))
	return choices

static func _targets(s: GameState,p: int,c: CardData,item: Dictionary,kind: int) -> Dictionary:
	var options := {}
	for u: UnitInstance in A.Members.all_units(s.boards[p],true):
		if not _fits(s,p,c,item,u,kind): continue
		var title: String = item.card.card_name+" · 结界于"+A.place_label(p,u,s)
		options[title] = _bind.bind(s,p,c,item,u,kind)
	return options

static func _bind(s: GameState,p: int,c: CardData,item: Dictionary,target: UnitInstance,kind: int,draw: int = 0) -> void:
	var u := target.current_target()
	if not _fits(s,p,c,item,u,kind): return
	if item.zone == "field":
		if not Magic._detach(s,p,item.entry): return
		# 601.1。场内换基础卡没有重新进场，不得重触发苏格拉提。
		var record: Dictionary = item.entry.get("attachment",{})
		if record.is_empty():
			record = {"owner_id":p,"card":item.card,"serial":s.next_attachment_serial}
			s.next_attachment_serial += 1
		u.attached_enchantments.append(record)
		s.refresh_print_effects()
	else:
		var pile: Array
		match item.zone:
			"hand": pile = s.hand[p]
			"extra_deck":
				pile = s.extra_deck[p]
				Galaxy.record_origin(s,p,item.card)
			_: pile = s.graveyard[p]
		pile.erase(item.card)
		E.attach(s,p,item.card,u)
	if draw > 0: A.draw(s,p,draw)

static func enter(s: GameState,u: UnitInstance) -> Dictionary:
	var c := u.card_data
	match R.sid(c):
		"M2-35":
			# 两个入场触发互不依赖。拒绝前者仍然可以执行后者。
			var spells := _self_choices(s,u,false)
			var arms := _arms(s,u)
			if spells.is_empty(): return arms
			if arms.is_empty(): return spells
			var out := {}
			for label: String in spells: out[label] = _first.bind(s,u,spells[label],true)
			for label: String in arms: out[label] = _first.bind(s,u,arms[label],false)
			return out
		"M2-48": return _self_choices(s,u,true)
		"M3-26": return _demon(s,u)
		"M3-39": return _return_arm(s,u)
	return {}

static func _self_choices(s: GameState,u: UnitInstance,hand: bool) -> Dictionary:
	var c := u.card_data
	var p := u.owner_id
	var options := {}
	for item: Dictionary in _list(s,p,c,"神键" if hand else "结界",false,hand):
		if not _fits(s,p,c,item,u,A.SPIRIT): continue
		options["结界于此卡 · "+item.label] = _bind.bind(s,p,c,item,u,A.SPIRIT,2 if hand else 0)
	return A.optional(options,"结界魔法")

static func _first(s: GameState,u: UnitInstance,chosen: Callable,second_arm: bool) -> Dictionary:
	PrintDuel.resolve(chosen)
	if s.is_game_over: return {}
	return A.once(_arms(s,u) if second_arm else _self_choices(s,u,false))

static func _arms(s: GameState,u: UnitInstance) -> Dictionary:
	if not A.face_up(s,u) or not A.spirit(u.card_data) or u.attached_arms.size() >= 2: return {}
	var p := u.owner_id
	var options := {}
	for c: CardData in s.graveyard[p]:
		if not c.has_soul_arm or not s.boards[p].allows_unit(c) or not s.can_move_grave(p,c,"field",p): continue
		options["灵魂武装结界 · "+c.card_name] = _arm.bind(s,u,c)
	return A.optional(options,"灵魂武装")

static func _arm(s: GameState,u: UnitInstance,c: CardData) -> void:
	var p := u.owner_id
	if not _arms(s,u).has("灵魂武装结界 · "+c.card_name) or c not in s.graveyard[p]: return
	s.graveyard[p].erase(c)
	PrintDuel.attach_arm(u,c,p)

static func _demon(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var options := {}
	for c: CardData in s.graveyard[p]:
		if c.card_name != "深渊魔人" or not s.can_move_grave(p,c,"field",p): continue
		for host: UnitInstance in s.boards[p].face_up_units():
			if not A.Groups.can_attach(s,host,c) or not A.affects(s,p,u.card_data,host,A.VEHICLE): continue
			options[c.id+" · 结界于"+A.place_label(p,host)] = _ride.bind(s,u,c,host)
	return A.optional(options)

static func _ride(s: GameState,u: UnitInstance,c: CardData,host: UnitInstance) -> void:
	var p := u.owner_id
	if not s.can_move_grave(p,c,"field",p) or c not in s.graveyard[p] or not A.affects(s,p,u.card_data,host,A.VEHICLE): return
	if A.Groups.attach(s,host,c):
		s.graveyard[p].erase(c)
		var rider := A.Groups.passenger(host,host.mounted_spirits.size()-1)
		PrintDuel.queue_placement_entry(s,rider,R.grave_muted(s))

static func _return_arm(s: GameState,source: UnitInstance) -> Dictionary:
	var options := {}
	var p := source.owner_id
	for q: int in [p,1-p]:
		for u: UnitInstance in A.Members.all_units(s.boards[q],true):
			var label := A.place_label(p,u,s)
			if u.card_data.has_soul_arm and A.affects(s,p,source.card_data,u) and not s.blocks_effect_move(u,p,source.card_data):
				options["移回手牌 · "+label] = A.bounce.bind(u,s,p,source.card_data)
			for i in u.attached_arms.size():
				var arm := u.attached_arms[i]
				if not arm.card.has_soul_arm: continue
				var title := "移回手牌 · %s · 武装%d · %s"%[label,i+1,arm.card.card_name]
				options[title] = Field.remove_arm.bind(s,u,arm,s.hand[arm.get("owner_id",q)])
	return A.optional(options)

## 209.5.d、303、826。噬魂死神需先选两张可用的灵魂魔法，两张不能指向同一副本。
static func soul_host(s: GameState,p: int,c: CardData) -> Dictionary:
	if not _can_place(s,p,c): return {}
	var options := {}
	for first: Dictionary in _souls(s,p,c):
		if _second(s,p,c,first).is_empty(): continue
		options["手牌规则 · 第一张灵魂 · "+first.label] = Rule.Command.new(Callable(),_second.bind(s,p,c,first)).as_callable()
	return options

static func _can_place(s: GameState,p: int,c: CardData) -> bool:
	if c not in s.hand[p] or not s.has_priority(p) or not R.meets(s,p,{Enums.Element.DARK:2,Enums.Element.NEUTRAL:3}): return false
	return not PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty()

static func _souls(s: GameState,p: int,c: CardData) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in _list(s,p,c,"灵魂",true):
		var except: Dictionary = item.entry.get("attachment",{}) if item.zone=="field" else {}
		if E.available(s,p,item.card,except): result.append(item)
	return result

static func _second(s: GameState,p: int,c: CardData,first: Dictionary) -> Dictionary:
	if not _can_place(s,p,c) or not _available(s,p,c,first): return {}
	var choices := {}
	for item: Dictionary in _souls(s,p,c):
		if item.label == first.label: continue
		if item.card.card_name == first.card.card_name and item.card.is_unique_on_field: continue
		var title: String = "第二张灵魂 · "+item.label
		choices[title] = Rule.Command.new(Callable(),_choose_slot.bind(s,p,c,first,item)).as_callable()
	return choices

static func _choose_slot(s: GameState,p: int,c: CardData,first: Dictionary,second: Dictionary) -> Dictionary:
	var choices := {}
	if not _can_place(s,p,c) or not _available(s,p,c,first) or not _available(s,p,c,second): return choices
	for z: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,Enums.ZoneType.ATTACK_ZONE]:
		for i in 3:
			if not s.boards[p].is_slot_empty(z,i): continue
			var title := PrintDuel.placement_label(c,z,i)
			choices[title] = Rule.Command.new(_place.bind(s,p,c,z,i,first,second,s.current_turn)).as_callable()
	return choices

static func _place(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int,first: Dictionary,second: Dictionary,turn: int) -> void:
	if s.current_turn != turn or not _can_place(s,p,c): return
	if not _available(s,p,c,first) or not _available(s,p,c,second): return
	var title := PrintDuel.placement_label(c,z,i)
	var place := PrintDuel.placement_options(s,p,c,s.hand[p])
	if not place.has(title): return
	s.rule_action_resolved(p)
	PrintDuel.resolve(place[title])
	var board := s.boards[p]
	var u: UnitInstance = (board.attack_slots if z == A.ATK else board.defense_slots)[i]
	if not u or u.card_data != c: return
	# 先完整核过两张。若为同号牌，取走第一张后另一张的相对序号也随之变化。
	if first.zone == "grave" and second.zone == "grave" and first.card == second.card:
		first.copy = 1
		second.copy = 1
	_bind(s,p,c,first,u,A.SPIRIT)
	_bind(s,p,c,second,u,A.SPIRIT)
	s.refresh_print_effects()
