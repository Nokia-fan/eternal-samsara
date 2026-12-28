"""只读比较旧卡底字位。需要 Python 3、NumPy 和 OpenCV。不生成图片。"""
from pathlib import Path
from functools import cache
from time import perf_counter
import os
import sys
import cv2
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
PHOTO=Path(os.environ.get('ETERNAL_PHOTOS','/mnt/TheFirst/永轮图鉴v3.3'))
FULL='--full' in sys.argv
FILES=set()
@cache
def source(code):
    if code.startswith("S7-"):
        files=(ROOT/'docs/cards/sources/feishu/attachments').glob('*_'+code+'_*jpg')
    elif code.startswith('img:'):
        return ROOT/'archive'/(code[4:]+'.webp')
    else:
        files=(PHOTO/code.split('-')[0]).glob(code+'.*')
    p,=files
    return p

@cache
def gray(code):
    FILES.add(source(code))
    return cv2.imread(str(source(code)),cv2.IMREAD_GRAYSCALE).astype(float)

def mat(points,axis,sd):
    v=np.exp(-.5*((axis-points[:,None])/sd)**2)
    return v/v.sum(1,keepdims=True)

def corr(p,q):
    p=p-p.mean(axis=-1,keepdims=True)
    q=q-q.mean(axis=-1,keepdims=True)
    return (p*q).sum(axis=(-2,-1))/np.maximum(1,(np.square(p).sum(axis=(-2,-1))*np.square(q).sum(axis=(-2,-1)))**.5)

def fit(c1,c2,start,end,cy,left,scale,ry,yscale,slant=0,blur=.75,train=None):
    # 像素中心坐标从 0 起。复核字符可排除在整段定位之外。
    x=np.arange(start,end)
    y=np.arange(-3,4) if c1.startswith('S7') else np.arange(-6,7)
    p=gray(c1)[cy+y[:,None],x[None,:]]
    q=gray(c2)
    xa=np.arange(int(left)-7,int(left+len(x)*scale)+9)
    ya=np.arange(int(ry+y[0]*yscale)-6,int(ry+y[-1]*yscale)+7)
    region=q[np.ix_(ya,xa)]
    best=(-2,None)
    for m in scale+np.arange(-4,5)*.008:
        for a in left+np.arange(-6,7)*.25:
            xp=mat(a+(x-start)*m,xa,blur)
            b=ry+np.arange(-6,7)*.25
            yp=mat((b[:,None]+y*yscale).ravel(),ya,blur)
            # 斜率为每行起点到末点的竖直偏差，按逐列线性插值。
            if slant:
                wt=(x-start)/len(x)
                yp2=mat((b[:,None]+y*yscale+slant).ravel(),ya,blur)
                v=((yp@region@xp.T)*(1-wt)+(yp2@region@xp.T)*wt).reshape(len(b),len(y),-1)
            else:
                v=(yp@region@xp.T).reshape(len(b),len(y),-1)
            mask=(x<end) if train is None else train(x)
            scores=corr(v[:,:,mask],p[:,mask])
            i=np.argmax(scores)
            if scores[i]>best[0]:best=(scores[i],(p,v[i],a,m,b[i]))
    s,(p,v,a,m,b)=best
    if FULL:
        print(f'  x={start}:{end} → {a:.2f}+{m:.3f}i y={cy}→{b:.2f} fit={s:.3f}')
    return p,v

