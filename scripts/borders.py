"""Generate alpha-only WoW masks at build time. No game images are read.

zone_rows.json comes from TerrainWorldMap's Data_Forever/mapdata_area_grid.lua
and mapdata_continents.lua at 90b5187 (MIT, see LICENSE-TerrainWorldMap.txt).
Each row lists half-open [first, end) column pairs in geographic 100/3 yard
cells, including a six-cell margin on all sides. Cells use Twm_areazones,
including the four surface capitals on their parent exploration maps.
"""
import json
from math import erf, floor, sin, sqrt
from pathlib import Path
import struct

SIZE = 256
MARGIN = 6
# One standard deviation in terrain cells. The 10–90% fade is about 80 yards.
SIGMA = 0.96


def mask(size, opacity):
    """Uncompressed, white 32-bit TGA with a conventional bottom-left origin."""
    header = struct.pack("<BBB9xHHBB", 0, 0, 2, size, size, 32, 8)
    pixels = bytearray(b'\xff' * (4 * size * size))
    for y in range(size):
        offset = (size - y - 1) * size * 4
        pixels[offset+3:offset+4*size:4] = opacity[y*size:(y+1)*size]
    return header + pixels


def boundary(zone, rows):
    # Work in world coordinates through the blur. A shared geographic border
    # should have the same location and fade width on both sides, at any zoom.
    x0, x1, y0, y1 = [512 - v * .03 for v in
                      (zone.west, zone.east, zone.north, zone.south)]
    left, top = floor(x0) - MARGIN, floor(y0) - MARGIN
    assert len(rows) == floor(y1) + MARGIN + 1 - top
    assert all(len(r) % 2 == 0 and r == sorted(set(r)) for r in rows)

    # Integrate each run along X and then sum neighboring rows along Y.
    # Cache the horizontal integral on a quarter-cell grid. This removes
    # the 33-yard stair steps without painting individual region rectangles.
    scale = SIGMA * sqrt(2)
    def cdf(x):
        return 0.5 + 0.5 * erf(x / scale)
    nx = (floor(x1) + MARGIN + 1 - left) * 4 + 1
    edges = {k: [cdf(i/4 - k) for i in range(nx)] for r in rows for k in r}
    field = []
    for r in rows:
        line = [0.0] * nx
        for a,b in zip(r[::2], r[1::2]):
            line = [t+u-v for t,u,v in zip(line, edges[a], edges[b])]
        field.append(line)

    # A gentle variation along long, straight cell boundaries keeps the fade
    # from looking like a ruler line. Shared world coordinates keep the two
    # sides aligned. Displacement is at most 0.42 cells (14 yards) per axis.
    def bend(v):
        return .30 * sin(.51*v) + .12 * sin(1.13*v)
    xs = [x0 + (i+.5)*(x1-x0)/SIZE for i in range(SIZE)]
    ys = [y0 + (i+.5)*(y1-y0)/SIZE for i in range(SIZE)]
    shifts = [bend(x) for x in xs]
    # Precompute the blurred field at 1/4 cell steps vertically too.
    grid = []
    for j in range(len(rows)*4):
        y = j / 4
        line = [0.0] * nx
        for k in range(max(0, floor(y)-4), min(len(rows), floor(y)+5)):
            weight = cdf(y-k) - cdf(y-k-1)
            line = [t+weight*u for t,u in zip(line,field[k])]
        grid.append(line)
    opacity = bytearray()
    for y in ys:
        dx = bend(y) - left
        for x,dy in zip(xs,shifts):
            u,v = (x+dx)*4,(y-top+dy)*4
            i,j = int(u),int(v)
            a,b = grid[j],grid[j+1]
            lo = a[i] + (u-i)*(a[i+1]-a[i])
            hi = b[i] + (u-i)*(b[i+1]-b[i])
            alpha = lo + (v-j)*(hi-lo)
            # Fully opaque interiors and fully gray neighbors beyond the fade.
            opacity.append(max(0,min(255,round((alpha-.01)*255/.98))))
    return opacity


def masks(ns):
    data = json.loads(Path(__file__).with_name("zone_rows.json").read_text())
    assert set(map(int,data)) == set(ns.areas.keys())
    for key,rows in data.items():
        alpha = boundary(ns.zones[int(key)],rows)
        assert min(alpha)==0 and max(alpha)==255
        # A final grayscale overlay uses the inverse of the zone's coverage.
        yield key+".tga", mask(SIZE,bytes(255-a for a in alpha))

    # Ease any abrupt cuts where the client's individual reveal texture ends.
    # Use one ramp per whole piece, never at the seams of its 256px tiles.
    size = 64
    ramp = []
    for i in range(size):
        t = min(1, min(i, size-1-i)/4)
        ramp.append(t*t*(3-2*t))
    yield "Reveal.tga", mask(size, bytes(round(255*x*y) for y in ramp for x in ramp))
