class_name Enums
extends RefCounted

## 元素属性分类
enum Element {
	FIRE = 0,    ## 火 (红)
	WATER = 1,   ## 水 (蓝)
	WIND = 2,    ## 风 (绿)
	EARTH = 3,   ## 地 (黄)
	LIGHT = 4,   ## 光 (白)
	DARK = 5,    ## 暗 (紫)
	NEUTRAL = 6  ## 无/通用 (黑)
}

## 卡牌种类
enum CardType {
	BATTLE_SPIRIT = 0,    ## 战魂 (剑盾徽记)
	VEHICLE = 1,          ## 载具 (舵轮徽记)
	SPELL = 2,            ## 非持续魔法 (五角星徽记)
	CONTINUOUS_SPELL = 3, ## 持续魔法 (五角星光环徽记)
	FORMATION = 4,        ## 阵型 (绳徽徽记)
	MANA_STONE = 5        ## 法力石
}

## 战场区域分类
enum ZoneType {
	DECK = 0,
	HAND = 1,
	ATTACK_ZONE = 2,
	DEFENSE_ZONE = 3,
	MAGIC_ZONE = 4,
	MANA_ZONE = 5,
	GRAVEYARD = 6,
	EXILE = 7
}

## 回合阶段
enum Phase {
	DRAW = 0,        ## 抽牌阶段
	ACTION = 1,      ## 行动阶段 (主阶段)
	COMBAT_SUB = 2,  ## 独立战斗子阶段
	END = 3,         ## 结束阶段
	OPENING = 5,     ## 起手确认，尚未进入首回合
	TURN_START = 4,  ## 抽牌阶段的抽牌前自由时机
	HAND_ADJUST = 6,  ## 504.3.e 仅回合玩家调整手牌，没有优先权
	END_EFFECTS = 7  ## 504.3.b 处理结束效果所引起的离场触发
}

## 攻击目标类型
enum TargetType {
	DEFENSE_ZONE = 0,  ## 敌方防守区槽位
	ATTACK_ZONE = 1,   ## 敌方攻击区槽位
	PLAYER = 2         ## 敌方玩家本体
}

## 动作执行结果
enum ActionResult {
	SUCCESS = 0,
	FAIL_MANA_INSUFFICIENT = 1,
	FAIL_ZONE_FULL = 2,
	FAIL_GUARD_BLOCKED = 3,
	FAIL_ALREADY_ATTACKED = 4,
	FAIL_INVALID_TARGET = 5,
	FAIL_LIMIT_REACHED = 6,
	FAIL_DECK_EMPTY = 7,
	FAIL_UNIQUE_RESTRICTION = 8
}
