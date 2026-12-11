"""Generate the mobile platform wrappers without replacing Kavach's Dart code."""
import os
import plistlib
from pathlib import Path
import shutil
import subprocess
import tempfile
from xml.etree import ElementTree as ET

HERE = Path(__file__).resolve().parent
NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", NS)


def attribute(name):
    return "{" + NS + "}" + name


def android_setup():
    src = HERE / "android/app/src"
    path = src / "main/AndroidManifest.xml"
    root = ET.parse(path)
    manifest = root.getroot()
    app = manifest.find("application")
    app.set(attribute("label"), "Kavach")
    for permission in ("INTERNET", "ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION", "RECORD_AUDIO"):
        name = "android.permission." + permission
        if not any(e.get(attribute("name")) == name for e in manifest.findall("uses-permission")):
            ET.SubElement(manifest, "uses-permission", {attribute("name"): name})
    api_key = os.getenv("KAVACH_ANDROID_MAPS_KEY")
    if api_key:
        ET.SubElement(app, "meta-data", {attribute("name"): "com.google.android.geo.API_KEY",
                                         attribute("value"): api_key})
    root.write(path, encoding="utf-8", xml_declaration=True)
    debug = src / "debug/AndroidManifest.xml"
    tree = ET.parse(debug)
    app = tree.getroot().find("application")
    if app is None:
        app = ET.SubElement(tree.getroot(), "application")
    app.set(attribute("usesCleartextTraffic"), "true")
    tree.write(debug, encoding="utf-8", xml_declaration=True)


def ios_setup():
    runner = HERE / "ios/Runner"
    path = runner / "Info.plist"
    with path.open("rb") as f:
        info = plistlib.load(f)
    info.update({
        "CFBundleDisplayName": "Kavach",
        "NSLocationWhenInUseUsageDescription": "Monitor the active journey with your permission.",
        "NSMicrophoneUsageDescription": "Recognize your chosen safety phrase during an active session.",
        "NSSpeechRecognitionUsageDescription": "Recognize the Kavach help phrase when enabled.",
        "NSAppTransportSecurity": {"NSAllowsLocalNetworking": True},
    })
    key = os.getenv("KAVACH_IOS_MAPS_KEY")
    if key:
        info["KavachMapsApiKey"] = key
        swift = runner / "AppDelegate.swift"
        text = swift.read_text()
        text = "import GoogleMaps\n" + text
        marker = "GeneratedPluginRegistrant.register"
        if marker not in text:
            raise RuntimeError("Review generated AppDelegate and add GMSServices.provideAPIKey manually.")
        text = text.replace(marker, 'if let key = Bundle.main.object(forInfoDictionaryKey: "KavachMapsApiKey") as? String {\n      GMSServices.provideAPIKey(key)\n    }\n    ' + marker, 1)
        swift.write_text(text)
    with path.open("wb") as f:
        plistlib.dump(info, f)


def main():
    if any((HERE / name).exists() for name in ("android", "ios")):
        raise RuntimeError("Platform folders already exist. Keep or move them before regenerating.")
    with tempfile.TemporaryDirectory() as temporary:
        directory = Path(temporary) / "kavach_app"
        subprocess.run(["flutter", "create", "--platforms=android,ios", "--org", "com.kavach",
                        "--project-name", "kavach_app", str(directory)], check=True)
        for name in ("android", "ios"):
            shutil.copytree(directory / name, HERE / name)
        shutil.copy2(directory / ".metadata", HERE / ".metadata")
    android_setup()
    ios_setup()
    print("Platform wrappers created. Run flutter pub get and flutter test.")


if __name__ == "__main__":
    main()
