#!/usr/bin/env python3
"""Regenerate the Linux packaging icons from the master logos.

Linux has no in-toolchain launcher-icon mechanism, so unlike every other
platform its icons are not produced by `flutter_launcher_icons`: they are
committed beside the .desktop file, and the Makefile's AppImage targets pick the
release or the debug ("dev") one.

512x512 is deliberate: the master brainframe.png is 1024x1024, which exceeds
the largest hicolor size linuxdeploy accepts.

    python3 tool/gen_packaging_icon.py

Requires Pillow. Rerun it whenever brainframe.png or brainframe-dev.png
changes.
"""

import pathlib
import sys

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow is required: pip install --user Pillow")

SIZE = 512
ROOT = pathlib.Path(__file__).resolve().parent.parent
NAMES = ("brainframe", "brainframe-dev")


def main() -> None:
    for name in NAMES:
        source = ROOT / f"{name}.png"
        target = ROOT / "linux" / "packaging" / f"{name}-{SIZE}.png"
        if not source.exists():
            sys.exit(f"master logo not found: {source}")
        with Image.open(source) as src:
            icon = src.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
            icon.save(target, optimize=True)
        print(f"{target.relative_to(ROOT)} ({SIZE}x{SIZE})")


if __name__ == "__main__":
    main()
