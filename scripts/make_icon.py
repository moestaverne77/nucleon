#!/usr/bin/env python3
"""Erzeugt Assets/AppIcon.png (1024 px) – gleiche Geometrie wie Sources/Nucleon/AppIcon.swift.

Danach auf dem Mac ein .icns bauen:
    mkdir AppIcon.iconset
    for s in 16 32 128 256 512; do
      sips -z $s $s Assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}.png
      sips -z $((s*2)) $((s*2)) Assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}@2x.png
    done
    iconutil -c icns AppIcon.iconset
"""
from PIL import Image, ImageDraw, ImageFilter
import sys

S = 1024 * 2           # Supersampling
out = sys.argv[1] if len(sys.argv) > 1 else "Assets/AppIcon.png"

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
m = int(S * 0.09)
body = (m, m, S - m, S - m)
radius = int((S - 2 * m) * 0.225)

# Schatten
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle((m, m + S * 0.012, S - m, S - m + S * 0.012), radius, fill=(0, 0, 0, 90))
img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(S * 0.015)))

# Verlauf (diagonal) in Squircle-Maske
c1, c2 = (26, 158, 158), (41, 56, 143)
grad = Image.new("RGBA", (S, S))
px = grad.load()
for y in range(S):
    for x in range(S):
        t = min(1.0, max(0.0, (x * 0.35 + y * 0.94) / (S * 1.0)))
        px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle(body, radius, fill=255)
img.paste(grad, (0, 0), mask)

# Bahnen
bw = S - 2 * m
ow, oh, lw = int(bw * 0.74), int(bw * 0.28), int(bw * 0.022)
for angle in (0, 60, 120):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cx, cy = S // 2, S // 2
    ImageDraw.Draw(layer).ellipse((cx - ow // 2, cy - oh // 2, cx + ow // 2, cy + oh // 2),
                                  outline=(255, 255, 255, 235), width=lw)
    img.alpha_composite(layer.rotate(angle, resample=Image.BICUBIC, center=(cx, cy)))

# Kern
r = int(bw * 0.085)
ImageDraw.Draw(img).ellipse((S // 2 - r, S // 2 - r, S // 2 + r, S // 2 + r), fill=(255, 255, 255, 255))

img.resize((1024, 1024), Image.LANCZOS).save(out)
print("geschrieben:", out)
