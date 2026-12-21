"""Verify the packaged mask bytes independently of the terrain generator."""
import json
import struct
from math import floor
from pathlib import Path


def check_borders(data, zones):
    maps = [1411, 1412, 1413, *range(1416, 1453), 2482, 2521, 2548, 2652]
    assert set(data) == {f"Fog-{i}.tga" for i in maps} | {"Reveal.tga"}
    alpha = {}
    for name, raw in data.items():
        size = 64 if name == "Reveal.tga" else 256
        assert raw[:18] == struct.pack("<BBB9xHHBB", 0, 0, 2, size, size, 32, 8), name
        assert len(raw) == 18 + size * size * 4, name
        assert all(raw[i::4] == b"\xff" * (size * size) for i in (18, 19, 20)), name
        # TGA starts at bottom left. Map coordinates start at top left.
        a = raw[21::4]
        rows = [a[i:i+size] for i in range(0, len(a), size)][::-1]
        alpha[name] = rows
        assert min(a) == 0 and max(a) == 255, name
        for line in (*rows, *zip(*rows)):
            assert all(abs(x-y) < 128 for x, y in zip(line, line[1:])), name

    # Check every texel against the original coverage runs. All four edges
    # of its bilinear footprint must stay inside the selected map's cells.
    source = Path(__file__).resolve().parents[1] / "scripts" / "zone_rows.json"
    grid = json.loads(source.read_text())
    for map_id in maps:
        zone = zones[map_id]
        rows = grid[str(map_id)]
        x0,y0 = 512-zone.west*.03,512-zone.north*.03
        left, top = floor(x0)-6, floor(y0)-6
        dx,dy = (zone.west-zone.east)*.03/256, (zone.north-zone.south)*.03/256
        for j,line in enumerate(alpha[f"Fog-{map_id}.tga"]):
            y = y0-top+(j+.5)*dy
            for k in range(floor(y-dy), floor(y+dy)+1):
                runs = rows[k]
                idx = 0
                for i,value in enumerate(line):
                    if not value:
                        continue
                    x = x0-left+(i+.5)*dx
                    while idx < len(runs) and runs[idx+1] <= x:
                        idx += 2
                    assert idx < len(runs) and runs[idx] <= x-dx and x+dx <= runs[idx+1], (map_id,i,j)

    # Cross the photographed borders from colored neighbor to fogged interior.
    # These traces also catch flipped maps and accidental mask inversion.
    traces = [
        [alpha["Fog-1418.tga"][y][206] for y in range(40, 75)],  # north of Camp Kosh
        alpha["Fog-1427.tga"][125][212:183:-1],                 # east of Dustfire Valley
        [alpha["Fog-1428.tga"][y][226] for y in range(32, 65)],  # north of Terror Wing Path
    ]
    for trace in traces:
        assert trace[0] == 0 and trace[-1] == 255, trace
        assert all(0 <= y-x <= 40 for x, y in zip(trace, trace[1:])), trace
        assert sum(20 < a < 235 for a in trace) >= 8, trace

    # Each exploration piece has a transparent rim and opaque center.
    reveal = alpha["Reveal.tga"]
    assert not any(reveal[0] + reveal[-1])
    assert all(row[0] == row[-1] == 0 for row in reveal)
    assert all(min(row[4:-4]) == 255 for row in reveal[4:-4])
