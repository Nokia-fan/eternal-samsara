extends RefCounted

## 火焰、冰霜、回手与回卡组。手牌点选、拖到战魂、瞬间响应共用目标与结算。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Damage := preload("res://core/DamageResolver.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const DIRECT := ["M1-98","M1-99","M1-105","M1-112","M1-113","M1-118"]
const IDS := DIRECT + ["M1-102","M1-103","M1-109","M1-110","M1-111","M1-117"]

static func handles(c: CardData) -> bool:
	# G1-27 在本包中保留原版的 EarlySpells 入口。
	return c and c.id != "G1-27" and Units.key(c) in IDS

static func player(s: GameState,p: int,c: CardData,victim: int) -> bool:
	if victim not in [0,1] or s.player_immune_to(victim,p): return false
	if victim == p: return c.id != "SA-79"
	return not preload("res://core/FantasyEvents.gd").protects_player_and_deck(s,victim,c)

static func _unit(s: GameState,p: int,c: CardData,u: UnitInstance,moving: bool = false,spirit: bool = true) -> bool:
	if not u or u.face_down or u.is_destroyed() or u not in Units.all_units(s.boards[u.owner_id]): return false
	if u.card_data.card_type != SPIRIT and (spirit or u.card_data.card_type != VEHICLE): return false
	return Units.targetable(s,p,c,u,moving)

