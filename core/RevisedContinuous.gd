extends RefCounted

const ACADEMY := "MR-64"
const AZURE := "M12-57"
const SUNFIRE := "DF-76"
const Rules := preload("res://core/EarlyRules.gd")
const Units := preload("res://core/M1Units.gd")
const Actions := preload("res://core/M23Actions.gd")
const Look := preload("res://core/M23Look.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const FIRE := Enums.Element.FIRE
const WATER := Enums.Element.WATER

## 831、903、904。烈日火炎仅压制两项能力，其他特殊能力和卡文照常生效。
static func loses_flight_and_piercing(u: UnitInstance) -> bool:
	if not u.card_data or u.card_data.card_type != SPIRIT: return false
	var s := u.duel_state()
	if not s or not s.print_mode: return false
	for side in 2:
		for spell: CardData in s.boards[side].magic_slots:
			if not spell or spell.id != SUNFIRE or not Rules.magic_active(s,spell): continue
			if u.can_lose_effects() and u.allows_effect(side,spell,false,"automatic") and not Rules.shielded(s,side,spell,u): return true
	return false

## 803。同一组群可含战魂乘员，结界又可在魔法位或附着记录中。
static func keeps_effects(s: GameState,u: UnitInstance) -> bool:
	if not s or not s.print_mode or u.face_down: return false
	var p := u.owner_id
	var board := s.boards[p]
	if u.slot_index not in range(3): return false
	var row := board.attack_slots if u.current_zone == Enums.ZoneType.ATTACK_ZONE else board.defense_slots
	var base: UnitInstance = row[u.slot_index]
	if not base or base.face_down: return false
	var group := Units.instances(base)
	if u not in group: return false
	for slot: int in board.shield_targets:
		var spell: CardData = board.magic_slots[slot]
		if spell and spell.id == AZURE and board.shield_targets[slot] in group:
			if s.mana_count(p,WATER) >= 1 and Rules.magic_active(s,spell): return true
	for member: UnitInstance in group:
		for item: Dictionary in member.attached_enchantments:
			if item.owner_id == p and item.card.id == AZURE:
				if s.mana_count(p,WATER) >= 1 and Rules.magic_active(s,item.card): return true
	return false

static func prevents_flight_damage(s: GameState,p: int,source: UnitInstance) -> bool:
	if not source or source.card_data.card_type != SPIRIT or not source.flies(): return false
	for root: UnitInstance in s.boards[p].face_up_units():
		if keeps_effects(s,root): return true
	return false

static func sent_to_grave(s: GameState,p: int,c: CardData) -> void:
	if c.id != AZURE or s.mana_count(p,WATER) < 1 or s.deck[p].is_empty(): return
	s.queue_card_event(p,c,_azure_search,{"effect_kind":"rule"})

static func _azure_search(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if s.mana_count(p,WATER) < 1 or s.deck[p].is_empty(): return {}
	var eligible := func(card: CardData) -> bool:
		for subtype: String in ["帝魂","机械","星武装机","爆裂星武"]:
			if subtype in card.subtypes: return true
		return false
	return Look.optional("检视卡组顶十张 · 飒露紫",s,p,10,eligible)

static func academy_options(s: GameState,host: UnitInstance) -> Dictionary:
	var options := {}
	var p := host.owner_id
	if not Auras.in_slot(s,p,ACADEMY): return options
	for mage: UnitInstance in Units.instances(host):
		if not _can_use_academy(s,mage): continue
		var choices := {}
		var label := Units.label(p,mage)+" · 学院"
		if s.hand[p].any(_is_fire):
			choices[label+" · 舍弃一张火属性手牌"] = _academy_hand.bind(s,p,mage)
		for i in s.graveyard[p].size():
			var card: CardData = s.graveyard[p][i]
			if _grave_payable(s,p,card):
				var title := "%s · 移出墓地%d · %s" % [label,i+1,card.card_name]
				choices[title] = _academy_grave.bind(s,p,mage,card,i)
		var key := "academy:%d" % mage.get_instance_id()
		options.merge(Units.Act.wrap(s,p,key,choices,1,_can_use_academy.bind(s,mage),Callable(),mage))
	return options

static func _can_use_academy(s: GameState,mage: UnitInstance) -> bool:
	return Units.active(s,mage) and mage.card_data.card_type == SPIRIT and "魔法师" in mage.card_data.subtypes \
		and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,mage) and Auras.in_slot(s,mage.owner_id,ACADEMY)

static func _is_fire(card: CardData) -> bool:
	return card.has_element(FIRE)

static func _grave_payable(s: GameState,p: int,card: CardData) -> bool:
	return _is_fire(card) and s.can_exile_grave(p,p) and s.can_move_grave(p,card,"removed",p)

static func _academy_damage(s: GameState,p: int,mage: UnitInstance) -> void:
	preload("res://core/EarlyCombat.gd").special(s,mage,1-p,1)

static func _academy_hand(s: GameState,p: int,mage: UnitInstance) -> Dictionary:
	return Actions.discard(s,p,_is_fire,_academy_damage.bind(s,p,mage))

static func _academy_grave(s: GameState,p: int,mage: UnitInstance,card: CardData,index: int) -> void:
	if index >= s.graveyard[p].size() or s.graveyard[p][index] != card:
		index = s.graveyard[p].find(card)
	if index >= 0 and _grave_payable(s,p,card) and s.move_card_to_removed(p,card,"graveyard",index):
		_academy_damage(s,p,mage)
