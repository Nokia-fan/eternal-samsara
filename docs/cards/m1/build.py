"""Build an offline reference from local scans without changing the duel registry."""
from pathlib import Path
import pymupdf
import base64, csv, hashlib, json, sys

here = Path(__file__).resolve().parent
source, out = map(Path, sys.argv[1:])
out.mkdir(parents=True, exist_ok=True)
series = source.name.upper()
if series not in ('M1','M8'):
    raise ValueError('请选择 M1 或 M8 目录')
cards = json.loads((here.parent / series.lower() / 'cards.json').read_text())
size = 150 if series == 'M1' else 100
if [c['id'] for c in cards] != [f'{series}-{n:02}' for n in range(1,size+1)]:
    raise ValueError('编号错误')
for card in cards:
    if card['source'] is None:
        if card['id'] not in ('M1-147','M1-148') or (source / (card['id']+'.pdf')).exists():
            raise ValueError(card['id'])
        continue
    if card['source'] != card['id']+'.pdf' or (series == 'M1' and not card['effect']):
        raise ValueError(card['id'])
    raw = (source / card['source']).read_bytes()
    if hashlib.sha256(raw).hexdigest() != card['sha256']:
        raise ValueError(card['source'])
    with pymupdf.open(stream=raw,filetype='pdf') as doc:
        if len(doc)!=1:
            raise ValueError(card['source'])
        page=doc[0]
        scale=640/page.rect.width
        pix=page.get_pixmap(matrix=pymupdf.Matrix(scale,scale))
        preview=pix.tobytes('jpeg',jpg_quality=84)
    card['image']='data:image/jpeg;base64,'+base64.b64encode(preview).decode()
html = (here.parent / series.lower() / 'template.html').read_text()
page = html.replace('/*DATA*/[]', json.dumps(cards, ensure_ascii=False).replace('</','<\\/'))
(out / (series+'.html')).write_text(page)
if series == 'M8':
    sys.exit(0)
with (out / 'M1.csv').open('w',encoding='utf-8-sig',newline='') as f:
    writer = csv.writer(f)
    writer.writerow('编号 名称 类别 属性 卡面费用 攻击 防御 特殊数值 版本 文件名 待核字 卡面效果 特征 印刷编号 副卡组上限'.split())
    for c in cards:
        writer.writerow([c['id'],c['name'],c['type'],c['element'], ' '.join(k+str(v) for k,v in (c['cost'] or {}).items()),c['ap'],c['dp'],c.get('printed_stats'),c['note'],c['source'],c.get('review'),c['effect'],' '.join(c['traits']),c['printed_id'],c.get('side_limit')])
