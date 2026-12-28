extends RefCounted

## 206.5、302.3。出场和起动都进连锁。失去阵型条件只会暂时失去效果。
const Runes := preload("res://core/PrintRunes.gd")
const SHOT := ["M1-145","G2-257","WD-96"]
const SUPPLY := ["M2-115","G2-261"]
const IDS := SHOT + SUPPLY + ["WD-104"]
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func qualified(s: GameState,p: int,c: CardData) -> bool:
	var b := s.boards[p]
	if b.sea_replaces_magic: return false
	var attack := 0
	var guard := 0
	var count := 0
	for u: UnitInstance in b.face_up_units():
		var traits := u.card_data.subtypes
		if c.id in SUPPLY and "海盗" in traits: count += 1
		if u.card_data.card_type != SPIRIT: continue
		if c.id in SHOT and "机械" in traits:
			if u.current_zone == ATK and u.current_dp >= 4: attack += 1
			if u.current_zone == DEF and "远程" in traits: guard += 1
		if c.id == "WD-104" and "远程" in traits: count += 1
	if c.id in SHOT: return attack >= 1 and guard >= 1
	if c.id in SUPPLY: return count >= 3
	return c.id == "WD-104" and count >= 2

static func _can_play(s: GameState,p: int,c: CardData) -> bool:
	return c.id in IDS and c in s.extra_deck[p] and s.current_phase == Enums.Phase.ACTION \
		and s.active_player_id == p and s.effect_chain.items.is_empty() and qualified(s,p,c)

static func play(s: GameState,p: int,c: CardData) -> Dictionary:
	var key := "play_formation:%d" % p
	if not s.has_priority(p) or s.used.has(key) or not _can_play(s,p,c): return {}
	var command := Runes.Activation.new(s,p,c,key,_can_play.bind(s,p,c),s.resolve_formation.bind(p,c))
	command.zone_override = "extra_formation"
	return {"使用阵型 · "+c.card_name:command.command()}

static func _ready(s: GameState,p: int,c: CardData,serial: int) -> bool:
	var b := s.boards[p]
	return s.active_player_id == p and b.formation_slot == c and b.formation_generation == serial and qualified(s,p,c)

static func actions(s: GameState,p: int,c: CardData) -> Dictionary:
	var serial := s.boards[p].formation_generation
	if not c or not s.has_priority(p) or not _ready(s,p,c,serial): return {}
	var key := "formation:%d:%d" % [p,serial]
	if c.id in SUPPLY and s.used.has(key): key += ":2"
	if s.used.has(key): return {}
	var out := {}
	if c.id in SHOT:
		for owner in 2:
			for target: UnitInstance in s.boards[owner].face_up_units():
				if not _target(s,p,c,target): continue
				var label := "移出阵型 · 5点神圣伤害 · "+("我方" if owner == p else "对方")+PrintDuel.TurnUnits.name_at(target)
				out[label] = _shoot.bind(s,p,c,serial,target)
	if c.id in SUPPLY: out["抽一张，再舍弃一张手牌"] = _supply.bind(s,p)
	if c.id == "WD-104": out["对方所有战魂各受1点物理伤害"] = _volley.bind(s,p,c)
	for title: String in out:
		var command := Runes.Activation.new(s,p,c,key,_ready.bind(s,p,c,serial),out[title])
		command.zone_override = "formation"
		out[title] = command.command()
	return out

static func _target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u in s.boards[u.owner_id].face_up_units() and u.card_data.card_type == SPIRIT and u.allows_effect(p,c)

static func _shoot(s: GameState,p: int,c: CardData,serial: int,u: UnitInstance) -> void:
	var b := s.boards[p]
	var victim := u.current_target()
	if b.formation_slot != c or b.formation_generation != serial or not _target(s,p,c,victim): return
	s.removed[p].append(b.remove_formation())
	s.queue_banish_trigger(p,c,"field")
	var result := DamageResolver.hit(s,victim,5,null,false,true,true)
	if DamageResolver.apply_hit(s,victim,result): s.leave_field(victim,s.graveyard[victim.owner_id],null,false,true)

static func _supply(s: GameState,p: int) -> Dictionary:
	var out := {}
	if not s.draw_card(p): return out
	for card: CardData in s.hand[p]:
		out["舍弃 · "+card.card_name+" · "+card.id] = s.discard_card.bind(p,card)
	return out

static func _volley(s: GameState,p: int,c: CardData) -> void:
	var fallen: Array[UnitInstance] = []
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if _target(s,p,c,target) and DamageResolver.deal(s,target,1): fallen.append(target)
	for target: UnitInstance in fallen: s.leave_field(target,s.graveyard[1-p],null,false,true)
