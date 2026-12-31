# Baut die Texturen des Spiels: Materialstapel (512er Ebenen) und den Pflanzenatlas im gemalten Look.
import numpy as np,sys
from PIL import Image,ImageFilter,ImageDraw
from paint import paint,kuwahara
from scipy.ndimage import distance_transform_edt,gaussian_filter
A='../../art/';Q='../tex/'
rng=np.random.default_rng(4)
def noise(n,cells,oct=4):
    o=np.zeros((n,n));amp=1
    for k in range(oct):
        c=cells*2**k;g=rng.random((c,c));im=Image.fromarray((np.pad(g,2,mode='wrap')*255).astype('uint8')).resize((n*(c+4)//c,)*2,Image.BICUBIC)
        a=np.asarray(im).astype(float)/255;s=n*2//c;o+=amp*a[s:s+n,s:s+n];amp*=.55
    o-=o.min();return o/o.max()
def load(n,r=5,size=512,crop=None):
    im=Image.open(f'{Q}{n}_diff.jpg').convert('RGB');im=im.resize((size,size),Image.LANCZOS)
    a=np.asarray(im).astype(float)/255;return kuwahara(kuwahara(a,r),max(2,r//2))*.85+a*.15
def norm(a,mean=.5,con=1.0):  # auf mittlere Helligkeit bringen, Farbe kommt vom Modell
    g=a@np.array([.3,.59,.11]);return np.clip((g-g.mean())*con+mean,0,1)
def grey(g): return np.stack([g]*3,-1)
L=[]
# 0 Lack: Flecken und Pinselspuren; 1 Metall gebürstet; 2 Wurzelholz; 3 Leder; 4 Cord-Stoff; 5 Putz/Beton; 6 Rost (farbig); 7 Rinde/Holzbretter
L.append(grey(np.clip(.5+(noise(512,4)-.5)*.16+(noise(512,24,3)-.5)*.10,0,1)))
L.append(grey(norm(load('metal_plate_02',4),.5,1.3)))
y,x=np.mgrid[0:512,0:512]/512
n1=noise(512,3,4);n2=noise(512,8,3)
rings=np.sin((x*4+n1*2.2+n2*.5)*np.pi*2*2)*.5+.5
w=np.stack([.46+.20*rings,.24+.13*rings,.09+.055*rings],-1)*(.75+.5*noise(512,6,4)[...,None]);L.append(np.clip(kuwahara(w,3),0,1))
L.append(grey(norm(load('brown_leather',2),.5,2.2)))
cord=.5+.16*np.sin(x*np.pi*2*32)+(noise(512,10,4)-.5)*.22;L.append(grey(np.clip(cord,0,1)))
L.append(grey(norm(load('concrete_wall_006',4),.5,1.5)))
rn=noise(512,6,5);rust=np.stack([.33+.36*rn,.13+.20*rn**1.5,.05+.07*rn],-1);L.append(kuwahara(rust,3))
plank=np.floor(x*6);pn=noise(512,4,3);fib=noise(512,8,3)
g=np.asarray(Image.fromarray((rng.random((8,256))*255).astype('uint8')).resize((512,512),Image.BICUBIC)).astype(float)/255
b=.5+(g-.5)*.4+(pn-.5)*.3+((plank*37%5)/5-.4)*.14;b*=1-.6*np.exp(-((x*6%1)-.0)**2/.0012);L.append(grey(np.clip(kuwahara(grey(b),2)[...,0],0,1)))
im=np.concatenate(L,0);Image.fromarray((np.clip(im,0,1)*255).astype('uint8')).save(A+'skins.webp',quality=88)
# Boden: 0 Sand,1 rote Erde,2 Schnee,3 Waldboden,4 Fels,5 Laub/Moos,6 Kies
G=[('aerial_sand',4,1.),('cracked_red_ground',4,1.4),('snow_02',5,1.),('forrest_ground_01',4,1.1),('rock_face_03',6,1.5),('forest_leaves_02',4,1.1),('gravel_floor_04',3,2.)]
o=[]
for n,r,c in G:
    a=load(n,r);m=a.mean((0,1));a=(a-m)*c+m
    low=gaussian_filter(a,(60,60,0),mode='wrap');a=a-(low-a.mean((0,1)))*.7  # Kachelmuster abschwächen
    o.append(np.clip(a/a.mean((0,1)).mean()*.5,0,1))
Image.fromarray((np.concatenate(o,0)*255).astype('uint8')).save(A+'ground.webp',quality=88)
# Straße 1024: Asphalt mit Rissen, Flicken und Fahrspuren (Kanal: Farbe), Glanz in Alpha wäre teuer -> aus Helligkeit
a=load('asphalt_04',3,1024);b=load('asphalt_02',4,1024)
m=gaussian_filter(noise(1024,3,4),6)>.62
t=norm(a,.42,1.5);u=norm(b,.42,1.5);mm=gaussian_filter(m.astype(float),3);v=t*(1-mm)+u*.82*mm
edge=np.abs(np.gradient(m.astype(float))[0])+np.abs(np.gradient(m.astype(float))[1]);v*=1-.16*np.clip(gaussian_filter(edge,1.2)*3,0,1)
cr=noise(1024,4,5);line=np.exp(-((cr-.5)/.0035)**2)*(noise(1024,3,2)>.5);v*=1-.6*gaussian_filter(line,.8)
v+=(noise(1024,2,3)-.5)*.12
r=np.stack([v*1.02,v,v*.97],-1);Image.fromarray((np.clip(r,0,1)*255).astype('uint8')).save(A+'road.webp',quality=86)
# Pflanzenatlas 2048x2048
AT=Image.new('RGBA',(2048,2048));cells={}
def card(name,src,box,sat=1.15,br=1.3,fill=None):
    im=Image.open(f'cards/{src}.png').convert('RGBA');bb=im.getbbox();im=im.crop(bb);x,y,w,h=box
    im=im.resize((w,h),Image.LANCZOS);a=np.asarray(im).astype(float)/255;al=a[...,3];c=a[...,:3]
    # Farbe unter die durchsichtigen Ränder ziehen
    idx=distance_transform_edt(al<.5,return_distances=False,return_indices=True);c=c[idx[0],idx[1]]
    k=kuwahara(c,2);c=k*.75+c*.25;gr=c.mean(-1,keepdims=True);c=np.clip((gr+(c-gr)*sat)*br,0,1)
    al=np.clip((gaussian_filter(al,.6)-.12)*2.0,0,1)
    AT.paste(Image.fromarray((np.dstack([c,al])*255).astype('uint8')),(x,y));cells[name]=(x,y,w,h)
card('fir0','fir_tree_01_0_0',(0,0,352,1024));card('fir1','fir_tree_01_0_1',(352,0,352,1024))
card('pine0','pine_tree_01_0_0',(704,0,420,1024));card('sap0','fir_sapling_medium_0_0',(1124,0,440,740));card('sap1','fir_sapling_medium_1_0',(1564,0,400,740))
card('leaf0','tree_small_02_0_0',(0,1024,460,720));card('leaf1','tree_small_02_0_1',(460,1024,640,720))
card('bush0','shrub_02_0_0',(1124,740,420,420),1.2,1.6);card('bush1','shrub_02_2_0',(1564,740,460,420),1.2,1.6)
card('fern','fern_02_1_0',(1124,1170,440,190),1.1,1.5);card('fern1','fern_02_2_0',(1564,1170,440,190),1.1,1.5)
card('dry','searsia_lucida_3_0' ,(1124,1370,400,420),.8,1.5) if __import__('os').path.exists('cards/searsia_lucida_3_0.png') else None
# Herbstbaum: umgefärbte Blätter
for nm,s,x in(('gold','leaf0',0),):
    pass
AT.save(A+'plants.webp',quality=90,method=5);print(cells)