def line(c1,c2,box,ref,centers,width=5,hold=None):
    start=box[0]
    p,v=fit(c1,c2,*box,*ref,train=hold)
    z=np.array(centers)[:,None]-start+np.arange(-(width//2),width-width//2)[None,:]
    assert z.min()>=0 and z.max()<p.shape[1]
    u,t=(a[:,z].transpose(1,0,2) for a in (p,v))
    scores=corr(u[:,None],t[None,:])
    best=scores.argmax(axis=1)
    n=(best==np.arange(len(z))).sum()
    print(f'{c1:6s} / {c2:10s} x={start:3}  r={corr(p,v):.3f}   {n:2}/{len(z)}')
    if FULL:
        print('  对位',' '.join(f'{c:.2f}' for c in scores.diagonal()))
        print('  最高',' '.join(str(i+1) for i in best))

def templates(code,x,y,pitch):
    # 只读取原文件色值，按印刷字号抽取 7 x 7 个测点。每个中心给相同的 ±0.09 字宽容差。
    src=gray(code)
    X=np.arange(int(x-pitch),int(x+pitch+1))
    Y=np.arange(int(y-pitch),int(y+pitch+1))
    wc=max(.32,.059*pitch)
    shifts=(np.arange(7)-3)[:,None]*.03
    delta=pitch*((np.arange(7)-3)/6.25+shifts).ravel()
    raw=mat(y+delta,Y,wc)@src[np.ix_(Y,X)]@mat(x+delta,X,wc).T
    return raw.reshape(7,7,7,7).transpose(0,2,1,3)


def compare(target,groups):
    # 同一待核字固定，所有参照字在上下左右各偏移不超过 0.09 字距。
    p=templates(*target)[3,3]
    print(target[0],end='  ')
    for label,items in groups.items():
        print(label, ''.join(f' {corr(p,templates(*a)).max():.2f}' for a in items),end='  ')
    print()

def main():
    print('卡底分段。r 为整段去行均值的相关系数，末列为各字位在本段中与同序位置相关最高的个数')
    line('S7-11','S9-102',(43,76,234),(68,1.57,364,1.55),[46,51,56,62,67,72])
    line('S7-11','S9-102',(77,150,234),(128,1.57,364,1.55),[79,84,89,94,99,105,110,116,121,125,132,137,142,147],hold=lambda x:(x<92)|(x>=109))
    line('S7-32','S8-11',(56,94,235),(86,1.59,368,1.56),[59,64,69,75,80,85,91],hold=lambda x:x<88)
    line('S7-32','S8-11',(95,136,235),(154,1.58,368,1.56),[98,103,108,113,119,124,129,133])
    line('S7-43','G1-08',(65,126,235),(118,2.44,543,2.37,-1.2,1),[68,73,78,83,89,94,99,105,110,115,120,123],hold=lambda x:x<118)
    calls=[('G1-11',(100,2.36,552,2.3,-.55,1),(177,2.35,551,2.4,-.9,1)),
           ('img:G1-11',(182,2.56,704,2.55,0,1),(266,2.57,704,2.56,.25,1))]
    for code,left,right in calls:
        line('S7-44',code,(51,82,235),left,[54,59,63,70,75,79])
        line('S7-44',code,(83,142,235),right,[86,91,96,102,107,112,117,123,128,133,138])
    line('S7-47','G1-14',(58,132,235),(113,2.16,560,2.21),[61,67,73,79,85,91,97,103,109,115,121,127])
    line('S7-47','M2-19',(58,70,235),(60,1.38,370,1.38,0,.4),[61,67])
    line('S7-47','G2-23',(58,70,235),(135.5,3.45,916,3.45,0,1.25),[61,67])
    line('S7-47','M4-25',(70,82,235),(122,1.38,369,1.48,0,.6),[73,79])
    line('S7-47','M5-79',(70,82,235),(157,1.38,371,1.48,0,.6),[73,79])
    line('S7-48','G1-15',(48,108,229),(110,2.10,560,2.24),[51,57,63,69,75,81,87,93,99,105])
    line('S7-48','G1-19',(107,125,234),(106,2.10,557.5,2.21,0,.9),[110,116,122])
    line('S7-48','G1-13',(107,125,234),(268,1.98,557,2.03,0,.95),[110,116,122])
    line('S7-48','S7-45',(107,125,234),(106,.83,235,1,0,.4),[110,116,122])
    line('G1-21','G1-20',(138,223,544),(112,1.09,565,1.04,0,.48),[145,157,169,181,193,205,217],11)
    line('G1-21','G1-15',(223,260,543),(110,1.03,559,1.04,0,.52),[229,242,254],11)
    line('G1-21','S9-31',(260,285,543),(103.5,.685,367,.74,0,.45),[266,279],11)
    line('G1-21','M5-103',(260,285,543),(172,.66,373,.70,0,.45),[266,279],11)
    line('G1-21','G2-58',(260,285,543),(143,1.68,899,1.71,0,.85),[266,279],11)
    line('G1-21','G1-20',(138,171,559),(204,1.09,565,1.04,0,.48),[145,157,166],9)
    print('字位对读。每个数字对应一个独立参照位置，均非概率')
    groups={'见':[('S8-55',105,369,8.3),('S9-72',151,370,8.3),('S9-83',102,370,8.3),
                   ('S9-117',133,368,8.3),('S9-126',95,366,8.3),('G2-158',417,919,20.8)],
            '会':[('S8-34',146,367,8.4),('S8-65',147,370,8.4),('S8-81',132,368,8.4),
                   ('G1-71',260,562,12.4),('G1-66',227,560,12.1)]}
    for p in [('G1-08',253,542,13),('S7-43',120,235,5.3),('img:G1-08',326,710,17.2)]:
        compare(p,groups)
    groups={'祸':[('M5-68',144,377,8.4),('G1-11',285,549,12.4),('P2-50（有闪）',849,1815,41)],
            '货':[('M9-49',292,924,21)]}
    for p in [('S7-32',91,235,5.3),('S8-11',141,368,8.4),('S7-44',128,235,5.3)]:
        compare(p,groups)
    groups={'嘲':[('M11-53',535,1078,22.8)],'讽':[('M14-15',482,781,19.8)],'面':[('G2-158',438,919,20.8)]}
    for p in [('S7-11',95,234,5.25),('S7-11',100,234,5.25),('S7-11',105.5,234,5.25),
              ('S9-102',156,364,8.3),('S9-102',164.5,364,8.3),('S9-102',173,364,8.3)]:
        compare(p,groups)
    # 只核对特殊文字所在矩形及后方点列，不识字也不作释读。
    for c,x1,x2,y1,y2 in [('M1-150',124,184,364,376),('img:M1-150',246,359,712,732)]:
        hits=np.flatnonzero(gray(c)[y1:y2,x1:x2].min(axis=0)<144)+x1
        blocks=np.split(hits,1+np.flatnonzero(np.diff(hits)>1))
        print(c, '暗像素横坐标', ' '.join(f'{b.min()}-{b.max()}' for b in blocks if b.size))
    if '--files' in sys.argv:
        print(*sorted(FILES),sep='\n')

if __name__=='__main__':
    start=perf_counter()
    main()
    print(f'只读 {len(FILES)} 份图像，计算耗时 {perf_counter()-start:.3f} s')
