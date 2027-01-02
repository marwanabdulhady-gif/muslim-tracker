#!/usr/bin/env python3
"""Extract the heritage atlases' rooms into assets/heritage/.

The four regional atlases («أطلس البيوت التراثية في مصر», «أطلس العمارة التراثية
في بلاد الشام», «أطلس العمارة التراثية في المغرب», «أطلس الديرة في السعودية»)
each have a cover page and then one page per place. Every place page is laid
out the same way, inside a ruled frame:

    ┌────────────────────────────── title ──────────────────────────────┐
    │  الشكل الداخلي / المقطع الداخلي  │  الشكل الخارجي / المشهد الخارجي │
    │  (the room, cut open)           │  (the house from outside)        │
    ├──────────────────────────────────────────────────────────────────┤
    │  الأصول والعناصر — a dozen drawings of the place's things        │
    └──────────────────────────────────────────────────────────────────┘

This tool cuts the room panel out of every place page, drops the atlas's own
cream paper so the room floats over the app's sky and paper, trims it to the
room itself, and writes it as a WebP (660 px wide, enough for the room at its
largest on a phone). It also notes where each room's near floor corner is and where the
coach stands on its floor, and writes `catalog.json` beside the pictures with each place's id,
atlas, name, size, stand point and the page it came from.

Usage: python3 tool/extract_heritage_atlases.py [dir with the four PDFs]
"""
import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from pypdf import PdfReader

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "heritage"

# The four atlases: file name, its id prefix, and the atlas's own name.
ATLASES = [
    ("egypt_heritage_atlas.pdf", "eg", "مصر", "Egypt"),
    ("levant_heritage_atlas.pdf", "sh", "بلاد الشام", "The Levant"),
    ("morocco_heritage_atlas.pdf", "ma", "المغرب", "Morocco"),
    ("saudi_deera_atlas.pdf", "sa", "السعودية", "Saudi Arabia"),
]

# The places, in the order of the pages after the cover. The names are the
# atlas's own page titles; the English is a short reading of them.
PLACES = {
    "eg": [
        ("cairo", "القاهرة التاريخية", "Historic Cairo"),
        ("alexandria", "الإسكندرية", "Alexandria"),
        ("portsaid", "بورسعيد", "Port Said"),
        ("delta", "الدلتا", "The Delta"),
        ("fayoum", "الفيوم", "Fayoum"),
        ("siwa", "واحة سيوة", "Siwa"),
        ("luxor", "الأقصر", "Luxor"),
        ("nubia", "النوبة", "Nubia"),
    ],
    "sh": [
        ("damascus", "دمشق", "Damascus"),
        ("aleppo", "حلب", "Aleppo"),
        ("jerusalem", "القدس", "Jerusalem"),
        ("lebanon", "جبل لبنان", "Mount Lebanon"),
        ("salt", "السلط", "As-Salt"),
    ],
    "ma": [
        ("marrakech", "مراكش", "Marrakech"),
        ("koutoubia", "جامع الكتبية", "Koutoubia"),
        ("fes", "فاس", "Fez"),
        ("chefchaouen", "شفشاون", "Chefchaouen"),
        ("rabat", "الرباط", "Rabat"),
        ("essaouira", "الصويرة", "Essaouira"),
        ("aitbenhaddou", "آيت بن حدو", "Aït Ben Haddou"),
    ],
    "sa": [
        ("makkah", "مكة المكرمة", "Makkah"),
        ("madinah", "المدينة المنورة", "Madinah"),
        ("najd", "نجد", "Najd"),
        ("asir", "عسير", "Asir"),
        ("hijaz", "الحجاز", "Hijaz"),
        ("jazan", "جازان", "Jazan"),
        ("ula", "العلا", "AlUla"),
        ("baha", "الباحة", "Al Bahah"),
        ("hail", "حائل", "Hail"),
        ("ahsa", "الأحساء", "Al-Ahsa"),
    ],
}

