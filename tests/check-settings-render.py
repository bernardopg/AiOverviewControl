"""Renderer-independent smoke checks on real Qt captures, without a golden font."""
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat

folder = Path(sys.argv[1])
frames = {}
for name in ("en_US", "pt_BR", "de_DE", "es_ES", "zh_CN", "peek", "search", "narrow"):
    with Image.open(folder / f"{name}.png") as image:
        width, height = image.size
        if width < 480 or height < 400:
            raise SystemExit(f"{name}: unusable settings size {image.size}")
        rendered = image.convert("RGBA")
        background = Image.new("RGBA", image.size, (32, 32, 32, 255))
        frame = Image.alpha_composite(background, rendered).convert("L")
        for region in [(0, 0, width, 68), (0, 80, width, height)]:
            if ImageStat.Stat(frame.crop(region)).stddev[0] < 4:
                raise SystemExit(f"{name}: empty or low-contrast region {region}")
        frames[name] = frame.resize((320, 240))

for name, frame in frames.items():
    if name != "en_US" and not ImageChops.difference(frame, frames["en_US"]).getbbox():
        raise SystemExit(f"{name}: capture unchanged from English settings")
print("OK: rendered header, body and distinct settings states in five languages")
