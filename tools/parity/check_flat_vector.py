"""Verify exact approved asset bytes before Godot import (stdlib only)."""
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

root = Path(__file__).resolve().parents[2] / "assets" / "flat-vector"
manifest = json.loads((root / "manifest.json").read_text())
assets = manifest["assets"]
assert len(assets) == 43
assert {a["name"] for a in assets} == {p.name for p in root.glob("*.svg")}
for a in assets:
    p = root / a["name"]
    data = p.read_bytes()
    assert len(data) == a["bytes"], p
    assert hashlib.sha256(data).hexdigest() == a["sha256"], p
    assert hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() == a["git_blob_sha"], p
    svg = ET.fromstring(data)
    assert svg.tag == "{http://www.w3.org/2000/svg}svg", p
    assert svg.get("width") == a["width"] and svg.get("height") == a["height"], p
    assert not any(e.tag.split("}")[-1] in {"image", "foreignObject", "linearGradient", "radialGradient"} for e in svg.iter()), p
print(f"TB_FLAT_VECTOR_HASH_OK assets={len(assets)}")
