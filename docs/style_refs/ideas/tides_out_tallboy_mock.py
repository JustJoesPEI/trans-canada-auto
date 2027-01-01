import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
exec(open('footmock.py').read().split('def duct(base):')[0])
R = 104          # the can's radius on screen
SQ = 0.42        # the top seen at an angle: its height over its width
BODY = 300       # how much of the side shows
TOP = (960, 370) # the middle of the top

def label():
    """The can's print, flat: as wide as the half of the can you see."""
    W, H = int(math.pi * R), BODY
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    sky = [(44,34,92),(120,48,120),(214,82,92),(246,146,72),(250,206,120)]
    for y in range(H):
        t = min(0.999, y / (H * 0.62)) * 4
        i0 = int(t); f = t - i0
        col = tuple(int(sky[i0][q]*(1-f) + sky[min(4,i0+1)][q]*f) for q in range(3))
        d.line((0, y, W, y), fill=col)
    # the sun going down behind the cliffs
    d.ellipse((W*0.58-46, H*0.62-46, W*0.58+46, H*0.62+46), fill=(255,226,150))
    # the sea, with the sun on it
    d.rectangle((0, H*0.62, W, H), fill=(34,58,96))
    for i in range(9):
        y = H*0.64 + i*7
        d.line((W*0.58-40+i*3, y, W*0.58+40-i*3, y), fill=(250,190,110), width=2)
    # red cliffs on the left, green on top, running into the sea
    cl = [(0,H*0.5),(W*0.18,H*0.47),(W*0.34,H*0.52),(W*0.44,H*0.6),(W*0.5,H*0.66),(0,H*0.66)]
    d.polygon(cl, fill=(168,60,36))
    d.line(cl[:5], fill=(92,132,60), width=5)
    # the lighthouse on the cliff: white, a red top, its beam
    lx, ly = W*0.2, H*0.47
    d.polygon([(lx-7,ly),(lx+7,ly),(lx+5,ly-44),(lx-5,ly-44)], fill=(246,244,236))
    d.rectangle((lx-8,ly-52,lx+8,ly-44), fill=(178,40,34))
    d.polygon([(lx-8,ly-52),(lx+8,ly-52),(lx,ly-60)], fill=(178,40,34))
    d.line((lx-6,ly-24,lx+6,ly-24), fill=(178,40,34), width=4)
    d.polygon([(lx+6,ly-50),(lx+110,ly-80),(lx+110,ly-58)], fill=(255,240,200))
    # the gold swoosh, as every brochure had
    d.arc((W*0.1, H*0.08, W*0.95, H*0.5), 195, 335, fill=(244,200,80), width=4)
    # the words
    def cen(y, txt, f, fill, stroke=(50,24,60), sw=3):
        d.text((W*0.5, y), txt, font=f, fill=fill, anchor="mm", stroke_width=sw, stroke_fill=stroke)
    cen(H*0.12, "SAND BAR BREWING CO.", font(BEBAS,20), (255,236,190), sw=2)
    cen(H*0.30, "Tide's Out", font(PEN,54), (255,250,236))
    cen(H*0.47, "I P A", font(BEBAS,30), (255,236,190))
    cen(H*0.78, "You're on Island time.", font(PEN,22), (255,250,236))
    cen(H*0.89, "Drink this piss, would ya.", font(PEN,22), (255,250,236))
    d.text((W*0.9, H*0.96), "473 ML", font=font(LIB,10), fill=(220,220,230), anchor="mm")
    d.text((W*0.12, H*0.96), "IT COULD CHANGE YOUR LIFE. IT WON'T.", font=font(LIB,8), fill=(220,220,230), anchor="lm")
    return im

