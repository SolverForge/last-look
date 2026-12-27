"""Paint the museum's overhead sprite sheet. Run with Pillow; no runtime dependency."""
from PIL import Image, ImageDraw, ImageFilter, ImageColor
from math import cos, sin, tau
from random import Random
from pathlib import Path

rng = Random(621)
S = 5
sheet = Image.new('RGBA', (1024, 1024))
ink, bronze, gold, light = '#170f1c', '#814422', '#d79b48', '#fff1aa'


def start(w, h):
    global tile, d
    tile = Image.new('RGBA', (w*S, h*S))
    d = ImageDraw.Draw(tile)


def save(x, y):
    sheet.alpha_composite(tile.resize((tile.width*2//S, tile.height*2//S), Image.Resampling.LANCZOS), (2*x, 2*y))


def rect(x,y,w,h,c,r=0):
    d.rounded_rectangle((x*S,y*S,(x+w)*S-1,(y+h)*S-1), r*S, c)


def oval(x,y,a,b,c):
    d.ellipse(((x-a)*S,(y-b)*S,(x+a)*S,(y+b)*S),c)


def line(points,c,w=1):
    d.line([(x*S,y*S) for x,y in points], c, max(1,round(w*S)),joint='curve')


def poly(points,c):
    d.polygon([(x*S,y*S) for x,y in points],c)


def ball(x,y,r,colors):
    for i,c in enumerate(colors):
        t = i/len(colors)
        oval(x-r*t*.36,y-r*t*.41,r*(1-t),r*(1-t),c)


def frame(w,h,fill):
    for i,c in enumerate([ink,bronze,gold,'#49272a',fill]):
        rect(i,i,w-2*i,h-2*i,c,3)
    line([(2,h-4),(2,2),(w-4,2)],light,.65)
    for x in [3,w-4]:
        for y in [3,h-4]:ball(x,y,1.8,[bronze,gold,light])


def bloom(x,y,r,colors):
    for j in range(7):
        a = tau*j/7
        ball(x+r*.6*cos(a),y+r*.6*sin(a),r*.48,colors)
    ball(x,y,r*.4,[bronze,'#ffb326',light])


def leaves(x,y,r,tone):
    for i in range(21):
        a = i*2.399
        l = r*(1-i*.026)*rng.uniform(.76,1.08)
        def v(f,s):return (x+l*(cos(a)*f-sin(a)*s),y+l*(sin(a)*f+cos(a)*s))
        dark,mid,tip = rng.choice(tone)
        poly([v(0,0),v(.45,-.18),v(.7,-.14),v(1,.08),v(.59,.19),v(.3,.15)],dark)
        poly([v(.12,0),v(.46,-.17),v(.74,-.12),v(1,.08),v(.64,0)],mid)
        line([v(.19,0),v(.65,0),v(.95,.06)],tip,.45)
        for t in [.37,.5,.61]:line([v(t,0),v(t+.14,.12)],mid,.45)


foliage=[('#082b31','#277164','#79b57c'),('#0c403c','#569454','#b3d971'),('#083239','#438d77','#89d1a2')]
rose=['#6c1533','#ce3055','#ff8d8a']
white=['#978cbe','#e6d8fa','#fffff8']
# A linen banquet runner, damask hem, gilt porcelain, silver, glasses and roses.
start(54,232)
for i,c in enumerate([ink,bronze,gold,'#80645c','#d2ad89','#f0d7b6']):rect(i,i,54-2*i,232-2*i,c,8-i)
for x in [6,45]:
    rect(x,5,3,222,'#9b3441');rect(x+1,6,1,220,gold)
    for y in range(8,225,6):oval(x+1.5,y,1,1,light)
rect(20,1,14,230,'#832538');rect(22,1,10,230,'#af3842')
for j in range(5):
    y=24+46*j
    for a,c in [(14,bronze),(13,gold),(12,'#fcf3dd'),(10,'#8eaeae'),(9.3,'#e1ece0'),(8,gold),(7,'#b3c2bc'),(6,'#fff7dd')]:oval(27,y,a,a,c)
    for k in range(14):oval(27+10.9*cos(k*tau/14),y+10.9*sin(k*tau/14),.6,.6,'#276987')
    poly([(21,y+5),(25,y-7),(33,y+4)],'#591331');poly([(22,y+4),(25,y-7),(28,y+1)],'#e3424e');line([(22,y+4),(30,y+1)],gold,1.5)
    for x in [11,43]:
        line([(x,y-8),(x,y+8)],'#59424a',2);line([(x-.5,y-7),(x-.5,y+7)],'#fffaf3',.9)
    for x in [9.5,11,12.5]:line([(x,y-9),(x,y-4)],'#e1eef2',.9)
    oval(43,y-6,1.6,4,'#e4f0e9')
    for x in [14,39]:ball(x,y-15,3.8,['#735455','#e7ffff','#a72240','#ea6062'])
    if j<4:
        for x in [21,33]: leaves(x,y+23,8,foliage)
        for x in [21,27,33]:bloom(x,y+23,4,white if x==27 else rose)
save(0,0)
# Velvet seat, brass nailheads, split back rail.
start(32,38);frame(32,38,'#4e1327');rect(4,4,24,24,'#c24e55',5);rect(6,6,20,20,'#9b233d',5)
for x in [10,21]:
    for y in [11,20]:ball(x,y,1.6,[ink,bronze,gold])
rect(1,29,30,7,bronze,3);rect(2,29,28,2,light,1);rect(4,31,24,3,'#be5a49',1);save(60,0)
# Cloisonne pot with broad leaves.
start(48,48);ball(24,24,18,[ink,bronze,gold,'#26605e']);oval(24,24,13,13,ink);leaves(24,24,24,foliage);save(96,0)
# Brass vitrines: ruby necklace, butterfly specimens, boxed orders of merit.
for row in range(3):
    start(72,30);frame(72,30,['#411931','#0b3836','#422032'][row]);rect(5,5,62,20,['#642f49','#326154','#672e3e'][row],2)
    if row==0:
        for i in range(21):
            a=i/20;ball(11+50*a,8+11*sin(a*3.14),1.55,[bronze,gold,light])
        ball(36,20,5,[ink,gold,'#9a1638','#ff6478','#ffe6bc'])
    else:
        for j,x in enumerate([17,36,55]):
            if row==1:
                for side in [-1,1]:
                    for y,r in [(12,5),(18,3.5)]:
                        oval(x+side*4,y,r,r,ink);oval(x+side*4,y,r-1,r-1,['#da9141','#5cbcca','#c87aca'][j]);oval(x+side*5,y-1,1,1,light)
                line([(x,9),(x,21)],gold,1)
            else:
                rect(x-4,6,8,9,['#d45435','#3c6b92','#338879'][j]);rect(x-1,6,2,9,light)
                poly([(x+cos(i*tau/16)*(7 if i%2 else 4),17+sin(i*tau/16)*(7 if i%2 else 4)) for i in range(16)],gold);ball(x,17,3,[bronze,light])
    glaze=Image.new('RGBA',tile.size);ImageDraw.Draw(glaze).polygon([(6*S,5*S),(28*S,5*S),(16*S,25*S),(5*S,25*S)],(177,239,255,48));tile=Image.alpha_composite(tile,glaze);d=ImageDraw.Draw(tile);line([(4,24),(4,4),(67,4)],'#c4e6ed',1);save(148,row*32)
# Dense beds of orchids and ferns and a three-bowl lily fountain.
start(112,34);frame(112,34,'#0c282d')
for x in range(14,104,14):leaves(x,17,17,foliage)
for x in range(15,107,9):bloom(x,rng.randint(10,23),rng.uniform(2,5),rng.choice([white,rose]))
save(60,102)
start(112,68);frame(112,68,'#376d6e');rect(5,5,102,58,'#123b4b',9);rect(7,7,98,54,'#237a80',9)
for x in (29,56,83):
    for a in range(8,23,4):d.arc(((x-a)*S,(34-a)*S,(x+a)*S,(34+a)*S),20,285,'#70c6bd',3)
    ball(x,34,10,[ink,bronze,gold,'#fde1a0']);oval(x,34,7,7,'#327778');ball(x,34,4,['#68b9b1','#ace3d0','#f1ffed'])
    for j in range(8):
        a=j*tau/8;line([(x,34),(x+8*cos(a),34+8*sin(a)),(x+14*cos(a),34+14*sin(a))],'#afe8d7',.65);oval(x+14*cos(a),34+14*sin(a),1,1,'#eafff8')
for x,y in [(15,15),(60,14),(93,49),(39,52)]:
    oval(x,y,7,5,'#347645');bloom(x,y,4,white)
save(60,140)
# A gilded armillary with oblique meridians, engraved equator and brass sun.
start(104,68);frame(104,68,'#233a40')
for x in [12,92]:
    for y in [12,56]:ball(x,y,5,[ink,bronze,gold,light])
for a,b,rot in [(29,29,0),(24,24,0),(11,27,.56),(7,29,-1.03),(11,28,-.35)]:
    pts=[]
    for j in range(91):
        t=j*tau/90;u=a*cos(t);v=b*sin(t);pts.append((52+u*cos(rot)-v*sin(rot),34+u*sin(rot)+v*cos(rot)))
    line(pts,ink,3.4);line(pts,gold,2);line(pts[:45],light,.65)
for j in range(24):
    t=j*tau/24;ball(52+26*cos(t),34+26*sin(t),1.5,[bronze,light])
line([(19,48),(85,20)],bronze,4);line([(19,47),(85,19)],light,1);ball(52,34,9,[bronze,'#d58b23','#f9b743',light]);save(184,104)
# Upright harp strings inside a concert grand, ivory keys and open score.
start(100,60);frame(100,60,'#2d1820');rect(4,4,92,52,'#110f1b',6)
poly([(9,7),(84,7),(90,13),(89,21),(62,25),(50,40),(9,40)],'#ac6c36')
for x in range(12,86,3):line([(x,9),(x,max(18,38-max(0,x-45)*.7))],light,.6)
line([(14,11),(42,37),(77,10)],'#683317',3)
for i in range(28):
    x=9+i*2.92;rect(x,42,2.7,12,'#f8ebcf')
    if i%7 not in (2,6):rect(x+1.8,42,1.6,7,ink)
for x in (36,50):
    rect(x,24,13.7,16,'#fff1c8',1)
    for y in [27,29,31,34,36,38]:line([(x+2,y),(x+12,y)],'#644634',.35);oval(x+rng.randint(2,11),y,.7,.7,ink)
save(184,176)
# Tall velvet-backed partitions, fluted columns and deep buttoned leather.
for j,c in enumerate(['#386274','#15574e','#7c2537']):
    start(128,28);frame(128,28,c)
    for x in range(6,123,8):
        for a,b in [(0,'#152633'),(2,'#b68b65'),(3,c)]:rect(x+a,5,2,18,b)
    for x in [0,108]:
        rect(x,0,20,28,ink,2);rect(x+1,1,18,26,gold,2);rect(x+2,2,16,24,bronze,2);ball(x+10,14,8,[ink,bronze,gold,light]);ball(x+10,14,4,[ink,c])
    save(228,j*32)
start(128,36);frame(128,36,'#531b33');rect(4,4,120,28,'#b95356',5)
for j in range(5):
    x=9+22*j;rect(x,5,21,24,'#741d35',4);rect(x+1,6,19,21,'#a63348',5)
    for y in [12,22]:
        for k in [6,15]:
            line([(x+k-4,y-4),(x+k+4,y+4)],'#812032',1);line([(x+k-4,y+4),(x+k+4,y-4)],'#c05457',.8);ball(x+k,y,1.4,[ink,bronze,gold])
rect(4,28,120,5,'#751a2e',2);line([(7,29),(121,29)],'#e3856d',1);save(60,244)
# Carved jewel stand, empty tuft of velvet at centre.
start(38,38)
for radius,color in [(18,ink),(17,gold),(16,bronze),(14,'#29132b'),(12,'#5d273e')]:oval(19,19,radius,radius,color)
for k in range(20):ball(19+15*cos(k*tau/20),19+15*sin(k*tau/20),1.1,[bronze,light])
save(60,50)
# A row of hand-cut jade urns, a clockwork exhibition and a marble specimen cabinet.
start(100,24);frame(100,24,'#273543')
for x in [16,39,62,85]:
    ball(x,12,10,[ink,bronze,gold,'#357e77','#59afa4']);oval(x,12,5,5,bronze);oval(x,12,4,4,'#132b33');oval(x-3,7,2,1,light)
save(190,245)
# Paired ornamental palms framing the large centrepieces.
start(48,48);ball(24,24,19,[ink,bronze,gold,'#2c694d']);leaves(24,24,24,foliage)
for i in range(7):bloom(rng.randrange(12,36),rng.randrange(12,36),rng.uniform(2,4),rose)
save(96,50)
sheet.crop((0,0,720,562)).save(Path(__file__).resolve().parents[1]/'assets/floors/furniture.png',optimize=True)
