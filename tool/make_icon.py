"""Erzeugt das InkNotes-App-Icon (eigene Gestaltung) in allen iOS-Größen.

Aufruf:  python3 tool/make_icon.py   (benötigt Pillow)
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

S = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def make():
    img = Image.new("RGB", (S, S))
    top, bottom = (78, 128, 238), (38, 70, 170)
    px = img.load()
    for y in range(S):
        for x in range(S):
            t = min(1, max(0, (x * 0.35 + y * 0.65) / S))
            px[x, y] = lerp(top, bottom, t)

    # Schatten des Blatts
    shadow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((262, 214, 790, 866), 60, fill=120)
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    img.paste((20, 30, 80), (0, 0), shadow)

    d = ImageDraw.Draw(img)
    # Blatt
    d.rounded_rectangle((242, 184, 782, 840), 56, fill=(253, 251, 246))
    # Linien
    for i in range(7):
        y = 330 + i * 66
        d.line((300, y, 724, y), fill=(208, 218, 236), width=8)
    # Randlinie
    d.line((352, 200, 352, 824), fill=(240, 160, 140), width=7)

    # Handschrift-Schwung
    pts = []
    for i in range(240):
        t = i / 239
        x = 360 + t * 340
        y = 560 + math.sin(t * math.pi * 3.2) * 58 * (1 - t * 0.35) - t * 70
        pts.append((x, y))
    for i in range(len(pts) - 1):
        w = int(14 + 10 * math.sin(i / len(pts) * math.pi))
        d.line((pts[i], pts[i + 1]), fill=(38, 70, 170), width=w)
        d.ellipse((pts[i][0] - w / 2, pts[i][1] - w / 2, pts[i][0] + w / 2, pts[i][1] + w / 2), fill=(38, 70, 170))

    # Stift (diagonal)
    pen = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pen)
    pd.rounded_rectangle((470, 120, 560, 640), 40, fill=(255, 196, 64, 255))
    pd.rectangle((470, 520, 560, 600), fill=(60, 60, 70, 255))
    pd.polygon([(470, 600), (560, 600), (515, 700)], fill=(250, 225, 190, 255))
    pd.polygon([(500, 668), (530, 668), (515, 700)], fill=(40, 40, 50, 255))
    pen = pen.rotate(-38, center=(515, 700), resample=Image.BICUBIC)
    pen = pen.transform((S, S), Image.AFFINE, (1, 0, -175, 0, 1, -110))
    img.paste(pen, (0, 0), pen)
    return img


def main():
    icon = make()
    out = os.path.join(ROOT, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    for name in os.listdir(out):
        if not name.endswith(".png"):
            continue
        size_part = name.replace("Icon-App-", "").replace(".png", "")
        base, scale = size_part.split("@")
        px = round(float(base.split("x")[0]) * int(scale.rstrip("x")))
        icon.resize((px, px), Image.LANCZOS).save(os.path.join(out, name))
    icon.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "web/icons/Icon-512.png"))
    icon.resize((192, 192), Image.LANCZOS).save(os.path.join(ROOT, "web/icons/Icon-192.png"))
    icon.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "web/icons/Icon-maskable-512.png"))
    icon.resize((192, 192), Image.LANCZOS).save(os.path.join(ROOT, "web/icons/Icon-maskable-192.png"))
    icon.resize((180, 180), Image.LANCZOS).save(os.path.join(ROOT, "web/icons/apple-touch-icon.png"))
    icon.resize((32, 32), Image.LANCZOS).save(os.path.join(ROOT, "web/favicon.png"))
    icon.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "docs/icon-preview.png"))


if __name__ == "__main__":
    main()
