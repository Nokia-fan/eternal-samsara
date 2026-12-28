extends RefCounted

## 206.1.d、602.1、804.4。战区转法力区仍在场上。待机效果挂在这次进场的实物，
## 不挂在共享的 CardData 或会因前一张石离开而变化的数组下标上。
const END_MARKS := ["banish_at_end_","destroy_at_end_","return_at_end_"]

static func to_stone(s: GameState, u: UnitInstance, serial: int) -> void:
	if s.exile_on_leave.erase(u): s.used["exile_stone:%d" % serial] = true
	for prefix: String in END_MARKS:
		var key := prefix+str(u.get_instance_id())
		if s.used.has(key):
			s.used[prefix+"stone:"+str(serial)] = s.used[key]
			s.used.erase(key)
	var injury := u.max_dp-u.current_dp
	if injury > 0: s.used["injury_stone:%d" % serial] = injury
	if u.has_attacked_this_turn or u.has_defended_this_turn or u.attacks_performed_this_turn or u.defenses_this_turn:
		s.used["combat_stone:%d" % serial] = [u.has_attacked_this_turn,u.has_defended_this_turn,u.attacks_performed_this_turn,u.defenses_this_turn]

static func to_unit(s: GameState, serial: int, u: UnitInstance) -> void:
	var exile := s.used.erase("exile_stone:%d" % serial)
	if u and exile: s.exile_on_leave[u] = true
	for prefix: String in END_MARKS:
		var key := prefix+"stone:"+str(serial)
		if not s.used.has(key): continue
		if u: s.used[prefix+str(u.get_instance_id())] = s.used[key]
		s.used.erase(key)
	var injury_key := "injury_stone:%d" % serial
	var combat_key := "combat_stone:%d" % serial
	if u:
		u.current_dp -= int(s.used.get(injury_key,0))
		var combat: Array = s.used.get(combat_key,[])
		if not combat.is_empty():
			u.has_attacked_this_turn = combat[0]
			u.has_defended_this_turn = combat[1]
			u.attacks_performed_this_turn = combat[2]
			u.defenses_this_turn = combat[3]
	s.used.erase(injury_key)
	s.used.erase(combat_key)

## 305.6。保持与战区相同的离场处理顺序，原序号丢失后不另选同名卡。
static func finish_stones(s: GameState, p: int) -> void:
	for i in range(s.stones[p].size()-1,-1,-1):
		var serial := s.stone_id(p,i)
		for prefix: String in END_MARKS:
			var key := prefix+"stone:"+str(serial)
			if not s.used.has(key): continue
			var actor: int = s.used[key] if s.used[key] is int else p
			if not s.can_target_stone(p,serial,actor): continue
			match prefix:
				"banish_at_end_": s.move_stone_out(p,i,"removed")
				"destroy_at_end_": s.move_stone_out(p,i,"grave")
				"return_at_end_": s.move_stone_out(p,i,"hand")
			break
