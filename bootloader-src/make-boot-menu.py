#!/usr/bin/env python3
"""Boot menu artwork of the Gooseberry OS ISO.

  make-boot-menu.py VERSION

Writes, under config/bootloaders/:
  syslinux_common/splash.png   640x480 background of the BIOS menu
                               (syslinux vesamenu): wallpaper, logo,
                               "Gooseberry OS VERSION"
  grub-pc/live-theme/          the UEFI menu: the GRUB theme of the
                               installed system (gooseberry-boot), with
                               the name and version under the logo
Sources: ../gooseberry-desktop/boot/usr/share/grub/themes/gooseberry.
Needs python3-pil and the Cantarell font.
"""
import os
import shutil
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LIVE = os.path.dirname(HERE)
THEME = os.path.join(os.path.dirname(LIVE), 'gooseberry-desktop', 'boot',
                     'usr', 'share', 'grub', 'themes', 'gooseberry')
OUT = os.path.join(LIVE, 'config', 'bootloaders')
FONT = '/usr/share/fonts/opentype/cantarell/Cantarell-VF.otf'
VERSION = sys.argv[1] if len(sys.argv) > 1 else '0.4'


def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except (OSError, AttributeError):
        pass
    return f


def syslinux_splash():
    w, h = 640, 480
    bg = Image.open(os.path.join(THEME, 'background.jpg')).convert('RGB')
    # crop to 4:3 from the centre, then darken the lower part, where the
    # menu text goes, so it reads well
    bw, bh = bg.size
    cw = bh * w // h
    bg = bg.crop(((bw - cw) // 2, 0, (bw - cw) // 2 + cw, bh)).resize((w, h), Image.LANCZOS)
    shade = Image.new('L', (w, h))
    d = ImageDraw.Draw(shade)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=int(90 + 110 * max(0, (y - 150)) / (h - 150)))
    bg = Image.composite(Image.new('RGB', (w, h), '#0b0f11'), bg, shade)
    logo = Image.open(os.path.join(THEME, 'logo.png')).convert('RGBA')
    logo = logo.resize((72, 72), Image.LANCZOS)
    bg.paste(logo, ((w - 72) // 2, 34), logo)
    d = ImageDraw.Draw(bg)
    title = font(26, 700)
    sub = font(14, 400)
    t = 'Gooseberry OS'
    tw = d.textlength(t, font=title)
    d.text(((w - tw) / 2, 116), t, font=title, fill='#ffffff')
    s = f'Version {VERSION}  ·  live and install'
    sw = d.textlength(s, font=sub)
    d.text(((w - sw) / 2, 152), s, font=sub, fill='#9fb0a4')
    dst = os.path.join(OUT, 'syslinux_common')
    os.makedirs(dst, exist_ok=True)
    bg.save(os.path.join(dst, 'splash.png'), optimize=True)


def grub_theme():
    dst = os.path.join(OUT, 'grub-pc', 'live-theme')
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    shutil.copytree(THEME, dst)
    p = os.path.join(dst, 'theme.txt')
    s = open(p).read()
    s = s.replace('# splash and a centred menu. Built by boot-src/make-grub-theme.py.',
                  '# splash and a centred menu (gooseberry-boot), with the name and\n'
                  '# version under the logo for the ISO. Made by\n'
                  '# bootloader-src/make-boot-menu.py.')
    s = s.replace('text = "Starting Gooseberry OS in %d seconds"',
                  'text = "Starting the live system in %d seconds"')
    s = s.replace('''+ boot_menu {''', f'''+ label {{
    left = 0
    top = 22%+56
    width = 100%
    height = 28
    align = "center"
    color = "#ffffff"
    font = "DejaVu Sans Regular 18"
    text = "Gooseberry OS {VERSION}"
}}

+ boot_menu {{''')
    s = s.replace('    top = 36%\n', '    top = 22%+104\n')
    open(p, 'w').write(s)


syslinux_splash()
grub_theme()
print('boot menu artwork written to', OUT)
