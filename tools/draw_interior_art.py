"""Paint the six village cutaways at their native pixel resolution."""
import json
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
INK = "#26212a"
GOLD = "#d6ac69"
# Wall shadow, plaster, floor shadow, floor, highlight, accent.
PALETTES = [
    ("#493530","#b38b68","#644735","#926b4c","#ac8260","#a45245"),
    ("#2e4241","#94a492","#71553c","#a4895d","#bda77a","#427b70"),
    ("#34333a","#727171","#38393e","#505254","#676761","#ba6743"),
    ("#33463f","#9aa78a","#454d3d","#687357","#849070","#668b65"),
    ("#4a3438","#ba9a73","#68503d","#8e7454","#a18a6c","#914554"),
    ("#383047","#867999","#3e394e","#554c67","#71657e","#7970ac"),
]

# Detailed original props in native atlas coordinates; floor colors are keyed out.
PROPS = {
    "bed": (111,74,150,117), "hearth":(312,74,358,100),
    "table":(294,149,351,184), "chest":(120,169,152,190),
    "shelves":(591,68,662,98), "stall":(599,137,665,174),
    "crate":(791,140,842,174), "weapon_rack":(108,345,174,371),
    "forge":(300,338,367,378), "anvil":(130,417,180,451),
    "logs":(317,424,355,449), "potions":(589,340,659,369),
    "herbs":(786,343,847,371), "cauldron":(792,410,836,452),
    "crystal":(792,611,834,649),
}


def sprite_library():
    source = Image.open(ROOT/"tools/art/interior-furnishings.png").convert("RGB")
    sprites = {}
    for name, box in PROPS.items():
        x, y = box[:2]
        ox, oy = x//480*480, y//270*270
        # Empty floor samples either side of the original central rug.
        paper = set()
        for sx, sy in [(170,195),(285,201),(181,116)]:
            paper.update(source.crop((ox+sx,oy+sy,ox+sx+16,oy+sy+21)).get_flattened_data())
        tile = source.crop(box).convert("RGBA")
        tile.putdata([(r,g,b,0 if (r,g,b) in paper else 255)
                      for r,g,b,a in tile.get_flattened_data()])
        sprites[name] = tile
    return sprites


def rug(d, box, dark, field, trim):
    x,y,r,b = box
    for xx in range(x+2,r-1,3):
        d.line((xx,y-2,xx,b+2),fill=trim)
    d.rectangle(box,fill=dark,outline=INK)
    d.rectangle((x+2,y+2,r-2,b-2),fill=field,outline=trim)
    d.rectangle((x+5,y+5,r-5,b-5),outline=dark)
    for yy in range(y+9,b-4,8):
        for xx in (x+4,r-4):
            d.point((xx,yy),fill=trim)
    cx=(x+r)//2
    for yy in range(y+14,b-8,15):
        d.polygon([(cx-7,yy),(cx,yy-4),(cx+7,yy),(cx,yy+4)],outline=trim)
        d.point((cx,yy),fill=trim)


