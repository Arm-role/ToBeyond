"""Validate each derived character group against the approved SVG (geometry, order, pivot)."""
import json, hashlib
from pathlib import Path
import xml.etree.ElementTree as ET
root = Path(__file__).resolve().parents[2]
manifest = json.loads((root / "assets/flat-vector-derived/characters/manifest.json").read_text())
for side, data in manifest["characters"].items():
    raw = (root / data["source"]).read_bytes()
    assert hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest() == data["git_blob_sha"]
    master = ET.fromstring(raw)
    assert len(master) == 1
    assert len(master[0]) == len(data["parts"])
    for group, part in zip(master[0], data["parts"]):
        derived = ET.parse(root / part["path"].removeprefix("res://")).getroot()
        assert master.attrib == derived.attrib
        assert master[0].attrib == derived[0].attrib
        assert len(derived[0]) == 1
        assert group.get("id") == part["id"]
        assert ET.tostring(group) == ET.tostring(derived[0][0])
        assert list(map(float, group.get("data-pivot").split())) == part["pivot"]
print("TB_FLAT_CHARACTER_GEOMETRY_OK 21 parts")
