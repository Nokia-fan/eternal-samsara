extends "res://tools/audit_then_journey.gd"

## P2 第二批。用实际菜单结界，核对宿主、区域移动和「然后」的前后两段。
func run() -> void:
	CardDatabase.initialize()
	seed(82608)
	for p in 2:
		for id: String in ["P2-86","P2-87"]:
			for mode: String in ["同一宿主","两个宿主","三枚","一枚","零枚","对方两枚"]:
				counters_case(p,id,mode)
		for mode: String in ["自身","另一张","两件魔法"]:
			trident(p,mode)
		for mode: String in ["我方","对方","防转攻"]:
			ring(p,mode)
		for mode: String in ["对方玩家","我方玩家","对方战魂","我方战魂"]:
			brick(p,mode)
		for mode: String in ["三费","六费","放弃","攻击玩家"]:
			spear(p,mode)
		for mode: String in ["场上","墓地","场上放弃","墓地放弃","场上无李靖","墓地无李靖"]:
			tower(p,mode)
		for mode: String in ["三费","五费","六费","无白骨精","无石","混合"]:
			bread(p,mode)
		for mode: String in ["兽人","五百年前","超费","异特征","空手","缺火","放弃"]:
			monkeys(p,mode)
		for mode: String in ["墓地","场上","无战魂","缺地"]:
			wind(p,mode)
		for mode: String in ["正常","水不足","光不足"]:
			shield(p,mode)
		for mode: String in ["响应起动","空连锁","普通战魂进场"]:
			ape(p,mode)
		for mode: String in ["五费","六费","四费","放弃","缺暗","缺光"]:
			wolf(p,mode)
	print("THEN RELICS ",checked," 差异 ",failed)
	quit(2 if checked != 122 else (1 if failed else 0))

func attached(s: GameState,p: int,id: String,host: UnitInstance) -> bool:
	var b := s.boards[p]
	var index := b.magic_slots.find(c(id))
	if index >= 0 and b.shield_targets.get(index) == host: return true
	for e: Dictionary in host.attached_enchantments:
		if e.card == c(id) and e.owner_id == p: return true
	return false

func equip(d: Duel,p: int,id: String,host: UnitInstance) -> bool:
	var title := host.card_data.card_name
	if not pick(d,"play",id,title) and not pick(d,"play",id): return false
	return drain(d,[title]) and attached(d.s,p,id,host) and c(id) not in d.s.hand[p]

func invoke(d: Duel,id: String,host: UnitInstance,word: String = "") -> bool:
	if not word.is_empty() and pick(d,"skill",id,word): return true
	return pick(d,"skill",id) or pick(d,"skill",host.card_data.id,c(id).card_name)

