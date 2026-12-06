"""Regenerate the original 48px actor frames and 24px UI icons with Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets"
INK, BONE, GOLD, WOOD = "#161a20", "#e9dfba", "#d4a860", "#634936"
FLESH = ("#824b37", "#c5875f", "#edb178")
STEEL = ("#43535f", "#8a9ca6", "#d7ded2")
BRASS = ("#65452d", "#af7b41", "#edc775")
COLORS = {
    "Warrior": ("#4d232b", "#a84c42", "#e47956"),
    "Guardian": ("#20383f", "#546f7f", "#8fb0b7"),
    "Assassin": ("#282338", "#634b70", "#a383aa"),
    "Ranger": ("#243f33", "#526e46", "#a7ac64"),
    "Mage": ("#202940", "#4a5c88", "#858dbb"),
    "Cleric": ("#5c4a2d", "#baa26d", "#ede0aa"),
    "npc_home": ("#4a3029", "#a05f42", "#d59850"),
    "npc_shop": ("#313d27", "#6b7642", "#aba260"),
    "npc_smith": ("#402b27", "#895b43", "#d49166"),
    "npc_brew": ("#173c34", "#3e7b59", "#83b875"),
    "npc_guild": ("#4c2939", "#8e4956", "#ca776b"),
    "npc_rune": ("#30273f", "#6d5188", "#aa87be"),
}
CLASSES = list(COLORS)[:6]
NPCS = list(COLORS)[6:]
MONSTERS = [
    "Slime", "Goblin", "Giant Spider", "War Wolf", "Orc", "Ogre", "Stone Golem",
    "Skeleton", "Undead Knight", "Goblin King", "Spider Queen", "Orc Warlord",
    "Ancient Golem", "Undead Sovereign",
]
ICONS = [
    "sword", "shield", "helmet", "armor", "gloves", "boots", "ring", "necklace",
    "potion", "stamina", "antidote", "scroll", "elixir", "feather", "ore", "coin",
    "bed", "chest", "pack", "hammer", "fire", "flask", "banner", "rune", "book",
    "door", "map", "sliders", "spark", "heart", "bow", "staff", "gel", "bone",
    "fang", "ear", "silk", "crown", "crest", "seal", "axe", "dagger", "hourglass", "pause",
]


def poly(draw, points, color, border=INK):
    draw.polygon(points, fill=color, outline=border)


def rect(draw, box, color, border=None):
    draw.rectangle(box, fill=color, outline=border)


def line(draw, points, color, width=1):
    draw.line(points, fill=color, width=width)


def orb(draw, box, color, border=INK):
    draw.ellipse(box, fill=color, outline=border)


def weapon(draw, kind, x, y, swing=False):
    dy = -8 if swing else 0
    if kind in ("staff", "crook"):
        line(draw, [(x, y + 14), (x + 3, y - 12 + dy)], INK, 4)
        line(draw, [(x, y + 13), (x + 3, y - 11 + dy)], WOOD, 2)
        if kind == "staff":
            poly(draw, [(x + 3, y - 16 + dy), (x + 7, y - 11 + dy),
                        (x + 4, y - 6 + dy), (x, y - 10 + dy)], "#7cc7c1")
            rect(draw, (x + 3, y - 13 + dy, x + 4, y - 11 + dy), "#d2f1d0")
        else:
            orb(draw, (x, y - 16 + dy, x + 8, y - 8 + dy), GOLD)
            orb(draw, (x + 2, y - 14 + dy, x + 6, y - 10 + dy), "#6e5935", None)
    elif kind == "bow":
        line(draw, [(x, y - 12), (x + 7, y - 5), (x + 8, y + 1), (x + 6, y + 8),
                    (x - 1, y + 14)], INK, 4)
        line(draw, [(x, y - 12), (x + 6, y - 5), (x + 7, y + 1), (x + 5, y + 8),
                    (x - 1, y + 14)], GOLD, 2)
        line(draw, [(x, y - 12), (x - (5 if swing else 1), y + 1), (x - 1, y + 14)], BONE)
        if swing:
            line(draw, [(x - 6, y + 1), (x + 11, y)], STEEL[2])
    elif kind == "hammer":
        line(draw, [(x - 2, y + 14), (x + 3, y - 9 + dy)], INK, 4)
        line(draw, [(x - 2, y + 13), (x + 3, y - 7 + dy)], GOLD, 2)
        poly(draw, [(x - 4, y - 13 + dy), (x + 10, y - 10 + dy),
                    (x + 8, y - 4 + dy), (x - 6, y - 6 + dy)], STEEL[1])
        line(draw, [(x - 2, y - 12 + dy), (x + 8, y - 10 + dy)], STEEL[2])
    elif kind == "axe":
        line(draw, [(x - 2, y + 14), (x + 2, y - 12 + dy)], INK, 4)
        line(draw, [(x - 2, y + 13), (x + 2, y - 11 + dy)], GOLD, 2)
        poly(draw, [(x, y - 10 + dy), (x + 8, y - 15 + dy), (x + 12, y - 11 + dy),
                    (x + 12, y - 4 + dy), (x + 3, y - 5 + dy)], STEEL[1])
        line(draw, [(x + 8, y - 13 + dy), (x + 10, y - 10 + dy),
                    (x + 10, y - 6 + dy)], STEEL[2])
    else:
        tip = (x + (14 if swing else 3), y - (9 if swing else (8 if kind == "dagger" else 16)))
        poly(draw, [(x - 1, y + 3), tip, (tip[0] + 2, tip[1] + 5), (x + 3, y + 6)], STEEL[1])
        line(draw, [(x + 1, y + 3), (tip[0], tip[1] + 2)], STEEL[2])
        line(draw, [(x - 4, y + 3), (x + 5, y + 6)], INK, 3)
        line(draw, [(x - 3, y + 3), (x + 4, y + 5)], GOLD)
        line(draw, [(x, y + 6), (x - 1, y + 10)], WOOD, 2)


def vial(draw, x, y, liquid, tall=False):
    body = [(x - 2, y), (x + 2, y), (x + 2, y + 4),
            (x + 6, y + 7), (x + 6, y + 12), (x + 3, y + 15),
            (x - 3, y + 15), (x - 6, y + 12), (x - 6, y + 7), (x - 2, y + 4)]
    if tall:
        body[3] = (x + 4, y + 7)
        body[-2] = (x - 4, y + 7)
    poly(draw, body, "#809e92")
    poly(draw, [(x - 5, y + 8), (x + 5, y + 8), (x + 4, y + 12), (x + 2, y + 14),
                (x - 3, y + 14), (x - 5, y + 11)], liquid, None)
    rect(draw, (x - 2, y - 2, x + 2, y + 1), WOOD)
    rect(draw, (x - 4, y + 7, x - 3, y + 10), "#d9e8c9")
    rect(draw, (x - 2, y + 4, x - 1, y + 5), BONE)


def person(role, direction, pose, companion=False, equipment_visible=True):
    image = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(image)
    shade, main, light = COLORS[role]
    skin = FLESH if not companion else ("#674439", "#9c674d", "#cd946d")
    rear = direction == 2
    side = direction in (1, 3)
    stride = 3 if pose == 1 else (-3 if pose == 2 else 0)
    attack, cast = pose == 3, pose == 4
    lean = 2 if attack else (-2 if pose == 5 else 0)
    cx = 24 + lean
    step = int(stride != 0)
    robe = role in ("Mage", "Cleric", "npc_home", "npc_shop", "npc_brew", "npc_rune")
    if role in ("Warrior", "Ranger", "Assassin", "npc_guild", "Cleric", "npc_rune"):
        poly(d, [(cx - 7, 17), (cx + 6, 16), (cx + 10, 28),
                 (cx + 13 - stride, 38), (cx - 11, 39), (cx - 9, 29)], shade)
        line(d, [(cx - 7, 21), (cx - 9, 36), (cx - 6, 37)], main, 2)
    for foot, turn in [(-5, stride), (4, -stride)]:
        fx = cx + foot + (turn if side else turn // 3)
        fy = 40 + (turn // 2 if not side else -step)
        poly(d, [(cx + foot - 2, 30), (cx + foot + 3, 30), (fx + 3, fy),
                 (fx + 4, fy + 2), (fx - 4, fy + 2), (fx - 4, fy - 1)], "#403537")
        line(d, [(fx - 2, fy), (fx + 2, fy)], "#7e6050", 2)
    if robe:
        poly(d, [(cx - 5, 23), (cx + 6, 23), (cx + 10 + stride // 2, 39),
                 (cx + 5, 41), (cx - 9, 39)], shade)
        poly(d, [(cx - 4, 23), (cx + 4, 22), (cx + 5, 37), (cx - 7, 38)], main, None)
        line(d, [(cx, 25), (cx - 1, 38), (cx + 7, 39)], light, 2)
        line(d, [(cx - 5, 32), (cx - 7, 37)], shade)
    bottom = 30 if not robe else 28
    half = 8 if role in ("Warrior", "Guardian", "npc_smith", "npc_guild") else 6
    poly(d, [(cx - half, 18), (cx + half, 18), (cx + 7, bottom),
             (cx - 6, bottom + 1)], main)
    poly(d, [(cx - half + 1, 19), (cx + 3, 19), (cx + 2, 24),
             (cx - half + 2, 25)], light, None)
    line(d, [(cx - 6, bottom - 1), (cx + 6, bottom - 1)], "#493a31", 2)
    rect(d, (cx - 1, bottom - 2, cx + 1, bottom), GOLD)
    if role in ("Warrior", "Guardian", "npc_guild"):
        poly(d, [(cx - 10, 17), (cx - 5, 16), (cx - 2, 20), (cx - 9, 23)], STEEL[1])
        poly(d, [(cx + 4, 17), (cx + 9, 17), (cx + 11, 22), (cx + 5, 22)], STEEL[0])
    elif role == "npc_smith":
        poly(d, [(cx - 4, 18), (cx + 4, 18), (cx + 5, 34), (cx - 6, 35)], "#503736")
        line(d, [(cx - 3, 19), (cx - 4, 32)], "#c38963")
    elif role in ("Cleric", "npc_home"):
        rect(d, (cx - 2, 20, cx + 2, 27), BONE)
        line(d, [(cx, 21), (cx, 26)], BRASS[0])
    else:
        line(d, [(cx - 5, 19), (cx + 5, 26)], "#3a302d", 2)
    for hand in (-1, 1):
        hx = cx + hand * (10 if not side else 8) + (5 if attack and hand == 1 else 0)
        hy = 25 + hand * stride // 2 - (6 if cast else 0)
        poly(d, [(cx + hand * half, 19), (hx + hand * 2, hy - 2),
                 (hx + hand, hy + 2), (hx - 2, hy + 2)], shade)
        rect(d, (hx - 2, hy, hx + 1, hy + 3), skin[1], INK)
    head = cx + (2 if side else 0)
    cap = 1 if stride == 0 else 0
    poly(d, [(head - 5, 7 + cap), (head + 4, 7 + cap), (head + 6, 11 + cap),
             (head + 5, 16 + cap), (head + 2, 19 + cap), (head - 4, 17 + cap),
             (head - 6, 13 + cap)], skin[1] if not rear else shade)
    if not rear:
        rect(d, (head - 3, 11 + cap, head + 3, 13 + cap), skin[2])
        rect(d, (head + 2, 13 + cap, head + 3, 14 + cap), INK)
        if not side:
            rect(d, (head - 3, 13 + cap, head - 2, 14 + cap), INK)
        rect(d, (head - 1, 16 + cap, head + 2, 16 + cap), skin[0])
    if role == "Warrior" and not equipment_visible:
        poly(d, [(head - 7, 13), (head - 7, 7), (head - 10, 4), (head - 5, 5),
                 (head - 2, 2), (head + 3, 4), (head + 8, 9), (head + 6, 12),
                 (head + 3, 8), (head - 2, 9), (head - 4, 15)], "#633a2c")
        line(d, [(head - 5, 7), (head - 1, 5), (head + 4, 7)], "#b47a49", 2)
        if rear:
            poly(d, [(head - 5, 9), (head + 4, 8), (head + 4, 17), (head - 4, 17)], "#633a2c")
    elif role in ("Warrior", "Guardian"):
        poly(d, [(head - 7, 10), (head - 6, 5), (head - 2, 3), (head + 4, 4),
                 (head + 7, 8), (head + 6, 14), (head + 4, 14), (head + 3, 10),
                 (head - 3, 10), (head - 4, 15), (head - 6, 14)], STEEL[1])
        line(d, [(head - 5, 7), (head - 1, 5), (head + 4, 6)], STEEL[2])
        if role == "Warrior":
            poly(d, [(head - 1, 5), (head - 2, 1), (head - 7, 2),
                     (head - 10, 5), (head - 5, 4), (head - 3, 7)], light)
        if rear:
            rect(d, (head - 4, 11, head + 4, 15), STEEL[0])
    elif role in ("npc_brew", "npc_shop") or (role == "Mage" and equipment_visible):
        poly(d, [(head - 10, 11), (head - 6, 8), (head - 4, 3), (head + 2, 1),
                 (head + 6, 5), (head + 6, 8), (head + 10, 10),
                 (head + 7, 12), (head - 8, 12)], main)
        line(d, [(head - 6, 8), (head + 6, 8)], GOLD, 2)
        line(d, [(head - 3, 5), (head + 1, 3), (head + 4, 4)], light)
        if role == "npc_brew" and not rear:
            poly(d, [(head - 5, 14), (head - 2, 15), (head + 5, 14),
                     (head + 4, 18), (head - 2, 21)], "#594033")
    elif role in ("Assassin", "Ranger", "Cleric", "Mage", "npc_home", "npc_rune"):
        poly(d, [(head - 7, 15), (head - 7, 8), (head - 4, 4), (head + 2, 3),
                 (head + 6, 6), (head + 8, 13), (head + 6, 18),
                 (head + 4, 15), (head + 4, 9), (head, 8), (head - 4, 10),
                 (head - 4, 16), (head - 3, 19)], main)
        line(d, [(head - 6, 11), (head - 4, 6), (head + 1, 5)], light)
        if rear:
            poly(d, [(head - 4, 10), (head + 4, 9), (head + 5, 17), (head - 3, 17)], main, None)
        elif role == "Assassin":
            line(d, [(head - 4, 16), (head + 5, 15)], shade, 3)
        elif role == "Ranger":
            line(d, [(head + 4, 7), (head + 9, 2)], BRASS[2], 2)
        elif role in ("Mage", "Cleric"):
            line(d, [(head - 5, 9), (head - 1, 6), (head + 4, 8)], GOLD)
            rect(d, (head - 1, 6, head, 7), BONE)
    else:
        poly(d, [(head - 6, 12), (head - 6, 7), (head - 3, 4),
                 (head + 3, 4), (head + 6, 7), (head + 5, 11),
                 (head + 3, 8), (head - 3, 9), (head - 3, 13)], "#664338")
        line(d, [(head - 6, 9), (head + 6, 9)], light, 2)
    equipment = {"Warrior": "sword", "Guardian": "sword", "Assassin": "dagger", "Ranger": "bow",
                 "Mage": "staff", "Cleric": "crook", "npc_smith": "hammer", "npc_guild": "sword",
                 "npc_rune": "staff"}
    if role in equipment and (equipment_visible or role in NPCS):
        weapon(d, equipment[role], 33 if not attack else 30, 23 - (4 if cast else 0), attack or cast)
    if role == "Guardian" and equipment_visible:
        poly(d, [(8, 21), (14, 19), (20, 21), (20, 29), (15, 35),
                 (10, 31), (8, 26)], STEEL[1])
        poly(d, [(10, 23), (15, 21), (18, 23), (18, 28), (15, 32), (11, 28)], shade, None)
        line(d, [(15, 23), (15, 29)], GOLD, 2)
        line(d, [(12, 25), (17, 25)], GOLD)
    if role in ("npc_home", "npc_shop") and not rear:
        poly(d, [(9, 26), (19, 26), (18, 33), (11, 34)], BRASS[1])
        line(d, [(11, 26), (12, 22), (16, 22), (18, 26)], GOLD)
        for x in (12, 15, 17):
            line(d, [(x, 29), (x, 32)], BRASS[2])
    if role == "npc_brew":
        vial(d, 34, 15, "#9d70b4")
    if companion:
        line(d, [(cx - 5, 22), (cx - 2, 23), (cx - 4, 27)], "#a9c1a0", 2)
    if cast:
        for x, y in [(9, 15), (12, 10), (39, 10), (42, 19)]:
            line(d, [(x - 2, y), (x + 2, y)], "#9dd4c9")
            line(d, [(x, y - 2), (x, y + 2)], BONE)
    if pose == 5:
        line(d, [(6, 16), (9, 19), (6, 22)], "#ee9279")
    if pose == 6:
        image = flattened(image)
    return image.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if direction == 3 else image


def flattened(image):
    crop = image.crop(image.getbbox()).rotate(90, expand=True)
    crop = crop.resize((min(42, crop.width), max(8, crop.height // 2)), Image.Resampling.NEAREST)
    result = Image.new("RGBA", (48, 48))
    result.alpha_composite(crop, ((48 - crop.width) // 2, 43 - crop.height))
    return result


def monster(name, direction, pose):
    image = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(image)
    moving = 2 if pose == 1 else (-2 if pose == 2 else 0)
    side = direction in (1, 3)
    rear = direction == 2
    strike = pose == 3
    if name == "Slime":
        stretch = 3 if pose in (1, 3) else -2 if pose == 2 else 0
        poly(d, [(7, 39), (10, 34), (11, 27), (17, 22 - stretch), (28, 19 - stretch),
                 (35, 24 - stretch), (38, 34), (43, 39), (38, 43), (11, 43)], "#28543d")
        poly(d, [(10, 38), (16, 29), (17, 25 - stretch), (28, 21 - stretch),
                 (34, 27 - stretch), (36, 36), (31, 39), (17, 40)], "#638c50", None)
        line(d, [(17, 27 - stretch), (24, 23 - stretch), (28, 23 - stretch)], "#bad08a", 2)
        for x, y in [(17, 32), (31, 31), (13, 37), (28, 38)]:
            rect(d, (x, y, x + 2, y + 1), "#9eb971")
        if not rear:
            for x in ([29, 34] if side else [20, 29]):
                rect(d, (x, 32, x + 2, 35), INK)
    elif "Spider" in name:
        queen = name == "Spider Queen"
        dark, color, accent = ("#382033", "#834263", "#e18c96") if queen else ("#31253c", "#6e4a65", "#b5879b")
        for sign in (-1, 1):
            for i in range(4):
                root = (24 + 5 * sign, 26 + i * 3)
                bend = (24 + (15 + (i % 2) * 3) * sign, 19 + i * 5)
                end = (24 + (20 - i * 2) * sign, 29 + i * 4 + sign * moving)
                line(d, [root, bend, end], INK, 4)
                line(d, [root, bend, end], color if i % 2 else dark, 2)
                rect(d, (bend[0], bend[1], bend[0] + 1, bend[1] + 1), accent)
        orb(d, (12 if queen else 15, 14 if queen else 18, 35 if queen else 33, 32), dark)
        orb(d, (15 if queen else 17, 16 if queen else 20, 32, 30), color, None)
        poly(d, [(23, 18), (28, 23), (24, 29), (19, 24)], accent, None)
        orb(d, (17, 28, 31, 40), dark)
        if not rear:
            for x, y in [(20, 34), (26, 34), (23, 31), (29, 31)]:
                rect(d, (x, y, x + 1, y + 1), "#fbb586")
            for x in (19, 28):
                poly(d, [(x, 37), (x + 3, 37), (x + 1, 43 if strike else 41)], BONE)
        if queen:
            for x in (11, 19, 31):
                poly(d, [(x, 19), (x + 2, 9), (x + 5, 18)], BRASS[2])
    elif name == "War Wolf":
        for x, y in [(13, 34), (19, 36), (30, 33), (36, 35)]:
            line(d, [(x, y), (x + moving, y + 7), (x + 3 + moving, y + 7)], INK, 5)
            line(d, [(x, y), (x + moving, y + 6)], "#73675d", 2)
        poly(d, [(7, 30), (2, 22), (8, 25), (15, 30), (15, 35)], "#766958")
        poly(d, [(10, 29), (17, 23), (31, 23), (36, 28), (34, 35), (29, 38),
                 (17, 39), (10, 35)], "#817364")
        poly(d, [(15, 28), (20, 24), (31, 25), (28, 30), (16, 33)], "#a7997e", None)
        poly(d, [(27, 24), (29, 16), (34, 21), (38, 15), (39, 23), (45, 28),
                 (43, 33), (36, 35), (31, 31)], "#978773")
        rect(d, (39, 27, 43, 29), INK)
        rect(d, (35, 24, 37, 25), "#ffc677")
        if strike:
            poly(d, [(36, 29), (44, 30), (41, 35), (37, 34)], "#4e292e")
            rect(d, (40, 30, 41, 32), BONE)
        if direction == 0 and not strike:
            poly(d, [(27, 22), (31, 17), (35, 20), (40, 18), (42, 28), (39, 35),
                     (33, 36), (28, 31)], "#a4927c")
            rect(d, (33, 30, 37, 32), INK)
            rect(d, (31, 25, 32, 26), GOLD)
            rect(d, (38, 25, 39, 26), GOLD)
    elif name in ("Skeleton", "Undead Knight", "Undead Sovereign"):
        king = name == "Undead Sovereign"
        armored = name != "Skeleton"
        if king:
            poly(d, [(17, 12), (30, 11), (38, 21), (37, 31), (43, 41), (34, 44),
                     (24, 42), (13, 45), (6, 42), (13, 28), (12, 20)], "#29253b")
            line(d, [(14, 22), (15, 33), (11, 41), (17, 41)], "#675472", 2)
            line(d, [(29, 23), (33, 35), (31, 42)], "#826175", 2)
        for x, sign in [(19, -1), (28, 1)]:
            line(d, [(x, 29), (x + moving * sign, 36), (x + 2 + moving * sign, 42)], INK, 5)
            line(d, [(x, 29), (x + moving * sign, 36), (x + 2 + moving * sign, 41)], BONE, 2)
            line(d, [(x - 2, 41), (x + 4 + moving * sign, 42)], "#9a927e", 2)
        line(d, [(24, 17), (24, 33)], BONE, 4)
        for y in (19, 22, 25, 28):
            line(d, [(19, y), (23, y + 2), (28, y)], "#c3bc9e", 2)
        if armored:
            poly(d, [(15, 19), (18, 15), (30, 15), (34, 19), (31, 28), (23, 32),
                     (17, 26)], "#535269" if king else STEEL[0])
            line(d, [(18, 18), (23, 21), (30, 17)], GOLD if king else STEEL[1], 2)
            line(d, [(18, 24), (23, 28), (30, 23)], "#88677c")
        orb(d, (17, 6, 30, 20), "#cabf9e")
        rect(d, (20, 15, 27, 19), "#b5a88d", INK)
        if not rear:
            rect(d, (20, 11, 22, 13), INK)
            rect(d, (26, 11, 28, 13), INK)
            rect(d, (23, 14, 24, 15), "#645941")
            for x in (21, 24, 27):
                rect(d, (x, 17, x, 18), BONE)
        if king:
            poly(d, [(16, 10), (15, 2), (20, 6), (24, 0), (27, 6), (33, 3),
                     (31, 11), (26, 12), (23, 8), (20, 11)], GOLD)
            weapon(d, "staff", 37, 24, strike)
        else:
            line(d, [(17, 21), (12, 25), (11, 30)], BONE, 2)
            weapon(d, "sword", 33, 25, strike)
            if armored:
                poly(d, [(7, 21), (14, 20), (19, 24), (16, 34), (10, 37),
                         (6, 32)], "#4d5864")
                line(d, [(8, 24), (13, 23), (16, 26), (13, 33)], "#a58d83")
    elif "Golem" in name:
        ancient = name == "Ancient Golem"
        stone = ("#293a40", "#5c7b79", "#9fae83") if ancient else ("#374046", "#747c79", "#a6a797")
        for x, off in [(16, moving), (28, -moving)]:
            poly(d, [(x - 4, 29), (x + 4, 29), (x + 5 + off, 37),
                     (x + 6 + off, 43), (x - 6 + off, 43), (x - 6, 39)], stone[0])
            line(d, [(x - 3 + off, 40), (x + 3 + off, 40)], stone[1], 2)
        for sign in (-1, 1):
            x = 24 + sign * 13
            py = 12 if strike else 17
            poly(d, [(x - 5, py), (x + 4, py), (x + 7, py + 5), (x + 6, 35),
                     (x - 4, 37), (x - 7, 29)], stone[1])
            line(d, [(x - 3, py + 4), (x + 4, py + 5), (x + 4, py + 10)], stone[2], 2)
            line(d, [(x - 5, 29), (x + 4, 29)], stone[0], 2)
        poly(d, [(13, 14), (22, 10), (33, 13), (36, 24), (31, 35), (17, 35),
                 (12, 24)], stone[1])
        poly(d, [(15, 18), (25, 13), (30, 16), (25, 22), (18, 24)], stone[2], None)
        line(d, [(18, 29), (23, 26), (26, 30), (33, 27)], stone[0], 2)
        poly(d, [(17, 11), (19, 5), (30, 5), (33, 12), (29, 18), (20, 18)], stone[0])
        line(d, [(20, 9), (29, 8)], stone[2], 2)
        if not rear:
            rect(d, (21, 12, 22, 13), "#bde59f")
            rect(d, (27, 12, 29, 13), "#bde59f")
        if ancient:
            poly(d, [(24, 19), (30, 24), (25, 32), (19, 25)], "#a9e1a0")
            line(d, [(18, 20), (21, 23), (21, 26)], "#70ac97")
    else:
        goblin = "Goblin" in name
        boss = name.endswith(("King", "Warlord"))
        ogre = name == "Ogre"
        large = boss or ogre
        tone = ("#474634", "#8b7c53", "#d2b874") if ogre else ("#364733", "#768351", "#acaa6c")
        wide = 10 if large else 7
        for x, m in [(18, moving), (28, -moving)]:
            poly(d, [(x - 3, 30), (x + 4, 30), (x + m + 3, 40), (x + m + 5, 42),
                     (x + m - 4, 43)], "#504035")
            line(d, [(x + m - 2, 39), (x + m + 3, 40)], tone[0], 2)
        poly(d, [(24 - wide, 18), (24 + wide, 18), (24 + wide, 31), (24 + 5, 37),
                 (24 - 7, 36), (24 - wide, 29)], "#7c3f3d" if boss else "#665542")
        line(d, [(16, 29), (32, 28)], "#40332b", 3)
        rect(d, (22, 28, 25, 30), GOLD)
        for sign in (-1, 1):
            x = 24 + sign * wide
            poly(d, [(x - 3, 19), (x + 3, 18), (x + 4 + sign, 25),
                     (x + sign * 3, 31), (x - 4, 28)], tone[1])
            if boss or not goblin:
                line(d, [(x - 3, 20), (x + 3, 20), (x + 4, 23)], STEEL[1], 2)
        y = 9 if large else 13
        poly(d, [(16, y + 4), (18, y), (28, y - 1), (31, y + 2), (36, y),
                 (32, y + 8), (29, y + 13), (20, y + 13), (16, y + 9),
                 (12, y + 3)], tone[1])
        line(d, [(18, y + 4), (25, y + 2), (30, y + 3)], tone[2], 2)
        if not rear:
            rect(d, (18, y + 5, 21, y + 6), "#f5d491")
            rect(d, (26, y + 5, 29, y + 6), "#f5d491")
            rect(d, (20, y + 10, 28, y + 11), tone[0])
            if not goblin:
                poly(d, [(19, y + 8), (23, y + 11), (21, y + 12)], BONE, None)
                poly(d, [(29, y + 8), (25, y + 11), (28, y + 12)], BONE, None)
        if boss:
            poly(d, [(16, y + 3), (15, y - 4), (20, y - 1), (24, y - 6),
                     (28, y - 2), (33, y - 4), (31, y + 3)], GOLD)
            rect(d, (23, y - 1, 25, y + 1), "#bd6147")
        weapon(d, ("dagger" if goblin else "axe") if not ogre else "hammer", 34, 25, strike)
    if pose == 5:
        line(d, [(8, 19), (11, 22), (8, 25)], "#e8a184")
    if pose == 6:
        image = flattened(image)
    if side and direction == 3:
        image = image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return image


def item(id):
    canvas = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(canvas)
    if id in ("sword", "axe", "dagger", "staff", "bow", "hammer"):
        weapon(d, id, 21, 22)
        if id in ("sword", "dagger"):
            canvas = canvas.rotate(-31, Image.Resampling.NEAREST, center=(24, 24))
    elif id in ("potion", "stamina", "antidote", "elixir", "flask"):
        vial(d, 24, 13, {"potion": "#c96061", "stamina": "#68a9bb", "antidote": "#85ad60",
             "elixir": "#dfb262", "flask": "#ad80bb"}[id], id in ("elixir", "stamina"))
    elif id in ("shield", "crest", "seal"):
        poly(d, [(13, 14), (24, 10), (35, 14), (34, 27), (29, 34), (24, 38),
                 (18, 33), (14, 27)], BRASS[1] if id != "shield" else STEEL[1])
        poly(d, [(17, 16), (24, 13), (31, 16), (30, 27), (24, 33), (18, 27)],
             "#683e48" if id != "shield" else "#465764", None)
        if id == "crest":
            line(d, [(18, 18), (21, 23), (24, 17), (27, 23), (30, 18)], GOLD, 3)
        elif id == "seal":
            orb(d, (19, 18, 29, 28), "#936caa", GOLD)
        else:
            line(d, [(24, 16), (24, 28)], GOLD, 2)
            line(d, [(20, 21), (28, 21)], GOLD, 2)
    elif id == "helmet":
        poly(d, [(12, 31), (13, 19), (17, 13), (27, 11), (34, 18), (35, 32),
                 (27, 34), (27, 23), (20, 23), (20, 34)], STEEL[1])
        line(d, [(15, 21), (19, 15), (28, 14), (32, 18)], STEEL[2], 2)
        rect(d, (22, 24, 25, 30), "#43535f")
    elif id == "armor":
        poly(d, [(13, 15), (20, 11), (24, 15), (29, 11), (36, 15), (34, 23),
                 (31, 25), (32, 35), (16, 35), (17, 25), (13, 23)], STEEL[1])
        line(d, [(16, 17), (24, 21), (33, 16)], STEEL[2], 2)
        line(d, [(17, 30), (24, 32), (31, 30)], GOLD, 2)
    elif id == "gloves":
        poly(d, [(16, 15), (18, 12), (20, 16), (22, 10), (24, 11), (25, 15),
                 (28, 11), (30, 13), (30, 18), (33, 16), (35, 17), (34, 26),
                 (30, 34), (18, 34), (16, 26), (11, 20), (12, 17)], STEEL[1])
        line(d, [(18, 25), (21, 22), (28, 22), (31, 25)], STEEL[2], 2)
        line(d, [(18, 31), (29, 31)], GOLD, 2)
    elif id == "boots":
        for x, delta in [(14, 0), (25, 3)]:
            poly(d, [(x, 12 + delta), (x + 7, 12 + delta), (x + 7, 22 + delta),
                     (x + 11, 25 + delta), (x + 12, 32 + delta), (x, 32 + delta)], "#856653")
            line(d, [(x + 1, 16 + delta), (x + 6, 16 + delta)], GOLD, 2)
    elif id == "rune":
        poly(d, [(12, 15), (30, 10), (36, 17), (33, 36), (15, 38), (10, 30)], "#626273")
        line(d, [(17, 30), (22, 17), (29, 22), (19, 25)], "#e1adf0", 3)
    elif id == "spark":
        poly(d, [(24, 8), (27, 20), (39, 23), (28, 27), (24, 39),
                 (20, 27), (9, 23), (20, 20)], GOLD)
        rect(d, (22, 21, 26, 25), BONE)
    elif id in ("ring", "necklace", "coin", "crown"):
        orb(d, (12, 15, 35, 37), BRASS[1])
        orb(d, (15, 17, 32, 34), GOLD, None)
        if id in ("ring", "necklace"):
            orb(d, (18, 21, 29, 32), "#242229")
            poly(d, [(16, 17), (23, 8), (31, 16), (25, 23)], "#8cc5c0")
            line(d, [(19, 16), (23, 11), (27, 16)], "#d3ebd1", 2)
        elif id == "crown":
            poly(d, [(12, 29), (11, 15), (18, 20), (24, 11), (29, 21),
                     (36, 15), (34, 29)], GOLD)
            rect(d, (22, 23, 26, 26), "#a94d53")
        else:
            line(d, [(24, 17), (29, 23), (25, 29), (20, 26), (24, 22)], BRASS[0], 2)
    elif id == "silk":
        for radius in (5, 10, 15):
            d.polygon([(24, 24-radius), (24+radius, 24-radius//2), (24+radius, 24+radius//2),
                       (24, 24+radius), (24-radius, 24+radius//2), (24-radius, 24-radius//2)],
                      outline="#bcb5cd", width=2)
        for end in [(24, 8), (39, 16), (39, 32), (24, 40), (9, 32), (9, 16)]:
            line(d, [(24, 24), end], "#eee6ee", 2)
    elif id == "banner":
        poly(d, [(15, 13), (34, 13), (34, 30), (25, 38), (15, 31)], "#9f414e")
        rect(d, (11, 10, 37, 13), GOLD, INK)
        poly(d, [(24, 17), (29, 22), (24, 29), (20, 22)], GOLD)
    elif id == "book":
        rect(d, (13, 10, 34, 37), "#835544", INK)
        rect(d, (15, 32, 33, 35), BONE)
        line(d, [(17, 12), (17, 30)], GOLD, 2)
        poly(d, [(25, 15), (30, 21), (25, 26), (21, 21)], GOLD)
    elif id in ("scroll", "map"):
        poly(d, [(11, 13), (18, 12), (27, 15), (36, 12), (36, 33),
                 (27, 36), (18, 33), (11, 35)], "#d4bc86")
        line(d, [(25, 15), (25, 33)], BRASS[0], 2)
        for y in (19, 23, 27):
            line(d, [(15, y), (21, y + 1)], BRASS[1], 2)
            line(d, [(28, y + 1), (32, y)], BRASS[1], 2)
        if id == "scroll":
            rect(d, (8, 11, 38, 14), GOLD, INK)
            orb(d, (24, 25, 32, 33), "#aa545a")
    elif id in ("chest", "pack", "bed", "door"):
        if id == "bed":
            rect(d, (12, 13, 36, 34), WOOD, INK)
            rect(d, (15, 15, 33, 20), BONE, INK)
            rect(d, (14, 21, 34, 32), "#ab6d65", INK)
            line(d, [(14, 24), (34, 24)], "#d99e86", 2)
        elif id == "door":
            poly(d, [(13, 37), (13, 17), (18, 10), (29, 10), (35, 17),
                     (35, 37)], BRASS[1])
            line(d, [(16, 35), (16, 18), (23, 13), (31, 18), (31, 35)], GOLD, 2)
            rect(d, (26, 24, 29, 27), BONE, INK)
        elif id == "pack":
            orb(d, (18, 8, 29, 20), WOOD, INK)
            poly(d, [(14, 14), (32, 14), (36, 21), (36, 35), (12, 35), (12, 21)], "#a76d48")
            rect(d, (16, 24, 32, 33), WOOD, INK)
            rect(d, (22, 23, 26, 27), GOLD, INK)
        else:
            poly(d, [(11, 20), (14, 14), (33, 14), (37, 21), (36, 34), (12, 34)], BRASS[1])
            rect(d, (12, 21, 36, 24), WOOD, INK)
            line(d, [(16, 16), (16, 32), (32, 32), (32, 16)], GOLD, 2)
            rect(d, (21, 21, 27, 27), BONE, INK)
    elif id == "pause":
        rect(d, (13, 10, 20, 37), BRASS[1], INK)
        rect(d, (27, 10, 34, 37), BRASS[1], INK)
        rect(d, (14, 11, 17, 35), GOLD)
        rect(d, (28, 11, 31, 35), GOLD)
    elif id in ("ore", "gel", "ear", "fang", "bone", "feather", "fire", "heart"):
        shades = {"ore": "#8b8681", "gel": "#83a35d", "ear": "#9e9d68", "fang": "#e3d5ad",
                  "bone": "#c9bfaa", "feather": "#e98259", "fire": "#e89c54", "heart": "#c96168"}
        polygons = {
            "ore": [(10, 29), (14, 17), (25, 10), (36, 18), (38, 30), (32, 36), (18, 36)],
            "gel": [(9, 32), (14, 25), (18, 18), (27, 15), (34, 21), (36, 30), (39, 33), (30, 37), (16, 37)],
            "ear": [(12, 13), (30, 18), (35, 27), (31, 36), (22, 33), (19, 25)],
            "fang": [(13, 17), (25, 11), (35, 17), (34, 27), (27, 35), (18, 38), (22, 28), (21, 23)],
            "bone": [(12, 15), (17, 10), (22, 13), (23, 18), (30, 26), (36, 26), (38, 33), (34, 37), (28, 35), (26, 31), (19, 23), (14, 24), (10, 20)],
            "feather": [(11, 35), (14, 22), (21, 16), (25, 12), (37, 9), (36, 19), (31, 26), (26, 31), (19, 33)],
            "fire": [(11, 32), (15, 21), (17, 25), (20, 15), (27, 8), (27, 20), (32, 16), (37, 30), (31, 37), (18, 37)],
            "heart": [(11, 17), (17, 12), (24, 16), (31, 12), (37, 17), (36, 25), (24, 37), (12, 25)],
        }
        poly(d, polygons[id], shades[id])
        line(d, [(17, 23), (23, 18), (28, 18)], BONE, 2)
        if id == "feather":
            line(d, [(11, 37), (20, 28), (32, 14)], GOLD, 2)
    elif id == "sliders":
        for x, y in [(17, 15), (29, 24), (21, 33)]:
            rect(d, (10, y - 1, 37, y + 1), STEEL[1])
            rect(d, (x - 3, y - 3, x + 3, y + 3), GOLD, INK)
    elif id == "hourglass":
        poly(d, [(13, 12), (34, 12), (30, 19), (25, 24), (32, 31), (34, 36),
                 (13, 36), (15, 31), (22, 24), (16, 18)], "#a1b9c2")
        poly(d, [(18, 16), (29, 16), (24, 22)], GOLD, None)
        poly(d, [(16, 34), (24, 27), (31, 34)], GOLD, None)
        for y in (10, 35):
            rect(d, (11, y, 36, y + 3), BRASS[1], INK)
    bounds = canvas.getbbox()
    crop = canvas.crop(bounds)
    crop.thumbnail((21, 21), Image.Resampling.NEAREST)
    result = Image.new("RGBA", (24, 24))
    result.alpha_composite(crop, ((24 - crop.width) // 2, (24 - crop.height) // 2))
    return result


def main():
    from draw_animation_art import main as draw_animations

    draw_animations()


if __name__ == "__main__":
    main()
