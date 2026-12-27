"""The Glass Wing: moonlit pietra dura, cut brass and leaded glass. Pillow + NumPy."""
from math import sin, cos, pi, tau
from pathlib import Path
from random import Random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 4
W, H = 1024, 584
rng = Random(1876)
ink, gold, edge, glint = '#0b1325', '#a48453', '#695943', '#ebcd8e'
im = Image.new('RGB', (W*S,H*S),ink)
d = ImageDraw.Draw(im)


def xy(x,y):
    return round(x*S),round(y*S)


def line(points,c,w=0.8):
    d.line([xy(*p) for p in points],c,max(1,round(w*S)),joint='curve')


def poly(points,c,stroke=None,w=0.8):
    d.polygon([xy(*p) for p in points],c)
    if stroke: line(points+[points[0]],stroke,w)


def box(l,t,r,b,fill,stroke=None,w=1):
    d.rectangle([xy(l,t),xy(r,b)],fill,stroke,round(w*S))


def circle(x,y,r,fill,stroke=None,w=1):
    d.ellipse([xy(x-r,y-r),xy(x+r,y+r)],fill,stroke,round(w*S))


def radial(x,y,a,r):
    return x+r*cos(a),y+r*sin(a)


def jewel(x,y,w,h,fill,stroke=None):
    poly([(x-w,y),(x,y-h),(x+w,y),(x,y+h)],fill,stroke)


def star(x,y,r,n,c,rotation=0):
    poly([radial(x,y,rotation+pi*i/n,r if i%2==0 else r*0.26) for i in range(2*n)],c)


def rose(x,y,r,n,palette):
    # Each petal has separate pieces of light and dark glass.
    for i in range(n):
        a = tau*i/n
        point = lambda k,u: radial(x,y,a+k*pi/n,u*r)
        poly([point(-1,1),point(0,0.68),point(1,1)],palette[2],edge)
        for side in (-1,1):
            poly([point(0,0.13),point(side,0.61),point(side*0.56,0.8),point(0,0.96)],palette[side==1],gold,0.65)
        jewel(*point(0,0.65),1.6,2.1,glint)
    circle(x,y,r*0.39,ink,gold,1.3)
    circle(x,y,r*0.34,None,edge)


# Slate tiles with chamfered corners and little mother-of-pearl inserts.
for row in range(16):
    y = 12+row*36
    for col in range(28):
        x = 8+col*36
        k = rng.randrange(-3,4) + (row+col)%2*4
        c = (24+k,40+k,61+k)
        poly([(x+4,y),(x+32,y),(x+36,y+4),(x+36,y+32),(x+32,y+36),(x+4,y+36),(x,y+32),(x,y+4)],c,'#121f33')
        line([(x+1,y+30),(x+1,y+4),(x+4,y+1),(x+31,y+1)],'#344459',0.5)
        jewel(x,y,3.8,3.8,'#46505b')
        jewel(x,y,1.4,1.4,'#887960')

# A dark transverse gallery, with brass ribbon knots beside the vault.
for y in [183,217]:
    line([(198,y),(1004,y)],edge,0.8)
    line([(198,y+3),(1004,y+3)],'#86724e',0.5)
for x in range(212,996,24):
    poly([(x-12,201),(x,187),(x+12,201),(x,216)],'#1e334a','#474f57')
    jewel(x,201,4,7,'#40586a','#8e7c58')

