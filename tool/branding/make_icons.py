"""Draws the launcher icons and the 512px Play icon from the bundled font.
Run from the project root: python3 tool/branding/make_icons.py"""
from PIL import Image, ImageDraw, ImageFont
import os

YELLOW = (255, 214, 64)
GREEN = (32, 112, 82)
CREAM = (255, 247, 224)
RED = (230, 57, 70)
FONT = 'assets/fonts/BalooThambi2Tamil-800.ttf'


def art(size, background=True, inset=0.0):
    """Big cream அ on green, a small flower at the corner."""
    S = size * 4
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if background:
        d.rectangle([0, 0, S, S], fill=GREEN)
    pad = int(S * inset)
    box = S - 2 * pad
    font = ImageFont.truetype(FONT, int(box * 0.60))
    l, t, r, b = d.textbbox((0, 0), 'அ', font=font)
    x = pad + (box - (r - l)) / 2 - l
    y = pad + (box - (b - t)) / 2 - t + box * 0.05
    d.text((x, y), 'அ', font=font, fill=CREAM)
    # flower
    cx, cy, pr = pad + box * 0.84, pad + box * 0.16, box * 0.06
    for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        d.ellipse([cx + dx * pr - pr, cy + dy * pr - pr, cx + dx * pr + pr, cy + dy * pr + pr], fill=RED)
    d.ellipse([cx - pr * 0.8, cy - pr * 0.8, cx + pr * 0.8, cy + pr * 0.8], fill=YELLOW)
    return im.resize((size, size), Image.LANCZOS)


def rounded(im, radius_frac=0.22):
    S = im.width
    mask = Image.new('L', (S * 4, S * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S * 4, S * 4], radius=int(S * 4 * radius_frac), fill=255)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask.resize((S, S), Image.LANCZOS))
    return out


res = 'android/app/src/main/res'
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
for name, px in legacy.items():
    os.makedirs(f'{res}/mipmap-{name}', exist_ok=True)
    rounded(art(px)).save(f'{res}/mipmap-{name}/ic_launcher.png')
    # Adaptive foreground: 108dp canvas, art kept inside the 66dp safe zone.
    fg = art(int(px * 108 / 48), background=False, inset=0.12)
    fg.save(f'{res}/mipmap-{name}/ic_launcher_foreground.png')

os.makedirs(f'{res}/mipmap-anydpi-v26', exist_ok=True)
with open(f'{res}/mipmap-anydpi-v26/ic_launcher.xml', 'w') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
with open(f'{res}/values/ic_launcher_background.xml', 'w') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#207052</color>
</resources>
''')
os.makedirs('store', exist_ok=True)
art(512).convert('RGB').save('store/play_icon_512.png')
print('icons written')
