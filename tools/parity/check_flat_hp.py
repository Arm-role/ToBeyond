"""Verify HP derivative geometry exactly matches the approved groups."""
from pathlib import Path
import xml.etree.ElementTree as ET
root = Path(__file__).resolve().parents[2] / "assets"
for side in ("hero", "enemy"):
    master = ET.parse(root / "flat-vector" / f"{side}-hp.svg").getroot()
    track = ET.parse(root / "flat-vector-derived" / f"{side}-hp-track.svg").getroot()
    fill = ET.parse(root / "flat-vector-derived" / f"{side}-hp-fill.svg").getroot()
    assert master.attrib == track.attrib == fill.attrib
    assert [ET.tostring(g) for g in master] == [ET.tostring(g) for g in track] + [ET.tostring(g) for g in fill]
    assert [g.get("id") for g in fill] == ["fill"]
print("TB_FLAT_HP_DERIVATION_OK")
