"""Install verified Alpha cards using the JPEGs rendered by import_pdf_archive.py."""
import json, shutil, sys
from pathlib import Path

out = Path(__file__).resolve().parents[1]
pdf = Path(sys.argv[1])
cards = []
for number in ('M2-52', 'G2-117', 'M2-93', 'G2-213'):
    alpha = number in ('M2-52', 'G2-117')
    cards.append(dict(id=number, source=number+'.pdf',
        name='执刃—阿尔法' if alpha else '神键—盾',
        type='战魂' if alpha else '持续魔法', element='光',
        cost={'光':2,'无':1} if alpha else {'光':1,'无':2},
        ap=2 if alpha else None, dp=4 if alpha else None,
        traits=['人类','神眷'] if alpha else ['结界','神键'],
        effect='瞬间\n触发 此卡进场时，可以把我方墓地中一张特征『神键』的魔法移回手牌，然后，抽一张牌。' if alpha else
        '瞬间 持续 防守\n结界于我方场上一张特征『神眷』的战魂。\n自动 此卡结界的战魂得到+1/+1。\n触发 此卡从场上送往墓地时，治疗我方玩家3点伤害。'))
    shutil.copyfile(pdf/(number+'.jpg'), out/'assets/prints'/(number+'.jpg'))
for code,name,color,ap,dp,traits,effect in [
    ('M2-13','黄道卫士—卡斯托尔','水',4,5,['英灵'],'瞬间 防守 无3变幻「黄道卫士」\n自动 防止我方场上所有名称含有「黄道卫士」的战魂将受到的所有特殊伤害。'),
    ('M11-01','银色杀星—小红帽','火',3,3,['幻典战灵','童话'],'场上唯一 瞬间\n触发 火2 此卡进场时，可以对对方防守区的一张战魂或载具造成5点火焰伤害。')]:
    cards.append(dict(id=code,source=code+'.pdf',name=name,type='战魂',element=color,
        cost={color:2,'无':3 if color=='水' else 1},ap=ap,dp=dp,traits=traits,effect=effect))
    shutil.copyfile(pdf/(code+'.jpg'),out/'assets/prints'/(code+'.jpg'))

# IDs follow the PDF filename; some archival G2 scans have a different footer.
for ids,name,kind,color,cost,stats,traits,text in [
    (['M2-66','G2-136'],'黄道卫士—波里克斯','战魂','暗',{'暗':2,'无':3},(5,4),['英灵','战士'],
     '突袭 无3变幻「黄道卫士」\n起动1 水1 把此卡移出游戏，然后，把对方场上一张合计法力费用5以下的战魂移出游戏。'),
    (['G2-42'],'黄道卫士—珀尔塞福涅','战魂','水',{'水':2,'无':1},(2,4),['英灵'],
     '防守 无2变幻「黄道卫士」\n触发 此卡进场时，可以治疗一位玩家或场上的一张战魂3点伤害。'),
    (['M2-94','G2-211'],'神键—矛','持续魔法','光',{'光':1,'无':2},(None,None),['结界','神键'],
     '瞬间 持续 突袭\n结界于我方场上一张特征「神眷」的战魂。\n自动 此卡结界的战魂得到+1/+1。\n触发 此卡从场上送往墓地时，抽一张牌。'),
    (['G2-142'],'潜藏烈爪','战魂','暗',{'暗':1},(1,2),['狼人','烈爪','赤月'],
     '暗1无1变幻「烈爪」\n触发 此卡因变幻效果进场时，抽一张牌。')]:
    for code in ids:
        cards.append(dict(id=code,source=code+'.pdf',name=name,type=kind,element=color,
                          cost=cost,ap=stats[0],dp=stats[1],traits=traits,effect=text))
        shutil.copyfile(pdf/(code+'.jpg'),out/'assets/prints'/(code+'.jpg'))
(out/'data/cards/expansion.json').write_text(json.dumps(cards,ensure_ascii=False,indent=2)+'\n')
