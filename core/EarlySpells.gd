extends RefCounted
## 旧版文本不能从“抽”“破坏”等字样猜测整张牌的结算。
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice
const Declaration := preload("res://core/ActivatedEffect.gd").Declaration
const R := preload("res://core/EarlyRules.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Search := preload("res://core/EarlySearch.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const PLACED := ["G1-18","G1-26","G1-38","G1-80","S1-04","S2-05","S3-04","S3-05"]
const SIMPLE := ["G1-08","G1-16","G1-25","G1-27","G1-28","G1-29","GT-131","G1-53","GT-156","G1-54","G1-75","G1-76","S1-05","S1-06","S2-03","S2-04","WD-67"]
const DEATH_CURSES := ["S11-C-20","S11-D24","S11C-20","S9-132","ST2-55","WD-72"]
const TARGETED := ["SA-100","WD-80","ST2-42","S9-37"]

static func handles(c: CardData) -> bool:
	if c and c.id in TARGETED: return true
	return c and (c.id in PLACED or c.id in SIMPLE or c.id in Auras.ENCHANTS or c.id in DEATH_CURSES or c.id == "MR-60")

static func legal(s: GameState,p: int,c: CardData) -> bool:
	if not PrintDuel.Spells.legal(s,p,c): return false
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return false
	if c.id == "S1-06" and (s.active_player_id != p or s.current_phase != Enums.Phase.TURN_START): return false
	return true

## 与可用选择共用判定。选择为空时才取提示，避免提前展示隐藏手牌的名称或位置。
static func blocked_hint(s: GameState,p: int,c: CardData) -> String:
	if c.id == "S1-06" and (s.active_player_id != p or s.current_phase != Enums.Phase.TURN_START):
		return "仅限我方摸卡阶段。请在摸卡阶段的优先权窗口使用"
	if s.sea_blocks_card(p,c):
		return "命运之海已替代魔法区，无法放置此卡"
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return "本回合已使用过同名卡"
	if c.id in PLACED:
		if c.is_unique_on_field and Magic.has_named(s,p,c.card_name): return "场上唯一 · 已有同名魔法"
		return "当前不能放入魔法区"
	if c.id in Auras.ENCHANTS: return "场上没有符合结界条件的己方卡"
	match c.id:
		"G1-08": return "需要可放置的四费以下战魂和空战位"
		"G1-28": return "需要可移动的防守区战魂及同方空攻击位"
		"G1-29","GT-131": return "需要对方合计法力三以下、可移动的战魂"
		"G1-54": return "需要连锁中正在使用的四费以下战魂"
		"G1-76": return "需要墓地中可放置的亡灵战魂及空攻击位"
		"S2-04": return "需要能被指定的己方岩石战魂"
	return "请检查当前时点和可选目标"

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	if not legal(s,p,c): return {}
	if c.id in TARGETED: return _targeted(s,p,c,preferred)
	var board := s.boards[p]
	var out := {}
	if c.id in PLACED:
		for i in board.magic_destinations():
			if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,i) == Enums.ActionResult.SUCCESS:
				out["部署%s · 魔法区%d" % [c.card_name,i+1]] = _deploy.bind(s,p,c,i)
		return out
	if c.id in Auras.ENCHANTS:
		for host: UnitInstance in R.Members.all_units(board,true):
			if preferred and preferred != host: continue
			if Auras.can_attach(s,p,c,host):
				out["结界 · "+R.label(p,host)] = _enchant.bind(s,p,c,host)
		return out
	if c.id in DEATH_CURSES:
		if not s.can_pay_hand(p,c): return out
		for u: UnitInstance in R.field_units(s,p,c,[1-p,p]):
			if u.current_zone != DEF or (preferred and preferred != u): continue
			out["破坏 · "+R.label(p,u)] = _play.bind(s,p,c,_death_curse.bind(s,p,c,u))
		return out
	match c.id:
		"MR-60":
			if s.can_pay_hand(p,c):
				out["破坏己方所有战魂 · 获得本回合火法力"] = _play.bind(s,p,c,_fire_ants.bind(s,p,c))
		"G1-08":
			# 303.4.b。手牌个体和战位在结算时才选。
			if not _meeting(s,p).is_empty():
				out["放置手中4费以下战魂 · 回合末移出"] = _play.bind(s,p,c,_meeting.bind(s,p))
		"G1-25":
			out["抽二张，再选一张手牌舍弃"] = _play.bind(s,p,c,_wind.bind(s,p))
		"G1-16","G1-27","G1-28","G1-29","GT-131","WD-67":
			for u: UnitInstance in R.field_units(s,p,c,[p] if c.id == "WD-67" else [1-p,p],c.id not in ["G1-16","WD-67"]):
				if preferred and preferred != u: continue
				match c.id:
					"G1-16": out["控制者代受下一次伤害 · "+R.label(p,u)] = _target.bind(s,p,c,u,-1)
					"G1-27": out["移回手牌 · "+R.label(p,u)] = _target.bind(s,p,c,u,-1)
					"G1-28":
						if u.current_zone != DEF: continue
						for slot in 3:
							if s.boards[u.owner_id].is_slot_empty(ATK,slot):
								out["%s → 攻击区%d，抽1张" % [R.label(p,u),slot+1]] = _target.bind(s,p,c,u,slot)
					"G1-29","GT-131":
						if u.owner_id != p and u.field_total_cost() <= 3:
							out["移到卡组底 · "+R.label(p,u)] = _target.bind(s,p,c,u,-1)
					"WD-67": out["本回合免疫对方魔法 · "+R.label(p,u)] = _target.bind(s,p,c,u,-1)
		"G1-53","GT-156":
			return _time_targets(s,p,c,[])
		"G1-54":
			if s.effect_chain.is_resolving: return {}
			for link: Dictionary in s.effect_chain.items:
				if _pending_spirit(link):
					var who := "己方" if link.controller == p else "对方"
					out["破坏%s使用中战魂 · 连锁%d · %s" % [who,link.chain_index,link.card.card_name]] = _counter.bind(s,p,c,link)
		"G1-75":
			out["破坏双方费用不高于暗法力数的战魂 · 进入结束阶段"] = _play.bind(s,p,c,_ruin.bind(s,p,c))
		"G1-76":
			for undead: CardData in s.graveyard[p]:
				if not s.can_move_grave(p,undead) or undead.card_type != SPIRIT or "亡灵" not in undead.subtypes or not board.allows_unit(undead): continue
				for i in 3:
					if board.is_slot_empty(ATK,i):
						out["放置%s · 攻击区%d，本回合不能攻击" % [undead.card_name,i+1]] = _revive.bind(s,p,c,undead,i)
		"S1-05","S2-03":
			var mark := "鸟" if c.id == "S1-05" else "岩石"
			out["检视顶五张 · 选择一至两张%s战魂" % mark] = _play.bind(s,p,c,Search.offer.bind(s,p,mark,5,2))
		"S1-06":
			out["所有战魂回手"] = _play.bind(s,p,c,_storm.bind(s,p,c))
		"S2-04":
			for u: UnitInstance in R.field_units(s,p,c,[p]):
				if "岩石" in u.card_data.subtypes:
					out["破坏%s · 对方所有战魂受3伤" % R.label(p,u)] = _landslide.bind(s,p,c,u)
	return out

