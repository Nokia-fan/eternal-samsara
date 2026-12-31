extends RefCounted
## 305.6、504.3。先完成区域移动，成功后才登记本回合结束时结算的待机效果。
const A := preload("res://core/M23Actions.gd")
const S := preload("res://core/M23Spells.gd")

static func moth(s: GameState,u: UnitInstance) -> Dictionary:
	if not A.movable(s,u.owner_id,u.card_data,u): return {}
	return {"移出此卡，回合结束时放置进我方战区":_depart.bind(u,s,u.owner_id,u.card_data,false)}

static func step(s: GameState,p: int,c: CardData) -> Dictionary:
	var free := func(u: UnitInstance) -> bool: return A.movable(s,p,c,u)
	return S.one_unit(s,p,c,[p],"移出，回合结束时放置",_depart.bind(s,p,c,true),A.SPIRIT,free)

static func rampage(s: GameState,p: int,c: CardData) -> Dictionary:
	var action_end := c.id == "KS-86"
	var title := "本回合+5/+0，行动阶段结束时破坏" if action_end else "本回合+5/+0，回合结束时破坏"
	var prefix := preload("res://core/FieldDelays.gd").ACTION_DESTROY if action_end else "destroy_at_end_"
	return S.one_unit(s,p,c,[p],title,_rampage.bind(s,p,prefix))

static func _rampage(u: UnitInstance,s: GameState,p: int,prefix: String) -> void:
	if A.boost(u,5,0):
		# 804.4。变幻沿用原有待机效果，普通离场后再入场则不沿用。
		s.used[prefix+str(u.get_instance_id())] = p

static func _depart(original: UnitInstance,s: GameState,p: int,c: CardData,quiet: bool) -> void:
	var u := original.current_target()
	if not A.face_up(s,u) or not A.movable(s,p,c,u): return
	if quiet and (u.owner_id != p or not A.affects(s,p,c,u)): return
	var q := u.true_owner()
	var pile := s.removed[q]
	var size := pile.size()
	var prior := s.quiet_departure
	if quiet: s.quiet_departure = u
	var moved := A.Members.leave(s,u,s.removed[u.owner_id],null,false,false,p)
	s.quiet_departure = prior
	if not moved or pile.size() <= size or pile.back() != u.card_data: return
	# 409.1、600.3。移出区归原主。牌库共用同一印号的资源，
	# 此处只给本次移出的那张卡建立独立身份，不能代用先前移出的同名卡。
	var card := u.card_data.duplicate() as CardData
	pile[-1] = card
	var wait := "m23_redeploy_%d"%p
	var entries: Array = s.used.get(wait,[])
	entries.append({"source":c,"returning":card,"holder":q,"quiet":quiet})
	s.used[wait] = entries

## 离开移出区又再次移除，视为另一张牌。不能套用先前区域的回场约定。
static func banished(s: GameState,c: CardData) -> void:
	for p in 2:
		var key := "m23_redeploy_%d"%p
		for item: Dictionary in s.used.get(key,[]):
			if item.returning == c: item.returning = null

static func at_end(s: GameState,p: int) -> void:
	preload("res://core/M3Angels.gd").at_end(s,p)
	var wait := "m23_redeploy_%d"%p
	var entries: Array = s.used.get(wait,[])
	s.used.erase(wait)
	for item: Dictionary in entries:
		if item.returning and item.returning in s.removed[item.holder]:
			s.queue_card_event(p,item.source,_return,item)

static func _return(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var card: CardData = event.returning
	var source: Array = s.removed[event.holder]
	if not card or card not in source: return {}
	if not event.quiet: return PrintDuel.placement_options(s,p,card,source)
	if not s.boards[p].allows_unit(card): return {}
	var options := {}
	for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,Enums.ZoneType.ATTACK_ZONE]:
		for i in 3:
			if not s.boards[p].is_slot_empty(zone,i): continue
			var label := PrintDuel.placement_label(card,zone,i)
			options[label] = PrintDuel._place_by_effect.bind(s,p,card,source,zone,i,false,Callable(),-1,-1,true)
	return options
