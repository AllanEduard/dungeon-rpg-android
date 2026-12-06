"""Build 32-pixel terrain and architectural details for the five raid floors."""
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

# Mortar, floor, raised surface, highlight, and inlay.
PALETTES = [
    ("#292f2a", "#444b3b", "#52604a", "#768067", "#af995d"),  # Goblin Ruins
    ("#242530", "#393543", "#494455", "#72677b", "#95b391"),  # Venom Caverns
    ("#34282a", "#54403a", "#6b4b40", "#906651", "#bd7251"),  # Orc Stronghold
    ("#232e35", "#39464b", "#49585b", "#71817c", "#89b8aa"),  # Forgotten Mines
    ("#292635", "#403948", "#514757", "#73667a", "#b49aba"),  # Forsaken Sanctuary
]


def tile(floor, variant):
    dark, base, mid, light, accent = PALETTES[floor]
    rng = Random(floor * 100 + variant)
    im = Image.new("RGBA", (32, 32), base if variant < 8 else (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if variant < 8:
        if floor == 0:  # Uneven courses, broken edges and moss creeping into joints.
            for band in range(2):
                y = band * 16
                joint = rng.randrange(5, 26)
                for left, right in [(0, joint-1), (joint, 31)]:
                    d.rectangle((left, y, right, y+15), fill=mid if rng.randrange(3)==0 else base)
                    d.line([(left,y+15),(right,y+15),(right,y+1)], fill=dark)
                    d.line([(left+1,y+1),(min(right-1,left+7),y+1)], fill=light)
                d.line([(joint,y+3),(joint-2,y+6),(joint-1,y+8)], fill=dark)
                d.rectangle((joint-3,y+13,joint,y+14), fill="#63704a")
        elif floor == 1:  # Curved rock strata and silk fans.
            offset = rng.randrange(2, 8)
            for y in (0, 17):
                d.line([(-1,y+offset),(8,y+2),(17,y+3),(25,y+8),(33,y+7)], fill=mid, width=2)
            if variant in (1, 4, 7):
                for end in [(23,0),(19,10),(11,18),(0,24)]:
                    d.line([(0,0),end], fill=light)
                for r in (7, 14, 20):
                    d.line([(r,0),(int(r*.77),int(r*.41)),(int(r*.43),int(r*.72)),(0,r)], fill=light)
        elif floor == 2:  # Iron-bound timber.
            for x in range(0,32,8):
                grain = rng.randrange(3, 15)
                d.rectangle((x,0,x+6,31), fill=rng.choice((mid,base)))
                d.line([(x+7,0),(x+7,31)], fill=dark)
                d.line([(x+2,grain),(x+3,grain+4),(x+2,grain+7)], fill=base)
            if variant in (1,4,6):
                d.rectangle((0,11,31,15), fill="#414144", outline=dark)
                for x in (4,26):
                    d.point((x,12), fill=light)
        elif floor == 3:  # Fractured basalt and exposed mineral seams.
            p = rng.randint(5,17)
            d.polygon([(0,1),(p,0),(p+6,8),(p+3,14),(3,19),(0,15)], fill=mid)
            vein = [(0,19),(6,18),(p+3,14),(p+6,8),(p+4,5)]
            d.line(vein,fill=dark,width=2)
            if variant in (0,3,7):
                d.line(vein[1:4],fill=light)
                d.line([(p+4,12),(p+9,13),(p+11,11)],fill=accent)
        else:  # Cut marble with lozenge inlays.
            d.polygon([(16,0),(31,16),(16,31),(0,16)], fill=mid, outline=dark)
            d.line([(2,16),(16,2),(28,14)],fill=light)
            if variant in (1,6,7):
                d.polygon([(16,10),(21,16),(16,22),(11,16)], outline=light)
        if variant >= 6:
            # Paired corner brackets form a ceremonial border where arena tiles meet.
            for x, sign in [(0,1),(31,-1)]:
                d.line([(x,7),(x,0),(x+7*sign,0)],fill=accent,width=2)
        return im
    if variant == 8:  # Northern wall face, rendered at native height.
        d.rectangle((0,0,31,9),fill=dark)
        if floor == 0:
            for x in (-2,9,22):
                d.rectangle((x,0,x+11,6),fill=mid,outline=dark)
                d.line((x+2,1,x+9,1),fill=light)
                d.rectangle((x+1,5,x+4,7),fill="#64754e")
        elif floor == 1:
            for x,depth in [(0,12),(6,7),(14,15),(22,9),(28,13)]:
                d.polygon([(x-3,0),(x+5,1),(x+2,depth)],fill=mid,outline=dark)
                d.line((x,2,x+2,depth-3),fill=light)
        elif floor == 2:
            for x in range(0,32,8):
                d.polygon([(x,8),(x,2),(x+3,0),(x+6,2),(x+6,9)],fill=mid,outline=dark)
            d.line((0,5,31,5),fill=light)
        elif floor == 3:
            d.rectangle((0,1,31,6),fill="#785f4a",outline=dark)
            d.rectangle((3,2,6,12),fill="#594a41",outline=dark)
            d.line((9,2,29,2),fill="#98816a")
        else:
            for x in (0,16):
                d.rectangle((x,1,x+14,8),fill=mid,outline=dark)
                d.line([(x,6),(x+7,2),(x+14,6)],fill=light)
        return im
    if variant == 9:  # Arena pillars: cairn, cocoon, palisade, crystal, funerary obelisk.
        if floor == 0:
            for x,y,w in [(3,23,26),(6,16,21),(5,9,21),(8,3,16)]:
                d.rectangle((x,y,x+w,y+6),fill=mid,outline=dark)
                d.line((x+2,y+1,x+w-2,y+1),fill=light)
            d.line([(8,6),(11,8),(9,15),(12,19)], fill="#87925f", width=2)
        elif floor == 1:
            d.polygon([(15,0),(22,6),(26,19),(22,27),(15,31),(7,25),(5,17),(9,7)],fill=mid,outline=dark)
            for y in (8,13,18,23):
                d.line([(9,y),(17,y+4),(23,y+1)],fill=accent)
        elif floor == 2:
            for x,y in [(4,7),(17,5),(10,1)]:
                d.polygon([(x,y+7),(x+4,y),(x+9,y+6),(x+8,30),(x,30)],fill=mid,outline=dark)
                d.line((x+3,y+6,x+3,28),fill=light)
            d.rectangle((4,19,25,22),fill="#454449",outline=dark)
        elif floor == 3:
            for x,y in [(3,13),(17,9),(9,1)]:
                d.polygon([(x,y+5),(x+5,y),(x+10,y+5),(x+7,28),(x+3,30)],fill=mid,outline=dark)
                d.line([(x+2,y+6),(x+5,y+2),(x+5,25)],fill=accent)
        else:
            d.polygon([(15,0),(22,8),(24,26),(7,26),(9,9)],fill=mid,outline=dark)
            d.line([(15,3),(12,10),(10,24)],fill=light)
            d.polygon([(16,7),(19,12),(16,16),(13,12)],fill=accent)
            d.rectangle((5,26,26,30),fill=mid,outline=dark)
        return im
    # Boss seal embedded in the arena floor.
    d.ellipse((1,1,30,30),outline=mid,width=2)
    if floor == 0:
        d.polygon([(6,11),(12,16),(16,7),(20,16),(26,11),(23,23),(9,23)],outline=accent,width=2)
    elif floor == 1:
        for x,sign in [(11,-1),(20,1)]:
            for y in (11,15,19):
                d.line([(x,y),(x+4*sign,y-3),(x+6*sign,y+1)],fill=light)
        d.ellipse((11,11,20,23),fill=accent)
        d.ellipse((13,7,18,12),fill=light)
    elif floor == 2:
        for x,tip in [(7,22),(24,9)]:
            d.line((x,24,tip,8),fill=light,width=2)
            d.polygon([(tip,7),(tip+4,10),(tip+2,15),(tip-4,10)],fill=accent)
    elif floor == 3:
        d.polygon([(16,5),(25,15),(16,26),(7,15)],outline=accent,width=2)
        d.line([(16,6),(13,15),(16,25),(20,15),(16,6)],fill=light)
    else:
        d.polygon([(7,8),(13,11),(16,5),(19,11),(25,8),(23,16),(9,16)],fill=accent)
        d.rectangle((10,17,21,21),fill=light)
        d.rectangle((13,19,14,20),fill=dark)
        d.rectangle((18,19,19,20),fill=dark)
        d.line((13,23,19,23),fill=light,width=2)
    return im


if __name__ == "__main__":
    atlas = Image.new("RGBA", (11*32,len(PALETTES)*32))
    for floor in range(len(PALETTES)):
        for variant in range(11):
            atlas.paste(tile(floor,variant),(variant*32,floor*32))
    atlas.save(Path(__file__).resolve().parents[1]/"assets/dungeon_masonry.png", optimize=True)
