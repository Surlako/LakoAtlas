"""Compile the hand-traced outlines into white alpha masks. No game art is used."""
from math import sin, sqrt
from borders import mask


def outline(spec, size=128):
    feather = spec[7]
    flat = [spec[8][i] for i in range(1, len(spec[8])+1)]
    assert len(flat) >= 6 and len(flat) % 2 == 0 and feather > 0
    xs, ys = flat[::2], flat[1::2]
    # The same 1.4x margin as Repairs.lua. Keep the texture edge transparent.
    pad = feather * 1.4
    left, top = min(xs) - pad, min(ys) - pad
    dx = (max(xs) + pad - left) / size
    dy = (max(ys) + pad - top) / size
    edges = []
    for i, (x, y) in enumerate(zip(xs, ys)):
        u, v = xs[i-1] - x, ys[i-1] - y
        assert u or v
        edges.append((x, y, u, v, 1 / (u*u + v*v)))
    alpha = bytearray(size*size)
    # A signed distance softens the actual contour, not its bounding box.
    # Slight variations along the line avoid stamping smooth geometric arcs.
    for j in range(1, size-1):
        y = top + (j+.5)*dy
        row = []
        crossings = []
        for ax, ay, u, v, inv in edges:
            if (ay > y) != (ay+v > y):
                crossings.append(ax+(y-ay)*u/v)
            if min(ay,ay+v)-pad < y < max(ay,ay+v)+pad:
                row.append((ax,y-ay,u,v,inv))
        for i in range(1, size-1):
            x = left + (i+.5)*dx
            inside = sum(x < a for a in crossings) % 2
            distance = pad*pad
            for ax, oy, u, v, inv in row:
                ox = x-ax
                t = (ox*u + oy*v)*inv
                t = 0 if t < 0 else 1 if t > 1 else t
                a, b = ox-u*t, oy-v*t
                d = a*a + b*b
                if d < distance:
                    distance = d
            value = (1 if inside else -1)*sqrt(distance)/feather
            value += .13*sin(.051*x+.074*y) + .08*sin(.104*x-.047*y) + .04*sin(.17*x+.15*y)
            t = max(0, min(1, .5 + .5*value))
            alpha[j*size+i] = round(255*t*t*(3-2*t))
    assert max(alpha) > 160 and any(0 < a < 160 for a in alpha)
    assert not any(alpha[:size]+alpha[-size:]+alpha[::size]+alpha[size-1::size])
    return mask(size, alpha)


def repair_masks(ns):
    assert len(ns.repairViews)==len(ns.repairRegions)==28
    for group in range(1, 29):
        view = ns.repairViews[group]
        zone = ns.zones[view[1]]
        pieces = ns.repairRegions[group]
        assert 1 <= len(pieces) <= 6
        for index in range(1, len(pieces)+1):
            data = pieces[index]
            assert ns.terrainIDs[zone.world][64*data[1]+data[2]]
            assert all(0 <= data[i] <= 1 for i in range(3, 7))
            assert data[3] != data[5] and data[4] != data[6]
            yield f"{group}-{index}.tga", outline(data)
