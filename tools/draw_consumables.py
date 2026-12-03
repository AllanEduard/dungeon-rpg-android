#!/usr/bin/env python3
"""Draw the small nearest-filtered consumable and currency atlas."""
from pathlib import Path

from PIL import Image, ImageDraw


cell = 24
atlas = Image.new("RGBA", (cell * 12, cell))
ink = "#231c25"
gold = "#f1ba60"
light = "#ffe9ad"
glass = "#b4c7de"


def picture(index, draw):
    image = Image.new("RGBA", (cell, cell))
    draw(ImageDraw.Draw(image))
    atlas.paste(image, (index * cell, 0))


def bottle(shape, tone, shine, metal="#b5c2d3", jewel=False):
    def paint(d):
        d.polygon(shape, fill=glass, outline=ink, width=1)
        mask = Image.new("1", (cell, cell))
        ImageDraw.Draw(mask).polygon(shape, fill=1, outline=0)
        for y in range(12, 22):
            for x in range(2, 22):
                if mask.getpixel((x, y)):
                    d.point((x, y), fill=tone if y < 18 else "#482630")
        d.line([(8, 11), (7, 14), (7, 17)], fill=shine, width=1)
        d.line([(9, 13), (16, 13)], fill=shine, width=1)
        d.rectangle((9, 4, 14, 7), fill="#a77546", outline=ink)
        d.line((10, 5, 13, 5), fill="#edd09a")
        d.rectangle((8, 7, 15, 9), fill=metal, outline=ink)
        if jewel:
            d.polygon([(12, 11),(16, 15),(12, 19),(8, 15)], fill=metal, outline=ink)
            d.line([(12, 12),(12, 18)], fill=light)
            d.line([(9, 15),(15, 15)], fill=light)
    return paint


def small(d):
    d.polygon([(9, 4),(14, 4),(14, 9),(16, 12),(16, 20),(14, 22),(9, 22),(7, 20),(7, 12),(9, 9)], fill=glass, outline=ink)
    d.rectangle((8, 13, 15, 19), fill="#b93044")
    d.line((9, 13, 9, 17), fill="#ffb3a1")
    d.line((9, 20, 14, 20), fill="#71263c")
    d.rectangle((9, 3, 14, 6), fill="#ab7146", outline=ink)


def large(d):
    bottle([(8, 7),(15, 7),(16, 10),(20, 12),(21, 17),(19, 22),(4, 22),(2, 18),(3, 12),(7, 10)], "#be354e", "#ffb2ac", metal="#bbc0d9")(d)
    d.line((4, 17, 19, 17), fill="#ccb2c7", width=2)
    d.rectangle((10, 16, 13, 19), fill="#4e536e", outline="#efcfaf")


def superior(d):
    shape = [(8, 8),(12, 10),(15, 8),(20, 10),(22, 14),(19, 19),(12, 23),(5, 19),(2, 14),(4, 10)]
    d.polygon(shape, fill="#c54151", outline=ink)
    d.line(shape + [shape[0]], fill="#cf8842", width=2)
    d.line([(4, 13),(6, 10),(9, 10)], fill="#ffda8a")
    d.line([(5, 14),(7, 12)], fill="#ffbda7", width=2)
    d.rectangle((9, 6, 15, 8), fill=gold, outline=ink)
    d.polygon([(12, 1),(15, 4),(12, 7),(9, 4)], fill="#ff887d", outline="#834343")
    d.line((12, 2, 12, 4), fill=light)


def scroll(d):
    d.polygon([(4, 5),(19, 4),(20, 7),(17, 10),(17, 17),(14, 20),(4, 20),(2, 16),(5, 13)], fill="#ba8c51", outline=ink)
    d.polygon([(6, 7),(16, 6),(14, 16),(5, 17)], fill="#efc980")
    for y in [9, 11, 13]:
        d.line((7, y, 12, y - 1), fill="#856651")
    d.ellipse((13, 13, 18, 18), fill="#ba4050", outline="#673040")
    d.line((16, 17, 17, 22), fill="#8f4157", width=2)


def feather(d):
    shape = [(21, 2),(21, 8),(18, 13),(14, 15),(15, 17),(8, 19),(3, 22),(5, 17),(6, 11),(10, 7),(13, 8),(14, 5)]
    d.polygon(shape, fill="#d85935", outline=ink)
    d.polygon([(20, 3),(18, 9),(12, 14),(7, 18),(9, 12),(12, 9)], fill="#ff9c55")
    d.line((3, 22, 18, 6), fill="#ffd176", width=1)
    d.point((21, 1), fill=light)
    d.point((5, 7), fill=gold)


def coin(edge, face, shine):
    def paint(d):
        d.ellipse((3, 3, 20, 20), fill=edge, outline=ink)
        d.ellipse((5, 4, 18, 17), fill=face, outline=shine)
        d.line((12, 7, 9, 12), fill=shine, width=2)
        d.line((9, 12, 13, 14, 15, 11), fill=edge)
        d.point((14, 6), fill=shine)
        d.point((15, 16), fill=shine)
        d.line((8, 17, 15, 17), fill=edge)
    return paint


rounded = [(8, 7),(15, 7),(15, 10),(19, 13),(20, 17),(17, 21),(6, 21),(3, 17),(4, 13),(8, 10)]
square = [(8, 7),(15, 7),(15, 10),(18, 11),(18, 20),(16, 22),(7, 22),(5, 20),(5, 11),(8, 10)]
diamond = [(9, 8),(14, 8),(21, 15),(12, 23),(3, 15)]
art = [small, bottle(rounded,"#c1394e","#ffa99a"), large, superior,
       bottle([(9, 7),(14, 7),(14, 11),(18, 14),(18, 20),(14, 22),(8, 22),(5, 18),(6, 13),(9, 10)],"#237fa7","#a7f1ef"), bottle(square,"#78a852","#dffbb1",jewel=True),
       scroll, bottle(diamond,"#c48a42","#ffe1a5",metal=gold,jewel=True), feather,
       coin("#a36a38","#e3a34b",light), coin("#667b92","#bdccd7","#ecf3e8"),
       coin("#8f4f3f","#b87959","#f5b282")]
for index, paint in enumerate(art):
    picture(index, paint)

atlas.save(Path(__file__).resolve().parents[1] / "assets/consumables.png")
