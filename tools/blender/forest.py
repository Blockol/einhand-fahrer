# Eigener Bildatlas nur für den grünen Wald: dichte, gedämpfte Bäume aus den freigestellten Ansichten.
# Aufruf im Projektordner: python tools/blender/forest.py [vorschau.jpg]
import sys,numpy as np
from PIL import Image,ImageOps
from scipy.ndimage import distance_transform_edt,gaussian_filter
sys.path.insert(0,'tools/blender');sys.path.insert(0,'quellen/blend')
from paint import kuwahara
D='quellen/blend/cards/'
def src(n,w,h,flip=False):
    im=Image.open(f'{D}{n}.png').convert('RGBA');im=im.crop(im.getbbox()).resize((w,h),Image.LANCZOS)
    return ImageOps.mirror(im) if flip else im
def shade(im,k):
    a=np.asarray(im).astype(float);a[...,:3]*=k;return Image.fromarray(a.clip(0,255).astype('uint8'))
def stack(w,h,parts,crown=1.0):
    # crown: von den hinteren Lagen bleibt nur die Krone, sonst schweben ihre Stämme
    o=Image.new('RGBA',(w,h))
    for i,(n,pw,ph,x,y,flip,k) in enumerate(parts):
        s=shade(src(n,pw,ph,flip),k)
        if crown<1 and i<len(parts)-1:
            a=np.asarray(s).copy()
            # unregelmäßige Unterkante, damit kein gerader Schnitt entsteht
            n=gaussian_filter(np.random.default_rng(i).random((ph,pw)),(7,9));n=(n-n.mean())/n.std()
            a[np.arange(ph)[:,None]/ph+n*.045>crown-.06,3]=0
            wood=(a[...,0].astype(int)>a[...,1].astype(int)+2)&(np.arange(ph)[:,None]>ph*crown*.72);a[wood,3]=0;s=Image.fromarray(a)
        l=Image.new('RGBA',(w,h));l.paste(s,(x,y));o=Image.alpha_composite(o,l)
    return o
AT=Image.new('RGBA',(2048,2048))
def put(im,x,y,tint,sat,br):
    a=np.asarray(im).astype(float)/255;al=a[...,3];c=a[...,:3];h,w=al.shape
    i=distance_transform_edt(al<.5,return_distances=False,return_indices=True);c=c[i[0],i[1]]
    c=kuwahara(c,2)*.8+c*.2;g=c.mean(-1,keepdims=True);c=(g+(c-g)*sat)*br*np.array(tint)
    # Körper geben: oben und außen heller, innen und unten dunkler
    dens=gaussian_filter(al,w*.05);yy=np.linspace(1.18,.78,h)[:,None]
    c=c*(yy*(1.16-.34*np.clip(dens,0,1)))[...,None]
    al=np.clip((gaussian_filter(al,.6)-.12)*2,0,1)
    AT.paste(Image.fromarray((np.dstack([c.clip(0,1),al])*255).astype('uint8')),(x,y))
A,B='fir_sapling_medium_0_','fir_sapling_medium_1_'
F,G,P,T='fir_tree_01_0_','fir_tree_01_1_','pine_tree_01_','tree_small_02_0_'
green=(.92,1.0,.86)
# dichte Tannen bis zum Boden
put(stack(500,1024,[(B+'1',470,960,15,40,True,.45),(A+'1',500,990,0,30,False,.55),(B+'0',450,900,25,70,True,.75),(A+'0',490,1010,5,10,False,1.0)]),0,0,green,.9,1.5)
put(stack(500,1024,[(A+'0',480,940,10,60,True,.45),(B+'1',490,990,5,30,False,.55),(A+'1',440,880,30,90,True,.75),(B+'0',480,1012,10,8,False,1.0)]),500,0,green,.85,1.45)
# hohe Tannen: volle Krone, Unterwuchs aus Ästen verdeckt den kahlen Stamm
put(stack(420,1024,[(A+'1',400,640,10,370,False,.5),(G+'0',400,1020,10,2,False,.7),(B+'0',360,560,30,430,True,.7),(F+'0',380,1020,20,2,False,1.0)]),1000,0,green,.9,1.45)
put(stack(420,1024,[(P+'0_1',410,1020,5,2,True,.8),(P+'2_0',415,1020,2,2,False,1.15)],.62),1420,0,(.92,1.02,.82),1.0,1.7)
# Laubbäume: mehrere Ansichten übereinander ergeben eine geschlossene Krone
put(stack(720,760,[(T+'1',700,640,10,10,True,.5),(T+'0',560,640,80,0,True,.6),(T+'1',640,560,60,20,False,.8),(T+'0',500,750,110,8,False,1.0)],.56),0,1030,(1.0,1.0,.78),.8,1.4)
put(stack(720,760,[(T+'0',640,640,40,0,False,.5),(T+'1',690,600,10,20,False,.62),(T+'0',480,560,40,30,True,.8),(T+'1',700,750,10,8,True,1.0)],.56),720,1030,(1.0,1.0,.78),.8,1.4)
# Sträucher und Farn
put(stack(500,420,[('searsia_lucida_3_1',300,360,190,60,True,.55),('searsia_lucida_0_1',300,380,10,40,False,.6),('searsia_lucida_3_0',330,405,85,15,False,1.0)]),1440,1030,(.92,1.0,.80),1.0,1.35)
put(stack(500,300,[('fern_02_2_1',440,220,50,60,True,.5),('fern_02_1_0',470,250,10,50,False,.95)]),1440,1460,(.86,.95,.80),.75,1.1)
AT.save('art/forest.webp',quality=90,method=5)
if len(sys.argv)>1:
    b=Image.new('RGBA',AT.size,(150,170,180,255));b.alpha_composite(AT);b.convert('RGB').resize((1300,1300)).save(sys.argv[1])
