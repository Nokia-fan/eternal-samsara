extends RefCounted

## 两套初版与实物复刻的效果索引。仅派发核过的编号，属性、费用、特征仍读对应卡面。
## 同名异效的 G2-53 排除。G2-160、218 的触发门槛和目标范围在各自效果内分版。
const WATER := Enums.Element.WATER
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ENCHANTS := [
	"G2-172","G2-182","G2-183",
	"M2-76","M2-81","M2-83","M2-93","M2-94","M2-95","M2-100","M2-103",
	"M3-76","M3-81","M3-95","M3-100","M3-103","M3-104","M3-116","M4-95","M8-95"
]
const G2 := {
	"S8-82":"M2-86", "S11-A20":"M2-86",
	"G2-38":"M3-29", "G2-42":"M3-121", "G2-45":"M3-19", "G2-52":"M3-24",
	"G2-01":"M2-04", "G2-02":"M2-03", "G2-05":"M2-02", "G2-10":"M3-01", "G2-11":"M3-04",
	"G2-12":"M3-05", "G2-13":"M3-06", "G2-14":"M3-07", "G2-17":"M2-07", "G2-21":"M3-30",
	"G2-23":"M2-19", "G2-26":"M3-31", "G2-27":"M2-18", "G2-29":"M3-26", "G2-31":"M2-20",
	"G2-32":"M2-23", "G2-33":"M3-28", "G2-37":"M2-24", "G2-41":"M3-118", "G2-44":"M3-20",
	"G2-46":"M2-11", "G2-47":"M2-12", "G2-51":"M3-23", "G2-54":"M2-15", "G2-58":"M3-16",
	"G2-59":"M3-17", "G2-60":"M3-18", "G2-61":"M3-119", "G2-62":"M2-25", "G2-63":"M3-32",
	"G2-64":"M3-33", "G2-65":"M3-34", "G2-66":"M3-35", "G2-67":"M3-36", "G2-68":"M3-37",
	"G2-69":"M3-38", "G2-70":"M3-39", "G2-76":"M2-36", "G2-77":"M3-52", "G2-78":"M3-51",
	"G2-80":"M2-38", "G2-88":"M2-43", "G2-90":"M3-56", "G2-91":"M3-47", "G2-92":"M3-54",
	"G2-104":"M3-63", "G2-107":"M3-58", "G2-108":"M2-46", "G2-111":"M3-61", "G2-112":"M3-62",
	"G2-115":"M2-47", "G2-116":"M2-51", "G2-117":"M2-52", "G2-118":"M2-53", "G2-119":"M2-50",
	"G2-120":"M2-48", "G2-124":"M3-64", "G2-125":"M3-115", "G2-126":"M2-56", "G2-127":"M2-54",
	"G2-128":"M3-59", "G2-129":"M3-60", "G2-136":"M2-66", "G2-141":"M2-57", "G2-145":"M3-74",
	"G2-146":"M2-58", "G2-147":"M2-59", "G2-152":"M2-70", "G2-153":"M2-67", "G2-154":"M2-69",
	"G2-155":"M2-68", "G2-156":"M2-65", "G2-157":"M2-64", "G2-158":"M2-63", "G2-159":"M3-68",
	"G2-160":"M2-62", "G2-161":"M3-69", "G2-162":"M3-70", "G2-163":"M3-71", "G2-164":"M3-72",
	"G2-165":"M3-73", "G2-168":"M2-76", "G2-169":"M3-76", "G2-170":"M2-74", "G2-171":"M2-75",
	"G2-174":"M2-80", "G2-179":"M2-82", "G2-180":"M3-83", "G2-181":"M2-81", "G2-184":"M2-77",
	"G2-185":"M3-80", "G2-189":"M3-82", "G2-190":"M3-81", "G2-191":"M2-79", "G2-193":"M2-83",
	"G2-194":"M2-87", "G2-195":"M3-88", "G2-196":"M3-89", "G2-199":"M2-113", "G2-201":"M2-91",
	"G2-205":"M2-92", "G2-208":"M2-88", "G2-210":"M2-99", "G2-211":"M2-94", "G2-212":"M2-95",
	"G2-213":"M2-93", "G2-214":"M3-95", "G2-215":"M2-96", "G2-218":"M2-97", "G2-219":"M3-96",
	"G2-220":"M3-98", "G2-221":"M2-112", "G2-222":"M2-100", "G2-233":"M3-99", "G2-234":"M3-104",
	"G2-235":"M3-106", "G2-237":"M2-103", "G2-238":"M3-103", "G2-240":"M2-104", "G2-242":"M2-102",
	"G2-243":"M2-101", "G2-246":"M3-108", "G2-247":"M2-109", "G2-248":"M2-110", "G2-249":"M2-108",
	"G2-250":"M3-105", "G2-251":"M3-101", "G2-252":"M2-106", "G2-253":"M2-105", "G2-254":"M2-107",
	"G2-255":"M2-111", "G2-256":"M2-116", "G2-259":"M2-114", "G2-261":"M2-115",
}

