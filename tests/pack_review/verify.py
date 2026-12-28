#!/usr/bin/env python3
"""只读回放记录。通用断言检验开局、触摸、HUD、结算，特定场景另核卡文预期。"""
import argparse
from collections import Counter
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent


def ids(cards):
    return [v["id"] for v in cards]


def units(side):
    return [(v["id"],v["ap"],v["dp"]) for v in side["units"]]


def universal(d, check):
    """UI 与局面各自独立读取。条件未满足或仅查看不计为卡片效果通过。"""
    finish = d["after"]
    check("无越界、禁用按钮或窗口超时", [], d["issues"])
    check("命中屏内控件", True, bool(d["hits"]) and all(h[-1] for h in d["hits"]))
    check("结算结束，无选择或优先权悬留", [False, False, -1, 0, 0],
          [d["resolving"],d["windows_open"],finish["priority"],finish["chain"],finish["pending"]])
    check("最后一张快照未漂移", True, d["moments"][-1] == finish)
    check("HUD 帧数", len(d["moments"]), len(d["hud"]))
    for i,(m,h) in enumerate(zip(d["moments"],d["hud"]),1):
        ss = m["sides"]
        check(f"第{i}步 双方生命与手牌张数", [[str(p["hp"]) for p in ss],len(ss[0]["hand"])],
              [h["hp"], h["hands"]])
        actual = [(v["p"],v["zone"],v["id"],v["ap"],v["dp"]) for v in h["board"] if v["visible"]]
        expected = [(n,v["zone"],v["id"],v["ap"],v["dp"]) for n,s in enumerate(ss) for v in s["units"]]
        check(f"第{i}步 战位、卡号与攻防", sorted(expected),sorted(actual))
    if d["trial"].endswith(".base"):
        p = d["before"]["sides"][0]
        check("指定印号已布置", [d["id"]], p["hand"]+p["extra"])
        if p["extra"]:
            check("额外区选中对应印号",d["id"],d.get("pile","").split(" ")[0])
            check("检查额外区后已返回",False,d.get("pile_open",False))
        else:
            check("手牌详情选中对应印号",d["id"],d["inspected"][0]["id"] if d["inspected"] else None)
            check("详情有卡图",True,bool(d["inspected"]) and d["inspected"][0]["art"])


def classify(d):
    p = d["after"]["sides"][0]
    c = d["id"]
    if not d["trial"].endswith(".base"):
        return "专项"
    if c in ids(p["units"]): return "部署入场"
    if c in p["magic"]: return "置入魔法区"
    if p["formation"] == c: return "放置阵型"
    if any(c in u["arms"]+u["enchant"]+u["mount"] for side in d["after"]["sides"] for u in side["units"]):
        return "结界或搭载"
    if c in p["extra"]: return "查看额外区"
    if c in p["hand"]:
        return "出手后回手" if any(x["chain"] for x in d["menus"]) else "未出手"
    if c in p["grave"]: return "进入墓地"
    if c in p["stone"]: return "放入法力区"
    if c in p["removed"]: return "移出游戏"
    if c in p["deck"]: return "回到卡组"
    return "其他去向"


