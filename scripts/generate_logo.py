"""
Generate a flat 512x512 PNG logo for SpellFlavor ("SF" on a bubbling cauldron).
Uses only the Python standard library (math, struct, zlib) with analytical SDF anti-aliasing.

Usage:
    python scripts/generate_logo.py
"""

import math
import os
import struct
import zlib

WIDTH = 512
HEIGHT = 512


def clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(edge0, edge1, x):
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def blend(dst, src, alpha):
    if alpha <= 0.0:
        return dst
    if alpha >= 1.0:
        return src
    inv = 1.0 - alpha
    return (
        dst[0] * inv + src[0] * alpha,
        dst[1] * inv + src[1] * alpha,
        dst[2] * inv + src[2] * alpha,
    )


def sdf_circle(px, py, cx, cy, r):
    return math.hypot(px - cx, py - cy) - r


def sdf_segment(px, py, ax, ay, bx, by, r):
    pax = px - ax
    pay = py - ay
    bax = bx - ax
    bay = by - ay
    denom = bax * bax + bay * bay
    h = clamp((pax * bax + pay * bay) / denom, 0.0, 1.0) if denom > 0.0 else 0.0
    return math.hypot(pax - bax * h, pay - bay * h) - r


def sdf_rounded_box(px, py, cx, cy, hx, hy, r):
    qx = abs(px - cx) - hx + r
    qy = abs(py - cy) - hy + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def sdf_arc(px, py, cx, cy, r, start_deg, end_deg, thickness):
    """Exact SDF to a circular arc swept counter-clockwise in screen coords (y-down) from start_deg to end_deg."""
    dx = px - cx
    dy = py - cy
    # Convert start/end to radians and center arc on +x axis by rotating
    a0 = math.radians(start_deg)
    a1 = math.radians(end_deg)
    mid = 0.5 * (a0 + a1)
    half = 0.5 * abs(a1 - a0)

    cm = math.cos(-mid)
    sm = math.sin(-mid)
    rx = dx * cm - dy * sm
    ry = abs(dx * sm + dy * cm)

    sc_x = math.cos(half)
    sc_y = math.sin(half)

    # If point is inside angular wedge, distance is radial; else distance to endpoint
    if sc_x * ry > sc_y * rx:
        return math.hypot(rx - r * sc_x, ry - r * sc_y) - thickness
    return abs(math.hypot(rx, ry) - r) - thickness


def sdf_sparkle(px, py, cx, cy, size):
    """Crisp flat 4-point star SDF."""
    dx = abs(px - cx)
    dy = abs(py - cy)
    # Four-point astroid-like star via two thin rotated diamonds/capsules
    d1 = math.hypot(dx * 2.6, dy) - size
    d2 = math.hypot(dx, dy * 2.6) - size
    return min(d1, d2) / 1.4


def sdf_sf_letters(px, py):
    """Bold geometric 'SF' monogram centered around (256, 336)."""
    t = 12.5
    # 'S' centered at x = 202: two tangent circular arcs (r = 28) joined at (202, 336)
    # Top arc: from -32 deg (upper-right tip) counter-clockwise through -90 (top) & -180 (left) to -270 (+90, center)
    d_s_top = sdf_arc(px, py, 202.0, 308.0, 28.0, -270.0, -32.0, t)
    # Bottom arc: from -90 deg (center) clockwise through 0 (right) & +90 (bottom) to +148 (lower-left tip)
    d_s_bot = sdf_arc(px, py, 202.0, 364.0, 28.0, -90.0, 148.0, t)
    d_s = min(d_s_top, d_s_bot)

    # 'F' from x = 278..338, y = 280..392
    d_f_stem = sdf_segment(px, py, 278.0, 280.0, 278.0, 392.0, t)
    d_f_top = sdf_segment(px, py, 278.0, 280.0, 336.0, 280.0, t)
    d_f_mid = sdf_segment(px, py, 278.0, 336.0, 324.0, 336.0, t)
    d_f = min(d_f_stem, d_f_top, d_f_mid)

    return min(d_s, d_f)


