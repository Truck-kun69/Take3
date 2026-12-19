#!/usr/bin/env python3
"""Share of near-white pixels around the hero.

For each PNG prints "<name> <pct>": the share of pixels with CIE L* >= 80 within 400 px of
(1170, 540), the centre of a 2340x1080 frame. L* uses the sRGB D65 conversion of the art
review's measure.py. Usage: python3 tools/art/near_white.py <png>...
"""
import os
import sys

import numpy as np
from PIL import Image

CX, CY, R, LIMIT = 1170, 540, 400, 80.0


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lstar(rgb):
    """CIE L* of an (..., 3) sRGB array in 0..1 (D65)."""
    l = lin(np.asarray(rgb))
    y = 0.2126 * l[..., 0] + 0.7152 * l[..., 1] + 0.0722 * l[..., 2]
    f = np.where(y > 0.008856, np.cbrt(y), 7.787 * y + 16 / 116)
    return 116 * f - 16


def near_white_pct(path):
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
    h, w = im.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    centre = ((xx - CX) ** 2 + (yy - CY) ** 2) <= R * R
    return float((lstar(im)[centre] >= LIMIT).mean() * 100.0)


def main(argv):
    for p in argv:
        name = os.path.splitext(os.path.basename(p))[0]
        print("%s %.1f" % (name, near_white_pct(p)))


if __name__ == "__main__":
    main(sys.argv[1:])
