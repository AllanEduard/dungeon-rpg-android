"""Regenerate the 48px companion frames and 24px guild icons."""
from PIL import Image, ImageDraw

from draw_pixel_art import BONE, GOLD, INK, ROOT, STEEL, WOOD, flattened, line, orb, poly, rect

# Class, three cloth shades, and hair or headgear palette.
CAST = {
    "Alden": ("Warrior", "#5f2a29 #ae5342 #e07c5d", "#332b35 #605366 #968d94"),
    "Brynn": ("Warrior", "#50272e #893344 #cd5c59", "#3c2628 #714639 #af7860"),
    "Cora": ("Guardian", "#25384d #496c91 #8db0cc", "#424752 #8d979e #d7d7d2"),
    "Dain": ("Guardian", "#233b3b #39726a #7daf93", "#41434b #788c8a #adc0b4"),
    "Edra": ("Assassin", "#302344 #654481 #a37ac3", "#302344 #654481 #a37ac3"),
    "Fen": ("Assassin", "#2d282d #504351 #80646b", "#322c35 #514652 #89808a"),
    "Garr": ("Ranger", "#29392a #4c663c #8ca358", "#263627 #566f3c #a4a468"),
    "Hana": ("Ranger", "#374031 #72804a #b5aa66", "#4a2c2b #8d5136 #cc8752"),
    "Iris": ("Mage", "#252a4e #4a5194 #929bcf", "#252a4e #525aab #9ba6dc"),
    "Jory": ("Mage", "#352943 #695578 #a689ad", "#372c44 #695383 #a28bb8"),
    "Kara": ("Cleric", "#786144 #c2a86d #f5e4b2", "#766345 #c9af7a #f9e7b8"),
    "Lys": ("Cleric", "#3d5654 #739486 #c2cca5", "#3c5351 #74958c #b9ccb3")
}


