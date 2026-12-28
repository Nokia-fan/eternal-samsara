extends RefCounted
## 按真实去向登记触发。送墓、破坏、移出与单纯离场分别判定。
const R := preload("res://core/EarlyRules.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Search := preload("res://core/EarlySearch.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const LIGHT := Enums.Element.LIGHT

static func on_grave(s: GameState,p: int,c: CardData,zone: String,destroyed: bool,enabled: bool) -> void:
	if enabled:
		if c.id == "G1-06" and zone in ["hand","field"]: s.queue_card_event(p,c,_choices)
		if c.id == "G1-24" and zone == "field": s.queue_card_event(p,c,_choices)
		if c.id == "G1-71" and zone != "stone": s.queue_card_event(p,c,_choices)
		if c.id == "S1-04" and zone == "magic" and destroyed and R.magic_active(s,c): s.queue_card_event(p,c,_choices)
	if zone == "field" and c.card_type == SPIRIT and ("英灵" in c.subtypes or "圆桌骑士" in c.subtypes):
		for cup: CardData in s.boards[p].magic_slots:
			if cup and cup.id == "G1-80" and R.magic_active(s,cup): s.queue_card_event(p,cup,_choices)
	if zone == "stone" or R.Magic.is_spell(c):
		for entry: Dictionary in R.Magic.entries(s,1-p,false):
			if entry.card.id == "G1-74" and R.magic_active(s,entry.card):
				s.queue_card_event(1-p,entry.card,_choices)

static func on_stone(s: GameState,p: int) -> void:
	for c: CardData in s.boards[p].magic_slots:
		if c and c.id == "G1-38" and R.magic_active(s,c): s.queue_card_event(p,c,_choices)

## 801.4、907.2。白玫瑰看破坏时的手牌、空位和墓地，不能拿刚被破坏的卡或占其位置。
static func on_destroy(s: GameState,p: int,c: CardData) -> void:
	if not s.print_mode or "圣灵" not in c.subtypes or not R.count(s,p,LIGHT,2,3): return
	for rose: CardData in s.hand[p]:
		if rose.id != "G1-50" or not s.boards[p].allows_unit(rose): continue
		if rose.card_name == c.card_name: return
		var slots := PrintDuel.placement_options(s,p,rose,s.hand[p]).keys()
		if slots.is_empty(): return
		# 200.4.e。没有限定为我方墓地，两个墓地各自按拥有者和位置定位。
		var dead := []
		for owner: int in [p,1-p]:
			for i in s.graveyard[owner].size():
				var target: CardData = s.graveyard[owner][i]
				if s.can_move_grave(owner,target,"stone",p):
					dead.append({"owner":owner,"index":i,"card":target})
		if not dead.is_empty():
			s.queue_card_event(p,rose,_choices,{"effect_kind":"rule","rose_hand":true,"slots":slots,"dead":dead})
		break

static func on_leave(s: GameState,u: UnitInstance,destroyed: bool,controller: int,muted_on_arrival: bool) -> void:
	var p := u.owner_id
	if u.face_down or u.effects_suppressed_this_turn: return
	if muted_on_arrival and u.card_data.id in ["G1-49","G1-50","G1-83"]: return
	match u.card_data.id:
		"G1-15":
			if destroyed: s.player_hp[p] = mini(30,s.player_hp[p]+3)
		"G1-49":
			if controller != p: s.queue_card_event(p,u.card_data,_choices)
		"G1-50","G1-83":
			s.queue_card_event(p,u.card_data,_choices)
		"S3-02":
			if destroyed: s.queue_card_event(p,u.card_data,_choices)

static func _choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var out := {}
	match c.id:
		"G1-06": return Search.offer(s,p,"柏骥",0,1,true)
		"G1-24","G1-38","S1-04":
			return {c.card_name+" · 抽1张牌":R.draw.bind(s,p)}
		"G1-49": return Search.offer(s,p,"瓦尔基莉",0,1)
		"G1-50":
			if event.get("rose_hand",false):
				if c not in s.hand[p] or not s.boards[p].allows_unit(c): return {}
				for zone: Enums.ZoneType in [R.DEF,R.ATK]:
					for i in 3:
						var label := PrintDuel.placement_label(c,zone,i,false)
						if label in event.slots and s.boards[p].is_slot_empty(zone,i):
							out[label] = _rose_stone.bind(s,event,zone,i)
				return R.optional(out,"保留白玫瑰")

			for ally: CardData in s.hand[p]:
				if "圣灵" not in ally.subtypes or s.hand_total(p,ally)>6: continue
				out.merge(PrintDuel.placement_options(s,p,ally,s.hand[p]))
		"G1-71":
			for dead: CardData in s.graveyard[p]:
				if dead.card_type != SPIRIT or "亡灵" not in dead.subtypes or dead.total_cost > 4: continue
				out.merge(PrintDuel.placement_options(s,p,dead,s.graveyard[p]))
			R.optional(out,"不放置亡灵")
		"G1-74":
			for side: int in [1-p,p]:
				if not s.player_immune_to(side,p):
					out[("对方" if side != p else "己方")+"玩家 · 2点黑暗伤害"] = s.apply_damage_to_player.bind(side,2,false,p)
		"G1-80": return R.optional({"圣杯 · 抽1张牌":R.draw.bind(s,p)},"不抽牌")
		"G1-83": return Search.offer(s,p,"精灵",6,1,true)
		"S3-02":
			for angel: CardData in s.hand[p]:
				if not Search.matches(angel,"座天使"): continue
				if not preload("res://core/M23Effects.gd").meets(s,p,angel.element_cost): continue
				out.merge(PrintDuel.placement_options(s,p,angel,s.hand[p]))
		"S3-03":
			if event.get("from_hand",false):
				return R.optional(PrintDuel.placement_options(s,p,c,s.hand[p]),"保留达菲罗斯")
			var source: UnitInstance = event.unit
			for victim: UnitInstance in R.field_units(s,p,c,[1-p]):
				var key := "throne:%d:%d" % [source.get_instance_id(),victim.get_instance_id()]
				if not s.used.has(key): out["攻击力-2 · "+R.label(p,victim)] = _weaken.bind(s,p,c,key,victim)
	return out

## 826.3。指定墓地牌后才处理实际放置，使完整的选择发生在放置和置石之前。
static func _rose_stone(s: GameState,event: Dictionary,zone: Enums.ZoneType,slot: int) -> Dictionary:
	var out := {}
	var p: int = event.owner_id
	for item: Dictionary in event.dead:
		if not _in_grave(s,p,item): continue
		var title := "置入法力区 · %s墓地%d · %s" % ["己方" if p == item.owner else "对方",item.index+1,item.card.card_name]
		out[title] = PrintDuel._place_by_effect.bind(s,p,event.card,s.hand[p],zone,slot,false,_stone.bind(s,p,item))
	return out

static func _in_grave(s: GameState,p: int,item: Dictionary) -> bool:
	return s.can_move_grave(item.owner,item.card,"stone",p) and item.index < s.graveyard[item.owner].size() and s.graveyard[item.owner][item.index] == item.card

static func _stone(s: GameState,p: int,item: Dictionary) -> void:
	if not _in_grave(s,p,item): return
	s.graveyard[item.owner].remove_at(item.index)
	s.add_stone(p,item.card,false,false,"grave",item.owner)

## 305.2–4。每份成功结算的魔法仅广播一次。起动、盖放、结算失败均不算。
static func on_spell(s: GameState,caster: int,card: CardData,total_cost: int) -> void:
	if not s.print_mode or s.is_game_over or not R.Magic.is_spell(card): return
	for p: int in [s.active_player_id,1-s.active_player_id]:
		var board := s.boards[p]
		for i in board.magic_slots.size():
			var m: CardData = board.magic_slots[i]
			if m and m.id == "S3-04":
				var marks := preload("res://core/FieldCounters.gd")
				marks.add(s,marks.magic(s,p,i),"灵能")
		for angel: UnitInstance in board.face_up_units():
			if angel.has_skill("S3-02") and R.count(s,p,LIGHT,3,3): R.buff(s,angel,1,1)
			if angel.has_skill("S3-03") and p != caster and R.count(s,p,LIGHT,3,4):
				s.queue_card_event(p,angel.card_data,_choices,{"unit":angel})
		if total_cost < 4 or not R.count(s,p,LIGHT,2,3): continue
		for candidate: CardData in s.hand[p]:
			if candidate.id == "S3-03" and board.allows_unit(candidate):
				s.queue_card_event(p,candidate,_choices,{"from_hand":true,"effect_kind":"rule"})
				break

static func _weaken(s: GameState,p: int,c: CardData,key: String,victim: UnitInstance) -> void:
	if s.used.has(key): return
	s.used[key] = true
	var target := victim.current_target()
	if R.target(s,p,c,target): R.buff(s,target,-2,0)
