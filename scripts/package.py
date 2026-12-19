"""Validate the addon and build a deterministic WoW Forever release for WowUp."""
import hashlib
import json
from pathlib import Path
import re
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from lupa.lua51 import LuaRuntime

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
for entry in entries:
    path = folder / entry
    assert path.resolve().is_relative_to(folder) and path.is_file()
    chunk = lua.compile(path.read_text(encoding="utf-8"), name=entry)
    if entry in ("Data/Terrain.lua", "Data/Areas.lua", "Geography.lua"):
        chunk("LakoAtlas", ns)
assert len(list(ns.zones.keys())) >= 48
for map_id, zone in ns.zones.items():
    tiles = ns.GetTiles(map_id)
    assert len(tiles) and (zone.city or len(ns.areas[map_id]))
    for tile in tiles.values():
        assert tile.id > 0 and tile.w > 0 and tile.h > 0
        assert 0 <= tile.x < tile.x + tile.w <= 1.000001
        assert 0 <= tile.y < tile.y + tile.h <= 1.000001
        assert 0 <= tile.u0 < tile.u1 <= 1 and 0 <= tile.v0 < tile.v1 <= 1
assert all(len(ns.GetTiles(m)) == 0 for m in (947, 1414, 1415))

dist = root / "dist"
dist.mkdir(exist_ok=True)
asset = dist / f"LakoAtlas-v{version}-forever.zip"
files = [toc, folder / "LICENSE-OpenMap.txt", folder / "README.md"]
files += [folder / entry for entry in entries]
with ZipFile(asset, "w") as archive:
    for path in sorted(files):
        name = path.relative_to(root).as_posix()
        info = ZipInfo(name, (2026, 1, 1, 0, 0, 0))
        info.external_attr = 0o100644 << 16
        archive.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
with ZipFile(asset) as archive:
    assert archive.testzip() is None
    assert "LakoAtlas/LakoAtlas.toc" in archive.namelist()
    assert len(archive.namelist()) == len(set(n.casefold() for n in archive.namelist()))
    for name in archive.namelist():
        assert name.startswith("LakoAtlas/") and archive.read(name) == (root / name).read_bytes()

metadata = {"releases": [{"filename": asset.name, "nolib": False,
             "metadata": [{"flavor": "forever", "interface": int(interface)}]}]}
(dist / "release.json").write_text(json.dumps(metadata, indent=2) + "\n")
(dist / "tag.txt").write_text("v" + version + "\n")
print(asset.name, hashlib.sha256(asset.read_bytes()).hexdigest())
