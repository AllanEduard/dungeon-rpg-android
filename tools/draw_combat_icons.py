"""Draw the combat HUD glyphs and Frost Nova projectile with Pillow."""
from pathlib import Path

from PIL import Image, ImageDraw

CELL = 24
INK = "#211b23"
GOLD = "#edbd72"
PAPER = "#fff0ca"
ICE = "#a4e5ff"
BLUE = "#4877aa"
MINT = "#a5e5a1"
VIOLET = "#c7a6fa"
RED = "#f18777"

ICONS = [
    "attack", "dodge", "block", "whirlwind", "power_strike", "taunt",
    "iron_defense", "shadow_step", "fatal_strike", "piercing_arrow",
    "arrow_rain", "fireball", "frost_nova", "heal", "holy_sanctuary", "ice_crystal",
]


def stroke(draw, points, color, width=2):
    draw.line(points, fill=INK, width=width + 2, joint="curve")
    draw.line(points, fill=color, width=width, joint="curve")


def shape(draw, points, color):
    draw.polygon(points, fill=color, outline=INK)


def arrow(draw, origin, point, wings, color):
    stroke(draw, [origin, point], color)
    shape(draw, [point, wings[0], wings[1]], PAPER)


def snow(draw, color):
    for points in [
        [(12, 3), (12, 21)],
        [(4, 7), (20, 17)],
        [(4, 17), (20, 7)],
        [(9, 4), (12, 7), (15, 4)],
        [(9, 20), (12, 17), (15, 20)],
        [(5, 5), (6, 9), (3, 11)],
        [(21, 13), (18, 16), (19, 20)],
        [(3, 13), (6, 16), (5, 20)],
        [(19, 5), (18, 9), (21, 11)],
    ]:
        stroke(draw, points, color, 1)
    draw.rectangle((11, 11, 13, 13), fill=PAPER)


def icon(name):
    canvas = Image.new("RGBA", (CELL, CELL))
    draw = ImageDraw.Draw(canvas)
    if name in ["attack", "power_strike", "fatal_strike"]:
        tip = (21, 3) if name != "fatal_strike" else (20, 6)
        shape(draw, [(6, 15), (15, 5), tip, (20, 10), (9, 18)], PAPER if name == "attack" else RED if name == "fatal_strike" else GOLD)
        stroke(draw, [(5, 14), (11, 20)], GOLD)
        stroke(draw, [(7, 18), (3, 21)], "#a76d55", 2)
        if name == "power_strike":
            stroke(draw, [(10, 3), (7, 7), (10, 8), (5, 12)], PAPER, 1)
        elif name == "fatal_strike":
            stroke(draw, [(21, 12), (19, 17), (15, 20)], RED, 1)
    elif name == "dodge":
        draw.ellipse((15, 2, 20, 7), fill=PAPER, outline=INK)
        for points in [[(17, 8), (12, 13), (15, 16), (12, 21)], [(12, 13), (9, 17), (4, 19)], [(15, 9), (10, 7), (6, 11)], [(15, 11), (20, 13), (22, 10)]]:
            stroke(draw, points, GOLD)
        for x, y in [(3, 5), (2, 8), (4, 14)]:
            draw.line((x, y, x + 4, y), fill=PAPER)
    elif name in ["block", "iron_defense"]:
        shape(draw, [(3, 5), (12, 2), (21, 5), (20, 15), (16, 19), (12, 22), (6, 18), (4, 14)],
              BLUE if name == "iron_defense" else "#624c43")
        stroke(draw, [(5, 7), (12, 4), (19, 7)], ICE if name == "iron_defense" else PAPER, 1)
        stroke(draw, [(12, 7), (12, 17)], ICE if name == "iron_defense" else GOLD, 2)
        if name == "iron_defense":
            stroke(draw, [(7, 12), (17, 12)], ICE, 1)
    elif name == "whirlwind":
        for offset, width in [(0, 9), (4, 7), (8, 5)]:
            draw.arc((12 - width, 3 + offset, 12 + width, 11 + offset), 9, 325, fill=GOLD, width=2)
            draw.arc((12 - width + 1, 2 + offset, 12 + width - 1, 10 + offset), 20, 235, fill=PAPER)
        draw.point((12, 20), fill=GOLD)
    elif name == "taunt":
        shape(draw, [(4, 5), (8, 5), (16, 2), (18, 2), (18, 16), (16, 16), (8, 12), (4, 12)], GOLD)
        stroke(draw, [(8, 13), (10, 20), (13, 20)], "#ad644a")
        stroke(draw, [(21, 6), (23, 9), (21, 13)], RED, 1)
    elif name == "shadow_step":
        for left, color in [(2, "#754488"), (6, VIOLET), (10, PAPER)]:
            stroke(draw, [(left, 7), (left + 6, 12), (left, 17)], color, 2)
    elif name == "piercing_arrow":
        arrow(draw, (3, 20), (21, 3), [(14, 5), (19, 10)], MINT)
        for x, y in [(8, 16), (12, 12), (16, 8)]:
            draw.point((x + 2, y + 1), fill=MINT)
    elif name == "arrow_rain":
        for x, y in [(5, 2), (11, 5), (17, 1)]:
            arrow(draw, (x + 1, y), (x - 1, y + 13), [(x - 4, y + 8), (x + 2, y + 9)], GOLD)
        draw.arc((4, 16, 21, 22), 0, 190, fill=PAPER, width=2)
    elif name == "fireball":
        shape(draw, [(2, 19), (6, 11), (4, 6), (11, 9), (14, 2), (16, 7), (21, 8), (22, 14), (17, 20), (9, 21)], "#df5a43")
        shape(draw, [(7, 17), (12, 9), (14, 12), (18, 8), (21, 12), (18, 17), (11, 20)], GOLD)
        draw.rectangle((14, 14, 17, 16), fill=PAPER)
    elif name == "frost_nova":
        snow(draw, ICE)
    elif name == "ice_crystal":
        shape(draw, [(1, 11), (7, 6), (14, 4), (23, 11), (14, 18), (7, 16)], BLUE)
        shape(draw, [(3, 11), (12, 6), (21, 11), (12, 15)], ICE)
        draw.line((6, 11, 19, 11), fill=PAPER, width=2)
    elif name == "heal":
        shape(draw, [(3, 10), (7, 6), (12, 9), (17, 6), (21, 10), (20, 14), (12, 21), (4, 14)], "#5c986d")
        stroke(draw, [(12, 9), (12, 17)], MINT)
        stroke(draw, [(8, 13), (16, 13)], MINT)
    elif name == "holy_sanctuary":
        draw.arc((2, 3, 21, 23), 180, 360, fill=GOLD, width=2)
        stroke(draw, [(2, 13), (2, 19), (21, 19), (21, 13)], GOLD)
        stroke(draw, [(12, 5), (12, 16)], PAPER)
        stroke(draw, [(8, 9), (16, 9)], PAPER)
    return canvas


if __name__ == "__main__":
    atlas = Image.new("RGBA", (CELL * len(ICONS), CELL))
    for index, name in enumerate(ICONS):
        atlas.alpha_composite(icon(name), (index * CELL, 0))
    atlas.save(Path(__file__).resolve().parents[1] / "assets/combat_icons.png")
