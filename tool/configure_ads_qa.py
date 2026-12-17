"""Sample SDK identity only; no production advertising configuration."""
from pathlib import Path
import os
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

# Only the disposable offline navigation job generates this debug overlay.
# No production, ARM64 QA or release manifest is adjusted. The linked SDKs
# are still present: this variant proves navigation only, never Data Safety.
if os.environ.get("COOKING_EMULATOR_OFFLINE") == "1":
    expected = "riccardopinato/CookingAnime/.github/workflows/android-emulator-acceptance.yml"
    if os.environ.get("GITHUB_WORKFLOW_REF", "").partition("@")[0] != expected:
        raise ValueError("Offline overlay requires the dedicated emulator workflow")
    tools = "http://schemas.android.com/tools"
    ET.register_namespace("tools", tools)
    overlay = Path("android/app/src/debug/AndroidManifest.xml")
    debug = ET.parse(overlay)
    for permission in ("com.android.vending.BILLING", "com.google.android.gms.permission.AD_ID"):
        attr = {f"{{{ANDROID}}}name": permission, f"{{{tools}}}node": "remove"}
        found = [n for n in debug.findall("uses-permission")
                 if n.get(f"{{{ANDROID}}}name") == permission]
        if any(n.get(f"{{{ANDROID}}}name") == permission for n in tree.findall("uses-permission")) \
                or (found and (len(found) != 1 or found[0].attrib != attr)):
            raise ValueError(f"Refusing to mask explicit permission: {permission}")
        if not found:
            ET.SubElement(debug.getroot(), "uses-permission", attr)
    debug.write(overlay, encoding="utf-8", xml_declaration=True)
