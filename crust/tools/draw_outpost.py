"""Original low resolution cutouts for the mountain trading post.

Run with Python and Pillow. All coordinates refer to the native pixel grid.
"""
import random
from pathlib import Path
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parents[1] / 'art'
ART.mkdir(exist_ok=True)
r = random.Random(71)
ink, shadow, dark, mid, wood, oak, sun = (
    '241c2b', '3e2631', '603335', '854139', 'b35e3d', 'd88949', 'ffc36b')
iron, slate, blue, frost = '293047','465370','6487a1','a0c6d1'
gold, amber, light, spark = 'd78022','ffb92c','ffe66d','fffbc9'


def canvas(w, h):
    global img, d
    img = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(img)


def box(x, y, u, v, c):
    d.rectangle((x,y,u,v), '#' + c)


def dot(x, y, c):
    d.point((x,y), '#' + c)


def line(c, *xy, w=1):
    d.line(xy, '#' + c, width=w)


def shape(c, *xy, edge=None):
    d.polygon(xy, '#' + c, outline=('#' + edge if edge else None))


def head(x, y):
    # Helmet, lamp, curls, face and ear. Pixel clusters share a common palette.
    palette = dict(X=ink, d=shadow, b='713330', c='b54d2a', g=gold, y=amber,
                   h=light, w=spark, t=slate, s=iron, o='cf6641',
                   p='fa9956', f='ffc57a', a='ffda99', l=frost)
    for j, row in enumerate([
        "       XXXXXXXX",
        "     XXggyyyyhhXXX",
        "    XcgyyhwhyyyyyyX",
        "   XcgghwhhyyyhyyyyXXX",
        "  XcggyhyyyyyyhyyXXltXX",
        "  XggyyyyyyyyyhyyXlstwwX",
        " XbccggyyyyyygygyXtshwwX",
        " XdddbccgggggbcbgXssyhhX",
        " XbstttsssssssssssXXssX",
        "XXcbbccggggggyyyyyyyygXX",
        "XgggghhyyyyyyyyhhhhhhhhX",
        " XccbbccccggggggggggccX",
        " XddbbdddddbbbooooooXX",
        "  XbdXppXdbooffffbffX",
        " XXddXoppoopffffXXffX",
        " XbdXXbppbopffffXXffaX",
        "  XXdbdobbooppppfffaaX",
        "  XdXddbbbooppppfffXX",
        "   XXdbbboooooffbffX",
        "     XbbbboooopppfX",
        "      XdbbbbbooooX",
        "       XXXXXXXXXX",
    ]):
        for i, cell in enumerate(row):
            if cell != ' ':
                dot(i+x,j+y,palette[cell])


