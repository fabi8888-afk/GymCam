"""Choose an installed, available iPhone for the selected Xcode SDK."""
import json
import re
import subprocess


def choose_device(devices, sdk):
    choices = []
    for runtime, entries in devices.items():
        match = re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(\d+(?:-\d+)*)", runtime)
        if not match:
            continue
        version = tuple(map(int, match.group(1).split("-")))
        if not (17,) <= version <= sdk:
            continue
        for device in entries:
            if device.get("isAvailable") and device["name"].startswith("iPhone"):
                choices.append((version, device["name"], device["udid"]))
    if not choices:
        raise SystemExit("Kein verfügbarer iPhone-Simulator für dieses Xcode. Siehe TROUBLESHOOTING.md.")
    # Prefer the newest compatible runtime, then a stable, deterministic model.
    newest = max(row[0] for row in choices)
    return min((name, udid) for version, name, udid in choices if version == newest)[1]


if __name__ == "__main__":
    sdk_text = subprocess.check_output(
        ["xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"], text=True
    ).strip()
    listing = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
    print(choose_device(json.loads(listing)["devices"], tuple(map(int, sdk_text.split(".")))))
