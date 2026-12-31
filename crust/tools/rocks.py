"""Original Strata pixel textures. Requires Pillow and NumPy."""
from PIL import Image, ImageDraw
from pathlib import Path
import math,random as r
import numpy as np
P=Path(__file__).resolve().parents[1]/'art'
r.seed(144)
rnd=np.random.default_rng(144)
def c(s):return tuple(bytes.fromhex(s))
def ink(hexes):return [c(j) for j in hexes.split()]
N=192
def noise(n):
 q=rnd.uniform(-1,1,(n,n))
 a=np.arange(N)/N*n; b=a.astype(int); f=a-b; f=f*f*(3-2*f)
 q=q[b]*(1-f[:,None])+q[(b+1)%n]*f[:,None]
 return q[:,b]*(1-f)+q[:,(b+1)%n]*f
o=Image.new('RGB',(N,N*8))
for i,pal in enumerate([
 '301f2a 442331 572c31 693737 804236 965036 a95b38 ba7448 d59157',
 '292032 382639 4d2c3a 64343f 7e4140 995142 b5694f c7835a dfa561',
 '282134 31293e 38304b 483648 614356 785469 956276 ac7a81 c49180',
 '181d32 222740 2d3549 323f54 41526a 536780 667e93 8a9ca6 a4b6ba',
 '201c38 2b2140 3d2a4a 4e3158 613a66 7a5275 965e89 b67d99 d79ba9',
 '142033 19293e 1a3446 1f4353 2e5564 386878 507e8b 6799a1 81b5b2',
 '241932 331d38 41223c 542843 6e3245 873d4f 9f4956 bc615b e28162',
 '1e1427 281629 341928 481c2a 592129 74292d 903a2f c05936 e58c47']):
 colors=ink(pal)
 y,x=np.mgrid[0:N,0:N]
 f=noise(4)*.78+noise(10)*.68+noise(22)*.46+noise(50)*.28+noise(130)*.16
 if i in (1,2,4,6):f+=np.sin(y*.327249+np.sin(x*.06545)*1.4+f)*.42
 q=np.clip((f*1.55+4.35).astype(int),1,7)
 t=Image.fromarray(np.uint8(np.asarray(colors)[q]))
 d=ImageDraw.Draw(t)
 for k in range(360 if i==0 else 250):
  x,y=r.randrange(N),r.randrange(N); w=r.randint(2,7 if i==0 else 14); h=r.randint(1,max(2,w*3//5))
  off=r.randint(-h//2,h//2); v=int(q[y,x]);j=max(1,min(7,v+r.choice([-2,-1,1])))
  for u in [x,x-N]:
   for z in [y,y-N]:
    pts=[(u,z+1),(u+w//3,z),(u+w-1,z+off),(u+w,z+off+1),(u+w-1,z+h+off),(u+1,z+h)]
    d.polygon(pts,colors[j]);d.line(pts[3:],colors[max(j-2,0)])
    if h>2:d.line(pts[1:3],colors[j+1])
 for k in range(930):
  x,y=r.randrange(N),r.randrange(N);v=int(q[y,x])
  if k%3==0:d.line((x,y,x+1,y),colors[min(8,v+2)])
  else:d.point((x,y),colors[max(0,v-2)])
 o.paste(t,(0,N*i))
o.save(P/'stone.png')
# turf at the surface, alternating tufts, fine roots and individual flowers
a=Image.new('RGBA',(N,56));d=ImageDraw.Draw(a)
for x in range(0,N,7):
 X=x;Y=25
 for j in range(r.randint(9,29)):
  d.point((X,Y),r.choice(['#5c3029','#b36236','#d58a48']))
  X+=r.choice([-1,0,0,1]);Y+=1
for x in range(N):
 h=int(math.sin(x*.3)*1.1+math.sin(x*.9))+r.randint(-1,1)
 for j,col in enumerate(['452833','8a5031','ac6338','655629','50642a','708629','9db232','d6d949']):
  d.line((x,20,x,34-j-h if j<4 else 32-j-h),c(col))
 d.line((x,25,x+r.randint(-2,2),21-r.randrange(7)),r.choice(ink('7f9c28 9ebe30 c9d440 e0dc51')))
for x in [6,50,59,85,123,154,181]:
 y=r.randint(8,18)
 d.line((x,22,x+2,y),'#587230');d.rectangle((x+1,y-1,x+3,y+1),r.choice(['#fff3ca','#ffad3d','#ffdab4']));d.point((x+2,y),'#ec7233')
a.save(P/'sod.png')
# vein inclusions with dark wells and hard specular facets
a=Image.new('RGBA',(4*24,7*24));d=ImageDraw.Draw(a)
for j,pal in enumerate(['7c3126 c45930 ee8944 ffc374 ffe1a0','24354d 627899 95b1c6 cedfeb f8ffff','8d4b23 d58a21 f7b62f ffdd57 fffda0','115369 208797 23c5be 77ffde d4fff6','723276 a550cc d984f2 f9bafa fff7ff','8f2744 e54152 ff6752 ffbb5b fff6aa','21416f 306ac9 6dacff a3edff ffffff']):
 cols=ink(pal)
 for i in range(4):
  pts=[(7,7),(16,6),(12,13),(6,18),(18,17)]
  for k,(x,y) in enumerate(pts):
   x+=24*i+r.randint(-1,1);y+=24*j+r.randint(-1,1)
   w=r.randint(2,4);h=r.randint(2,4)
   b=[(x-w,y+1),(x-1,y-h),(x+w,y-h+1),(x+w,y+1),(x+1,y+h),(x-w+1,y+h)]
   d.polygon([(u,v+1) for u,v in b],fill='#321f32',outline='#221832',width=2)
   d.polygon(b,fill=cols[0]);d.polygon(b[:4],fill=cols[2]);d.polygon(b[2:5],fill=cols[1]);d.line(b[0:3],cols[3]);d.line((x-1,y-h,x+1,y-h),cols[4])
a.save(P/'veins.png')
# Conifer with layered boughs. Overlapping needle clusters catch light on the right.
for n in [0,1]:
 a=Image.new('RGBA',(108,174));d=ImageDraw.Draw(a)
 d.polygon([(47,173),(53,8),(56,8),(61,173)],fill='#362834')
 for x in range(51,60,3):d.line((x,170,x,86),r.choice(['#78513d','#514039']))
 pal=ink('132935 163b3d 184d46 23614a 3b7950 609449 87aa51 b7c354' if not n else '162433 1a3440 21474b 275755 357464 4d865d 689854 99b65a')
 for j in range(10,-1,-1):
  y=5+j*13
  for side in (-1,1):
   w=int((6+j*4.1)*r.uniform(.78,1.05))
   for branch in range(3):
    reach=int(w*(1-.27*branch))
    Y=y+r.randrange(-3,4)+branch*3
    col=2+(side==1)+r.randint(-1,0)
    # Curving, stepped boughs with drooping clusters and sunlit tips.
    for u in range(reach,0,-1):
     q=u/max(1,reach)
     v=int(Y+q*14+math.sin(3*q)*4)
     h=int((1-q)*r.uniform(9,17))+r.randint(1,5)
     x=54+side*u
     d.line((x,v-h,x,v+r.randrange(4)),pal[max(0,col-2)])
     d.line((x,v-h,x,v-h//3),pal[col])
     if r.random()<.83:
      d.line((x,v-h,x+side*r.randint(0,3),v-h-r.randrange(2,7)),pal[min(7,col+r.randrange(1,4))])
     if u%4==0:d.line((x,v,x+side*3,v+r.randrange(4)),pal[col-1])
 d.line((54,6,54,0),pal[5])
 a.save(P/('pine%d.png'%n))
# warm lamp bloom
a=Image.new('RGBA',(96,96))
for y in range(96):
 for x in range(96):
  q=max(0,1-math.hypot(x-47.5,y-47.5)/48)
  a.putpixel((x,y),(255,191,85,int(180*q**2.8)))
a.save(P/'halo.png')
