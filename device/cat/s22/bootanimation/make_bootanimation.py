#!/usr/bin/env python3
# Copyright (C) 2026 The CAT S22 Flip AOSP Go project
# SPDX-License-Identifier: Apache-2.0
"""Draw the boot and shutdown animations for the 480x640 inner screen.

Usage: make_bootanimation.py <Roboto variable font .ttf> <output dir> [--version 16|17]

Writes <output dir>/boot and <output dir>/shutdown: desc.txt and the PNG
frames in part directories. The build packs each into an uncompressed zip
(genrules in ../Android.bp), so no zip is kept in the repository. Run it
with this directory as <output dir> to replace the frames.

The font is AOSP's own Roboto (external/roboto-fonts, /system/fonts/
Roboto-Regular.ttf), used at width 75 / weight 900. Only rendered letter
shapes end up in the PNG frames; no font file is shipped.

Boot: part0 plays once (diagonal bands sweep in, outlined "AOSP" and
"<version> Go" appear), part1 loops until boot completes (a light sweep crosses
the bands). Shutdown: the text fades, then the screen fades to black.
Needs Pillow.
"""
import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

W, H, FPS = 480, 640, 25
BLACK = (0, 0, 0)
# Bands from the top-left corner to the bottom-right one.
BANDS = [(43, 163, 155), (143, 211, 240), (79, 116, 168), (52, 66, 77)]
# Band edges: lines x = c + k*y with slope k; values are the x at y = 0.
SLOPE = -0.55
EDGES = [200, 420, 640]
WHITE = (255, 255, 255)


def font(path, size):
    f = ImageFont.truetype(str(path), size)
    f.set_variation_by_axes([900, 75, 0])
    return f


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return 1 - (1 - t) ** 3


def bands(progress, shift=0.0):
    """Bands slide in from the bottom right; progress 0..1."""
    img = Image.new('RGB', (W, H), BLACK)
    d = ImageDraw.Draw(img)
    off = (1 - ease(progress)) * 1000 + shift
    # Painter's order: each band covers everything to its right, the next
    # band paints over it from its own edge.
    for a, color in zip([-400] + EDGES, BANDS):
        a = min(a + off, W - SLOPE * H + 1)
        d.polygon([(a, 0), (W + 1, 0), (W + 1, H), (a + SLOPE * H, H)],
                  fill=color)
    return img


def text_layer(fnt_big, fnt_small, alpha, rise, version='16'):
    """Outlined 'AOSP' and filled version label as an RGBA layer."""
    layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    if alpha <= 0:
        return layer
    word = 'AOSP'
    box = fnt_big.getbbox(word, stroke_width=3)
    x = (W - (box[2] - box[0])) // 2 - box[0]
    y = 200 + int(rise) - box[1]
    outer = Image.new('L', (W, H), 0)
    ImageDraw.Draw(outer).text((x, y), word, font=fnt_big, fill=255,
                               stroke_width=3, stroke_fill=255)
    inner = Image.new('L', (W, H), 0)
    ImageDraw.Draw(inner).text((x, y), word, font=fnt_big, fill=255)
    # Outline only: the stroked glyph minus the solid glyph.
    ring = ImageChops.subtract(outer, inner)
    sub = f'{version} Go'
    sbox = fnt_small.getbbox(sub)
    sx = (W - (sbox[2] - sbox[0])) // 2 - sbox[0]
    sy = y + box[3] + 24 - sbox[1]
    solid = Image.new('L', (W, H), 0)
    ImageDraw.Draw(solid).text((sx, sy), sub, font=fnt_small, fill=255)
    mask = ImageChops.lighter(ring, solid)
    mask = mask.point(lambda v: int(v * alpha))
    layer.paste(WHITE + (255,), (0, 0), mask)
    return layer


def sweep(img, t):
    """A soft light band crossing the bands diagonally; t 0..1."""
    glow = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(glow)
    cx = -300 + t * (W + 600)
    for i in range(24):
        a = int(40 * math.sin(math.pi * i / 23))
        x = cx + i * 4
        d.polygon([(x, 0), (x + 4, 0), (x + 4 + SLOPE * H, H), (x + SLOPE * H, H)],
                  fill=a)
    light = Image.new('RGB', (W, H), WHITE)
    return Image.composite(light, img, glow)


def frames_boot(fnt_big, fnt_small, version='16'):
    part0, part1 = [], []
    n0 = 3 * FPS
    for i in range(n0):
        t = i / (n0 - 1)
        img = bands(t / 0.55)
        ta = ease((t - 0.45) / 0.35)
        layer = text_layer(fnt_big, fnt_small, ta, (1 - ta) * 30, version)
        img = Image.alpha_composite(img.convert('RGBA'), layer).convert('RGB')
        part0.append(img)
    still = text_layer(fnt_big, fnt_small, 1, 0, version)
    n1 = 2 * FPS
    for i in range(n1):
        img = sweep(bands(1), i / (n1 - 1))
        img = Image.alpha_composite(img.convert('RGBA'), still).convert('RGB')
        part1.append(img)
    return part0, part1


def frames_shutdown(fnt_big, fnt_small, version='16'):
    out = []
    n = int(1.6 * FPS)
    base = bands(1)
    for i in range(n):
        t = i / (n - 1)
        ta = 1 - ease(t / 0.5)
        layer = text_layer(fnt_big, fnt_small, ta, -ease(t) * 30, version)
        img = Image.alpha_composite(base.convert('RGBA'), layer).convert('RGB')
        # Then the whole screen fades to black.
        out.append(Image.blend(img, Image.new('RGB', (W, H), BLACK),
                               ease((t - 0.3) / 0.7)))
    out.append(Image.new('RGB', (W, H), BLACK))
    return out


def write_dir(path, desc, parts):
    path.mkdir(parents=True, exist_ok=True)
    (path / 'desc.txt').write_bytes(desc.encode())
    for name, frames in parts:
        part = path / name
        part.mkdir(exist_ok=True)
        for old in part.glob('*.png'):
            old.unlink()
        for i, img in enumerate(frames):
            img.save(part / f'{i:04d}.png', 'PNG', optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('font', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--version', choices=['16', '17'], default='16')
    args = parser.parse_args()
    font_path, out = args.font, args.output
    big, small = font(font_path, 190), font(font_path, 64)
    part0, part1 = frames_boot(big, small, args.version)
    write_dir(out / 'boot',
              f'{W} {H} {FPS}\nc 1 0 part0\nc 0 0 part1\n',
              [('part0', part0), ('part1', part1)])
    write_dir(out / 'shutdown',
              f'{W} {H} {FPS}\nc 1 0 part0\n',
              [('part0', frames_shutdown(big, small, args.version))])


if __name__ == '__main__':
    main()
