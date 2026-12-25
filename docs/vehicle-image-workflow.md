# Vehicle display images

Inventory and original photo order still come from `data/inventory.json`.
Keep original photos under `assets/inventory/` and use distinct, factual
angle names. Do not put derivative URLs in inventory records or the ads feed.

Install Python 3.9+ and create a local virtual environment outside the site root:

```sh
python3 -m venv ~/.venvs/ngm-images
~/.venvs/ngm-images/bin/pip install -r scripts/requirements-images.txt
NGM_IMAGE_PYTHON="$HOME/.venvs/ngm-images/bin/python" ruby scripts/build.rb
~/.venvs/ngm-images/bin/python scripts/generate_vehicle_images.py --check
```

For new stock or a photo replacement, update the existing inventory workflow
and run the same commands. Review and commit the manifest, referenced WebP
files and generated pages together. Do not commit the virtual environment.
GitHub Pages serves the checked-in files; Pillow is only a build dependency.

The encoder produces 480, 800 and 1280 px versions, capped and deduplicated
at the source width. EXIF orientation is applied before resizing. File names
depend on source bytes and the encoder recipe; an unchanged manifest and
existing assets are reused. For reproducible bytes across machines, use the
same Pillow/libwebp versions. Fullscreen, OG, JSON-LD, image sitemap and
Vehicle Ads continue to refer to the originals.

Old derivatives are deliberately not deleted by the generator. Retire
unreferenced files separately after checking deployed pages and the manifest;
never delete original photographs as part of derivative cleanup.

Before publishing, check feed byte parity, schema/visible data, responsive
candidate selection and gallery behavior. To roll back before release,
close the PR. After a future release, revert the merge through a new PR and
verify GitHub Pages, the original feed checksum and all three VDPs.
