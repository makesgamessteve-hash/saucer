#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# add-endless-plane (Phase 0): draw the plane dumped by tools/plane/plane_dump_spec.lua.
# Usage: plane_map.py plane.txt plane.png [px_per_sample]
# Background: the nine aspects (hue), faded to grey in the commons near Home and in the Veil.
# Zones: stipple by depth (core dense, marches light, fringe sparse, dead none) in the civ's colour, outlined where
# the owning civ changes; contested lenses cross-hatched (red for war). Rings R1..R7 as circles. Dots: systems
# (white = danger 1, amber = 2, red = 3), green ring = Haven, star = wonder, big circle + number = a civ seat.
import math
import sys
from PIL import Image, ImageDraw, ImageFont

ASPECT_RGB = {
    "ember": (214, 84, 40), "stone": (160, 128, 92), "weight": (96, 70, 170), "hush": (96, 104, 150),
    "frost": (150, 210, 235), "prism": (220, 120, 210), "abstract": (70, 170, 160), "tide": (40, 110, 200),
    "verdant": (80, 170, 70),
}
CIV_RGB = [(255, 230, 120), (255, 140, 160), (140, 240, 255), (200, 255, 140), (255, 180, 90), (190, 150, 255),
           (255, 255, 255), (120, 255, 200), (255, 120, 255), (170, 200, 255), (255, 200, 200), (210, 210, 120)]
DANGER_RGB = {1: (235, 235, 235), 2: (255, 190, 60), 3: (255, 70, 60)}
RING_D = [8 * r * r for r in range(1, 12)]


def civ_rgb(num):
    k, m = divmod(num, 16)
    base = CIV_RGB[(m - 1 + 3 * k) % len(CIV_RGB)]
    return base