static func sid(c: CardData) -> String:
	return G2.get(c.id,c.id) if c else ""

## 834.2 已核实的同效复刻只计一次。仍保留实际印号以区别触发式和自动式。
static func effect_key(c: CardData) -> String:
	return sid(c) if handles(c) else CardDatabase.canonical_id(c)

static func has_ability(u: UnitInstance,id: String) -> bool:
	return sid(u.card_data) == id or (not u.acquired_effects.is_empty() and u.has_skill(id))

static func abilities_of(u: UnitInstance) -> Array[String]:
	var ids: Array[String] = [sid(u.card_data)]
	for model: CardData in u.acquired_effects:
		var key := effect_key(model)
		if key not in ids: ids.append(key)
	return ids

static func handles(c: CardData) -> bool:
	return c and (c.id.begins_with("M2-") or c.id.begins_with("M3-") or c.id in G2)

static func is_enchant(c: CardData) -> bool:
	return sid(c) in ENCHANTS

## 802.8、804.6。结界与基础卡替换时检定，不能把「专用」特征额外算作结界条件。
## 此处也用于刚替换还未写入棋盘的单位。实际使用时另检查占位、唯一与目标在场。
static func enchant_fits(s: GameState, p: int, c: CardData, u: UnitInstance) -> bool:
	if not c or not u or not u.card_data or not u.allows_enchant(p,c): return false
	var key := sid(c)
	if p != u.owner_id:
		if key != "M3-100" or s.boards[u.owner_id].immune_to_opponent_magic_effects(u,c): return false
	var traits := u.card_data.subtypes
	if key == "M2-81":
		return u.card_data.card_type == Enums.CardType.VEHICLE and "黑潮" in traits
	if u.card_data.card_type != SPIRIT: return false
	match key:
		"G2-182": return true
		"G2-172","G2-183","M2-76","M3-76","M3-81": return "龙人" in traits or "豪杰" in traits
		"M2-83": return "战士" in traits or "飞马" in traits
		"M2-93","M2-94","M2-95","M3-95": return "神眷" in traits
		"M2-100": return "英灵" in traits or "瓦尔基莉" in traits
		"M2-103","M3-103": return "银鬃" in traits
		"M3-100": return true
		"M3-104","M3-116","M4-95","M8-95": return "逆行者" in traits
	return false

## 水莲只改变法力石产生的法力。额外自由法力保留原色，不能一张法力石同时抵两色。
static func rainbow(s: GameState, p: int) -> bool:
	if not s.print_mode or s.stones[p].is_empty(): return false
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if has_ability(u,"M3-16") and not preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
			return true
	return false

static func meets(s: GameState, p: int, cost: Dictionary) -> bool:
	var mana := s.available_mana(p)
	var span := mini(mana.size(),s.stones[p].size()) if rainbow(s,p) else 0
	var flexible := span-mana.slice(0,span).count(-1) if span else 0
	var fixed := mana.slice(span) if span else mana
	var need := 0
	var total := 0
	for color: int in cost:
		var amount := maxi(0,int(cost[color]))
		total += amount
		if color != NEUTRAL: need += maxi(0,amount-fixed.count(color))
	return total <= mana.size()-mana.count(-1) and need <= flexible

static func modify_hand_cost(s: GameState, p: int, c: CardData, cost: Dictionary) -> void:
	var board := s.boards[p]
	if "摇滚" in c.subtypes and preload("res://core/M23Formation.gd").active(s,p,"M2-114") and meets(s,p,{DARK:2}):
		cost.clear()
		return
	if c.card_type == SPIRIT and "神" in c.subtypes:
		for m: CardData in board.magic_slots:
			if sid(m) == "M3-85" and not preload("res://core/HandCost.gd").muted(s):
				if cost.has(WATER): cost[WATER] = maxi(0,int(cost[WATER])-1)
				cost[NEUTRAL] = maxi(0,int(cost[NEUTRAL])-1)
	match sid(c):
		"M3-31":
			if s.player_hp[p] <= 10: cost[NEUTRAL] = maxi(0,int(cost[NEUTRAL])-3)
		"M3-119":
			if meets(s,p,{WATER:1}): cost[NEUTRAL] = maxi(0,int(cost[NEUTRAL])-1)