def companion(name, direction, pose, equipment_visible=True):
    job, fabric, headwear = CAST[name]
    dark, main, light = fabric.split()
    hair_dark, hair, hair_light = headwear.split()
    image = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(image)
    side, rear = direction in (1, 3), direction == 2
    cast, attack = pose == 4, pose == 3
    step = [0, 3, -3, 0, 0, 0, 0][pose]
    x = 24 + (2 if attack else -2 if pose == 5 else 0)
    head = x + int(side) * 2
    shoulders = 8 if job in ("Warrior", "Guardian") else 6
    robes = job in ("Mage", "Cleric")
    cloak = name in ("Edra", "Garr", "Hana", "Lys")
    skin = ("#714636", "#bd865d", "#f0c095") if name not in ("Dain", "Fen", "Garr") else ("#563a31", "#947050", "#c89570")

    if cloak:
        hem = 13 if name in ("Hana", "Lys") else 10
        poly(d, [(x - 8, 17), (x + 4, 16), (x + 9, 21), (x + hem, 36),
                 (x + 3, 40), (x - hem, 38), (x - 9, 30)], dark)
        line(d, [(x - 8, 22), (x - 9, 31), (x - hem + 1, 37), (x, 38)], main, 2)
        if rear:
            line(d, [(x + 1, 19), (x + 4, 29), (x + 4, 37)], light)
    for foot, shift in ((-5, step), (4, -step)):
        ankle = x + foot + (shift if side else shift // 2)
        ground = 40 + (shift // 2 if not side else -int(step != 0))
        poly(d, [(x + foot - 3, 30), (x + foot + 2, 30), (ankle + 2, ground - 1),
                 (ankle + 4, ground + 1), (ankle + 4, ground + 2), (ankle - 3, ground + 2),
                 (ankle - 4, ground - 1)], "#544034")
        line(d, [(ankle - 2, ground - 1), (ankle + 1, ground - 1)], "#a07956")
    if robes:
        poly(d, [(x - 5, 22), (x + 5, 22), (x + 9 + step // 2, 40),
                 (x + 4, 41), (x - (11 if name in ("Lys", "Jory") else 8), 40)], dark)
        poly(d, [(x - 4, 23), (x + 4, 23), (x + 6, 39), (x - 6, 39)], main, None)
        line(d, [(x + (1 if side else -1), 25), (x, 37), (x + 5, 38)], light, 2)
        if job == "Cleric":
            line(d, [(x - 5, 38), (x + 5, 38)], GOLD)
            line(d, [(x + 4, 30), (x + 5, 37)], BONE)
    poly(d, [(x - shoulders, 18), (x + shoulders, 18), (x + 7, 28), (x + 4, 32),
             (x - 6, 31), (x - 7, 24)], main)
    poly(d, [(x - shoulders + 2, 19), (x + 4, 19), (x + 3, 23), (x - 4, 26),
             (x - shoulders + 2, 24)], light, None)
    line(d, [(x - 6, 28), (x + 6, 28)], "#4a3732", 2)
    if rear and job in ("Ranger", "Warrior"):
        line(d, [(x - 6, 19), (x + 6, 31)], "#bc9369", 2)
    else:
        rect(d, (x - 1, 27, x + 1, 29), GOLD, WOOD)
    for side_sign in (-1, 1):
        end = x + side_sign * (8 if side else 9) + (3 if attack and side_sign > 0 else 0)
        y = 25 + side_sign * step // 2 - (5 if cast else 0)
        poly(d, [(x + side_sign * (shoulders - 1), 19), (end + side_sign * 2, y - 1),
                 (end + 1, y + 3), (end - 2, y + 2)], dark)
        rect(d, (end - 2, y + 1, end + 1, y + 3), skin[1], INK)
    if name in ("Alden", "Cora", "Dain", "Kara"):
        plate = BONE if name == "Kara" else "#ad8d5d" if name == "Dain" else STEEL[1]
        for sx in (-1, 1):
            pad = x + sx * shoulders
            poly(d, [(pad - 3, 19), (pad - 2, 16), (pad + 2, 16),
                     (pad + 4, 20), (pad + 1, 22), (pad - 4, 22)], plate)
            line(d, [(pad - 2, 18), (pad + 1, 17)], BONE)

    poly(d, [(head - 5, 8), (head + 4, 8), (head + 6, 12), (head + 4, 17),
             (head + 1, 19), (head - 4, 16), (head - 6, 12)], hair if rear else skin[1])
    if not rear:
        rect(d, (head - 3, 11, head + 3, 13), skin[2])
        rect(d, (head + 1, 13, head + 2, 14), INK)
        if not side:
            rect(d, (head - 3, 13, head - 2, 14), INK)
        line(d, [(head - 1, 16), (head + 2, 16)], skin[0])
    headgear(d, name, head, rear, side, hair_dark, hair, hair_light)
    if name in ("Brynn", "Fen"):
        poly(d, [(x - 7, 16), (x + 5, 16), (x + 6, 19), (x + 11, 23),
                 (x + 8, 24), (x + 3, 19), (x - 5, 21)], "#9a3b4a")
        line(d, [(x - 5, 17), (x + 3, 17)], "#d16b68")
    if name == "Alden" and not rear:
        line(d, [(head - 4, 15), (head - 2, 18), (head + 2, 18)], hair_dark)
    if job == "Ranger":
        poly(d, [(x - 13, 21), (x - 8, 22), (x - 6, 36), (x - 9, 37)], WOOD)
        line(d, [(x - 12, 22), (x - 14, 15)], BONE)
        line(d, [(x - 9, 22), (x - 10, 16)], "#b78762")
    if equipment_visible:
        gear(d, name, job, x, 24 - (4 if cast else 0), attack or cast, rear, side)
    if cast:
        tint = "#9fd7ea" if job == "Mage" else "#f3dda0"
        for sx, sy in [(9, 12), (39, 13), (43, 19)]:
            line(d, [(sx - 2, sy), (sx + 2, sy)], tint)
            line(d, [(sx, sy - 2), (sx, sy + 2)], BONE)
    if pose == 5:
        line(d, [(5, 16), (8, 19), (6, 21)], "#ee9279")
    if pose == 6:
        image = flattened(image)
    return image.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if direction == 3 else image


def headgear(d, name, x, rear, side, dark, main, light):
    if name == "Iris":
        poly(d, [(x - 11, 11), (x - 5, 8), (x - 3, 4), (x - 6, 4), (x + 1, 1),
                 (x + 4, 3), (x + 7, 8), (x + 11, 10), (x + 8, 12), (x - 8, 12)], main)
        line(d, [(x - 6, 8), (x + 6, 8)], GOLD)
        line(d, [(x - 2, 4), (x + 1, 3), (x + 4, 5)], light)
    elif name in ("Edra", "Fen", "Garr", "Jory", "Lys", "Kara"):
        peak = 2 if name == "Edra" else 5
        poly(d, [(x - 8, 15), (x - 7, 8), (x - 4, peak + 2), (x + 2, peak),
                 (x + 7, 7), (x + 8, 13), (x + 6, 18), (x + 4, 16),
                 (x + 4, 10), (x, 8), (x - 4, 10), (x - 4, 16), (x - 5, 19)], main)
        line(d, [(x - 6, 11), (x - 4, peak + 3), (x + 2, peak + 2), (x + 5, 7)], light)
        if rear:
            poly(d, [(x - 5, 9), (x + 4, 8), (x + 5, 15), (x + 1, 18), (x - 4, 16)], main, None)
        elif name in ("Jory", "Kara", "Lys"):
            line(d, [(x - 5, 10), (x, 8), (x + 5, 10)], GOLD)
        elif name == "Edra":
            line(d, [(x - 4, 16), (x + 4, 16)], dark, 2)
    elif name == "Dain":
        poly(d, [(x - 8, 13), (x - 7, 6), (x - 3, 3), (x + 3, 3), (x + 7, 6),
                 (x + 8, 14), (x + 4, 18), (x - 5, 18)], main)
        line(d, [(x - 6, 7), (x - 3, 5), (x + 3, 5), (x + 5, 7)], light)
        if not rear:
            rect(d, (x - 5 if not side else x - 1, 11, x + 5, 13), INK)
            line(d, [(x - 3, 16), (x + 3, 16)], GOLD)
    else:
        point = 2 if name == "Brynn" else 4
        tail = 20 if name == "Hana" else 15
        poly(d, [(x - 7, 9), (x - 4, 5), (x + 1, point), (x + 5, 4), (x + 7, 8),
                 (x + 6, tail), (x + 3, tail + 1), (x + 3, 9), (x - 1, 11), (x - 4, 10),
                 (x - 4, 15), (x - 7, tail)], main)
        line(d, [(x - 5, 8), (x - 1, 6), (x + 2, 5), (x + 4, 6)], light, 2)
        if rear:
            poly(d, [(x - 4, 9), (x + 4, 8), (x + 4, tail), (x - 4, tail)], dark, None)
        if name == "Cora":
            poly(d, [(x - 1, 4), (x - 4, 1), (x - 8, 2), (x - 5, 5)], "#637fa0")


def gear(d, name, job, x, y, swing, rear, side):
    hand = min(36, x + (10 if not rear else 8))
    if job in ("Warrior", "Guardian", "Assassin"):
        reach = 8 if job == "Assassin" else 19 if name == "Brynn" else 14
        tip = (min(hand + (10 if swing else 4), 46), max(y - (reach - 4 if swing else reach), 1))
        width = 2 if name == "Fen" else 4
        poly(d, [(hand - 1, y + 3), tip, (tip[0], tip[1] + 4), (hand + width, y + 4)], STEEL[1])
        line(d, [(hand, y + 2), (tip[0] - 1, tip[1] + 3)], STEEL[2])
        line(d, [(hand - 3, y + 3), (hand + 4, y + 5)], GOLD, 2)
        line(d, [(hand, y + 6), (hand - 1, y + 9)], WOOD, 2)
    if job == "Guardian":
        sx = x - (9 if not side else 6)
        if name == "Dain":
            orb(d, (sx - 8, y - 5, sx + 7, y + 10), "#967149")
            orb(d, (sx - 6, y - 3, sx + 5, y + 8), "#725539")
            orb(d, (sx - 2, y, sx + 2, y + 4), STEEL[1])
            line(d, [(sx - 6, y), (sx - 4, y - 3), (sx - 1, y - 4)], GOLD)
        else:
            poly(d, [(sx - 7, y - 6), (sx + 6, y - 6), (sx + 6, y + 8),
                     (sx, y + 12), (sx - 7, y + 8)], GOLD)
            poly(d, [(sx - 5, y - 4), (sx + 4, y - 4), (sx + 4, y + 7), (sx, y + 9),
                     (sx - 5, y + 7)], "#46668a")
            line(d, [(sx, y - 3), (sx, y + 7)], "#aac4cd")
            line(d, [(sx - 3, y + 1), (sx + 3, y + 1)], GOLD)
    elif job == "Ranger":
        length = 15 if name == "Hana" else 12
        shape = [(hand, y - length), (hand + 5, y - 7), (hand + 7, y),
                 (hand + 4, y + 8), (hand - 1, y + length)]
        line(d, shape, INK, 4)
        line(d, shape, "#ecc27a" if name == "Hana" else "#b9894b", 2)
        line(d, [(hand, y - length), (hand - (5 if swing else 0), y), (hand - 1, y + length)], BONE)
        if swing:
            line(d, [(hand - 5, y), (hand + 10, y - 1)], STEEL[2], 2)
    elif job in ("Mage", "Cleric"):
        top = max(6, y - 11)
        line(d, [(hand - 2, y + 16), (hand + 2, top)], INK, 4)
        line(d, [(hand - 2, y + 15), (hand + 2, top)], GOLD, 2)
        if name == "Iris":
            poly(d, [(hand + 2, top - 6), (hand + 7, top), (hand + 3, top + 4),
                     (hand - 2, top - 1)], "#62b5e7")
            line(d, [(hand + 2, top - 3), (hand + 3, top)], "#b3ebff", 2)
        elif name == "Lys":
            poly(d, [(hand + 2, top - 6), (hand + 7, top - 2), (hand + 5, top + 4),
                     (hand - 1, top + 4), (hand - 3, top - 2)], GOLD)
            orb(d, (hand, top - 2, hand + 4, top + 2), "#9bc8bf")
        else:
            orb(d, (hand - 2, top - 5, hand + 7, top + 4), GOLD)
            orb(d, (hand, top - 3, hand + 5, top + 2), "#f6b35e" if name == "Jory" else "#747253")
            rect(d, (hand + 1, top - 2, hand + 2, top - 1), BONE)


def emblems():
    atlas = Image.new("RGBA", (24 * 7, 24))
    for n in range(7):
        im = Image.new("RGBA", (24, 24))
        d = ImageDraw.Draw(im)
        if n == 0:
            for start, end in [((5, 18), (19, 4)), ((19, 18), (5, 4))]:
                line(d, [start, end], INK, 5)
                line(d, [start, end], STEEL[1], 3)
                line(d, [(start[0], start[1] - 1), (end[0], end[1] - 1)], BONE)
                line(d, [(start[0] - 2, start[1] - 3), (start[0] + 3, start[1] + 1)], GOLD, 2)
        elif n == 1:
            poly(d, [(4, 21), (4, 9), (7, 4), (12, 2), (17, 4), (20, 9), (20, 21)], "#896146")
            poly(d, [(7, 20), (7, 10), (10, 6), (14, 6), (17, 10), (17, 20)], "#443138")
            line(d, [(5, 12), (5, 9), (8, 5), (12, 3), (16, 5)], GOLD, 2)
            line(d, [(10, 9), (10, 19)], "#a77b52", 2)
            rect(d, (13, 13, 14, 14), BONE)
        elif n == 2:
            for x, y in [(4, 16), (9, 13), (14, 9)]:
                rect(d, (x, y, x + 3, 20), "#8ab783", INK)
            line(d, [(3, 14), (8, 11), (13, 8), (19, 3)], GOLD, 2)
            poly(d, [(14, 3), (20, 2), (22, 8), (19, 6), (17, 7)], GOLD)
        elif n == 3:
            poly(d, [(2, 7), (21, 7), (19, 11), (15, 12), (14, 16), (19, 18),
                     (19, 20), (6, 20), (6, 18), (9, 16), (8, 12), (4, 11)], "#82909a")
            line(d, [(3, 8), (20, 8)], BONE)
            line(d, [(7, 18), (18, 18)], GOLD)
        elif n == 4:
            for x, y in [(5, 10), (19, 10), (12, 6)]:
                orb(d, (x - 3, y - 3, x + 3, y + 3), GOLD)
                poly(d, [(x - 4, y + 4), (x + 3, y + 4), (x + 5, y + 9),
                         (x - 5, y + 9)], "#976d46")
            line(d, [(8, 15), (15, 15)], BONE)
        elif n == 5:
            poly(d, [(7, 3), (16, 3), (14, 8), (19, 13), (20, 18), (16, 21),
                     (7, 21), (4, 18), (5, 12), (10, 8)], "#896143")
            line(d, [(8, 8), (15, 8)], GOLD, 2)
            orb(d, (9, 12, 16, 19), GOLD)
            line(d, [(12, 13), (12, 17)], "#947044", 2)
        else:
            points = [(4, 12), (9, 17), (20, 6)]
            line(d, points, INK, 5)
            line(d, points, "#acd790", 3)
        atlas.alpha_composite(im, (24 * n, 0))
    atlas.save(ROOT / "guild_icons.png", optimize=True)


if __name__ == "__main__":
    from draw_animation_art import RECRUITS, save_actor_sheet

    save_actor_sheet("companions.png", list(CAST) + list(RECRUITS), True)
    emblems()
