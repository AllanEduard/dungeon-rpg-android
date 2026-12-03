"""Generate the original scenery textures from the shared world layout."""
import json
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
LAYOUT = json.loads((ROOT / "data/world_layout.json").read_text())
ASSETS = ROOT / "assets"
INK = "#252526"
WOOD = "#735040"
TRIM = "#bb8e63"
ASH = "#535652"
MORTAR = "#807a6b"
GOLD = "#e7bc79"
ROOFS = [
    ("#522f2e", "#86503d", "#ae6950"),
    ("#234743", "#38635c", "#518179"),
    ("#393e46", "#515866", "#727985"),
    ("#4c472c", "#71693c", "#938550"),
    ("#4e2c3d", "#754252", "#9d5962"),
    ("#35374e", "#505171", "#6c668e"),
]
ROOMS = [
    ("#65503f", "#817054", "#95704d"), ("#604a37", "#7c6249", "#647d6a"),
    ("#4b4946", "#67625b", "#9e6a4d"), ("#58533b", "#706647", "#889465"),
    ("#564338", "#765b47", "#a3625a"), ("#433b4a", "#615367", "#82769c"),
]


class Scene:
    def __init__(self, width, height, ground, seed):
        self.image = Image.new("RGB", (width // 2, height // 2), ground)
        self.d = ImageDraw.Draw(self.image)
        self.rng = random.Random(seed)

    def box(self, x, y, w, h, color, outline=None):
        if w <= 0 or h <= 0:
            return
        self.d.rectangle((x // 2, y // 2, (x + w - 1) // 2, (y + h - 1) // 2), fill=color, outline=outline)

    def oval(self, x, y, w, h, color, outline=None):
        self.d.ellipse((x // 2, y // 2, (x + w) // 2, (y + h) // 2), fill=color, outline=outline)

    def poly(self, points, color, outline=None):
        self.d.polygon([(x // 2, y // 2) for x, y in points], fill=color, outline=outline)

    def line(self, points, color, width=2):
        self.d.line([(x // 2, y // 2) for x, y in points], fill=color, width=max(1, width // 2))

    def save(self, name):
        self.image.save(ASSETS / name, optimize=True)


def grass(s):
    darks = ["#334638", "#394f3f", "#3b523e", "#3d533e", "#41573f", "#435a43"]
    for y in range(0, 840, 12):
        for x in range(0, 1440, 12):
            s.box(x, y, 12, 12, s.rng.choice(darks))
            if s.rng.randrange(7) == 0:
                s.line([(x + 2, y + 8), (x + 5, y + 3), (x + 6, y + 8)], s.rng.choice(["#5b7051", "#647a52"]))
    for i in range(320):
        x, y = s.rng.randrange(28, 1410), s.rng.randrange(24, 810)
        s.box(x, y, 4, 2, s.rng.choice(["#6d7b50", "#829463", "#b39468", "#ac9b90"]))
        if i % 4 == 0:
            s.box(x + 2, y + 2, 2, 4, "#637c46")


def path(s, x, y, w, h):
    s.box(x - 3, y - 3, w + 6, h + 6, "#5d5b43")
    s.box(x, y, w, h, "#917b58")
    s.box(x + 4, y + 4, w - 8, h - 8, "#a89168")
    for i in range(max(9, w * h // 90)):
        px = s.rng.randrange(x, x + w - 4)
        py = s.rng.randrange(y, y + h - 3)
        s.box(px, py, s.rng.choice([2, 4, 6]), 2, s.rng.choice(["#aa966f", "#9b855f", "#8a785a", "#b8a17b"]))


def stones(s, x, y, w, h, color=MORTAR):
    s.box(x, y, w, h, color)
    for j in range(0, h, 8):
        s.box(x, y + j, w, 2, "#555550")
        for i in range(8 + (j // 8 % 2) * 10, w - 3, 21):
            s.box(x + i, y + j, 2, min(8, h - j), "#5f6058")
            if i + 6 < w:
                s.box(x + i + 2, y + j + 2, 5, 2, "#989285")


def tree(s, x, y, pine=False):
    s.oval(x - 31, y - 7, 65, 23, "#2c3833")
    s.box(x - 4, y - 21, 9, 33, "#614c3c", INK)
    if pine:
        for y0, w, tone in [(-64, 52, "#233f39"), (-50, 45, "#2d4b40"), (-60, 33, "#3d5c48")]:
            s.poly([(x, y + y0 - 13), (x - w // 2, y + y0 + 28), (x + w // 2, y + y0 + 28)], tone, "#233b33")
        s.line([(x, y - 69), (x - 10, y - 48)], "#557759")
    else:
        for dx, dy, w, h, tone in [(-30,-40,57,38,"#2b4436"),(-26,-48,37,38,"#3d5940"),
                                   (-7,-52,32,38,"#4a6244"),(-19,-57,30,32,"#556e47")]:
            s.oval(x + dx, y + dy, w, h, tone, "#344b3b")
    for _ in range(14):
        xx, yy = x + s.rng.randint(-17, 17), y - s.rng.randint(20, 44)
        s.box(xx, yy, 3, 2, s.rng.choice(["#60794f", "#4c6650", "#6b8056"]))


def chimney(s, x, y, height):
    stones(s, x, y, 17, height, "#86685c")
    s.box(x - 3, y - 2, 22, 5, "#a68876", INK)
    s.box(x + 3, y - 6, 12, 4, "#454040")


def window(s, x, y, w=22, h=24):
    s.box(x-3, y-3, w+6, h+7, "#503d35", INK)
    s.box(x, y, w, h, "#e9b36c")
    s.box(x+2, y+2, w-4, h-4, "#fac987")
    s.box(x + w // 2 - 1, y, 3, h, WOOD)
    s.box(x, y+h//2, w, 2, WOOD)
    s.box(x-3, y+h, w+6, 4, TRIM)


def roof(s, x, y, w, h, tone, form="hip"):
    a, b, c = tone
    if form == "gable":
        points = [(x-8,y+h),(x+w//2,y-13),(x+w+8,y+h)]
    elif form == "round":
        points = [(x-8,y+h),(x-4,y+16),(x+18,y+4),(x+w-18,y+4),(x+w+4,y+16),(x+w+8,y+h)]
    elif form == "steep":
        points = [(x-10,y+h),(x+15,y+9),(x+w//2,y-13),(x+w-15,y+9),(x+w+10,y+h)]
    else:
        points = [(x-10,y+h),(x+7,y+9),(x+w-7,y+9),(x+w+10,y+h)]
    s.poly(points,b,INK)
    for row in range(13, h, 8):
        if form == "gable":
            inset = max(0, int(w/2 * (h-row)/(h+13)) - 2)
        elif form == "steep":
            inset = max(-5, 20 - row // 2)
        else:
            inset = max(-6, 8-(row-9)//3)
        s.line([(x+inset,y+row),(x+w-inset,y+row)],a)
        for xx in range(x+inset+12 + row%3*4,x+w-inset-2,18):
            s.box(xx,y+row+2,2,min(6,h-row-1),a)
            s.box(xx+3,y+row+2,6,2,c)
    s.line(points, a, 5)
    s.line([(x-7,y+h-2),(x+w+7,y+h-2)],c, 3)
    s.box(x-7,y+h,w+14,5,INK)


def house(s, index, at, size):
    cx, y = at
    w, h = size
    x, top = cx - w // 2, y - h
    tone = ROOFS[index]
    s.oval(x-11,y-19,w+24,34,"#3c4333")
    if index in (2, 5):
        stones(s,x,y-64,w,64,"#818075" if index == 2 else "#747080")
    else:
        s.box(x,y-61,w,61,"#b08d6b",INK)
        for off in range(10,w-4,29):
            s.box(x+off,y-59,4,56,"#67483d")
        s.box(x,y-17,w,4,"#765343")
        if index == 4:
            stones(s,x,y-19,w,19)
    shape = ["gable", "hip", "hip", "round", "steep", "steep"][index]
    roof(s,x,top,w,h-54,tone,shape)
    if index in (0, 2):
        chimney(s, x+w-48, top+6, 36 if index==0 else 52)
    if index == 4:
        roof(s,cx-36,top-9,72,47,tone,"gable")
        s.box(cx-11, y-61, 22, 26, "#523e44", INK)
        s.poly([(cx-8,y-58),(cx+8,y-58),(cx+7,y-50),(cx,y-43),(cx-7,y-50)], GOLD)
    if index == 5:
        roof(s, x+w-42, top-2, 42, 51, tone, "gable")
    for off in (-w//3, w//3):
        window(s,cx+off-12,y-48,24,22)
    if index == 1:
        s.box(x+4,y-53,w-8,14,"#476558",INK)
        for off in range(6,w-12,19):
            s.box(x+off,y-53,9,13,"#c3aa82")
        s.box(x+5,y-40,w-10,4,"#354c47")
    if index == 3:
        for off in (-w//3, w//3):
            furniture(s,"herbs",[cx+off-20,y-19,41,16])
        s.line([(x+15,y-54),(x+47,y-54)],TRIM,3)
        for off in (18,25,34,42):
            s.line([(x+off,y-54),(x+off-3,y-44)],"#738b51",2)
    if index == 4:
        for off in (-48, 33):
            s.poly([(cx+off,y-47),(cx+off+15,y-47),(cx+off+15,y-19),
                    (cx+off+7,y-24),(cx+off,y-19)],"#8d4655",INK)
            s.box(cx+off+6,y-42,3,11,GOLD)
    if index == 5:
        for k in (-44,44):
            s.poly([(cx+k,y-47),(cx+k+9,y-35),(cx+k,y-24),(cx+k-9,y-35)],"#7fbab3",INK)
            s.line([(cx+k,y-42),(cx+k,y-29)],"#c2d7c1")
    s.box(cx-21,y-40,42,39,"#60483c",INK)
    s.box(cx-15,y-36,30,34,"#2e292b")
    s.box(cx-11,y-33,22,31,"#4c3832")
    s.box(cx-11,y-32,3,28,"#674b38")
    s.box(cx+5,y-14,3,3,GOLD)
    s.box(cx-27,y-3,54,6,TRIM,INK)
    # A compact carved sign is lettered by the scene renderer.
    s.box(cx-60,y-55,120,17,"#513c36",INK)
    s.box(cx-56,y-53,112,12,"#634b3d")


def furniture(s, name, r):
    x,y,w,h = r
    s.oval(x-3,y+h-9,w+8,15,"#40372e")
    if name == "well":
        s.oval(x,y,w,h,"#7f8072",INK)
        s.oval(x+7,y+5,w-14,h-16,"#4c5555",INK)
        s.oval(x+12,y+11,w-24,h-24,"#344649")
        s.line([(x+11,y+25),(x+18,y+29),(x+w-17,y+25)],"#71908a")
        s.box(x-1,y+1,6,h-10,WOOD,INK)
        s.box(x+w-4,y+1,6,h-10,WOOD,INK)
        roof(s,x-2,y-30,w+4,30,ROOFS[0],"hip")
        return
    if name == "fence":
        for xx in range(x,x+w,12):
            s.box(xx,y-4,5,h+5,"#aa8358",INK)
        s.box(x,y+4,w,5,"#765b3f",INK)
        return
    if name in ("hearth","forge"):
        stones(s,x,y,w,h)
        s.box(x+11,y+8,w-22,h-13,"#362a29",INK)
        s.oval(x+15,y+15,w-30,h-17,"#8f4e3b")
        for q in range(4):
            px = x+w//2-14+q*8
            s.poly([(px,y+h-7),(px+1,y+18-q%2*7),(px+8,y+h-6)], "#ea9b57" if q%2==0 else "#f4c273")
        s.box(x-4,y+h-6,w+8,9,"#969080",INK)
        return
    if name in ("potions","shelves","books","weapon_rack","board"):
        s.box(x,y,w,h,"#61453b",INK)
        s.box(x+3,y+3,w-6,h-6,"#3e3330")
        for ddy in [4,h//2,h-6]:
            s.box(x+2,y+ddy,w-4,4,"#a57a55")
        if name == "board":
            for off in range(8,w-8,15):
                s.box(x+off,y+7,10,min(h-12,10+off%11),"#cfb985",INK)
            return
        for off in range(8,w-8,13):
            for row in [0,1]:
                px,py=x+off,y+8+row*h//2
                color=s.rng.choice(["#7c9f87","#b48289","#bca178","#806290","#ae7655"])
                if name == "weapon_rack":
                    s.line([(px,py+1),(px+8,py+max(5,h//2-9))],"#b4b6ad",3)
                else:
                    s.box(px,py,6,min(10,h//2-6),color,INK)
                    if name in ("potions","shelves"):
                        s.box(px+2,py-3,3,4,GOLD)
        return
    if name == "bed":
        s.box(x,y,w,h,"#79533f",INK)
        s.box(x+4,y+3,w-8,13,"#d0b080",INK)
        s.box(x+6,y+19,w-12,h-25,"#aa685c",INK)
        s.box(x+7,y+28,w-14,2,"#d89975")
        s.box(x+7,y+h-9,w-14,4,"#6a453f")
        return
    if name in ("crystal","herbs","anvil","cauldron"):
        s.box(x,y+h//2,w,h//2,"#6b5241",INK)
        if name == "herbs":
            for off in range(4,w-4,9):
                s.oval(x+off-3,y+3+(off%6),12,h//2+2,"#76945e","#344c39")
                s.box(x+off+1,y+6,3,3,"#afa06f")
        elif name == "anvil":
            s.poly([(x+2,y+9),(x+w-3,y+9),(x+w-10,y+17),(x+w-21,y+20),
                    (x+w-20,y+h-5),(x+14,y+h-5),(x+16,y+20),(x+8,y+19)],"#565e65",INK)
            s.box(x+3,y+8,w-9,4,"#a2a29a")
        elif name == "cauldron":
            s.oval(x+4,y+3,w-8,h-6,"#46464a",INK)
            s.oval(x+8,y+3,w-16,h//2+3,"#262f34","#717273")
            s.oval(x+13,y+7,w-26,h//2-7,"#6d936b")
            s.oval(x+w//2-4,y+12,8,5,"#adb86c")
        else:
            for off in (5,w//2,w-17):
                px=x+off
                s.poly([(px,y+h-7),(px-7,y+15),(px+3,y+2),(px+11,y+12),(px+12,y+h-14)],"#83a6b9",INK)
                s.line([(px+3,y+5),(px+1,y+21),(px,y+h-8)],"#c2d8ce")
        return
    if name == "logs":
        for k in range(3):
            for i in range(3):
                xx=x+i*w//3
                yy=y+k*h//3
                s.box(xx,yy,max(9,w//3-2),h//3,"#885b45",INK)
                s.oval(xx+1,yy+2,max(6,w//4),max(4,h//3-3),"#b68359","#614333")
        return
    if name == "chest":
        s.box(x,y+3,w,h-4,"#795038",INK)
        s.box(x+2,y+7,w-4,h//3,"#bc7c49")
        s.box(x+2,y+h//2,w-4,3,"#372c29")
        for xx in (x+7,x+w-10):
            s.box(xx,y+3,4,h-5,"#a39a79")
        s.box(x+w//2-3,y+h//2-5,7,9,GOLD,INK)
        return
    if name == "crate":
        for i in range(1 if w < 50 else 3):
            ww=w if w < 50 else w//3
            xx=x+i*ww
            s.box(xx,y,ww,h,"#875e45",INK)
            s.box(xx+3,y+3,ww-6,h-7,"#af7e54",INK)
            s.line([(xx+3,y+3),(xx+ww-4,y+h-5)],"#78513e",3)
        return
    s.box(x,y,w,h,"#6a4839",INK)
    s.box(x+3,y+3,w-6,h-9,"#a67855",INK)
    s.box(x+3,y+5,w-6,3,TRIM)
    s.line([(x+5,y+h-10),(x+w-5,y+h-10)],"#6c4a3c")
    if name == "rune_table":
        s.oval(x+w//2-18,y+5,37,h-20,"#55506e","#c2aa8a")
        s.poly([(x+w//2,y+12),(x+w//2+12,y+h//2),(x+w//2,y+h-15),(x+w//2-12,y+h//2)],"#a993c0")
    elif name != "bench":
        for off in range(12,w-12,21):
            tone=s.rng.choice(["#c1ad83","#8ab1a0","#bc8583","#d6a452"])
            s.box(x+off,y+9+off%5,10,min(14,h-14),tone,INK)


def portal(s):
    cx, cy = LAYOUT["gate"]
    for i in range(40):
        x,y=cx+s.rng.randint(-103,110),cy+s.rng.randint(-70,-33)
        s.poly([(x-12,y+5),(x-8,y-4),(x+6,y-7),(x+16,y+2),(x+11,y+9)],s.rng.choice(["#4a514e","#555e59","#717569"]))
    s.oval(cx-75,cy-23,152,35,"#3c463b")
    s.poly([(cx-68,cy-7),(cx-68,cy-62),(cx-55,cy-80),(cx-34,cy-96),
            (cx+35,cy-95),(cx+58,cy-79),(cx+67,cy-57),(cx+67,cy-7)],"#737569",INK)
    for j in range(5):
        y=cy-8-j*11
        for sign in (-1,1):
            x=cx+sign*53-12
            stones(s,x,y,26,9,"#858479" if j%2 else "#74766e")
    s.poly([(cx-36,cy-6),(cx-36,cy-55),(cx-29,cy-67),(cx-15,cy-77),
            (cx+15,cy-77),(cx+29,cy-67),(cx+36,cy-52),(cx+36,cy-6)],"#252b33",INK)
    for xx,yy in [(-46,-70),(-34,-82),(-18,-88),(3,-88),(24,-83),(38,-74)]:
        s.box(cx+xx,cy+yy,14,7,"#919088",INK)
    for i in range(5):
        w=57+i*6
        s.box(cx-w//2,cy-17+i*7,w,7,["#43464b","#585957","#6b6861","#7d7464","#91836c"][i],INK)
        s.box(cx-w//2+2,cy-17+i*7,w-4,2,"#9d927d" if i>1 else "#79786f")
    for side in (-1,1):
        x=cx+side*50
        s.line([(x,cy-81),(x+4,cy-61),(x-3,cy-52),(x+6,cy-34)],"#405141",4)
        for j in range(4):
            s.oval(x-8+j*3,cy-76+j*8,9,4,"#637953")
        s.oval(x-13,cy-39,27,22,"#99765b")
        s.box(x-2,cy-31,5,16,"#4a3a33")
        s.poly([(x-5,cy-30),(x-1,cy-42),(x+1,cy-37),(x+6,cy-31),(x+3,cy-26)],"#f1bb6b",INK)
        s.box(x,cy-34,3,6,"#ffe8a9")
    s.box(cx-43,cy-103,86,18,"#51453d",INK)
    s.box(cx-39,cy-102,78,14,"#685649")


def village():
    s=Scene(1440,840,"#3b503e",172)
    grass(s)
    path(s,59,376,1226,63)
    for x in (330,660,990):
        path(s,x-23,216,46,415)
    path(s,557,359,207,96)
    for x in range(561,757,16):
        for y in range(361,451,12):
            s.box(x+(y%3)*2,y,13,10,s.rng.choice(["#8a8371","#a0957f","#9c8f78","#a99a80"]),"#6e6558")
    path(s,1140,389,90,63)
    for x in range(57,1400,52):
        tree(s,x,100+s.rng.randint(-20,9),x%3==0)
        tree(s,x,763+s.rng.randint(-6,28),x%2==0)
    for y in range(120,755,56):
        tree(s,31+s.rng.randint(-10,10),y,True)
        tree(s,1330+s.rng.randint(-8,49),y,True)
    for i, at in enumerate(LAYOUT["doors"]):
        house(s,i,at,LAYOUT["building_sizes"][i])
    for kind, rect in LAYOUT["village_props"]:
        furniture(s,kind,rect)
    portal(s)
    s.save("village_world.png")


def rooms():
    atlas=Image.new("RGB",(480*2,270*3),"#282527")
    for index, props in enumerate(LAYOUT["interiors"]):
        s=Scene(960,540,"#252629",650+index)
        base, variation, accent = ROOMS[index]
        s.box(160,76,643,424,"#302a2a",INK)
        s.box(171,92,621,402,"#413633",INK)
        s.box(184,111,593,369,base,INK)
        if index in (2,5):
            for y in range(122,478,16):
                for x in range(188,775,29):
                    s.box(x+(y//16%2)*4,y,26,14,s.rng.choice([base,variation]),"#49413b")
        else:
            for y in range(122,478,11):
                s.box(190,y,580,10,s.rng.choice([base,base,variation]))
                for x in range(195+y%11*4,764,43):
                    s.box(x,y+1,2,9,"#574536")
                    s.box(x+7,y+3,9,2,"#897051")
        stones(s,183,89,594,29,"#756857")
        s.box(182,114,597,8,accent,INK)
        s.box(180,111,9,372,"#8a6a51",INK)
        s.box(769,111,9,372,"#8a6a51",INK)
        s.box(182,472,272,14,accent,INK)
        s.box(506,472,272,14,accent,INK)
        s.box(454,471,52,18,"#9e7458",INK)
        s.box(460,478,41,5,"#c4996c")
        if index in (0, 4):
            x,y,w,h=(333,328,148,64) if index == 0 else (431,254,96,200)
            s.box(x,y,w,h,accent,INK)
            s.box(x+5,y+5,w-10,h-10,base,TRIM)
            for cy in range(y+16,y+h-8,22):
                s.poly([(x+w//2-12,cy),(x+w//2,cy-7),(x+w//2+12,cy),(x+w//2,cy+7)],accent)
        elif index == 5:
            for radius in (54,44,26):
                s.oval(480-radius,333-radius//2,radius*2,radius,base,accent)
        elif index == 2:
            for i in range(55):
                x,y=s.rng.randint(448,680),s.rng.randint(211,311)
                s.box(x,y,4,2,s.rng.choice(["#463e39","#795b45"]))
        elif index == 1:
            for y in range(243,437,20):
                s.box(407,y,9,3,TRIM)
                s.box(550,y,9,3,TRIM)
        else:
            for x in range(256,360,14):
                s.line([(x,140),(x+4,155),(x-1,166)],"#687448",4)
        for x in (200,747):
            s.oval(x-13,139,38,36,"#8b664c")
            s.box(x,147,5,13,WOOD,INK)
            s.poly([(x-2,150),(x+2,138),(x+7,150)],"#ffd382")
        # Rear decorations and side furniture are drawn here. The live NPC's counter is drawn over the sprite.
        for kind, rect in props[:-1]:
            furniture(s,kind,rect)
        atlas.paste(s.image,((index%2)*480,(index//2)*270))
    source_origins = [[[226, 148], [627, 147], [591, 300], [244, 340]], [[224, 142], [592, 142], [239, 276], [623, 284]], [[222, 146], [602, 141], [263, 300], [637, 311]], [[222, 145], [611, 145], [627, 292], [246, 275]], [[228, 145], [612, 149], [252, 286], [606, 286]], [[226, 146], [632, 151], [226, 278], [620, 285]]]
    original = Image.open(ROOT / "tools/art/interior-furnishings.png").convert("RGB")
    for index, props in enumerate(LAYOUT["interiors"]):
        ox, oy = (index % 2) * 480, (index // 2) * 270
        for (_, (x,y,w,h)), (sx,sy) in zip(props[:-1], source_origins[index]):
            bounds=(ox+sx//2-6, oy+sy//2-8, ox+(sx+w)//2+6, oy+(sy+h)//2+4)
            atlas.paste(original.crop(bounds), (ox+x//2-6, oy+y//2-8))
    atlas.save(ASSETS/"village_interiors.png", optimize=True)


def chests():
    from draw_animation_art import save_chests

    save_chests()


if __name__ == "__main__":
    village()
    rooms()
    chests()
