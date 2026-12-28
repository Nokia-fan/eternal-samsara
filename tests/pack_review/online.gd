extends SceneTree
## 只摆初始局面。选择、让过与结算均通过联机裁判的快照和动作接口。
const Duel := preload("res://tools/wheel/engine/Match.gd")
const F := preload("res://tests/g1_review/fixture.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	seed(1228)
	CardDatabase.initialize()
	for caster: int in [0,1]:
		_private_hand(caster,false)
		_private_hand(caster,true)
	_public_targets()
	_magic_slot()
	_formation()
	_arms()
	_portal()
	print("PACK_REVIEW_ONLINE checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)
	return ok

func _fresh(id: String, setup: String, active: int = 0) -> Duel:
	var duel := Duel.new()
	duel.s = F.scene(id,setup)
	duel.s.active_player_id = active
	duel.s.manual_damage_queue = true
	duel.s.has_placed_mana_this_turn = true
	duel.advance()
	return duel

func _index(view: Dictionary, kind: String, part: String = "", id: String = "", slot: int = -1) -> int:
	for i in view.actions.size():
		var action: Dictionary = view.actions[i]
		if action.kind != kind or (not part.is_empty() and part not in action.text): continue
		if not id.is_empty() and action.get("id","") != id: continue
		if slot >= 0 and action.get("slot",-1) != slot: continue
		return i
	return -1

func _play(duel: Duel, player: int, kind: String, part: String = "", id: String = "", slot: int = -1) -> bool:
	var view := duel.view(player)
	var index := _index(view,kind,part,id,slot)
	if not _check(index >= 0,"席位%d 缺少 %s/%s/%s/%d，当前席位%d，动作 %s" % [player,kind,part,id,slot,view.actor,view.actions]):
		return false
	var error := duel.play(player,view.step,index)
	return _check(error.is_empty(),"席位%d 执行 %s/%s：%s" % [player,kind,part,error])

func _pass(duel: Duel) -> bool:
	while duel.s.effect_chain.is_open and not duel.s.effect_chain.is_resolving:
		if not _play(duel,duel.actor,"pass"): return false
	return true

func _private_hand(caster: int, banish: bool) -> void:
	var chooser := 1-caster
	var id := "M3-68" if banish else "M3-102"
	var mana := "55000" if banish else "55"
	var setup := "h=* H=13,07 f="+mana if caster == 0 else "H=* h=13,07 F="+mana+" f=-"
	var duel := _fresh(id,setup,caster)
	var active_play := "攻击区 1" if banish else "由对方选弃"
	if not _play(duel,caster,"play",active_play,id) or not _pass(duel):
		duel.dispose()
		return
	if banish and not _play(duel,caster,"choose","由对方选择一张手牌"):
		duel.dispose()
		return
	var own := duel.view(chooser)
	var index := _index(own,"choose",F.data("07").card_name)
	var label := "%s 席位%d交给席位%d" % [id,caster,chooser]
	_check(own.actor == chooser and index >= 0,label+"，只有手牌持有者可以选择")
	for viewer: int in [caster,-1]:
		var public_view := duel.view(viewer)
		var payload := JSON.stringify(public_view)
		_check(public_view.actions.is_empty() and not public_view.sides[chooser].has("hand"),label+"，无关席位没有候选与手牌")
		for hidden: CardData in F.cards("13,07"):
			_check(hidden.id not in payload and hidden.card_name not in payload,label+"，未选择的身份不外泄")
	for viewer: int in [caster,-1]:
		_check(not duel.play(viewer,own.step,maxi(index,0)).is_empty(),label+"，拒绝非操作者提交")
	if index >= 0 and _check(duel.play(chooser,own.step,index).is_empty(),label+"，操作人可选择第二张"):
		var destination: Array = duel.s.removed[chooser] if banish else duel.s.graveyard[chooser]
		_check(F.ids(destination) == ["G1-07"] and F.ids(duel.s.hand[chooser]) == ["G1-13"],label+"，仅所选手牌离开")
		_check(duel.actor == caster and duel.s.active_player_id == caster and duel.s.pending_leave_triggers.is_empty(),label+"，继续原控制者的回合")
		var public_view := duel.view(-1)
		var area := "removed" if banish else "graveyard"
		_check(F.data("07").id == public_view.sides[chooser][area][0].id,label+"，已转入公开区域的卡可查")
		_check(F.data("13").card_name not in JSON.stringify(public_view) and F.data("07").card_name not in JSON.stringify(public_view.history),label+"，公开日志没有手牌候选")
	duel.dispose()

func _public_targets() -> void:
	var duel := _fresh("M3-112","s=*,MS-EARTH,MS-EARTH A=13,24 H=G1-10 F=00")
	var s := duel.s
	var first: UnitInstance = s.boards[1].attack_slots[0]
	var second: UnitInstance = s.boards[1].attack_slots[1]
	if not _play(duel,0,"skill","攻击区","M3-112",0):
		duel.dispose()
		return
	_check(duel.prompt == "选择目标" and duel.view(-1).actions.is_empty(),"独角鲨预选仅开放给起动者")
	if not _play(duel,0,"skill","攻1","M3-112",0):
		duel.dispose()
		return
	_check(s.effect_chain.items.is_empty() and s.stones[0].size() == 3 and s.boards[1].attack_slots[0] == first,"两个公开对象选完之前没有宣言与费用")
	_check(_index(duel.view(0),"skill","攻1","M3-112",0) < 0,"第一个公开对象不能重选")
	if _play(duel,0,"cancel"):
		_check(s.effect_chain.items.is_empty() and s.stones[0].size() == 3,"取消不修改局面")
	if _play(duel,0,"skill","攻击区","M3-112",0) and _play(duel,0,"skill","攻1","M3-112",0) and _play(duel,0,"skill","攻2","M3-112",0):
		var chain: Array = duel.view(-1).chain
		_check(s.effect_chain.items.size() == 1 and chain.size() == 1 and chain[0].name == F.data("M3-112").card_name,"两个公开对象共用一个公开连锁项")
		if _pass(duel):
			_check(F.ids(s.stones[0]) == ["MS-EARTH","MS-EARTH"] and s.boards[0].attack_slots[0] != null,"独角鲨从原法力石放置进场")
			_check(s.boards[1].defense_slots[0] == first and s.boards[1].defense_slots[1] == second,"两个公开对象移至独立的防守位")
	duel.dispose()

func _magic_slot() -> void:
	var duel := _fresh("M1-127","m=G1-38,* f=33 t=M1-10,M1-07,M1-98 H=M3-97 F=440")
	var s := duel.s
	if _play(duel,0,"skill","破坏焕发","M1-127",1):
		var chain := s.effect_chain.items
		_check(chain.size() == 1 and chain[0].source_zone == "magic" and chain[0].source_slot == 1,"焕发的连锁来源保留实际魔法位")
		if _play(duel,1,"play","魔法区2","M3-97") and _pass(duel):
			_check(s.boards[0].magic_slots[0] == F.data("G1-38") and not s.boards[0].magic_slots[1],"物念皆拒只移走被指定的持续魔法")
			_check(s.deck[0].front() == F.data("M1-127") and s.mana_count(0) == 2 and s.used.has("no_hand:0"),"物念皆拒先结算，焕发未检索入石")
	duel.dispose()

func _formation() -> void:
	var duel := _fresh("M1-145","e=* a=M1-75 d=M1-79 D=M1-76 f=-")
	var s := duel.s
	var formation := F.data("M1-145")
	if _play(duel,0,"skill","使用阵型",formation.id) and _pass(duel):
		_check(s.boards[0].formation_slot == formation and formation not in s.extra_deck[0],"阵型从额外公开进入阵型区")
		if _play(duel,0,"skill","不破",formation.id) and _pass(duel):
			_check(not s.boards[0].formation_slot and formation in s.removed[0] and not s.boards[1].defense_slots[0],"从阵型区起动，阵型移出并击破不破")
	duel.dispose()

func _arms() -> void:
	var duel := _fresh("M1-97","h=* a=M1-96 f=5500")
	var s := duel.s
	if _play(duel,0,"skill","专用武装结界","M1-97"):
		_check(s.effect_chain.items.is_empty() and not s.effect_chain.is_open and duel.actor == 0,"手牌专用武装立即结算，仍由原玩家操作")
		_check(s.hand[0].is_empty() and s.mana_count(0) == 4 and not s.spirit_used(0),"专用武装保留门槛且不占通常部署")
		_check(F.ids(s.boards[0].attack_slots[0].attached_arms) == ["M1-97"] and duel.view(-1).sides[0].attack[0].arms[0].id == "M1-97","已结界武装对观战公开")
	duel.dispose()
	duel = _fresh("M1-97","a=M1-06,* f=- H=G1-10 F=00")
	s = duel.s
	var source: UnitInstance = s.boards[0].attack_slots[1]
	if _play(duel,0,"skill","灵魂武装结界","M1-97",1):
		var chain := s.effect_chain.items
		_check(chain.size() == 1 and chain[0].source_unit == source and chain[0].source_zone == "field","场上武装使用实际战区来源入链")
		if _pass(duel):
			_check(not s.boards[0].attack_slots[1] and F.ids(s.boards[0].attack_slots[0].attached_arms) == ["M1-97"],"场上结界结算后从原格进入武装位")
	duel.dispose()

func _portal() -> void:
	var duel := _fresh("M1-128","H=* F=440033 T=M1-07,M1-40,M1-44 t=11 f=-",1)
	var s := duel.s
	if not _play(duel,1,"play","魔法区1","M1-128") or not _pass(duel) or not _play(duel,1,"choose","移出全部"):
		duel.dispose()
		return
	_check(s.boards[1].magic_slots[0] == F.data("M1-128") and s.deck[1].is_empty() and F.ids(s.removed[1]) == ["M1-07","M1-40","M1-44"],"传送器进场按触发移出全部牌库")
	if _play(duel,1,"end") and _pass(duel) and _play(duel,0,"end") and _pass(duel):
		_check(s.current_phase == Enums.Phase.DRAW and duel.actor == 1 and not s.is_game_over,"传送器将空牌库通常抽牌替换为移出区选择")
		_check(duel.view(0).actions.is_empty() and duel.view(-1).actions.is_empty(),"替代抽牌仅交给抽牌玩家选择")
		if _play(duel,1,"choose","M1-40"):
			_check(F.ids(s.hand[1]) == ["M1-40"] and F.ids(s.removed[1]) == ["M1-07","M1-44"],"传送器选定的移出牌进入手牌")
			_check(s.current_phase == Enums.Phase.ACTION and duel.actor == 1 and not s.is_game_over,"替代抽牌后推进至行动阶段")
	duel.dispose()
