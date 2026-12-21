"""Generate alpha-only WoW masks at build time. No game images are read.

zone_rows.json comes from TerrainWorldMap's Data_Forever/mapdata_area_grid.lua
and mapdata_continents.lua at 90b5187 (MIT, see LICENSE-TerrainWorldMap.txt).
Each row lists half-open [first, end) column pairs in geographic 100/3 yard
cells, including a six-cell margin on all sides. Cells use Twm_areazones,
including the four surface capitals on their parent exploration maps.
"""
import json
from math import floor, sqrt
from pathlib import Path
import struct

SIZE = 256
MARGIN = 6


def mask(size, opacity):
    """Uncompressed, white 32-bit TGA with a conventional bottom-left origin."""
    header = struct.pack("<BBB9xHHBB", 0, 0, 2, size, size, 32, 8)
    pixels = bytearray(b'\xff' * (4 * size * size))
    for y in range(size):
        offset = (size - y - 1) * size * 4
        pixels[offset+3:offset+4*size:4] = opacity[y*size:(y+1)*size]
    return header + pixels


def boundary(zone, rows):
    """Distance to the nearest outside cell, with the entire fade inside."""
    x0, x1, y0, y1 = [512 - v * .03 for v in
                      (zone.west, zone.east, zone.north, zone.south)]
    left, top = floor(x0) - MARGIN, floor(y0) - MARGIN
    assert len(rows) == floor(y1) + MARGIN + 1 - top
    assert all(len(r) % 2 == 0 and r == sorted(set(r)) for r in rows)

    dx, dy = (x1-x0)/SIZE, (y1-y0)/SIZE
    fade = max(3.2, 3.1*max(dx,dy))
    assert fade+max(dx,dy) < MARGIN

    # A bilinear sample can reach one texel in either direction. Keep the
    # whole footprint inside a zone run before giving the texel any opacity.
    xs = [x0-left + (i+.5)*dx for i in range(SIZE)]
    horizontal = []
    for row in rows:
        distances = [0.0]*SIZE
        for a,b in zip(row[::2], row[1::2]):
            for i,x in enumerate(xs):
                if a+dx < x < b-dx:
                    distances[i] = (min(x-a, b-x)-dx)**2
        horizontal.append(distances)

    # Intersect distances from nearby rows to round the corners of the
    # terrain cells. Empty rows count as entirely outside the selected zone.
    opacity = bytearray()
    for j in range(SIZE):
        y = y0-top + (j+.5)*dy
        nearest = [fade*fade]*SIZE
        for k in range(floor(y-dy-fade), floor(y+dy+fade)+1):
            vertical = max(0, k-y-dy, y-dy-k-1)**2
            nearest = [min(d, u+vertical) for d,u in zip(nearest,horizontal[k])]
        for squared in nearest:
            t = sqrt(squared)/fade
            opacity.append(round(255*t*t*(3-2*t)))
    return opacity


def masks(ns):
    data = json.loads(Path(__file__).with_name("zone_rows.json").read_text())
    assert set(map(int,data)) == set(ns.areas.keys())
    for key,rows in data.items():
        alpha = boundary(ns.zones[int(key)],rows)
        assert min(alpha)==0 and max(alpha)==255
        # Use a distinct name so old inverse masks cannot shade neighbors.
        yield "Fog-"+key+".tga", mask(SIZE,alpha)

    # Ease any abrupt cuts where the client's individual reveal texture ends.
    # Use one ramp per whole piece, never at the seams of its 256px tiles.
    size = 64
    ramp = []
    for i in range(size):
        t = min(1, min(i, size-1-i)/4)
        ramp.append(t*t*(3-2*t))
    yield "Reveal.tga", mask(size, bytes(round(255*x*y) for y in ramp for x in ramp))
