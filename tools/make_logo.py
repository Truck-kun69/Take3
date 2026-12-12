#!/usr/bin/env python3
"""Rebuilds godot/ui/logo.png, the title logo of "Broken Skies: Rift Survivors" (deterministic, free tools only).

BROKEN SKIES is the large series line (bevelled bronze-gold Cinzel Black capitals, dark outline, warm glow) with a
blue faceted rift crystal standing in the gap between the two words. RIFT SURVIVORS is the entry line under it, in
pale stone, between the same ornament rules. The file is 1400x524 RGBA on a transparent background (the title's
layout, screens.gd, depends on that size). Reuses the helpers of tools/make_art.py.

    python3 tools/make_logo.py [out.png]       # default: godot/ui/logo.png
"""
import math
import pathlib
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import make_art as ma  # noqa: E402

W, H = 2800, 1048           # drawn at 2x, then reduced to 1400x524
OUTW, OUTH = 1400, 524


def spaced(draw_mask, f, text, x0, y, track):
    """Draws text letter by letter with tracking; returns the end x."""
    x = x0
    for ch in text:
        bb = f.getbbox(ch)
        draw_mask.text((x - bb[0], y), ch, font=f, fill=255)
        x += (bb[2] - bb[0] if ch != " " else f.size * 0.3) + track
    return x - track


def text_width(f, text, track):
    return sum((f.getbbox(c)[2] - f.getbbox(c)[0]) if c != " " else f.size * 0.3 for c in text) + track * (len(text) - 1)


def make(out):
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = ma.font("cinzel-latin-900-normal.woff2", 262)
    track = 22
    w1, w2 = text_width(f, "BROKEN", track), text_width(f, "SKIES", track)
    gap = 290
    total = w1 + gap + w2
    x0, y0 = (W - total) / 2, 190
    cap = f.getbbox("B")
    cx = x0 + w1 + gap / 2                      # the crystal stands in the gap between the words
    cy = y0 - cap[1] + 0 + (cap[3] - cap[1]) / 2 + cap[1] + 30
    # light trail and halo
    trail = Image.new("L", (W, H), 0)
    td = ImageDraw.Draw(trail)
    for i in range(30):
        k = i / 29
        tx, ty = cx - 150 + 150 * k, cy - 280 + 190 * k
        td.ellipse([tx - 8 - 20 * k, ty - 10, tx + 8 + 20 * k, ty + 10], fill=int(150 * k))
    canvas = Image.alpha_composite(canvas, ma.glow(trail, 26, ma.RIFT, 0.9))
    halo = Image.new("L", (W, H), 0)
    ImageDraw.Draw(halo).ellipse([cx - 130, cy - 230, cx + 130, cy + 230], fill=255)
    canvas = Image.alpha_composite(canvas, ma.glow(halo, 90, ma.RIFT_V, 0.5))
    canvas = Image.alpha_composite(canvas, ma.glow(halo, 36, ma.RIFT, 0.4))
    canvas = Image.alpha_composite(canvas, ma.crystal(W, H, cx, cy, 600, 175, 0.30, 3))
    fr = ImageDraw.Draw(canvas)
    for i in range(18):                          # fragments, kept clear of the letters
        a = ma.rng.uniform(0, math.tau)
        d = ma.rng.uniform(150, 260)
        x, y = cx + math.cos(a) * d * 0.55, cy + math.sin(a) * d * 1.25
        s = ma.rng.uniform(4, 13)
        fr.polygon([(x, y - s * 1.6), (x + s * 0.6, y), (x, y + s), (x - s * 0.6, y)], fill=(170, 225, 255, int(ma.rng.uniform(90, 220))))
    # series line
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    spaced(md, f, "BROKEN", x0, y0, track)
    spaced(md, f, "SKIES", x0 + w1 + gap, y0, track)
    big = mask.filter(ImageFilter.MaxFilter(15))
    outline = mask.filter(ImageFilter.MaxFilter(7))
    canvas = Image.alpha_composite(canvas, ma.glow(big, 40, ma.EMBER, 0.7))
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shadow.putalpha(big.filter(ImageFilter.GaussianBlur(10)).point(lambda v: int(v * 0.9)))
    canvas = Image.alpha_composite(canvas, ImageChops.offset(shadow, 0, 14))
    rim = Image.new("RGBA", (W, H), (14, 9, 6, 255))
    rim.putalpha(outline)
    canvas = Image.alpha_composite(canvas, rim)
    canvas = Image.alpha_composite(canvas, ma.metal_fill(mask, (255, 230, 170), (196, 140, 64), (92, 52, 22), ma.GOLD_HI, grain=0.12, seed=2))
    cracks = ma.fractures((W, H), mask, 60, 5)
    cl = Image.new("RGBA", (W, H), (30, 14, 6, 255))
    cl.putalpha(cracks)
    canvas = Image.alpha_composite(canvas, cl)
    # entry line, flanked by rules
    sf = ma.font("cinzel-latin-900-normal.woff2", 146)
    sub = "RIFT SURVIVORS"
    st = 32
    sw = text_width(sf, sub, st)
    sy = y0 + (cap[3] - cap[1]) + 125
    sm = Image.new("L", (W, H), 0)
    spaced(ImageDraw.Draw(sm), sf, sub, (W - sw) / 2, sy, st)
    canvas = Image.alpha_composite(canvas, ma.glow(sm.filter(ImageFilter.MaxFilter(9)), 14, (0, 0, 0), 0.95))
    canvas = Image.alpha_composite(canvas, ma.glow(sm.filter(ImageFilter.MaxFilter(5)), 24, ma.EMBER, 0.25))
    canvas = Image.alpha_composite(canvas, ma.metal_fill(sm, (246, 242, 232), (196, 186, 170), (118, 108, 98), (255, 255, 255), 0.05, 4))
    od = ImageDraw.Draw(canvas)
    sb = sf.getbbox("R")
    ly = sy - sb[1] * 0 + (sb[1] + sb[3]) / 2
    for side in (-1, 1):
        xa = W / 2 + side * (sw / 2 + 50)
        xb = xa + side * 260
        od.line([(xa, ly), (xb, ly)], fill=ma.BRONZE_L + (230,), width=5)
        od.line([(xa, ly + 13), (xb - side * 100, ly + 13)], fill=ma.BRONZE + (170,), width=3)
        for xx, s in ((xa - side * 2, 18), (xb, 13)):
            od.polygon([(xx, ly - s), (xx + s, ly), (xx, ly + s), (xx - s, ly)], fill=ma.BRONZE_L + (255,), outline=ma.BRONZE_D + (255,))
    bb = canvas.getchannel("A").point(lambda v: 255 if v > 90 else 0).getbbox()      # the solid content, not the glow
    print("content bbox", bb, "of", (W, H))
    # centre the content on the canvas, then reduce
    dx, dy = (W - (bb[0] + bb[2])) // 2, (H - (bb[1] + bb[3])) // 2
    canvas = ImageChops.offset(canvas, dx, dy)
    img = canvas.resize((OUTW, OUTH), Image.LANCZOS)
    img.save(out, optimize=True)
    return img


if __name__ == "__main__":
    make(sys.argv[1] if len(sys.argv) > 1 else str(ma.OUT / "logo.png"))
