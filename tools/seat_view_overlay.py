#!/usr/bin/env python3
"""Side-by-side and blended sheets of the S65 reference photos and their renders.

The renders come from tools/screenshot.tscn (reference mode), whose poses are
hand-fitted to landmarks in each photograph; see docs/SEAT_VIEW_OVERLAY.md.
Each render is centre-cropped to its photo's aspect ratio and the photo is
scaled to the render's height, so the two panels share a frame. The blend is
a 50 % mix for checking where edges fall; it is not a metric overlay.

Usage:
  godot --path . tools/screenshot.tscn -- RENDER_DIR reference
  python3 tools/seat_view_overlay.py RENDER_DIR OUT_DIR
Needs Pillow, and the photos pulled from LFS.
"""
import argparse
import pathlib
import sys

PHOTOS = {
    "ref_s65_29642_hatch_down": "reference/NASA-IMG/S65-29642.jpg",
    "ref_s65_29650_fisheye_aft": "reference/NASA-IMG/S65-29650.jpg",
    "ref_s65_30548_across": "reference/NASA-IMG/S65-30548.jpg",
}
HEIGHT = 720


def _frame(photo, render):
    """Return (photo, render) resized to HEIGHT with the photo's aspect."""
    aspect = photo.width / photo.height
    crop_w = min(render.width, round(render.height * aspect))
    left = (render.width - crop_w) // 2
    render = render.crop((left, 0, left + crop_w, render.height))
    size = (round(HEIGHT * aspect), HEIGHT)
    return photo.resize(size), render.resize(size)


def compose(render_dir, out_dir, variants=False):
    from PIL import Image

    out_dir.mkdir(parents=True, exist_ok=True)
    photos = dict(PHOTOS)
    if variants:
        photos["ref_s65_30548_across_open90"] = PHOTOS["ref_s65_30548_across"]
    for view, photo_path in photos.items():
        path = pathlib.Path(photo_path)
        if path.stat().st_size < 1024:
            sys.exit(f"{path} is a Git LFS pointer; run git lfs pull first")
        photo, render = _frame(Image.open(path).convert("RGB"),
                               Image.open(render_dir / f"{view}.png").convert("RGB"))
        sheet = Image.new("RGB", (photo.width * 2 + 8, HEIGHT), "white")
        sheet.paste(photo, (0, 0))
        sheet.paste(render, (photo.width + 8, 0))
        sheet.save(out_dir / f"{view}_side.jpg", quality=88)
        Image.blend(photo, render, 0.5).save(out_dir / f"{view}_blend.jpg", quality=88)
        print(out_dir / f"{view}_side.jpg")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("render_dir", type=pathlib.Path)
    parser.add_argument("out_dir", type=pathlib.Path)
    parser.add_argument("--variants", action="store_true", help="also compare the labelled open-hatch in-flight variant")
    args = parser.parse_args()
    compose(args.render_dir, args.out_dir, args.variants)


if __name__ == "__main__":
    main()
