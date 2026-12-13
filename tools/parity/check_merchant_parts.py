import hashlib,json
import xml.etree.ElementTree as ET
from pathlib import Path
p=Path(__file__).resolve().parents[2]/"assets/flat-vector-derived/merchant"
m=json.loads((p/"manifest.json").read_text())
raw=(p/"merchant-master.svg").read_bytes()
assert hashlib.sha256(raw).hexdigest()==m["sha256"]
base=ET.fromstring(raw)
assert len(base[0])==len(m["parts"])==19
for g,part in zip(base[0],m["parts"]):
    d=ET.parse(p/(part["id"]+".svg")).getroot()
    assert base.attrib==d.attrib and base[0].attrib==d[0].attrib
    assert len(d[0])==1 and ET.tostring(g)==ET.tostring(d[0][0])
    assert list(map(float,g.get("data-pivot").split()))==part["pivot"]
print("TB_MERCHANT_GEOMETRY_OK 19 exact groups")
