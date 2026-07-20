#!/usr/bin/env python3
"""Ersetzt NUR den Überschriften-Text oben auf einem fertigen Store-Bild.

Zeichnet den orange-braunen Farbverlauf im Kopfbereich exakt neu (gleiche
Formel/Konstanten wie frame_real.py) und darüber die neuen Textzeilen –
Handy und Screenshot darunter bleiben unangetastet. Dieselben Fonts/Layout-
Konstanten wie frame_real.py, damit unveränderte Zeilen pixelgleich bleiben.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

ORANGE = (255, 107, 54)
BROWN = (61, 31, 0)

_HERE = "/Users/stefanlandolt/Documents/Boomer Zoomer/App Store/fonts"
FONT_BOLD = [
    f"{_HERE}/Poppins-Bold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]
FONT_MED = [
    f"{_HERE}/Poppins-Medium.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]

# Bis zu dieser Y-Zeile wird der Kopfbereich neu gemalt (klar oberhalb des
# Handys, das bei py=580 / Gehäuseoberkante ~564 beginnt).
HEADER_BOTTOM = 545


def font(cands, size):
    for p in cands:
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            continue
    return ImageFont.load_default()


def center_text(d, y, text, size, cands, W, fill=(255, 255, 255)):
    while size > 30:
        f = font(cands, size)
        box = d.textbbox((0, 0), text, font=f)
        if box[2] - box[0] <= W - 90:
            break
        size -= 4
    box = d.textbbox((0, 0), text, font=f)
    d.text(((W - (box[2] - box[0])) / 2, y), text, font=f, fill=fill)
    return box[3] - box[1]


def retext(path, h1, h2, sub, out=None):
    img = Image.open(path).convert("RGB")
    W, H = img.size
    # Kopf-Farbverlauf exakt neu zeichnen (nur Zeilen 0..HEADER_BOTTOM).
    d = ImageDraw.Draw(img)
    for y in range(0, HEADER_BOTTOM):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(
            int(BROWN[i] + (ORANGE[i] - BROWN[i]) * t) for i in range(3)))
    # Text darüber (gleiches Layout wie frame_real.py).
    d = ImageDraw.Draw(img, "RGBA")
    y = 150
    y += center_text(d, y, h1, 108, FONT_BOLD, W) + 26
    y += center_text(d, y, h2, 108, FONT_BOLD, W) + 40
    center_text(d, y, sub, 52, FONT_MED, W, fill=(255, 255, 255, 225))
    img.save(out or path, "PNG")
    print(f"ok  {out or path}")


if __name__ == "__main__":
    # args: path "h1" "h2" "sub" [out]
    retext(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4],
           sys.argv[5] if len(sys.argv) > 5 else None)
