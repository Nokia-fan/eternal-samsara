"""Generate the game catalog and textures from verified, offline PDF previews."""
import base64
import json
import os
from pathlib import Path

from pdf_card_art import export_print_webps
import reviewed_prints

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT/'assets'/'prints'
ART.mkdir(parents=True, exist_ok=True)
M8_STATS = """
1104 1104 1104 3455 24
24 2346 1233 2235 2226
2253 2243 2456 2344 3467
2363 4476 2106 3445 2477
2436 2234 2467 2355 1233
2244 2243 4458 1104 1104
1104 3545 4466 2106 2336
2347 2444 2436 2465 1122
1122 1122 3577 2244 2235
2455 2466 2463 2347 44313
2457 1131 1131 1122 3567
2106 24312 2335 2438 2445
4457 2454 2243 2235 2355
11 23 23 10 20
12 10 20 12 11
24 24 24 12 21
11 11 11 11 12
20 11 24 24 24
12 23 23 23 24
20 0203 0203 02 01
""".split()
# Only intrinsic keywords. Never infer an ability from a mention in another effect.
M8_TEXT = {
    1:'「轩辕星轮」唯一 瞬间 火1变幻「轩辕星轮」',
    2:'「轩辕星轮」唯一 瞬间 火1变幻「轩辕星轮」',
    3:'「轩辕星轮」唯一 瞬间 火1变幻「轩辕星轮」',
    4:'「天魁」唯一 先攻\n规则 此卡不会失去战斗修正和效果。\n触发 此卡离场时，若我方没有四张以上的法力石，则可以把我方墓地中的最多二张卡牌放置进我方法力区。',
    5:'「星武拟态」唯一 突袭 「S·E·R·S」限定\n自动 此组群免疫对方的起动式效果。\n起动1 在我方场上一张名称含有「天魁」的战魂上放置一个+2/+2的指示物。',
    6:'「星武拟态」唯一 飞翔 「S·E·R·S」限定\n自动 防止具有特殊能力「飞翔」的卡牌对此组群造成的所有伤害。\n起动1 对方场上的一张战魂本回合得到特殊能力「飞翔」。',
    7:'场上唯一 突袭\n起动1 若我方场上存在「昼」，则对一位玩家造成5点火焰伤害。\n起动1 若我方场上存在「夜」，则对一张战魂造成2点冰霜伤害，受到此伤害的战魂本回合不能进行攻击。',
    8:'场上唯一 瞬间 闪现 「昼夜行者」限定\n触发4 此卡进场时，可以把我方手牌中一张攻击力4以下、特征「昼夜行者」的战魂放置进我方防区。然后，抽三张牌。若我方法力石数量比对方少则此效果支付的无属性法力-1。',
    8:'场上唯一 瞬间 闪现',16:'场上唯一 瞬间 突袭',18:'「F·R」唯一 瞬间',20:'「高长恭」唯一 先攻',
    22:'「扁鹊」唯一 瞬间 防守',24:'场上唯一 瞬间 突袭 进击',25:'场上唯一 瞬间 飞翔',
    26:'场上唯一 先攻 魔法抗性(4)',27:'场上唯一 瞬间 防守 再生(4)',34:'「F·R」唯一 瞬间',
    35:'「杨排风」唯一 先攻 瞬间',36:'「扑朔迷离」唯一 先攻 防守',44:'场上唯一 瞬间 进击',
    46:'「扬上尉」唯一 突袭 魔法抗性(4)',47:'场上唯一 突袭',48:'场上唯一 瞬间 先攻',49:'场上唯一 先攻',
    50:'场上唯一 进击 防守 虔诚',56:'「F·R」唯一 瞬间',59:'场上唯一 防守',60:'场上唯一 突袭 先攻',
    7:'场上唯一 突袭', 9:'场上唯一 闪现', 10:'场上唯一 瞬间 防守 再生(2)',
    11:'场上唯一 瞬间 突袭', 12:'场上唯一 瞬间 先攻',13:'场上唯一 突袭',
    14:'场上唯一 瞬间',15:'场上唯一 突袭',17:'场上唯一',
    19:'「岳飞」唯一 先攻 突袭', 21:'「佘太君」唯一 防守',23:'「佘太君」唯一 先攻 突袭 额外构筑',
    28:'场上唯一 防守',29:'「诸葛静」唯一 闪现 瞬间',30:'「诸葛静」唯一 瞬间',
    31:'「诸葛静」唯一 瞬间',
    32:'「天机」唯一 进击 防守 护盾(3)\n起动1 抽一张牌。\n起动2 把我方手牌中一张特征「天机」专用的魔法放置进我方魔法区。',
    33:'场上唯一 飞翔 防守',37:'「程咬金」唯一 突袭 进击',38:'「鲁班」唯一 突袭 防守 进击',
    39:'场上唯一 进击',40:'「项菲」唯一 瞬间 闪现 先攻',41:'「项菲」唯一 瞬间 闪现 先攻',42:'「项菲」唯一 瞬间 闪现 先攻',
    43:'「七杀」唯一 突袭 进击 魔法抗性(5)\n规则 把我方手牌和我方墓地中的总共二张魔法移出游戏，把我方墓地中特征「七杀」专用的魔法移回手牌。',
    45:'场上唯一 瞬间 防守',51:'场上唯一 突袭 防守',
    52:'「包图龙」唯一 瞬间 防守 再生(3)',53:'「包图龙」唯一 瞬间 闪现',54:'「包图龙」唯一 瞬间 闪现',
    55:'「文曲」唯一 突袭 进击\n起动2 把我方一张被移出游戏，特征「文曲」专用的魔法结界于此卡，然后，此卡和我方玩家本回合均免疫对方的战魂效果。\n起动2 场上的一张战魂本回合得到+1/-0或-1/+0。',
    57:'场上唯一 「幻典战灵」载具(3) 突袭 防守',58:'场上唯一',61:'场上唯一 突袭 防守',
    62:'场上唯一 先攻',63:'场上唯一 先攻 闪现',64:'场上唯一 瞬间 再生(2)',65:'场上唯一 瞬间 突袭',
    67:'额外构筑',68:'额外构筑',97:'场上唯一 瞬间 闪现',98:'场上唯一 瞬间 闪现',
    69:'圣域 持续 水1变幻「夜」 「昼夜行者」限定\n触发 此卡使用进场时，可以检视我方卡组，从中选择一张「夜」，展示并加入手牌，此后将卡组洗牌。',
    72:'圣域 持续 火1变幻「昼」 「昼夜行者」限定\n触发 此卡使用进场时，可以检视我方卡组，从中选择一张「昼」，展示并加入手牌，此后将卡组洗牌。'
}
M8_FULL_TEXT = {4,5,6,7,8,32,43,55,69,72}

