extends RefCounted

## G2 非同义再版的统一入口。其他已逐字核实的复刻交由对应 M1/M2/M3 模块。
const Battle := preload("res://core/G2Battle.gd")
const Fleet := preload("res://core/G2Fleet.gd")
const Relics := preload("res://core/G2Relics.gd")
const ALT := {"M1-147":"G2-16","M1-148":"G2-50"}
const LABELS := {
	"G2-197":"战斗中指定敌方战魂。检视顶六取虚华或空暝，其余按序回底，成功后敌方战魂回底且同名本回合不能进入敌方战区",
	"G2-198":"先选对方灵石和墓地牌。检视顶六取虚华或空暝，其余按序回底，成功后替换两牌",
	"G2-39":"有英灵时免疫卡牌效果，黄道卫士加3/3且免疫己方非水效果。封锁非黄道墓地移动，舍弃卫士可破坏对方费用、防御均达八的战魂",
	"G2-40":"水2无3 · 黄道卫士三张不同名回底，从额外与雅典娜同进，顶十二取最多五黄道。敌场六费或已受十五伤害免无属性费用",
	"G2-93":"地2无2 · 移出云松和白杨护卫可从额外放置，被对方破坏送墓后可把移出区木灵回底并复活",
	"G2-94":"地2无1 · 移出翠竹乐师和铁梅巨鹿可从额外放置，起动两次把木灵回底，己方战魂本回合防御加十且攻防不能互换",
	"G2-151":"暗2无2 · 从额外与墓地两张以上名称不同的低费灰瞳同时进场，吸血鬼免疫对方自动和触发",
	"G2-172":"额外构筑 · 无四，移出水、火玄兵各一，结界于己方龙人或豪杰战魂，组群加6/6与合计三至六费免疫",
	"G2-182":"结界于我方战魂，破坏时检视顶十二张，展示并取得最多两张黄道卫士战魂，之后洗牌",
	"G2-183":"结界于己方龙人或豪杰战魂，进击，己方回合组群可额外攻击一次",
	"G2-186":"额外构筑 · 移出三张玄术后进魔法区。敌方战魂受3点冰霜伤害，实伤失去突袭至回合末",
	"G2-106":"交战时移出对方战魂，己方超圣骸战魂造成伤害或对方卡牌伤害我方玩家时，可展示圣骸从手牌放置",
	"G2-113":"神落因我方卡牌效果外离场时可从额外卡组放置，回合结束移出自身，破坏对方场上一张卡牌",
	"G2-100":"起动换装圣骸，战区、法力区或墓地规则可回收超极飞断，每回合共一次",
	"G2-101":"起动换装圣骸，在场或作石时保护真破苍雷免疫对方的触发式和起动式效果",
	"G2-131":"F·R唯一 · 卡牌免疫，玩家代受伤害，起动放置一张手牌中的幻典战灵",
	"G2-135":"光2 · 造成战斗伤害后可破坏对方无属性费用合计五以下的任意张战魂",
	"G2-224":"使用进场可从卡组顶十张中取光属性幻典战灵，通常最多二张，石少时最多四张",
	"G2-132":"光2 · 每回合结束对对方玩家造成2点黑暗伤害，对方不能被魔法治疗",
	"G2-133":"光2 · 突袭及进击，免疫己方效果，敌方缺少五费以上卡时不能造成伤害",
	"G2-225":"羔羊破坏时可复活瘟疫，墓地光2强化其黑暗伤害",
	"G2-226":"羔羊破坏时可复活战争，墓地光2且战争在防守区时我方不会输掉",
	"G2-227":"羔羊破坏时光2可复活饥荒，成功后本回合对方战魂和魔法不能从卡组或额外卡组进场",
	"G2-228":"羔羊破坏时可复活死亡并破坏敌方一张战魂，按对方效果处理",
	"G2-229":"羔羊破坏时本回合保护己方天启战魂，墓地光2免疫敌方自动和起动式效果",
	"G2-230":"羔羊破坏时光2无3破坏对方所有非光战魂",
	"G2-231":"羔羊破坏时光3无4治疗30并转移敌方任意张战魂",
	"G2-232":"无3 · 额外构筑圣域，回合开始时放置最多两张启示录，起动2破坏己方魔法区魔法",
	"G2-95":"地2 · 对方场上有六费以上卡，变更为14/14，免疫战魂和魔法，伤害不能防止或代受",
	"G2-96":"起动2 · 对敌战魂或载具造成3点火焰伤害，命中者及我方场上卡牌、卡组和玩家免疫防守以外的起动",
	"G2-105":"对未受伤战魂造成防御减一的神圣伤害，命中者本回合免疫六费以下卡牌，战斗伤害不能防止",
	"G2-134":"光2 · 对方四费以上卡从卡组或墓地进法力区时破坏场上一张卡，因己方效果以外离场令对方弃至四张",
	"G2-81":"地2 · 进场时可检索末地虫巢，四张甲系战魂回底后本回合加4/4、免疫敌战魂，伤害不能被防止",
	"G2-200":"起动5 · 地2无2或对方场上有六费以上卡，四费以下沙怒从法力区移至战区再补一石",
	"G2-48":"火1、地1、风1各加2/2，分别获得进击、再生3、飞翔",
	"G2-71":"风1 · 防止战斗伤害时，敌方一张战魂本回合不能攻击",
	"G2-72":"风1 · 防止伤害后可以移回手牌",
	"G2-73":"风2 · 防止战斗伤害后可从卡组放置最多两张五攻虚华或空暝战魂",
	"G2-74":"己方虚华或空暝战魂获得飞翔与进击，自身免疫敌方触发式效果",
	"G2-50":"己方场上有达克尔时手牌减无3，移出自身后于回合结束时返回并结界移出区战魂",
	"G2-53":"水2 · 对方五费以上卡牌进入战区，可从手牌放置六费以下星舰并结界此卡，抽二张",
	"G2-55":"攻击区内组群免疫非水属性效果，不能成为攻击对象",
	"G2-56":"装载战魂可对敌方战魂或载具造成5点物理伤害，命中者本回合失去特征并免疫战魂和载具效果",
	"G2-57":"己方机械载具护盾3，有乘员时防止己方玩家受到的特殊伤害",
	"G2-09":"破坏时风1必抽一张，水1可破坏一张魔法，地1可破坏一张战魂",
	"G2-15":"战斗阶段免疫对方卡牌效果，打伤对方玩家可弃其顶四张并按种类追击",
	"G2-16":"破坏战魂可对任一战魂造成5点火焰伤害，火战魂破坏可对一位玩家造成1点",
	"G2-34":"战斗伤害命中卡牌可移出该牌，然后按合计法力费用治疗我方"
}

