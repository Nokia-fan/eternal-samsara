extends RefCounted

## 持续魔法的选择由实际控制者作出。每一份来源以所在位置和本次入场序号区分。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Rules := preload("res://core/EarlyRules.gd")
const Costs := preload("res://core/HandCost.gd")
const Quick := preload("res://core/M1Quick.gd")
const Order := preload("res://core/M1Order.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const DARK := Enums.Element.DARK
const ACTIVE := ["M1-119","M1-127","M1-137"]
const IDS := ACTIVE+["M1-100","M1-125","M1-128","M1-142","M1-143"]

static func _skip() -> void:
	pass

static func _optional(out: Dictionary) -> Dictionary:
	if not out.is_empty(): out["不发动"] = _skip
	return out

static func _item(s: GameState,p: int,i: int) -> Dictionary:
	var b := s.boards[p]
	return {"zone":"magic","index":i,"generation":b.magic_generation[i],"card":b.magic_slots[i]}

static func _same(s: GameState,p: int,slot: int,c: CardData,generation: int) -> bool:
	var b := s.boards[p]
	if b.magic_slots[slot]!=c or b.magic_generation[slot]!=generation or not Rules.magic_active(s,c): return false
	if Units.key(c)=="M1-127": return s.available_mana(p).count(Enums.Element.EARTH)>=2
	return true

static func abilities(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	if slot<0 or slot>=s.boards[p].magic_slots.size(): return {}
	var item := _item(s,p,slot)
	if not _same(s,p,slot,c,item.generation): return {}
	var out := {}
	match Units.key(c):
		"M1-119": out = Units.movement(s,p,c,p)
		"M1-127":
			if can_search(s,p): out["破坏焕发 · 检索战魂或载具放进法力区"] = _bloom.bind(s,p,item)
		"M1-137":
			if not s.deck[p].is_empty() and can_search(s,p):
				out["盈月 · 展示卡组顶一张，强化所有狼人"] = _moon.bind(s,p,c)
	var key := "%s:%d:%d:%d" % [Units.key(c),p,slot,item.generation]
	return Act.wrap(s,p,key,out,1,_same.bind(s,p,slot,c,item.generation))

static func can_search(s: GameState,p: int) -> bool:
	return not StoneEntry.deck_immune_to_magic_and_stones(s,p) and not s.deck_immune_to_activation(p)

## 826.4、918.1。破坏在结算时发生，若魔法已离场，不能以同格新牌或同名牌代替。
static func _bloom(s: GameState,p: int,item: Dictionary) -> Dictionary:
	if not Magic.destroy(s,p,item,true): return {}
	return PrintDuel.Stones.renew_search(s,p)

static func _moon(s: GameState,p: int,c: CardData) -> Dictionary:
	if s.deck[p].is_empty() or not can_search(s,p): return {}
	var top: CardData = s.deck[p][0]
	var dark := top.has_element(DARK)
	var title := "展示 · %s · 狼人本回合%s" % [top.card_name,"+2/+0" if dark else "+0/+2"]
	return {title:_buff.bind(s,p,c,dark)}

static func _buff(s: GameState,p: int,c: CardData,dark: bool) -> void:
	for u: UnitInstance in Order.wolves(s,p):
		if Units.targetable(s,p,c,u): PrintDuel._m1_apply_temp_stats(s,u,2 if dark else 0,0 if dark else 2)

## 206.6.d。作为普通法力石的卡没有赤炎或天行者特征。
static func sent(s: GameState,p: int,c: CardData) -> void:
	var fire := "赤炎" in c.subtypes
	var sky := c.card_type==SPIRIT and "天行者" in c.subtypes
	if not fire and not sky: return
	for magic: CardData in s.boards[p].magic_slots:
		if not Rules.magic_active(s,magic): continue
		match Units.key(magic):
			"M1-100":
				if fire: s.queue_card_event(p,magic,_players,{"amount":1,"draw":true})
			"M1-119":
				if sky and not _clouds(s,{"owner_id":p}).is_empty(): s.queue_card_event(p,magic,_clouds)

static func _clouds(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if "流云" not in c.subtypes or not Magic.is_spell(c) or not s.can_move_grave(p,c): continue
		out["流云魔法 · 墓地%d %s移回手牌" % [i+1,c.card_name]] = Units.grave_to_hand.bind(s,p,c,i)
	return _optional(out)

## 211.1。防御力按计入战斗修正的全值，既有伤害不改变该值。被破坏的战魂也保留受伤时数据。
static func hurt(s: GameState,u: UnitInstance) -> void:
	var p := u.owner_id
	if not s.print_mode or p==s.active_player_id or u.card_data.card_type!=SPIRIT or "木灵" not in u.card_data.subtypes: return
	for magic: CardData in s.boards[p].magic_slots:
		if magic and Units.key(magic)=="M1-125" and Rules.magic_active(s,magic):
			s.queue_card_event(p,magic,_players,{"amount":maxi(0,u.max_dp),"draw":false})

static func _players(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	for q: int in [1-p,p]:
		if not Quick.player(s,p,e.card,q): continue
		var title := "%s · %s受到%d点%s" % [e.card.card_name,"对方玩家" if q!=p else "自己",e.amount,"火焰伤害并抽一张" if e.draw else "自然伤害"]
		out[title] = _hit.bind(s,p,q,e.amount,e.draw)
	return _optional(out)

static func _hit(s: GameState,p: int,q: int,n: int,draw: bool) -> void:
	s.apply_damage_to_player(q,n,false,p)
	if draw and not s.is_game_over: s.draw_card(p)

static func arrive(s: GameState,p: int,c: CardData) -> void:
	preload("res://core/HeresyKnight.gd").magic_entered(s,p,c)
	if not s or p<0 or not s.print_mode or not c or not Rules.magic_active(s,c): return
	if Units.key(c)=="M1-142": s.queue_card_event(p,c,_shock)
	if Units.key(c)=="M1-128": preload("res://core/M1Portal.gd").arrive(s,p,c)

static func _shock(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	for q: int in [1-p,p]:
		if e.card.id=="DF-95" and q==p: continue
		for u: UnitInstance in Units.all_units(s.boards[q]):
			if u.card_data.card_type!=SPIRIT or not Units.targetable(s,p,e.card,u): continue
			out[Units.label(p,u)+" · 本回合+0/-1，然后治疗我方3点"] = _lower.bind(s,p,u)
	return out

static func _lower(s: GameState,p: int,u: UnitInstance) -> void:
	if not u.can_receive_stat_modifiers(): return
	PrintDuel._m1_apply_temp_stats(s,u,0,-1)
	s.heal_by_magic(p,3)

## 209.5、822、826。只在迪亚比露进场时已有的来源上各产生一次可选规则效果。
static func entered(s: GameState,u: UnitInstance) -> void:
	if u.card_data.card_type!=SPIRIT or "迪亚比露" not in u.card_data.card_name: return
	var p := u.owner_id
	if not s.can_exile_grave(p): return
	var b := s.boards[p]
	for i in b.magic_slots.size():
		var c: CardData = b.magic_slots[i]
		if c and Units.key(c)=="M1-142" and Rules.magic_active(s,c):
			_queue_return(s,p,c,{"item":_item(s,p,i)})
	if GameState.Packs.M23.grave_muted(s): return
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if Units.key(c)=="M1-142" and s.can_move_grave(p,c): _queue_return(s,p,c,{"index":i})

static func _queue_return(s: GameState,p: int,c: CardData,where: Dictionary) -> void:
	where.effect_kind = "rule"
	if _darks(s,p,c,where).size()>=2: s.queue_card_event(p,c,_retrieve,where)

static func _darks(s: GameState,p: int,c: CardData,e: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if not s.can_exile_grave(p): return out
	var source := -1
	if e.has("item"):
		if not Magic.present(s,p,e.item): return out
	else:
		source = Units.index_of(s.graveyard[p],c,e.index)
		if source<0 or not s.can_move_grave(p,c): return out
	for i in s.graveyard[p].size():
		var dead: CardData = s.graveyard[p][i]
		if i!=source and dead.has_element(DARK) and s.can_move_grave(p,dead): out.append(i)
	return out

static func _retrieve(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	var indices := _darks(s,p,e.card,e)
	if indices.size()<2: return out
	for i in indices:
		var title := "灵魂冲击 · 从%s回手 · 先移出墓地%d %s" % ["场上" if e.has("item") else "墓地",i+1,s.graveyard[p][i].card_name]
		out[title] = _second.bind(s,e,i)
	return _optional(out)

static func _second(s: GameState,e: Dictionary,first: int) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	for i in _darks(s,p,e.card,e):
		if i!=first: out["再移出墓地%d %s" % [i+1,s.graveyard[p][i].card_name]] = _return.bind(s,e,first,i)
	return out

static func _return(s: GameState,e: Dictionary,first: int,other: int) -> void:
	var p: int = e.owner_id
	var eligible := _darks(s,p,e.card,e)
	if first not in eligible or other not in eligible or first==other: return
	var index := Units.index_of(s.graveyard[p],e.card,e.get("index",-1))
	for i: int in [maxi(first,other),mini(first,other)]:
		if not s.move_card_to_removed(p,s.graveyard[p][i],"graveyard",i): return
		if i<index: index-=1
	if e.has("item"): Magic.return_to_hand(s,p,e.item,p,e.card)
	else: Units.grave_to_hand(s,p,e.card,index)

static func nightmare(s: GameState,u: UnitInstance) -> int:
	var delta := 0
	for p in 2:
		if p==u.owner_id and "梦" in u.card_data.card_name: continue
		for magic: CardData in s.boards[p].magic_slots:
			if magic and Units.key(magic)=="M1-143" and Units.targetable(s,p,magic,u): delta-=1
	return delta

static func broken(s: GameState,p: int,c: CardData) -> void:
	if Units.key(c)=="M1-143" and Rules.magic_active(s,c): s.queue_card_event(p,c,_dreams)

static func _dreams(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var out := {}
	for grave: bool in [true,false]:
		var pile: Array = s.graveyard[p] if grave else s.hand[p]
		for i in pile.size():
			var c: CardData = pile[i]
			if c.card_type!=SPIRIT or "梦" not in c.card_name: continue
			if (c.total_cost if grave else s.hand_total(p,c))>5: continue
			var choices := PrintDuel.placement_options(s,p,c,pile)
			for label: String in choices:
				out["%s%d · %s" % ["墓地" if grave else "手牌",i+1,label]] = choices[label]
	return _optional(out)