def main(src, dst, px=4):
    aspects, seats, field, systems, info = {}, [], {}, [], []
    seed = R = step = 0
    for line in open(src):
        p = line.split()
        if not p:
            continue
        t = p[0]
        if t == "plane":
            seed, R, step = int(p[1]), int(p[2]), int(p[3])
        elif t == "aspect":
            aspects[int(p[1])] = (p[2], p[3])
        elif t == "seat":
            seats.append((int(p[3]), p[4], p[5], float(p[6]), float(p[7]), float(p[8]), int(p[10])))
        elif t == "f":
            field[(int(p[1]), int(p[2]))] = (int(p[3]), float(p[4]), float(p[5]), int(p[6]), p[7], p[8] == "1", p[9])
        elif t == "s":
            systems.append(p)
        elif t in ("cost", "reveal", "connect"):
            info.append(" ".join(p))
    n = 2 * R // step + 1
    W = n * px
    legend = 330
    img = Image.new("RGB", (W + legend, max(W, 760)), (8, 8, 12))
    d = ImageDraw.Draw(img)
    X = lambda x: (x + R) / step * px + px / 2
    Y = lambda y: (R - y) / step * px + px / 2  # north up
    grey = (70, 70, 78)
    # background: aspect hue by strength and purity
    for (x, y), (a, pur, s, civ, state, cont, rel) in field.items():
        base = ASPECT_RGB[aspects[a][0]]
        k = s * min(1.0, max(0.0, (pur - 1 / 9) / 0.5))
        k = 0.25 + 0.75 * k
        col = tuple(int((g * (1 - k) + b * k) * 0.55) for g, b in zip(grey, base))
        cx, cy = X(x) - px / 2, Y(y) - px / 2
        d.rectangle([cx, cy, cx + px - 1, cy + px - 1], fill=col)
    # zones: stipple by depth in the civ's colour, cross-hatch where contested
    dens = {"core": 1, "march": 2, "fringe": 4}
    for (x, y), (a, pur, s, civ, state, cont, rel) in field.items():
        if state == "dead" or civ == 0:
            continue
        ix, iy = (x + R) // step, (R - y) // step
        cx, cy = X(x) - px / 2, Y(y) - px / 2
        col = civ_rgb(civ)
        q = dens[state]
        if (ix % q == 0) and (iy % q == 0):
            r = 1.2 if state == "core" else 0.9
            d.ellipse([cx + px / 2 - r, cy + px / 2 - r, cx + px / 2 + r, cy + px / 2 + r], fill=col)
        if cont and (ix + iy) % 3 == 0:
            hc = (255, 60, 60) if rel == "war" else (230, 230, 230)
            d.line([cx, cy + px, cx + px, cy], fill=hc, width=1)
    # borders between owners
    for (x, y), v in field.items():
        civ, state = v[3], v[4]
        for dx, dy in ((step, 0), (0, step)):
            o = field.get((x + dx, y + dy))
            if not o:
                continue
            own = civ if state != "dead" else 0
            oth = o[3] if o[4] != "dead" else 0
            if own != oth:
                if dx:
                    xx = X(x) + px / 2
                    d.line([xx, Y(y) - px / 2, xx, Y(y) + px / 2], fill=(235, 235, 235), width=1)
                else:
                    yy = Y(y) - px / 2
                    d.line([X(x) - px / 2, yy, X(x) + px / 2, yy], fill=(235, 235, 235), width=1)
    # rings
    font = ImageFont.load_default()
    for r, dd in enumerate(RING_D, start=1):
        rr = dd / step * px
        dash = r % 7 == 0
        if rr > W * 0.75:
            break
        steps = max(90, int(rr))
        for k in range(steps):
            if dash and k % 2:
                continue
            a0, a1 = 2 * math.pi * k / steps, 2 * math.pi * (k + 1) / steps
            d.line([X(0) + rr * math.cos(a0), Y(0) - rr * math.sin(a0), X(0) + rr * math.cos(a1),
                    Y(0) - rr * math.sin(a1)], fill=(200, 200, 210), width=1)
        lx, ly = X(0) + rr * 0.707 + 2, Y(0) + rr * 0.707
        if 0 < lx < W - 20 and 0 < ly < W - 10:
            d.text((lx, ly), "R%d" % r, fill=(230, 230, 240), font=font)
    # systems
    for p in systems:
        x, y = float(p[3]), float(p[4])
        if abs(x) > R or abs(y) > R:
            continue
        danger, haven, wonder = int(p[13]), p[14] == "1", p[15]
        cx, cy = X(x), Y(y)
        col = DANGER_RGB.get(danger, (255, 255, 255))
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=col)
        if haven:
            d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], outline=(90, 255, 120), width=1)
        if wonder != "-":
            d.line([cx - 5, cy, cx + 5, cy], fill=(255, 255, 160))
            d.line([cx, cy - 5, cx, cy + 5], fill=(255, 255, 160))
    # seats
    for civ, social, tech, x, y, r, cohort in seats:
        if abs(x) > R or abs(y) > R:
            continue
        cx, cy = X(x), Y(y)
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], outline=civ_rgb(civ), width=2)
        d.text((cx + 8, cy - 6), "%d %s" % (civ, social), fill=civ_rgb(civ), font=font)
    # home
    d.ellipse([X(0) - 5, Y(0) - 5, X(0) + 5, Y(0) + 5], fill=(255, 255, 255))
    d.text((X(0) + 7, Y(0) + 4), "Home", fill=(255, 255, 255), font=font)
    # aspect labels round the edge, at the centre bearing of each wedge
    comp = None
    for line in open(src):
        if line.startswith("plane "):
            comp = float(line.split()[4])
            break
    for k in range(1, 10):
        a = comp + (k - 0.5) * 2 * math.pi / 9
        rr = W * 0.46
        lx, ly = X(0) + rr * math.cos(a), Y(0) - rr * math.sin(a)
        name = aspects[k][0].upper()
        tw = d.textlength(name, font=font)
        d.rectangle([lx - tw / 2 - 3, ly - 7, lx + tw / 2 + 3, ly + 7], fill=(0, 0, 0))
        d.text((lx - tw / 2, ly - 5), name, fill=ASPECT_RGB[aspects[k][0]], font=font)
    # legend
    d.rectangle([W, 0, W + legend, img.height], fill=(8, 8, 12))
    lx = W + 14
    yy = 14
    d.text((lx, yy), "Saucer endless plane, seed %d" % seed, fill=(255, 255, 255), font=font); yy += 14
    d.text((lx, yy), "%d ly across, %d ly per sample" % (2 * R, step), fill=(200, 200, 200), font=font); yy += 22
    d.text((lx, yy), "Aspects (background hue)", fill=(255, 255, 255), font=font); yy += 14
    for k in range(1, 10):
        nm = aspects[k][0]
        d.rectangle([lx, yy, lx + 12, yy + 10], fill=ASPECT_RGB[nm])
        d.text((lx + 18, yy), "%s (%s)" % (nm.capitalize(), aspects[k][1]), fill=(220, 220, 220), font=font)
        yy += 14
    yy += 8
    d.text((lx, yy), "Zones: stipple core > march > fringe", fill=(255, 255, 255), font=font); yy += 14
    d.text((lx, yy), "white lines: zone borders", fill=(220, 220, 220), font=font); yy += 14
    d.text((lx, yy), "hatch: contested (red = war)", fill=(220, 220, 220), font=font); yy += 14
    d.text((lx, yy), "circle + number: civ seat (social)", fill=(220, 220, 220), font=font); yy += 22
    d.text((lx, yy), "Systems: danger 1 / 2 / 3", fill=(255, 255, 255), font=font); yy += 14
    for k in (1, 2, 3):
        d.rectangle([lx + (k - 1) * 40, yy, lx + (k - 1) * 40 + 6, yy + 6], fill=DANGER_RGB[k])
        d.text((lx + (k - 1) * 40 + 10, yy - 2), str(k), fill=(220, 220, 220), font=font)
    yy += 14
    d.text((lx, yy), "green ring: Haven, cross: wonder", fill=(220, 220, 220), font=font); yy += 14
    d.text((lx, yy), "circles: rings R1..R7 (R7 dashed: Veil)", fill=(220, 220, 220), font=font); yy += 22
    states = {}
    for v in field.values():
        states[v[4]] = states.get(v[4], 0) + 1
    tot = sum(states.values())
    d.text((lx, yy), "Field share: " + ", ".join("%s %d%%" % (k, round(100 * states.get(k, 0) / tot))
                                               for k in ("core", "march", "fringe", "dead")), fill=(220, 220, 220), font=font)
    yy += 22
    for s in info:
        d.text((lx, yy), s[:52], fill=(180, 180, 190), font=font)
        yy += 13
    img.save(dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 4)
