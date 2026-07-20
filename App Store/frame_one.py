#!/usr/bin/env python3
"""Rahmt EINEN Screenshot in das bestehende Store-Layout (1284×2778).

Reproduziert die Geometrie von frame_real.py make() exakt mit den Konstanten,
mit denen die vorhandenen Slides (01/03/05) erzeugt wurden, damit das neue
Bild sich nahtlos einreiht. Fonts: Poppins (wie die anderen Slides).

Aufruf: frame_one.py <screenshot> <h1> <h2> <sub> <out>
"""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 1284, 2778
ORANGE = (255, 107, 54)
BROWN = (61, 31, 0)

_F = "/Users/stefanlandolt/Documents/Boomer Zoomer/App Store/fonts"
FONT_BOLD = [f"{_F}/Poppins-Bold.ttf",
             "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"]
FONT_MED = [f"{_F}/Poppins-Medium.ttf", "/System/Library/Fonts/Helvetica.ttc"]


def font(cands, size):
    for p in cands:
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            continue
    return ImageFont.load_default()


def center_text(d, y, text, size, cands, fill=(255, 255, 255)):
    while size > 30:
        f = font(cands, size)
        box = d.textbbox((0, 0), text, font=f)
        if box[2] - box[0] <= W - 90:
            break
        size -= 4
    box = d.textbbox((0, 0), text, font=f)
    d.text(((W - (box[2] - box[0])) / 2, y), text, font=f, fill=fill)
    return box[3] - box[1]


def background():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(
            int(BROWN[i] + (ORANGE[i] - BROWN[i]) * t) for i in range(3)))
    return img


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0], size[1]], radius, fill=255)
    return m


def cover_crop(img, target):
    tw, th = target
    scale = max(tw / img.width, th / img.height)
    img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    x = (img.width - tw) // 2
    y = (img.height - th) // 2
    return img.crop((x, y, x + tw, y + th))


def make(screenshot, h1, h2, sub, out):
    screen = cover_crop(Image.open(screenshot).convert("RGB"), (1010, 2120))

    img = background()
    d = ImageDraw.Draw(img, "RGBA")
    y = 150
    y += center_text(d, y, h1, 108, FONT_BOLD) + 26
    y += center_text(d, y, h2, 108, FONT_BOLD) + 40
    center_text(d, y, sub, 52, FONT_MED, fill=(255, 255, 255, 225))

    pw, ph = 1010, 2120
    px, py = (W - pw) // 2, 580
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        [px - 8, py + 24, px + pw + 8, py + ph + 40], 130, fill=(0, 0, 0, 110))
    img = Image.alpha_composite(
        img.convert("RGBA"), sh.filter(ImageFilter.GaussianBlur(22))).convert("RGB")
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([px - 16, py - 16, px + pw + 16, py + ph + 16], 140, fill=(20, 16, 14))
    img.paste(screen, (px, py), rounded_mask((pw, ph), 118))
    d.rounded_rectangle([px + pw / 2 - 130, py + 24, px + pw / 2 + 130, py + 78], 28, fill=(10, 8, 7))

    img.save(out, "PNG")
    print("ok ", out)


if __name__ == "__main__":
    make(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5])
