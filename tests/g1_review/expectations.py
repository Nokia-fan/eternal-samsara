"""可重跑的战场判据。期望来自 prints.psv 与所列规则，不能用旧截图当规则。"""
from collections import Counter
from pathlib import Path
import csv
import json

HERE = Path(__file__).resolve().parent


def psv(name):
    with (HERE / (name + ".psv")).open(encoding="utf-8") as handle:
        return [r for r in list(csv.reader(handle, delimiter="|"))[1:] if r and not r[0].startswith("#")]


def short(v):
    if isinstance(v, list):
        return [short(x) for x in v]
    if isinstance(v, str):
        return v.removeprefix("G1-")
    return v


def ids(p, key="hand"):
    return short(p[key])


def units(p):
    return [short(x["id"]) for x in p["units"]]


def unit(p, code):
    return next((x for x in p["units"] if short(x["id"]) == code), {})


def stats(p, code):
    u = unit(p, code)
    return f"{u['ap']}/{u['dp']}" if u else "不在场"


def summarize(data):
    """实际控件读取。检查战位、徽标、生命、手牌数与引擎同一帧的牌局。"""
    inconsistencies = []
    if len(data["hud"]) != len(data["moments"]):
        raise ValueError("未采集完整界面 " + data["trial"])
    for i, (hud, state) in enumerate(zip(data["hud"], data["moments"]), 1):
        sides = state["sides"]
        visual = sorted((u["p"], u["zone"], u["id"], u["ap"], u["dp"])
                        for u in hud["board"] if u["visible"])
        engine = sorted((p, u["zone"], u["id"], u["ap"], u["dp"])
                        for p, side in enumerate(sides) for u in side["units"])
        for field, seen, source in [
            ("战位或攻防徽标", visual, engine),
            ("生命", hud["hp"], [str(x["hp"]) for x in sides]),
            ("手牌数", hud["hands"], len(sides[0]["hand"])),
        ]:
            if seen != source:
                inconsistencies.append(f"第{i}步{field}显示{seen}，引擎为{source}")
    return inconsistencies


