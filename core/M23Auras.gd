extends RefCounted
## 209.6 常驻修正只计算本轮贡献值，统一由 EarlyAuras.apply_delta 写回。
## 不重置伤害、临时修正或指示物。组群的基础卡、乘员和结界逐张确认。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Costs := preload("res://core/HandCost.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const FIRE := Enums.Element.FIRE
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL

static func flag(u: UnitInstance,key: StringName,active: bool) -> void:
	if active: u.set_meta(key,true)
	elif u.has_meta(key): u.remove_meta(key)

static func live(s: GameState,u: UnitInstance) -> bool:
	return not u.face_down and not A.Fantasy.non_keyword_suppressed(s,u)

static func host(s: GameState,u: UnitInstance) -> UnitInstance:
	if u.slot_index < 0 or u.slot_index >= 3: return u
	var b := s.boards[u.owner_id]
	var base: UnitInstance = (b.attack_slots if u.current_zone == ATK else b.defense_slots)[u.slot_index]
	return base if base else u

static func grave_count(s: GameState,p: int) -> int:
	var n := 0
	for card: CardData in s.graveyard[p]:
		if R.sid(card) == "M3-70": n += 1
	return 0 if n and R.grave_muted(s) else n

static func aura(s: GameState,u: UnitInstance) -> Vector2i:
	var p := u.owner_id
	var c := u.card_data
	var traits := c.subtypes
	var muted := Costs.muted(s)
	var base := host(s,u)
	# 组群先判龙骨枪免疫，再核低费结界的自动式修正。特殊能力不受此免疫。
	u.g2_extra_attacks = 0
	u.g2_dragon_ward = false
	if not muted:
		for part: UnitInstance in A.Members.instances(base):
			for item: Dictionary in part.attached_enchantments:
				if item.card.id == "G2-172" and u.allows_effect(item.owner_id,item.card,false,"automatic"):
					u.g2_dragon_ward = true
	var bonus := Vector2i.ZERO
	var advance := false
	var flying := false
	var suppressed := false
	var ward := false
	var blade_ward := false
	var spirit := A.spirit(c)
	var no_special := false
	var unstoppable := false
	var resist := false
	var grave := grave_count(s,p) if spirit and "战骸" in traits else 0
	flag(u,&"m23_grave_ward",grave > 0)
	bonus += grave*Vector2i.ONE
	if live(s,u):
		for id: String in R.abilities_of(u):
			match id:
				"M2-18","M3-01": no_special = true
				"M2-24": u.double_attack = p == s.active_player_id
				"M2-65": bonus += (s.removed[0].size()+s.removed[1].size())*Vector2i.ONE
				"M3-31":
					if u.mounted_spirits.is_empty(): bonus.y -= 6
				"M3-32":
					if s.calendar_month in [1,12]: bonus.x += 2
				"M3-56":
					if R.meets(s,p,{FIRE:1}):
						bonus += Vector2i(2,2)
						advance = true
					if R.meets(s,p,{WATER:1}):
						bonus += Vector2i(2,2)
						u.enchanted_piercing = true
				"M3-119":
					if R.meets(s,p,{EARTH:1}):
						bonus += Vector2i(2,2)
						u.enchanted_first = true
	if spirit:
		for ally: UnitInstance in A.Members.all_units(s.boards[p]):
			if not live(s,ally): continue
			for key: String in R.abilities_of(ally):
				if key not in ["M2-13","M2-37","M2-38","M3-52"]: continue
				if not u.allows_effect(p,ally.card_data,false,"automatic"): continue
				match key:
					"M2-13":
						if "黄道卫士" in c.card_name: no_special = true
					"M2-37": advance = true
					"M2-38":
						if R.meets(s,p,{EARTH:5,NEUTRAL:3}): bonus += Vector2i(5,5)
					"M3-52":
						if "植物" in traits: bonus.y += 1
		if not muted:
			for m: CardData in s.boards[p].magic_slots:
				if not m or not u.allows_effect(p,m): continue
				match R.sid(m):
					"M2-112":
						if "英灵" in traits: bonus.x += 1
					"M2-113":
						if "战士" in traits: bonus.y += 1
			for m: CardData in s.boards[1-p].magic_slots:
				if R.sid(m) == "M2-79" and u.can_lose_effects() and not s.boards[p].immune_to_opponent_magic_effects(u,m):
					suppressed = true
		if "圆桌骑士" in traits:
			for arm: Dictionary in u.attached_arms:
				if R.sid(arm.card) == "M3-40":
					u.enchanted_regeneration += 3
					resist = true
	## 803.2 组群效果适用于所有组群成员。写「此卡结界的」则只给所指的那一张。
	for member: UnitInstance in A.Members.instances(base):
		if live(s,member) and u.allows_effect(member.owner_id,member.card_data,false,"automatic"):
			for key: String in R.abilities_of(member):
				match key:
					"M2-14","M3-26":
						if base == u and member != u: bonus += Vector2i.ONE
					"M2-18": no_special = true
					"M2-44": unstoppable = true
		if muted: continue
		for entry: Dictionary in member.attached_enchantments:
			var enchant: CardData = entry.card
			if enchant.id in ["G2-172","G2-183"] and u.allows_effect(entry.owner_id,enchant,false,"keyword"):
				advance = true
				if enchant.id == "G2-172": u.enchanted_first = true
			if not u.allows_effect(entry.owner_id,enchant): continue
			match R.sid(enchant):
				"G2-172": bonus += Vector2i(6,6)
				"G2-183":
					if p == s.active_player_id: u.g2_extra_attacks += 1
				"M2-76":
					u.enchanted_first = true
					bonus += Vector2i(2,2)
				"M3-76": u.enchanted_regeneration += 2
				"M3-81": ward = true
				"M2-83": u.enchanted_first = true
				"S7-123": u.enchanted_first = true
				"M2-94","M2-95","M2-100","M3-95":
					match R.sid(enchant):
						"M2-94": u.enchanted_piercing = true
						"M2-95","M2-100": advance = true
						"M3-95": flying = true
			if u != member: continue
			match R.sid(enchant):
				"M2-81": bonus.y += 2
				"S7-123": bonus.x += 2
				"S7-124":
					bonus.y += 2
					u.enchanted_regeneration += 2
				"M2-83","M2-100": bonus += Vector2i(2,2)
				"M2-93","M2-94","M2-95","M2-103","M3-95": bonus += Vector2i.ONE
				"M3-104","M3-116","M8-95":
					if R.meets(s,entry.owner_id,{DARK:3}):
						bonus += (5 if R.sid(enchant) == "M3-104" else 10)*Vector2i.ONE
				"M4-95":
					if R.meets(s,entry.owner_id,{DARK:2}):
						bonus += 3*Vector2i.ONE
						blade_ward = true
	flag(u,&"m23_blade_ward",blade_ward)
	flag(u,&"m23_advance",advance)
	flag(u,&"m23_flying",flying)
	flag(u,&"m23_suppressed_keywords",suppressed)
	flag(u,&"m23_rule_ward",ward)
	flag(u,&"m23_no_special",no_special)
	flag(u,&"m23_unpreventable",unstoppable)
	flag(u,&"m23_resist_four",resist)
	var previous: int = u.get_meta("m23_defense",0)
	if previous != bonus.y: u.set_meta("m23_defense",bonus.y)
	flag(u,&"m23_recheck",previous > bonus.y and u.current_dp > 0)
	return bonus

