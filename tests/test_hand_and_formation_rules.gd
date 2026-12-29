extends "res://tools/audit_priority_rules.gd"

const Formation := preload("res://core/Formations.gd")
const Piercing := preload("res://core/FantasyDamage.gd")
const Shift := preload("res://core/PrintShift.gd")

func run() -> void:
	CardDatabase.initialize()
	seed(12956)
	for p in 2:
		_birds(p)
		_gale(p)
		_princess(p)
		_exchange(p)
		_scorpion(p)
		_dream(p)
		_banner(p)
		_hero(p)
		_spells(p)
		_pumpkin(p)
	print("HAND_AND_FORMATION ",checked," 差异 ",failed)
	quit(1 if failed or checked < 50 else 0)

func _rule(s: GameState,p: int,id: String) -> Dictionary:
	return PrintDuel.zone_activation_options(s,p,c(id),"hand")

func _pick(choices: Dictionary,word: String = "") -> Dictionary:
	for title: String in choices:
		if word.is_empty() or word in title: return PrintDuel.resolve(choices[title])
	push_error("找不到 %s 可选项 %s" % [word,choices.keys()])
	failed += 1
	return {}

func _birds(p: int) -> void:
	var s := state(p)
	var bird := unit(s,p,"M1-18")
	unit(s,p,"M1-63",1)
	var other := unit(s,p,"M1-65",0,DEF)
	var card := c("KS-109")
	s.boards[p].deploy_formation(card)
	check(p,"两鸟只满足新印",not Formation.active(s,p) and Formation.eligible(s,p,c("M7-89")) and Formation.eligible(s,p,c("GT-171")),[])
	unit(s,p,"M1-18",2)
	var menu := Formation.activation_options(s,p,card)
	assert(menu.size() == 1 and s.queue_chain_effect(p,card,"formation",menu.keys()[0],menu.values()[0]))
	check(p,"先起动，后生效",not bird.immune_to_opponent_effects(),[])
	settle(s)
	check(p,"鸟免疫，非鸟不免疫且同阵型不能再起动",bird.immune_to_opponent_effects() and not other.immune_to_opponent_effects() and Formation.activation_options(s,p,card).is_empty(),[])
	TurnSteps.end_turn(s)
	check(p,"鸟免疫回合末解除",not bird.immune_to_opponent_effects(),[])

func _gale(p: int) -> void:
	for id: String in ["WD-98","ST1-60"]:
		var s := state(p)
		var heavy := unit(s,p,"M1-16")
		unit(s,p,"M1-17",1)
		var light := unit(s,p,"M1-19",2)
		var other := unit(s,p,"M1-65",0,DEF)
		s.boards[p].deploy_formation(c(id))
		check(p,id+" 水族才得到突袭",Piercing.has_piercing(s,light) and not Piercing.has_piercing(s,other),[])
		s.leave_field(heavy,s.hand[p])
		check(p,id+" 两个四费水战魂缺一自动失效",not Piercing.has_piercing(s,light),[])

func _princess(p: int) -> void:
	var s := state(p)
	var fire := unit(s,1-p,"M1-04")
	s.hand[p] = [c("SF-02")]
	var options := _rule(s,p,"SF-02")
	assert(not options.is_empty() and EffectChain.is_immediate_rule(options.values()[0]))
	s.leave_field(fire,s.hand[1-p])
	_pick(options)
	check(p,"荧失去火战魂条件时旧选择失效",c("SF-02") in s.hand[p] and s.boards[p].face_up_units().is_empty(),[])
	unit(s,1-p,"M1-04")
	_pick(_rule(s,p,"SF-02"),"防守区3")
	check(p,"荧规则放置不占通常使用次数",s.hand[p].is_empty() and s.boards[p].defense_slots[2].card_data == c("SF-02") and not s.effect_chain.is_open and s.has_priority(p),[])

func _exchange(p: int) -> void:
	var s := state(p)
	s.hand[p] = [c("FH-19")]
	s.add_stone(p,c("FH-19"))
	check(p,"胡喜媚不能替换同名",_rule(s,p,"FH-19").is_empty(),[])
	s.add_stone(p,c("G1-24"))
	var i := s.stones[p].size()-1
	var serial := s.stone_id(p,i)
	_pick(_rule(s,p,"FH-19"))
	check(p,"胡喜媚换石保留序号",s.stone_id(p,i) == serial and s.stones[p][i] == c("FH-19") and s.hand[p] == [c("G1-24")],s.stones[p].size())
	var battle := state(p)
	var fox := unit(battle,p,"FH-19")
	var human := unit(battle,1-p,"M1-65")
	var before := human.max_dp
	preload("res://core/EarlyCombat.gd").begin(battle,fox,human)
	check(p,"人类战魂与胡喜媚交战防御减二",human.max_dp == before-2,human.max_dp)
	TurnSteps.end_turn(battle)
	check(p,"回合末恢复防御",human.max_dp == before,human.max_dp)

func _scorpion(p: int) -> void:
	var s := state(p)
	s.hand[p] = [c("M8-50"),c("M8-11")]
	var slots := _pick(_rule(s,p,"M8-50"))
	check(p,"先选变形师，未选战位不移出",not slots.is_empty() and s.hand[p].size() == 2 and s.removed[p].is_empty(),[])
	s.hand[p].pop_back()
	_pick(slots)
	check(p,"安帕罗失去材料不抽不放",s.deck[p].size() == 10 and s.hand[p] == [c("M8-50")],[])
	s.hand[p].append(c("M8-11"))
	_pick(_pick(_rule(s,p,"M8-50")),"攻击区2")
	check(p,"安帕罗移出、抽一并放置",s.removed[p] == [c("M8-11")] and s.deck[p].size() == 9 and s.hand[p] == [c("M1-04")] and s.boards[p].attack_slots[1].card_data == c("M8-50"),[])

