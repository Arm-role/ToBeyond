"""Verify candidate bytes and preserved base geometry."""
import hashlib,json
from pathlib import Path
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[2]/"assets"
p=root/"flat-vector-derived/gems"
m=json.loads((p/"manifest.json").read_text())
assert len(m["files"])==5
for a in m["files"]:
    raw=(p/f'gem-{a["color"]}.svg').read_bytes()
    assert hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest()==a["git_blob_sha"]
    svg=ET.fromstring(raw)
    base=ET.parse(root/"flat-vector"/f'gem-{a["source"]}.svg').getroot()
    assert svg.attrib==base.attrib
    for i in range(2):
        assert [n.get("d") for n in svg[i].iter()]==[n.get("d") for n in base[i].iter()]
    if a["color"]!="orange":
        assert all(ET.tostring(svg[i])==ET.tostring(base[i]) for i in range(3))
    assert [g.get("id") for g in svg[3:]]==a["markers"]
    assert not any(n.tag.split("}")[-1] in {"image","foreignObject","linearGradient","radialGradient"} for n in svg.iter())
print("TB_GEM_VARIANTS_GEOMETRY_OK 5")