# North windows and their projected blue, violet and aquamarine panes.
light = Image.new('RGB', im.size)
base,d = d,ImageDraw.Draw(light)
for x in [80,182,284,372,652,740,842,944]:
    for i in range(6):
        for j in range(3):
            def glass(u,v):
                return (x+u-0.31*v,20+v)
            u,v = j*19-28, i*24
            c = [(22,56,85),(46,33,81),(12,61,72),(32,48,93)][(i+j+x//10)%4]
            poly([glass(u,v),glass(u+17,v),glass(u+17,v+21),glass(u,v+21)],c)
            line([glass(u,v+21),glass(u+17,v)],(4,9,16),1.4)
d = base
for x in [80,182,284,372,652,740,842,944]:
    box(x-33,9,x+33,23,ink,gold)
    for i in range(-2,3):
        jewel(x+i*12,16,6,6,['#609bd1','#806fa9','#6bcace'][abs(i)],edge)

# The armillary's meridian and compass rose, laid flush with the floor.
x,y = 512,384
for r,c,w in [(164,ink,2),(160,'#273b50',1),(154,ink,0.8),(142,'#182a43',1.3),(136,None,0.6)]:
    circle(x,y,r,c,gold,w)
for i in range(120):
    a = tau*i/120
    line([radial(x,y,a,143),radial(x,y,a,153 if i%5==0 else 148)],glint if i%5==0 else edge,0.85)
    if i%5==0: circle(*radial(x,y,a,157),1.5,glint)
for i in range(16):
    a = tau*i/16
    tip = radial(x,y,a,[134,91,117,91][i%4])
    for side in (-1,1):
        b = radial(x,y,a+side*pi/16,64)
        poly([(x,y),b,tip],['#235074','#46768c'][side==1] if i%2==0 else ['#363558','#605378'][side==1],gold,0.75)
    if i%2: star(*radial(x,y,a,117),6,4,'#c7ab71')
for r in [69,65,58]: circle(x,y,r,None,gold,0.9)
for i in range(32): circle(*radial(x,y,tau*i/32,62),1.2,glint)

# A matching pair of lunar mosaics in the side aisles.
for cx,cy,r in [(217,486,57),(827,349,109)]:
    circle(cx,cy,r+6,ink,gold,1.4)
    circle(cx,cy,r+3,'#212840',edge)
    rose(cx,cy,r,12,('#275772','#364571','#503963'))
    circle(cx,cy,0.27*r,'#d1b785')
    circle(cx+0.091*r,cy-0.063*r,0.24*r,ink)
    star(cx+0.12*r,cy-0.07*r,r*0.105,4,glint)
    for a in range(12):
        star(*radial(cx,cy,(a+0.5)*tau/12,r+3),2.6,4,glint)

# Emerald chapel and ice-blue diamond vault.
for x,y,l,t,r,b,palette in [(92,282,20,164,182,406,('#156154','#27796b','#203c4a')),
                              (512,70,418,16,606,136,('#385078','#446b88','#383754'))]:
    box(l,t,r,b,ink)
    for a in range(l+4,r-3,8):
        line([(a,t+3),(a,b-3)],palette[2],0.65)
    for z in [6,9,14]: box(l+z,t+z,r-z,b-z,None,gold if z==9 else edge)
    for a in (l+14,r-14):
        for h in (t+14,b-14):
            jewel(a,h,8,8,ink,gold)
            star(a,h,5,4,glint)
    radius = 55 if x==92 else 48
    circle(x,y,radius+4,ink,gold)
    rose(x,y,radius,10 if x==92 else 8,palette)
    if x==92:
        for sign in (-1,1):
            for i in range(3):
                jewel(x,y+sign*(68+i*13),5-i,6,palette[1],gold)

# Paired brass rails and inset lamps; no new obstacles in the walking lanes.
for inset,c,w in [(0,ink,13),(6,gold,1.5),(10,edge,1),(15,gold,1.1),(18,ink,2)]:
    box(inset,inset,W-inset,H-inset,None,c,w)
lamps = [(x,568) for x in (100,288,422,602,736,924)] + [(x,y) for x in [16,1008] for y in (95,208,356,484)]
for x,y in lamps:
    circle(x,y,10,ink,gold,1.2)
    star(x,y,14,8,'#b78547')
    jewel(x,y,6,8,'#ffecac','#ffd076')
    circle(x,y,3,'#ffffdf')
for x in [235,337,682,793,901]:
    for i in range(7):
        star(x+rng.uniform(-32,32),rng.uniform(43,138),rng.uniform(1,3.3),4,'#819aad')

# Mineral veins, soft-edged shafts of moonlight, amber lamp pools.
size = (W*2,H*2)
arr = np.array(im.resize(size,Image.Resampling.LANCZOS),dtype=np.float32)
y,x = np.mgrid[:size[1],:size[0]].astype(np.float32)/2
random = np.random.default_rng(42)

def grain(n):
    noise = random.normal(size=(n,n*2)).astype(np.float32)
    return np.asarray(Image.fromarray(noise).resize(size,Image.Resampling.BICUBIC))

warp = grain(8)*1.6+grain(22)*0.46+grain(66)*0.2+grain(142)*0.07
vein = np.exp(-14*np.abs(np.sin(x/19+y/13+warp)))
arr += (warp*1.35+vein*10+grain(360)*1.5)[:,:,None]
light = light.resize(size,Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(2.4))
arr += np.asarray(light)*np.clip(1-y/176,0,1)[:,:,None]*0.79


def pool(u,v,rx,ry,c):
    a,b = int(max(0,(u-3*rx)*2)),int(min(size[0],(u+3*rx)*2))
    e,f = int(max(0,(v-3*ry)*2)),int(min(size[1],(v+3*ry)*2))
    p = np.exp(-((x[e:f,a:b]-u)/rx)**2-((y[e:f,a:b]-v)/ry)**2)
    arr[e:f,a:b] += p[:,:,None]*c

for u,v in lamps:
    pool(u,v,53,53,(68,38,10))
    pool(u,v,12,12,(110,75,32))
for u,v in [(335,256),(689,256),(370,453),(654,453),(512,384)]:
    pool(u,v,55,41,(36,24,7))
pool(92,282,74,92,(0,53,31))
pool(512,70,91,61,(24,42,76))
pool(827,349,86,86,(8,20,34))
pool(71,38,88,45,(-21,-24,-27))
path = Path(__file__).resolve().parents[1]/'assets/floors/glass.webp'
Image.fromarray(np.clip(arr,0,255).astype('uint8')).save(path,quality=94,method=6)
print(path,path.stat().st_size)
