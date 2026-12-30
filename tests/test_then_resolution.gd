extends "res://tools/audit_priority_rules.gd"

const Damage := preload("res://core/DamageResolver.gd")
const ATK_TARGET := Enums.TargetType.ATTACK_ZONE

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		ice_after_choices(p)
		ice_partial(p)
		arrow_damage(p)
		arrow_spell_card(p)
		arrow_chain(p)
		arrow_followups(p)
		arrow_copies(p)
		arrow_cancelled(p)
		goddess_damage(p)
		destruction_save(p)
		thunder_disarm(p)
		kuro_shield(p)
		lance_finish(p)
	print("THEN_RESOLUTION ",checked," 差异 ",failed)
	quit(1 if checked != 42 or failed else 0)

func action(options: Dictionary,word: String) -> Dictionary:
	for key: String in options:
		if word in key: return {key:options[key]}
	return {}

func respond_check(s: GameState,p: int,id: String,word: String) -> bool:
	return queue(s,p,id,action(play(s,p,id),word))

func resolve_event(s: GameState,word: String) -> void:
	var options := action(PrintDuel.leave_trigger_options(s),word)
	assert(not options.is_empty(),word)
	var chosen: Callable = options.values()[0]
	PrintDuel.resolve(chosen)
	PrintDuel.resolve(chosen)

func ice_after_choices(p: int) -> void:
	var q := 1-p
	for prevent: bool in [true,false]:
		var s := state(q)
		var guard := unit(s,q,"M14-18",0,DEF)
		guard.face_down = true
		s.hand[p] = [c("M1-103")]
		assert(s.begin_priority_window(p) and queue(s,p,"M1-103",play(s,p,"M1-103")))
		settle(s)
		var before: bool = s.player_hp[q] == 30 and not s.used.has("silence%d" % q)
		resolve_event(s,"翻开" if prevent else "不发动")
		var expected := 30 if prevent else 28
		check(p,"冰澈弹在防伤选择完成后封魔",before and s.player_hp[q] == expected and s.used.has("silence%d" % q) != prevent,[prevent,s.player_hp[q]])

func ice_partial(p: int) -> void:
	var q := 1-p
	var s := state(q)
	s.used["M1-106:%d" % q] = 1
	s.hand[p] = [c("G2-187")]
	assert(s.begin_priority_window(p) and queue(s,p,"G2-187",play(s,p,"G2-187")))
	settle(s)
	check(p,"冰澈弹部分防止后只实际造成一点",s.player_hp[q] == 29 and not s.used.has("silence%d" % q),s.player_hp[q])

func arrow_damage(p: int) -> void:
	var q := 1-p
	var s := state(p)
	unit(s,p,"P3-S14",0,DEF)
	var selected := unit(s,q,"M1-07")
	var other := unit(s,q,"M1-07",1)
	s.player_hp[p] = 15
	s.hand[p] = [c("P3-S37")]
	assert(respond_check(s,p,"P3-S37","敌方攻1"))
	settle(s)
	Damage.from_unit_to_player(s,p,3,other)
	Damage.from_unit_to_player(s,p,3,selected)
	var healed := s.player_hp[p] == 18
	Damage.from_unit_to_player(s,p,3,selected)
	check(p,"草船仅将指定副本的一次伤害改为治疗",healed and s.player_hp[p] == 15,s.player_hp[p])