static func valid(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not handles(c): return false
	var key := Units.key(c)
	if not u: return key == "M1-98"
	if key in ["M1-113","M1-118"] or c.id == "SA-79":
		if u.owner_id == p: return false
	if not _unit(s,p,c,u,key in ["M1-112","M1-113","M1-118"]): return false
	if key == "M1-113" and preload("res://core/G2Zones.gd").blocks_return(s,u,s.deck[u.owner_id]): return false
	return key in DIRECT

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	var key := Units.key(c)
	match key:
		"M1-102": return _regions(s,p,c)
		"M1-103":
			if not player(s,p,c,1-p): return {}
			return {"对手受 2 点伤害，本回合禁用魔法":_silence.bind(s,p,c)}
		"M1-109","M1-110","M1-111": return _water(s,p,c,preferred)
		"M1-117": return _currents(s,p,c)
	var out := {}
	if key == "M1-98" and not preferred: out = _players(s,p,c,null)
	if preferred and key == "M1-118": return _players(s,p,c,preferred)
	for q: int in [1-p,p]:
		for u: UnitInstance in Units.all_units(s.boards[q]):
			if (preferred and preferred != u) or not valid(s,p,c,u): continue
			var where := Units.label(p,u)
			match key:
				"M1-118":
					if _players(s,p,c,u).is_empty(): continue
					out["移回手牌 · "+where] = EffectChain.preselect(_players.bind(s,p,c,u))
				"M1-112": out["移回手牌 · "+where] = cast.bind(s,p,c,u)
				"M1-113":
					var place := "%s区%d" % ["攻击" if u.current_zone == ATK else "防守",u.slot_index+1]
					var name := "移回对方卡组顶 · %s · %s" % [place,u.card_data.card_name]
					if u not in s.boards[q].face_up_units(): name = "移回对方卡组顶 · "+where
					out[name] = cast.bind(s,p,c,u)
				_: out[where+" · %d点伤害" % (5 if key == "M1-99" else 3)] = cast.bind(s,p,c,u)
	return out

## 303.2.b、826.3。轰天火龙卷在入链前选择战魂与玩家，单选第一项不扣手牌。
static func _players(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	var choices := {}
	if not valid(s,p,c,u): return choices
	for victim: int in [1-p,p]:
		if not player(s,p,c,victim): continue
		var prefix := ("移回"+Units.label(p,u)+" · ") if u else ""
		choices[prefix+("对手" if victim != p else "自己")+" · 3 点火焰伤害"] = cast.bind(s,p,c,u,victim)
	return choices

## 305.2。使用的魔法在效果完成后送墓。AI 直结分支保留相同的来源、控制者和送墓事件。
static func _finish(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	PrintDuel.resolve(action)
	s.send_spell_to_grave(p,c)
	if not s.effect_chain.is_resolving: return Damage.choices(s,0)
	return {}

static func _play(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	s.consume_play_source(p,c)
	return s.with_effect_scope("spell",p,_finish.bind(s,p,c,action),false,c)

static func cast(s: GameState,p: int,c: CardData,u: UnitInstance = null,victim: int = -1) -> bool:
	if not PrintDuel.Spells.legal(s,p,c): return false
	if victim == -1: victim = 1-p
	if victim not in [0,1]: return false
	if u: u = u.current_target()
	if not valid(s,p,c,u): return false
	if (not u or Units.key(c) == "M1-118") and not player(s,p,c,victim):
		# 303.5.b。施放后只丢失玩家对象，回手仍然执行。
		if not u or not s.effect_chain.is_resolving: return false
	_play(s,p,c,_direct.bind(s,p,c,u,victim))
	return true

static func _direct(s: GameState,p: int,c: CardData,u: UnitInstance,victim: int) -> void:
	if not u:
		s.apply_damage_to_player(victim,3,false,p)
		return
	match Units.key(c):
		"M1-98","M1-99","M1-105":
			if Units.key(c) == "M1-105":
				preload("res://core/ThenSpells.gd").damage_unit(s,p,c,u,3)
			else:
				strike(s,p,c,u,5 if Units.key(c) == "M1-99" else 3)
		"M1-113": Units.leave(s,u,s.deck[u.owner_id],null,false,true,p)
		"M1-112": _bounce(s,p,c,u)
		"M1-118":
			if _bounce(s,p,c,u) and player(s,p,c,victim): s.apply_damage_to_player(victim,3,false,p)

static func _bounce(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not _unit(s,p,c,u,true,false): return false
	var hand: Array = s.hand[u.true_owner()]
	var before := hand.count(u.card_data)
	if not Units.leave(s,u,s.hand[u.owner_id],null,false,false,p): return false
	return hand.count(u.card_data) > before

static func strike(s: GameState,p: int,c: CardData,target: UnitInstance,n: int,unpreventable: bool = false) -> void:
	var u := target.current_target()
	if not _unit(s,p,c,u,false,false): return
	var result := Damage.hit(s,u,n,null,false,true,unpreventable)
	if Damage.apply_hit(s,u,result): Units.leave(s,u,s.graveyard[u.owner_id],null,true,false,p)

## 303.3.b。入链前只定战区。以结算时该区内的战魂、乘员和载具为准。
static func _row(s: GameState,p: int,c: CardData,owner: int,zone: Enums.ZoneType) -> Array[UnitInstance]:
	var row: Array[UnitInstance] = []
	for u: UnitInstance in Units.all_units(s.boards[owner],true):
		if u.current_zone == zone and _unit(s,p,c,u,false,false): row.append(u)
	return row

static func _regions(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for owner: int in [1-p,p]:
		for zone: Enums.ZoneType in [ATK,DEF]:
			var row := _row(s,p,c,owner,zone)
			if row.is_empty(): continue
			var label := "%s%s区 · 当前%d张各受 3 点伤害" % ["己方" if owner == p else "对方","攻击" if zone == ATK else "防守",row.size()]
			out[label] = _play.bind(s,p,c,_burn.bind(s,p,c,owner,zone))
	return out

static func _burn(s: GameState,p: int,c: CardData,owner: int,zone: Enums.ZoneType) -> void:
	var fallen: Array[UnitInstance] = []
	for u: UnitInstance in _row(s,p,c,owner,zone):
		var hit := Damage.hit(s,u,3,null,false,true)
		if Damage.apply_hit(s,u,hit): fallen.append(u)
	for u: UnitInstance in fallen:
		# face_up_units 不再列出濒死者。leave 会按实体复查，也能排除已随载具离场的乘员。
		Units.leave(s,u,s.graveyard[owner],null,true,false,p)

static func _silence(s: GameState,p: int,c: CardData) -> Dictionary:
	if not player(s,p,c,1-p): return {}
	return _play(s,p,c,_ice.bind(s,p,c.id != "WD-77"))

static func _ice(s: GameState,p: int,conditional: bool) -> void:
	var victim := 1-p
	var after := Damage.observe_player(_finish_ice.bind(s,victim,conditional))
	s.apply_damage_to_player(victim,2,false,p,false,false,after)

static func _finish_ice(hit: Damage.Hit,s: GameState,victim: int,conditional: bool) -> void:
	if not conditional or (hit and not hit.divine and hit.completed(victim,2)):
		s.used["silence%d" % victim] = true

static func _seafolk(u: UnitInstance) -> bool:
	return u.card_data.card_type == VEHICLE and "海底人" in u.card_data.subtypes

static func _has_carrier(s: GameState,p: int) -> bool:
	for host: UnitInstance in s.boards[p].face_up_units():
		if _seafolk(host): return true
	return false

static func _water(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var key := Units.key(c)
	if not _has_carrier(s,p): return {}
	var out := {}
	for q: int in [1-p,p]:
		for u: UnitInstance in Units.all_units(s.boards[q],true):
			if preferred and u != preferred: continue
			if not _unit(s,p,c,u,key == "M1-110",false): continue
			var zone := "攻击" if u.current_zone == ATK else "防守"
			var position := "%s%s区 %d" % ["己方" if q==p else "对方",zone,u.slot_index+1]
			if u not in s.boards[q].face_up_units(): position = Units.label(p,u)
			match key:
				"M1-109":
					if q == p and _seafolk(u):
						out["保护 · %s · %s区 %d，抽一张牌" % [u.card_data.card_name,zone,u.slot_index+1]] = _wave.bind(s,p,c,u)
				"M1-110":
					out["移回手牌 · %s · %s" % [u.card_data.card_name,position]] = _wave.bind(s,p,c,u)
				"M1-111":
					for host: UnitInstance in s.boards[p].face_up_units(true):
						if host == u or not _seafolk(host) or not _unit(s,p,c,host,true,false): continue
						var pair := "收回 %s · 对 %s 伤害 4" % [Units.label(p,host),Units.label(p,u)]
						out[pair] = _wave.bind(s,p,c,u,host)
	return out

static func _wave(s: GameState,p: int,c: CardData,old: UnitInstance,carrier: UnitInstance = null) -> Dictionary:
	var u := old.current_target()
	match Units.key(c):
		"M1-109":
			if u.owner_id != p or not _seafolk(u) or not _unit(s,p,c,u,false,false): return {}
		"M1-110":
			# 海底人载具是使用条件，不是随后抽牌的前置对象。
			if not s.effect_chain.is_resolving and not _has_carrier(s,p): return {}
			if not _unit(s,p,c,u,true,false): return {}
		"M1-111":
			carrier = carrier.current_target()
			if carrier.owner_id != p or not _seafolk(carrier) or not _unit(s,p,c,carrier,true,false): return {}
			if not s.effect_chain.is_resolving and not _unit(s,p,c,u,false,false): return {}
	return _play(s,p,c,_apply_wave.bind(s,p,c,u,carrier))

static func _apply_wave(s: GameState,p: int,c: CardData,u: UnitInstance,carrier: UnitInstance) -> void:
	match Units.key(c):
		"M1-109":
			u.has_stealth = true
			s.draw_card(p)
		"M1-110":
			if _bounce(s,p,c,u): s.draw_card(p)
		"M1-111":
			if _bounce(s,p,c,carrier): strike(s,p,c,u,4)

static func _currents(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for q: int in [1-p,p]:
		for item: Dictionary in Magic.entries(s,q,true,c,p != q):
			var side := "己方" if p == q else "对方"
			var where: String = "%s%d · %s" % [side,item.index+1,item.card.card_name] if item.zone=="magic" else Magic.target_label(p,q,item,"己方")
			out["移回卡组底 · "+where] = _bottom.bind(s,p,c,q,item)
	return out

static func _bottom(s: GameState,p: int,c: CardData,q: int,item: Dictionary) -> Dictionary:
	if not Magic.present(s,q,item,c,p != q): return {}
	return _play(s,p,c,_sink.bind(s,q,item))

static func _sink(s: GameState,q: int,item: Dictionary) -> void:
	if not Magic._detach(s,q,item): return
	if item.card.is_extra_deck:
		s.removed[q].append(item.card)
		s.queue_banish_trigger(q,item.card,"magic")
	else: s.deck[q].append(item.card)
