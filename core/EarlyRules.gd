extends RefCounted
## G1 和三副初期套牌共用的对象、起动、区域动作。对场上实例操作，绝不改印刷资源。
const Magic := preload("res://core/FieldMagic.gd")
const Cost := preload("res://core/HandCost.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Members := preload("res://core/M1Units.gd")
const Rule := preload("res://core/StoneRules.gd")

static func handles(c: CardData) -> bool:
	return c and c.series_code in ["G1","S1","S2","S3"] and not c.id.begins_with("EL-")

## 面向操作的提示，避免将有独立进场、起动或手牌效果的印号误写成仅构筑。
const HELP := {
	"S1-01":"变幻鹰 · 仅变幻进场放置 +1/+1 指示物",
	"S1-02":"变幻鹰 · 使用进场可将战魂或魔法回手",
	"S1-03":"起动获得飞翔 · 鸟战魂受特殊伤害减一",
	"S1-04":"提升鸟战魂攻击力 · 破坏时抽牌",
	"S1-05":"检视顶五张 · 选一至两张鸟战魂",
	"S1-06":"我方摸卡阶段响应 · 所有战魂回手",
	"S2-01":"战斗时强化 · 对方效果不能移动",
	"S2-02":"不占战魂使用次数 · 使用进场抽一",
	"S2-03":"检视顶五张 · 选一至两张岩石战魂",
	"S2-04":"破坏己方岩石 · 对方所有战魂受伤",
	"S2-05":"防守区岩石可攻击 · 起动破坏自身抽牌",
	"S2-06":"进场可选择场上的灵魂武装",
	"S3-01":"对玩家造成战伤后可将最低费用战魂置底 · 压制场上魔法",
	"S3-02":"魔法结算后强化 · 被破坏时放置座天使",
	"S3-03":"四费以上魔法结算后可从手牌放置 · 对方魔法结算后降攻",
	"S3-04":"积累灵能 · 移除三个检视顶七张",
	"S3-05":"提高魔法费用 · 己方两位座天使可抵消",
	"S3-06":"搭载圣灵 · 保护组群或放置乘员",
	"G1-08":"结算时从手牌选择四费以下战魂与空战位",
	"G1-22":"点击手牌详情 · 选择天行者并舍弃此卡",
	"G1-23":"在手牌详情选择起动效果",
	"G1-54":"响应四费以下的战魂使用",
	"G1-58":"进场可从墓地结界愤怒的爪痕",
	"G1-70":"场上有龙时可从手牌放置 · 起动禁止对方使用手牌",
	"G1-79":"结界后点击宿主起动 · 击破战魂抽牌",
	"G1-83":"起动获得王的效果 · 回合末回手",
}

static func active(s: GameState,u: UnitInstance) -> bool:
	return u and not u.face_down and not u.is_destroyed() and u in Members.all_units(s.boards[u.owner_id])

static func magic_active(s: GameState,c: CardData) -> bool:
	return c and (c.id in ["S3-04","S3-05"] or not Cost.muted(s)) \
		and not preload("res://core/JourneyCharacters.gd").all_copies_muted(s,c)

static func shielded(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return p != u.owner_id and Magic.is_spell(c) and s.boards[u.owner_id].immune_to_opponent_magic_effects(u,c)

static func target(s: GameState,p: int,c: CardData,u: UnitInstance,move: bool = false,spirit: bool = true) -> bool:
	if not active(s,u) or (spirit and u.card_data.card_type != SPIRIT): return false
	if not u.allows_effect(p,c) or shielded(s,p,c,u): return false
	if p != u.owner_id and c.card_type == SPIRIT and u.immune_to_opponent_battle_spirit_effects(): return false
	if move and (s.blocks_effect_move(u,p,c) or (Magic.is_spell(c) and u.card_data.immune_to_magic_move and not u.effects_suppressed_this_turn)): return false
	return true

static func label(p: int,u: UnitInstance) -> String:
	return Members.label(p,u).replace("敌方","对方")

static func place_label(z: Enums.ZoneType,i: int) -> String:
	return "%s区%d" % ["攻击" if z == ATK else "防守",i+1]

static func skip() -> Dictionary:
	return {}

static func optional(out: Dictionary, verb: String = "跳过") -> Dictionary:
	if not out.is_empty(): out["不发动 · "+verb] = skip
	return out

static func instant(action: Callable) -> Callable:
	return Rule.Command.new(action).as_callable()

static func count(s: GameState,p: int,color: int,number: int,total: int) -> bool:
	return GameState.Packs.M23.meets(s,p,{color:number,Enums.Element.NEUTRAL:maxi(0,total-number)})

static func draw(s: GameState,p: int,n: int = 1) -> void:
	s.draw_batch(p,n)

static func buff(s: GameState,u: UnitInstance,ap: int,dp: int,temporary: bool = true) -> void:
	if not active(s,u) or not u.can_receive_stat_modifiers(): return
	if temporary:
		u.temporary_ap_bonus += ap
		u.temporary_dp_bonus += dp
	u.current_ap += ap
	u.max_dp += dp
	u.current_dp += dp
	if u.is_destroyed(): s.leave_field(u,s.graveyard[u.owner_id])

static func field_units(s: GameState,p: int,c: CardData,sides: Array,move: bool = false) -> Array[UnitInstance]:
	var list: Array[UnitInstance] = []
	for owner: int in sides:
		for u: UnitInstance in Members.all_units(s.boards[owner]):
			# 802.6–7。乘员可被指定离场，不能单独作战区移动。
			if c.id in ["G1-20","G1-28","G1-36"] and u not in s.boards[owner].face_up_units(): continue
			if target(s,p,c,u,move): list.append(u)
	return list

static func place(s: GameState,p: int,c: CardData,source: Array,z: Enums.ZoneType,i: int) -> UnitInstance:
	if not preload("res://core/G2Zones.gd").can_place(s,p,c,source): return null
	if not c or s.is_game_over or c not in source or not s.boards[p].allows_unit(c) or not s.boards[p].is_slot_empty(z,i): return null
	var u := UnitInstance.new(c,p,i,z)
	if not s.boards[p].place_unit(u,z,i): return null
	source.erase(c)
	var from_grave := is_same(source,s.graveyard[p]) or is_same(source,s.graveyard[1-p])
	PrintDuel.queue_placement_entry(s,u,from_grave and GameState.Packs.M23.grave_muted(s))
	return u

static func _valid_source(s: GameState,p: int,c: CardData,u: UnitInstance,item: Dictionary) -> bool:
	if u and (not active(s,u) or u.effects_suppressed_this_turn): return false
	if not item.is_empty() and (not Magic.present(s,p,item) or not magic_active(s,c)): return false
	match c.id:
		"G1-69": return s.active_player_id == p and not s.hand[1-p].is_empty()
		"G1-70": return count(s,p,Enums.Element.DARK,3,6)
	return true

static func activated(s: GameState,p: int,c: CardData,u: UnitInstance,item: Dictionary,options: Dictionary,part: String = "",limit: int = 1) -> Dictionary:
	var source := ""
	if u: source = str(u.get_instance_id())
	elif item.get("zone") == "enchant": source = "e%d" % int(item.attachment.serial)
	else: source = "m%d.%d.%d" % [p,item.index,item.generation]
	var key := "early:%s:%s:%s" % [source,c.id,part]
	var pay := s.leave_field.bind(u,s.graveyard[p],u,false,true) if c.id == "G1-69" else Callable()
	return preload("res://core/ActivatedEffect.gd").wrap(s,p,key,options,limit,_valid_source.bind(s,p,c,u,item),pay,u)

static func spell(s: GameState,p: int,c: CardData) -> bool:
	if not PrintDuel.Spells.legal(s,p,c): return false
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return false
	s.consume_play_source(p,c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	s.send_spell_to_grave(p,c)
	return true

static func move(s: GameState,p: int,c: CardData,old: UnitInstance,destination: Array,top: bool = false) -> void:
	var u := old.current_target()
	if target(s,p,c,u,true): Members.leave(s,u,destination,null,false,top,p)

static func damage(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null,unstoppable: bool = false) -> void:
	if not active(s,u): return
	var result := DamageResolver.hit(s,u,amount,source,false,true,unstoppable)
	if DamageResolver.apply_hit(s,u,result,source):
		Members.leave(s,u,s.graveyard[u.owner_id],source,true)