static func _targeted(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var out := {}
	if c.id in ["WD-80","ST2-42"]:
		# 官网 L149 指定 WD、S7。ST2 的原卡没有限定对方。
		for owner: int in [1-p,p]:
			if owner == p and c.id == "WD-80": continue
			for item: Dictionary in Magic.entries(s,owner,true,c,owner != p):
				if not Magic.can_move(s,owner,item,p): continue
				var action := Magic.return_to_hand.bind(s,owner,item,p,c,true)
				out["移至卡组顶 · "+Magic.target_label(p,owner,item)] = _play.bind(s,p,c,action)
		return out
	var side := p if c.id == "S9-37" else 1-p
	for u: UnitInstance in R.Members.all_units(s.boards[side]):
		if preferred and preferred != u: continue
		if not _valid_target(s,p,c,u): continue
		var label := "伤害不能被防止" if c.id == "S9-37" else "移回手牌"
		out[label+" · "+R.label(p,u)] = _play.bind(s,p,c,_apply_spell.bind(s,p,c,u))
	return out

static func _valid_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not u: return false
	if c.id == "SA-100":
		return u.owner_id != p and u.field_total_cost() <= 3 and R.target(s,p,c,u,true)
	return u.owner_id == p and u.has_element(Enums.Element.WATER) \
		and u.card_data.card_type in [SPIRIT,Enums.CardType.VEHICLE] and R.target(s,p,c,u,false,false)

static func _apply_spell(s: GameState,p: int,c: CardData,old: UnitInstance) -> void:
	var u := old.current_target()
	if not _valid_target(s,p,c,u): return
	if c.id == "S9-37": u.temporary_unpreventable = true
	else: R.move(s,p,c,u,s.hand[u.owner_id])

static func _deploy(s: GameState,p: int,c: CardData,index: int) -> void:
	index = s.boards[p].placement_slot(index)
	if not legal(s,p,c) or ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,index) != Enums.ActionResult.SUCCESS: return
	if not s.boards[p].place_magic(c,index): return
	s.consume_play_source(p,c)

