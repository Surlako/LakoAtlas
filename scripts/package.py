"""Validate the addon and build a deterministic WoW Forever release for WowUp."""
import hashlib
import json
import math
from pathlib import Path
import re
import runpy
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from lupa.lua51 import LuaRuntime
from borders import masks
from repairs import repair_masks

root = Path(__file__).resolve().parents[1]
folder = root / "LakoAtlas"
toc = folder / "LakoAtlas.toc"
source = toc.read_text(encoding="utf-8-sig")
version, = re.findall(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$", source, re.M)
interface, = re.findall(r"^## Interface: ([0-9]+)$", source, re.M)
assert interface == "16001", "Check WoW Forever interface version"
entries = [line.strip().replace("\\", "/") for line in source.splitlines()
           if line.strip() and not line.startswith("#")]
assert len(entries) == len(set(entries))
assert set(entries) == {p.relative_to(folder).as_posix() for p in folder.rglob("*.lua")}

lua = LuaRuntime()
ns = lua.table()
modules = lua.table()
for entry in entries:
    path = folder / entry
    assert path.resolve().is_relative_to(folder) and path.is_file()
    chunk = lua.compile(path.read_text(encoding="utf-8"), name=entry)
    modules[entry] = chunk
    if entry in ("Data/Terrain.lua", "Data/Cities.lua", "Data/Areas.lua", "Geography.lua", "Data/Repairs.lua", "Repairs.lua"):
        chunk("LakoAtlas", ns)
assert len(list(ns.zones.keys())) >= 50
assert set(ns.cityTiles.keys()) == set(range(1453, 1459))
for map_id, zone in ns.zones.items():
    tiles = ns.GetTiles(map_id)
    assert bool(len(tiles)) == (not zone.interior)
    if zone.city:
        assert len(ns.cityTiles[map_id]) and ns.areas[map_id] is None
        ratio = (zone.west-zone.east) / (zone.north-zone.south)
        for tile in ns.cityTiles[map_id].values():
            assert tile.id > 0 and tile.w > 0 and tile.h > 0
            assert tile.level in range(32)
            # Rotated buildings can extend beyond the clipped city map.
            c, s = abs(math.cos(tile.rotation)), abs(math.sin(tile.rotation))
            rx = (tile.w*c + tile.h*s/ratio)/2
            ry = (tile.h*c + tile.w*s*ratio)/2
            assert -rx < tile.x + tile.w/2 < 1+rx
            assert -ry < tile.y + tile.h/2 < 1+ry
    else:
        assert len(ns.areas[map_id])
    for tile in tiles.values():
        assert tile.id > 0 and tile.w > 0 and tile.h > 0
        assert 0 <= tile.x < tile.x + tile.w <= 1.000001
        assert 0 <= tile.y < tile.y + tile.h <= 1.000001
        assert 0 <= tile.u0 < tile.u1 <= 1 and 0 <= tile.v0 < tile.v1 <= 1
assert all(len(ns.GetTiles(m)) == 0 for m in (947, 1414, 1415))
for filename in ("render.lua", "social.lua", "follow.lua", "zoom.lua", "controls.lua", "waypoint.lua", "art_retry.lua", "combat.lua"):
    test = root / "tests" / filename
    lua.compile(test.read_text(encoding="utf-8"), name=test.name)(ns, modules)

dist = root / "dist"
dist.mkdir(exist_ok=True)
asset = dist / f"LakoAtlas-v{version}-forever.zip"
files = [toc, folder / "LICENSE-OpenMap.txt", folder / "LICENSE-TerrainWorldMap.txt",
         folder / "README.md"]
files += [folder / entry for entry in entries]
contents = {p.relative_to(root).as_posix():p.read_bytes() for p in files}
for name, raw in masks(ns):
    contents["LakoAtlas/Boundaries/" + name] = raw
for name, raw in repair_masks(ns):
    contents["LakoAtlas/Repairs/" + name] = raw
with ZipFile(asset, "w") as archive:
    for name in sorted(contents):
        info = ZipInfo(name, (2026, 1, 1, 0, 0, 0))
        info.external_attr = 0o100644 << 16
        archive.writestr(info, contents[name], compress_type=ZIP_DEFLATED, compresslevel=9)
with ZipFile(asset) as archive:
    assert archive.testzip() is None
    assert "LakoAtlas/LakoAtlas.toc" in archive.namelist()
    assert len(archive.namelist()) == len(set(n.casefold() for n in archive.namelist()))
    for name in archive.namelist():
        assert name.startswith("LakoAtlas/") and archive.read(name) == contents[name]
    check = runpy.run_path(str(root / "tests" / "borders.py"))["check_borders"]
    check({Path(name).name:archive.read(name) for name in archive.namelist()
           if name.startswith("LakoAtlas/Boundaries/")}, ns.zones)

metadata = {"releases": [{"filename": asset.name, "nolib": False,
             "metadata": [{"flavor": "forever", "interface": int(interface)}]}]}
(dist / "release.json").write_text(json.dumps(metadata, indent=2) + "\n")
(dist / "tag.txt").write_text("v" + version + "\n")
print(asset.name, hashlib.sha256(asset.read_bytes()).hexdigest())