static func handles(card: CardData) -> bool:
	return card != null and (card.id in LABELS or card.id in ALT)

static func summary(card: CardData) -> String:
	if not card: return ""
	return LABELS.get(ALT.get(card.id,card.id),"")

static func on_entry(s: GameState, u: UnitInstance) -> void:
	if s.print_mode and not s.is_game_over and u and not u.face_down:
		Fleet.on_entry(s,u)

static func end_turn(s: GameState) -> void:
	Fleet.end_turn(s)
	Relics.end_turn(s)

static func abilities(s: GameState, host: UnitInstance) -> Dictionary:
	var out := {}
	var group := preload("res://core/M1Units.gd").instances(host)
	for u: UnitInstance in group:
		if u.effects_suppressed_this_turn: continue
		var choices := Fleet.abilities(s,u)
		choices.merge(Relics.abilities(s,u))
		choices.merge(preload("res://core/G2Zodiac.gd").abilities(s,u))
		choices.merge(preload("res://core/G2Woods.gd").abilities(s,u))
		if u.card_data.id in ["G2-100","G2-101"]:
			choices.merge(preload("res://core/M1Relics.gd").pilot(s,u))
			if u.card_data.id == "G2-100":
				choices.merge(preload("res://core/StoneRules.gd").sword(s,u.owner_id,u.card_data,u))
		if u != host and u.is_fantasy_reader():
			choices.merge(preload("res://core/FantasyReader.gd").activation_options(s,u))
		choices.merge(preload("res://core/G2Sand.gd").abilities(s,u))
		choices.merge(preload("res://core/G2Silo.gd").abilities(s,u))
		for title: String in choices:
			var action: Callable = choices[title]
			var prefix := ""
			if u != host:
				var act := action.get_object() as EffectChain.ActivatedModel
				if act: act.unit_source = u
				prefix = "乘员%d · %s · " % [group.find(u),u.card_data.card_name]
			out[prefix+title] = action
	return out

static func on_leave(s: GameState, u: UnitInstance, destination: String, destroyed: bool,
		source: UnitInstance = null, combat_destroyed: bool = false, effect_owner: int = -1) -> void:
	if not s.print_mode or s.is_game_over or not u or u.face_down or destination == "stone": return
	if u.has_skill("G2-134"): preload("res://core/G2Famine.gd").leave(s,u,effect_owner,combat_destroyed)
	Relics.leave(s,u,effect_owner,combat_destroyed)
	preload("res://core/G2Woods.gd").leave(s,u,destination,destroyed,effect_owner)
	if destroyed: Battle.destroyed(s,u,source,combat_destroyed)

static func on_damage(s: GameState, source: UnitInstance, receiver: Variant, amount: int,
		combat: bool, spent: Dictionary) -> void:
	if not s.print_mode or s.is_game_over or amount <= 0 or not source: return
	Relics.dealt(s,source,spent)
	if combat: Battle.combat_hit(s,source,receiver)

static func defer_combat_destroy(s: GameState, u: UnitInstance, source: UnitInstance) -> bool:
	return s.print_mode and not s.is_game_over and Battle.defer_destroy(s,u,source)