def grade(data):
    key = data["trial"]
    code = data["id"]
    after = data["after"]
    p, q = after["sides"]
    a, b = data["before"]["sides"]
    mp, mq = data["moments"][0]["sides"]
    effects = [m for m in data["menus"] if m["kind"] == "效果"]
    buttons = [x for m in effects for x in m["options"]]
    text = "\n".join(buttons)
    declines = any("不发动" in t or "放弃" in t for t in buttons)
    p0, p1 = ids(p), ids(q)
    g0, g1 = ids(p, "grave"), ids(q, "grave")
    drawn = len(a["deck"]) - len(p["deck"])
    results = []

    def check(label, expected, actual, topic="结算", ref=""):
        results.append(dict(id=code, trial=key, test=label, want=expected, got=actual,
                            topic=topic, ref=ref, ok=actual == expected))

    def optional():
        check("带“可以”的触发允许不发动", True, declines, "选择", "209.4.e")

    def explicit_target(name):
        first = next((i for i, m in enumerate(data["menus"]) if m["kind"] == "优先权"), None)
        if first is not None:
            early = any(any(name in o for o in m["options"]) for m in data["menus"][:first])
            check("在对方获得响应机会前指定公开目标", True, early, "时点", "303.2.b")

    def spell_stays():
        check("无合法目标时保留手牌", True, code in p0, "合法性", "303.1.d")

    def successful_cast():
        check("施放后该魔法在己方墓地", True, code in g0)

    def counter(name):
        return any(m["priority"] == 1 and m["kind"] == "优先权" and
                   any(name in s and "查看原因" not in s for s in m["options"])
                   for m in data["menus"])

    match key:
        case "01":
            check("玄兵回手，随后抽到原顶牌", ["G2-168", "07"], p0)
            check("龙骨枪不再留在墓地", [], g0)
            optional()
        case "01.shift":
            check("新形停在原位，原形回手", [["01"], ["02"]], [units(p), p0], "变幻", "804.1")
        case "01.move" | "02.move":
            check("柏骥不能被魔法移回手牌", [code], units(q), "免疫", "600.1")
        case "02" | "03":
            damage = 5 if code == "02" else 8
            check("先攻击破防1战魂，自己不受反击", [True, stats(a, code)], ["07" in g1, stats(p, code)], "战斗", "905")
            check("战斗破坏后有可选的追加伤害窗口", True, bool(effects), "选择", "209.4.e")
            check("尝试选择对方，穿透与追加伤害均计入后的对方生命", 30 - (damage - 1) - damage, q["hp"], "战斗", "903")
            if code == "03":
                check("追加伤害可另选场上的杰克", True, "杰克" in text, "选择")
        case "04":
            check("顶十只取指定的睿穹，另一张可留在卡组", ["G2-46"], p0, "选择")
            check("第十一张长老是否也被取入手牌", False, "G2-08" in p0)
            optional()
        case "05":
            check("火种的1伤升为3，8防降到5", "2/5", stats(q, "12"), "战斗")
        case "05.vehicle":
            check("载具只承受萤火虫本来的1点战斗伤害", "1/3", stats(q, "15"), "战斗", "206.3")
        case "06":
            check("墨灵入墓，可取回柏骥的另一形态", [["06"], ["02"]], [g0, p0])
            check("检索菜单列出普通与战龙变两张牌", 2, sum("检索" in t for t in buttons), "选择")
            optional()
        case "06.pass":
            check("明确选择不发动，手牌及牌库不变", True, declines and not p0 and p["deck"] == a["deck"], "选择")
        case "06.hand":
            check("尝试以信风舍弃墨灵，确认能否支付该前提", True, "06" in g0, "前置", "G1-25")
        case "06.bounce":
            check("墨灵回手，未进墓不得检索柏骥", ["06"], p0, "时点")
        case "07":
            check("使用进场当下没有抽牌", 0, len(mp["hand"]), "时点")
            check("移交回合时己方已抽到原顶牌", [8, ["07"], 1], [after["turn"], p0, drawn], "时点")
        case "08":
            check("效果放置萤火虫，六格可选", [6, ["07"]], [sum("置入" in x for x in buttons), units(mp)], "选择")
            check("回合末原实例移出，未预约萤火虫的抽牌", [["07"], [], 0], [ids(p, "removed"), units(p), drawn], "时点", "601.9")
            check("宣言时已指定非公开手牌中的萤火虫", False,
                  "萤火虫" in data["log"].partition("进入连锁")[0]
                  and any("萤火虫" in m["pick"] and m["chain"] == 0 for m in effects),
                  "时点", "303.4.b")
        case "08.entry" | "11":
            check("絮飞在场，灵魂奉献正常抽两张", [True, True, 2], ["11" in units(p), "77" in g0, drawn])
            check("只要求进场的防止效果生效，己方仍为30", 30, p["hp"], "时点", "601.1、601.9")
        case "09" | "09.low":
            spell_stays()
            check("对方非2费魔法留场，不能抽牌", [ids(b, "magic"), 0], [ids(q, "magic"), drawn], "合法性", "G1-09 原图")
        case "09.valid" | "09.reverse":
            check("只破坏2费种子，保留3费冰晶并抽一", [["38"], ["18"], ["07"]], [g1, ids(q, "magic"), p0])
            check("是否列出3费冰晶", False, "魔力冰晶" in text, "选择")
        case "09.two":
            check("允许指定任意一张普通2费魔法", True, "魔力种子" in text and "雪夜作战计划" in text, "选择")
            check("只破坏雪夜作战计划并抽一", [["G2-220"], ["38"], ["07"]], [g1, ids(q, "magic"), p0])
        case "09.sanctuary":
            check("2费圣域是否被列为对象", False, "末地虫巢" in text, "合法性", "911.4")
            check("圣域仍在场", True, "G2-200" in ids(q, "magic"), "免疫", "911.4")
            # 两版始终比对同一个动作。选择圣域且破坏失败时，不应抽牌。
            # 过滤掉圣域后只剩种子，应破坏它并抽一。
            if any("末地虫巢" in m["pick"] for m in effects):
                check("未破坏魔法不得抽牌", 0, drawn, "时点", "826.1")
            else:
                check("只剩合法2费目标时破坏魔力种子并抽一", [["38"], 1], [g1, drawn], "时点", "826.1")
        case "10" | "10-SP37.paid":
            check("对方受1伤，抽到原顶牌，法力不扣", [29, ["07"], 2], [q["hp"], p0, len(p["mana"])])
            successful_cast()
        case "10.block" | "10-SP37":
            check("门槛不足，不能打出火种", [30, [code], 0], [q["hp"], p0, drawn], "门槛")
        case "12":
            check("水3响应战魂起动，公主舍弃、尼采特破坏", [["65"], ["12"], []], [g0, g1, units(p)], "连锁")
        case "12.short":
            check("仅两水不能无效尼采特起动", [False, ["12"], "2/6"], [counter("水晶龙公主"), p1, stats(p, "65")], "门槛")
        case "13" | "13.mount":
            if key.endswith("mount"):
                check("杰克成功搭载", ["13"], short(unit(p, "15").get("mount", [])))
            check("组群对玩家造成正战斗伤害", True, q["hp"] < 30, "战斗")
            check("对玩家造成战斗伤害后抽一", ["07"], p0, "战斗", "803.1")
        case "14":
            check("单独组群的攻防含自身加值", "4/5", stats(p, "14"), "战斗", "803.1")
            check("直击造成4伤", 26, q["hp"], "战斗")
            check("允许破坏对方魔力冰晶", ["18"], g1, "选择")
        case "15":
            check("必沉号搭载杰克，杰克不再单占战位", [["15"], ["13"]], [units(p), short(unit(p, "15").get("mount", []))], "战斗", "919")
        case "15.dead":
            check("被破坏时己方生命由20回到23", [23, ["15"]], [p["hp"], g0])
        case "15.bounce":
            check("上升气流不应移走载具", ["15"], units(p), "前置", "G1-27")
            check("没有破坏便不能治疗", 20, p["hp"], "时点", "801.4")
        case "16":
            check("场上有杰克时可指定并施放止水镜", True, "16" in g0, "入口", "829")
        case "17":
            token = next(iter(p["units"]), {})
            check("水龙的属性、特征和攻防", [1, ["龙"], 4, 4], [token.get(k) for k in ("element", "traits", "ap", "dp")])
            check("水龙可选择六个空战位", 6, sum("指示物" in s for s in buttons), "选择")
        case "17.destroy":
            check("反击击破后水龙消失，墓地只有魔法", [[], ["17"], []], [units(p), g0, ids(p, "removed")], "战斗", "828.2")
        case "18" | "26" | "38" | "80":
            check("满足手牌门槛，空魔法区应可使用", [code], ids(p, "magic"), "入口", "601.2")
        case "18.board":
            check("魔法区起动后冰晶破坏，抽二张", [["18"], ["07", "24"]], [g0, p0], "入口")
        case "19" | "19.vehicle":
            check("海底人可成为结界对象", ["19"], ids(p, "magic"), "结界")
            if key == "19":
                check("仿生迷彩进场抽一", ["07"], p0, "结界")
        case "19.bounce" | "37.bounce" | "64.enchant":
            base, enchant = {"19": ("13", "19"), "37": ("21", "37"), "64": ("64", "73")}[code]
            check("基础卡和结界一起回手", sorted([base, enchant]), sorted(p0), "结界", "802.4")
        case "20" | "21":
            check("两张同名萤火虫有独立可辨识的目标项", True,
                  len(set(x for x in buttons if "萤火虫" in x)) >= 2, "选择", "303.2")
            optional()
            if code == "20":
                check("点选后恰有一张萤火虫移动到防守区", 1, sum(u["zone"].startswith("防") and u["id"] == "G1-07" for u in p["units"]))
            else:
                check("对手仅一张萤火虫回手", [["07"], ["07"]], [p1, units(q)])
        case "21.self":
            check("双方原空场，可拒绝把且风自己弹回", True, declines or units(p) == ["21"], "选择", "209.4.e")
        case "22":
            check("舍弃自身发动", True, "22" in g0)
            check("可选雨艺，不能选萤火虫", [True, False], ["雨艺" in text, "萤火虫" in text], "选择")
        case "22.hit":
            check("舍弃后同回合用火种指定雨艺，应防止1伤", "2/4", stats(p, "20"))
        case "23":
            x = unit(p, "07")
            check("风2时有手牌舍弃起动入口", True, bool(data.get("inspect_commands")), "入口")
            check("舍弃后萤火虫获得抗3与伤害不可防止", [True, 3, True], ["23" in g0, x.get("resist"), x.get("unpreventable")])
        case "24":
            check("场上送墓，小妖精抽一", [["24"], ["07"]], [g0, p0])
        case "24.bounce" | "24.exile":
            check("小妖精没有送墓时额外抽牌数", 0, drawn, "时点", "602.1")
        case "25":
            check("抽二张", 2, drawn)
            check("可舍弃新抽的萤火虫，保留旧手牌杰克与小妖精", ["13", "24"], p0, "选择", "303.4")
            check("选择的牌实际入墓", True, "07" in g0)
        case "26.board":
            check("孵化应先让玩家在龙、鸟之间选择", True, "龙" in text and "鸟" in text, "选择")
            check("选择水晶龙公主，原有柏骥（升龙）回底，顶牌原序保留",
                  [["12"], ["07", "24", "13", "30", "34", "03"]], [units(p), ids(p, "deck")])
        case "27" | "27.reply":
            if key == "27":
                explicit_target("杰克")
                check("允许选择己方或对方的战魂", [True, True], ["杰克" in text, "萤火虫" in text], "选择")
                check("只把对方杰克回手", [["07"], [], ["13"]], [units(p), units(q), p1])
            else:
                check("响应时回手成功，火种丢失唯一目标且不能抽牌", [["13"], 0, 30], [p1, drawn, q["hp"]], "连锁", "303.5")
        case "28":
            check("防守区杰克移到攻击区", True, unit(q, "13").get("zone", "").startswith("攻"))
            check("抽一", ["07"], p0)
        case "28.empty":
            spell_stays()
            check("空场不能抽牌", 0, drawn, "合法性")
        case "29":
            spell_stays()
            check("5费且风应留在原位", ["21"], units(q), "合法性", "817")
        case "29.valid":
            check("3费絮飞回对方牌库底", [[], "11"], [units(q), ids(q, "deck")[-1:][0] if q["deck"] else "空"])
        case "30" | "60.attack":
            power = 4 if code == "30" else 6
            check("本回合完成两次直接攻击", 2, unit(p, code).get("attacks"), "战斗")
            check("两次直击后的对方生命", 30 - 2 * power, q["hp"], "战斗")
        case "30.damage":
            check("防止来自火种的特殊伤害", "4/3", stats(q, "30"), "免疫", "800.6")
        case "31":
            check("选择合规的3费战魂回手", ["11"], p0)
            check("5费且风是否出现在回收菜单", False, "且风" in text, "选择")
            optional()
        case "31.high":
            check("仅有5费战魂时不能取回", [], p0, "合法性")
        case "32":
            check("发生战斗后攻击力应由1升到3", 3, unit(mp, "32").get("ap"), "战斗")
            check("防御上限本回合也应加2", 5, unit(mp, "32").get("max_dp"), "战斗")
            check("回合交接后显示恢复到1/3", "1/3", stats(p, "32"), "时点")
        case "33" | "33.safe":
            check("受突袭攻击才对红叶刺客控制者造成3伤", 27 if key == "33" else 30, q["hp"], "战斗")
            check("受伤后再生至满防", "3/6", stats(q, "33"), "战斗", "916.2")
        case "34":
            check("地2无2时，阿蛮在战场显示4/4", "4/4", stats(p, "34"), "门槛")
        case "35" | "35.equal" | "35.low":
            same = key == "35.equal"
            check("对方恰好5费，两版文字均满足" if same else "按同号实拍“5以上”检查",
                  "5/5" if key == "35.low" else "7/7", stats(p, "35"),
                  "门槛" if same else "版本", "817.1")
        case "36":
            check("能从防守区造成4点直击伤害", 26, q["hp"], "战斗", "920.2")
            check("造成战斗伤害后出现移动选择", True, bool(effects), "选择")
        case "37" | "37.pierce":
            check("大剑结界后组群攻防各加2", "5/3" if key == "37" else "7/6",
                  stats(mp, "34" if key == "37" else "21"), "结界")
            check("组群造成战斗伤害后抽一", ["07"], p0, "战斗")
            if key.endswith("pierce"):
                check("无突袭的且风获得突袭，7攻对1防溢出6", 24, q["hp"], "战斗", "903.2")
        case "38.board":
            check("手牌充能成功", ["07"], ids(p, "stone"))
            check("法力石进场抽一", 1, drawn, "时点")
        case "39" | "41" | "48.bounce":
            check("敌方战魂且风不能将此卡移回手牌", [code], units(q), "免疫")
        case "40":
            check("己方制裁应从4/3增至6/5", "6/5", stats(p, "39"))
            check("可勾选第二张或继续选牌，至少能取得两张", True,
                  len(p0) >= 2 or sum("检索 · 天启" in m["pick"] for m in effects) >= 2, "选择")
            check("顶六包含三张天启，第七张业火不应列入", True,
                  "天启·制裁" in text and "天启·审判" in text and "天启·不破" in text and "天启·业火" not in text, "选择")
        case "40.outside":
            check("只有第七张符合条件，手牌不变", [], p0, "选择")
        case "42":
            check("灼刃刀客的3点特殊伤害被不破防止", "2/4", stats(q, "11"), "免疫", "800.6")
        case "43" | "43.basic":
            check("起动后业火自身移出", ["43"], ids(p, "removed"))
            check("16伤不可防止，指定战魂破坏入墓", ["44" if key == "43" else "12"], g1, "战斗", "915、916.3")
        case "44":
            check("三张合规战魂全部置底", 3, len(p["deck"]) - len(a["deck"]))
            check("从额外卡组成功放置旧日模式", [[], ["44"]], [ids(p, "extra"), units(p)], "入口")
        case "44.board":
            for side, me, other in [("起动后", mp, mq), ("进入下一回合", p, q)]:
                check(side + "自身+2/+2，对方-2/-2", ["12/12", "3/2"],
                      [stats(me, "44"), stats(other, "21")], "指示物", "828.7")
        case "45":
            check("凯文移到法力区，制裁进入战区", [["45"], ["39"]], [ids(p, "stone"), units(p)])
        case "45.empty":
            check("无圣骸不能将萤火虫放到战区", [["07"], ["45"]], [ids(p, "stone"), units(p)], "合法性")
        case "46":
            check("神键先成功结界，再被己方奥迦破坏", [True, True],
                  ["G2-212" in ids(mp, "magic"), "G2-212" in g0])
            check("不可防止的4伤应穿过盾3，将5防降至1", "4/1", stats(q, "42"), "战斗")
            check("奥迦进场后的触发可以拒绝", True, any(
                ("不发动" in o or "放弃" in o)
                for m in effects[1:] for o in m["options"]), "选择", "209.4.e")
        case "46.empty":
            check("没有破坏己方神键，不能先伤害絮飞", "2/4", stats(q, "11"), "合法性", "826.1")
        case "47" | "47.magic" | "47.multi":
            check("起动前墓地一张同名，攻防为2/2", "2/2", stats(a, "47"))
            check("墓地同名牌作为费用移出", [["47"], []], [ids(p, "removed"), g0])
            check("指定的对方卡回手", ["18" if key == "47.magic" else "13"], p1)
            if key == "47.multi":
                check("魔力冰晶和战魂同时作为合法备选", True, "魔力冰晶" in text and "杰克" in text, "选择")
        case "47.cost":
            check("没有同名牌时不能移出萤火虫和弹回杰克", [[], ["07"], []],
                  [ids(p, "removed"), g0, p1], "合法性")
        case "48":
            check("两张各计自身和另一张，均应3/3", [[3, 3], [3, 3]],
                  [[x["ap"], x["dp"]] for x in p["units"]])
        case "49":
            check("因战斗离场后取得军团姬", ["47"], p0, "时点", "本图及游戏效果文字，201.1")
        case "50":
            check("离场后允许把手中的法拉度放入战区", [["50"], ["51"], []], [g0, units(p), p0])
        case "50.revive":
            check("白玫瑰入墓后是否靠自己的离场效果复活自身", False, "50" in units(p), "时点", "801.4–5")
        case "50.hand":
            check("圣灵被破坏时，白玫瑰可从手中放置", True, "50" in units(p), "时点", "801.4")
            check("另将一张墓地牌作为法力石", len(a["stone"]) + 1, len(p["stone"]))
        case "51":
            check("不能让防守区战魂-2/-2", "5/4", stats(q, "21"), "合法性")
        case "51.valid":
            check("攻击区目标本回合-2/-2", "3/2", stats(mq, "21"))
            check("回合末修正清除", "5/4", stats(q, "21"), "时点")
        case "52":
            check("选择顶三中第二张加入手牌", ["24"], p0, "选择")
            check("原第四张应成为新顶牌，另外两张置底", ["34", ["07", "13"]],
                  [(ids(p, "deck") or ["空"])[0], sorted(ids(p, "deck")[-2:])])
            orders = [x for x in buttons if "萤火虫" in x and "杰克" in x]
            directions = {x.find("萤火虫") < x.find("杰克") for x in orders}
            check("菜单同时提供萤火虫在前和杰克在前两种回底顺序", True,
                  directions == {True, False}, "选择")
        case "53":
            check("墓地恰好五张战魂全部置底", sorted(ids(a, "grave")), sorted(ids(p, "deck")[-5:]))
            check("己方场上絮飞不动", ["11"], units(p), "合法性")
            check("通过置底前提后才治疗7点", [27, ["53"]], [p["hp"], g0], "时点", "826.1")
        case "53.empty":
            spell_stays()
            check("四张不足，不能治疗", 20, p["hp"], "合法性", "826.1")
        case "54":
            check("可响应2费战魂", True, counter("封恸"), "连锁")
            check("使用中的杰克直接送墓，不得进场", [["13"], [], ["54"]], [g0, units(p), g1], "连锁", "304.3")
        case "54.high":
            check("6费战魂不提供圣葬响应", [False, ["54"]], [counter("封恸"), p1], "合法性")
        case "54.board":
            spell_stays()
            check("已在场的杰克不受影响", ["13"], units(q), "合法性", "304.3")
        case "55" | "56":
            check("火种不再造成伤害，使用者也不抽牌", [30, 0], [q["hp"], drawn], "连锁", "304.2")
            check("火种去向与反制牌入墓", [["10"], [], ["55"]] if code == "55" else [[], ["10"], ["56"]],
                  [g0, ids(p, "removed"), g1], "连锁")
        case "55.unit" | "56.unit":
            check("战魂使用不提供反制魔法的响应", [False, [code], ["13"]],
                  [counter("谴责" if code == "55" else "寓言"), p1, units(p)], "连锁", "304.3")
        case "57":
            victim = unit(q, "12")
            check("7点转为减攻击力指示物，防御保持8", 8, victim.get("dp"), "指示物", "828.7")
            check("2攻减7后计算不得高于0", True, victim.get("ap", 99) <= 0, "指示物", "104.2")
        case "57.cost" | "66.cost":
            check("满足墓地减费条件后按减免费用使用", [code], units(p), "门槛")
        case "58":
            check("墓地愤怒的爪痕转为在场结界", [[], ["79"]], [g0, ids(p, "magic")], "结界")
        case "58.kill":
            check("满足暗2无2且击破后可再攻击", [2, 15], [unit(p, "58").get("attacks"), q["hp"]], "战斗")
        case "59" | "60.shift":
            check("暗2无2时出现变幻按钮", True, "变幻" in data["hand_commands"], "变幻", "913")
            check("萨尔曼与古尔修完成交换", [[code], ["57"]], [units(p), p0], "变幻", "804")
        case "59.king":
            check("己方另一张王战魂受火种时防止特殊伤害", "6/6", stats(q, "05"), "免疫", "800.6")
        case "60":
            check("零法力不能普通部署，手牌保持不动", [[], ["60"]], [units(p), p0], "门槛")
        case "61" | "61.high":
            check("手牌两张时追加3伤，三张时不追加", 24 if key == "61" else 27, q["hp"], "战斗", "817.1")
        case "62":
            check("受到反击，再生后满防", "5/6", stats(p, "62"), "战斗", "916.2")
            check("出现破坏伤害来源的可选效果", True, bool(effects), "选择")
            check("尝试选择破坏来源，公主应入墓", ["12"], g1, "战斗")
        case "63":
            check("灵魂奉献确实令己方受伤", 27, p["hp"])
            check("受伤后允许给烈爪狼人加1攻", "4/2", stats(p, "63"), "指示物")
        case "64":
            check("起动后自身从战场回手", [[], ["64"]], [units(p), p0])
        case "65":
            check("本回合修正为2/6", "2/6", stats(mp, "65"))
            check("回合交接后恢复4/4", [8, "4/4"], [after["turn"], stats(p, "65")], "时点")
        case "66":
            token = next((u for u in p["units"] if u["id"].startswith("TOKEN-")), {})
            check("产生暗属性、歌手、4/4的指示物", [5, ["歌手"], 4, 4],
                  [token.get(k) for k in ("element", "traits", "ap", "dp")], "指示物")
        case "67":
            check("两版都包含恰好4费的时光倒流", True, "时光倒流" in text, "选择", "817.1")
            check("是否同时允许选择3费和5费", False, "魔力冰晶" in text and "毁灭之光" in text, "选择", "两版共同边界")
            check("按实拍4以上核对，3费魔力冰晶是否出现在列表中", False, "魔力冰晶" in text, "版本")
            optional()
        case "68" | "68.multi":
            check("破坏所选低费战魂", ["11" if key == "68" else "13"], g1)
            if key == "68.multi":
                check("敌我三张合规对象均可选", True, all(t in text for t in ("絮飞", "杰克", "萤火虫")), "选择")
            optional()
        case "68.high":
            check("不能破坏5费且风", ["21"], units(q))
        case "69":
            check("侍女艾伦被破坏", ["69"], g0)
            check("可看到对方手牌并指定第二张", True, "杰克" in text and "小妖精" in text, "选择")
            check("舍弃小妖精，保留杰克", [["24"], ["13"]], [g1, p1])
        case "70":
            check("成功破坏暗影魔龙", ["70"], g0)
            shown = any(m["phase"] == "END" and m["priority"] == 1 and "萤火虫" in m["pick"] for m in data["menus"])
            check("本回合结束自由时机应禁止对手从手牌打出萤火虫", [False, []], [shown, units(q)], "时点")
        case "70.dragon":
            check("有原生龙且暗2无3时可从手牌放置", True, "70" in units(p), "门槛")
        case "71":
            check("骷髅领主送墓能放置4费亡灵", [["71"], ["G2-163"]], [g0, units(p)])
            optional()
        case "71.bounce":
            check("骷髅领主仅回手，幽灵蜡烛是否被放置", False, "AS-59" in units(p), "时点")
        case "72" | "73" | "74":
            check("银鬃结界成功，素材和所在战位正确", [[code], "攻1"], [ids(p, "magic"), unit(p, "64").get("zone")], "结界")
            check("卢梭尔获正确攻防修正", {"72": "3/5", "73": "5/3", "74": "3/3"}[code], stats(p, "64"), "结界")
            if key == "73":
                check("组群具有先攻", True, unit(p, "64").get("first"), "结界")
        case "72.regen":
            check("受到杰克的1点反击后，再生2回到满防", "3/5", stats(p, "64"), "结界", "916.2")
        case "73.battle":
            check("先攻先击破且风而不受反击", [["21"], "5/3"], [g1, stats(p, "64")], "战斗", "905.3")
        case "74.invalid":
            spell_stays()
        case "74.trigger":
            check("对方谴责确实送墓", ["55"], g1)
            check("对方魔法入墓产生一次2伤", 2, 60 - p["hp"] - q["hp"], "时点")
        case "75":
            check("是否弹出单个破坏目标的选择", False, any("破坏 · " in t for t in buttons), "选择", "303.3")
            check("暗法力3，双方低费破坏，高费保留", [["21"], ["14"]], [units(p), units(q)])
            check("强制进入结束流程或交接回合", True, after["phase"] != "ACTION" or after["turn"] != 7, "时点")
        case "76":
            check("把己墓亡灵放入攻击区", True, unit(mp, "AS-59").get("zone", "").startswith("攻"))
            check("当回合不能攻击，对方仍为30", [0, 30], [unit(p, "AS-59").get("attacks"), q["hp"]], "战斗")
        case "76.full":
            check("攻击区满时亡灵应留墓，不能改放防守区", True, "AS-59" in g0 and "AS-59" not in units(p), "合法性", "601.7")
        case "77":
            check("自伤3点并抽走顶二", [27, ["07", "24"], 2], [p["hp"], p0, drawn])
            successful_cast()
        case "78":
            check("原顶两张进入墓地", ["07", "24"], [x for x in g0 if x != "78"])
            check("抽到原第三张杰克", ["13"], p0)
        case "78.loss":
            check("顶两张舍弃后无法抽牌，判对方胜", [True, 1], [after["over"], after["winner"]], "胜负")
        case "79":
            check("结界组群击破萤火虫", [["79"], ["07"]], [ids(p, "magic"), g1])
            check("组群破坏战魂后抽一", 1, drawn, "时点")
        case "79.skill":
            check("从魔法区起动对絮飞造成2伤", "2/2", stats(q, "11"))
        case "80.board":
            check("起动后圣杯破坏入墓", ["80"], g0)
        case "80.grave":
            check("英灵从场上送墓", ["48"], g0)
            check("圣杯可触发抽一", 1, drawn, "时点")
        case "81":
            check("费用5的且风不能回手", [["21"], []], [units(q), p1], "合法性")
        case "81.valid":
            check("费用3的絮飞可回手", [[], ["11"]], [units(q), p1])
        case "82":
            check("回收流刃并抽一", ["AS-06", "07"], p0)
            check("非风且无灵魂武装的萤火虫是否进入回收列表", False, any("回收" in t and "萤火虫" in t for t in buttons), "选择")
            optional()
        case "82.invalid":
            check("无合格战魂时不能回手或额外抽一", [[], ["07"]], [p0, g0], "合法性", "826.1")
        case "83":
            check("复制不移动被选择的王", True, "05" in units(mp))
            check("回合末摩根本人回手，龙王留场", [["05"], True], [units(p), "83" in p0], "时点")
        case "83.leave":
            check("仅从顶六取得墨灵，不能取得第七张薇薇安", ["06"], p0)
            optional()
        case "10.shift" | "10-SP37.shift":
            check("对方响应火种，完成同战位变幻", [["02"], ["01"]], [units(q), p1], "变幻", "913")
            check("未结算效果的对象随替换继承，战龙变受1伤且施法者抽一",
                  ["5/4", ["07"]], [stats(q, "02"), p0], "组合", "804.5")
        case "19.protect":
            check("敌方低费魔法不应伤到保护中的杰克", "1/2", stats(p, "13"), "免疫")
        case "22.reply":
            check("响应火种时舍弃紫风，雨艺不失去防御", [["22"], "2/4"], [g1, stats(q, "20")], "免疫")
        case "55.chain" | "56.chain":
            check("连锁第三项指定第二项，原火种仍造成1伤并抽一", [29, ["07"]], [q["hp"], p0], "连锁", "304.2")
            check("第二项按反制方式送墓或移出", [["56"], []] if code == "55" else [[], ["55"]],
                  [g1, ids(q, "removed")], "连锁", "304.3")
        case "77.lethal" | "77.deck":
            check("己方生命归零或无法抽牌时对方获胜", [True, 1], [after["over"], after["winner"]], "胜负")
            check("终局手牌，不继续抽牌", [] if key == "77.lethal" else ["13"], p0, "胜负")
        case "07.leave":
            check("回手后回合末仍抽到杰克", [8, ["07", "13"], []], [after["turn"], p0, units(p)], "时点")
        case "07.reply":
            check("响应使用后尚未抽牌", [["07"], []], [units(mq), ids(mq)], "时点")
            check("对手依次抽到结束和通常抽牌各一张", [8, ["24", "34"]], [after["turn"], p1], "时点")
        case "10.unit" | "10-SP37.unit":
            check("柏骥受1伤，施法者抽一", ["4/3", ["07"]], [stats(q, "01"), p0])
        case "11.reply":
            check("响应时絮飞进场，玩家免受伤害，施法者仍抽一", [["11"], 30, ["07"]], [units(q), q["hp"], p0], "时点")
        case "12.unit":
            check("没有起动式效果，公主不得无效普通战魂的使用",
                  [False, ["12"], ["13"]], [counter("水晶龙公主"), p1, units(p)], "合法性")
        case "17.last":
            check("仅最后一格可选，水龙放在防3", [1, "防3"],
                  [sum("指示物" in t for t in buttons), unit(p, "TOKEN-WATER-DRAGON").get("zone")], "选择")
        case "17.full" | "19.enemy":
            spell_stays()
            check("已有战位不变，未新增任何魔法", [units(a), units(b), []], [units(p), units(q), ids(p, "magic")], "合法性")
        case "25.only":
            check("信风为最后一张手牌，抽二后仍须舍弃一张", [["07"], ["24"]],
                  [p0, [v for v in g0 if v != "25"]], "选择")
        case "27.immune":
            spell_stays()
            check("两张有抗性的战魂均留在战场", ["64", "65"], units(q), "免疫", "917.2")
        case "29.self":
            check("按同名调整只限对方，己方絮飞应留场", ["11"], units(p), "版本", "同名调整适用系列待核")
            check("按本图全场可选，己方絮飞可置底", [[], ["11"]], [units(p), ids(p, "deck")[-1:]], "版本", "原图")
        case "35.protect":
            check("对方恰有5费卡时，剑战虎能否成为火种的对象", False, "剑战虎" in text, "免疫", "831.1")
            check("剑战虎保有强化后的完整攻防", "7/7", stats(q, "35"), "门槛", "817.1")
        case "39.skill" | "41.skill" | "48.skill":
            check("法拉度的战魂起动不能降低免疫目标的攻防或令其离场", stats(b, code), stats(q, code), "免疫", "831.1")
        case "43.choice":
            check("可选择第二个目标且不伤及公主", [["43"], ["21"], "2/8"],
                  [ids(p, "removed"), g1, stats(q, "12")], "选择")
            explicit_target("且风")
        case "51.mixed":
            check("能选择攻击区，不应列出防守区", [True, False], ["絮飞" in text, "且风" in text], "选择")
            check("选中絮飞后仅其攻防减少", ["0/2", "5/4"], [stats(q, "11"), stats(q, "21")])
            explicit_target("絮飞")
        case "53.only":
            check("空场也须先把五张战魂置底", [sorted(ids(a, "grave")), ["53"], 27],
                  [sorted(ids(p, "deck")[-5:]), g0, p["hp"]], "时点", "826.1")
        case "54.limit":
            check("使用中的恰4费战魂可响应并破坏，不能进场", [True, ["51"], [], ["54"]],
                  [counter("封恸"), g0, units(p), g1], "连锁", "817.1、304.3")
        case "55.own" | "56.own":
            check("反制己方火种后，无伤害且没有抽牌", [30, [], 0], [q["hp"], p0, drawn], "连锁")
            check("己方火种按选择送墓或移出", [["10", "55"], []] if code == "55" else [["56"], ["10"]],
                  [sorted(g0), ids(p, "removed")], "连锁")
        case "61.resist" | "62.resist" | "64.resist" | "65.resist":
            check("抗3战魂未被对方3费魔法移回手牌", [[code], []], [units(q), p1], "免疫", "917.2")
        case "65.own":
            check("抗3不阻挡己方上升气流", [[], ["65"]], [units(p), p0], "免疫", "917.2")
        case "70.deploy":
            check("无龙且只有五颗法力，普通部署失败", [["70"], ["07"]], [p0, units(p)], "门槛")
        case "77.exact":
            check("1血且牌库恰好抽完，尚未落败", [1, ["13", "24"], [], False], [p["hp"], p0, ids(p, "deck"), after["over"]], "胜负", "103.1–2")
        case "78.three":
            check("牌库恰有三张，第三张到手且仍可继续", [["13"], [], False], [p0, ids(p, "deck"), after["over"]], "胜负", "103.2")
        case "82.wind":
            check("只具风属性的雨艺不能取回，也不能抽牌", [[], ["20"]], [p0, g0], "合法性", "826.1")
        case "83.empty":
            check("未放置王，不得把萤火虫移走", [["83", "07"], []], [units(p), p0], "合法性")
        case "10.color" | "10-SP37.color":
            check("两颗水不满足火1无1，原牌留手且没有伤害或抽牌", [[code], 30, 0], [p0, q["hp"], drawn], "门槛")
        case "35.none" | "35.ally" | "35.magic":
            check("只看对方场上的卡，合计5费的持续魔法也能满足条件",
                  "7/7" if key == "35.magic" else "5/5", stats(p, "35"), "门槛", "817.1")
        case "40.one":
            check("第六张为审判时，可取回且不带走第七张业火", [["41"], 6], [p0, len(ids(p, "deck"))], "选择", "832.1")
        case "40.two":
            check("顶六仅制裁、审判两张天启，选择两张应可同时入手",
                  ["39", "41"], sorted(p0), "选择", "832.1")
        case "60.short":
            check("场上没有原形，只有变幻费用不能普通部署", [[], ["60"]], [units(p), p0], "门槛")
        case "60.paid":
            check("普通门槛暗2无4，部署后为6/5且不消耗法力石",
                  [["60"], "6/5", 6], [units(p), stats(p, "60"), len(ids(p, "stone"))], "门槛")
        case "67.low" | "67.exact" | "67.high":
            expect = {"67.low": [[], ["18"]], "67.exact": [["53"], []], "67.high": [["75"], []]}
            caption = {"67.low": "同号实拍4以上，唯一的3费魔法应留墓", "67.exact": "仅4费魔法，允许取回",
                       "67.high": "同号实拍4以上，唯一的5费魔法应回手"}
            check(caption[key], expect[key], [p0, g0], "选择" if key == "67.exact" else "版本", "817.1")
        case "09.same":
            choices = [x for x in buttons if "魔力种子" in x]
            check("可按位置区分两张同号魔力种子", True, len(set(choices)) == 2, "选择")
            check("破坏一张，另一张留场，抽一", [["38"], ["38"], ["07"]], [g1, ids(q, "magic"), p0])
        case "09.own":
            check("只有己方有2费魔法，不能使用", [["09"], ["38"], 0], [p0, ids(p, "magic"), drawn], "合法性")
        case "09.empty":
            check("先破坏对方的魔法，再因抽空判负", [["38"], True, 1], [g1, after["over"], after["winner"]],
                  "胜负", "103.2、826.1")
        case "52.reverse" | "52.third" | "52.same" | "52.two" | "52.last":
            order = {"52.reverse": (["24"], ["34", "13", "07"]), "52.third": (["13"], ["34", "24", "07"]),
                     "52.same": (["24"], ["34", "10", "10"]), "52.two": (["24"], ["07"]), "52.last": (["24"], [])}
            take, deck = order[key]
            check("入手牌、牌库顶至底顺序和是否终局", [take, deck, False], [p0, ids(p, "deck"), after["over"]],
                  "选择", "G1-52 原图")
        case "52.twin" | "52.flip":
            check("取走第一张后，阿蛮在顶，两种印号的火种都在底", [["24"], ["34"], ["10", "10-SP37"]],
                  [p0, ids(p, "deck")[:-2], sorted(ids(p, "deck")[-2:])], "选择")
            # 此处比较两个不同编号，现有客户端的费用分别为2与0。牌库中的先后可改变下次抽到的门槛。
            # 同一编号重复两次的对照是 52.same。如替换选择控件，应另核对是否能分别执行正序、逆序。
            options = [o for m in effects for o in m["options"] if o.count("火种") == 2]
            check("两张火种的印号不同，应能分别指定两种回底次序", 2, len(set(options)), "组合", "G1-52 任意顺序")
        case "78.one" | "78.zero":
            check("前段未完成，不执行抽一，己方仍在局中", [[], [], ["13", "78"] if key == "78.one" else ["78"], False],
                  [p0, ids(p, "deck"), g0, after["over"]], "时点", "825.1、826.1–2")
        case _:
            raise KeyError("缺少判据 " + key)
    return results


def load_ui(folder, name):
    record = json.loads((Path(folder) / f"ui-{name}.json").read_text(encoding="utf-8"))
    if record["trial"] != name or record["id"] != name.partition(".")[0]:
        raise ValueError(f"试次不匹配 {name}")
    if record["issues"] or record["resolving"] or record["windows_open"] or record["after"]["chain"]:
        raise RuntimeError(f"需检查操作是否完整 {name} {record['issues']}")
    if not record["hits"] or [h[0] for h in record["hits"]] != [s for s in record["steps"] if "无对应操作" not in s and s != "无变幻按钮"]:
        raise ValueError(f"输入轨迹不完整 {name}")
    return record
