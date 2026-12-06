"""Builds the release APK published as `lugat.apk` on GitHub releases.

Only ARM phones are targeted: `flutter build apk` alone also packs the x86_64
libraries (about 20 MB, stored uncompressed), which only emulators and a few
Chromebooks use. Play gets an app bundle instead, which splits by ABI itself.

The DB (lugatapp/assets/db/lugat.db) is gitignored and must be built first.

Usage: tools/.venv/bin/python tools/build_release_apk.py [--arm64-only]
"""

import argparse
import shutil
import subprocess

from build_common import APP, require_db

APK = APP / "build/app/outputs/flutter-apk/app-release.apk"
OUT = APP / "build/lugat.apk"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--arm64-only", action="store_true", help="drop 32-bit ARM phones too")
    args = parser.parse_args()

    require_db()
    platforms = "android-arm64" if args.arm64_only else "android-arm,android-arm64"
    command = [
        "systemd-run", "--user", "--scope", "-p", "MemoryMax=3G",
        "fvm", "flutter", "build", "apk", "--release", f"--target-platform={platforms}",
    ]
    print(" ".join(command))
    subprocess.run(command, cwd=APP, check=True)
    shutil.copy(APK, OUT)
    print(f"wrote {OUT}: {OUT.stat().st_size / 1024 / 1024:.1f} MiB")


if __name__ == "__main__":
    main()
