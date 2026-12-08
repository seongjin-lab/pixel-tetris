"""Draw the original Dusk Valley artwork at 160×344, with no resampling.

Usage: python3 ios/Art/generate_dusk.py
Only the standard library is required.
"""
import math
import random
import struct
import zlib
from pathlib import Path

W, H = 160, 344
pixels = [[0] * W for _ in range(H)]
rng = random.Random(57013)
colors = [
    0x251C46, 0x382451, 0x4B2C62, 0x60366D, 0x763F76, 0x8C487B, 0xA7527D, 0xBC5F80,
    0xD27687, 0xE69691, 0xF4B790, 0xF7D499,
    0x634E85, 0x514477, 0x423665, 0x322A56, 0x252648, 0x21233D, 0x171D31, 0x101B28,
    0x354356, 0x293747, 0x263D40, 0x334A45, 0x40574A, 0x566850, 0x6F7651, 0x9A9360,
    0x28243B, 0x4B3B57, 0x695270, 0x927087, 0xC18A91, 0x473042, 0x733E50, 0xA65457,
    0xD47763, 0xEDA178, 0xF4C684, 0xFFF0B3, 0x526081, 0x68769B, 0x344364, 0x121B2D,
]

def rect(x, y, w, h, c):
    x0, x1 = max(0, x), min(W, x+w)
    if x0 >= x1:
        return
    for row in range(max(0, y), min(H, y+h)):
        pixels[row][x0:x1] = [c] * (x1-x0)

def polygon(points, c):
    for y in range(max(0, min(v for _, v in points)), min(H, max(v for _, v in points)+1)):
        intersections = []
        py = y + 0.5
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            if min(ay, by) <= py < max(ay, by):
                intersections.append(ax + (bx-ax)*(py-ay)/(by-ay))
        intersections.sort()
        for a, b in zip(intersections[::2], intersections[1::2]):
            left, right = math.ceil(a-0.5), math.ceil(b-0.5)
            rect(left, y, right-left, 1, c)

def silhouette(ridge, c):
    polygon(ridge + [(W, H), (0, H)], c)

def line(x0, y0, x1, y1, c):
    steps = max(abs(x1-x0), abs(y1-y0), 1)
    for i in range(steps+1):
        rect(round(x0+(x1-x0)*i/steps), round(y0+(y1-y0)*i/steps), 1, 1, c)

def fleck(x0, y0, x1, y1, targets, variants, density):
    for _ in range(density):
        x,y = rng.randrange(x0,x1),rng.randrange(y0,y1)
        if pixels[y][x] not in targets:
            continue
        shade = rng.choice(tuple(sorted(variants)))
        for xx in range(x, min(W, x+rng.choice((1,1,2,3)))):
            if pixels[y][xx] in targets:
                pixels[y][xx] = shade

# Violet sky in hand-picked color bands. Stepped transitions sit behind the clouds.
bands = [(0,16,0),(16,37,1),(37,57,2),(57,81,3),(81,106,4),(106,127,5),
         (127,146,6),(146,162,7),(162,178,8),(178,195,9),(195,218,10),(218,H,11)]
for a,b,c in bands:
    rect(0,a,W,b-a,c)
    if a:
        for x in range(0,W,2):
            k=(x*3+7)%11
            if k in (0,1,3,6):
                rect(x,a-1,1,1,c)

def cloud(x,y,w,h,lit,body,shade):
    def shape(points,c):
        polygon([(x+round(u*w),y+round(v*h)) for u,v in points],c)
    shape([(0,.79),(.08,.73),(.13,.55),(.2,.55),(.27,.3),(.36,.28),
           (.42,.05),(.51,0),(.58,.15),(.65,.48),(.72,.42),(.81,.57),
           (.87,.76),(1,.84),(.96,.99),(.55,1),(.29,.96),(.08,.9)],lit)
    shape([(0,.82),(.17,.78),(.23,.58),(.37,.59),(.4,.31),(.51,.18),(.57,.31),
           (.6,.66),(.72,.51),(.87,.79),(1,.84),(.96,.99),(.52,1),(.22,.95)],body)
    shape([(.03,.89),(.22,.85),(.36,.87),(.47,.72),(.61,.8),(.7,.77),
           (.86,.92),(1,.87),(.97,1),(.5,1),(.22,.98)], shade)

