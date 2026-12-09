"""Draw the FQA Riverglades chart from hand-plotted, normalized waypoints."""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


WIDTH, HEIGHT = 2048, 1365
LAND = "#e0d6aa"
WATER = "#a3c6c2"
WATER_EDGE = "#496e69"
ROAD_EDGE = "#776044"
ROAD = "#fff1bd"

# Locations are expressed in the same 0–100 axes as the game's quest coordinates.
COAST = [
    (70, -5), (72, 4), (74, 11), (77, 12), (79, 17), (81, 19), (83, 24),
    (88, 30), (90, 37), (88, 45), (84, 49), (83, 52), (80, 52), (79, 57),
    (77, 63), (75, 67), (75, 71), (72, 74), (70, 80), (67, 83), (65, 89), (58, 97),
    (53, 105),
]
RIVER = [
    (56, -4), (57, 8), (57, 15), (59, 20), (56, 27), (58, 30), (56, 34),
    (54, 41), (52, 48), (48, 51), (45, 54), (40, 54), (41, 58), (46, 61),
    (48, 65), (47, 70), (43, 74), (43, 78), (47, 80), (52, 78), (54, 75),
    (53, 72), (57, 72), (59, 69), (63, 66), (66, 66), (69, 63), (71, 59),
    (77, 56), (81, 55),
]
ROADS = [
    [(-3, 73), (15, 66), (23, 58), (28, 54), (36, 52), (40, 54), (44, 58),
     (48, 59), (51, 57), (54, 53), (55, 49), (58, 46), (62, 42), (66, 43),
     (69, 48), (74, 49), (78, 56)],
    [(29, 55), (27, 62), (25, 68), (25, 75), (23, 80)],
    [(55, 48), (59, 41), (63, 35), (70, 31), (75, 32), (80, 35), (85, 39)],
    [(64, 34), (65, 28), (63, 23), (65, 17), (66, 13)],
    [(53, 54), (54, 59), (53, 64), (55, 70), (56, 74), (56, 79), (61, 82),
     (66, 81), (69, 77), (72, 73)],
]
ISLANDS = [
    [(76, 69), (77, 66), (79, 68), (78, 72)],
    [(73, 76), (75, 74), (77, 78), (75, 81), (72, 80)],
    [(74, 79), (76, 77), (79, 79), (78, 82), (75, 83)],
    [(77, 18), (76, 15), (78, 15), (79, 18)],
]


def pixel(point):
    x, y = point
    return x * WIDTH / 100, y * HEIGHT / 100


def curve(points):
    """Interpolate through the survey points, preserving the endpoints."""
    result = []
    padded = [points[0], *points, points[-1]]
    for a, b, c, d in zip(padded, padded[1:], padded[2:], padded[3:]):
        for step in range(12):
            t = step / 12
            result.append(tuple(
                b_i + 0.5 * ((c_i - a_i) * t
                             + (2*a_i - 5*b_i + 4*c_i - d_i) * t*t
                             + (-a_i + 3*b_i - 3*c_i + d_i) * t*t*t)
                for a_i, b_i, c_i, d_i in zip(a, b, c, d)
            ))
    return [*result, points[-1]]


def line(draw, points, color, width=3):
    draw.line([pixel(p) for p in points], fill=color, width=width, joint="curve")


def polygon(draw, points, color, outline=None, width=1):
    draw.polygon([pixel(p) for p in points], fill=color, outline=outline, width=width)


def build():
    rng = random.Random(2548)
    map_image = Image.new("RGB", (WIDTH, HEIGHT), WATER)
    draw = ImageDraw.Draw(map_image)
    shore = curve(COAST)
    for offset, color in [(3.1, "#b4d2cc"), (1.35, "#87aca5")]:
        line(draw, [(x + offset, y) for x, y in shore], color, 3)
    land_mask = Image.new("L", map_image.size)
    polygon(ImageDraw.Draw(land_mask), [(-5, -5), *shore, (-5, 105)], 255)
    land = Image.new("RGB", map_image.size, LAND)
    accents = ImageDraw.Draw(land)
    accents.ellipse((680, -155, 1680, 1000), fill="#aebd92")
    accents.ellipse((800, 620, 1610, 1320), fill="#bac598")
    accents.ellipse((-380, -430, 1120, 940), fill="#c6b898")
    land = land.filter(ImageFilter.GaussianBlur(radius=105))
    map_image.paste(land, mask=land_mask)
    draw = ImageDraw.Draw(map_image)
    for axis in range(10, 100, 10):
        line(draw, [(axis, 0), (axis, 100)], "#c6c29f", 1)
        line(draw, [(0, axis), (100, axis)], "#c6c29f", 1)
    for outline in ISLANDS:
        shape = curve([*outline, outline[0]])
        polygon(draw, shape, "#d2ceaa", WATER_EDGE, 3)
    line(draw, shore, WATER_EDGE, 4)

    # Decorative relief belongs to the chart style. It is not survey elevation.
    for cx, cy, rx, ry in [(22, 24, 22, 14), (26, 44, 15, 9), (34, 15, 17, 7),
                            (8, 56, 13, 9), (33, 75, 10, 10), (13, 88, 14, 8),
                            (66, 21, 12, 8), (72, 41, 9, 6), (64, 90, 9, 6)]:
        for _ in range(20):
            angle, distance = rng.uniform(0, math.tau), math.sqrt(rng.random())
            x = cx + math.cos(angle) * rx * distance
            y = cy + math.sin(angle) * ry * distance
            size = rng.uniform(.8, 2.0)
            if not (1 < x < 97 and 1 < y < 97 and land_mask.getpixel(tuple(map(int, pixel((x, y)))))):
                continue
            line(draw, [(x-size, y+.7*size), (x, y-size), (x+.8*size, y+.65*size)], "#a49472", 2)
            line(draw, [(x, y-size), (x+.2*size, y+.12*size), (x+.55*size, y+.65*size)], "#b1a181", 2)

    for _ in range(310):
        x, y = rng.uniform(28, 77), rng.uniform(20, 92)
        if not land_mask.getpixel(tuple(map(int, pixel((x, y))))):
            continue
        line(draw, [(x-.15, y+.22), (x, y-.19), (x+.15, y+.22)], "#8c9d79", 2)

    river = curve(RIVER)
    line(draw, river, "#5d8780", 27)
    line(draw, river, "#a2c6bd", 21)
    line(draw, river, "#bed8cb", 3)
    for x, y, rx, ry in [(36, 73, 4.4, 2.5), (67, 16, 1.05, 2.2), (69, 67, 1.3, .9)]:
        draw.ellipse([pixel((x-rx, y-ry)), pixel((x+rx, y+ry))], fill=WATER, outline=WATER_EDGE, width=4)
    for path in ROADS:
        route = curve(path)
        line(draw, route, ROAD_EDGE, 10)
        line(draw, route, ROAD, 6)

    draw.rectangle((4, 4, WIDTH-5, HEIGHT-5), outline="#766849", width=4)
    draw.rectangle((12, 12, WIDTH-13, HEIGHT-13), outline="#d1c59f", width=2)
    result = Image.new("RGB", (2048, 2048), WATER)
    result.paste(map_image)
    result.save(Path(__file__).resolve().parents[1] / "RivergladesChart.png", optimize=True)


if __name__ == "__main__":
    build()