def specific(d, check):
    k = d["trial"]
    a = d["after"]
    p,q = a["sides"]
    first = d["moments"][0]["sides"][0]
    initial = d["before"]["sides"][0]
    u = p["units"]
    cards = ids(u)
    enemy = ids(q["units"])
    menus = [x for x in d["menus"] if x["kind"]=="效果"]
    choices = [m["options"] for m in menus]
    chosen = [m["pick"] for m in menus]

    def attach(host,card,ap,dp,other=()):
        check("宿主印号、攻防与结界", [(host,ap,dp,[card])],
              [(v["id"],v["ap"],v["dp"],v["enchant"]) for v in u])
        check("不占魔法区",list(other),p["magic"])

    def blocked(reason):
        check("查看原因按钮", True,"查看原因" in d["hand_commands"] and "施放魔法" not in d["hand_commands"])
        check("显示拒绝原因",True,reason in d["log"])
        check("未入链，局面不变",[[],True],[d["menus"],a == d["before"]])

    match k:
        case "M3-97.enchant":
            counters = [m["pick"] for m in menus if m["pick"].startswith("无效起动")]
            check("响应方看到对方战位与对应结界",
                  ["无效起动 · 连锁1 · 对方攻1 · 结界1 · 愤怒的爪痕"], counters)
            check("结界回顶，宿主及攻击对象仍在场",
                  [["G1-79"], ["G1-63"], ["G1-11"]], [p["deck"][:1], cards, enemy])
        case "G1-04.elder":
            pool = [n for n in choices if "展示入手" in str(n)]
            check("顶十筛选两位长老，取第二位后只移走该牌", [True,False,["G2-46"],11],
                  [len(pool)>0 and len(pool[0])==2,"第11张" in str(choices),p["hand"],len(p["deck"])])
            check("看到候选后不允许重新零选",False,"选定0张" in str(choices))
        case "G1-04.decline":
            check("先拒绝检视，手牌不变且卡组不洗切",[[],initial["deck"],True],
                  [p["hand"],p["deck"],"不发动" in str(chosen)])
        case "G1-08.mount":
            check("先放置后搭载，回合结束仅移走乘员",[["G1-13"],["G1-15"],[],["G1-13"],1],
                  [d["moments"][1]["sides"][0]["units"][0]["mount"],cards,u[0]["mount"],p["removed"],a["active"]])
        case "G1-08.dragon":
            check("柏骥不受延迟移动", [["G1-01"],[],1],[cards,p["removed"],a["active"]])
        case "G1-12.cost"|"G1-12.side":
            paid = k.endswith(".cost")
            check("无效起动且不能退还费用" if paid else "侧栏传递起动来源，辰破坏它",
                  [[],["G1-69" if paid else "G1-65"],["G1-12"],["G1-07"] if paid else [],True],
                  [cards,p["grave"],q["grave"],q["hand"],"无效" in str(chosen)])
        case "G1-18.double":
            check("两格各起动一次，逆序结算，抽四张", [[],["G1-18"]*2,["G1-07","G1-13","G1-21","G1-24"],2],
                  [p["magic"],p["grave"],p["hand"],max((m["chain"] for m in d["menus"]),default=0)])
            check("第二格先结算",True,0<=d["log"].find("连锁结算 2")<d["log"].find("连锁结算 1"))
        case "G1-22.direct":
            check("雨艺不受火种伤害，弃紫风，抽一张",[[("G1-20",2,4),("G1-07",1,1)],["G1-22","G1-10"],["G1-07"]],
                  [units(p),p["grave"],p["hand"]])
        case "G1-37.bonus":
            attach("G1-34","G1-37",6,6)
            check("突袭溢出五点并抽一张",[25,["G1-07"],["G1-07"]],[q["hp"],q["grave"],p["hand"]])
        case "M1-117.rider1"|"M1-117.rider2":
            seat = int(k[-1])
            both = [["M1-121"],["M1-121"]]
            check("两张盾各有宿主",both,d["moments"][1]["sides"][0]["units"][0].get("rider_enchant",[]))
            check("两份盾与风眼都已使用", [], p["hand"])
            if len(choices) < 3:
                check("两次结界与移回卡组底均提供选择",3,len(choices))
                return
            check("菜单区分两份同名结界", [True,True,True],
                  ["乘员1" in str(choices[-1]),"乘员2" in str(choices[-1]),"乘员"+str(seat) in chosen[-1]])
            left = [["M1-121"],["M1-121"]]
            left[seat-1] = []
            check("只将所选乘员的盾回底，另一份保留",[left,["G1-50","G1-50"],"M1-121"],
                  [u[0]["rider_enchant"],u[0]["mount"],p["deck"][-1]])

        case "G1-46.key":
            check("先结界，奥迦破坏神键，原宿主仍在", [["G2-212"],["M1-65","G1-46"],[],["G2-212"]],
                  [first["units"][0]["enchant"],cards,u[0]["enchant"],p["grave"]])
            check("四点不可防止，铳另两点受护盾三防止",[[("G1-42",4,1)],True,True],
                  [units(q),"4点神圣伤害" in str(chosen),"神圣伤害2" in str(chosen)])
        case "G1-47.same":
            check("第二格起动，移出墓地一张，杰克回手，两张失去墓地增益",
                  [[("G1-47",1,1)]*2,["G1-47"],["G1-13"],[]],[units(p),p["removed"],q["hand"],enemy])
        case "G1-47.counter":
            check("同印第二格单独被破坏，第一格仍在",[[("G1-47",3,3)],"攻1",["G1-47"]*2,[],["G1-13"],["G1-12"]],
                  [units(p),u[0]["zone"],p["grave"],p["removed"],enemy,q["grave"]])
        case "G1-50.foreign":
            check("破坏瞬间不占原格，不允许选择刚破坏的圣灵",[False,False],
                  ["攻击区1" in str(choices[0]),"法拉度" in str(choices[-1])])
            check("置入敌方墓地卡，法力增加，防二有白玫瑰", [["G1-50"],"防2",initial["stone"]+["G1-13"],["G1-07","G1-51"],["M1-77"]],
                  [cards,u[0]["zone"],p["stone"],p["grave"],q["grave"]])
        case "G1-50.sequence":
            check("置石在先，柏骥八点伤害在后",[True,True,True],
                  ["防守区2" in chosen[0],"置入法力区" in chosen[1],"白玫瑰" in chosen[2] and "8点" in chosen[2]])
            check("白玫瑰再次被击破，石保留", [[],["G1-51","G1-50"],initial["stone"]+["G1-07"]],[cards,p["grave"],p["stone"]])
        case "G1-79.boat":
            check("爪痕在乘员下方，从载具起动", [["G2-50"],["G1-63"],[("G1-11",2,2)],[]],
                  [cards,u[0]["mount"],units(q),p["magic"]])
        case "G1-79.panel":
            attach("G1-63","G1-79",3,2)
            check("魔法起动击破萤火虫并抽一张",[["G1-07"],["G1-07"],True],[q["grave"],p["hand"],"侧栏" in str(d["steps"])])
        case "G1-83.mounted":
            check("乘员回手后正常检索顶六", [["G1-83"],["G2-50","G1-05"],[],["G1-83","G1-06"]],
                  [d["moments"][1]["sides"][0]["units"][0]["mount"],cards,u[0]["mount"],p["hand"]])
        case "G2-155.keep":
            check("回收其他吸血鬼，自身获得本回合加值",[[("G2-155",5,5)],["G1-68"]],[units(p),p["hand"]])
        case "G2-155.self":
            check("触发后自己回手，保留已部署事实",[[],["G2-155"],True,True],[cards,p["hand"],p["summoned"],"移回手牌" in str(chosen)])
        case "G2-218.guard":
            check("两侧均可选，防守者回手", [True,True,[],["M2-55","M3-07"],["G2-218"]],
                  ["我方防1" in str(choices),"对方攻1" in str(choices),enemy,q["hand"],q["grave"]])
            check("对象不合法后按503.7.b重新选择，仅剩玩家，杰克直击后抽牌",[29,["G1-07"]],[q["hp"],p["hand"]])
        case "G1-08.timing":
            check("宣言时不列手牌",False,"柏骥" in str(choices[0]))
            check("结算时只列柏骥的六个位置",[6,True],[len(choices[1]),all("柏骥" in v for v in choices[1])])
            check("置入与留手", [["G1-01"],["G1-21","G1-15"]],[cards,p["hand"]])
        case "G1-10.print"|"G1-10-SP37.print":
            check("双印号各自入墓，造成一点并抽一张",[d["id"],[d["id"]],29,["G1-07"]],
                  [d["inspected"][0]["id"],p["grave"],q["hp"],p["hand"]])
            check("门槛合计二且有火",[2,True],[len(p["mana"]),0 in p["mana"]])
        case "G1-17.token"|"G1-66.token":
            token = "TOKEN-MIMIC" if "66" in k else "TOKEN-WATER-DRAGON"
            check("新指示物能显示名称和4/4",[(token,4,4,True)],
                  [(x["id"],x["ap"],x["dp"],bool(x["name"])) for x in u if x["id"].startswith("TOKEN-")])
        case "G1-19.attach":
            attach("G1-13","G1-19",1,2,["G1-18","G1-26","G1-38"])
            check("魔法区满仍结界并抽一张",["G1-07"],p["hand"])
        case "G1-19.vehicle":
            attach("G1-15","G1-19",1,4)
            check("结界载具也抽一张",["G1-07"],p["hand"])
        case "G1-19.bounce":
            check("第一步在杰克下方",["G1-19"],first["units"][0]["enchant"])
            check("抽到的卡、迷彩和宿主都在手中",["G1-07","G1-13","G1-19"],sorted(p["hand"]))
            check("原战位和魔法区均为空",[],cards+p["magic"])
        case "G1-22.legal":
            cmds = d["inspected"][0]["commands"]
            check("手牌起动只列雨艺",[1,True,False],[len(cmds),"雨艺" in str(cmds),"萤火虫" in str(cmds)])
            check("舍弃后防止火种伤害",[["G1-22","G1-10"],4,True],[p["grave"],u[0]["dp"],"雨艺" in chosen[-1]])
        case "G1-29.self":
            blocked("需要对方")
        case "G1-29.other":
            check("对方三费絮飞到底", [[], "G1-11"],[enemy,q["deck"][-1]])
        case "G1-37.stack":
            attach("G1-34","G1-37",6,6)
            check("直击六点并抽牌",[24,["G1-07"]],[q["hp"],p["hand"]])
        case "G1-37.expiry":
            attach("G1-21","G1-37",7,6)
            check("换回合仍有效",1,a["active"])
        case "G1-58.scar":
            attach("G1-58","G1-79",8,6)
            check("墓地减去爪痕",[],p["grave"])
        case "G1-72.attach"|"G1-73.attach"|"G1-74.attach":
            attach("G1-64",d["id"],*{"G1-72":(3,5),"G1-73":(5,3),"G1-74":(3,3)}[d["id"]])
            if k.startswith("G1-73"): check("换回合保留先攻",[1,True],[a["active"],u[0]["first"]])
        case "G1-79.kill"|"G1-79.skill":
            attach("G1-63","G1-79",3,2)
            if k.endswith(".kill"): check("击破、溢出伤害与抽牌",[["G1-07"],28,["G1-07"]],[q["grave"],q["hp"],p["hand"]])
            else:
                check("从宿主点起动",[True,True,2],["愤怒的爪痕" in chosen[-1],"絮飞" in chosen[-1],q["units"][0]["dp"]])
        case "G1-83.king":
            check("指定王，回合末由复制者回手再检视", [True,"END_EFFECTS",["G1-05"],["G1-83","G1-06"]],
                  ["辰轩" in chosen[0],menus[-1]["phase"],cards,p["hand"]])
        case "S1-01.shift":
            check("变幻后保留一枚战斗修正指示物",["+1/+1"],u[0]["marks"])
            check("原形回手，跨回合仍为5/4",[[("S1-01",5,4)],1,["S1-03"]],[units(p),a["active"],p["hand"]])
        case "S1-02.deploy"|"S1-02.shift":
            check("新形态4/4",[("S1-02",4,4)],units(p))
            if k.endswith("shift"):
                check("变幻不触发使用进场",[["S1-03"],["G1-18"],[]],[p["hand"],q["magic"],q["hand"]])
            else:
                check("只移动魔法不移动战魂",[[],["G1-18"],["G1-13"]],[q["magic"],q["hand"],enemy])
        case "S1-03.wing":
            check("降攻得飞翔",[3,3,True],[u[0]["ap"],u[0]["dp"],u[0]["flying"]])
            check("项目护卫规则仍挡直击",[30,0],[q["hp"],u[0]["attacks"]])
        case "S1-03.reduce":
            check("火种点鸟，伤害降至零仍抽一张",[True,3,["G1-07"]],["神速之鹰" in chosen[0],u[0]["dp"],p["hand"]])
        case "S1-04.aura":
            check("跨回合只提升鸟战魂",[[("S1-03",5,3),("G1-13",1,2)],1,["S1-04"]],[units(p),a["active"],p["magic"]])
        case "S1-05.search"|"S2-03.search":
            wanted = ["S1-03","S1-01"] if k.startswith("S1") else ["S2-02","S2-06"]
            check("按顺序展示入手",wanted,p["hand"])
            check("检视后仅有两个合规对象，不能再选零张", [2,False],[len(choices[1]),"选定0张" in str(choices[1])])
            check("第六张不进入选项",False,("第6张" in str(choices)))
            check("剩余卡均在卡组",sorted(initial["deck"]),sorted(p["deck"]+p["hand"]))
        case "S1-06.draw":
            check("摸卡窗口发动",True,any("撼地暴风" in m["pick"] and m["phase"]=="TURN_START" for m in d["menus"]))
            check("双方战魂回手，载具留场",[["G1-07"],["G1-11","G1-13"],["M1-25"],["M1-24"]],
                  [p["hand"],sorted(q["hand"]),cards,enemy])
            check("只通常摸一张",initial["deck"][1:],p["deck"])
        case "S1-06.action":
            blocked("摸卡阶段")
        case "S2-01.battle":
            check("防守区作战及反击",[("S2-01",4,4),1,"防1",4],[units(p)[0],u[0]["attacks"],u[0]["zone"],q["units"][0]["dp"]])
        case "S2-01.stay":
            check("守卫长不可选，己方可回手", [False,["S2-01"],["G1-13"]],["巨石守卫长" in str(choices),enemy,p["hand"]])
        case "S2-02.repeat":
            check("土蜘蛛抽牌且不占战魂次数",[False,["G1-07","G1-13"]],[first["summoned"],first["hand"]])
            check("再使用萤火虫才占次数",[True,["S2-02","G1-07"],["G1-13"]],[p["summoned"],cards,p["hand"]])
        case "S2-04.rock":
            check("己方只破坏岩石",[["G1-07"],["S2-02","S2-04"]],[cards,p["grave"]])
            check("受伤不移除，载具不受伤",[1,[("G1-12",2,5),("M1-25",7,7)],["G1-13"]],
                  [a["active"],units(q),q["grave"]])
        case "S2-05.guard":
            check("只提升防守区岩石",[[3,4,True],[1,2,False]],
                  [[i["ap"],i["dp"],i["can_defend"]] for i in u])
            check("从防守区直击三点", [27,"防1",1],[q["hp"],u[0]["zone"],u[0]["attacks"]])
        case "S2-05.draw":
            check("破坏后抽牌并撤销加成",[[],["S2-05"],["G1-07"],3,False],
                  [p["magic"],p["grave"],p["hand"],u[0]["dp"],u[0]["can_defend"]])
        case "S2-06.arm":
            check("结界对方武装并获得加成",[[],["M1-97"],4,4],[enemy,u[0]["arms"],u[0]["ap"],u[0]["dp"]])
        case "S3-01.bottom":
            check("只可选最低费用且可放弃",[2,True,True],[len(choices[0]),"萤火虫" in chosen[0],"不发动" in str(choices)])
            check("回卡组底，其他未动",[26,["G1-13","G1-11"],"G1-07"],[q["hp"],enemy,q["deck"][-1]])
        case "S3-01.mute":
            check("神速在场，鸟加成消失",[5,4,["S1-04"]],[initial["units"][0]["ap"],u[0]["ap"],p["magic"]])
        case "S3-02.grow":
            check("由3/3到4/4，换回合恢复3/3",[3,4,4,3,3,1],
                  [initial["units"][0]["ap"],first["units"][0]["ap"],first["units"][0]["dp"],u[0]["ap"],u[0]["dp"],a["active"]])
        case "S3-03.hand":
            check("不足四费，达菲罗斯留手", [[],["S3-03","G1-24"]],[cards,p["hand"]])
        case "S3-03.place":
            check("四费魔法结算后允许放置",[["S3-03"],["S1-01"],True,False],
                  [cards,p["hand"],"达菲罗斯" in chosen[-1],p["summoned"]])
        case "S3-04.count":
            check("自身成功入场取得一个灵能", [["S3-04"],{"0":1}],[p["magic"],p["counters"]])
        case "S3-04.search":
            # 零计数可以随实体序号清理，不要求保留一个值为 0 的空槽。
            check("场上失效下仍移除三个灵能",[{"0":3},0,["S3-01"]],
                  [initial["counters"],p["counters"].get("0",0),cards])
            check("只找第七张，排除第八张",[["S3-02"],True,False],[p["hand"],"第7张" in chosen[-1],"第8张" in str(choices)])
        case "S3-05.tax":
            blocked("法力总数")
            check("详情展示调整后的门槛和原卡面",True,"卡面费用" in d["inspected"][0]["text"])
        case "S3-05.offset":
            check("两位座天使抵消两点，火种结算",[2,29,["G1-10"],["G1-07"]],
                  [len(p["mana"]),q["hp"],p["grave"],p["hand"]])
        case "S3-06.board":
            check("可搭载圣灵，排除海底人",[["G1-50"],["S3-06","G1-13"],False],[u[0]["mount"],cards,"杰克" in str(choices)])
        case "S3-06.release":
            check("分别放置两名乘员", [["G1-51"],[],["S3-06","G1-50","G1-51"]],
                  [first["units"][0]["mount"],u[0]["mount"],cards])
        case "S3-06.shield":
            check("保护生效且保留乘员",[True,["G1-50"]],[u[0]["untargetable_magic"],u[0]["mount"]])
        case _:
            raise ValueError(f"尚未登记专项预期 {k}")


