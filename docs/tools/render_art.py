#!/usr/bin/env python3
"""
Renders the README banner and palette card from the repo's own color sources:
  terminal/cyberpunkplusplus.scheme.json  (Windows Terminal / iTerm2 / VS Code terminal)
  theme/cyberpunkplusplus.omp.json        (Oh My Posh prompt chip colors)

Requires Pillow. Run from the repo root:
    python3 docs/tools/render_art.py
"""
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs' / 'images'
SCHEME = json.loads((ROOT / 'terminal' / 'cyberpunkplusplus.scheme.json').read_text(encoding='utf-8'))
OMP = json.loads((ROOT / 'theme' / 'cyberpunkplusplus.omp.json').read_text(encoding='utf-8'))['palette']

SS = 3  # supersampling factor for antialiased shapes

FONT_DIRS = ['/usr/share/fonts/opentype/inter', '/usr/share/fonts/truetype/dejavu']


def font(name, size):
    for d in FONT_DIRS:
        p = Path(d) / name
        if p.exists():
            return ImageFont.truetype(str(p), size * SS)
    raise SystemExit(f'Font not found: {name}')


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


BG = rgb(SCHEME['background'])
FG = rgb(SCHEME['foreground'])
GRID = rgb(OMP['grid'])
VOID = rgb(OMP['void'])