func arrow_chain(p: int) -> void:
	var q := 1-p
	var s := state(q)
	s.player_hp[p] = 20
	var hidden := unit(s,p,"M1-04",0,DEF)
	hidden.face_down = true
	var first := unit(s,p,"M1-11")
	var second := unit(s,p,"M1-11",1)
	s.hand[q] = [c("M1-102")]
	s.hand[p] = [c("P3-S37")]
	assert(respond_check(s,q,"M1-102","对方攻击区"))
	var fired := respond_check(s,p,"P3-S37","熔岩断层")
	settle(s)
	check(p,"盖放满足草船条件，范围魔法只替代第一次伤害",fired and s.player_hp[p] == 26 and first.current_dp == 5 and second.current_dp == 2,[s.player_hp[p],first.current_dp,second.current_dp])

	s = state(q)
	unit(s,p,"P3-S14")
	s.hand[q] = [c("M1-112")]
	s.hand[p] = [c("M1-103"),c("P3-S37")]
	assert(queue(s,q,"M1-112",play(s,q,"M1-112")))
	assert(queue(s,p,"M1-103",play(s,p,"M1-103")))
	assert(not s.pass_response_priority(q))
	var opts := play(s,p,"P3-S37")
	check(p,"草船排除对方回手魔法与己方伤害魔法",not opts.is_empty() and action(opts,"使用中的魔法").is_empty(),opts.keys())
	settle(s)

	s = state(q)
	s.hand[q] = [c("M1-103")]
	s.hand[p] = [c("P3-S37")]
	assert(queue(s,q,"M1-103",play(s,q,"M1-103")))
	check(p,"没有盖放或策士不能响应冰澈弹使用草船",play(s,p,"P3-S37").is_empty(),play(s,p,"P3-S37").keys())
	settle(s)

func arrow_followups(p: int) -> void:
	var q := 1-p
	for id: String in ["M4-90","G1-10","M1-98","S8-23"]:
		var s := state(q)
		s.player_hp[p] = 20
		s.player_hp[q] = 20
		var target := unit(s,p,"M1-11")
		unit(s,p,"P3-S14",0,DEF)
		s.hand[q] = [c(id)]
		s.hand[p] = [c("P3-S37")]
		assert(respond_check(s,q,id,"炎狱督军"))
		var fired := respond_check(s,p,"P3-S37",c(id).card_name)
		settle(s)
		# M4-90 的治疗以伤害成功为前提。G1-10 的抽牌是并列动作。
		var expected_hand := 1 if id == "G1-10" else 0
		check(p,id+" 草船替代对战魂的伤害，按卡文检查后段",fired and target.current_dp == 5 and s.player_hp[p] == 26 and s.player_hp[q] == 20 and s.hand[q].size() == expected_hand,[fired,target.current_dp,s.player_hp,s.hand[q].size()])

func arrow_copies(p: int) -> void:
	var q := 1-p
	for index in [1,2]:
		var s := state(q)
		unit(s,p,"P3-S14")
		s.player_hp[p] = 20
		s.hand[q] = [c("M1-103"),c("M1-103")]
		s.hand[p] = [c("P3-S37")]
		assert(queue(s,q,"M1-103",play(s,q,"M1-103")))
		assert(not s.pass_response_priority(p))
		assert(queue(s,q,"M1-103",play(s,q,"M1-103")))
		assert(respond_check(s,p,"P3-S37","连锁 %d · 魔导射击" % index))
		assert(not s.pass_response_priority(q) and s.pass_response_priority(p))
		var hp: Array = []
		while not s.effect_chain.items.is_empty():
			var link := s.pop_chain_effect()
			assert(PrintDuel.resolve(link.effect).is_empty())
			s.complete_chain_card()
			hp.append(s.player_hp[p])
		s.finish_chain_resolution()
		check(p,"草船只对连锁中选定的同印冰澈弹生效",hp == ([20,18,24] if index == 1 else [20,26,24]) and s.used.has("silence%d" % p),hp)

func arrow_cancelled(p: int) -> void:
	var q := 1-p
	var s := state(q)
	unit(s,p,"P3-S14")
	s.player_hp[p] = 20
	s.hand[q] = [c("M1-103"),c("G1-55"),c("M1-103")]
	s.hand[p] = [c("P3-S37")]
	assert(queue(s,q,"M1-103",play(s,q,"M1-103")))
	assert(respond_check(s,p,"P3-S37","冰澈弹"))
	assert(respond_check(s,q,"G1-55","冰澈弹"))
	settle(s)
	var gone := s.player_hp[p] == 20 and not s.used.has("P3-S37") and c("M1-103") in s.graveyard[q]
	assert(queue(s,q,"M1-103",play(s,q,"M1-103")))
	settle(s)
	check(p,"目标在草船结算前被反制，不误伤新连锁的同名牌",gone and s.player_hp[p] == 18 and s.used.has("silence%d" % p),[gone,s.player_hp[p]])