## 待机跟随被移动的场上实例。602.2 普通离场即结束，804.4 替换继承。
static func on_end(s: GameState,p: int) -> void:
	preload("res://core/M23Delay.gd").at_end(s,p)
	var key := "m23_return_%d"%p
	var pending: Array = s.used.get(key,[])
	s.used.erase(key)
	for effect: Dictionary in pending:
		var target: UnitInstance = effect.target.current_target()
		if preload("res://core/M23Actions.gd").face_up(s,target):
			preload("res://core/M23Actions.gd").bounce(target,s,p,effect.card)
	if s.active_player_id != p or s.is_game_over: return
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		for key_id: String in abilities_of(u):
			if key_id not in ["M2-29","M2-30","M2-31","M2-32","M3-45"]: continue
			if preload("res://core/M23Actions.gd").triggers(s,u):
				preload("res://core/M1Units.gd").leave(s,u,s.removed[p])
			break

## 安宁树海压制双方墓地中的牌，不会阻止场上其他卡看见入墓事件。
static func grave_muted(s: GameState) -> bool:
	if not s.print_mode or preload("res://core/HandCost.gd").muted(s): return false
	for board: BoardState in s.boards:
		for c: CardData in board.magic_slots:
			if sid(c) == "M2-91": return true
	return false

static func on_enter(s: GameState,u: UnitInstance,played: bool) -> void:
	preload("res://core/M23Events.gd").enter(s,u,played)

static func on_use(s: GameState,p: int,c: CardData) -> void:
	preload("res://core/M23Events.gd").used(s,p,c)

static func on_move(s: GameState,u: UnitInstance) -> void:
	preload("res://core/M23Events.gd").move(s,u)

static func on_stone(s: GameState,p: int,c: CardData) -> void:
	preload("res://core/M23Events.gd").stone(s,p,c)

static func on_leave(s: GameState,u: UnitInstance,destination: String,destroyed: bool,
		controller: int = -1,combat_destroyed: bool = false) -> void:
	preload("res://core/M23Events.gd").leave(s,u,destination,destroyed,controller,combat_destroyed)

static func on_banish(s: GameState,p: int,c: CardData,zone: String) -> void:
	preload("res://core/M23Delay.gd").banished(s,c)
	preload("res://core/M23Events.gd").banish(s,p,c,zone)

static func on_grave(s: GameState,p: int,c: CardData,zone: String,destroyed: bool,
		source: UnitInstance = null,enabled: bool = true) -> void:
	preload("res://core/M23Grave.gd").entered(s,p,c,zone,destroyed,source,enabled)


static func grave_protected(s: GameState,p: int,c: CardData,controller: int) -> bool:
	if controller != 1-p or not s.print_mode or not c or c.card_type != SPIRIT or "机械" not in c.subtypes: return false
	if preload("res://core/HandCost.gd").muted(s): return false
	for spell: CardData in s.boards[p].magic_slots:
		if sid(spell) == "M3-98": return true
	return false


static func aura(s: GameState,member: UnitInstance) -> Vector2i:
	return preload("res://core/M23Auras.gd").aura(s,member)

static func refresh(s: GameState) -> bool:
	return preload("res://core/M23Auras.gd").refresh(s)


## 801.4–5 先判破坏时的去向，再发入墓或移出事件。
## 铁鳍只看本身。两艘海煞号看本身及载具上的乘员，不把其他友军归入组群。
static func exiles_destroyed(s: GameState,source: UnitInstance,victim: UnitInstance) -> bool:
	if not s.print_mode or not source or not victim or source.face_down or not source.card_data: return false
	var from := source
	if sid(source.card_data) not in ["M2-19","M2-24","M3-29"]:
		from = preload("res://core/M23Auras.gd").host(s,source)
		if from == source or sid(from.card_data) not in ["M2-24","M3-29"]: return false
		if source not in from.mounted_units.values(): return false
	if preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,from): return false
	return victim.allows_effect(from.owner_id,from.card_data,false,"trigger")
