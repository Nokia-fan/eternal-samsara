# 全量导入卡牌原子效果编译覆盖报告

由 `tools/compile_card_effects.py` 自动生成（**绝不虚报，区分复刻/已编译/关键词与光环/待手写特殊效果**）。

- 生成文件：`data/cards/compiled_effects.json`（含 **3408** 张有结构化规则的卡牌，原始 `476,336` B，gzip -9 `39,053` B）

## 按数据来源汇总

| 来源 | 总卡数 | 复刻复用 | 已编译原子规则 | 纯关键词/白板 | 持续/结界光环 | 待人工精修特殊效果 |
|---|---:|---:|---:|---:|---:|---:|
| `prints_m8` | 100 | 0 | 84 | 10 | 6 | 0 |
| `g1g2` | 339 | 72 | 227 | 22 | 18 | 0 |
| `m_series` | 1172 | 138 | 795 | 106 | 127 | 6 |
| `precons` | 621 | 121 | 357 | 96 | 42 | 5 |
| `classic` | 1405 | 180 | 951 | 119 | 153 | 2 |
| `s4_s7_gt` | 143 | 134 | 8 | 0 | 0 | 1 |
| `catalog` | 169 | 0 | 51 | 94 | 8 | 16 |

## 原子操作分布

| 操作 | 次数 |
|---|---:|
| `DRAW` | 443 |
| `BUFF_SELF` | 391 |
| `SEARCH_DECK` | 344 |
| `DESTROY_UNIT` | 277 |
| `SUMMON_FROM_HAND` | 257 |
| `REVIVE_GRAVE` | 230 |
| `BUFF_UNIT` | 205 |
| `DAMAGE_UNIT` | 204 |
| `DAMAGE_PLAYER` | 193 |
| `BANISH_UNIT` | 175 |
| `BANISH_GRAVE` | 165 |
| `DESTROY_MAGIC` | 152 |
| `RECOVER_GRAVE` | 135 |
| `PREVENT_UNIT_DMG` | 126 |
| `BOUNCE_TO_DECK_BOTTOM` | 101 |
| `TOP_TO_MANA` | 101 |
| `HEAL_PLAYER` | 98 |
| `MOVE_ZONE` | 89 |
| `BUFF_ALL_ALLIES` | 89 |
| `DESTROY_SELF` | 87 |
| `BOUNCE_UNIT` | 87 |
| `BANISH_SELF` | 71 |
| `MANA_TO_BOARD` | 62 |
| `GRANT_KEYWORD` | 61 |
| `BOUNCE_SELF` | 49 |
| `PREVENT_PLAYER_DMG` | 46 |
| `MILL_TOP` | 41 |
| `SPAWN_TOKEN` | 38 |
| `DISCARD_HAND` | 32 |
| `SILENCE_UNIT` | 25 |
| `DRAW_BOTTOM` | 24 |
| `DAMAGE_ALL_UNITS` | 23 |
| `DAMAGE_ALL_ENEMY_UNITS` | 22 |
| `DESTROY_ALL_ENEMY_UNITS` | 20 |
| `DAMAGE_UNIT_OR_PLAYER` | 19 |
| `MANA_TO_HAND` | 10 |
| `PEEK_HAND` | 9 |
| `CLEAR_MODIFIERS` | 9 |
| `UNLIMITED_COPIES` | 9 |
| `DESTROY_FORMATION` | 6 |
| `UNIT_TO_MANA` | 6 |
| `BOUNCE_ALL_ENEMY_UNITS` | 6 |
| `BUFF_ALL_UNITS` | 6 |
| `SPECIAL_WIN_RULE` | 3 |
| `HEAL_UNIT` | 1 |
| `DAMAGE_UNIT_BY_ALLY_AP` | 1 |
| `SET_ELEMENT` | 1 |
| `BOUNCE_MAGIC_TO_BOTTOM` | 1 |

## 触发时机分布

| 时机 | 规则条数 |
|---|---:|
| `CONTINUOUS` | 3078 |
| `ACTIVATE` | 810 |
| `TRIGGER` | 775 |
| `SPELL` | 437 |
| `ON_ENTER` | 430 |
| `ON_LEAVE` | 351 |
| `ENCHANT` | 191 |
| `ON_COMBAT_DMG` | 96 |
| `STONE_ENTER` | 51 |
| `STONE_RULE` | 45 |
| `ON_BATTLE_KILL` | 41 |
| `STONE_ACTIVATE` | 39 |
| `HAND_DISCARD` | 28 |
| `ON_DAMAGED` | 27 |
| `STONE_EVENT` | 27 |
| `ON_ATTACK` | 14 |
| `STONE_PASSIVE` | 4 |

## G1 / G2 / M1–M14 明细

| 系列 | 总数 | 复刻 | 已编译 | 关键词/白板 | 持续/光环 | 待精修 |
|---|---:|---:|---:|---:|---:|---:|
| `G1` | 84 | 1 | 75 | 4 | 4 | 0 |
| `G2` | 255 | 71 | 152 | 18 | 14 | 0 |
| `M1` | 3 | 2 | 0 | 0 | 1 | 0 |
| `M2` | 116 | 70 | 37 | 6 | 3 | 0 |
| `M3` | 120 | 59 | 41 | 17 | 3 | 0 |
| `M4` | 103 | 1 | 74 | 14 | 13 | 1 |
| `M5` | 116 | 1 | 85 | 15 | 15 | 0 |
| `M6` | 102 | 0 | 75 | 16 | 11 | 0 |
| `M7` | 90 | 2 | 73 | 4 | 11 | 0 |
| `M8` | 100 | 0 | 84 | 10 | 6 | 0 |
| `M9` | 99 | 2 | 82 | 6 | 8 | 1 |
| `M10` | 101 | 1 | 68 | 6 | 25 | 1 |
| `M11` | 83 | 0 | 61 | 10 | 11 | 1 |
| `M12` | 84 | 0 | 67 | 5 | 11 | 1 |
| `M13` | 78 | 0 | 66 | 5 | 7 | 0 |
| `M14` | 78 | 0 | 66 | 3 | 8 | 1 |
