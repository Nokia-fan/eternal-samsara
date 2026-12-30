extends "res://tools/audit_priority_rules.gd"

## 白皮书 302.4、304.2、826。费用和效果分开计，未能发动替代时不判定替代后的禁魔。
func run() -> void:
	CardDatabase.initialize()
	seed(826)
	for p in 2:
		maid(p)
		ice(p)
		then_bounce(p)
		changed_ice(p)
		boat_target(p)
		self_then(p)
		dragon_actions(p)
		spell_then(p)
	print("THEN ",checked," 差异 ",failed)
	quit(2 if checked != 188 else (1 if failed else 0))

func find_label(opts: Dictionary,word: String) -> String:
	for label: String in opts:
		if word.is_empty() or word in label: return label
	return ""

func respond(s: GameState,p: int,id: String,word: String = "") -> bool:
	var opts: Dictionary = Responses.options(s,p).get(c(id),{})
	var label := find_label(opts,word)
	return not label.is_empty() and queue(s,p,id,{label:opts[label]})

func start(s: GameState,u: UnitInstance,opts: Dictionary) -> bool:
	return not opts.is_empty() and s.queue_chain_effect(u.owner_id,u.card_data,"field",opts.keys()[0],opts.values()[0],false,u)

func maid(p: int) -> void:
	var q := 1-p
	for id: String in ["G1-69","PN-04","SA-36","FH-116"]:
		for attempt in [false,true]:
			var s := state(p)
			var maid_card := unit(s,p,id)
			s.hand[q] = [c("M1-04"),c("M1-65"),c("G2-249")]
			var abilities := PrintDuel.activation_options(s,maid_card)
			var fired := start(s,maid_card,abilities)
			var paid: bool = c(id) in s.graveyard[p] and maid_card not in s.boards[p].face_up_units()
			var counter: bool = attempt and fired and respond(s,q,"G2-249")
			check(p,id+" 自毁费用在响应前支付 "+("尝试破坏" if attempt else "无响应"),fired and paid and not counter,[abilities.keys(),fired,paid,counter])
			var inspected := 0
			if fired:
				assert(not s.pass_response_priority(s.response_player))
				assert(s.pass_response_priority(s.response_player))
				while not s.effect_chain.items.is_empty():
					var link := s.pop_chain_effect()
					var options := PrintDuel.resolve(link.effect)
					for i in 10:
						if options.is_empty(): break
						var index := 0
						if "检视" in str(options.keys()) and "舍弃" in str(options.keys()):
							inspected = options.size()
							for j in options.size():
								if str(options.keys()[j]).ends_with("神眷骑士"): index = j
						options = PrintDuel.resolve(options.values()[index])
					assert(options.is_empty())
					s.complete_chain_card()
				s.finish_chain_resolution()
			var discarded := s.graveyard[q].count(c("M1-04"))+s.graveyard[q].count(c("M1-65"))
			var once := s.graveyard[p].count(c(id)) == 1
			check(p,id+" 检视并弃一 "+("尝试破坏" if attempt else "无响应"),fired and once and inspected == (2 if counter else 3) and discarded == 1 and c("M1-65") in s.graveyard[q] and s.hand[q].size() == (1 if counter else 2),
				[once,inspected,discarded,s.hand[q].size(),counter])

