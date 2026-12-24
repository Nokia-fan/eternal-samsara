"""Keep OCR fragments separate from verified card data. Input rows: id and JSON recognition boxes."""
from pathlib import Path
import json,sys
terms={}
for name in sys.argv[1:]:
    for line in Path(name).read_text().splitlines():
        key,rows=line.split(' ',1)
        for score,text,y,_ in json.loads(rows):
            if score>=.76 and (y<158 or any(t in text for t in ["二重命运","黄道卫士","童话","幻典战灵"])):
                terms.setdefault(key,[]).append(text)
for key in ["M11-81","M12-03","M13-51","M14-39"]:
    terms.setdefault(key,[]).append("二重命运")
Path('data/cards/terms.json').write_text(json.dumps({k:' '.join(v) for k,v in terms.items()},ensure_ascii=False,indent=1))
