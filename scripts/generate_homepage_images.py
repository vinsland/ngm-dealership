"""Generate homepage-only WebP assets with Pillow (not needed to build the site)."""

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "homepage"
WIDTHS = (480, 800, 1200)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {}
    inventory = json.loads((ROOT / "data/inventory.json").read_text())
    for vehicle in inventory["vehicles"]:
        if vehicle["availability"] != "active":
            continue
        source = ROOT / vehicle["imageDirectory"] / vehicle["photographs"][0]
        digest = hashlib.sha256(source.read_bytes()).hexdigest()[:16]
        with Image.open(source) as original:
            image = ImageOps.exif_transpose(original).convert("RGB")
            width, height = image.size
            candidates = {}
            for size in sorted({min(width, target) for target in WIDTHS}):
                name = f"{vehicle['id']}-{digest}-q78-{size}.webp"
                destination = OUT / name
                if not destination.exists():
                    resized = image.resize((size, max(1, round(height * size / width))), Image.Resampling.LANCZOS)
                    resized.save(destination, "WEBP", quality=78, method=6)
                candidates[size] = f"/assets/homepage/{name}"
            manifest[vehicle["id"]] = {
                "source": source.relative_to(ROOT).as_posix(),
                "width": width,
                "height": height,
                "candidates": candidates,
            }
    path = ROOT / "data/homepage-images.json"
    output = json.dumps(manifest, indent=2, sort_keys=True) + "\n"
    if not path.exists() or path.read_text() != output:
        path.write_text(output)


if __name__ == "__main__":
    main()