static func refresh(s: GameState) -> bool:
	var changed := false
	for p in 2:
		for base: UnitInstance in s.boards[p].attack_slots+s.boards[p].defense_slots:
			if not base or base.face_down: continue
			for u: UnitInstance in A.Members.instances(base):
				if u.get_meta("aura_lethal",false):
					u.remove_meta("aura_lethal")
					if not u.is_destroyed(): continue
					if A.destroy(u,s): changed = true
					if u == base: break
				if not R.has_ability(u,"M2-59") and not u.get_meta("m23_check_missing",false): continue
				var ready := R.has_ability(u,"M2-59") and A.triggers(s,u) and u.attached_arms.is_empty() and u.attached_enchantments.is_empty()
				if not ready:
					if u.get_meta("m23_check_missing",false):
						for e: Dictionary in s.pending_leave_triggers.duplicate():
							if e.get("m23_without_enchant") == u: s.pending_leave_triggers.erase(e)
					flag(u,&"m23_check_missing",false)
				elif not u.get_meta("m23_check_missing",false):
					# 放置后再结界的多步规则须先结清，才可确认「没有结界卡牌」。
					flag(u,&"m23_check_missing",true)
					s.queue_card_event(p,u.card_data,_missing,{"unit":u,"m23_without_enchant":u})
	return changed

static func _missing(s: GameState,e: Dictionary) -> Dictionary:
	var u: UnitInstance = e.unit
	if not R.has_ability(u,"M2-59") or not A.triggers(s,u) or not u.attached_arms.is_empty() or not u.attached_enchantments.is_empty(): return {}
	return {"没有结界卡牌 · 破坏"+u.card_data.card_name:A.destroy.bind(u,s)}

static func additional_damage(s: GameState,source: UnitInstance) -> int:
	if not s.print_mode or not source or not source.card_data or source.card_data.card_type != A.VEHICLE: return 0
	var n := 0
	for i in source.mounted_spirits.size():
		var rider := A.Groups.passenger(source,i)
		if not R.has_ability(rider,"M2-20"): continue
		if live(s,rider) and source.allows_effect(rider.owner_id,rider.card_data): n += 1
	return n

static func hand_instant(s: GameState,p: int,c: CardData) -> bool:
	if R.sid(c) == "M3-113" and s.calendar_month in [1,12]: return true
	if not A.spirit(c,"人鱼"): return false
	for ally: UnitInstance in A.Members.all_units(s.boards[p]):
		if R.has_ability(ally,"M3-21") and live(s,ally): return true
	return false

static func blocked_spirit(u: UnitInstance,p: int,source: CardData) -> bool:
	if not u.get_meta("m23_grave_ward",false) or p not in [0,1]: return false
	var s := u.duel_state()
	if not s: return false
	for member: UnitInstance in A.Members.all_units(s.boards[p]):
		if member.card_data == source: return true
	return false