func ice(p: int) -> void:
	var q := 1-p
	for id: String in ["M1-103","G2-187","WD-77"]:
		for mode: String in ["正常","防止","减二","转移","女神无海","女神有海","草船"]:
			var s := state(q)
			s.player_hp[q] = 20
			var receiver: UnitInstance
			match mode:
				"防止": unit(s,q,"M10-02",0,DEF)
				"减二":
					var giant := unit(s,q,"M6-01")
					assert(activate(s,giant,PrintDuel.activation_options(s,giant)))
				"转移":
					receiver = unit(s,p,"M1-08")
					var general := unit(s,q,"M8-19")
					assert(activate(s,general,PrintDuel.activation_options(s,general)))
				"女神无海","女神有海":
					unit(s,q,"M11-48")
					if mode == "女神有海":
						s.extra_deck[q] = [c("M11-80")]
						assert(PrintDuel.activate_destiny_sea(s,q))
						s.destiny_sea[q] = [c("M14-39")]
				"草船":
					unit(s,q,"P3-S14")
					s.hand[q] = [c("P3-S37")]
			s.hand[p] = [c(id)]
			assert(s.begin_priority_window(p))
			var fired := respond(s,p,id)
			var boat := false
			if mode == "草船" and fired: boat = respond(s,q,"P3-S37","冰澈弹")
			var menus: Array = []
			if fired:
				settle(s)
				for i in 4:
					var opts := PrintDuel.leave_trigger_options(s)
					if opts.is_empty(): break
					menus.append(opts.keys())
					var label := find_label(opts,"神圣")
					if label.is_empty(): label = find_label(opts,"不发动")
					if label.is_empty(): label = find_label(opts,"否 · 保留盖放")
					if label.is_empty(): break
					PrintDuel.resolve(opts[label])
			var loss := 20-s.player_hp[q]
			var lock := s.used.has("silence%d" % q)
			var moved := 4-receiver.current_dp if receiver else 0
			s.hand[q].append(c("M1-98"))
			var normal := Responses.options(s,q,true).has(c("M1-98"))
			var instant := false
			if fired and s.begin_priority_window(q):
				s.hand[q].append(c("M1-103"))
				instant = Responses.options(s,q).has(c("M1-103"))
				s.pass_response_priority(q)
				s.pass_response_priority(p)
			var seen := [fired,loss,moved,lock,normal,instant,boat,menus]
			if mode == "女神有海" or mode == "草船":
				var changed := (loss == 3 if mode == "女神有海" else boat and loss == -6)
				if mode == "草船":
					check(p,"P3-S37 指定使用中的 "+id+" 改为治疗六点",fired and changed,seen)
				elif id != "WD-77":
					check(p,"M11-48 改变 "+id+" 原伤害",fired and changed,seen)
				if not changed:
					print("BLOCKED P",p," ",id," ",mode," 未完成变更，后段不判 ",seen)
					continue
			if id == "WD-77" and mode not in ["正常","女神无海"]:
				print("OBS P",p," ",id," 原文无然后 ",mode," ",seen)
				continue
			var damage: int = {"正常":2,"女神无海":2,"女神有海":3,"草船":-6}.get(mode,0)
			var ok := fired and loss == damage and lock == (damage == 2) and normal != lock and instant != lock
			if mode == "转移": ok = ok and moved == 2
			check(p,id+" "+mode+" 实际伤害和禁魔",ok,seen)

func then_bounce(p: int) -> void:
	var q := 1-p
	for reply: String in ["","M1-112","G2-249"]:
		var s := state(p)
		var target := unit(s,q,"M1-65")
		s.hand[p] = [c("M1-118")]
		if not reply.is_empty(): s.hand[q] = [c(reply)]
		var opts: Dictionary = PrintDuel.player_choices(s,p,c("M1-118"),target)
		var label := find_label(opts,"对手")
		var fired := not label.is_empty() and queue(s,p,"M1-118",{label:opts[label]})
		var answered := fired and not reply.is_empty() and respond(s,q,reply)
		if fired: settle(s)
		var back: bool = c("M1-65") in s.hand[q]
		var buried: bool = c("M1-65") in s.graveyard[q]
		var ok := fired and answered == (not reply.is_empty()) and s.player_hp[q] == (27 if reply.is_empty() else 30)
		check(p,"M1-118 回手后伤害 "+("无响应" if reply.is_empty() else reply),ok and (buried if reply == "G2-249" else back),[fired,answered,back,buried,s.player_hp[q]])


