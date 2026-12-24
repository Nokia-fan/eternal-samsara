"""Match search hints to PDF IDs, keeping unverified strings out of the duel database."""
import json
from pathlib import Path
data=Path('data/cards')
terms=json.loads((data/'terms.json').read_text())
ids=[entry['id'] for entry in json.loads(Path('docs/cards/pdf_archive.json').read_text())]
packs={}
for key in ids:
    packs.setdefault(key.split('-')[0],[]).append(key)
names={'M2-13':'黄道卫士—卡斯托尔','M4-98':'童话术士—安桃丝·格林','M9-05':'F·R—朴绮蔓 幻典战灵','M11-01':'银色杀星—小红帽 幻典战灵 童话','M11-81':'命运十字路 二重命运','M12-03':'东国战霸—孙策 二重命运','M13-51':'魔目王—艾斯 二重命运','M14-39':'沙怒战神—猎戈利 二重命运'}
names.update({'CB-01':'执刃—阿尔法（原种） 阿尔法原体 Alpha','CB-02':'钢火拳霸','M2-52':'执刃—阿尔法 Alpha','G2-117':'执刃—阿尔法 Alpha'})
for k,v in names.items():
    if v not in terms.get(k,''): terms[k]=(v+' '+terms.get(k,'')).strip()
hints={k:terms[k.split('v')[0]] for k in ids if k.split('v')[0] in terms}
for name,contents in [('terms',hints),('archive',packs)]:
    (data/(name+'.json')).write_text(json.dumps(contents,ensure_ascii=False,indent=1))
for topic in ('黄道卫士','幻典战灵','童话','二重命运'):
    print(topic,sum(topic in line for line in hints.values()))