def leg(x, y, u, v, far):
    # Joint centres, with boot soles four pixels below the ankle.
    cloth, seam = ('193344','265162') if far else ('215068','337d86')
    for c, width in [(ink, 9), (cloth, 6)]:
        line(c,x,y,(x+u)//2+1,(y+v)//2,u,v,w=width)
    line(seam,x+2,y,u+2,v-2,w=2)
    shape(shadow,u-4,v-3,u+3,v-3,u+3,v-1,u+6,v,u+6,v+3,u+5,v+4,u-4,v+4,edge=ink)
    box(u-3,v-2,u+2,v-1,dark if far else wood)
    box(u-1,v,u+4,v+1,mid if far else wood)
    line(oak if far else sun,u+2,v,u+4,v)
    line(dark,u-2,v+3,u+4,v+3)


def miner():
    sheet = Image.new('RGBA',(320,48))
    for n, (bob, a, b, flap) in enumerate([
        (0,24,43,0), (1,24,43,1), (0,29,42,-2), (1,21,43,0),
        (0,10,39,1), (1,17,40,-1), (-1,28,38,3), (0,24,43,-5)
    ]):
        canvas(40,48)
        u,v = [(14,43),(14,43),(10,39),(17,40),(29,42),(21,43),(12,41),(12,39)][n]
        y = 25+bob
        leg(22,y+10,u,v,True)
        leg(17,y+10,a,b,False)
        # Rear arm peeking through and bedroll pack.
        box(23,y-1,29,y+6,ink)
        box(24,y,28,y+4,'459794')
        shape(mid,5,y-2,8,y-5,15,y-5,18,y+8,15,y+11,6,y+11,4,y+9,edge=ink)
        box(6,y-2,13,y+8,wood)
        box(5,y+1,14,y+3,dark)
        box(5,y-2,13,y+1,oak)
        line(sun,6,y-3,12,y-3)
        box(8,y-3,10,y+8,dark)
        box(8,y+1,10,y+3,amber)
        dot(9,y+2,mid)
        line(oak,6,y+6,7,y+6)
        # Overalls, seams, utility belt.
        shape('255165',14,y-3,23,y-3,26,y+2,26,y+11,23,y+13,14,y+13,12,y+11,12,y+3,edge=ink)
        box(15,y+2,24,y+8,'39818a')
        box(22,y+1,24,y+6,'60b5a2')
        line('193344',18,y,22,y+5,22,y+8,w=2)
        box(12,y+8,25,y+10,shadow)
        box(21,y+8,24,y+10,amber)
        line(mid,22,y+9,23,y+9)
        box(14,y+8,17,y+11,wood)
        line(sun,14,y+8,17,y+8)
        head(10,y-21)
        # Scarf tails are offset for each stride.
        shape('ba3025',15,y-2,10,y-4,5,y-4+flap,1,y-2+flap,4,y-1+flap,
              2,y+2+flap,8,y+flap,15,y+2,edge=ink)
        line('ff642d',4,y-2+flap,8,y-3+flap,12,y-2)
        shape('b12826',13,y-3,22,y-1,28,y-2,27,y+2,23,y+3,16,y+2,12,y,edge=ink)
        line('ff5b28',14,y-2,21,y,26,y-1,w=2)
        line('ffac40',23,y,26,y-1)
        # Bent foreground sleeve and leather glove. Palm pivot remains fixed.
        shape('256072',15,y+1,20,y+1,23,30,26,30,25,35,19,35,14,y+6,edge=ink)
        box(16,y+2,20,y+4,'409999')
        line('71c3a8',17,y+2,20,y+2)
        line('183348',20,34,24,34)
        line(oak,22,31,23,33,w=2)
        shape(wood,24,29,26,26,30,26,32,28,32,31,29,33,25,33,edge=ink)
        box(26,28,30,30,oak)
        line(sun,27,27,30,27)
        line(dark,28,31,31,31)
        dot(26,29,sun)
        sheet.paste(img,(n*40,0))
    sheet.save(ART / 'miner.png')


def board(x,y,u,v,colors=(shadow,wood,oak)):
    edge, base, glint = colors
    box(x,y,u,v,edge)
    box(x+1,y+1,u-1,v-1,base)
    line(glint,x+1,y+1,u-1,y+1)
    for _ in range((u-x)//7):
        a = r.randint(x+2,u-3)
        b = r.randint(y+2,v-1)
        line(r.choice([glint,edge]),a,b,min(a+r.randint(1,4),u-1),b)


def timber(x,y,v):
    box(x-3,y,x+3,v,ink)
    box(x-2,y,x+2,v,mid)
    box(x,y,x+1,v,wood)
    line(oak,x+2,y,x+2,v)
    for j in range(y+4,v,9):
        line(r.choice((dark,oak)),x,j,x,j+3)
    for j in (y+3,v-4):
        box(x-3,j-1,x+3,j+2,iron)
        line(slate,x,j,x+3,j)
        dot(x+1,j,frost)


def window(x,y,w,h):
    box(x-3,y-3,x+w+3,y+h+4,ink)
    box(x-2,y-2,x+w+2,y+h+2,oak)
    box(x-1,y-1,x+w+1,y+h+1,shadow)
    for i in range(h+1):
        line(['cc582b','f78426',amber,'ffcf45',light,spark][min(5, i*6//h)],x,y+i,x+w,y+i)
    for i in range(2,w-1,6):
        line('ffe573',x+i,y+4,x+i-1,y+6)
    for i in (w//2-1,w//2):
        line(dark,x+i,y,x+i,y+h)
    line(dark,x,y+h//2,x+w,y+h//2,w=2)
    board(x-4,y+h+2,x+w+4,y+h+6)


def crate(x,y):
    board(x,y,x+18,y+17,(ink,mid,oak))
    for i in range(3,17,4):
        line(dark,x+i,y+2,x+i,y+15)
    for c,w in ((dark,5),(wood,3),(oak,1)):
        line(c,x+2,y+15,x+16,y+2,w=w)
    for i in (1,15):
        box(x+1,y+i,x+17,y+i+1,oak)
        for j in (2,16):
            dot(x+j,y+i,shadow)
    line(sun,x+3,y+1,x+12,y+1)


def barrel(x,y):
    shape(ink,x-8,y,x+8,y,x+10,y+7,x+10,y+13,x+8,y+20,x-8,y+20,x-10,y+13,x-10,y+7)
    for i,c in enumerate((dark,mid,wood,oak,wood)):
        a = x-8+i*3
        line(c,a,y+1,a+i-2,y+10,a,y+18,w=2)
    for j in (1,5,14,18):
        w = 8 if j in (1,18) else 9
        box(x-w,y+j,x+w,y+j+1,iron)
        line(slate,x-4,y+j,x+w-1,y+j)
        line(frost,x+3,y+j,x+5,y+j)


def lamp(x,y):
    box(x-5,y+2,x+5,y+13,ink)
    box(x-4,y+3,x+4,y+12,gold)
    box(x-3,y+4,x+3,y+11,light)
    box(x-1,y+5,x+1,y+11,spark)
    shape(iron,x-6,y+3,x-2,y-1,x+2,y-1,x+6,y+3,edge=ink)
    line(oak,x,y,x+3,y+2)
    box(x-4,y+13,x+4,y+14,shadow)
    dot(x+2,y+13,oak)


def outpost():
    canvas(150,112)
    # Fieldstone footings and weathered log siding.
    box(22,46,128,110,ink)
    for j in (102,107):
        for i in range(20,124,12):
            x = i+r.randint(-1,1)
            box(x,j,x+10,j+3,r.choice([slate,'5a5361','7f6865']))
            line('a98774',x+1,j,x+9,j)
            line(iron,x,j+3,x+3,j+3)
    for j in range(47,99,5):
        board(23,j,127,j+5,r.choice([(shadow,mid,wood),(shadow,'713539','a85036')]))
    for x in (25,61,101,125):
        timber(x,48,98)
    for x in (33,108):
        window(x,61,20 if x==33 else 10,18)
    # Chimney, darkened above the flue.
    box(30,4,47,31,ink)
    for j in range(6,31,5):
        for i in range(3):
            x=31+i*5
            box(x,j,x+4,j+3,r.choice((mid,wood,'976160')))
            line(oak,x+1,j,x+3,j)
    box(28,2,49,7,ink)
    box(29,3,48,5,slate)
    line(frost,30,3,47,3)
    line(iron,30,4,36,4)
    # Shingle courses follow the roof pitch, staggered joints.
    shape(iron,7,49,26,15,123,15,143,49,142,53,9,53,edge=ink)
    for row in range(5):
        y=17+row*6
        left=27-3*row
        for x in range(left,150-left,9):
            u=min(x+8,149-left)
            c=r.choice(('344061','3f5270','455d7a','496888'))
            shape(c,x,y,u,y,u+3,y+7,x-3,y+7,edge=iron)
            line(blue,x+1,y+1,x-1,y+5)
            line(r.choice((slate,blue,'7798aa')),x-1,y+5,u+1,y+5)
            dot(u,y+4,blue)
    board(22,13,127,18,(ink,slate,frost))
    board(8,47,142,53,(ink,mid,oak))
    for x,u in ((25,9),(124,141)):
        for c,w in ((ink,7),(wood,5),(sun,1)):
            line(c,x,15,u,49,w=w)
        box(u-3,47,u+3,53,shadow)
        box(u-2,48,u+2,52,wood)
        dot(u,50,sun)
    # Recess, panelled front door and steps.
    box(65,51,97,98,ink)
    for x in range(69,93,5):
        box(x,62,x+3,97,mid)
        line(wood,x+3,65,x+3,96)
    window(74,65,13,10)
    board(68,91,93,96)
    for y in (63,88):
        box(68,y,74,y+1,iron)
        dot(70,y,frost)
    box(88,82,91,87,shadow)
    box(89,83,91,85,gold)
    dot(90,83,spark)
    board(15,97,134,102,(ink,mid,oak))
    for n in range(3):
        y=98+n*5
        board(62-4*n,y,101+4*n,min(111,y+5),(ink,mid,sun))
    # Projecting gable, rafters and ornamental braces.
    shape(shadow,46,51,81,19,116,51,112,56,51,56,edge=ink)
    for j in range(6):
        a=3+j*5
        board(81-a,25+j*5,81+a,30+j*5,(shadow,mid,wood))
    for x in (56,106):
        side = 1 if x < 81 else -1
        for c,w in ((ink,5),(wood,3)):
            line(c,x,54,x+side*6,62,w=w)
    for x in (44,118):
        for c,w,dy in ((ink,9,0),(wood,6,0),(oak,2,-1),(iron,5,-5),(blue,3,-5),(frost,1,-6)):
            line(c,81,22+dy,x,53+dy,w=w)
        box(x-3,48,x+3,55,ink)
        box(x-2,49,x+2,54,wood)
        dot(x,51,sun)
    box(78,17,84,24,ink)
    box(79,18,83,23,oak)
    dot(81,21,shadow)
    # Inlaid pick on a carved sign.
    for x in (69,93):
        line(ink,x,37,x,45,w=2)
    box(62,40,100,60,ink)
    for y in (41,47,53):
        board(63,y,99,y+6,(dark,mid,wood))
    for y in (41,59):
        line(sun,65,y,97,y)
    for x in (65,97):
        for y in (44,56):
            dot(x,y,amber)
    line(shadow,73,56,85,44,w=5)
    line(oak,73,56,85,44,w=3)
    line(sun,73,55,84,44)
    shape(frost,74,43,81,42,86,45,90,50,91,55,86,50,81,46,edge=ink)
    line(spark,77,43,81,43,85,45,89,50)
    # Hanging lamps, cut lumber and supplies.
    for x in (16,134):
        line(ink,x,51,x,61,w=2)
        lamp(x,60)
    crate(17,80)
    crate(4,94)
    barrel(35,91)
    barrel(119,91)
    crate(128,94)
    img.save(ART / 'outpost.png')


def cart():
    canvas(64,48)
    # Chunky rock and quartz silhouettes rising above the reinforced lip.
    shape(iron,5,17,11,11,18,10,22,5,28,6,37,3,42,9,48,8,58,18,edge=ink)
    for x,y in [(12,12),(22,7),(34,6),(46,10),(31,13),(51,14)]:
        shape(slate,x-4,y+1,x+1,y-2,x+5,y,x+7,y+7,x-4,y+6,edge=ink)
        line(blue,x-3,y+1,x+1,y-1,x+4,y)
        line(iron,x+4,y+2,x+5,y+6,w=2)
    for x,y,b,(deep,base,shine) in [
        (16,5,4,(gold,amber,light)), (30,1,-2,('186485','25bbbe','87ffdf')),
        (41,6,-5,('186485','25bbbe','87ffdf')), (46,11,1,(gold,amber,light)),
        (23,10,3,('933d54','ed6354','ffb077'))]:
        shape(deep,x,y,x+4,y+4,x+b+3,18,x+b-4,18,x-3,y+4,edge=ink)
        shape(base,x,y+1,x+1,y+5,x+b,17,x+b-3,17,x-2,y+4)
        line(shine,x-2,y+4,x,y+1,x+3,y+4,x-2,y+4)
        dot(x,y+2,spark)
    shape(iron,5,17,58,17,52,38,11,38,edge=ink)
    for j in range(3):
        board(9+j,19+j*5,54-j,24+j*5,(iron,'485877','6d8ca3'))
    for x,u in ((9,13),(30,30),(54,50)):
        line(iron,x,20,u,35,w=5)
        line(blue,x+1,20,u+1,35)
        for j in (22,31):
            a = x+(u-x)*(j-20)//15
            dot(a,j,frost)
    board(3,15,60,20,(ink,slate,frost))
    board(8,34,55,39,(ink,iron,blue))
    for x in (18,45):
        for rad,c in ((6,ink),(5,blue),(4,iron),(2,slate),(1,frost)):
            d.ellipse((x-rad,41-rad,x+rad,41+rad),'#'+c)
        line(frost,x-2,36,x+1,36)
        line(slate,x-2,46,x+2,46)
    img.save(ART / 'cart.png')


if __name__ == '__main__':
    miner()
    outpost()
    cart()