## 独立注入伤害结果，验证冰澈弹后段。这里不验证女神或草船本身。
class ChangedHit extends GameState:
	var heal := false
	var replaced := false
	func apply_damage_to_player(player_id: int,amount: int,unpreventable: bool = false,source_owner: int = -1,adjusted: bool = false,divine: bool = false,after: Callable = Callable()) -> void:
		if not replaced and amount == 2 and source_owner == 1-player_id:
			replaced = true
			if heal:
				heal_by_magic(player_id,6)
				if after.is_valid(): after.call()
			else:
				super.apply_damage_to_player(player_id,3,false,source_owner,false,true,after)
			return
		super.apply_damage_to_player(player_id,amount,unpreventable,source_owner,adjusted,divine,after)

func changed_ice(p: int) -> void:
	for id: String in ["M1-103","G2-187"]:
		for heal in [false,true]:
			var s := ChangedHit.new()
			s.print_mode = true
			s.current_phase = Enums.Phase.ACTION
			s.active_player_id = 1-p
			s.current_turn = 9
			s.heal = heal
			s.player_hp[1-p] = 20
			for side in 2:
				for i in 6: s.add_stone(side,c("MS-WATER" if i < 3 else "MS-FIRE"))
				for i in 6: s.deck[side].append(c("M1-04"))
			s.hand[p] = [c(id)]
			s.hand[1-p] = [c("M1-98")]
			assert(s.begin_priority_window(p))
			assert(respond(s,p,id))
			settle(s)
			var hp := s.player_hp[1-p]
			assert(s.replaced and hp == (26 if heal else 17))
			var can_cast := not play(s,1-p,"M1-98").is_empty()
			var locked := s.used.has("silence%d" % (1-p))
			check(p,id+" 独立注入"+("治疗6" if heal else "神圣3")+" 后不封魔",not locked and can_cast,[hp,locked,can_cast])

func boat_target(p: int) -> void:
	for mode: String in ["策士","盖放","未满足条件"]:
		var s := state(p)
		if mode == "策士": unit(s,p,"P3-S14")
		if mode == "盖放":
			var hidden := unit(s,p,"M1-04")
			hidden.face_down = true
		unit(s,1-p,"M1-07")
		s.hand[p] = [c("P3-S37")]
		var available: Dictionary = Responses.options(s,p,true).get(c("P3-S37"),{})
		var enough := s.can_pay_hand(p,c("P3-S37"))
		check(p,"P3-S37 "+mode+" 场上有敌方战魂",enough and available.is_empty() == (mode == "未满足条件"),[enough,available.keys()])

func self_then(p: int) -> void:
	var q := 1-p
	for id: String in ["G1-70","M8-19","M4-05","M7-34","M7-34v1","FH-114","QX-54"]:
		for reply: String in ["","G2-249","M1-112"]:
			var s := state(p)
			var hero := unit(s,p,id)
			var victim := unit(s,q,"M1-65")
			if not reply.is_empty(): s.hand[q].append(c(reply))
			var opts := PrintDuel.activation_options(s,hero)
			var selected := find_label(opts,"神眷骑士")
			if not selected.is_empty(): opts = {selected:opts[selected]}
			var fired := start(s,hero,opts)
			var stayed := hero in s.boards[p].face_up_units()
			var answered := false
			if fired and not reply.is_empty():
				answered = respond(s,q,reply,c(id).card_name)
			if fired: settle(s)
			var result := false
			match id:
				"G1-70": result = s.used.has("no_hand:%d" % q)
				"M8-19":
					s.apply_damage_to_player(p,2,false,q)
					result = s.player_hp[p] == 30 and victim.current_dp == 1
				"M4-05","FH-114": result = c("M1-65") in s.graveyard[q]
				_: result = c("M1-65") in s.removed[q]
			var gone: bool = c(id) in (s.hand[p] if reply == "M1-112" else s.graveyard[p])
			var ok := fired and stayed and answered == (not reply.is_empty()) and gone and result == reply.is_empty()
			check(p,id+" 破坏此卡然后 "+("无响应" if reply.is_empty() else reply),ok,[opts.keys(),fired,stayed,answered,gone,result])

