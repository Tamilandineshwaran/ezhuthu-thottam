"""Builds assets/fonts/KidEmoji.ttf: Noto Color Emoji (OFL 1.1), cut down to
the emoji the app shows, so every phone draws them the same, even old Android
versions that lack newer emoji.

Source: the "emoji" file of the @fontsource/noto-color-emoji npm package.
Run: python3 -I tool/branding/make_emoji_font.py <noto-color-emoji-emoji-400-normal.woff>
"""
import glob
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

src = sys.argv[1]
text = set()
for path in glob.glob('lib/**/*.dart', recursive=True):
    for ch in open(path, encoding='utf-8').read():
        o = ord(ch)
        if o >= 0x2190 and not 0x0B80 <= o <= 0x0BFF and ch not in '’“”—–…':
            text.add(ch)
text.add('️')

font = TTFont(src)
options = subset.Options()
options.drop_tables += ['SVG ']
options.layout_features = ['*']
options.name_IDs = ['*']
options.notdef_outline = True
sub = subset.Subsetter(options)
sub.populate(unicodes=[ord(c) for c in text])
sub.subset(font)
font.flavor = None
font.save('assets/fonts/KidEmoji.ttf')
missing = [c for c in text if ord(c) not in font.getBestCmap() and c != '️']
print('emoji:', len(text), 'missing:', ''.join(missing))
