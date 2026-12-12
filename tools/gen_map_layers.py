#!/usr/bin/env python3
"""Generates data/images/automap/maplayers.png, the floors drawn by the TibiaMapLayersSlider component.

The official client has no picture for them: TibiaMapLayersSlider.qml (client.exe 15.40) draws each floor on a Canvas
from the shape and the colours below. The sheet has one column for each of the 16 floors (14x8) and one row for each
state: normal, selected, disabled. Run again only if a new version of the client changes the QML.
"""
import colorsys
import os

from PIL import Image

# b = border, f = fill, h = highlight, s = shadow
SHAPE = [
    "      bb      ",
    "    bbffbb    ",
    "  bbffffffbb  ",
    "bbhhffffffffbb",
    "  bbhhffffbb  ",
    "    bbhhbb    ",
    "    ssbbss    ",
    "     ssss     ",
]
GROUPS = [(7, "#2E4955", "#64A8C3"), (1, "#303B20", "#708C44"), (8, "#3B2820", "#8C5944")]
DISABLED_BORDER, DISABLED_FILL, DISABLED_ALPHA = "#414141", "#939393", 0xAA / 255
LAYERS = 16


def color(text):
    return tuple(int(text[i:i + 2], 16) / 255 for i in (1, 3, 5))


def darker(rgb, factor):  # Qt.darker
    h, s, v = colorsys.rgb_to_hsv(*rgb)
    return colorsys.hsv_to_rgb(h, s, v / factor)


def lighter(rgb, factor):  # Qt.lighter: what passes the full value comes off the saturation
    h, s, v = colorsys.rgb_to_hsv(*rgb)
    v *= factor
    if v > 1:
        s, v = max(0, s - (v - 1)), 1
    return colorsys.hsv_to_rgb(h, s, v)


def palette(index):
    first = 0
    for count, border, fill in GROUPS:
        if index < first + count:
            factor = 1 + (index - first) * 0.1
            return darker(color(border), factor), darker(color(fill), factor)
        first += count


def layer(index, state):
    border, fill = palette(index)
    alpha = 1
    if state == "disabled":
        factor = 1 + index * 0.1
        border, fill = darker(color(DISABLED_BORDER), factor), darker(color(DISABLED_FILL), factor)
        alpha = DISABLED_ALPHA
    selected = state == "selected"
    channels = {
        "b": (*lighter(border, 2.5 if selected else 1), alpha),
        "f": (*lighter(fill, 2 if selected else 1), alpha),
        "h": (*lighter(fill, 3 if selected else 1.5), alpha),
    }
    if index != LAYERS - 1:  # the last floor has no shadow
        channels["s"] = (*border, alpha * 0.5)
    image = Image.new("RGBA", (len(SHAPE[0]), len(SHAPE)))
    for y, row in enumerate(SHAPE):
        for x, char in enumerate(row):
            if char in channels:
                image.putpixel((x, y), tuple(round(c * 255) for c in channels[char]))
    return image


def main():
    sheet = Image.new("RGBA", (14 * LAYERS, 8 * 3))
    for row, state in enumerate(("normal", "selected", "disabled")):
        for index in range(LAYERS):
            sheet.paste(layer(index, state), (14 * index, 8 * row))
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    sheet.save(os.path.join(root, "data", "images", "automap", "maplayers.png"))


if __name__ == "__main__":
    main()