# The room panel, as it sits in the 2400x2014 page: the left half between the
# title band and the rule above the elements. The atlas draws its own rules a
# few pixels either side, so the frame is found on each file rather than fixed.
PANEL = (0.030, 0.150, 0.490, 0.430)  # x0, y0, x1, y1 as parts of the page
WIDTH = 800


def frame(pages, page_index):
    """The room panel's box in the page, inside its rules."""
    page = page_image(pages[page_index + 1])
    a = np.asarray(page, dtype=np.int32)
    h, w, _ = a.shape
    dark = a.sum(axis=2) < 560  # the atlas's rule is dark brown on cream
    # the rule above the elements: the first row under the panel that is dark
    # right across the left half
    def across(y0, y1):
        return [y for y in range(int(h * y0), int(h * y1)) if dark[y, int(w * 0.06) : int(w * 0.47)].mean() > 0.6]
    top = across(0.10, 0.16)
    bottom = across(0.40, 0.47)
    def down(x0, x1):
        return [x for x in range(int(w * x0), int(w * x1)) if dark[int(h * 0.16) : int(h * 0.42), x].mean() > 0.6]
    left = down(0.015, 0.04)
    right = down(0.46, 0.50)
    if not (top and bottom and left and right):
        return tuple(round(v) for v in (w * PANEL[0], h * PANEL[1], w * PANEL[2], h * PANEL[3]))
    return (max(left) + 2, max(top) + 2, min(right) - 2, min(bottom) - 2)


def page_image(page):
    images = page.images
    if not images:
        raise SystemExit(f"page {page.page_number}: no image")
    return images[0].image.convert("RGB")


