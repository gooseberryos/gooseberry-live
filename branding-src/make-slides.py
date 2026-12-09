#!/usr/bin/env python3
"""Installer slideshow of Gooseberry OS (Calamares, shown while it installs).

  make-slides.py

Draws five 1200x800 slides from real screenshots of the desktop
(branding-src/shots, taken in the test VM by gooseberry-tests/site-shots.sh)
into config/includes.chroot/etc/calamares/branding/gooseberry/slide-N.png.
show.qml shows them one after another. Needs python3-pil and the
Cantarell font; the wallpaper and logo come from ../gooseberry-desktop.
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LIVE = os.path.dirname(HERE)
SHOTS = os.path.join(HERE, 'shots')
DESKTOP = os.path.join(os.path.dirname(LIVE), 'gooseberry-desktop')
WALL = os.path.join(DESKTOP, 'theme', 'usr', 'share', 'backgrounds', 'gooseberry', 'gooseberry-dark.jpg')
LOGO = os.path.join(DESKTOP, 'boot', 'usr', 'share', 'grub', 'themes', 'gooseberry', 'logo.png')
OUT = os.path.join(LIVE, 'config', 'includes.chroot', 'etc', 'calamares', 'branding', 'gooseberry')
FONT = '/usr/share/fonts/opentype/cantarell/Cantarell-VF.otf'

W, H = 1200, 800
BG = '#0f1316'
INK = '#f4f6f7'
DIM = '#aab4ba'
GREEN = '#55a845'


def font(size, weight=400):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except (OSError, AttributeError):
        pass
    return f


def backdrop():
    """The dark wallpaper, blurred and dimmed: the same mood as the desktop."""
    wall = Image.open(WALL).convert('RGB')
    ww, wh = wall.size
    scale = max(W / ww, H / wh)
    wall = wall.resize((int(ww * scale) + 1, int(wh * scale) + 1), Image.LANCZOS)
    wall = wall.crop((0, 0, W, H)).filter(ImageFilter.GaussianBlur(18))
    return Image.blend(wall, Image.new('RGB', (W, H), BG), 0.55)


def centred(d, y, text, f, fill):
    tw = d.textlength(text, font=f)
    d.text(((W - tw) / 2, y), text, font=f, fill=fill)


def heading(img, title, sub):
    d = ImageDraw.Draw(img)
    centred(d, 52, title, font(46, 700), INK)
    centred(d, 116, sub, font(22), DIM)


def shadowed(img, shot, box):
    """Paste a screenshot (square corners) with a soft shadow under it."""
    x, y, w, h = box
    shot = shot.resize((w, h), Image.LANCZOS)
    sh = Image.new('L', (W, H), 0)
    ImageDraw.Draw(sh).rectangle((x + 6, y + 14, x + w + 6, y + h + 14), fill=150)
    sh = sh.filter(ImageFilter.GaussianBlur(22))
    img.paste(Image.new('RGB', (W, H), '#000000'), (0, 0), sh)
    img.paste(shot, (x, y))
    ImageDraw.Draw(img).rectangle((x, y, x + w - 1, y + h - 1), outline='#2a3236')


def shot(name):
    return Image.open(os.path.join(SHOTS, name + '.jpg')).convert('RGB')


def chips(img, y, items):
    """Key hints: a dark pill with the keys in green, then the action."""
    d = ImageDraw.Draw(img)
    fk, ft = font(20, 700), font(20)
    widths = [d.textlength(k, font=fk) + d.textlength(t, font=ft) + 64 for k, t in items]
    x = (W - sum(widths) - 24 * (len(items) - 1)) / 2
    for (k, t), w in zip(items, widths):
        d.rounded_rectangle((x, y, x + w, y + 48), radius=24, fill='#1b2226', outline='#2f393e')
        d.text((x + 22, y + 11), k, font=fk, fill=GREEN)
        d.text((x + 22 + d.textlength(k, font=fk) + 20, y + 11), t, font=ft, fill=INK)
        x += w + 24


def slide_welcome():
    img = backdrop()
    logo = Image.open(LOGO).convert('RGBA').resize((150, 150), Image.LANCZOS)
    img.paste(logo, ((W - 150) // 2, 190), logo)
    d = ImageDraw.Draw(img)
    centred(d, 372, 'Welcome to Gooseberry OS', font(52, 700), INK)
    centred(d, 446, 'A light, modern desktop on a stable Debian 13 base.', font(24), DIM)
    centred(d, 520, 'Sit back: this takes a few minutes.', font(20), '#7f8c93')
    return img


def slide_look():
    img = backdrop()
    heading(img, 'Your look, your colour',
            'Light, mixed or dark, and one of eight accent colours. Change it any time.')
    light = shot('desktop-light').resize((900, 506), Image.LANCZOS)
    dark = shot('desktop-dark').resize((900, 506), Image.LANCZOS)
    # one desktop picture, light on the left and dark on the right of a slant
    mask = Image.new('L', (900, 506), 0)
    ImageDraw.Draw(mask).polygon([(520, 0), (900, 0), (900, 506), (380, 506)], fill=255)
    both = light.copy()
    both.paste(dark, (0, 0), mask)
    ImageDraw.Draw(both).line([(520, 0), (380, 506)], fill=GREEN, width=3)
    shadowed(img, both, (150, 200, 900, 506))
    return img


def slide_features():
    img = backdrop()
    heading(img, 'Add what you need',
            'Gooseberry starts small. Firefox, office, printing and codecs are one switch away.')
    s = shot('features').crop((380, 215, 1590, 895))
    shadowed(img, s, (180, 196, 840, 472))
    return img


def slide_moves():
    img = backdrop()
    heading(img, 'Fast to get around',
            'An overview of your windows and an app grid you can type into, GNOME style.')
    shadowed(img, shot('apps'), (240, 186, 720, 450))
    chips(img, 676, [('Super', 'Overview'), ('Super+A', 'All apps'), ('3 fingers', 'Switch desktops')])
    return img


def slide_safe():
    img = backdrop()
    heading(img, 'Safe and private',
            'Built on Debian: security updates for years, and no telemetry.')
    d = ImageDraw.Draw(img)
    items = [
        ('Security updates from Debian', 'Gooseberry tells you when updates are ready.'),
        ('No tracking, no ads', 'No account needed and no usage data collected. Your files stay yours.'),
        ('Your password guards changes', 'Installing software and settings for the whole computer ask first.'),
    ]
    y = 236
    for title, text in items:
        d.rounded_rectangle((210, y, 990, y + 118), radius=18, fill='#161d21', outline='#263035')
        d.ellipse((246, y + 37, 290, y + 81), fill=GREEN)
        # a check mark in the green dot
        d.line([(257, y + 60), (266, y + 69), (281, y + 50)], fill='#ffffff', width=5, joint='curve')
        d.text((322, y + 26), title, font=font(26, 700), fill=INK)
        d.text((322, y + 66), text, font=font(19), fill=DIM)
        y += 146
    return img


def main():
    slides = [slide_welcome, slide_look, slide_features, slide_moves, slide_safe]
    for i, make in enumerate(slides, 1):
        make().save(os.path.join(OUT, 'slide-%d.png' % i), optimize=True)
    print('%d slides written to %s' % (len(slides), OUT))


main()
