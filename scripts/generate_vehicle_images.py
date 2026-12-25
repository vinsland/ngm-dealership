"""Generate public display derivatives without changing the source photographs."""

import argparse
import hashlib
import json
import os
from pathlib import Path

from PIL import Image, ImageOps, features

ROOT = Path(__file__).resolve().parents[1]
WIDTHS = (480, 800, 1280)
QUALITY = 82


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail rather than write stale assets.")
    check = parser.parse_args().check
    manifest = ROOT / "data/vehicle-images.json"
    previous = json.loads(manifest.read_text()) if manifest.exists() else {}
    inventory = json.loads((ROOT / "data/inventory.json").read_text())
    result = {}
    for vehicle in inventory["vehicles"]:
        for filename in vehicle["photographs"]:
            source = ROOT / vehicle["imageDirectory"] / filename
            key = source.relative_to(ROOT).as_posix()
            if not source.resolve().is_relative_to(ROOT / "assets" / "inventory"):
                raise SystemExit(f"Image is outside the inventory asset directory: {key}")
            if key in result:
                continue
            signature = hashlib.sha256(source.read_bytes()).hexdigest()
            cached = previous.get(key, {})
            recipe = f"webp-v2:{WIDTHS}:{QUALITY}:Pillow-{Image.__version__}:libwebp-{features.version('webp')}"
            if (cached.get("source") == signature and cached.get("recipe") == recipe
                    and all((ROOT / asset).is_file() for asset in cached["variants"].values())):
                result[key] = cached
                continue
            if check:
                raise SystemExit(f"Stale image derivatives: {key}")
            with Image.open(source) as image:
                photo = ImageOps.exif_transpose(image).convert("RGB")
                width, height = photo.size
                variants = {}
                for target in sorted({min(width, size) for size in WIDTHS}):
                    fingerprint = hashlib.sha256(f"{signature}:{recipe}".encode()).hexdigest()[:12]
                    path = Path("assets/vehicle-display") / source.parent.relative_to(ROOT / "assets" / "inventory") / f"{source.name}-{target}-{fingerprint}.webp"
                    output = ROOT / path
                    output.parent.mkdir(parents=True, exist_ok=True)
                    resized = photo.resize((target, max(1, round(height * target / width))), Image.Resampling.LANCZOS)
                    temporary = output.with_suffix(f".{os.getpid()}.tmp")
                    resized.save(temporary, format="WEBP", quality=QUALITY, method=6)
                    temporary.replace(output)
                    variants[str(target)] = path.as_posix()
            result[key] = {"source": signature, "recipe": recipe, "width": width, "height": height, "variants": variants}
    content = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if not manifest.exists() or manifest.read_text() != content:
        if check:
            raise SystemExit("Stale vehicle image manifest.")
        temporary = manifest.with_suffix(f".{os.getpid()}.tmp")
        temporary.write_text(content)
        temporary.replace(manifest)


if __name__ == "__main__":
    main()