def m8(card, n):
    stats = M8_STATS[n-1]
    element = next(e for end,e in [(17,'火'),(28,'水'),(39,'风'),(51,'地'),(65,'暗'),(71,'火'),(74,'水'),(80,'风'),(85,'地'),(86,'光'),(96,'暗'),(100,'无')] if n<=end)
    cost = {k:int(v) for k,v in zip([element,'无'],stats) if v!='0'}
    kind = '战魂' if n<=65 or n in (97,98) else '魔法'
    text = M8_TEXT.get(n,'')
    if n in [66,69,71,72,74,75,76,77,78,79,80,81,85,87,88,89,90,91,92,93,94,95,99,100]:
        kind='持续魔法'
    if n == 80: text='场上唯一 持续 进击 额外构筑'
    if n in (66,75,81,87):
        unit={66:'天魁',75:'天机',81:'七杀',87:'文曲'}[n]
        text=f'持续 「S·E·R·S」限定\n规则 灵石 {element}2无2→可以破坏我方场上的二张法力石，然后检视我方卡组，从中选择一张「{unit}」放置进我方战区。此后将卡组洗牌。'
    if n==57: kind='载具'
    if n==40: text+='\n自动 此卡不能对玩家造成伤害，并且不会失去效果。'

    traits = [card['tag']] if card['tag'] else []
    if n in (4,5,6): traits.append('S·E·R·S')
    if n == 7: traits = ['巨人','机械','昼夜行者']
    if n == 8: traits = ['龙','昼夜行者']
    effect = text if n in M8_FULL_TEXT else text+'\n完整效果见卡面'
    card.update(element=element,cost=cost,type=kind,ap=int(stats[2:3] or 0),dp=int(stats[3:] or 0),
                traits=traits,effect=effect,extra='额外构筑' in text)
    if n in (5,6,66,75,81,87): card['deck_restriction']='S·E·R·S'
    elif n in (8,69,72): card['deck_restriction']='昼夜行者'
    else: card.pop('deck_restriction',None)
    if n in (5,6):
        card['printed_stats']='3/0/8/0' if n==5 else '3/0/5/4'

result=[]
for pack,count in [('M1',148),('M8',100)]:
    folder=ROOT/'docs/cards'/pack.lower()
    html=(folder/(pack+'.html')).read_text()
    rows=json.loads(html.split('const cards=',1)[1].split(', $=id=>',1)[0])
    original=json.loads((folder/'cards.json').read_text())
    assert len(rows)==len(original) and sum(bool(c.get('image')) for c in rows)==count
    for c,src in zip(rows,original):
        img=c.pop('image',None)
        assert c==src
        if not img: continue
        raw=base64.b64decode(img.split(',',1)[1],validate=True)
        assert raw.startswith(b'\xff\xd8')
        (ART/(c['id']+'.jpg')).write_bytes(raw)
        if pack=='M8': m8(c,int(c['id'][3:]))
        if c['type']=='魔法' and '持续' in c['effect'].splitlines()[0]: c['type']='持续魔法'
        result.append(c)
reviewed_prints.apply(result, 'prints')
assert len({c['id'] for c in result})==248
(ROOT/'data/cards/prints.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
print(len(result))
pdf_root=Path(os.environ.get('ETERNAL_SAMSARA_PDF_ROOT','/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版'))
webp_dir=ROOT/'assets'/'prints'/'webp'
art,missing,failed=export_print_webps(result,pdf_root,webp_dir,max_edge=735,quality=84)
total_bytes=sum(item.output_bytes for item in art)
largest=max(art,key=lambda item:item.output_bytes,default=None)
print('transparent WebP:',len(art),'cards, %.2f MiB total' % (total_bytes/(1024*1024)))
if largest:
    print('largest:',largest.card_id,largest.output_bytes,'bytes')
if missing:
    print('missing PDFs:',', '.join(missing))
if failed:
    print('failed PDFs:')
    for code,error in failed:
        print(' ',code,error)
if missing or failed:
    raise SystemExit(1)