def matte(image):
    """The room on its own, the atlas's cream paper dropped from around it.

    The paper is a pale, almost colourless wash, and it's the only pale wash
    that reaches the edge of the panel: what the room reaches is wall, ink and
    the atlas's own frame. So the paper is whatever pale wash the edge flows
    into, and a hole inside the room is quietly filled back in.
    """
    a = np.asarray(image)
    h, w, _ = a.shape
    af = a.astype(np.float32)
    lum, sat = af.mean(axis=2), af.max(axis=2) - af.min(axis=2)
    pale = (lum > 208) & (sat < 46) & (af.min(axis=2) > 185)
    paper = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if pale[y, x] and not paper[y, x]:
                paper[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if pale[y, x] and not paper[y, x]:
                paper[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not paper[ny, nx] and pale[ny, nx]:
                paper[ny, nx] = True
                q.append((ny, nx))
    room = ~paper
    # drop specks of pale paper the room doesn't touch
    label = np.zeros((h, w), np.int32)
    n = 0
    for sy in range(h):
        for sx in range(w):
            if room[sy, sx] and label[sy, sx] == 0:
                n += 1
                c = deque([(sy, sx)])
                label[sy, sx] = n
                size = 0
                while c:
                    y, x = c.popleft()
                    size += 1
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = y + dy, x + dx
                        if 0 <= ny < h and 0 <= nx < w and room[ny, nx] and label[ny, nx] == 0:
                            label[ny, nx] = n
                            c.append((ny, nx))
                if size < 0.004 * h * w:
                    room[label == n] = False
    # a pale hole inside the room belongs to the room
    out = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not room[y, x] and not out[y, x]:
                out[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not room[y, x] and not out[y, x]:
                out[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not room[ny, nx] and not out[ny, nx]:
                out[ny, nx] = True
                q.append((ny, nx))
    solid = ~out
    alpha = Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    return Image.fromarray(np.dstack([a, np.asarray(alpha)]), "RGBA"), solid


def floor_of(solid):
    """The room's floor, as the three corners the reader can see.

    Each room is cut open towards the reader: its two walls meet at the back
    and its floor comes to a point in front. That front point is the ``near``
    corner; the two cut edges run up to the left and right corners, where the
    floor meets the cut walls. The three are enough to put anything the app
    draws — the coach, a lamp, a corner's name — on the picture's own floor.
    """
    h, w = solid.shape
    low = np.array([np.where(solid[:, x])[0].max() if solid[:, x].any() else -1 for x in range(w)])
    xs_all = [x for x in range(w) if low[x] >= 0]
    ny = int(low[xs_all].max())
    cands = [x for x in xs_all if low[x] >= ny - 1]
    nx = int(round(sum(cands) / len(cands)))

    def edge(sign):
        """Where the floor's cut edge stops, walking out from the front point."""
        x0, x1 = nx + sign * int(0.03 * w), nx + sign * int(0.42 * w)
        x0, x1 = max(0, min(w - 1, x0)), max(0, min(w - 1, x1))
        xs = [x for x in range(min(x0, x1), max(x0, x1) + 1) if low[x] >= 0]
        if len(xs) < 12:
            return None
        y = np.array([low[x] for x in xs], float)
        x = np.array(xs, float)
        keep = np.ones(len(x), bool)
        for _ in range(6):
            if keep.sum() < 8:
                break
            a = np.polyfit(x[keep], y[keep], 1)
            r = np.abs(y - (a[0] * x + a[1]))
            keep = r <= max(2.0, np.percentile(r[keep], 70))
        if keep.sum() < 8:
            return None
        a = np.polyfit(x[keep], y[keep], 1)
        far = x[keep].min() if sign < 0 else x[keep].max()
        return int(round(far)), int(round(a[0] * far + a[1]))

    left, right = edge(-1), edge(1)
    if left is None or right is None:  # a picture the floor can't be read from
        left, right = (2, ny), (w - 3, ny)
    return (round(nx / w, 3), round(ny / h, 3)), (round(left[0] / w, 3), round(left[1] / h, 3)), (round(right[0] / w, 3), round(right[1] / h, 3))


def main() -> None:
    src = Path(sys.argv[1] if len(sys.argv) > 1 else "google_drive")
    OUT.mkdir(parents=True, exist_ok=True)
    catalog = []
    for pdf, code, atlas_ar, atlas_en in ATLASES:
        reader = PdfReader(str(src / pdf))
        places = PLACES[code]
        # a cover page, then one page a place: 9, 6, 8 and 11 pages for the four
        if len(reader.pages) != len(places) + 1:
            raise SystemExit(f"{pdf}: {len(reader.pages)} pages, expected {len(places) + 1}")
        box = frame(reader.pages, 0)
        for i, (slug, ar, en) in enumerate(places):
            page = page_image(reader.pages[i + 1])
            if page.size != (2400, 2014):
                raise SystemExit(f"{pdf} p{i + 2}: page is {page.size}, expected 2400x2014")
            x0, y0, x1, y1 = box
            room, solid = matte(page.crop(box))
            # trim to the room itself, with a little air all round
            ys, xs = np.where(solid)
            pad = 8
            xa, xb = max(0, xs.min() - pad), min(room.width, xs.max() + 1 + pad)
            ya, yb = max(0, ys.min() - pad), min(room.height, ys.max() + 1 + pad)
            room = room.crop((xa, ya, xb, yb))
            solid = solid[ya:yb, xa:xb]
            (near_x, near_y), (left_x, left_y), (right_x, right_y) = floor_of(solid)
            scale = WIDTH / room.width
            room = room.resize((WIDTH, round(room.height * scale)), Image.LANCZOS)
            name = f"{code}_{slug}.webp"
            room.save(OUT / name, "WEBP", quality=84, method=4)
            catalog.append(
                {
                    "id": f"{code}_{slug}",
                    "atlas": code,
                    "ar": ar,
                    "en": en,
                    "file": name,
                    "width": WIDTH,
                    "height": room.height,
                    "floor": {"near": [near_x, near_y], "left": [left_x, left_y], "right": [right_x, right_y]},
                    "page": {"pdf": pdf, "number": i + 2, "box": list(box)},
                }
            )
            print(f"wrote {name} {room.size} floor {near_x},{near_y} {left_x},{left_y} {right_x},{right_y}")
    (OUT / "catalog.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    total = sum((OUT / c["file"]).stat().st_size for c in catalog)
    print(f"{len(catalog)} rooms, {total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