def coverage(d):
    """Convert signed distance (pixels) to anti-aliased alpha in [0, 1]."""
    return clamp(0.5 - d * 0.85, 0.0, 1.0)


def render_pixel(x, y):
    # Flat midnight-indigo background with subtle flat radial glow
    bg_outer = (25.0, 20.0, 48.0)     # #191430
    bg_inner = (46.0, 36.0, 88.0)     # #2E2458
    dist_center = math.hypot(x - 256.0, y - 270.0)
    glow_t = 1.0 - smoothstep(40.0, 290.0, dist_center)
    col = blend(bg_outer, bg_inner, glow_t)

    # Subtle flat arcane halo circle behind cauldron
    d_halo = sdf_circle(x, y, 256.0, 276.0, 198.0)
    col = blend(col, (56.0, 45.0, 106.0), coverage(d_halo) * 0.35)

    # 1. Potion surface mounds peeking over cauldron lip (behind the rim)
    potion_mounds = [
        (178.0, 202.0, 24.0),
        (216.0, 194.0, 32.0),
        (258.0, 190.0, 34.0),
        (300.0, 195.0, 30.0),
        (336.0, 202.0, 22.0),
    ]
    d_potion = 1e9
    for cx, cy, r in potion_mounds:
        d_potion = min(d_potion, sdf_circle(x, y, cx, cy, r))
    # Clip potion to above cauldron rim centerline
    d_potion = max(d_potion, y - 220.0)
    col = blend(col, (48.0, 228.0, 174.0), coverage(d_potion))

    # Brighter flat inner highlight on potion crest
    d_potion_hi = min(
        sdf_circle(x, y, 214.0, 190.0, 16.0),
        sdf_circle(x, y, 258.0, 185.0, 18.0),
        sdf_circle(x, y, 298.0, 191.0, 14.0),
    )
    d_potion_hi = max(d_potion_hi, y - 208.0)
    col = blend(col, (120.0, 250.0, 210.0), coverage(d_potion_hi) * 0.65)

    # 2. Cauldron side handles (behind belly)
    d_handle_l = abs(sdf_circle(x, y, 120.0, 286.0, 24.0)) - 9.0
    d_handle_r = abs(sdf_circle(x, y, 392.0, 286.0, 24.0)) - 9.0
    d_handles = min(d_handle_l, d_handle_r)
    col = blend(col, (62.0, 70.0, 94.0), coverage(d_handles))

    # 3. Cauldron feet (behind belly)
    d_foot_l = sdf_segment(x, y, 184.0, 424.0, 160.0, 462.0, 15.0)
    d_foot_r = sdf_segment(x, y, 328.0, 424.0, 352.0, 462.0, 15.0)
    d_feet = min(d_foot_l, d_foot_r)
    col = blend(col, (34.0, 38.0, 54.0), coverage(d_feet))

    # 4. Cauldron belly (flat dark iron pot, clipped at top rim y = 224)
    d_body = max(sdf_circle(x, y, 256.0, 316.0, 140.0), 224.0 - y)
    col = blend(col, (46.0, 52.0, 72.0), coverage(d_body))

    # Flat cel-shaded highlight crescent on left side of belly
    d_hi_crescent = max(d_body, -sdf_circle(x, y, 282.0, 332.0, 136.0))
    col = blend(col, (64.0, 72.0, 98.0), coverage(d_hi_crescent) * 0.75)

    # Flat cel-shaded shadow band along bottom-right of belly
    d_sh_crescent = max(d_body, -sdf_circle(x, y, 232.0, 290.0, 140.0))
    col = blend(col, (32.0, 36.0, 52.0), coverage(d_sh_crescent) * 0.7)

    # Subtle shadow right beneath rim lip
    d_under_rim = max(d_body, sdf_rounded_box(x, y, 256.0, 244.0, 130.0, 7.0, 3.0))
    col = blend(col, (26.0, 30.0, 44.0), coverage(d_under_rim) * 0.65)

    # 5. Cauldron rim lip
    d_rim = sdf_segment(x, y, 136.0, 224.0, 376.0, 224.0, 17.0)
    col = blend(col, (76.0, 86.0, 114.0), coverage(d_rim))
    # Top highlight strip on rim
    d_rim_hi = max(d_rim, y - 220.0)
    col = blend(col, (100.0, 112.0, 146.0), coverage(d_rim_hi) * 0.65)

    # 6. Rising flavor bubbles & sparkles
    bubbles = [
        (214.0, 134.0, 21.0, (56.0, 232.0, 176.0), (168.0, 255.0, 227.0)),
        (278.0, 106.0, 27.0, (76.0, 239.0, 192.0), (196.0, 255.0, 236.0)),
        (332.0, 146.0, 15.0, (167.0, 139.0, 250.0), (221.0, 214.0, 254.0)),
        (174.0, 154.0, 12.0, (167.0, 139.0, 250.0), (221.0, 214.0, 254.0)),
        (242.0, 64.0, 12.0, (255.0, 209.0, 102.0), (255.0, 240.0, 186.0)),
    ]
    for bx, by, br, bcol, hcol in bubbles:
        db = sdf_circle(x, y, bx, by, br)
        col = blend(col, bcol, coverage(db))
        dh = sdf_circle(x, y, bx - br * 0.30, by - br * 0.30, br * 0.28)
        col = blend(col, hcol, coverage(dh) * 0.85)

    # Flat gold magic sparkles
    for sx, sy, ssz in [(156.0, 100.0, 18.0), (356.0, 94.0, 15.0), (308.0, 58.0, 11.0)]:
        ds = sdf_sparkle(x, y, sx, sy, ssz)
        col = blend(col, (255.0, 209.0, 102.0), coverage(ds))

    # 7. Bold flat "SF" monogram on cauldron belly (with crisp flat shadow)
    d_sf_shadow = sdf_sf_letters(x - 4.0, y - 6.0)
    col = blend(col, (20.0, 23.0, 34.0), coverage(d_sf_shadow) * 0.75)

    d_sf = sdf_sf_letters(x, y)
    col = blend(col, (255.0, 209.0, 102.0), coverage(d_sf))

    return (
        int(clamp(col[0] + 0.5, 0, 255)),
        int(clamp(col[1] + 0.5, 0, 255)),
        int(clamp(col[2] + 0.5, 0, 255)),
    )


def write_png(path, width, height, rgb_rows):
    def make_chunk(chunk_type, data):
        chunk = chunk_type + data
        return struct.pack(">I", len(data)) + chunk + struct.pack(">I", zlib.crc32(chunk) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    raw = bytearray()
    for row in rgb_rows:
        raw.append(0)  # Filter type 0 (None)
        raw.extend(row)

    compressed = zlib.compress(bytes(raw), level=9)
    png = b"\x89PNG\r\n\x1a\n"
    png += make_chunk(b"IHDR", ihdr)
    png += make_chunk(b"IDAT", compressed)
    png += make_chunk(b"IEND", b"")

    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_path = os.path.join(repo_root, "assets", "logo.png")

    rows = []
    for y in range(HEIGHT):
        row = bytearray(WIDTH * 3)
        py = y + 0.5
        offset = 0
        for x in range(WIDTH):
            r, g, b = render_pixel(x + 0.5, py)
            row[offset] = r
            row[offset + 1] = g
            row[offset + 2] = b
            offset += 3
        rows.append(row)

    write_png(out_path, WIDTH, HEIGHT, rows)
    print(f"Generated {out_path} ({WIDTH}x{HEIGHT})")


if __name__ == "__main__":
    main()
