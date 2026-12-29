extends "res://tools/audit_priority_rules.gd"

const Damage := preload("res://core/DamageResolver.gd")
const Actions := preload("res://core/M23Actions.gd")

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_deck_guard(p)
		_wei(p)
		_anparo(p)
		_combat_roundtrip(p)
	print("DAMAGE ADJUSTMENTS ",checked," 差异 ",failed)
	quit(1 if failed or checked != 38 else 0)

func _pick(opts: Dictionary, clue: String) -> void:
	for label: String in opts:
		if clue in label:
			PrintDuel.resolve(opts[label])
			return

func _hit(s: GameState,u: UnitInstance,target: Variant,amount: int,combat: bool,spent: Dictionary = {}) -> void:
	var damage := Damage.hit(s,target,amount,u,combat,true,false,spent)
	Damage.apply_hit(s,target,damage,u)

func _deck_guard(p: int) -> void:
	var q := 1-p
	for mode in ["none","combat_unit","combat_player","effect_player","effect_zero"]:
		var s := state(p)
		var source := unit(s,p,"M10-52")
		var friend := unit(s,p,"M10-52",1)
		var target := unit(s,q,"P1-39")
		match mode:
			"combat_unit": _hit(s,source,target,1,true)
			"combat_player": _hit(s,source,q,1,true)
			"effect_player": _hit(s,source,q,1,false)
			"effect_zero": _hit(s,source,q,0,false)
		var can_return := not PrintDuel.activation_options(s,source).is_empty()
		var allowed: bool = mode not in ["combat_player","effect_player"]
		var second_allowed := not PrintDuel.activation_options(s,friend).is_empty()
		check(p,"L395 回底资格 "+mode,can_return == allowed and second_allowed,[can_return,second_allowed])
	var s := state(p)
	var source := unit(s,p,"M10-52")
	s.add_stone(p,c("M10-95"))
	s.deck[p].append(c("M10-52"))
	_pick(PrintDuel.activation_options(s,source),"回到卡组底")
	var top := s.deck[p].size()
	var mill := Actions.top.bind(s,p,1)
	var banish := Actions.top.bind(s,p,1,true)
	s.with_effect_scope("trigger",q,mill,false,c("M2-67"))
	s.with_effect_scope("trigger",p,banish,false,c("M3-33"))
	s.with_effect_scope("trigger",p,s.draw_then.bind(p,1),false,c("M2-94"))
	var protected: bool = s.deck[p].size() == top and s.hand[p].is_empty() and s.removed[p].is_empty()
	var river_blocked := PrintDuel.stone_options(s,p,s.stones[p].size()-1).is_empty()
	s.with_effect_scope("spell",q,mill,false,c("M1-113"))
	var ordinary_spell: bool = s.deck[p].size() == top-1
	TurnSteps.end_turn(s)
	check(p,"L395 触发及河图卡组免疫、回合对照",protected and river_blocked and ordinary_spell and not s.deck_immune_to_effect(p,c("M10-95")),[protected,river_blocked,ordinary_spell])

func _wei(p: int) -> void:
	var q := 1-p
	for mode in ["unit","player","no_hero","special","zero","shared"]:
		var s := state(p)
		var source := unit(s,p,"KS-08")
		if mode != "no_hero": unit(s,p,"KS-17",1)
		var target := unit(s,q,"P1-39")
		var damage_target: Variant = target if mode in ["unit","shared"] else q
		var spent := {}
		_hit(s,source,damage_target,0 if mode == "zero" else 1,mode != "special",spent)
		if mode == "shared": _hit(s,source,q,1,true,spent)
		var base := s.player_hp[q]
		var opts := PrintDuel.leave_trigger_options(s)
		_pick(opts,"火焰伤害")
		var fires: bool = mode in ["unit","player","shared"]
		check(p,"L113 魏兵 "+mode,base-s.player_hp[q] == (1 if fires else 0) and s.pending_leave_triggers.is_empty(),[opts.keys(),base-s.player_hp[q]])

func _anparo(p: int) -> void:
	var q := 1-p
	for mode in ["combat","special","no_earth","vehicle","zero"]:
		var s := state(p)
		var source := unit(s,p,"M8-50")
		var target := unit(s,q,"P1-32" if mode == "vehicle" else "P1-39")
		if mode == "no_earth": s.mana_zone[p] = [Enums.Element.FIRE,Enums.Element.EARTH]
		_hit(s,source,target,0 if mode == "zero" else 1,mode != "special")
		var opts := PrintDuel.leave_trigger_options(s)
		_pick(opts,"破坏受伤战魂")
		check(p,"L255 安帕罗 "+mode,(target.card_data in s.graveyard[q]) == (mode == "combat"),opts.keys())

func _combat_roundtrip(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var source := unit(s,p,"M8-50")
	var target := unit(s,q,"P1-39")
	var hit := CombatResolver.resolve_combat(s,source,ATTACK,0,null,false,false)
	var opts := PrintDuel.leave_trigger_options(s)
	_pick(opts,"破坏受伤战魂")
	check(p,"L255 完整战斗后可破坏受伤战魂",hit.success and target.card_data in s.graveyard[q],opts.keys())
	s = state(p)
	source = unit(s,p,"KS-08")
	unit(s,p,"KS-17",1)
	hit = CombatResolver.resolve_combat(s,source,FACE,0,null,false,false)
	opts = PrintDuel.leave_trigger_options(s)
	_pick(opts,"火焰伤害")
	check(p,"L113 完整直击再选追加伤害",hit.success and s.player_hp[q] == 30-source.current_ap-1,opts.keys())
