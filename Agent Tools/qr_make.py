from pathlib import Path
import argparse, subprocess, tempfile
from PIL import Image, ImageDraw, ImageFilter
import qrcode

p = argparse.ArgumentParser()
for key in ("url", "out", "prefix"):
    p.add_argument(key)
p.add_argument("--logo", help="Transparent logo; omit for a standalone QR")
p.add_argument("--ink", default="#003366")
p.add_argument("--gold", default="#C6A348")
p.add_argument("--divider", default="#D6B966")
p.add_argument("--stickers", action="store_true")
p.add_argument("--masters", type=Path)
a = p.parse_args()
if Path(a.prefix).name != a.prefix or not a.prefix:
    p.error("Use a filename stem")
if a.masters and not a.stickers:
    p.error("Specify --stickers")
out = Path(a.out)
out.mkdir(parents=True, exist_ok=False)
L = Image.Resampling.LANCZOS


def save(im, name):
    path = out / f"{a.prefix}-{name}.png"
    with path.open("xb") as f:
        im.save(f, "PNG", dpi=(300, 300))
    img = Image.open(path).convert("RGBA")
    flat = Image.new("RGB", img.size, "white")
    flat.paste(img, mask=img.getchannel("A"))
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        scan = Path(tmp) / "scan.png"
        for h in (flat.height, 240, 128):
            flat.resize((round(flat.width * h / flat.height), h), L).save(scan)
            result = subprocess.check_output(["ZXingReader", "-bytes", str(scan)])
            if result != a.url.encode():
                raise ValueError((path, h, result))
    print(path.name, img.size, "verified")
    return flat


def place(im, x, w, height):
    w = min(w, round(height * logo.width / logo.height))
    mark = logo.resize((w, round(w * logo.height / logo.width)), L)
    left, top = x - w // 2, (im.height - mark.height) // 2
    mask = Image.new("L", im.size)
    mask.paste(mark.getchannel("A"), (left + round(w * 0.004), top + round(w * 0.011)))
    shade = mask.filter(ImageFilter.GaussianBlur(w * 0.012)).point(lambda v: v * 0.22)
    im.paste("#142031", (0, 0, *im.size), shade)
    im.paste(mark, (left, top), mark)


if not a.masters:
    if a.logo:
        logo = Image.open(a.logo).convert("RGBA")
        logo = logo.crop(logo.getbbox())
    q = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_H, border=0)
    q.add_data(a.url)
    m = q.get_matrix()
    n = len(m)
    s = (n + 8) * 40
    qr = Image.new("RGB", (s, s), "white")
    d = ImageDraw.Draw(qr)
    eyes = [(0, 0), (0, n - 7), (n - 7, 0)]

    def dark(i, j):
        return 0 <= i < n and 0 <= j < n and m[j][i]

    for j, row in enumerate(m):
        for i, v in enumerate(row):
            if not v or any(x <= i < x + 7 and y <= j < y + 7 for x, y in eyes):
                continue
            x, y = (i + 4) * 40, (j + 4) * 40
            corners = tuple(
                not (dark(i + dx, j) or dark(i, j + dy))
                for dx, dy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
            )
            d.rounded_rectangle((x, y, x + 39, y + 39), 10, a.ink, corners=corners)
    for x, y in eyes:
        for k, c, r in [(0, a.ink, 52), (1, "white", 28), (2, a.ink, 23)]:
            d.rounded_rectangle(
                (
                    (x + 4 + k) * 40,
                    (y + 4 + k) * 40,
                    (x + 11 - k) * 40 - 1,
                    (y + 11 - k) * 40 - 1,
                ),
                r,
                c,
            )
if not a.masters and not a.logo:
    save(qr.resize((s // 2, s // 2), L), "qr")
elif not a.masters:
    for left in (True, False):
        im = Image.new("RGB", (2 * s, s), "white")
        im.paste(qr, (s if left else 0, 0))
        place(im, s // 2 if left else 3 * s // 2, s - 280, s - 280)
        ImageDraw.Draw(im).rounded_rectangle(
            (s - 2, s // 2 - 290, s + 2, s // 2 + 290), 2, a.divider
        )
        save(im.resize((s, s // 2), L), "logo-left" if left else "logo-right")
    c = s // 2
    d.rounded_rectangle((c - 220, c - 140, c + 219, c + 139), 32, "white")
    place(qr, c, 368, 232)
    save(qr.resize((c, c), L), "center")

if a.stickers:
    names = ("center", "logo-left", "logo-right") if a.logo or a.masters else ("qr",)
    for name in names:
        im = Image.open((a.masters or out) / f"{a.prefix}-{name}.png").convert("RGB")
        w, h = im.width + 120, im.height + 120
        canvas = Image.new("RGBA", (4 * w, 4 * h), (255, 255, 255, 0))
        d = ImageDraw.Draw(canvas)
        for pad, color, width in [(0, "white", 0), (24, a.ink, 9), (41, a.gold, 3)]:
            box = (pad * 4, pad * 4, (w - pad) * 4 - 1, (h - pad) * 4 - 1)
            d.rounded_rectangle(
                box, (70 - pad) * 4, fill="white", outline=color, width=width * 4
            )
        canvas = canvas.resize((w, h), L)
        canvas.paste(im, (60, 60))
        check = save(canvas, name + "-sticker")
        if check.crop((60, 60, w - 60, h - 60)).tobytes() != im.tobytes():
            raise ValueError("Master changed")
