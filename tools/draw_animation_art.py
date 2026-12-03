"""Draw the original animation atlas, wearable layers and item silhouettes."""
from PIL import Image, ImageColor, ImageDraw

from draw_guild_art import CAST, companion
from draw_pixel_art import (
    BONE, CLASSES, GOLD, ICONS, INK, MONSTERS, NPCS, ROOT, WOOD,
    item, line, monster, orb, person, poly, rect,
)

CELL = 48
POSE_COUNT = 7
RECRUITS = {
    "Maren": ("Alden", 18), "Niall": ("Cora", -18), "Orla": ("Fen", 14),
    "Perrin": ("Garr", -22), "Rhea": ("Iris", 18), "Soren": ("Lys", -18),
    "Tess": ("Brynn", -20), "Una": ("Dain", 19), "Valea": ("Hana", -24),
    "Wren": ("Jory", 20), "Yara": ("Kara", -19), "Zev": ("Edra", 25),
}
GEAR = ["sword", "bow", "dagger", "staff", "shield", "helmet", "armor",
        "gloves", "boots", "ring", "necklace"]
MATERIALS = ["venom", "tusk", "ogre_bone", "golem_core", "ancient_bone",
             "cursed_steel", "ancient_heart"]
RARE = [
    ("#56616c", "#9ca9af", "#e3e7d9"),
    ("#455949", "#89a77a", "#ecedbf"),
    ("#334e78", "#719bc2", "#c5e9f0"),
    ("#583b68", "#ad80bb", "#f3d1fa"),
    ("#815539", "#d69b54", "#ffe1a3"),
    ("#713d4a", "#e27d87", "#ffe1bb"),
]


def plate(frame, identity, pose, direction, monstrous):
    d = ImageDraw.Draw(frame)
    body = pose
    x = 24 + (2 if body == 3 else -2 if body == 5 else 0)
    if monstrous:
        if body == 6:
            return frame
        if identity == "Goblin":
            poly(d, [(10, 22), (15, 20), (20, 23), (19, 31), (14, 36), (10, 31)], "#765339")
            line(d, [(12, 24), (16, 23), (17, 26)], "#bd9b65")
            rect(d, (13, 26, 15, 28), "#a6aaa0", INK)
        elif "Golem" in identity:
            for index in range(4):
                corner = 17 + 4 * index
                line(d, [(corner, 29 - index % 2), (corner + 2, 31), (corner + 1, 34)], "#354c48")
                rect(d, (corner, 27, corner + 1, 28), "#a4bd90")
        elif "Spider" in identity:
            for px, py in [(19, 22), (27, 21), (21, 26), (28, 25)]:
                rect(d, (px, py, px + 1, py + 1), "#dcb194")
        elif identity == "Slime":
            line(d, [(16, 28), (19, 25), (23, 24)], "#c3df9c")
            rect(d, (32, 34, 33, 35), "#b7d38d")
        elif identity == "War Wolf":
            line(d, [(17, 28), (20, 29), (18, 32), (22, 31)], "#5a4c44")
            line(d, [(27, 27), (29, 28), (27, 30)], "#dac39f")
        else:
            line(d, [(20, 30), (23, 29), (27, 30)], "#ae8d63")
            rect(d, (25, 31, 26, 32), "#e9c682")
        return frame

    # Costume trim sits inside each class silhouette.
    if identity in ("Mage", "Cleric", "Iris", "Jory", "Kara", "Lys"):
        line(d, [(x - 3, 32), (x - 3, 38), (x + 2, 39), (x + 5, 38)], GOLD)
        if direction == 2:
            poly(d, [(x, 20), (x + 3, 24), (x, 27), (x - 3, 24)], "#d3b67d")
    elif identity in ("Guardian", "Warrior", "Cora", "Dain", "Alden", "Brynn"):
        line(d, [(x-6, 22), (x-3, 23), (x-1, 22)], "#e2be8a")
        line(d, [(x+3, 21), (x+4, 26), (x+1, 28)], "#c7a57b")
    else:
        rect(d, (x - 2, 24, x, 25), "#c79760", INK)
        line(d, [(x-5, 28), (x-2, 29), (x+2, 29)], "#d4af71")
    return frame


