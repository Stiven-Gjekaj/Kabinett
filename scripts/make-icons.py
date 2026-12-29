#!/usr/bin/env python3
"""Draws the app icon for each platform. It needs rsvg-convert (librsvg)."""

import json
import os
import re
import struct
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GREEN, SLOT, BRASS = "#1F2A24", "#2E3D34", "#D0A557"
RED, BLUE, CREAM = "#B8391F", "#2B6C9B", "#F1E9D8"

# A cabinet with a card, a coin, a gem, and a place that is still empty.
MARK = f"""
<rect x="212" y="212" width="600" height="600" rx="44" fill="{BRASS}"/>
<g fill="{SLOT}">
  <rect x="252" y="252" width="244" height="244" rx="14"/>
  <rect x="528" y="252" width="244" height="244" rx="14"/>
  <rect x="252" y="528" width="244" height="244" rx="14"/>
  <rect x="528" y="528" width="244" height="244" rx="14"/>
</g>
<rect x="311" y="288" width="126" height="172" rx="14" fill="{RED}"/>
<circle cx="374" cy="374" r="36" fill="{CREAM}"/>
<circle cx="650" cy="374" r="78" fill="{CREAM}"/>
<circle cx="650" cy="374" r="54" fill="none" stroke="{BRASS}" stroke-width="12"/>
<path d="M374 736 L286 628 L328 568 H420 L462 628 Z" fill="{BLUE}"/>
<path d="M286 628 H462 M328 568 L374 628 L420 568 M374 628 V736"
  fill="none" stroke="{CREAM}" stroke-width="9" stroke-linejoin="round"/>
<rect x="587" y="564" width="126" height="172" rx="14" fill="none"
  stroke="{BRASS}" stroke-width="12" stroke-dasharray="26 20"/>
"""


def svg(ground: str, scale: float = 1) -> str:
    move = 512 * (1 - scale)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f'{ground}<g transform="translate({move} {move}) scale({scale})">'
        f"{MARK}</g></svg>\n"
    )


FULL = svg(f'<rect width="1024" height="1024" fill="{GREEN}"/>', 1.1)
ROUND = svg(f'<rect x="32" y="32" width="960" height="960" rx="200" fill="{GREEN}"/>')
MAC = svg(
    f'<rect x="100" y="100" width="824" height="824" rx="185" fill="{GREEN}"/>', 0.9
)
# Android cuts the edge of this picture into its own form.
FRONT = svg("", 0.74)


def png(picture: str, size: int) -> bytes:
    command = ["rsvg-convert", "-w", str(size), "-h", str(size)]
    return subprocess.run(
        command, input=picture.encode(), capture_output=True, check=True
    ).stdout


def write(path: str, data: bytes) -> None:
    file = ROOT / path
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_bytes(data)


def opaque(data: bytes) -> bytes:
    """Apple refuses an iOS icon with an alpha channel."""
    with tempfile.TemporaryDirectory() as folder:
        source = os.path.join(folder, "in.png")
        middle = os.path.join(folder, "middle.bmp")
        Path(source).write_bytes(data)
        for out, kind in ((middle, "bmp"), (source, "png")):
            given = source if kind == "bmp" else middle
            subprocess.run(
                ["sips", "-s", "format", kind, given, "--out", out],
                capture_output=True,
                check=True,
            )
        return Path(source).read_bytes()


write("assets/icon.svg", ROUND.encode())
write("assets/icon.png", png(ROUND, 256))
write("app/linux/kabinett.png", png(ROUND, 256))

ios = ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
for image in json.loads((ios / "Contents.json").read_text())["images"]:
    size = float(image["size"].split("x")[0]) * int(image["scale"][0])
    (ios / image["filename"]).write_bytes(opaque(png(FULL, round(size))))

mac = ROOT / "app/macos/Runner/Assets.xcassets/AppIcon.appiconset"
for file in mac.glob("*.png"):
    file.write_bytes(png(MAC, int(re.findall(r"\d+", file.name)[-1])))

res = "app/android/app/src/main/res"
for name, dpi in {"m": 1, "h": 1.5, "xh": 2, "xxh": 3, "xxxh": 4}.items():
    folder = f"{res}/mipmap-{name}dpi"
    write(f"{folder}/ic_launcher.png", png(ROUND, round(48 * dpi)))
    write(f"{folder}/ic_launcher_front.png", png(FRONT, round(108 * dpi)))
write(
    f"{res}/mipmap-anydpi-v26/ic_launcher.xml",
    b"""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icon_ground" />
    <foreground android:drawable="@mipmap/ic_launcher_front" />
</adaptive-icon>
""",
)
write(
    f"{res}/values/colors.xml",
    f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="icon_ground">{GREEN}</color>
</resources>
""".encode(),
)

sizes = [16, 24, 32, 48, 64, 128, 256]
pictures = [png(ROUND, size) for size in sizes]
head, body = struct.pack("<HHH", 0, 1, len(sizes)), b""
for size, data in zip(sizes, pictures):
    at = 6 + 16 * len(sizes) + len(body)
    head += struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(data), at)
    body += data
write("app/windows/runner/resources/app_icon.ico", head + body)
