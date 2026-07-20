#!/usr/bin/env python3
"""Setzt echte iPhone-Screenshots aus Originale/ in die App-Store-Rahmen.

Aufruf:  python3 frame_real.py   (braucht Pillow: pip install Pillow)
Liest    Originale/01.png ... 05.png  (PNG oder JPG)
Schreibt 01-zoom.png ... 05-teilen.png im selben Ordner.
"""
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 1320, 2868
HERE = os.path.dirname(os.path.abspath(__file__))
ORIG = os.path.join(HERE, "Originale")
ORANGE = (255, 107, 54)
BROWN = (61, 31, 0)

FONT_CANDIDATES_BOLD = [
    "/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf",      # Linux/Claude
    "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf",     # macOS
    "/System/Library/Fonts/Helvetica.ttc",
]
FONT_CANDIDATES_MED = [
    "/usr/share/fonts/truetype/google-fonts/Poppins-Medium.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]


def font(candidates, size):
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


F_BOLD = lambda s: font(FONT_CANDIDATES_BOLD, s)
F_MED = lambda s: font(FONT_CANDIDATES_MED, s)

SLIDES = [
    ("01", "01-zoom.png", "Maximaler Zoom.", "Minimale Ahnung.",
     "Beim Start zoomt die Kamera automatisch rein."),
    ("02", "02-filter.png", "Boomer-Filter.", "Elf Klassiker.",
     "Finger drauf? Natürlich. Absichtlich."),
    ("03", "03-spruch.png", "Kalendersprüche.", "Echte Weisheit.",
     "Ein Tipp – neuer Spruch. Verschieben, drehen, Schrift wählen."),
    ("04", "04-stufen.png", "Drei Zoomstufen.", "5× · 10× · MAX.",
     "Tipp aufs Badge – bis zu 25-fach verpixelt."),
    ("05", "05-teilen.png", "Direkt teilen.", "Im Status-Format.",
     "9:16 mit Balken – die Familiengruppe freut sich."),
]


def background():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(
            int(BROWN[i] + (ORANGE[i] - BROWN[i]) * t) for i in range(3)))
    return img


def center_text(d, y, text, size, maker, fill=(255, 255, 255)):
    while size > 30:
        f = maker(size)
        box = d.textbbox((0, 0), text, font=f)
        if box[2] - box[0] <= W - 90:
            break
        size -= 4
    box = d.textbbox((0, 0), text, font=f)
    d.text(((W - (box[2] - box[0])) / 2, y), text, font=f, fill=fill)
    return box[3] - box[1]


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0], size[1]], radius, fill=255)
    return m


def cover_crop(img, target):
    """Aspect-fill: skaliert + schneidet mittig auf Zielgrösse zu."""
    tw, th = target
    scale = max(tw / img.width, th / img.height)
    img = img.resize((round(img.width * scale), round(img.height * scale)),
                     Image.LANCZOS)
    x = (img.width - tw) // 2
    y = (img.height - th) // 2
    return img.crop((x, y, x + tw, y + th))


def find_original(num):
    for ext in ("png", "PNG", "jpg", "jpeg", "JPG", "JPEG"):
        p = os.path.join(ORIG, f"{num}.{ext}")
        if os.path.exists(p):
            return p
    return None


def make(num, filename, h1, h2, sub):
    path = find_original(num)
    if not path:
        print(f"--  {num}: kein Original gefunden, übersprungen")
        return
    screen = cover_crop(Image.open(path).convert("RGB"), (1010, 2120))

    img = background()
    d = ImageDraw.Draw(img, "RGBA")
    y = 150
    y += center_text(d, y, h1, 108, F_BOLD) + 26
    y += center_text(d, y, h2, 108, F_BOLD) + 40
    center_text(d, y, sub, 52, F_MED, fill=(255, 255, 255, 225))

    pw, ph = 1010, 2120
    px, py = (W - pw) // 2, 580
    # Schatten
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        [px - 8, py + 24, px + pw + 8, py + ph + 40], 130, fill=(0, 0, 0, 110))
    img = Image.alpha_composite(
        img.convert("RGBA"), sh.filter(ImageFilter.GaussianBlur(22))).convert("RGB")
    d = ImageDraw.Draw(img)
    # Gehäuse + Screen + Notch
    d.rounded_rectangle([px - 16, py - 16, px + pw + 16, py + ph + 16],
                        140, fill=(20, 16, 14))
    img.paste(screen, (px, py), rounded_mask((pw, ph), 118))
    d.rounded_rectangle([px + pw / 2 - 130, py + 24, px + pw / 2 + 130, py + 78],
                        28, fill=(10, 8, 7))

    img.save(os.path.join(HERE, filename), "PNG")
    print(f"ok  {filename}")


if __name__ == "__main__":
    for slide in SLIDES:
        make(*slide)
