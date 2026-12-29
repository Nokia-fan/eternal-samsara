extends "res://tools/audit_priority_rules.gd"

const Magic := preload("res://core/FieldMagic.gd")
const EarlyBattle := preload("res://core/EarlyCombat.gd")

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		pabu(p)
		lock_wolf(p)
		ward_wolf(p)
		petrify(p)
		osiris(p)
		brutus(p)
		silo(p)
		lu_bu(p)
		sacrifice_wolf(p)
	print("ACTIVATION13 ",checked," 差异 ",failed)
	quit(2 if checked != 40 else (1 if failed else 0))

func use(s: GameState,u: UnitInstance,word: String = "") -> bool:
	for label: String in PrintDuel.activation_options(s,u):
		if word.is_empty() or word in label: return activate(s,u,{label:PrintDuel.activation_options(s,u)[label]})
	return false

func pabu(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M6-01")
	var ok := use(s,u)
	s.apply_damage_to_player(p,1)
	s.apply_damage_to_player(p,5)
	s.apply_damage_to_player(1-p,5)
	check(p,"帕布按次减少本方伤害",ok and s.player_hp[p] == 27 and s.player_hp[1-p] == 25,s.player_hp)
	TurnSteps.end_turn(s)
	s.apply_damage_to_player(p,3)
	check(p,"帕布跨回合复原",s.player_hp[p] == 24,s.player_hp)

func lock_wolf(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M6-07")
	var target := unit(s,1-p,"M1-04")
	var ok := use(s,u,"敌方攻1")
	check(p,"大灰狼Ⅱ禁移动及攻击",ok and not target.can_attack() and s.blocks_effect_move(target,p,u.card_data) and not s.move_unit(target,DEF,0),target.can_attack())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	check(p,"大灰狼Ⅱ跨回合复原",target.can_attack() and s.move_voluntarily(1-p,target,DEF,0),target.current_zone)

func ward_wolf(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M6-08")
	var target := unit(s,1-p,"M1-04")
	var ok := use(s,u,"敌方攻1")
	check(p,"大灰狼Ⅲ使战魂免疫双方战魂效果",ok and not target.allows_effect(p,u.card_data) and not target.allows_effect(1-p,c("M1-65")) and target.allows_effect(p,c("M5-89")),target.temporary_spirit_immunity)
	s = state(p)
	u = unit(s,p,"M6-08")
	assert(s.boards[1-p].add_magic(c("M5-89")))
	ok = use(s,u,"对方魔法区")
	var board := s.boards[1-p]
	var slot := board.magic_slots.find(c("M5-89"))
	var absorbed := Magic.entries(s,1-p,true,u.card_data,true).is_empty()
	var can_magic := not Magic.entries(s,1-p,true,c("M5-89"),true).is_empty()
	board.remove_magic(slot)
	assert(board.add_magic(c("M5-89")))
	check(p,"大灰狼Ⅲ按魔法实际副本授予免疫",ok and absorbed and can_magic and not Magic.entries(s,1-p,true,u.card_data,true).is_empty(),[absorbed,can_magic])

func petrify(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M9-42")
	var original := Vector2i(u.current_ap,u.current_dp)
	var ok := use(s,u,"放置")
	var stoned := Vector2i(u.current_ap,u.current_dp)
	var regeneration := EarlyBattle.regeneration(u)
	check(p,"石化加防御、再生且仅禁止敌方效果移动",ok and stoned == original+Vector2i(-4,4) and regeneration == 2 and s.blocks_effect_move(u,1-p,c("M1-04")) and not s.blocks_effect_move(u,p),[stoned,regeneration])
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	s.active_player_id = p
	ok = use(s,u,"移除")
	check(p,"石化跨回合并可移除",ok and Vector2i(u.current_ap,u.current_dp) == original and EarlyBattle.regeneration(u) == 0,u.counter_list())

func osiris(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M12-46")
	s.hand[p] = [c("M1-04"),c("M1-65")]
	var ok := use(s,u)
	var hit := DamageResolver.hit(s,1-p,u.current_ap,u,true)
	check(p,"空神座双手牌攻击 2000 且不伤玩家",ok and u.current_ap == 2000 and u.immune_to_card_effects() and hit.amount == 0,[u.current_ap,hit.amount])
	TurnSteps.end_turn(s)
	check(p,"空神座跨回合复原",u.current_ap == 4 and not u.immune_to_card_effects() and DamageResolver.hit(s,1-p,4,u,true).amount == 4,u.current_ap)

func brutus(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"S9-74")
	var ok := use(s,u)
	check(p,"布鲁图斯交换本回合攻防且限一次",ok and [u.current_ap,u.current_dp] == [2,4] and PrintDuel.activation_options(s,u).is_empty(),[u.current_ap,u.current_dp])
	TurnSteps.end_turn(s)
	check(p,"布鲁图斯跨回合复原",[u.current_ap,u.current_dp] == [4,2],[u.current_ap,u.current_dp])

func silo(p: int) -> void:
	for type: String in ["M1-04","M1-23"]:
		var s := state(p)
		var u := unit(s,p,"S11-B01")
		var target := unit(s,1-p,type)
		var dp := target.current_dp
		var ok := use(s,u,target.card_data.card_name)
		check(p,"疾速重击读取敌方防御力 "+type,ok and u.current_ap == 6+dp,[u.current_ap,dp])

func lu_bu(p: int) -> void:
	var s := state(p)
	var ally := unit(s,p,"M1-04",0,DEF)
	var u := unit(s,p,"P1-63")
	var entry := PrintDuel.entry_options(s,u)
	if not entry.is_empty(): PrintDuel.resolve(entry.values()[0])
	check(p,"吕布进场破坏己方其他战区牌",u in s.boards[p].face_up_units() and ally.card_data in s.graveyard[p],s.graveyard[p].size())
	var board := s.boards[p]
	check(p,"吕布阻止其他战魂进场且允许魅影舞姬",not board.place_unit(UnitInstance.new(c("M1-04"),p),DEF,0) and board.place_unit(UnitInstance.new(c("P1-64"),p),DEF,0),board.face_up_units().size())
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",1)
	var ok := use(s,u)
	check(p,"吕布每名敌方战魂 +3/+3",ok and [u.current_ap,u.current_dp] == [11,11],[u.current_ap,u.current_dp])

func sacrifice_wolf(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"M6-09")
	unit(s,p,"M1-04",1)
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",0,DEF)
	var ok := use(s,u)
	check(p,"大灰狼Ⅳ破坏四名战魂并造成 12 点",ok and s.graveyard[p].size() == 2 and s.graveyard[1-p].size() == 2 and s.player_hp[1-p] == 18,s.player_hp)
	s = state(p)
	u = unit(s,p,"M6-09")
	var guarded := unit(s,1-p,"SP-143")
	var own := unit(s,p,"M1-04",1)
	check(p,"大灰狼Ⅳ免疫双方六费以上战魂效果",not u.allows_effect(p,c("S11-B01")) and not u.allows_effect(1-p,c("S11-B01")) and u.allows_effect(1-p,own.card_data) and "狼人" not in u.card_data.subtypes,u.card_data.subtypes)
	ok = use(s,u)
	var choices := PrintDuel.leave_trigger_options(s)
	for label: String in choices:
		if "无效" in label:
			PrintDuel.resolve(choices[label])
			break
	check(p,"大灰狼Ⅳ只按实际破坏计伤",ok and guarded in s.boards[1-p].face_up_units() and s.player_hp[1-p] == 24,[choices.keys(),s.player_hp])
