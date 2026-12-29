extends RefCounted
## G1 与初期套牌的手牌规则和单位起动。入链时确认费用，结算时复查公开对象。
const R := preload("res://core/EarlyRules.gd")
const Search := preload("res://core/EarlySearch.gd")
const Targets := preload("res://core/EarlyTargets.gd")
const Group := preload("res://core/VehicleGroups.gd")
const Dark := Enums.Element.DARK

static func hand(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not s.has_priority(p) or c not in s.hand[p]: return out
	if c.id in ["G1-70","ST3-27"]:
		if not _has_dragon(s,p) or not s.boards[p].allows_unit(c): return out
		for z: Enums.ZoneType in [R.ATK,R.DEF]:
			for slot in 3:
				if s.boards[p].is_slot_empty(z,slot):
					out["暗2无3 · 放置暗影魔龙 · "+R.place_label(z,slot)] = R.instant(_place_dragon.bind(s,p,c,z,slot))
		return out
	if c.id == "G1-23" and not R.count(s,p,Enums.Element.WIND,2,2): return {}
	if c.id not in ["G1-22","G1-23"]: return {}
	for ally: UnitInstance in R.field_units(s,p,c,[p]):
		if c.id == "G1-22" and "天行者" not in ally.card_data.subtypes: continue
		var verb := "防止本回合全部伤害" if c.id == "G1-22" else "魔法抗性（3）和伤害不能被防止"
		out["舍弃 · %s · %s" % [R.label(p,ally),verb]] = R.instant(_protect.bind(s,p,c,ally))
	return out

static func _has_dragon(s: GameState,p: int) -> bool:
	if not R.count(s,p,Dark,2,5): return false
	for ally: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if "龙" in (ally.printed_traits_card if ally.printed_traits_card else ally.card_data).subtypes: return true
		for arm: Dictionary in ally.attached_arms:
			if "龙" in arm.card.subtypes: return true
	for item: Dictionary in R.Magic.entries(s,p,false):
		if "龙" in item.card.subtypes: return true
	return false

static func _place_dragon(s: GameState,p: int,c: CardData,z: Enums.ZoneType,slot: int) -> void:
	if not s.has_priority(p) or not _has_dragon(s,p): return
	if R.place(s,p,c,s.hand[p],z,slot): s.rule_action_resolved(p)

static func _protect(s: GameState,p: int,c: CardData,ally: UnitInstance) -> void:
	if not s.has_priority(p) or ally.owner_id != p or not R.target(s,p,c,ally): return
	if c.id == "G1-22" and "天行者" not in ally.card_data.subtypes: return
	if c.id == "G1-23" and not R.count(s,p,Enums.Element.WIND,2,2): return
	if not s.discard_card(p,c): return
	s.rule_action_resolved(p)
	if c.id == "G1-22": ally.prevent_all_damage = true
	else:
		ally.temporary_magic_resist = maxi(ally.temporary_magic_resist,3)
		ally.temporary_unpreventable = true

static func unit(s: GameState,u: UnitInstance,learned: CardData = null) -> Dictionary:
	var c := u.card_data
	var p := u.owner_id
	var out := {}
	var id := learned.id if learned else c.id
	match id:
		"G1-43":
			if s.blocks_effect_move(u,p): return {}
			for victim: UnitInstance in R.field_units(s,p,c,[1-p,p]):
				if victim == u: continue
				out["移出业火 · 16点神圣伤害 · "+R.label(p,victim)] = _flame.bind(s,u,victim)
		"G1-44","G1-51":
			for victim: UnitInstance in R.field_units(s,p,c,[1-p]):
				if id == "G1-51" and victim.current_zone != R.ATK: continue
				var kind := "指示物" if id == "G1-44" else "本回合"
				out["%s -2/-2 · %s" % [kind,R.label(p,victim)]] = _weaken.bind(s,u,victim,id)
		"G1-45":
			if s.blocks_effect_move(u,p): return {}
			for i in s.stones[p].size():
				var card: CardData = s.stones[p][i]
				if "圣骸" not in card.subtypes or not s.boards[p].allows_unit(card): continue
				for z: Enums.ZoneType in [R.ATK,R.DEF]:
					for slot in 3:
						if not s.boards[p].is_slot_empty(z,slot) and (u.current_zone != z or u.slot_index != slot): continue
						var label := "移入法力区 · 法力石%d · %s → %s" % [i+1,card.card_name,R.place_label(z,slot)]
						out[label] = _exchange.bind(s,u,s.stone_id(p,i),z,slot)
		"G1-47":
			for legion: CardData in s.graveyard[p]:
				if legion.card_name == "军团姬" and s.can_move_grave(p,legion):
					out = Targets.return_cards(s,p,c,[1-p],legion)
					break
		"G1-64":
			if not s.blocks_effect_move(u,p): out["卢梭尔移回手牌"] = R.move.bind(s,p,c,u,s.hand[p])
		"G1-65":
			out["尼采特 · 本回合 -2/+2"] = _strengthen.bind(s,u,-2,2,false)
		"G1-66":
			for z: Enums.ZoneType in [R.ATK,R.DEF]:
				for slot in 3:
					if s.boards[p].is_slot_empty(z,slot):
						out["放置模仿之影 4/4 · "+R.place_label(z,slot)] = _mimic.bind(s,p,z,slot)
		"G1-69":
			if s.active_player_id == p and not s.hand[1-p].is_empty():
				out["破坏"+c.card_name+" · 检视对方手牌并选一张舍弃"] = _discard.bind(s,1-p)
		"G1-70":
			if R.count(s,p,Dark,3,6): out["暗3无3 · 破坏暗影魔龙，本回合对方不能从手牌使用卡牌"] = _lock.bind(s,u)
		"ST3-27":
			if not shadow_dragon_ready(s,u): return {}
			out["暗3无3 · 移出暗影魔龙，取得本回合行动阶段"] = _take_action_phase.bind(s,p)
			var key := "shadow_dragon:%d" % u.get_instance_id()
			return EffectChain.ActivatedModel.wrap(s,p,key,out,1,shadow_dragon_ready.bind(s,u),_exile_shadow_dragon.bind(s,u),u)
		"G1-81": out = Targets.units_and_arms(s,p,c,false)
		"G1-83":
			for king: UnitInstance in R.field_units(s,p,c,[p,1-p]):
				if "王" in king.card_data.subtypes:
					out["获得王的战魂效果 · "+R.label(p,king)] = _king.bind(s,u,king)
		"S1-03":
			out["神速之鹰 · 本回合 -1/+0，得到飞翔"] = _strengthen.bind(s,u,-1,0,true)
		"S3-06": return _holy_ship(s,u)
	return R.activated(s,p,learned if learned else c,u,{},out)

static func shadow_dragon_ready(s: GameState,u: UnitInstance) -> bool:
	var p := u.owner_id
	return u.card_data.id == "ST3-27" and p != s.active_player_id and s.is_draw_response_window() \
		and R.active(s,u) and not u.effects_suppressed_this_turn and R.count(s,p,Dark,3,6) and not s.blocks_effect_move(u,p)

static func _exile_shadow_dragon(s: GameState,u: UnitInstance) -> void:
	R.Members.leave(s,u,s.removed[u.owner_id])

static func _take_action_phase(s: GameState,p: int) -> void:
	for ally: UnitInstance in R.Members.all_units(s.boards[p]):
		if ally.card_data.card_type == R.SPIRIT and "龙" in ally.card_data.subtypes:
			s.used["shadow_dragon_action_player"] = p
			return

static func _flame(s: GameState,source: UnitInstance,old: UnitInstance) -> void:
	var u := source.current_target()
	var p := source.owner_id
	var victim := old.current_target()
	if not R.target(s,p,source.card_data,victim) or not R.active(s,u) or s.blocks_effect_move(u,p): return
	s.leave_field(u,s.removed[p],null,false,false,p)
	if u not in s.boards[p].attack_slots + s.boards[p].defense_slots: R.damage(s,victim,16,source,true)

static func _weaken(s: GameState,source: UnitInstance,old: UnitInstance,id: String) -> void:
	var p := source.owner_id
	var u := old.current_target()
	if u.owner_id == p or not R.target(s,p,source.card_data,u): return
	if id == "G1-51":
		if u.current_zone == R.ATK: R.buff(s,u,-2,-2)
	elif u.can_receive_stat_modifiers():
		R.buff(s,u,-2,-2,false)
		R.buff(s,source.current_target(),2,2,false)

static func _exchange(s: GameState,source: UnitInstance,serial: int,z: Enums.ZoneType,slot: int) -> void:
	var p := source.owner_id
	var u := source.current_target()
	var i := s.stone_index(p,serial)
	if i < 0 or not R.active(s,u) or s.blocks_effect_move(u,p): return
	var card: CardData = s.stones[p][i]
	var board := s.boards[p]
	if not board.allows_unit(card) or "圣骸" not in card.subtypes: return
	if not board.is_slot_empty(z,slot) and (u.current_zone != z or u.slot_index != slot): return
	if not s.leave_field(u,s.stones[p],null,false,false,p): return
	var fresh := UnitInstance.new(card,p,slot,z)
	# 601.8 场内换区不会触发使用或放置进场。
	i = s.stone_index(p,serial)
	if i >= 0 and board.place_unit(fresh,z,slot): s.take_stone(p,i,fresh)

static func _strengthen(s: GameState,source: UnitInstance,ap: int,dp: int,fly: bool) -> void:
	var u := source.current_target()
	if not R.active(s,u): return
	R.buff(s,u,ap,dp)
	if fly: u.temporary_flying = true

static func _mimic(s: GameState,p: int,z: Enums.ZoneType,slot: int) -> void:
	var card := CardData.new("TOKEN-MIMIC","模仿之影指示物",R.SPIRIT,Dark,0,4,4)
	card.subtypes.assign(["歌手"])
	var u := UnitInstance.new(card,p,slot,z)
	if s.boards[p].place_unit(u,z,slot): PrintDuel.queue_placement_entry(s,u)

static func _discard(s: GameState,p: int) -> Dictionary:
	return {} if s.hand[p].is_empty() else Search.discard_choice(s,p,true)

static func _lock(s: GameState,source: UnitInstance) -> void:
	var u := source.current_target()
	if not R.active(s,u): return
	s.leave_field(u,s.graveyard[u.owner_id],null,false,true,source.owner_id)
	if not R.active(s,u):
		s.used["no_hand:%d" % (1-source.owner_id)] = true

## 834.1–2。只获得能力，自身姓名、特征、属性、数值不变。快照不依赖原卡继续留场。
static func _king(s: GameState,source: UnitInstance,old: UnitInstance) -> void:
	var u := source.current_target()
	var king := old.current_target()
	if not R.active(s,u) or not R.target(s,source.owner_id,source.card_data,king): return
	if "王" not in king.card_data.subtypes or king.effects_suppressed_this_turn: return
	for id: String in [king.card_data.id,CardDatabase.canonical_id(king.card_data)]:
		if id not in u.copied_kings: u.copied_kings.append(id)
	if king.card_data.first_strike: u.temporary_first_strike = true
	if king.card_data.has_piercing: u.temporary_piercing = true
	if king.card_data.has_flying: u.temporary_flying = true
	u.temporary_magic_resist = maxi(u.temporary_magic_resist,king.card_data.magic_resist)
	s.used["return_at_end_%d" % u.get_instance_id()] = source.owner_id
	s.refresh_print_effects()

static func _holy_ship(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var protect := {"起动1 · 本组群本回合不能成为对方魔法的对象":_protect_group.bind(s,u)}
	var out := R.activated(s,p,u.card_data,u,{},protect,"protect")
	var release := {}
	for i in u.mounted_spirits.size():
		var rider := Group.passenger(u,i)
		if not rider or s.blocks_effect_move(rider,p): continue
		for z: Enums.ZoneType in [R.ATK,R.DEF]:
			for slot in 3:
				if s.boards[p].is_slot_empty(z,slot):
					var title := "起动2 · 放置乘员%d · %s → %s" % [i+1,rider.card_data.card_name,R.place_label(z,slot)]
					release[title] = _release.bind(s,u,rider,z,slot)
	out.merge(R.activated(s,p,u.card_data,u,{},release,"release",2))
	return out

static func _release(s: GameState,old: UnitInstance,rider: UnitInstance,z: Enums.ZoneType,slot: int) -> void:
	var host := old.current_target()
	if not R.active(s,host): return
	for i in host.mounted_spirits.size():
		if Group.passenger(host,i) == rider:
			Group.release(s,host,i,z,slot)
			return

static func _protect_group(s: GameState,old: UnitInstance) -> void:
	var host := old.current_target()
	if not R.active(s,host): return
	for member: UnitInstance in preload("res://core/M1Units.gd").instances(host):
		if not member.allows_effect(host.owner_id,host.card_data): continue
		member.untargetable_magic = true
		for item: Dictionary in member.attached_enchantments + member.attached_arms:
			item["untargetable_magic"] = true