for x,y,w,h,l,b,s in [(5,24,58,9,7,5,4),(98,39,66,14,9,6,5),(39,59,70,14,10,7,6),
                        (-7,88,56,12,10,7,6),(110,100,54,10,11,8,7),(61,133,45,6,10,8,7)]:
    cloud(x,y,w,h,l,b,s)
for x,y in [(12,14),(48,18),(89,15),(139,18),(149,50),(26,47),(77,31),(116,26)]:
    rect(x,y,1,1,8)
for x,y in [(29,24),(129,12)]:
    rect(x-1,y,3,1,10); rect(x,y-1,1,3,10)

# A series of angular mountain faces with narrow exposed ridges.
silhouette([(0,126),(16,114),(25,118),(39,100),(50,115),(63,123),(74,111),
            (91,142),(108,116),(124,127),(135,112),(153,134),(160,130)],12)
polygon([(28,121),(39,100),(48,112),(50,116),(42,109),(45,119),(39,114),(35,119)],9)
polygon([(113,127),(135,112),(143,124),(147,126),(138,124),(134,119),(129,122)],9)
silhouette([(0,111),(12,95),(22,76),(31,80),(41,103),(51,114),(63,140),(72,151),
            (89,160),(108,145),(120,144),(133,158),(147,139),(160,151)],14)
for pts,c in [
    ([(0,113),(22,76),(27,84),(14,111),(11,131),(0,145)],13),
    ([(22,76),(31,80),(41,103),(51,114),(63,140),(40,122),(39,111),(30,106)],12),
    ([(29,89),(36,107),(49,124),(53,139),(47,132),(41,128),(29,112),(25,102)],13),
    ([(0,151),(17,131),(29,111),(26,127),(14,144),(12,166),(0,172)],15),
    ([(52,126),(63,140),(72,151),(89,160),(82,165),(72,161),(67,153),(60,149)],13),
    ([(94,165),(108,145),(120,144),(133,158),(115,152),(103,162)],13),
    ([(132,160),(147,139),(160,151),(160,157),(151,149),(142,150)],12),
]:
    polygon(pts,c)
fleck(0,81,W,176,{13,14},{12,15},310)

# Forest ridges rendered as interleaving, ragged silhouettes.
silhouette([(0,148),(17,161),(36,158),(53,180),(69,181),(83,195),(103,186),(119,176),(140,185),(160,169)],16)
silhouette([(0,180),(21,183),(43,200),(69,210),(85,211),(107,196),(132,207),(160,200)],17)
silhouette([(0,211),(22,216),(41,237),(59,239),(82,253),(108,233),(123,228),(140,235),(160,222)],19)

