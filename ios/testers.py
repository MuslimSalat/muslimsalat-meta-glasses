#!/usr/bin/env python3
"""Write apps/ios/MuslimSalatGlasses.xcodeproj: the iPhone app plus the Meta glasses module, for testers only.

    python3 -I testers.py developer        # testers switch on Developer Mode in Meta AI; works today
    python3 -I testers.py release-channel  # testers invited in Meta's developer center; needs the link file on muslimsalat.com

The store project (MuslimSalat.xcodeproj) is read, never changed, so the two cannot drift. The result is not committed:
in release-channel mode it holds the Meta client token. Run it again after the store project changes.
"""
import json
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
IOS = HERE.parent.parent / "ios"
SOURCE = IOS / "MuslimSalat.xcodeproj"
OUT = IOS / "MuslimSalatGlasses.xcodeproj"
SETTINGS = HERE.parent / "meta-app.local.properties"
TEAM = "H4VP9ZS9FY"
BUNDLE = "com.muslimsalat.app"
SCHEME = "muslimsalatglasses"

mode = sys.argv[1] if len(sys.argv) > 1 else ""
if mode not in ("developer", "release-channel"):
    sys.exit(__doc__)

if mode == "release-channel":
    values = dict(line.split("=", 1) for line in SETTINGS.read_text().splitlines() if "=" in line and not line.startswith("#"))
    app_id, token, link = values["META_APP_ID"], values["CLIENT_TOKEN"], values["IOS_UNIVERSAL_LINK"]
else:
    app_id, token, link = "0", "0", f"{SCHEME}://"

project = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(SOURCE / "project.pbxproj")]))
objects = project["objects"]
root = objects[project["rootObject"]]


def add(key, value):
    ident = f"C1A55E5{key:017d}"
    assert ident not in objects
    objects[ident] = value
    return ident


target = next(o for o in objects.values() if o.get("isa") == "PBXNativeTarget" and o["name"] == "MuslimSalat")
package = add(1, {"isa": "XCLocalSwiftPackageReference", "relativePath": "../meta-glasses/ios/MuslimSalatGlassesDAT"})
product = add(2, {"isa": "XCSwiftPackageProductDependency", "productName": "GlassesDAT", "package": package})
link_file = add(3, {"isa": "PBXBuildFile", "productRef": product})
sources = add(4, {"isa": "PBXFileSystemSynchronizedRootGroup", "name": "Glasses", "path": "../meta-glasses/ios/PhoneApp",
                  "sourceTree": "<group>"})
root.setdefault("packageReferences", []).append(package)
objects[root["mainGroup"]]["children"].append(sources)
target.setdefault("packageProductDependencies", []).append(product)
target.setdefault("fileSystemSynchronizedGroups", []).append(sources)
frameworks = next(objects[p] for p in target["buildPhases"] if objects[p]["isa"] == "PBXFrameworksBuildPhase")
frameworks.setdefault("files", []).append(link_file)

for config in objects[target["buildConfigurationList"]]["buildConfigurations"]:
    settings = objects[config]["buildSettings"]
    settings["INFOPLIST_FILE"] = f"{OUT.name}/glasses/Info.plist"
    settings["CODE_SIGN_ENTITLEMENTS"] = f"{OUT.name}/glasses/App.entitlements"
    settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "$(inherited) GLASSES"

info = plistlib.loads((IOS / "Config/App-Info.plist").read_bytes())
info["CFBundleURLTypes"] = info.get("CFBundleURLTypes", []) + [
    {"CFBundleTypeRole": "Editor", "CFBundleURLName": BUNDLE, "CFBundleURLSchemes": [SCHEME]}]
info["MWDAT"] = {"AppLinkURLScheme": link, "MetaAppID": app_id, "ClientToken": token, "TeamID": TEAM,
                 "Analytics": {"OptOut": True}}
# Bluetooth LE only: no external-accessory, which would make Apple ask for an MFi number.
for background in ("processing", "bluetooth-central", "bluetooth-peripheral"):
    if background not in info["UIBackgroundModes"]:
        info["UIBackgroundModes"].append(background)
info["NSBluetoothAlwaysUsageDescription"] = "MuslimSalat uses Bluetooth to show prayer times on your Meta glasses."

entitlements = plistlib.loads((IOS / "Config/App.entitlements").read_bytes())
entitlements["keychain-access-groups"] = [f"{TEAM}.{BUNDLE}"]
if mode == "release-channel":
    entitlements["com.apple.developer.associated-domains"] = [f"applinks:{link.split('/')[2]}"]

shutil.rmtree(OUT, ignore_errors=True)
(OUT / "glasses").mkdir(parents=True)
(OUT / "xcshareddata/xcschemes").mkdir(parents=True)
(OUT / "glasses/Info.plist").write_bytes(plistlib.dumps(info))
(OUT / "glasses/App.entitlements").write_bytes(plistlib.dumps(entitlements))
subprocess.run(["plutil", "-convert", "xml1", "-o", str(OUT / "project.pbxproj"), "-"],
               input=json.dumps(project).encode(), check=True)
scheme = (SOURCE / "xcshareddata/xcschemes/MuslimSalat.xcscheme").read_text()
(OUT / "xcshareddata/xcschemes/MuslimSalat.xcscheme").write_text(
    scheme.replace(f"container:{SOURCE.name}", f"container:{OUT.name}"))
print(f"{OUT} ({mode})")
