extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const Cleanse := preload("res://core/ZhanCleanse.gd")
const Rules := preload("res://core/EarlyRules.gd")

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2:
		if not _check(p):
			quit(1)
			return
	print("PASS M14-27 双席 · 效果来源、伤害与控制返还")
	quit()

func _check(p: int) -> bool:
	var s := GameState.new()
	s.print_mode = true
	var card := CardDatabase.get_card("M1-65")
	var u := UnitInstance.new(card,p,0,ATK)
	assert(s.boards[p].place_unit(u,ATK,0))
	var q := 1-p
	s.with_effect_scope("activation",p,_apply.bind(s,u,true,1,1))
	s.with_effect_scope("activation",q,_apply.bind(s,u,false,-2,-1))
	u.take_damage(1)
	s.used.bowl_returns = [{"unit":u,"owner":p}]
	s.used["m23_return_%d" % q] = [{"target":u,"card":card}]
	s.used["m23_return_%d" % p] = [{"target":u,"card":card}]
	Cleanse.clear(s,p,u)
	assert(u.no_attack_this_turn and not u.is_frozen)
	assert(u.temporary_ap_bonus == 1 and u.temporary_dp_bonus == 1)
	assert(u.max_dp-u.current_dp == 1)
	assert(not s.used.has("bowl_returns") and not s.used.has("m23_return_%d" % q))
	assert(s.used.has("m23_return_%d" % p))
	return true

func _apply(s: GameState,u: UnitInstance,own: bool,ap: int,dp: int) -> Dictionary:
	u.no_attack_this_turn = true
	if not own: u.is_frozen = true
	Rules.buff(s,u,ap,dp)
	return {}