func counters_case(p: int,id: String,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var holder := unit(s,p,"P2-23")
	var ally := unit(s,p,"P2-05",1)
	var foe := unit(s,1-p,"P2-24")
	var furnace := id == "P2-86"
	if furnace: assert(s.boards[p].place_magic(c(id),0))
	else: s.graveyard[p] = [c(id)]
	var n: int = {"同一宿主":2,"两个宿主":1,"三枚":3,"一枚":1}.get(mode,0)
	if n > 0: holder.adjust_counters(0,4,n)
	if mode == "两个宿主": ally.adjust_counters(0,4)
	if mode == "对方两枚": foe.adjust_counters(0,4,2)
	d.advance()
	var before := holder.counter_list().size()+ally.counter_list().size()
	assert(before == n+(1 if mode == "两个宿主" else 0))
	var hp := foe.current_dp
	var other := foe.counter_list().size()
	var fired := pick(d,"skill",id)
	var settled := drain(d,["蟹将","虾兵","独角"])
	var left := holder.counter_list().size()+ally.counter_list().size()
	var active := before >= 2
	var ok := settled and left == before-(2 if active else 0) and other == foe.counter_list().size()
	ok = ok and locate(s,1-p,"P2-24") == foe and hp-foe.current_dp == (5 if active and furnace else 0)
	if furnace: ok = ok and c(id) in s.boards[p].magic_slots
	else: ok = ok and (c(id) in s.hand[p]) == active and (c(id) in s.graveyard[p]) != active
	if active: ok = ok and fired
	check(p,id+" "+mode,ok,[fired,settled,before,left,hp,foe.current_dp,c("P2-24") in s.removed[1-p],c(id) in s.hand[p]])
	d.dispose()

func trident(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var hero := unit(s,p,"P2-40")
	var ally := unit(s,p,"P2-49",1)
	var host := ally if mode == "另一张" else hero
	s.hand[p] = [c("P2-82")]
	if mode == "两件魔法": s.hand[p].append(c("P2-91"))
	d.advance()
	var cast := equip(d,p,"P2-82",host)
	if mode == "两件魔法": cast = cast and equip(d,p,"P2-91",host)
	var ap := hero.current_ap
	var dp := hero.current_dp
	var other := ally.current_ap
	var fired := cast and invoke(d,"P2-82",host)
	var settled := drain(d,["杨戬"])
	var ok := fired and settled and locate(s,p,"P2-40") == hero and locate(s,p,"P2-49") == ally
	ok = ok and c("P2-82") in s.removed[p] and not attached(s,p,"P2-82",host) and (c("P2-91") in s.removed[p]) == (mode == "两件魔法")
	ok = ok and hero.current_ap == ap+3 and hero.current_dp == dp+3 and ally.current_ap == other
	check(p,"P2-82 "+mode,ok,[cast,fired,settled,names(s.removed[p]),hero.current_ap-ap,ally.current_ap-other])
	d.dispose()

func ring(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var host := unit(s,p,"P2-23")
	var side := p if mode == "我方" else 1-p
	var initial := DEF if mode == "防转攻" else ATK
	var target := unit(s,side,"P2-24",1,initial)
	s.hand[p] = [c("P2-91")]
	if side != p: s.hand[p].append(c("QX-81"))
	d.advance()
	var cast := equip(d,p,"P2-91",host)
	var fired := cast and invoke(d,"P2-91",host,"蟹将")
	var menu := []
	var settled := finish_steps(d,["蟹将","攻击区" if initial == DEF else "防守区"],menu)
	var moved := target.current_zone != initial and locate(s,side,"P2-24") == target
	var blocked := target.blocks_effect_move()
	var again := false
	if moved and side != p:
		var destination := target.current_zone
		var second := pick(d,"play","QX-81","蟹将") or pick(d,"play","QX-81")
		if second: settled = settled and drain(d,["蟹将"])
		again = target.current_zone != destination
	var ok := fired and settled and moved and blocked and not again and not host.blocks_effect_move()
	check(p,"P2-91 "+mode,ok,[cast,fired,settled,moved,blocked,again,host.current_zone,menu.slice(0,2)])
	d.dispose()

func brick(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var host := unit(s,p,"P2-23")
	var enemy := unit(s,1-p,"P2-24")
	s.hand[p] = [c("P2-93")]
	d.advance()
	var cast := equip(d,p,"P2-93",host)
	var title: String = {"对方战魂":"蟹将","我方战魂":"虾兵"}.get(mode,mode)
	var fired := cast and invoke(d,"P2-93",host,title)
	var settled := drain(d,[title])
	var observed := [30-s.player_hp[1-p],30-s.player_hp[p],6-enemy.current_dp,3-host.current_dp]
	var expected := [0,0,0,0]
	expected[["对方玩家","我方玩家","对方战魂","我方战魂"].find(mode)] = 2
	var ok := fired and settled and c("P2-93") in s.removed[p] and not attached(s,p,"P2-93",host) and observed == expected
	check(p,"P2-93 "+mode,ok,[cast,fired,settled,c("P2-93") in s.removed[p],observed])
	d.dispose()

func spear(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var host := unit(s,p,"P2-23")
	host.adjust_counters(0,4)
	var direct := mode == "攻击玩家"
	if not direct: unit(s,1-p,"P2-24")
	var top := c("P2-24" if mode == "六费" else "P2-05")
	s.deck[p] = [top,c("P2-76")]
	s.hand[p] = [c("P2-90")]
	d.advance()
	var cast := equip(d,p,"P2-90",host)
	var fired := cast and pick(d,"attack","P2-23","攻击对方玩家" if direct else "蟹将")
	var menu := []
	var active := mode in ["三费","六费"]
	var settled := finish_steps(d,["破坏","发动"] if active else ["不发动","放弃"],menu)
	var ok := fired and settled and (top in s.graveyard[p]) == active and s.deck[p].size() == (1 if active else 2)
	ok = ok and (c("P2-24") in s.graveyard[1-p]) == active and 30-s.player_hp[1-p] == (top.total_cost if active else (3 if direct else 0))
	if mode == "放弃": ok = ok and not menu.is_empty()
	var enemy := locate(s,1-p,"P2-24")
	check(p,"P2-90 "+mode,ok,[cast,fired,settled,enemy.current_dp if enemy else -1,top in s.graveyard[p],30-s.player_hp[1-p],menu.slice(0,2)])
	d.dispose()

func tower(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var host := unit(s,1-p,"P2-24")
	var field := mode.begins_with("场上")
	var valid := not mode.ends_with("无李靖")
	var active := valid and not mode.ends_with("放弃")
	if valid: s.graveyard[p] = [c("P2-49")]
	if field: s.hand[p] = [c("P2-88")]
	else: s.graveyard[p].append(c("P2-88"))
	d.advance()
	var cast := not field or equip(d,p,"P2-88",host)
	var turn := s.current_turn
	var fired := cast and pick(d,"end")
	var menu := []
	var settled := finish_steps(d,["李靖","宝塔"] if active else ["不发动","放弃"],menu)
	var ok := fired and settled and s.current_turn > turn and (c("P2-49") in s.hand[p]) == active and (c("P2-88") in s.hand[p]) == active
	ok = ok and (c("P2-49") in s.graveyard[p]) == (valid and not active) and attached(s,p,"P2-88",host) == (field and not active)
	ok = ok and (c("P2-88") in s.graveyard[p]) == (not field and not active)
	if valid and not active: ok = ok and not menu.is_empty()
	check(p,"P2-88 "+mode,ok,[cast,fired,settled,s.current_turn-turn,c("P2-49") in s.hand[p],c("P2-88") in s.hand[p],menu.slice(0,2)])
	d.dispose()

func bread(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	var q := 1-p
	if mode != "无白骨精": unit(s,p,"P2-56")
	mana(s,q,[])
	var mat := c("P2-24" if mode == "六费" else ("P2-25" if mode in ["五费","混合"] else "P2-05"))
	if mode == "混合": s.add_stone(q,c("P2-24"))
	if mode != "无石": s.add_stone(q,mat)
	var old := s.stones[q].duplicate()
	var own := s.stones[p].duplicate()
	s.hand[p] = [c("P2-97")]
	d.advance()
	var fired := pick(d,"play","P2-97")
	var settled := drain(d,[mat.card_name])
	var active := mode in ["三费","五费","混合"]
	if active:
		old.erase(mat)
		old.append(c("P2-97"))
	var ok := settled and old == s.stones[q] and s.stones[p] == own and (mat in s.removed[q]) == active
	if active: ok = ok and fired and c("P2-97") not in s.removed[p]
	if mode == "无白骨精": ok = ok and not fired
	check(p,"P2-97 "+mode,ok,[fired,settled,mat in s.removed[q],c("P2-97") in s.stones[q],c("P2-97") in s.removed[p],own.size()-s.stones[p].size()])
	d.dispose()

func monkeys(p: int,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	mana(s,p,["MS-FIRE","MS-FIRE","MS-WATER" if mode == "缺火" else "MS-FIRE"])
	var victim := unit(s,p,"P2-04",0,DEF)
	unit(s,q,"P2-24")
	var mat: String = {"五百年前":"P2-05","超费":"P2-01","异特征":"P2-23"}.get(mode,"P2-04")
	if mode != "空手": s.hand[p] = [c(mat)]
	var old := s.hand[p].duplicate()
	s.deck[p] = [c("P2-76"),c("P2-77")]
	d.advance()
	var fired := pick(d,"attack","P2-24","萌猴")
	var menu := []
	var settled := finish_steps(d,["不发动","放弃"] if mode == "放弃" else ["放置","手牌","攻击区"],menu)
	var active := mode in ["兽人","五百年前"]
	var placed := locate(s,p,mat)
	var ok := fired and settled and c("P2-04") in s.graveyard[p] and placed != victim
	ok = ok and (placed != null) == active and s.hand[p] == ([c("P2-76")] if active else old) and s.deck[p].size() == (1 if active else 2)
	check(p,"P2-04 "+mode,ok,[fired,settled,c("P2-04") in s.graveyard[p],placed != null,s.hand[p].size(),s.deck[p].size(),menu.slice(0,2)])
	d.dispose()

func wind(p: int,mode: String) -> void:
	var d := duel(p)
	var s := d.s
	if mode == "缺地": mana(s,p,["MS-EARTH","MS-WATER","MS-FIRE","MS-WIND"])
	var hero := unit(s,p,"P2-39")
	if mode == "场上": unit(s,p,"P2-23",1)
	else: s.graveyard[p] = [c("P2-23")]
	var enemy := unit(s,1-p,"M1-03")
	var top := c("P2-77" if mode == "无战魂" else "P2-05")
	for side in 2: s.deck[side] = [top,c("P2-76"),c("P2-04")]
	var before := s.stones[p].size()
	d.advance()
	var fired := pick(d,"skill","P2-39","虾兵")
	var menu := []
	var settled := finish_steps(d,["虾兵","己方卡组","我方卡组","热盾守卫"],menu)
	var active := mode != "缺地"
	var returned := c("P2-23") in s.deck[p] and c("P2-23") not in s.graveyard[p] and locate(s,p,"P2-23") == null
	var discarded := 0
	for side in 2:
		if top in s.graveyard[side] and c("P2-76") in s.graveyard[side]: discarded += 1
	var ok := settled and returned == active and discarded == (1 if active else 0) and before == s.stones[p].size()
	ok = ok and enemy.effects_suppressed_this_turn == (active and mode != "无战魂") and locate(s,p,"P2-39") == hero
	check(p,"P2-39 "+mode,ok,[fired,settled,returned,discarded,s.stones[p].size()-before,enemy.effects_suppressed_this_turn,menu.slice(0,2)])
	d.dispose()

func shield(p: int,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	mana(s,p,["MS-LIGHT","MS-WATER","MS-FIRE" if mode == "水不足" else "MS-WATER","MS-FIRE" if mode == "光不足" else "MS-LIGHT"])
	# 保留一张瞬间牌，确保攻击宣言后的响应窗口可以操作。
	s.hand[p] = [c("P2-54"),c("M1-04")]
	unit(s,q,"M1-04")
	unit(s,q,"M1-04",1)
	d.advance()
	var first := pick(d,"attack","M1-04","对方玩家")
	var offered := false
	var used := false
	for i in 24:
		if finished(d): break
		if d.actor == p and not used:
			offered = true
			used = pick(d,"skill","P2-54")
			if used: continue
		if not proceed(d,["防止"]): break
	var hp := s.player_hp[p]
	var second := pick(d,"attack","M1-04","对方玩家") and drain(d)
	var active := mode == "正常"
	var ok := first and offered and second and used == active and (c("P2-54") in s.graveyard[p]) == active
	ok = ok and hp == (30 if active else 27) and s.player_hp[p] == (30 if active else 24)
	check(p,"P2-54 "+mode,ok,[first,offered,used,second,hp,s.player_hp[p]])
	d.dispose()

func ape(p: int,mode: String) -> void:
	var q := 1-p
	var active := mode == "响应起动"
	var d := duel(p if mode == "空连锁" else q)
	var s := d.s
	unit(s,p,"P2-55")
	var hero := unit(s,q,"P1-41")
	s.graveyard[q] = [c("P1-15")]
	s.hand[p] = [c("M1-04")]
	if mode == "普通战魂进场": s.hand[q] = [c("M1-04")]
	d.advance()
	var started := true
	if active: started = pick(d,"skill","P1-41")
	if mode == "普通战魂进场": started = pick(d,"play","M1-04","攻击区 2")
	var window := d.actor == p
	var fired := window and pick(d,"skill","P2-55")
	var settled := drain(d,["赵云"])
	var ok := started and window and settled and fired == active and (c("P1-41") in s.removed[q]) == active
	ok = ok and c("P1-15") in s.graveyard[q] and hero.get_max_attacks_per_turn() == 1
	if not active: ok = ok and locate(s,q,"P1-41") == hero
	check(p,"P2-55 "+mode,ok,[started,window,fired,settled,c("P1-41") in s.removed[q],c("P1-15") in s.graveyard[q]])
	d.dispose()

func wolf(p: int,mode: String) -> void:
	var q := 1-p
	var d := duel(q)
	var s := d.s
	mana(s,p,["MS-LIGHT","MS-WATER" if mode == "缺光" else "MS-LIGHT","MS-WIND" if mode == "缺暗" else "MS-DARK"])
	var id: String = {"四费":"P2-49","六费":"P2-24"}.get(mode,"P2-25")
	s.hand[p] = [c("P2-65")]
	s.hand[q] = [c(id),c("P2-23"),c("P2-04")]
	d.advance()
	var fired := pick(d,"play",id,"攻击区 1")
	var menu := []
	var used := false
	for i in 28:
		if finished(d): break
		for a: Dictionary in d.actions:
			if a.kind == "choose": menu.append(a.text)
		if d.actor == p and locate(s,q,id) != null and not used and mode != "放弃":
			used = pick(d,"skill","P2-65")
			if used: continue
		if not proceed(d,["不发动","放弃"] if mode == "放弃" else ["九空","舍弃","两张"]): break
	var active := mode in ["五费","六费"]
	var ok := fired and finished(d) and locate(s,q,id) != null and (c("P2-65") in s.graveyard[p]) == active
	ok = ok and s.hand[q].size() == (0 if active else 2) and s.graveyard[q].size() == (2 if active else 0)
	if mode == "放弃": ok = ok and not menu.is_empty()
	check(p,"P2-65 "+mode,ok,[fired,finished(d),locate(s,q,id) != null,used,c("P2-65") in s.graveyard[p],s.hand[q].size(),menu.slice(0,2)])
	d.dispose()