def window(d,x,y,w,h,glass,lead,arched=False):
    top = [(x,y+5),(x+4,y+1),(x+w//2,y-2),(x+w-4,y+1),(x+w,y+5)] if arched else [(x,y),(x+w,y)]
    d.polygon(top+[(x+w,y+h),(x,y+h)],fill=glass,outline=INK)
    d.line((x+1,y+h//2,x+w-1,y+h//2),fill=lead)
    for xx in range(x+5,x+w,6):
        d.line((xx,y+(2 if arched else 1),xx,y+h-1),fill=lead)
    d.rectangle((x-2,y+h,x+w+2,y+h+2),fill=lead,outline=INK)


def banner(d,x,y,w,h,c):
    d.line((x-2,y,x+w+2,y),fill=GOLD,width=2)
    d.polygon([(x,y+1),(x+w,y+1),(x+w,y+h-5),(x+w//2,y+h),(x,y+h-5)],fill=c,outline=INK)
    d.line((x+2,y+2,x+2,y+h-6),fill=GOLD)
    cx=x+w//2
    d.polygon([(cx,y+5),(cx+3,y+10),(cx,y+15),(cx-3,y+10)],outline=GOLD)


def floorboards(d,idx,rng,mortar,base,hi):
    d.rectangle((95,60,384,237),fill=mortar)
    for row,y in enumerate(range(61,238,8 if idx in (0,1,4) else 12)):
        wood = idx in (0,1,4)
        w,h=(34,8) if wood else (19,12)
        for x in range(95-(row%2)*w//2,385,w):
            left,right=max(95,x),min(384,x+w-2)
            if left>right:
                continue
            bottom=min(y+h-2,237)
            d.rectangle((left,y,right,bottom),fill=base)
            if right-left>6:
                px=rng.randint(left+1,right-4)
                if wood:
                    d.line((px,y+2,min(right,px+rng.randrange(3,10)),y+2),fill=hi)
                    d.point((right-1,bottom-1),fill=mortar)
                else:
                    d.line((left,y,right-2,y),fill=hi)
                    if rng.randrange(4)==0:
                        d.line([(px,y+1),(px+2,y+3),(px+1,y+5)],fill=mortar)


def room(index,props,sprites):
    rng=Random(620+index)
    deep,wall,mortar,base,hi,accent=PALETTES[index]
    im=Image.new("RGB",(480,270),"#252629")
    d=ImageDraw.Draw(im)
    # Cutaway foundation and floor meet the shared movement bounds.
    d.rounded_rectangle((83,38,397,248),radius=4,fill="#1c1b20")
    d.rectangle((88,38,391,243),fill=deep,outline=INK,width=2)
    floorboards(d,index,rng,mortar,base,hi)
    d.rectangle((92,34,387,61),fill=wall,outline=INK)
    d.rectangle((93,56,386,61),fill=deep)
    for x in (89,383):
        d.rectangle((x,45,x+5,238),fill=deep,outline=INK)
        d.line((x+2,59,x+2,236),fill=hi)
    if index==0:
        # Exposed rafters, a lit kitchen window and a stone chimney breast.
        for x in range(94,376,47):
            d.line([(x,35),(x+22,50),(x+43,35)],fill=deep,width=3)
            d.rectangle((x,34,x+3,60),fill=deep)
        window(d,216,32,43,22,"#f9d99a","#795944",True)
        d.rectangle((312,30,354,73),fill="#73605b",outline=INK)
        for y in range(32,73,6):
            d.line((314,y,352,y),fill="#52484a")
            for x in range(317+y%3*4,353,13):
                d.line((x,y,x,y+4),fill="#504448")
        rug(d,(148,146,227,203),"#733e41",accent,"#c89770")
        rug(d,(278,149,345,187),"#625042","#897052","#b29a71")
    elif index==1:
        # Merchant arcade with a striped fabric valance over the stock.
        for x in range(95,379,12):
            c="#47796e" if (x-95)//12%2==0 else "#d6bd8b"
            d.polygon([(x,31),(x+11,31),(x+12,44),(x+9,48),(x+2,48),(x,44)],fill=c,outline=deep)
        for x in (103,207,302,377):
            d.rectangle((x,44,x+3,61),fill=deep)
        rug(d,(220,137,281,216),"#32534f",accent,"#d6bd87")
        for x in (115,306):
            for y in (125,192):
                d.line((x,y,x+51,y),fill=mortar)
                d.line((x,y+2,x+51,y+2),fill=hi)
    elif index==2:
        # Furnace hood, exhaust, chain hangers and a riveted fireproof work bay.
        for y in range(35,59,7):
            for x in range(94+(y%2)*7,378,16):
                d.rectangle((x,y,x+14,y+5),fill="#656367",outline="#45454b")
        d.polygon([(295,68),(306,48),(312,45),(312,23),(337,23),(337,45),(348,50),(356,68)],fill="#49484d",outline=INK)
        d.line([(298,64),(309,51),(315,49),(315,26)],fill="#908579",width=2)
        d.rectangle((293,65,358,70),fill="#36363c",outline=INK)
        for x in (141,166,220):
            for y in range(31,54,4):
                d.rectangle((x,y,x+2,y+4),outline="#36323a")
            d.arc((x-2,51,x+3,58),0,180,fill="#b8a99b")
        d.rectangle((217,139,302,208),fill="#464449",outline="#282a30",width=2)
        for y in range(143,206,14):
            d.line((219,y,300,y),fill="#37373b")
            for x in (221,297):
                d.point((x,y+2),fill="#9b8570")
        for _ in range(70):
            x,y=rng.randrange(287,363),rng.randrange(96,118)
            d.line((x,y,x+1,y),fill=rng.choice(("#37363a","#685045","#825b48")))
    elif index==3:
        # Glazed conservatory roof and hanging cuttings above a tiled laboratory.
        for x in range(95,375,23):
            window(d,x,28,20,26,"#a7c6ad","#516d63")
            d.line([(x+2,39),(x+8,33)],fill="#d8e1bd")
        for x in (116,163,280,325,358):
            d.line((x,28,x,46),fill=deep)
            for i in range(6):
                y=44+2*i
                dx=1 if i%2 else -1
                d.ellipse((x+dx*3-2,y-2,x+dx*3+2,y+1),fill=rng.choice(("#657849","#8f9851","#ac9b65")))
        d.ellipse((135,149,220,212),fill="#53624f",outline="#394d47",width=2)
        d.ellipse((140,152,215,209),outline="#a1a078")
        for x in range(146,210,9):
            d.line((x,179,x+3,182),fill="#7e8869")
    elif index==4:
        # Heraldic great hall with a peaked central truss and a long procession carpet.
        d.polygon([(166,35),(240,8),(314,35)],fill=wall,outline=deep,width=3)
        for x in (190,215,240,265,290):
            y=11+abs(240-x)//3
            d.line((x,y,x,35),fill=deep,width=3)
        d.line([(168,35),(240,9),(312,35)],fill="#aa835a",width=2)
        for x in (105,159,297,353):
            banner(d,x,34,13,26,accent)
        window(d,226,27,29,25,"#d5b776","#76594b",True)
        rug(d,(209,120,268,230),"#653941",accent,"#c3a06d")
    else:
        # A night-sky apse, three lancet windows and an inlaid celestial diagram.
        d.polygon([(155,35),(177,21),(302,21),(327,35)],fill=deep,outline=INK)
        for x in (181,229,277):
            window(d,x,24,20,30,"#a8a3cf","#534966",True)
            d.polygon([(x+10,28),(x+14,35),(x+10,42),(x+6,35)],fill="#8dd4c4",outline=deep)
        for x in range(108,376,16):
            d.point((x,41+x%9),fill="#d9c59c")
        for r in (44,40,26):
            d.ellipse((232-r,171-r//2,232+r,171+r//2),outline="#b4a1a6" if r==40 else "#89768e")
        d.line([(190,171),(232,150),(274,171),(232,192),(190,171)],fill="#ac92ad")
        for x,y in [(232,150),(274,171),(232,192),(190,171),(232,171)]:
            d.polygon([(x,y-4),(x+3,y),(x,y+4),(x-3,y)],fill="#a7c7bd",outline=deep)
    # Sill and front cutaway, with an open threshold aligned to the exit.
    for l,r in [(89,225),(254,389)]:
        d.rectangle((l,236,r,242),fill=deep,outline=INK)
        d.line((l+1,236,r-1,236),fill=hi)
    for step in range(3):
        d.rectangle((225-step,234+step*3,254+step,236+step*3),fill=[hi,base,mortar][step],outline=deep)
    for kind,(x,y,w,h) in props[:-1]:
        box=(x//2,y//2,(x+w)//2,(y+h)//2)
        l,t,r,b=box
        if kind in sprites:
            tile=sprites[kind].resize((r-l,b-t),Image.Resampling.NEAREST)
            d.ellipse((l-2,b-4,r+2,b+2),fill=mortar)
            im.paste(tile,(l,t),tile)
        elif kind=="board":
            d.rectangle(box,fill="#70513f",outline=INK,width=2)
            for k in range(5):
                xx=l+4+k*11; yy=t+3+(k%2)*4
                d.rectangle((xx,yy,xx+8,yy+11),fill="#d2b983",outline=deep)
                d.line((xx+2,yy+4,xx+6,yy+4),fill="#8a7357")
                d.point((xx+4,yy+1),fill=GOLD)
        elif kind=="books":
            d.rectangle(box,fill=deep,outline=INK,width=2)
            for yy in (t+10,b-3):
                xx=l+3
                while xx<r-5:
                    height=rng.randrange(5,10)
                    d.rectangle((xx,yy-height,xx+2,yy),fill=rng.choice(("#ae7f79","#b8ab7b","#8a98aa","#88a799")))
                    d.point((xx+1,yy-2),fill=GOLD)
                    xx+=4
                d.line((l+1,yy+1,r-1,yy+1),fill=hi)
        elif kind in ("brewing","rune_table","bench","candles"):
            workstation(d,box,index,kind)
        else:
            specialist_prop(d,box,kind)
    x,y,w,h=props[-1][1]
    workstation(d,(x//2,y//2,(x+w)//2,(y+h)//2),index,"counter")
    return im


def specialist_prop(d,box,kind):
    x,y,r,b=box
    cx,cy=(x+r)//2,(y+b)//2
    wood,edge,glint="#815b42","#483738","#bb9060"
    brass,shine="#ab8351","#f2ce82"
    d.ellipse((x+1,b-5,r,b+1),fill="#453c38")
    if kind=="spinning_wheel":
        wheel=x+11
        d.line([(wheel-5,b),(wheel,cy),(wheel+7,b)],fill=edge,width=2)
        d.ellipse((x,y+1,x+22,y+23),outline=edge,width=3)
        d.ellipse((x+1,y+2,x+21,y+22),outline=glint)
        for xx,yy in [(x+2,cy),(x+4,y+5),(wheel,y+3),(x+18,y+4),(x+20,cy),(wheel,b-4)]:
            d.line((wheel,cy,xx,yy),fill=wood)
        d.line((wheel,cy,r-2,y+5),fill="#dfd0ad")
        d.line((r-4,y+2,r-4,b-3),fill=wood,width=2)
        d.ellipse((r-7,y+3,r-1,y+10),fill="#efe0c0",outline=glint)
    elif kind in ("pantry","bins","planter","folios"):
        d.rectangle((x,cy,r,b-2),fill=wood,outline=edge)
        d.line((x+2,b-5,r-2,b-5),fill=glint)
        if kind=="pantry":
            d.rectangle((x,y,r,cy),fill=edge)
            for xx in range(x+3,r-4,7):
                d.ellipse((xx,y+3,xx+5,cy+1),fill="#c69460",outline=wood)
                d.line((xx+1,y+3,xx+3,y+3),fill=shine)
        elif kind=="folios":
            for j in range(3):
                xx=x+4+j*12
                for i in range(3+j%2):
                    yy=cy+3-i*3
                    d.rectangle((xx+i%2,yy,xx+10,yy+2),fill=("#84748f","#a06d66","#77858e")[i%3],outline=edge)
                    d.line((xx+2,yy+1,xx+8,yy+1),fill="#d8c399")
        else:
            for j in range(3):
                left=x+2+j*(r-x)//3
                right=left+(r-x)//3-3
                d.rectangle((left,y+4,right,cy+3),fill=edge,outline=glint)
                for k in range(5):
                    xx=left+2+k*(right-left-3)//5
                    if kind=="planter":
                        d.line((xx,cy+1,xx+2,y+k%3),fill="#485e42")
                        d.ellipse((xx-1,y+k%3,xx+3,y+k%3+3),fill=("#99af71","#b794ac","#b9b271")[j])
                    else:
                        d.ellipse((xx,cy-4-k%2,xx+4,cy+1),fill=("#bf6752","#c5a456","#86a06b")[j],outline=wood)
    elif kind=="scales":
        d.rectangle((x+2,b-6,r-2,b-2), fill=wood,outline=edge)
        d.line((cx,b-6,cx,y+2),fill=brass,width=3)
        d.line((x+5,y+6,r-5,y+3),fill=shine,width=2)
        for xx,yy in [(x+8,y+6),(r-8,y+4)]:
            d.line([(xx-6,yy+9),(xx,yy),(xx+6,yy+9)],fill=edge)
            d.pieslice((xx-7,yy+5,xx+7,yy+13),0,180,fill=brass,outline=edge)
    elif kind=="bellows":
        d.polygon([(x,cy),(cx-1,y),(r-4,y+4),(r,cy),(r-4,b-3),(cx,b-1)],fill="#914e37",outline=edge)
        for off in (3,8,13):
            d.line([(x+off,cy),(cx+off-2,y+3),(r-3,y+7)],fill="#ce9060")
        d.line((x,cy,x+6,cy),fill="#939493",width=3)
    elif kind=="trough":
        d.rounded_rectangle((x,y,r,b-2),radius=4,fill=wood,outline=edge,width=2)
        d.rounded_rectangle((x+3,y+2,r-3,b-7),radius=3,fill="#4c7374",outline=edge)
        d.line((x+8,y+5,cx,y+5),fill="#96af9c")
        for xx in (x+8,r-10):
            d.line((xx,b-6,xx,b-2),fill="#a39a83",width=2)
    elif kind=="still":
        d.rectangle((x+2,b-5,r-1,b-2),fill=wood,outline=edge)
        d.ellipse((x+2,cy-3,cx+6,b-5),fill="#b67349",outline=edge,width=2)
        d.polygon([(x+4,cy-1),(x+11,y+5),(x+17,y+5),(cx+4,cy-1)],fill="#ca8955",outline=edge)
        d.line([(x+13,y+5),(x+13,y+2),(r-8,y+2),(r-8,cy+1)],fill=brass,width=3)
        d.line((r-8,y+4,r-8,cy+1),fill=shine)
        d.ellipse((r-14,cy+1,r-2,b-5),fill="#80aaa2",outline=edge)
        d.line((x+6,cy+4,x+7,cy+7),fill=shine,width=2)
    elif kind=="map_table":
        d.rectangle((x,y+2,r,b-3),fill=wood,outline=edge,width=2)
        d.rectangle((x+4,y+4,r-5,b-8),fill="#d8ba83",outline=glint)
        d.line([(x+6,cy+2),(x+12,cy-1),(x+16,cy+1),(cx,cy-3),(r-8,y+5)],fill="#788c77")
        for xx in (x+10,cx+4):
            d.line([(xx,cy-3),(xx+2,cy-6),(xx+5,cy-3)],fill="#907652")
        d.ellipse((r-10,cy-1,r-7,cy+2),fill="#a85140")
    elif kind=="shields":
        d.rectangle((x+1,cy-3,r-1,b-3),fill=wood,outline=edge)
        for i,c in enumerate(("#727c8d","#964c59")):
            xx=x+2+i*15
            p=[(xx,y+4),(xx+6,y+1),(xx+13,y+4),(xx+12,cy+3),(xx+7,b-4),(xx+2,cy+3)]
            d.polygon(p,fill=c,outline=shine)
            d.line((xx+7,y+4,xx+7,b-7),fill=brass,width=2)
    elif kind=="orrery":
        d.ellipse((cx-10,b-7,cx+11,b-2),fill=brass,outline=edge)
        d.line((cx,b-6,cx,cy),fill=brass,width=3)
        d.ellipse((x+2,y+5,r-2,b-7),outline=brass,width=2)
        d.ellipse((cx-8,y+1,cx+8,b-5),outline=shine)
        d.line([(x+5,b-10),(cx,cy-2),(r-6,y+4)],fill=brass)
        for xx,yy,s,c in [(cx,cy,4,"#a6cbc0"),(x+6,cy+6,2,"#b297c2"),(r-9,y+6,2,shine)]:
            d.ellipse((xx-s,yy-s,xx+s,yy+s),fill=c,outline=edge)
    else:
        raise ValueError(kind)


def workstation(d,box,index,kind):
    x,y,r,b=box
    deep,_,mortar,base,hi,accent=PALETTES[index]
    wood="#85634d" if index!=2 else "#686367"
    d.rectangle((x+2,y+3,r-1,b+1),fill=INK)
    d.rectangle((x,y,r,b-2),fill=wood,outline=INK)
    for xx in range(x+4,r-3,9):
        d.line((xx,b-5,xx,b-3),fill=deep)
    d.rectangle((x+1,y+1,r-1,b-6),fill="#a07c5a" if index!=2 else "#87807b",outline=deep)
    for xx in (x+3,r-5):
        d.rectangle((xx,b-6,xx+2,b),fill=deep)
    if kind=="bench":
        d.line((x+3,y+4,r-3,y+4),fill=hi)
        return
    if kind=="counter":
        # Leave the left side clear for the live service symbol.
        x+=13
    cy=(y+b-6)//2
    if index in (0,1,4):
        d.rectangle((x+4,y+2,x+15,y+6),fill="#c9ab7e",outline="#6b503f")
        d.line((x+7,y+4,x+12,y+4),fill="#937655")
        if index==4:
            d.line([(r-16,cy+2),(r-10,cy-2),(r-6,cy-2)],fill=GOLD)
        elif index==1:
            for k in (0,4,8):
                d.ellipse((r-16+k,cy-1,r-12+k,cy+2),fill=GOLD,outline="#937046")
    elif index==2:
        d.line((r-17,cy+3,r-10,cy-3),fill="#61493e",width=2)
        d.line((r-13,cy-4,r-8,cy),fill="#c2bab0",width=3)
    elif index==3:
        for k,c in enumerate(("#72afa7","#c69ab2","#bac975")):
            xx=r-22+7*k
            d.rectangle((xx,cy-4,xx+1,cy-2),fill="#e0cf9d")
            d.ellipse((xx-2,cy-2,xx+3,cy+3),fill=c,outline=deep)
    else:
        if kind=="candles":
            for k in (5,12,23,31):
                xx=x+k
                d.rectangle((xx,cy-3,xx+2,cy+5),fill="#ddcda6")
                d.point((xx+1,cy-5),fill="#ffe79c")
        else:
            cx=(x+r)//2
            d.polygon([(cx,cy-5),(cx+5,cy),(cx,cy+5),(cx-5,cy)],fill="#b6a5cc",outline=deep)
            d.line((cx,cy-3,cx,cy+2),fill="#e3d2ec")


def rooms():
    plan=json.loads((ROOT/"data/world_layout.json").read_text())
    atlas=Image.new("RGB",(960,810))
    sprites=sprite_library()
    for i,props in enumerate(plan["interiors"]):
        atlas.paste(room(i,props,sprites),(i%2*480,i//2*270))
    atlas.save(ROOT/"assets/village_interiors.png",optimize=True)


if __name__=="__main__":
    rooms()
