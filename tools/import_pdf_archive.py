"""Render the user's single-page CMYK PDFs. Keep source names and hashes for print review."""
import hashlib,json,re,sys
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import pymupdf
root=Path(sys.argv[1])
dest=Path(sys.argv[2])
dest.mkdir(exist_ok=True,parents=True)
def render(pair):
    code,file=pair
    raw=file.read_bytes()
    with pymupdf.open(stream=raw,filetype='pdf') as pdf:
        assert len(pdf)==1
        page=pdf[0]
        scale=810/max(page.rect.width,page.rect.height)
        pix=page.get_pixmap(matrix=pymupdf.Matrix(scale,scale))
        pix.save(str(dest/(code+'.jpg')),jpg_quality=93)
    return dict(id=code,source=str(file.relative_to(root)),sha256=hashlib.sha256(raw).hexdigest())
if __name__=='__main__':
    files={}
    for key in ['M9','M10','M11','M12','M13','M14','M2','M3','M4','M5','M6','M7','S9','G2','P1','P2','P3','S8','S11','S12','S13','CB']:
        for f in sorted((root/key).glob('*.pdf')):
            m=re.match(key+r'-([A-Za-z]*\d+)',f.stem,re.I)
            if not m: m=re.match(key+r'([A-Z]+-\d+)',f.stem,re.I)
            if not m: raise ValueError(f)
            name=key+'-'+m[1].upper()
            base=name
            n=1
            while name in files:
                name=base+'v'+str(n)
                n+=1
            files[name]=f
    Path('/tmp/ew-list.json').write_text(json.dumps({k:str(dest/(k+'.jpg')) for k in files}))
    with ProcessPoolExecutor(max_workers=6) as pool:
        rows=list(pool.map(render,files.items()))
    Path('docs/cards/pdf_archive.json').write_text(json.dumps(rows,ensure_ascii=False,indent=1))
    print(len(rows))