def pine(x,bottom,h,shadow,lit):
    top=bottom-h
    rect(x,top+2,1,h-1,shadow)
    for k in range(2,h):
        if k > h*0.94:
            continue
        a=max(1, int(k*.27) - (k % max(3,h//4))//2)
        b=max(1, int(k*.24) - ((k+1)%max(4,h//5))//2)
        rect(x-a,top+k,a+b+1,1,shadow)
        if k%3 != 0 and k > h*.22:
            rect(x-a+1,top+k,max(1,a//2),1,lit)

for x in range(-2,163,3):
    b=round(175+18*math.sin(x*.041+1.1)+rng.randint(-8,5))
    pine(x,b,rng.randint(8,23),16,13)
for x in range(-1,161,3):
    b=round(213+13*math.sin(x*.052-1.1)+rng.randint(-8,7))
    pine(x,b,rng.randint(12,27),17,21)
for x in range(-2,163,4):
    b=round(252+17*math.sin(x*.063-1.5)+rng.randint(-6,8))
    pine(x,b,rng.randint(14,36),19,22)

# River and grass terraces lead the eye from the foreground toward the keep.
silhouette([(0,283),(20,271),(46,276),(63,259),(84,263),(107,257),(131,258),(160,249)],22)
polygon([(83,258),(79,267),(98,276),(103,287),(91,292),(62,296),(40,313),(30,331),(20,344),
         (89,344),(94,329),(93,314),(129,298),(126,284),(111,274),(95,270),(92,259)],42)
polygon([(83,258),(85,264),(110,275),(123,284),(122,292),(102,300),(71,303),(60,311),(76,310),
         (109,303),(131,293),(127,281),(114,273),(92,264),(90,258)],40)
for y in range(267,344,2):
    for x in range(22,130,3):
        if pixels[y][x] in (40,42) and rng.random()<.36:
            rect(x,y,rng.randint(1,4),1,rng.choice((40,41,12)))
silhouette([(0,294),(12,283),(24,286),(33,279),(49,285),(58,295),(65,313),(59,325),(53,344)],23)
polygon([(0,307),(8,298),(28,291),(40,298),(60,311),(62,324),(48,334),(30,344),(0,344)],24)
silhouette([(105,344),(112,318),(117,310),(131,292),(146,287),(160,289)],23)
polygon([(109,340),(126,324),(146,316),(160,306),(160,344),(109,344)],22)

# The Observatory: a distinct terraced, copper-roofed landmark in the right margin.
def masonry(x,y,w,h,base,light):
    rect(x,y,w,h,base)
    rect(x+w//2,y,w-w//2,h,light)
    for j in range(2,h-1,4):
        for i in range(0,w-1,4):
            u=x+i+(j%3)
            if u+2<x+w:
                rect(u,y+j,2,1,base if u >= x+w//2 else 28)

def roof(x,y,w,h):
    polygon([(x-2,y+h),(x+w//2,y),(x+w+2,y+h)],34)
    polygon([(x+w//2,y),(x+w+2,y+h),(x+w//2-1,y+h)],36)
    for j in range(3,h,3):
        a=x+w//2-round(j*(w/2+1)/h)
        b=x+w//2+round(j*(w/2+1)/h)
        for u in range(a+1,b,3):
            if pixels[y+j][u] in (34,36):
                rect(u,y+j,1+(j%2),1,37 if u>=x+w//2 else 35)
    rect(x-2,y+h,w+4,2,28)

masonry(119,225,22,46,30,31); roof(119,203,22,22)
masonry(111,241,13,28,29,30); roof(111,227,13,14)
masonry(138,239,14,33,30,32); roof(138,225,14,14)
rect(129,197,1,7,28)
rect(130,197,6,2,37)
for x,y,w,h in [(126,232,3,13),(134,246,3,17),(114,246,2,9),(144,245,3,12),(128,258,4,13)]:
    rect(x+1,y,w,h,32); rect(x,y,w,h,28); rect(x+1,y+2,1,3,38)
for x,y in [(124,236),(138,254),(146,251),(114,251)]:
    rect(x-1,y,1,2,37)

# Small bridge and lamplight, foliage clusters, cliff textures.
for x in range(89,120):
    yy=284+(x-104)**2//124
    rect(x,yy,1,4,29)
    if x%3==0: rect(x,yy-4,1,5,32)
    rect(x,yy-3,1,1,31)
for x,y in [(88,284),(119,284)]:
    rect(x,y-8,1,8,28); rect(x-1,y-8,3,2,38); rect(x,y-9,1,1,39)
fleck(0,274,W,344,{22,23,24},{23,24,25,26},1120)
for x,y,h in [(7,313,24),(18,309,33),(6,329,38),(151,310,33),(157,319,32),(136,332,28),
              (22,343,26),(10,343,22)]:
    pine(x,y,h,19,23)
for x,y in [(24,322),(31,332),(46,320),(140,325),(147,332),(125,339)]:
    for _ in range(13):
        xx,yy=x+rng.randrange(-5,6),y+rng.randrange(-4,5)
        if pixels[yy][xx] in (22,23,24,25,26):
            rect(xx,yy,1,1,rng.choice((6,8,10,25,27)))

def chunk(tag, data):
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xffffffff)

palette = bytes((rgb >> shift)&255 for rgb in colors for shift in (16,8,0))
image = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB",W,H,8,3,0,0,0)) +
         chunk(b"PLTE",palette) + chunk(b"IDAT",zlib.compress(b"".join(bytes([0,*row]) for row in pixels),9)) +
         chunk(b"IEND",b""))
out = Path(__file__).resolve().parents[1] / "Assets.xcassets" / "DuskValley.imageset" / "dusk-valley.png"
out.write_bytes(image)
