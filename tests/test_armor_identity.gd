extends "res://tools/audit_priority_rules.gd"

const ARMOR := "ST2-30"
const SHIELD := "ST2-28"
const SWORD := "ST2-29"
const HOST := "M1-65"
const CANCEL := "无效铠魔起动"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_replaced_copy(p)
		_preceding_card(p,false)
		_preceding_card(p,true)
		_remove_chosen_copy(p)
		_leave_and_return(p)
		_return_through_field(p)
		_cancelled_link(p)
		_later_response(p)
		_shared_target(p)
	print("ARMOR IDENTITY ",checked," 差异 ",failed)
	quit(1 if checked != 18 or failed else 0)

func _one(choices: Dictionary,fragment: String) -> Dictionary:
	for title: String in choices:
		if fragment in title: return {title:choices[title]}
	return {}

func _required(choices: Dictionary,fragment: String) -> Callable:
	var selected := _one(choices,fragment)
	assert(not selected.is_empty(),str(choices.keys()))
	return selected.values()[0]

func _field(s: GameState,p: int) -> UnitInstance:
	var armor := unit(s,p,ARMOR)
	unit(s,p,SWORD,1)
	unit(s,p,SWORD,2)
	return armor

func _select_grave(s: GameState,armor: UnitInstance,index: int) -> Callable:
	var choices := EffectChain.additional_choices(_required(PrintDuel.activation_options(s,armor),"选择三张"))
	for slot in 3:
		choices = EffectChain.additional_choices(_required(choices,"攻%d" % [slot+1]))
	return _required(choices,"从墓地%d" % (index+1))

func _armor_link(s: GameState,armor: UnitInstance,action: Callable) -> bool:
	return s.queue_chain_effect(armor.owner_id,armor.card_data,"field","铠魔指定墓地战魂",action,s.effect_chain.is_open,armor)

func _response(s: GameState,u: UnitInstance,label: String,action: Callable) -> bool:
	return s.queue_chain_effect(u.owner_id,u.card_data,"field",label,action,true,u)

