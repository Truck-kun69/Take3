#!/usr/bin/env python3
"""Composes the Play Store feature graphic (1024x500 PNG) from a 3D combat capture and the title logo.

The capture is cropped and scaled to fill the 1024x500 frame; the "Broken Skies: Rift Survivors" logo
(tools/make_logo.py's output) sits over the left third on a dark gradient that fades to nothing at that third's edge.

    python3 tools/store_art.py <capture.png> <logo.png> <out.png>
"""
import sys

import numpy as np
from PIL import Image

W, H = 1024, 500


def fill(img, w, h, vbias=0.9):
    """Scales img to cover w x h and crops it: centred across, vbias down the spare height (0.9 keeps the foot of the frame
    and drops the top HUD row, which a 1024x500 crop would cut in half)."""
    s = max(w / img.width, h / img.height)
    img = img.resize((max(w, round(img.width * s)), max(h, round(img.height * s))), Image.LANCZOS)
    x, y = (img.width - w) // 2, round((img.height - h) * vbias)
    return img.crop((x, y, x + w, y + h))


def compose(capture, logo, out):
    bg = fill(Image.open(capture).convert("RGB"), W, H)
    third = W // 3
    # dark gradient: 0.78 at the left edge, easing to 0 at the edge of the left third (and a touch beyond it)
    xs = np.arange(W, dtype=np.float32)
    a = np.clip(1.0 - xs / (third * 1.15), 0.0, 1.0) ** 1.4 * 0.82
    arr = np.asarray(bg, dtype=np.float32) * (1.0 - a[None, :, None])
    bg = Image.fromarray(arr.round().astype(np.uint8), "RGB").convert("RGBA")
    lg = Image.open(logo).convert("RGBA")
    lw = int(third * 0.94)
    lg = lg.resize((lw, round(lg.height * lw / lg.width)), Image.LANCZOS)
    bg.alpha_composite(lg, ((third - lw) // 2, (H - lg.height) // 2))
    bg.convert("RGB").save(out, optimize=True)


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    compose(*sys.argv[1:])
