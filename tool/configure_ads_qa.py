"""Sample SDK identity only; no production advertising configuration."""
from pathlib import Path
import plistlib
import xml.etree.ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID)
manifest = Path("android/app/src/main/AndroidManifest.xml")
tree = ET.parse(manifest)
app = tree.getroot().find("application")
assert app is not None
for name, value in {
    "com.google.android.gms.ads.APPLICATION_ID": "ca-app-pub-3940256099942544~3347511713",
    "com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT": "true",
}.items():
    matches = [node for node in app.findall("meta-data")
               if node.get(f"{{{ANDROID}}}name") == name]
    assert len(matches) <= 1
    node = matches[0] if matches else ET.SubElement(app, "meta-data")
    node.set(f"{{{ANDROID}}}name", name)
    node.set(f"{{{ANDROID}}}value", value)
tree.write(manifest, encoding="utf-8", xml_declaration=True)

ios = Path("ios/Runner/Info.plist")
with ios.open("rb") as stream:
    data = plistlib.load(stream)
data["GADApplicationIdentifier"] = "ca-app-pub-3940256099942544~1458002511"
data["GADDelayAppMeasurementInit"] = True
with ios.open("wb") as stream:
    plistlib.dump(data, stream, sort_keys=False)
