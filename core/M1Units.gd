extends RefCounted

## M1 的载具、搭载效果与沙怒。基础卡和乘员的攻防、起动次数分别记录。
const Groups := preload("res://core/VehicleGroups.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Actions := preload("res://core/M1Actions.gd")
const Rule := preload("res://core/StoneRules.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const LABELS := {
	"M1-10":"燧族载具（1） · 破坏己方战魂，组群本回合 +2/+2 并阻止对方移动",
	"M1-21":"可起动回手或搭载于我方载具 · 所附载具 +2/+0",
	"M1-26":"从墓地搭载深渊水手 · 破坏己方战魂后造成 2 点物理伤害",
	"M1-27":"搭载后所附载具 +1/+1",
	"M1-28":"载具破坏时可回收乘员并抽一张牌",
	"M1-31":"可从手牌直接搭载 · 组群 +0/+2，不能被对方效果移动",
	"M1-32":"可从手牌直接搭载 · 组群 +2/+0",
	"M1-33":"我方海底人载具 +1/+1 · 可把己方战魂结界于载具",
	"M1-39":"组群造成战斗伤害时，可移动一张战魂",
	"M1-40":"组群造成战斗伤害时，可对玩家或战魂造成 2 点伤害",
	"M1-43":"手牌与法力石替换 · 破坏受到此组群战斗伤害的战魂",
	"M1-76":"为一位玩家或一张战魂承受本回合下一次伤害",
	"M1-77":"授予一张战魂先攻至回合结束",
	"M1-78":"授予一张战魂飞翔至回合结束",
	"M1-79":"对玩家或对方战魂造成2点物理伤害 · 可移出至回合结束",
	"M1-83":"法力石较少时可检视卡组，把圣骸战魂放进法力区",
	"M1-84":"舍弃后，光1无1可从墓地放置进战区",
	"M1-85":"墓地蛮牙降低手牌暗费用 · 进场可破坏场上魔法或阵型",
	"M1-86":"进场可回收狼血沸腾 · 造成战斗伤害后再伤对方全体战魂",
	"M1-87":"进场可从我方墓地选择一张符合条件的结界魔法附于美娜",
	"M1-88":"交战战魂失去战斗修正 · 组群破坏战魂可造成2点伤害",
	"M1-89":"破坏战魂时放置两枚+1/+1指示物",
	"M1-91":"变幻进场抽一张牌",
	"M1-92":"对玩家造成伤害时治疗等量伤害",
	"M1-93":"进场可造成战魂数伤害 · 对玩家造成伤害时治疗等量伤害",
	"M1-94":"进场可放置血红指示物",
	"M1-95":"检视牌顶四张 · 选择吸血鬼战魂并重排余牌",
	"M1-96":"梦牌使用成功可从墓地放置 · 交战退回结界卡 · 效果破坏时移出",
	"M1-97":"梦牌使用成功可从手牌放置 · 恶梦骑士专用武装",
	"M1-106":"展示武侠战魂防止3点伤害 · 免疫对方战魂效果",
	"M1-135":"我方玩家受伤时治疗2点 · 蛮牙破坏战魂抽一张",
	"M1-150":"从场上送墓时可检视卡组，展示菲尼斯并加入手牌"
}

static func key(c: CardData) -> String:
	return c.reprint_of if c.reprint_of.begins_with("M1-") else c.id

## 多张同编号的卡共用 CardData，只用 erase(card) 会移走第一张。
## 若响应移走其他牌而令下标变化，仍可辨认唯一一张指定牌。
static func declared_index(cards: Array, selected: CardData, count: int, copy: int) -> int:
	# 其他牌离区会改变下标。仍可通过同印数量与选中的次序辨认时才执行。
	if cards.count(selected) != count: return -1
	for i in cards.size():
		if cards[i] != selected: continue
		copy -= 1
		if copy == 0: return i
	return -1

static func index_of(cards: Array, c: CardData, index: int) -> int:
	if index >= 0 and index < cards.size() and cards[index] == c: return index
	return cards.find(c) if cards.count(c) == 1 else -1

static func grave_to_hand(s: GameState, p: int, c: CardData, index: int) -> void:
	index = index_of(s.graveyard[p],c,index)
	if index < 0 or not s.can_move_grave(p,c): return
	s.graveyard[p].remove_at(index)
	s.hand[p].append(c)

static func label(p: int, u: UnitInstance) -> String:
	var title := "%s%s%d · %s" % ["己方" if u.owner_id == p else "敌方","攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]
	var s := u.duel_state()
	if s and u.slot_index in [0,1,2]:
		var board := s.boards[u.owner_id]
		var host: UnitInstance = (board.attack_slots if u.current_zone == ATK else board.defense_slots)[u.slot_index]
		if host and host != u:
			var seat := instances(host).find(u)
			if seat > 0: title += " · 乘员%d" % seat
	return title

static func instances(u: UnitInstance) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = [u]
	for i in u.mounted_spirits.size():
		result.append(Groups.passenger(u,i))
	return result

static func all_units(board: BoardState, attack_first: bool = false) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	for u: UnitInstance in board.face_up_units(attack_first): result.append_array(instances(u))
	return result

static func active(s: GameState, u: UnitInstance) -> bool:
	if not u or u.face_down or u.effects_suppressed_this_turn: return false
	return u in all_units(s.boards[u.owner_id])

static func targetable(s: GameState, p: int, c: CardData, target: UnitInstance, moving: bool = false) -> bool:
	if not target or not target.allows_effect(p,c): return false
	if moving and s.blocks_effect_move(target,p,c): return false
	if p == target.owner_id: return true
	if c.card_type == SPIRIT: return not target.immune_to_opponent_battle_spirit_effects()
	if c.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		return not s.boards[target.owner_id].immune_to_opponent_magic_effects(target,c)
	return true

static func activation(s: GameState, u: UnitInstance, name: String, choices: Dictionary, limit: int = 1) -> Dictionary:
	var usage := "%s:%s:%d" % [key(u.card_data),name,u.get_instance_id()]
	return Act.wrap(s,u.owner_id,usage,choices,limit,active.bind(s,u))

## 209.5.d。多诺、蓝斯直接从手牌结界，不占部署或通常搭载次数，也不交出优先权。
static func hand(s: GameState, p: int, c: CardData) -> Dictionary:
	if key(c) not in ["M1-31","M1-32"] or c not in s.hand[p] or not s.has_priority(p): return {}
	var choices := {}
	for host: UnitInstance in s.boards[p].face_up_units():
		if not Groups.can_attach(s,host,c) or not targetable(s,p,c,host): continue
		var action := _from_hand.bind(s,p,c,host)
		choices["手牌规则 · 结界于"+label(p,host)] = Rule.Command.new(action).as_callable()
	return choices

static func _from_hand(s: GameState, p: int, c: CardData, host: UnitInstance) -> void:
	if not s.has_priority(p) or c not in s.hand[p] or not targetable(s,p,c,host): return
	if Groups.attach(s,host,c):
		s.hand[p].erase(c)
		PrintDuel.queue_placement_entry(s,Groups.passenger(host,host.mounted_spirits.size()-1))
		s.rule_action_resolved(p)

static func has_merfolk(board: BoardState) -> bool:
	for u: UnitInstance in all_units(board):
		if "人鱼" in u.card_data.subtypes or "水族" in u.card_data.subtypes: return true
	for c: CardData in board.magic_slots:
		if c and ("人鱼" in c.subtypes or "水族" in c.subtypes): return true
	return false

## 802.5、802.7。可以针对乘员本身的离场不移走其基础卡。
static func leave(s: GameState, u: UnitInstance, destination: Array, source: UnitInstance = null, destroyed: bool = false, top: bool = false, controller: int = -1, combat_destroyed: bool = false,allow_save: bool = true,after_destroy: Callable = Callable()) -> bool:
	if preload("res://core/G2Zones.gd").blocks_return(s,u,destination): return false
	for board: BoardState in s.boards:
		for host: UnitInstance in board.face_up_units():
			for i in host.mounted_spirits.size():
				if Groups.passenger(host,i) == u:
					if s.print_mode and allow_save and (destroyed or combat_destroyed or u.is_destroyed()) and host.card_data.id == "SP-144":
						if preload("res://core/PrintDestruction.gd").offer(s,u,destination,source,top,destroyed,after_destroy,controller,combat_destroyed,host): return false
					if destroyed: GameState.Packs.Events.on_destroy(s,u.owner_id,u.card_data)
					Groups.depart_passenger(s,host,Groups._take(host,i),destination,top,destroyed,source,controller,combat_destroyed)
					Groups.refresh(s)
					if after_destroy.is_valid(): after_destroy.call()
					return true
	if u not in s.boards[u.owner_id].attack_slots + s.boards[u.owner_id].defense_slots: return false
	s.leave_field(u,destination,source,top,destroyed,controller,combat_destroyed,allow_save,after_destroy)
	return u not in s.boards[u.owner_id].attack_slots + s.boards[u.owner_id].defense_slots

static func abilities(s: GameState, host: UnitInstance) -> Dictionary:
	var options := {}
	for u: UnitInstance in instances(host):
		if u.effects_suppressed_this_turn: continue
		var extra := ability_for(s,u,host,key(u.card_data))
		for title: String in extra:
			if u != host:
				var action: Callable = extra[title]
				var activation: Act = action.get_object() as Act
				if activation: activation.unit_source = u
			var prefix := "" if u == host else "乘员%d · %s · " % [instances(host).find(u),u.card_data.card_name]
			options[prefix + title] = extra[title]
	return options

## 834。按获得的效果编号取命令，原始数据及真实来源仍是获得者。
static func ability_for(s: GameState,u: UnitInstance,host: UnitInstance,id: String) -> Dictionary:
	var p := u.owner_id
	var extra := {}
	match id:
		"M1-49":
			if u.card_data.id == "FH-55": extra = preload("res://core/MartialReveal.gd").hippo_activation(s,u)
		"M1-01": extra = activation(s,u,"lion",PrintDuel._m1_01_options(s,u))
		"M1-13","M1-15": extra = Actions.dragon(s,u)
		"M1-17": extra = Actions.turtle(s,u)
		"M1-24": extra = Actions.flagship(s,u)
		"M1-48": extra = Actions.mouse(s,u)
		"M1-10": extra = _giant(s,u)
		"M1-21": extra = _herald(s,u,host)
		"M1-26":
			extra = _captain(s,u)
			extra.merge(activation(s,u,"damage",PrintDuel._m1_26_options(s,u)))
		"M1-33": extra = _admiral(s,u)
		"M1-38":
			if p == s.active_player_id:
				extra = activation(s,u,"stone",PrintDuel._m1_38_options(s,u))
		"M1-43": extra = activation(s,u,"exchange",exchange_choices(s,p))
		"M1-45","M1-46": extra = preload("res://core/M1Earth.gd").guard(s,u)
		"M1-47": extra = preload("res://core/M1Earth.gd").mother(s,u)
		"M1-56","M1-57","M1-58": extra = preload("res://core/M1Wind.gd").activation(s,u)
		"M1-72": extra = preload("res://core/M1Light.gd").activation(s,u)
		"M1-76","M1-77","M1-78": extra = _relic(s,u)
		"M1-79": extra = preload("res://core/M1Relics.gd").fire(s,u)
		"M1-80","M1-81","M1-82","M1-149": extra = preload("res://core/M1Relics.gd").pilot(s,u)
	return extra

static func _relic(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var id := key(u.card_data)
	var p := u.owner_id
	var verb := "承受下次伤害" if id == "M1-76" else ("授予先攻" if id == "M1-77" else "授予飞翔")
	var index := 0
	for q: int in [p,1-p]:
		if id == "M1-76" and not s.player_immune_to(q,p):
			choices[verb+" · "+("己方玩家" if q == p else "对方玩家")] = _apply_relic.bind(s,u,q)
		for target: UnitInstance in all_units(s.boards[q]):
			if target.card_data.card_type != SPIRIT or not targetable(s,p,u.card_data,target): continue
			index += 1
			var title := label(p,target)
			if id != "M1-77": title = verb+" · "+title
			if choices.has(title): title += " · %d" % index
			choices[title] = _apply_relic.bind(s,u,target)
	return activation(s,u,"relic",choices)

static func _apply_relic(s: GameState, u: UnitInstance, target: Variant) -> void:
	var p := u.owner_id
	if target is UnitInstance:
		target = target.current_target()
		if target not in all_units(s.boards[target.owner_id]) or target.card_data.card_type != SPIRIT: return
		if not targetable(s,p,u.card_data,target): return
	elif s.player_immune_to(target,p): return
	match key(u.card_data):
		"M1-76":
			var receiver := u.current_target()
			if receiver in all_units(s.boards[p]): DamageResolver.set_redirect(s,target,receiver)
		"M1-77": target.temporary_first_strike = true
		"M1-78": target.temporary_flying = true

static func _giant(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	var n := 0
	for victim: UnitInstance in all_units(s.boards[p]):
		n += 1
		if victim.card_data.card_type != SPIRIT or not targetable(s,p,u.card_data,victim): continue
		choices["破坏%s · %d · 组群本回合 +2/+2" % [label(p,victim),n]] = _feed.bind(s,u,victim)
	return activation(s,u,"giant",choices)

static func _feed(s: GameState, u: UnitInstance, victim: UnitInstance) -> void:
	var p := u.owner_id
	victim = victim.current_target()
	if victim.card_data.card_type != SPIRIT or not targetable(s,p,u.card_data,victim): return
	if victim.owner_id != p: return
	leave(s,victim,s.graveyard[p],u,true,false,p,false,true,_feed_bonus.bind(s,p,u))

static func _feed_bonus(s: GameState,p: int,u: UnitInstance) -> void:
	u = u.current_target()
	if u not in s.boards[p].face_up_units(): return
	for member: UnitInstance in instances(u):
		if not member.allows_effect(p,u.card_data): continue
		member.group_protected_this_turn = true
		if member.can_receive_stat_modifiers():
			member.current_ap += 2
			member.current_dp += 2
			member.max_dp += 2
			member.temporary_ap_bonus += 2
			member.temporary_dp_bonus += 2

static func _herald(s: GameState, u: UnitInstance, host: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not targetable(s,p,u.card_data,u,true): return {}
	var choices := activation(s,u,"return",{"起动 · 将希露德·达克尔移回手牌":_return.bind(s,u)})
	if u != host: return choices
	var ride := {}
	for vehicle: UnitInstance in s.boards[p].face_up_units():
		if Groups.can_attach(s,vehicle,u.card_data,u) and targetable(s,p,u.card_data,vehicle):
			ride["起动 · 结界于"+label(p,vehicle)] = _attach.bind(s,u,u,vehicle)
	choices.merge(activation(s,u,"mount",ride,3))
	return choices

static func _return(s: GameState, u: UnitInstance) -> void:
	if targetable(s,u.owner_id,u.card_data,u,true): leave(s,u,s.hand[u.owner_id])

static func _captain(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	for i in s.graveyard[p].size():
		var rider: CardData = s.graveyard[p][i]
		if rider.card_name != "深渊水手" or not s.can_move_grave(p,rider): continue
		for side: int in [p,1-p]:
			for host: UnitInstance in s.boards[side].face_up_units():
				if Groups.can_attach(s,host,rider) and targetable(s,p,u.card_data,host):
					choices["墓地%d · 深渊水手 %s 结界于%s" % [i+1,rider.id,label(p,host)]] = _salvage.bind(s,u,rider,i,host)
	return activation(s,u,"salvage",choices)

static func _salvage(s: GameState, u: UnitInstance, rider: CardData, i: int, host: UnitInstance) -> void:
	var p := u.owner_id
	i = index_of(s.graveyard[p],rider,i)
	host = host.current_target()
	if i < 0 or not s.can_move_grave(p,rider) or not targetable(s,p,u.card_data,host): return
	if Groups.attach(s,host,rider,null,p):
		s.graveyard[p].remove_at(i)
		PrintDuel.queue_placement_entry(s,Groups.passenger(host,host.mounted_spirits.size()-1),GameState.Packs.M23.grave_muted(s))

static func _admiral(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	for rider: UnitInstance in s.boards[p].face_up_units():
		if rider.card_data.card_type != SPIRIT or not targetable(s,p,u.card_data,rider,true): continue
		for side: int in [p,1-p]:
			for host: UnitInstance in s.boards[side].face_up_units():
				if Groups.can_attach(s,host,rider.card_data,rider) and targetable(s,p,u.card_data,host):
					choices["起动 · 将%s结界于%s" % [label(p,rider),label(p,host)]] = _attach.bind(s,u,rider,host)
	return activation(s,u,"assign",choices)

static func _attach(s: GameState, source: UnitInstance, rider: UnitInstance, host: UnitInstance) -> void:
	if not targetable(s,source.owner_id,source.card_data,rider,true) or not targetable(s,source.owner_id,source.card_data,host): return
	Groups.attach(s,host,rider.card_data,rider)

## 303.2、303.4。公开的是哪一张石。手牌中的实物在效果结算时才选择。
static func exchange_choices(s: GameState, p: int, required: String = "", after: Callable = Callable()) -> Dictionary:
	var options := {}
	for i in mini(s.stones[p].size(),s.mana_zone[p].size()):
		var serial := s.stone_id(p,i)
		if not can_exchange(s,p,serial,required): continue
		var original: CardData = s.stones[p][i]
		var label := "替换 · 法力石%d %s ↔ 我方手牌" % [i+1,original.card_name]
		options[label] = exchange_hand.bind(s,p,serial,required,after)
	return options

static func can_exchange(s: GameState, p: int, serial: int, required: String = "") -> bool:
	var i := s.stone_index(p,serial)
	if i < 0 or i >= s.mana_zone[p].size() or not s.can_target_stone(p,serial,p): return false
	for c: CardData in s.hand[p]:
		if c.card_name != s.stones[p][i].card_name and (not required or required in c.subtypes): return true
	return false

static func exchange_hand(s: GameState, p: int, serial: int, required: String = "", after: Callable = Callable()) -> Dictionary:
	var out := {}
	if not can_exchange(s,p,serial,required): return out
	var i := s.stone_index(p,serial)
	var old: CardData = s.stones[p][i]
	var once := [true]
	for index in s.hand[p].size():
		var c: CardData = s.hand[p][index]
		if old.card_name == c.card_name or (required and required not in c.subtypes): continue
		var title := "替换 · 手牌%d %s %s ↔ 法力石%d %s" % [index+1,c.card_name,c.id,i+1,old.card_name]
		out[title] = _exchange.bind(s,p,c,index,serial,after,once)
	return out

static func _exchange(s: GameState, p: int, c: CardData, index: int, serial: int, after: Callable, once: Array) -> Dictionary:
	if once.is_empty(): return {}
	once.clear()
	if not s.replace_stone(p,serial,c,"hand",index,p): return {}
	return PrintDuel.resolve(after) if after.is_valid() else {}

static func suppression(s: GameState, source: UnitInstance, target: UnitInstance) -> bool:
	if not source or source.face_down or source.effects_suppressed_this_turn or not target or target.face_down: return false
	var cid := key(source.card_data)
	if cid not in ["M1-20","M1-29","SA-03"]: return false
	if cid != "M1-29" and target.card_data.card_type != SPIRIT: return false
	return target.allows_effect(source.owner_id,source.card_data,false,"trigger") and targetable(s,source.owner_id,source.card_data,target)

static func movement(s: GameState, p: int, c: CardData, side: int = -1, after: Callable = Callable()) -> Dictionary:
	var choices := {}
	for owner: int in [1-p,p]:
		if side != -1 and owner != side: continue
		for target: UnitInstance in s.boards[owner].face_up_units():
			if target.card_data.card_type != SPIRIT or not targetable(s,p,c,target,true): continue
			var zone := DEF if target.current_zone == ATK else ATK
			for i in 3:
				if not s.boards[owner].is_slot_empty(zone,i): continue
				var title := "移动%s → %s区%d" % [label(p,target),"攻击" if zone == ATK else "防守",i+1]
				choices[title] = move_target.bind(s,p,c,target,zone,i,after)
	return choices

static func move_target(s: GameState, p: int, c: CardData, target: UnitInstance, zone: Enums.ZoneType, i: int, after: Callable) -> Dictionary:
	target = target.current_target()
	if target not in s.boards[target.owner_id].face_up_units() or target.card_data.card_type != SPIRIT: return {}
	if not targetable(s,p,c,target,true) or not s.move_unit(target,zone,i): return {}
	return PrintDuel.resolve(after) if after.is_valid() else {}

## 503.8、903。实伤才触发，突袭溢出和攻击本体共用此组群的一次记录。
static func dealt(s: GameState, source: UnitInstance, spent: Dictionary) -> void:
	if not source or not s.print_mode or s.is_game_over: return
	preload("res://core/M1Dark.gd").dealt(s,source,spent)
	for member: UnitInstance in instances(source):
		if member.effects_suppressed_this_turn or key(member.card_data) not in ["M1-39","M1-40"]: continue
		var mark := "m1.damage:%d" % member.get_instance_id()
		if spent.has(mark): continue
		spent[mark] = true
		s.queue_card_event(source.owner_id,member.card_data,_hit_options,{"member":member})

static func _hit_options(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var choices := {}
	if key(c) == "M1-39":
		choices = movement(s,p,c)
	else:
		for side: int in [1-p,p]:
			if not s.player_immune_to(side,p):
				choices[("对手" if p != side else "自己")+" · 2 点物理伤害"] = s.apply_damage_to_player.bind(side,2,false,p)
			for u: UnitInstance in s.boards[side].face_up_units():
				if u.card_data.card_type != SPIRIT or not targetable(s,p,c,u): continue
				choices[label(p,u)+" · 2 点物理伤害"] = PrintDuel._hit.bind(s,u,2,true,event.member)
	choices["不发动 · "+c.card_name] = _pass
	return choices

static func _pass() -> void:
	pass

static func scorpion(s: GameState, source: UnitInstance, hit: DamageResolver.Hit) -> UnitInstance:
	if not s.print_mode or not source or hit.amount <= 0 or not hit.target is UnitInstance: return null
	var target: UnitInstance = hit.target
	if target.face_down or target.card_data.card_type != SPIRIT: return null
	# 阿斯普写的是「此卡」，只有实际造成伤害的战魂触发，作为载具乘员时不触发。
	if source.has_skill("M3-57") and target.allows_effect(source.owner_id,source.card_data,false,"trigger"):
		if targetable(s,source.owner_id,source.card_data,target): return source
	for member: UnitInstance in instances(source):
		if key(member.card_data) == "M1-43" and not member.effects_suppressed_this_turn and targetable(s,source.owner_id,member.card_data,target):
			return member
	return null

## 伤害本身不足以击破时，蝎王再以触发效果破坏实际受伤的战魂，保留同时反击。
static func slay(s: GameState, source: UnitInstance, hit: DamageResolver.Hit) -> UnitInstance:
	var member := scorpion(s,source,hit)
	if not member or hit.target.is_destroyed(): return null
	var target: UnitInstance = hit.target
	if leave(s,target,s.graveyard[target.owner_id],member,true): return target
	return null
