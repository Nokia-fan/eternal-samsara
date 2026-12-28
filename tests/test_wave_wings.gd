extends "res://tests/m1_review/law.gd"

func run() -> void:
	for id: String in ["M1-144","G2-260"]:
		for p in 2:
			var s := state([],"",p)
			var c := card(id)
			s.extra_deck[p].append(c)
			var u := put(s,"M3-32",0,p,DEF)
			put(s,"M2-25",0,p)
			var third := put(s,"M6-28",1,p)
			var opts := PrintDuel.zone_activation_options(s,p,c,"extra")
			check(id,"满足三飞马可以开阵",not opts.is_empty())
			if opts.is_empty(): continue
			queue(s,c,opts,"",p,"extra")
			begin_resolution(s)
			s.finish_chain_resolution()
			u.suppress_effects_this_turn()
			check(id,"失去自身效果后仍可从防守区攻击",u.effects_suppressed_this_turn and ActionValidator.has_advance(s,u))
			var guard := put(s,6,0,1-p,DEF)
			check(id,"护卫仍拦截直击",ActionValidator.can_declare_attack(s,u,Enums.TargetType.PLAYER,0) != Enums.ActionResult.SUCCESS)
			s.leave_field(guard,s.graveyard[1-p])
			s.leave_field(third,s.graveyard[p])
			check(id,"少一匹飞马就失效",not ActionValidator.has_advance(s,u))
			put(s,"M6-28",1,p)
			check(id,"条件恢复重新允许",ActionValidator.has_advance(s,u))
			s.boards[p].remove_formation()
			check(id,"移除阵型立即失效",not ActionValidator.has_advance(s,u))
			s.boards[p].deploy_formation(c)
			var result := CombatResolver.resolve_combat(s,u,Enums.TargetType.PLAYER,0,null,false)
			check(id,"失效飞马实际完成攻击",result.success and u.has_attacked_this_turn and s.player_hp[1-p]<30,result)