def verify(d):
    checks = []
    def check(label,want,got):
        checks.append({"test":label,"want":want,"got":got,"ok":want==got})
    try:
        universal(d,check)
        if not d["trial"].endswith(".base") and (d["id"].split("-")[0] in ("S1","S2","S3","G1") or
                d["trial"] in ("M1-117.rider1","M1-117.rider2","G2-155.keep","G2-155.self","G2-218.guard","M3-97.enchant")):
            specific(d,check)
    except (KeyError,IndexError,ValueError,TypeError) as e:
        check("记录完整，具备判断所需字段",True,str(e))
    return {"trial":d["trial"], "id":d["id"],"observation":classify(d),"checks":checks,
            "ok":bool(checks) and all(c["ok"] for c in checks)}


def load_traces(folder):
    paths = sorted(folder.glob("run-*/ui-*.json"))
    traces = {}
    for path in paths:
        d = json.loads(path.read_text())
        if d["trial"] in traces: raise ValueError("重复试次 "+d["trial"])
        traces[d["trial"]] = d
    expected = [row.split("|")[0] for row in (folder/"all.psv").read_text().splitlines()[1:]]
    assert sorted(expected)==sorted(traces), "实录与本批清单不一致"
    return traces


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("folder",type=Path)
    ap.add_argument("--out",type=Path)
    ns = ap.parse_args()
    data = [verify(row) for row in load_traces(ns.folder).values()]
    status = json.loads((ns.folder/"status.json").read_text())
    bad = [row for row in data if not row["ok"]]
    print(f'{len(data)} 场，{sum(len(row["checks"]) for row in data)} 项，异常 {len(bad)} 场，进程异常 {status["failed_groups"]} 组')
    print(dict(Counter(x["observation"] for x in data)))
    for row in bad[:20]:
        for item in row["checks"]:
            if not item["ok"]: print(row["trial"],item["test"],str(item["want"])[:130],str(item["got"])[:130])
    if ns.out: ns.out.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n")
    raise SystemExit(int(bool(bad or status["failed_groups"])))


if __name__=="__main__":
    main()
