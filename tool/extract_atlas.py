#!/usr/bin/env python3
"""Extract the atlas plates from complete_world_atlas.pdf into assets/atlas/.

Pages 2-16 hold two house plates each (a single room, then the multi-room
cutaway) for the 15 countries, in atlas order. Pages 17-22 hold the six
attire plates (Arab men 1-2, Arab women 1-2, world men, world women). Pages
23-26 hold the beard/hijab/accessory guide plates. Everything is resized to
a longest side of 900 px and saved as JPEG so the APK stays small.

Usage: python3 tool/extract_atlas.py /path/to/complete_world_atlas.pdf
"""
import sys
from pathlib import Path

from PIL import Image
from pypdf import PdfReader

OUT = Path(__file__).resolve().parent.parent / "assets" / "atlas"
IDS = ["eg", "sa", "sy", "ma", "iq", "ye", "ps", "sd", "tn", "jp", "kr", "tr", "it", "in", "mx"]
LONG = 900


def save(img: Image.Image, path: Path) -> None:
    img = img.convert("RGB")
    if max(img.size) > LONG:
        img = img.resize((round(img.width * LONG / max(img.size)), round(img.height * LONG / max(img.size))), Image.LANCZOS)
    img.save(path, "JPEG", quality=74, optimize=True, progressive=False)


def main() -> None:
    pdf = sys.argv[1]
    reader = PdfReader(pdf)
    OUT.mkdir(parents=True, exist_ok=True)
    n = 0
    for i in range(15):  # pages 2-16: houses
        images = reader.pages[i + 1].images
        if len(images) != 2:
            raise SystemExit(f"page {i + 2}: expected 2 images, got {len(images)}")
        save(images[0].image, OUT / f"{IDS[i]}_room.jpg")
        save(images[1].image, OUT / f"{IDS[i]}_house.jpg")
        n += 2
    for i in range(6):  # pages 17-22: attire plates
        save(reader.pages[16 + i].images[0].image, OUT / f"attire_{i + 1}.jpg")
        n += 1
    for i in range(4):  # pages 23-26: accessory guides
        save(reader.pages[22 + i].images[0].image, OUT / f"guide_{i + 1}.jpg")
        n += 1
    total = sum(p.stat().st_size for p in OUT.glob("*.jpg"))
    print(f"wrote {n} plates, {total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