def recruit(name, direction, pose):
    sample, shift = RECRUITS[name]
    frame = companion(sample, direction, pose, equipment_visible=False)
    colors = {ImageColor.getcolor(c, "RGBA") for c in (CAST[sample][1] + " " + CAST[sample][2]).split()}
    palette = {}
    for r, g, b, a in colors:
        palette[(r, g, b, a)] = (min(255, max(0, r + shift)), min(255, max(0, g - shift // 3)),
                                  min(255, max(0, b - shift)), a)
    frame.putdata([palette.get(color, color) for color in frame.getdata()])
    return frame


def actor_frame(identity, direction, pose, ally=False, monstrous=False):
    base_pose = pose
    if identity in RECRUITS:
        sprite = recruit(identity, direction, base_pose)
    elif identity in CAST:
        sprite = companion(identity, direction, base_pose, equipment_visible=False)
    elif monstrous:
        sprite = monster(identity, direction, base_pose)
    else:
        sprite = person(identity, direction, base_pose, ally, equipment_visible=False)
    if base_pose != 6:
        if direction == 3:
            sprite = sprite.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        sprite = plate(sprite, identity, pose, direction, monstrous)
        if direction == 3:
            sprite = sprite.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return sprite


def save_actor_sheet(name, identities, separate_companions=False):
    sheet = Image.new("RGBA", (CELL * POSE_COUNT * 4, CELL * len(identities)))
    for row, identity in enumerate(identities):
        for direction in range(4):
            for pose in range(POSE_COUNT):
                sprite = actor_frame(identity, direction, pose,
                                     not separate_companions and 6 <= row < 12,
                                     not separate_companions and row >= 18)
                sheet.alpha_composite(sprite, ((direction * POSE_COUNT + pose) * CELL, row * CELL))
    sheet.save(ROOT / name, optimize=True)


def equipment_icon(name, rank):
    dark, base, shine = RARE[rank]
    image = Image.new("RGBA", (24, 24))
    d = ImageDraw.Draw(image)
    if name in ("sword", "dagger"):
        y = 4 if name == "sword" else 8
        blade = [(8, 16), (17, y + 2), (22, y), (21, y + 5), (11, 18)]
        poly(d, blade, base)
        line(d, [(11, 15), (20, y + 2)], shine)
        line(d, [(5, 14), (12, 21)], INK, 3)
        line(d, [(5, 14), (12, 21)], GOLD)
        line(d, [(8, 17), (4, 21)], WOOD, 3)
        rect(d, (2, 20, 4, 22), base, INK)
        if rank >= 2:
            line(d, [(8, 13), (8, 16), (11, 19), (15, 19)], shine)
    elif name == "bow":
        rim = [(7, 2), (14, 4), (18, 8), (19, 13), (15, 18), (8, 21)]
        line(d, rim, INK, 5)
        line(d, rim, base, 3)
        line(d, [(8, 3), (7, 12), (8, 21)], BONE)
        line(d, [(11, 6), (16, 10), (16, 14), (12, 18)], shine)
        if rank >= 2:
            poly(d, [(14, 3), (20, 5), (19, 9), (16, 6)], base)
    elif name == "staff":
        line(d, [(5, 22), (16, 7)], INK, 5)
        line(d, [(6, 21), (16, 7)], base, 2)
        poly(d, [(14, 2), (19, 2), (22, 7), (17, 10), (13, 7)], shine)
        rect(d, (16, 4, 17, 6), base)
        if rank >= 2:
            line(d, [(11, 3), (11, 8), (14, 11), (20, 10), (22, 8)], GOLD)
    elif name == "shield":
        top = 3 if rank >= 2 else 5
        shape = [(3, 6), (12, top), (21, 6), (20, 15), (16, 20), (12, 23), (6, 19), (3, 14)]
        poly(d, shape, base)
        poly(d, [(6, 8), (12, top + 3), (18, 8), (17, 15), (12, 19), (7, 15)], dark)
        line(d, [(7, 8), (12, top + 2), (17, 7)], shine)
        line(d, [(12, 9), (12, 16)], GOLD, 2)
        line(d, [(9, 11), (15, 11)], shine)
    elif name == "helmet":
        poly(d, [(3, 18), (4, 10), (7, 5), (12, 3), (17, 5), (20, 10),
                 (21, 18), (16, 20), (15, 13), (9, 13), (8, 20)], base)
        line(d, [(6, 10), (9, 6), (13, 5), (16, 6)], shine, 2)
        if rank >= 2:
            poly(d, [(9, 5), (10, 1), (16, 0), (14, 4)], GOLD)
    elif name == "armor":
        poly(d, [(2, 7), (7, 4), (11, 7), (15, 4), (21, 7), (20, 12),
                 (17, 13), (18, 21), (6, 21), (7, 13), (3, 12)], base)
        line(d, [(4, 8), (8, 9), (11, 11), (16, 9), (19, 8)], shine, 2)
        line(d, [(7, 17), (11, 19), (17, 17)], dark, 2)
        if rank >= 2:
            poly(d, [(12, 10), (15, 13), (12, 16), (9, 13)], GOLD)
    elif name == "gloves":
        for x, y in [(3, 5), (12, 9)]:
            poly(d, [(x, y + 12), (x, y + 4), (x + 2, y + 2), (x + 3, y + 3),
                     (x + 4, y), (x + 7, y + 2), (x + 8, y + 8), (x + 7, y + 12)], base)
            line(d, [(x + 2, y + 9), (x + 6, y + 9)], shine, 2)
    elif name == "boots":
        for x, y in [(4, 3), (12, 6)]:
            poly(d, [(x, y), (x + 6, y), (x + 6, y + 8), (x + 10, y + 11),
                     (x + 10, y + 14), (x, y + 14)], dark)
            line(d, [(x+1, y+2), (x+5, y+2)], shine, 2)
            line(d, [(x+2, y+11), (x+8, y+12)], base, 2)
    elif name == "ring":
        orb(d, (5, 8, 19, 22), dark)
        orb(d, (7, 9, 17, 20), GOLD)
        orb(d, (9, 11, 15, 18), (0, 0, 0, 0))
        poly(d, [(7, 6), (12, 2), (17, 6), (12, 10)], base)
        line(d, [(9, 6), (12, 4), (14, 6)], shine)
    else:
        line(d, [(4, 4), (5, 9), (8, 12), (12, 14), (17, 11), (19, 8), (20, 4)], GOLD, 2)
        poly(d, [(12, 12), (17, 17), (12, 22), (7, 17)], base)
        line(d, [(10, 17), (12, 14), (14, 17)], shine)
    if rank >= 4:
        for x, y in ((3, 4), (20, 18)):
            line(d, [(x-1, y), (x+1, y)], shine)
            line(d, [(x, y-1), (x, y+1)], shine)
    return image


def material_icon(name):
    image = Image.new("RGBA", (24, 24))
    d = ImageDraw.Draw(image)
    if name in ("tusk", "ogre_bone", "ancient_bone"):
        color = {"tusk": "#ddccb0", "ogre_bone": "#c2a78a", "ancient_bone": "#b8c1b0"}[name]
        if name == "tusk":
            poly(d, [(4, 5), (9, 2), (17, 4), (21, 10), (20, 16), (15, 21),
                     (10, 21), (14, 16), (15, 11), (12, 8), (8, 9)], color)
            line(d, [(8, 5), (14, 6), (18, 10), (18, 15)], BONE, 2)
        else:
            poly(d, [(2, 7), (5, 3), (10, 3), (12, 7), (11, 10), (17, 15), (20, 14),
                     (22, 17), (20, 21), (16, 22), (13, 18), (7, 12), (3, 12)], color)
            line(d, [(5, 6), (8, 5), (8, 9), (16, 17), (19, 18)], BONE, 2)
            if name == "ancient_bone":
                line(d, [(5, 8), (7, 10), (6, 11)], "#58796f")
                line(d, [(16, 19), (18, 17), (20, 17)], "#58796f")
    elif name == "venom":
        poly(d, [(12, 1), (15, 5), (20, 8), (21, 14), (17, 20), (11, 22),
                 (5, 18), (3, 13), (6, 8), (9, 7)], "#4e6f39")
        poly(d, [(9, 9), (13, 7), (17, 10), (17, 15), (13, 19), (8, 16)], "#9ac85e")
        line(d, [(9, 10), (7, 13), (9, 15)], "#d8ef9b", 2)
    else:
        left, middle, right = {
            "golem_core": ("#323f44", "#81be83", "#c9e9a6"),
            "cursed_steel": ("#3b394f", "#896998", "#ceabd6"),
            "ancient_heart": ("#455145", "#63b9a1", "#def6ca"),
        }[name]
        poly(d, [(3, 11), (7, 4), (15, 2), (20, 6), (22, 13), (16, 21), (8, 22)], left)
        poly(d, [(6, 10), (13, 5), (18, 8), (19, 13), (14, 17), (9, 17)], middle)
        line(d, [(8, 10), (13, 7), (16, 9), (13, 12), (13, 16)], right, 2)
    return image


def save_items():
    sheet = Image.new("RGBA", (24 * 11, 24 * 5))
    for index, name in enumerate(ICONS + MATERIALS):
        image = material_icon(name) if name in MATERIALS else (
            equipment_icon(name, 0) if name in GEAR else item(name))
        sheet.alpha_composite(image, (24 * (index % 11), 24 * (index // 11)))
    sheet.save(ROOT / "items.png", optimize=True)
    grades = Image.new("RGBA", (24 * len(GEAR), 24 * len(RARE)))
    for rank in range(len(RARE)):
        for index, name in enumerate(GEAR):
            grades.alpha_composite(equipment_icon(name, rank), (24 * index, 24 * rank))
    grades.save(ROOT / "equipment_icons.png", optimize=True)


def save_chests():
    atlas = Image.new("RGBA", (64, 15))
    for index, opened in enumerate((False, True)):
        icon = Image.new("RGBA", (32, 15))
        d = ImageDraw.Draw(icon)
        orb(d, (2, 9, 29, 14), "#15182588", None)
        if opened:
            poly(d, [(5, 6), (6, 0), (24, 0), (27, 3), (26, 7)], "#75412f")
            line(d, [(7, 2), (23, 2), (25, 4)], "#c9884e", 2)
            poly(d, [(7, 7), (24, 5), (28, 8), (4, 9)], "#2d2322")
            rect(d, (13, 5, 18, 7), "#e1aa50", INK)
        else:
            poly(d, [(4, 8), (5, 4), (9, 2), (25, 2), (28, 5), (28, 8)], "#9d5737")
            line(d, [(7, 5), (10, 3), (24, 3)], "#edab68")
        rect(d, (4, 8, 28, 13), "#6a3e33", INK)
        line(d, [(6, 9), (26, 9)], "#be784d")
        line(d, [(7, 12), (25, 12)], "#996849")
        for x in (8, 23):
            rect(d, (x, 6, x + 1, 12), "#c89552", INK)
            line(d, [(x, 7), (x, 12)], "#e6bf77")
        if not opened:
            rect(d, (14, 7, 18, 11), GOLD, INK)
            rect(d, (16, 8, 16, 10), "#633c2f")
        atlas.alpha_composite(icon, (index * 32, 0))
    atlas.save(ROOT / "dungeon_chests.png", optimize=True)


def main():
    save_actor_sheet("actors.png", CLASSES + CLASSES + NPCS + MONSTERS)
    save_actor_sheet("companions.png", list(CAST) + list(RECRUITS), True)
    save_items()
    save_chests()


if __name__ == "__main__":
    main()