def finish(img, size, path):
    img = img.resize(size, Image.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    print(f'wrote {path.relative_to(ROOT)} {size[0]}x{size[1]}')


def backdrop(w, h):
    """Background with a faint neon grid and a soft glow along the bottom."""
    img = Image.new('RGB', (w, h), BG)
    d = ImageDraw.Draw(img)
    step = 40 * SS
    for x in range(0, w, step):
        d.line([(x, 0), (x, h)], fill=tuple(int(BG[i] * 0.75 + GRID[i] * 0.25) for i in range(3)), width=SS)
    for y in range(0, h, step):
        d.line([(0, y), (w, y)], fill=tuple(int(BG[i] * 0.75 + GRID[i] * 0.25) for i in range(3)), width=SS)
    glow = Image.new('RGB', (w // 4, h // 4), (0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([w // 16, h // 4 - h // 10, w // 4 - w // 16, h // 4 + h // 10], fill=rgb(OMP['neon_purple']))
    glow = glow.filter(ImageFilter.GaussianBlur(h // 14)).resize((w, h), Image.BILINEAR)
    return Image.blend(img, Image.composite(glow, img, glow.convert('L').point(lambda v: v * 0.55)), 1.0)


def chip(d, x, y, text, bg, fg, f, h, slant):
    """Draw one slanted prompt chip; returns the x where the next chip starts."""
    tw = d.textlength(text, font=f)
    pad = 12 * SS
    w = tw + pad * 2
    d.polygon([(x + slant, y), (x + w + slant, y), (x + w, y + h), (x, y + h)], fill=bg)
    asc, desc = f.getmetrics()
    d.text((x + pad + slant / 2, y + (h - (asc + desc)) / 2), text, font=f, fill=fg)
    return x + w + 6 * SS


def banner():
    W, H = 1600, 520
    w, h = W * SS, H * SS
    img = backdrop(w, h)
    d = ImageDraw.Draw(img)

    # Title with a neon gradient fill
    title_font = font('InterDisplay-Black.otf', 132)
    title = 'CyberPunk++'
    bbox = d.textbbox((0, 0), title, font=title_font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx, ty = (w - tw) // 2, 64 * SS
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).text((tx - bbox[0], ty - bbox[1]), title, font=title_font, fill=255)
    grad = Image.new('RGB', (w, h))
    gd = ImageDraw.Draw(grad)
    stops = [rgb(OMP['neon_pink']), rgb(OMP['neon_purple']), rgb(OMP['neon_cyan'])]
    for x in range(w):
        t = (x - tx) / max(tw, 1)
        t = min(max(t, 0), 1)
        if t < 0.5:
            a, b, u = stops[0], stops[1], t / 0.5
        else:
            a, b, u = stops[1], stops[2], (t - 0.5) / 0.5
        gd.line([(x, 0), (x, h)], fill=tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3)))
    glow = mask.filter(ImageFilter.GaussianBlur(18 * SS))
    img = Image.composite(grad, img, glow.point(lambda v: v * 0.45))
    img = Image.composite(grad, img, mask)
    d = ImageDraw.Draw(img)

    sub = 'One neon palette for Windows Terminal, Oh My Posh, zsh, iTerm2 and VS Code'
    sf = font('Inter-Medium.otf', 30)
    sw = d.textlength(sub, font=sf)
    d.text(((w - sw) / 2, ty + th + 40 * SS), sub, font=sf, fill=FG)

    # Prompt line built from the Oh My Posh palette
    cf = font('DejaVuSansMono-Bold.ttf', 19)
    ch, slant = 40 * SS, 12 * SS
    y = 340 * SS
    x0 = 70 * SS
    d.text((x0 - 52 * SS, y + 4 * SS), '╭─', font=cf, fill=rgb(OMP['neon_cyan']))
    x = x0
    left = [
        ('>_', OMP['void'], OMP['neon_cyan']),
        ('mgmourad@cyberdeck', OMP['neon_pink'], OMP['void']),
        ('~/repos/cyberpunk++', OMP['neon_purple'], OMP['chrome']),
        ('main ↑1  ~2', OMP['neon_yellow'], OMP['void']),
    ]
    for text, bg, fg in left:
        x = chip(d, x, y, text, rgb(bg), rgb(fg), cf, ch, slant)
    left_end = x
    right = [
        ('1.834s', OMP['neon_yellow'], OMP['void']),
        ('OK', OMP['neon_green'], OMP['void']),
        ('CPU 23% RAM 61%', OMP['neon_purple'], OMP['chrome']),
        ('14:26:53', OMP['neon_pink'], OMP['void']),
    ]
    widths = [d.textlength(t, font=cf) + 24 * SS + 6 * SS for t, _, _ in right]
    rx = w - 70 * SS - sum(widths)
    d.line([(left_end + 10 * SS, y + ch / 2), (rx - 16 * SS, y + ch / 2)], fill=GRID, width=2 * SS)
    for text, bg, fg in right:
        rx = chip(d, rx, y, text, rgb(bg), rgb(fg), cf, ch, slant)
    d.text((x0 - 52 * SS, y + ch + 16 * SS), '╰─', font=cf, fill=rgb(OMP['neon_cyan']))
    d.text((x0 - 10 * SS, y + ch + 16 * SS), '❯❯', font=cf, fill=rgb(OMP['neon_green']))

    finish(img, (W, H), OUT / 'banner.png')


def palette():
    W, H = 1600, 560
    w, h = W * SS, H * SS
    img = Image.new('RGB', (w, h), BG)
    d = ImageDraw.Draw(img)
    nf = font('Inter-Medium.otf', 20)
    hf = font('DejaVuSansMono.ttf', 17)
    lf = font('InterDisplay-ExtraBold.otf', 22)

    names = ['black', 'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'white']
    margin, gap = 48 * SS, 14 * SS
    sw = (w - 2 * margin - 7 * gap) / 8
    sh = 96 * SS

    def swatch(x, y, label, hexv, width=sw):
        d.rounded_rectangle([x, y, x + width, y + sh], radius=14 * SS, fill=rgb(hexv),
                            outline=tuple(min(255, c + 30) for c in BG), width=SS)
        d.text((x + 4 * SS, y + sh + 12 * SS), label, font=nf, fill=FG)
        d.text((x + 4 * SS, y + sh + 40 * SS), hexv.upper(), font=hf, fill=rgb('#9D78BA'))

    y = 44 * SS
    for i, n in enumerate(names):
        swatch(margin + i * (sw + gap), y, n, SCHEME[n])
    y += sh + 84 * SS
    for i, n in enumerate(names):
        swatch(margin + i * (sw + gap), y, 'bright' + n.capitalize(), SCHEME['bright' + n.capitalize()])
    y += sh + 84 * SS
    special = [('background', SCHEME['background']), ('foreground', SCHEME['foreground']),
               ('cursor', SCHEME['cursorColor']), ('selection', SCHEME['selectionBackground']),
               ('prompt pink', OMP['neon_pink']), ('prompt purple', OMP['neon_purple']),
               ('prompt cyan', OMP['neon_cyan']), ('prompt yellow', OMP['neon_yellow'])]
    # Extend the canvas for the third row
    img2 = Image.new('RGB', (w, y + sh + 90 * SS), BG)
    img2.paste(img, (0, 0))
    img, d = img2, ImageDraw.Draw(img2)
    for i, (n, hv) in enumerate(special):
        swatch(margin + i * (sw + gap), y, n, hv)
    finish(img, (W, img.height // SS), OUT / 'palette.png')


if __name__ == '__main__':
    banner()
    palette()