func _replaced_copy(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var fresh := unit(s,p,SHIELD,0,DEF)
	var shield := fresh.card_data
	s.graveyard[p] = [shield]
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	s.hand[q] = [c("C1-09"),c("M2-74")]
	assert(queue(s,q,"C1-09",_one(play(s,q,"C1-09"),shield.card_name)))
	assert(not s.pass_response_priority(p))
	assert(queue(s,q,"M2-74",play(s,q,"M2-74")))
	settle(s)
	check(p,"倒吊男后入墓的同印号不能替代先被烈焰镇魂曲移出的目标",
		s.removed[p] == [shield] and s.graveyard[p] == [shield] and s.boards[p].face_up_units().is_empty() and s.player_hp[p] == 29,
		[s.removed[p].size(),s.graveyard[p].size(),s.boards[p].face_up_units().size(),s.player_hp[p]])

func _preceding_card(p: int,same: bool) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var enemy := unit(s,q,HOST)
	var first := c(SHIELD if same else "M1-04")
	var shield := c(SHIELD)
	s.graveyard[p] = [first,shield]
	var action := _select_grave(s,armor,1)
	var preview_unchanged := s.graveyard[p] == [first,shield] and s.grave_references.is_empty()
	assert(_armor_link(s,armor,action))
	assert(_response(s,enemy,"移出目标前一张",s.move_card_to_removed.bind(p,first,"graveyard",0)))
	settle(s)
	var placed := s.boards[p].face_up_units()
	check(p,"移出前一张后仍放置指定盾魔 · 同印号前项 "+str(same),
		preview_unchanged and s.removed[p] == [first] and s.graveyard[p].is_empty() and placed.size() == 1 and placed[0].card_data == shield and s.player_hp[p] == 29,
		[preview_unchanged,placed.size(),s.player_hp[p]])

func _remove_chosen_copy(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield,shield]
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	var target: CardData = s.graveyard[p][0]
	assert(_response(s,enemy,"移出被指定的那一张",s.move_card_to_removed.bind(p,target,"graveyard",0)))
	settle(s)
	check(p,"指定副本被移出，原墓地另一同名副本不能代替",
		s.removed[p] == [shield] and s.graveyard[p] == [shield] and s.boards[p].face_up_units().is_empty() and s.player_hp[p] == 29,
		[s.removed[p].size(),s.graveyard[p].size(),s.boards[p].face_up_units().size(),s.player_hp[p]])

func _leave_and_return(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield]
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	var reenter := func() -> void:
		var departed: CardData = s.removed[p].pop_back()
		s.graveyard[p].append(departed)
		s.record_grave(p,departed,"removed")
	assert(_response(s,enemy,"移出区盾魔送墓",reenter))
	assert(not s.pass_response_priority(p))
	var target: CardData = s.graveyard[p][0]
	assert(_response(s,enemy,"先移出盾魔",s.move_card_to_removed.bind(p,target,"graveyard",0)))
	settle(s)
	check(p,"同一实体离墓再进墓也不能代替原区域对象",
		s.graveyard[p] == [shield] and s.removed[p].is_empty() and s.boards[p].face_up_units().is_empty() and s.player_hp[p] == 29,
		[s.graveyard[p].size(),s.boards[p].face_up_units().size(),s.player_hp[p]])

func _cancelled_link(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var witness := unit(s,p,HOST,0,DEF)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield]
	var earlier := func() -> void:
		if s.graveyard[p] == [shield]: s.move_card_to_removed(p,shield,"graveyard",0)
	assert(s.queue_chain_effect(p,witness.card_data,"field","先前已宣言的墓地命令",earlier,false,witness))
	assert(not s.pass_response_priority(q))
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	var cancel := func() -> void: s.effect_chain.items.pop_back()
	assert(_response(s,enemy,CANCEL,cancel))
	settle(s)
	check(p,"铠魔起动被无效后，更早宣言仍能使用原墓地牌",
		s.removed[p] == [shield] and s.graveyard[p].is_empty() and s.grave_references.is_empty(),s.removed[p].size())

func _shared_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var lower := unit(s,p,ARMOR)
	var upper := unit(s,p,ARMOR,1)
	unit(s,p,SWORD,2)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield]
	assert(_armor_link(s,lower,_select_grave(s,lower,0)))
	assert(not s.pass_response_priority(q))
	assert(_armor_link(s,upper,_select_grave(s,upper,0)))
	var cancel := func() -> void: s.effect_chain.items.pop_back()
	assert(_response(s,enemy,CANCEL,cancel))
	settle(s)
	var placed := s.boards[p].face_up_units()
	check(p,"同一墓地目标供两项引用，仅取消后来宣言仍可放置",
		s.graveyard[p].is_empty() and placed.size() == 1 and placed[0].card_data == shield and s.player_hp[p] == 29,
		[s.graveyard[p].size(),placed.size(),s.player_hp[p]])

func _later_response(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield]
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	var target: CardData = s.graveyard[p][0]
	assert(_response(s,enemy,"宣言移出实际盾魔",s.move_card_to_removed.bind(p,target,"graveyard",0)))
	var cancel := func() -> void: s.effect_chain.items.remove_at(0)
	assert(_response(s,armor,CANCEL,cancel))
	settle(s)
	check(p,"铠魔被无效后，仍待结算的较晚连锁保留指定对象",
		s.removed[p] == [shield] and s.graveyard[p].is_empty() and s.grave_references.is_empty(),s.removed[p].size())

func _return_through_field(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := _field(s,p)
	var enemy := unit(s,q,HOST)
	var shield := c(SHIELD)
	s.graveyard[p] = [shield]
	assert(_armor_link(s,armor,_select_grave(s,armor,0)))
	var response := func() -> void:
		var revived := UnitInstance.new(s.graveyard[p].pop_at(0),p,0,DEF)
		assert(s.boards[p].place_unit(revived,DEF,0))
		assert(s.leave_field(revived,s.graveyard[p],enemy,false,true,q))
	assert(_response(s,enemy,"目标离墓进场后再被破坏",response))
	settle(s)
	check(p,"离墓进场再破坏时，原墓地目标已失效",
		s.graveyard[p] == [shield] and s.boards[p].face_up_units().is_empty() and s.player_hp[p] == 29,
		[s.graveyard[p].size(),s.boards[p].face_up_units().size(),s.player_hp[p]])
