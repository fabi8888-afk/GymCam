"""Package the physical-device build, then re-open and verify the actual IPA."""
import argparse
import os
from pathlib import Path
import plistlib
import re
import stat
import subprocess
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile


APP_PREFIX = "Payload/GymCam.app/"


def validate_ipa(path):
    with ZipFile(path) as archive:
        if archive.testzip() is not None:
            raise ValueError("Defekter Eintrag im IPA-Archiv.")
        names = archive.namelist()
        if not names or any(not name.startswith(APP_PREFIX) for name in names):
            raise ValueError("Ungültige Struktur. Erwartet wird Payload/GymCam.app/.")
        info = plistlib.loads(archive.read(APP_PREFIX + "Info.plist"))
        if info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"] or info.get("DTPlatformName") != "iphoneos":
            raise ValueError("Info.plist weist keinen iPhone-Gerätebuild aus.")
        if info.get("CFBundleIdentifier") != "de.gymcam.camera" or info.get("CFBundlePackageType") != "APPL":
            raise ValueError("Unerwartete Anwendung oder Bundle-ID.")
        for resource in ("PrivacyInfo.xcprivacy", "Assets.car"):
            if APP_PREFIX + resource not in names:
                raise ValueError(f"{resource} fehlt im Paket.")
        if APP_PREFIX + "embedded.mobileprovision" in names:
            raise ValueError("Unerwartetes Provisioning-Profil im unsignierten Build.")
        executable = info.get("CFBundleExecutable")
        if executable != "GymCam":
            raise ValueError(f"Unerwartete ausführbare Datei: {executable}")
        binary = archive.getinfo(APP_PREFIX + executable)
        if not (binary.external_attr >> 16) & stat.S_IXUSR:
            raise ValueError("Im ZIP fehlt das Ausführungsrecht der App.")
        with tempfile.TemporaryDirectory() as temporary:
            binary_path = Path(temporary) / executable
            binary_path.write_bytes(archive.read(binary))
            archs = subprocess.check_output(["xcrun", "lipo", "-archs", binary_path], text=True).split()
            if "arm64" not in archs:
                raise ValueError(f"Gerätearchitektur arm64 fehlt: {archs}")
            build = subprocess.check_output(
                ["xcrun", "vtool", "-arch", "arm64", "-show-build", binary_path], text=True
            )
            if not re.search(r"^\s*platform\s+IOS\s*$", build, re.MULTILINE):
                raise ValueError(f"Mach-O wurde nicht für die iPhone-Plattform gebaut:\n{build}")
            print(f"IPA geprüft: {len(names)} Dateien, {' '.join(archs)}, Plattform IOS.")


def package(app, output):
    if app.name != "GymCam.app" or not app.is_dir():
        raise ValueError(f"Gerätebuild GymCam.app fehlt: {app}")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        candidate = Path(temp) / "GymCam.ipa"
        with ZipFile(candidate, "w", compression=ZIP_DEFLATED, compresslevel=5) as archive:
            for entry in sorted(app.rglob("*")):
                if entry.is_symlink():
                    raise ValueError(f"Unerwarteter symbolischer Link im iOS-Bundle: {entry}")
                if entry.is_file():
                    archive.write(entry, APP_PREFIX + entry.relative_to(app).as_posix())
        validate_ipa(candidate)
        os.replace(candidate, output)
    print(output.resolve())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    package(args.app, args.output)