func arrow_spell_card(p: int) -> void:
	var q := 1-p
	var s := state(p)
	unit(s,p,"P3-S14")
	var spell := c("M4-69")
	assert(s.boards[q].place_magic(spell,0) and s.boards[q].place_magic(spell,1))
	s.player_hp[p] = 15
	s.hand[p] = [c("P3-S37")]
	assert(respond_check(s,p,"P3-S37","魔法区2"))
	settle(s)
	assert(s.begin_priority_window(q))
	var hit := s.apply_damage_to_player.bind(p,2,false,q)
	assert(s.queue_chain_effect(q,spell,"magic","测试同印第一张",hit,false,null,0))
	settle(s)
	assert(s.player_hp[p] == 13)
	assert(s.begin_priority_window(q))
	assert(s.queue_chain_effect(q,spell,"magic","测试同印第二张",hit,false,null,1))
	settle(s)
	check(p,"草船只变更所选魔法区代次",s.player_hp[p] == 19,s.player_hp[p])

func goddess_damage(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var u := unit(s,p,"M11-48")
	var attacker := unit(s,q,"M1-77")
	s.destiny_sea[p] = [c("M14-39")]
	var initial := u.current_dp
	var hit := CombatResolver.resolve_combat(s,attacker,ATK_TARGET,0,null,false)
	assert(hit.success and s.player_hp[p] == 30 and u.current_dp == initial)
	resolve_event(s,"神圣")
	var converted := s.player_hp[p] == 27 and u.current_dp == initial
	Damage.from_unit_to_player(s,p,2,attacker)
	check(p,"往昔女神将自身所受的战斗伤害变更，单回合只作用一次",converted and s.player_hp[p] == 25 and s.pending_leave_triggers.is_empty(),[s.player_hp[p],u.current_dp])

func destruction_save(p: int) -> void:
	for prevent: bool in [true,false]:
		var s := state(p)
		var u := unit(s,p,"M7-34")
		# 使测试来源和韩梅梅保护的对象相符，复用真实破坏无效选择。
		var copied := u.card_data.duplicate() as CardData
		copied.subtypes.append("植物")
		u.card_data = copied
		unit(s,p,"SP-143",1)
		var victim := unit(s,1-p,"M1-65")
		var opts := PrintDuel.activation_options(s,u)
		assert(s.queue_chain_effect(p,copied,"field",opts.keys()[0],opts.values()[0],false,u))
		settle(s)
		var pending := copied not in s.graveyard[p] and victim.card_data not in s.removed[1-p]
		resolve_event(s,"韩梅梅" if prevent else "不发动")
		check(p,"自毁被无效则不移出已选战魂",pending and (victim.card_data in s.removed[1-p]) != prevent and (copied in s.graveyard[p]) != prevent,prevent)

func thunder_disarm(p: int) -> void:
	var s := state(p)
	s.stones[p] = [c("MS-FIRE")]
	s.mana_zone[p] = [Enums.Element.FIRE]
	var u := unit(s,p,"FH-114")
	unit(s,1-p,"M1-65")
	check(p,"撼天雷战魂的起动需求包括一光",action(PrintDuel.activation_options(s,u),"火焰伤害").is_empty(),PrintDuel.activation_options(s,u).keys())

func kuro_shield(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M1-11")
	s.hand[p] = [c("KS-81")]
	assert(respond_check(s,p,"KS-81","炎狱督军"))
	settle(s)
	s.apply_damage_to_player(p,4,false,1-p)
	s.apply_damage_to_player(p,1,false,1-p)
	check(p,"通常苦肉计在成功命中后仅防止三点",u.current_dp == 2 and s.player_hp[p] == 28,[u.current_dp,s.player_hp[p]])

func lance_finish(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var u := unit(s,q,"M1-65")
	s.hand[p] = [c("M1-105")]
	assert(respond_check(s,p,"M1-105","神眷骑士"))
	settle(s)
	check(p,"极寒冰枪完整伤害后应用本次离场替代",u.card_data in s.removed[q] and u.card_data not in s.graveyard[q],s.removed[q].size())