def body(base):
    lab = label()
    W = lab.width
    out = Image.new("RGBA", (2*R, BODY + int(R*SQ)), (0,0,0,0))
    # wrap it round: each screen column sees the label at asin(x / R)
    for x in range(2*R):
        u = math.asin(max(-1, min(1, (x + 0.5 - R) / R)))
        lx = int((u / math.pi + 0.5) * (W - 1))
        col = lab.crop((lx, 0, lx+1, BODY))
        # the round of the can: darker to the sides, a shine off the top left
        shade = 0.55 + 0.45 * math.cos(u - 0.35)
        shine = max(0.0, 1 - abs(u + 0.55) / 0.12) * 0.5
        col = col.point(lambda v: int(min(255, v * shade + 255 * shine)))
        # the bottom edge follows the round of the can too
        drop = int(math.sqrt(max(0, R*R - (x + 0.5 - R)**2)) * SQ)
        out.paste(col, (x, drop))
    base.alpha_composite(out, (TOP[0]-R, TOP[1]))

def lid(base):
    S2 = 3   # drawn big and flat, then squashed into the angle
    F = Image.new("RGBA", (2*R*S2+40, 2*R*S2+40), (0,0,0,0))
    d = ImageDraw.Draw(F)
    c = (F.width//2, F.height//2); r = R*S2
    d.ellipse((c[0]-r,c[1]-r,c[0]+r,c[1]+r), fill=(170,174,180))
    d.ellipse((c[0]-r+10,c[1]-r+10,c[0]+r-10,c[1]+r-10), fill=(214,218,224))
    d.ellipse((c[0]-r+34,c[1]-r+34,c[0]+r-34,c[1]+r-34), fill=(120,124,130))
    d.ellipse((c[0]-r+46,c[1]-r+50,c[0]+r-46,c[1]+r-42), fill=(186,190,196))
    d.arc((c[0]-r+100,c[1]-r+100,c[0]+r-100,c[1]+r-100),0,360,fill=(206,210,216),width=7)
    a = math.radians(G[PK][0]); u = (math.cos(a), math.sin(a)/SQ); n = math.hypot(*u); u = (u[0]/n, u[1]/n); v = (-u[1], u[0])
    def P(x, y): return (c[0]+u[0]*y*S2+v[0]*x*S2, c[1]+u[1]*y*S2+v[1]*x*S2)
    pts = [P(math.cos(t)*34, 74+math.sin(t)*36) for t in [2*math.pi*i/40 for i in range(40)]]
    d.line(pts+[pts[0]], fill=(140,144,150), width=7)
    tab = [P(math.cos(t)*(36 if math.sin(t)<0 else 30), -8+math.sin(t)*(66 if math.sin(t)<0 else 58)) for t in [2*math.pi*i/48 for i in range(48)]]
    d.polygon([(x+12,y+20) for x,y in tab], fill=(0,0,0,80))
    d.polygon(tab, fill=(206,210,216)); d.line(tab+[tab[0]], fill=(150,154,160), width=5)
    hole = [P(math.cos(t)*22, -40+math.sin(t)*18) for t in [2*math.pi*i/36 for i in range(36)]]
    d.polygon(hole, fill=(0,0,0,0)); d.line(hole+[hole[0]], fill=(120,124,130), width=7)
    rv = P(0,6); d.ellipse((rv[0]-24,rv[1]-24,rv[0]+24,rv[1]+24), fill=(176,180,186))
    d.text(P(0,-100), "10¢ PE", font=font(LIB,30), fill=(130,134,140), anchor="mm")
    F = F.resize((F.width//S2, int(F.height/S2*SQ)), Image.LANCZOS)
    # a hole shows what's under it: cut it through
    base.alpha_composite(F, (TOP[0]-F.width//2, TOP[1]-F.height//2))

def can(base):
    sh = Image.new("RGBA", base.size, (0,0,0,0)); sd = ImageDraw.Draw(sh)
    sd.ellipse((TOP[0]-R+20, TOP[1]+BODY-20, TOP[0]+R+70, TOP[1]+BODY+int(R*SQ)+40), fill=(0,0,0,120))
    base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(14)))
    body(base); lid(base)
    tapes(base, (TOP[0], TOP[1]+BODY*0.45), rx=290, ry=268)

b = Image.open(S+"ui4/ui_online_chat.png").convert("RGBA")
can(b); b.convert("RGB").save(S+"foot_L.jpg", quality=92)
