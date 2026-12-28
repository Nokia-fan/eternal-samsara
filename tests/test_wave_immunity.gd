extends "res://tests/m1_review/law.gd"

func run() -> void:
	for p in 2:
		var q := 1-p
		var s := state(["SP-141"],"火火",p)
		var u := put(s,"G1-03",0,q)
		var c := card("SP-141")
		u.current_dp -= 1
		var choices := PrintDuel.player_choices(s,p,c,u)
		check(c.id,"抗五可指定",not choices.is_empty())
		if not choices.is_empty():
			queue(s,c,choices,"",p)
			u.temporary_opponent_immunity = true
			u.temporary_own_immunity = true
			begin_resolution(s)
			s.finish_chain_resolution()
			check(c.id,"连锁中获得全免，破坏失效",u in s.boards[q].face_up_units() and c in s.graveyard[p])
		s = state(["SP-150"],"地地",p)
		s.removed[p].append(card("M14-36"))
		u = put(s,"M3-74",0,q)
		var other := put(s,"M8-18",1,q)
		c = card("SP-150")
		check(c.id,"全免不可指定",PrintDuel.player_choices(s,p,c,other).is_empty())
		check(c.id,"普通敌方魔法被抗九拒绝",not s.boards[q].accepts_effect(u,p,card("SP-141")))
		choices = PrintDuel.player_choices(s,p,c,u)
		check(c.id,"抗九可指定",not choices.is_empty())
		if not choices.is_empty():
			play(s,c.id,"",p,u)
			check(c.id,"廉贞回手并造成十伤",card("M14-36") in s.hand[p] and u.card_data in s.graveyard[q])
		s = state(["SP-124"],"火火",p)
		put(s,"P3-S07",0,p)
		u = put(s,"G1-03",0,q)
		u.temporary_own_immunity = true
		u.temporary_opponent_immunity = true
		other = put(s,"M1-64",1,q)
		other.current_ap += 1
		c = card("SP-124")
		var before := u.current_dp
		check(c.id,"无视免疫穿透全免及魔抗",s.boards[q].accepts_effect(u,p,c))
		if not PrintDuel.player_choices(s,p,c,null).is_empty(): play(s,c.id,"",p)
		check(c.id,"全场穿透免疫，修正者加伤",u.current_dp == before-3 and other.current_dp == other.max_dp-13 and other.card_data in s.graveyard[q],u.current_dp)
		s = state(["P3-S38"],"火火水水风风地地光光暗暗",p)
		put(s,"P3-S07",0,p)
		u = put(s,"G1-03",0,q)
		u.temporary_opponent_immunity = true
		c = card("P3-S38")
		before = u.current_dp
		check(c.id,"同一对象拒绝敌方效果、接受己方效果",not u.allows_effect(p,c) and u.allows_effect(q,c))
		if not PrintDuel.player_choices(s,p,c,u).is_empty(): play(s,c.id,"",p,u)
		check(c.id,"视为对方效果，实际命中",u.current_dp == before-3,u.current_dp)
		s = state([],"光光光光",p)
		c = card("M12-73")
		s.boards[p].add_magic(c)
		u = put(s,"G1-03",0,q)
		other = put(s,"M8-18",1,q)
		var own := put(s,6,0,p)
		choices = CardEffectRuntime.magic_activation_options(s,p,0,c)
		if not choices.is_empty(): choose(choices,"")
		check(c.id,"全场只穿魔抗，保留全免及己方",u.current_dp==u.max_dp-3 and other.current_dp==other.max_dp and own.current_dp==own.max_dp and s.player_hp[q]==27 and s.player_hp[p]==30,[choices.keys(),u.current_dp,s.player_hp])
		s = state([], "", q)
		u = put(s,"G1-03",0,q)
		u.temporary_opponent_immunity = true
		c = card("SP-119")
		s.boards[p].add_magic(c)
		s.current_phase = Enums.Phase.COMBAT_SUB
		s.pending_combat = {"attacker":u,"defender":null}
		check(c.id,"二气瓶按攻击者一方的效果选取，穿过免疫对方和魔抗",CardEffectRuntime._combat_target(s,p,c) == u)
		u.temporary_own_immunity = true
		check(c.id,"二气瓶不能穿过全免",CardEffectRuntime._combat_target(s,p,c) == null)

		s = state(["SP-141"],"火火",p)
		u = put(s,"G1-03",0,q)
		c = card("SP-141")
		check(c.id,"未受伤不可指定",PrintDuel.player_choices(s,p,c,u).is_empty())
		u.current_dp -= 1
		other = put(s,"M3-74",1,q)
		other.current_dp -= 1
		check(c.id,"受伤但抗九不可指定",PrintDuel.player_choices(s,p,c,other).is_empty())
		play(s,c.id,"",p,u)
		check(c.id,"抗五受伤战魂实际破坏，抗九留场",u.card_data in s.graveyard[q] and other in s.boards[q].face_up_units())