static func _enchant(s: GameState,p: int,c: CardData,host: UnitInstance) -> void:
	host = host.current_target()
	if not legal(s,p,c) or not Auras.can_attach(s,p,c,host): return
	s.consume_play_source(p,c)
	Auras.attach(s,p,c,host)

static func _play(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	if not legal(s,p,c): return {}
	s.consume_play_source(p,c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	return PrintDuel.Spells.Draw._finish(s,p,c,PrintDuel.resolve(action))

static func _death_curse(s: GameState,p: int,c: CardData,unit: UnitInstance) -> void:
	var target := unit.current_target()
	if R.target(s,p,c,target) and target.current_zone == DEF:
		R.Members.leave(s,target,s.graveyard[target.owner_id],null,true,false,p)

static func _fire_ants(s: GameState,p: int,c: CardData) -> void:
	for u: UnitInstance in R.field_units(s,p,c,[p]):
		if not R.target(s,p,c,u): continue
		R.Members.leave(s,u,s.graveyard[p],null,true,false,p,false,true,s.gain_turn_mana.bind(p,Enums.Element.FIRE))

static func _meeting(s: GameState,p: int) -> Dictionary:
	var out := {}
	for cand: CardData in s.hand[p]:
		if cand.card_type != SPIRIT or s.hand_total(p,cand) > 4 or not s.boards[p].allows_unit(cand): continue
		for z: Enums.ZoneType in [ATK,DEF]:
			for i in 3:
				if s.boards[p].is_slot_empty(z,i):
					out["置入 %s · %s" % [cand.card_name,R.place_label(z,i)]] = _summon.bind(s,p,cand,z,i)
	return out

static func _summon(s: GameState,p: int,cand: CardData,z: Enums.ZoneType,i: int) -> void:
	if s.hand_total(p,cand) > 4: return
	var u := R.place(s,p,cand,s.hand[p],z,i)
	if u: s.used["banish_at_end_%d" % u.get_instance_id()] = p

static func _wind(s: GameState,p: int) -> Dictionary:
	R.draw(s,p,2)
	return Search.discard_choice(s,p) if not s.is_game_over else {}

static func _target(s: GameState,p: int,c: CardData,unit: UnitInstance,slot: int) -> Dictionary:
	var u := unit.current_target()
	if not R.target(s,p,c,u,c.id not in ["G1-16","WD-67"]): return {}
	if c.id == "G1-28" and (u.current_zone != DEF or u not in s.boards[u.owner_id].face_up_units() or not s.boards[u.owner_id].is_slot_empty(ATK,slot)): return {}
	if c.id in ["G1-29","GT-131"] and (u.owner_id == p or u.field_total_cost() > 3): return {}
	if c.id == "WD-67" and u.owner_id != p: return {}
	return _play(s,p,c,_apply_target.bind(s,p,c,u,slot))

static func _apply_target(s: GameState,p: int,c: CardData,u: UnitInstance,slot: int) -> void:
	match c.id:
		"G1-16": DamageResolver.set_redirect_to_owner(s,u)
		"G1-27": R.move(s,p,c,u,s.hand[u.owner_id])
		"G1-28":
			if s.move_unit(u,ATK,slot): R.draw(s,p)
		"G1-29","GT-131": R.move(s,p,c,u,s.deck[u.owner_id])
		"WD-67": u.temporary_enemy_magic_immunity = true

static func _pending_spirit(link: Dictionary) -> bool:
	return link.source_zone == "hand" and not link.face_down and link.card.card_type == SPIRIT and int(link.get("total_cost",link.card.total_cost)) <= 4

static func _counter(s: GameState,p: int,c: CardData,target: Dictionary) -> void:
	if not s.effect_chain.is_resolving or not legal(s,p,c): return
	for i in s.effect_chain.items.size():
		var link: Dictionary = s.effect_chain.items[i]
		if not is_same(link,target) or not _pending_spirit(link): continue
		s.effect_chain.items.remove_at(i)
		s.consume_play_source(p,c)
		s.graveyard[link.controller].append(link.card)
		s.record_grave(link.controller,link.card,"chain",true)
		s.send_spell_to_grave(p,c)
		return

static func _ruin(s: GameState,p: int,c: CardData) -> void:
	var x := s.available_mana(p).count(Enums.Element.DARK)
	if preload("res://core/M23Effects.gd").rainbow(s,p):
		var end := mini(s.stones[p].size(),s.mana_zone[p].size())
		x = end - s.available_mana(p).slice(0,end).count(-1) + s.available_mana(p).slice(end).count(Enums.Element.DARK)
	var victims := []
	for side: int in [p,1-p]:
		for u: UnitInstance in R.Members.all_units(s.boards[side]):
			if u.field_total_cost() <= x and R.target(s,p,c,u): victims.append(u)
	for victim: UnitInstance in victims:
		R.Members.leave(s,victim,s.graveyard[victim.owner_id],null,true,false,p)
	if s.effect_chain.is_resolving: s.end_after_chain = true
	else: s.next_turn(true)

static func _revive(s: GameState,p: int,c: CardData,dead: CardData,i: int) -> void:
	if not legal(s,p,c) or not s.can_move_grave(p,dead) or dead not in s.graveyard[p] or not s.boards[p].allows_unit(dead) or not s.boards[p].is_slot_empty(ATK,i): return
	s.consume_play_source(p,c)
	var u := R.place(s,p,dead,s.graveyard[p],ATK,i)
	if u: u.apply_effect_flag(&"no_attack_this_turn",p)
	s.send_spell_to_grave(p,c)

static func _storm(s: GameState,p: int,c: CardData) -> void:
	for side: int in [1-p,p]:
		for u: UnitInstance in R.Members.all_units(s.boards[side],true):
			if not R.target(s,p,c,u,true): continue
			R.Members.leave(s,u,s.hand[side],null,false,false,p)

static func _landslide(s: GameState,p: int,c: CardData,rock: UnitInstance) -> void:
	var from := rock.current_target()
	if not R.target(s,p,c,from) or from.owner_id != p or "岩石" not in from.card_data.subtypes or not legal(s,p,c): return
	s.consume_play_source(p,c)
	if not R.Members.leave(s,from,s.graveyard[p],null,true,false,p): return
	for victim: UnitInstance in R.Members.all_units(s.boards[1-p]):
		if not R.target(s,p,c,victim): continue
		var before := victim.current_dp
		R.damage(s,victim,3)
		if not victim.is_destroyed(): victim.carried_damage += maxi(0,before-victim.current_dp)
	s.send_spell_to_grave(p,c)

## 303.2。墓地是公开区域。有多余对象时先选足五张再入链，顺序留到结算时决定。
class SelectMore extends RefCounted:
	var build: Callable
	func stage(_keep: RefCounted) -> void: pass

static func _rewind_count(c: CardData) -> int:
	return 4 if c.id == "GT-156" else 5

static func _time_targets(s: GameState,p: int,c: CardData,picked: Array) -> Dictionary:
	var required := _rewind_count(c)
	var pool := []
	var out := {}
	for i in s.graveyard[p].size():
		if i in picked or s.graveyard[p][i].card_type != SPIRIT or not s.can_move_grave(p,s.graveyard[p][i],"deck"): continue
		pool.append(i)
	if pool.size()+picked.size() < required: return {}
	if pool.size()+picked.size() == required:
		return {("选定%d张战魂 · 置底后判定治疗" % required):_time_declaration(s,p,c,picked+pool)}
	for i: int in pool:
		var next := picked+[i]
		var title := "选择%d/%d · 墓地%d · %s" % [next.size(),required,i+1,s.graveyard[p][i].card_name]
		if next.size() == required: out[title] = _time_declaration(s,p,c,next)
		else:
			out[title] = EffectChain.preselect(_time_targets.bind(s,p,c,next))
	return out

static func _time_declaration(s: GameState,p: int,c: CardData,picked: Array) -> Callable:
	var targets: Array[GraveChoice] = []
	for i: int in picked:
		var target := GraveChoice.new()
		target.owner = p
		target.index = i
		target.card = s.graveyard[p][i]
		targets.append(target)
	var declaration := Declaration.new()
	declaration.validate = func() -> bool:
		return targets.all(func(target: GraveChoice) -> bool: return target.present(s) and s.can_move_grave(p,target.card,"deck",p))
	declaration.prepare = func() -> void:
		for target: GraveChoice in targets:
			target.declare(s)
	declaration.action = _time.bind(s,p,c,targets)
	return declaration.perform.bind(declaration)

static func _time(s: GameState,p: int,c: CardData,targets: Array[GraveChoice]) -> Dictionary:
	if not legal(s,p,c): return {}
	var pool := s.graveyard[p].duplicate()
	var remaining := []
	for target: GraveChoice in targets:
		var candidate := target.reference if target.reference else target.card
		if candidate in pool and s.can_move_grave(p,candidate,"deck"):
			pool.erase(candidate)
			remaining.append(candidate)
	if remaining.is_empty(): return {}
	return _play(s,p,c,_order.bind(s,p,remaining,0,_rewind_count(c)))

static func _order(s: GameState,p: int,targets: Array,placed: int,required: int) -> Dictionary:
	if targets.is_empty():
		if placed == required: s.heal_by_magic(p,7)
		return {}
	var out := {}
	for i in targets.size():
		var action := "移出游戏" if targets[i].is_extra_deck else "置底"
		out["%s · 第%d张 · %s" % [action,i+1,targets[i].card_name]] = _put_bottom.bind(s,p,targets,i,placed,required)
	return out

static func _put_bottom(s: GameState,p: int,targets: Array,index: int,placed: int,required: int) -> Dictionary:
	var c: CardData = targets[index]
	if c not in s.graveyard[p] or not s.can_move_grave(p,c,"deck"): return {}
	c = s.take_grave_entry({"owner":p,"index":s.graveyard[p].find(c),"card":c})
	if c.is_extra_deck:
		s.removed[p].append(c)
		s.queue_banish_trigger(p,c,"graveyard")
	else:
		s.deck[p].append(c)
		placed += 1
	var left := targets.duplicate()
	left.remove_at(index)
	s.refresh_print_effects()
	return _order(s,p,left,placed,required)
