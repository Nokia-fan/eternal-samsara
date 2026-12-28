extends RefCounted
## 209.3、303.2。玩家选完公开对象才可入链。结算仍以真正的来源卡复核对象。
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const Bind := preload("res://core/M23Binding.gd")
const Act := preload("res://core/ActivatedEffect.gd")

static func abilities(s: GameState,host: UnitInstance) -> Dictionary:
	var options := {}
	for u: UnitInstance in A.Members.instances(host):
		if not A.active(s,u): continue
		var own := _unit(s,u)
		if u == host:
			options.merge(own)
			continue
		var label := "乘员%d · %s · "%[host.mounted_units.find_key(u)+1,u.card_data.card_name]
		for title: String in own: options[label+title] = own[title]
	return options

static func _unit(s: GameState,u: UnitInstance) -> Dictionary:
	var out := _definition(s,u,R.sid(u.card_data))
	if u.has_skill("M3-74"): out.merge(soul_enchant(s,u))
	for model: CardData in u.acquired_effects:
		var extra := {}
		var key := R.effect_key(model)
		if R.handles(model): extra = _definition(s,u,key)
		elif key.begins_with("M1-"):
			extra = A.Members.ability_for(s,u,u,key)
		elif model.id.begins_with("G1-") or model.id in ["S1-03","S2-01","S2-02","S3-01","S3-02","S3-03"]:
			extra = preload("res://core/EarlyActions.gd").unit(s,u,model)
		for title: String in extra:
			var action: Callable = extra[title]
			var act := action.get_object() as Act
			if act: act.unit_source = u
			out["获得 · %s · %s"%[model.card_name,title]] = action
	return out

static func _definition(s: GameState,u: UnitInstance,key: String) -> Dictionary:
	var tactics := preload("res://core/M23Tactics.gd").abilities(s,u,key)
	if not tactics.is_empty(): return tactics
	var direct := preload("res://core/M23Strikes.gd").abilities(s,u,key)
	if not direct.is_empty(): return direct
	match key:
		"M2-71","M3-03","M3-67": return preload("res://core/M23Copy.gd").choices(s,u,key)
		"M2-34": return activate(s,u,"moth",preload("res://core/M23Delay.gd").moth(s,u))
		"M3-20": return activate(s,u,"chiron",preload("res://core/M23Removal.gd").chiron(s,u))
		"M3-21": return activate(s,u,"mermaid",preload("res://core/M23Inspect.gd").mermaid(s,u))
		"M3-41": return activate(s,u,"wang",preload("res://core/M23Protection.gd").kung_fu(s,u))
		"M2-21": return activate(s,u,"armor",Bind.equip_options(s,u,false))
	return {}

static func activate(s: GameState,u: UnitInstance,ability: String,options: Dictionary,limit: int = 1) -> Dictionary:
	var key := "m23:%s:%d"%[ability,u.get_instance_id()]
	return Act.wrap(s,u.owner_id,key,options,limit,A.active.bind(s,u),Callable(),u)

## 复制效果仍以复制者为来源。使用次数由每张来源实例独立记录。
static func soul_enchant(s: GameState,u: UnitInstance) -> Dictionary:
	if not u or not u.has_skill("M3-74"): return {}
	return activate(s,u,"soul",Bind.equip_options(s,u,true),3)
