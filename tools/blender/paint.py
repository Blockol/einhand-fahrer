# Fotoreale Texturen in einen gemalten Look bringen: Kuwahara-Filter, kräftigere Töne, etwas Kantenlicht.
import sys,os,numpy as np
from PIL import Image,ImageFilter
from scipy.ndimage import uniform_filter
def kuwahara(a,r):
    lum=a@np.array([.3,.59,.11]);s=r//2+1;w=r+1
    best=None;bv=None
    m2=uniform_filter(lum*lum,w,mode='wrap');m=uniform_filter(lum,w,mode='wrap');var=m2-m*m
    c=np.stack([uniform_filter(a[...,i],w,mode='wrap') for i in range(3)],-1)
    for dy in(-s,s):
        for dx in(-s,s):
            v=np.roll(var,(dy,dx),(0,1));k=np.roll(c,(dy,dx),(0,1))
            if best is None: best,bv=k.copy(),v.copy()
            else:
                t=v<bv;best[t]=k[t];bv[t]=v[t]
    return best
def paint(src,dst,size=1024,r=5,sat=1.15,con=1.1,tint=None):
    a=np.asarray(Image.open(src).convert('RGB').resize((size,size),Image.LANCZOS)).astype(float)/255
    b=kuwahara(kuwahara(a,r),max(2,r//2))
    b=b*.88+a*.12
    g=b.mean(-1,keepdims=True);b=g+(b-g)*sat;m=b.mean((0,1));b=m+(b-m)*con
    if tint is not None: b=b/b.mean((0,1))*np.array(tint)
    Image.fromarray((np.clip(b,0,1)*255).astype('uint8')).save(dst,quality=90)
if __name__=='__main__':
    Q='../tex/'
    os.makedirs('painted',exist_ok=True)
    for n in sys.argv[1:]: paint(f'{Q}{n}_diff.jpg',f'painted/{n}.jpg')