func dragon_actions(p: int) -> void:
	for id: String in ["M1-13","M1-15"]:
		for removed: String in ["无","前段","后段","来源"]:
			var s := state(p)
			var hero := unit(s,p,id)
			var target := unit(s,1-p,"M1-65")
			s.graveyard[p] = [c("M1-98")]
			var opts := PrintDuel.activation_options(s,hero)
			if not opts.is_empty() and EffectChain.awaiting_targets(opts.values()[0]):
				opts = EffectChain.additional_choices(opts.values()[0])
			var label := find_label(opts,"神眷骑士")
			var fired := not label.is_empty() and start(s,hero,{label:opts[label]})
			if fired:
				# 指定后、结算前模拟已发生的区位变更。
				match removed:
					"前段": assert(s.move_card_to_removed(p,c("M1-98"),"graveyard"))
					"后段": assert(s.leave_field(target,s.removed[1-p]))
					"来源": assert(s.leave_field(hero,s.graveyard[p]))
				settle(s)
			var done: bool = c("M1-65") in (s.hand[1-p] if id == "M1-15" else s.graveyard[1-p])
			var first: bool = c("M1-98") in s.removed[p]
			check(p,id+" 结算前离开 "+removed,fired and first and done == (removed in ["无","来源"]),[label,fired,first,done])


func spell_then(p: int) -> void:
	var q := 1-p
	for id: String in ["M1-105","M4-90","C1-09","S8-42","KS-81"]:
		for blocked in [false,true]:
			var s := state(q if id == "S8-42" else p)
			var owner := p if id == "KS-81" else q
			var u := unit(s,owner,"M1-11")
			s.player_hp[p] = 15
			s.hand[p] = [c(id)]
			if id == "S8-42": assert(s.begin_priority_window(p))
			var options := play(s,p,id)
			var fired := queue(s,p,id,options)
			# 在入链且已确定对象后，设置本回合全防伤状态。
			u.temporary_prevent_all_damage = blocked
			if fired: settle(s)
			var received := 5-u.current_dp
			var first: bool = (received == 0 and u in s.boards[owner].face_up_units()) if blocked else received == {"M1-105":3,"M4-90":3,"C1-09":13,"S8-42":1,"KS-81":3}[id]
			var follow := false
			match id:
				"M1-105":
					if u in s.boards[owner].face_up_units(): s.leave_field(u,s.graveyard[owner])
					follow = c("M1-11") in s.removed[owner]
				"M4-90","C1-09": follow = s.player_hp[p] == (18 if id == "M4-90" else 20)
				"S8-42": follow = not strike(s,u)
				"KS-81":
					s.apply_damage_to_player(p,3,false,q)
					follow = s.player_hp[p] == 15
			check(p,id+" 伤害后续 "+("防止" if blocked else "正常"),fired and first and follow != blocked,[options.keys(),fired,received,follow,s.player_hp[p]])
	for id: String in ["M3-80","G2-185"]:
		for mode: String in ["正常","防止","首目标离场","次目标离场"]:
			var s := state(p)
			var hit := unit(s,q,"M1-11")
			var shield := unit(s,p,"M1-08")
			s.hand[p] = [c(id)]
			var first := play(s,p,id)
			var second := EffectChain.additional_choices(first.values()[0]) if not first.is_empty() else {}
			var fired := queue(s,p,id,second)
			match mode:
				"防止": hit.temporary_prevent_all_damage = true
				"首目标离场": assert(s.leave_field(hit,s.graveyard[q]))
				"次目标离场": assert(s.leave_field(shield,s.graveyard[p]))
			if fired: settle(s)
			var first_ok := (5-hit.current_dp) == (2 if mode in ["正常","次目标离场"] else 0)
			var protection := false
			if shield in s.boards[p].face_up_units():
				var probe := DamageResolver.hit(s,shield,2,null,false,true)
				DamageResolver.apply_hit(s,shield,probe)
				protection = shield.current_dp == 4
			check(p,id+" 先伤害再防伤 "+mode,fired and first_ok and protection == (mode == "正常"),
				[fired,5-hit.current_dp,protection,first.size(),second.size()])
