"""Verify the packaged mask bytes independently of the terrain generator."""
import struct


def check_borders(data):
    maps = [1411, 1412, 1413, *range(1416, 1453), 2482, 2521, 2548, 2652]
    assert set(data) == {f"{i}.tga" for i in maps} | {"Reveal.tga"}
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

    # Cross the photographed borders from gray neighbor to colored interior.
    # These traces also catch flipped maps and accidental mask inversion.
    traces = [
        [alpha["1418.tga"][y][206] for y in range(40, 75)],  # north of Camp Kosh
        alpha["1427.tga"][125][212:183:-1],                 # east of Dustfire Valley
        [alpha["1428.tga"][y][226] for y in range(32, 65)],  # north of Terror Wing Path
    ]
    for trace in traces:
        assert trace[0] == 255 and trace[-1] == 0, trace
        assert all(0 <= x-y <= 40 for x, y in zip(trace, trace[1:])), trace
        assert sum(20 < a < 235 for a in trace) >= 8, trace

    # Each exploration piece has a transparent rim and opaque center.
    reveal = alpha["Reveal.tga"]
    assert not any(reveal[0] + reveal[-1])
    assert all(row[0] == row[-1] == 0 for row in reveal)
    assert all(min(row[4:-4]) == 255 for row in reveal[4:-4])