func _dream(p: int) -> void:
	var s := state(p)
	var q := 1-p
	s.hand[p] = [c("MR-51")]
	s.hand[q] = [c("M1-07"),c("M1-65")]
	unit(s,p,"M1-96")
	_pick(_pick(_rule(s,p,"MR-51")),"攻击区1")
	check(p,"梦幻公主破坏恶梦骑士，原位进场",s.removed[p].has(c("M1-96")) and s.boards[p].attack_slots[0].card_data == c("MR-51"),[])
	check(p,"仅减梦牌无属性费用",s.hand_total(p,c("M1-96")) == 3 and s.hand_total(p,c("M1-07")) == 4,[])
	var foe := unit(s,q,"M1-65")
	var second := unit(s,q,"M1-65",1)
	s.leave_field(foe,s.graveyard[q])
	s.leave_field(second,s.graveyard[q])
	assert(s.pending_leave_triggers.size() == 1 and s.pending_leave_triggers[0].owner_id == q)
	assert(s.pending_leave_triggers[0].get("effect_controller",-1) == p)
	var discard := PrintDuel.leave_trigger_options(s)
	_pick(discard,"爆锤力士")
	check(p,"仅下一次离场，由对手选弃",s.pending_leave_triggers.is_empty() and s.hand[q] == [c("M1-65")],discard.keys())
	var change := state(p)
	unit(change,p,"PN-04")
	change.hand[p] = [c("MR-51")]
	check(p,"艾伦变幻",not Shift.choices(change,p,c("MR-51")).is_empty(),[])

func _banner(p: int) -> void:
	var s := state(p)
	var banner := c("MR-98")
	var fairy := c("G1-24")
	s.deck[p] = [c("M1-04"),fairy,fairy]
	s.hand[p] = [c("M1-65")]
	assert(s.boards[p].add_magic(banner))
	var runtime := PrintDuel.EffectRuntime
	check(p,"招妖幡仅有一手牌不能起动",runtime.magic_activation_options(s,p,0,banner).is_empty(),[])
	s.hand[p].append(c("M1-07"))
	var menu: Dictionary = runtime.magic_activation_options(s,p,0,banner)
	assert(menu.size() == 1 and s.queue_chain_effect(p,banner,"magic",menu.keys()[0],menu.values()[0],false,null,0))
	check(p,"招妖幡尚未结算不丢牌",s.hand[p].size() == 2,[])
	settle(s)
	var units := s.boards[p].face_up_units()
	check(p,"两张同号妖精各占一格",s.hand[p].is_empty() and s.graveyard[p].size() == 2 and s.deck[p] == [c("M1-04")] and units.size() == 2 and units[0].card_data == fairy and units[1].card_data == fairy,units.size())
	check(p,"招妖幡持续且本回合限一次",s.boards[p].magic_slots[0] == banner and runtime.magic_activation_options(s,p,0,banner).is_empty(),[])

func _hero(p: int) -> void:
	var s := state(p)
	var home := c("GT-127")
	assert(s.boards[p].add_magic(home))
	var hero := unit(s,p,"M1-58")
	var target := unit(s,1-p,"M1-65")
	s.leave_field(hero,s.hand[p])
	check(p,"英灵回手不触发梦中故乡",s.pending_leave_triggers.is_empty(),[])
	hero = unit(s,p,"M1-58")
	s.leave_field(hero,s.graveyard[p])
	var menu := PrintDuel.leave_trigger_options(s)
	_pick(menu,"移回手牌")
	check(p,"英灵实入墓才让对方战魂回手",target.card_data in s.hand[1-p] and home in s.boards[p].magic_slots,menu.keys())

func _spells(p: int) -> void:
	var s := state(p)
	var q := 1-p
	s.hand[p] = [c("WD-80")]
	assert(s.boards[q].add_magic(c("M1-140")))
	assert(queue(s,p,"WD-80",play(s,p,"WD-80")))
	s.boards[q].remove_magic(0)
	assert(s.boards[q].add_magic(c("M1-140")))
	settle(s)
	check(p,"爆风弹不能移走同格新放置的同名牌",s.boards[q].magic_slots[0] == c("M1-140") and s.deck[q].size() == 10,[])
	var water := state(p)
	var ally := unit(water,p,"M1-28")
	unit(water,q,"M1-21")
	water.hand[p] = [c("S9-37")]
	var menu := play(water,p,"S9-37")
	assert(menu.size() == 1 and queue(water,p,"S9-37",menu))
	settle(water)
	check(p,"己方水载具伤害不能被防止",ally.temporary_unpreventable,menu.keys())
	TurnSteps.end_turn(water)
	check(p,"不能防止到回合末终止",not ally.temporary_unpreventable,[])

func _pumpkin(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"SP-71")
	s.graveyard[1-p] = [c("M1-04")]
	var choices := PrintDuel.entry_options(s,u)
	_pick(choices,"不发动")
	check(p,"美美可不发动，墓地不变",s.graveyard[1-p].size() == 1 and s.removed[1-p].is_empty(),[])
	_pick(PrintDuel.entry_options(s,u),"移出对方")
	check(p,"美美进战区可移出对方墓地一张牌",s.graveyard[1-p].is_empty() and s.removed[1-p] == [c("M1-04")],[])
