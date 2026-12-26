"""Builds the files for a GitHub release: Badminton.apk and version.json.

Usage: RELAY_URL=wss://your-server python3 tool/make_release.py "What is new"

Without RELAY_URL the game has no internet play.
"""

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FLUTTER = Path.home() / "fvm/versions/3.47.5/bin/flutter"
BUILD_TOOLS = Path.home() / "Library/Android/sdk/build-tools"

# Phones only accept updates signed with the key of the version they have.
CERTIFICATE = "97d9c5fffae3e808721f0b3044ea4df6eeed7d24cf55f49b038c2ed4e823edda"


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pubspec = (ROOT / "pubspec.yaml").read_text()
    version, build = re.search(r"^version: (\S+)\+(\d+)$", pubspec, re.M).groups()

    out = ROOT / "dist/release"
    previous = out / "version.json"
    if previous.exists() and json.loads(previous.read_text())["build"] > int(build):
        sys.exit("Raise the version in pubspec.yaml first.")

    relay = os.environ.get("RELAY_URL", "")
    if not relay:
        print("RELAY_URL is not set, so this version has no internet play.")
    subprocess.run([FLUTTER, "build", "apk", "--release", f"--dart-define=RELAY_URL={relay}",
                    "--target-platform", "android-arm,android-arm64"], cwd=ROOT, check=True)
    apk = ROOT / "build/app/outputs/flutter-apk/app-release.apk"
    signer = max(BUILD_TOOLS.glob("*/apksigner"))
    certificates = subprocess.run(
        [signer, "verify", "--print-certs", apk],
        check=True, capture_output=True, text=True,
    ).stdout
    if CERTIFICATE not in certificates:
        sys.exit("Signed with a different key, so phones would refuse this update.")

    out.mkdir(parents=True, exist_ok=True)
    shutil.copy(apk, out / "Badminton.apk")
    previous.write_text(json.dumps({
        "build": int(build),
        "version": version,
        "notes": sys.argv[1],
        "sha256": hashlib.sha256(apk.read_bytes()).hexdigest(),
    }, indent=2, ensure_ascii=False) + "\n")
    print(f"Version {version} (build {build}) is in {out}")


if __name__ == "__main__":
    main()
