"""Draws the app logo and writes every platform's icons. Run: python3 tool/make_icons.py"""
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
N = 2048
NAVY = (11, 27, 46, 255)
WHITE = (255, 255, 255, 255)
SHADE = (205, 219, 234, 255)
RED = (255, 79, 94, 255)
ORANGE = (255, 122, 47, 255)


def layer():
    return Image.new("RGBA", (N, N), (0, 0, 0, 0))


def background():
    top, bottom = (222, 250, 84), (126, 205, 30)
    ramp = Image.linear_gradient("L").resize((N, N)).rotate(35, expand=True)
    side = int(N * 0.72)
    c = ramp.width // 2
    ramp = ramp.crop((c - side // 2, c - side // 2, c + side // 2, c + side // 2)).resize((N, N))
    return Image.composite(Image.new("RGB", (N, N), bottom), Image.new("RGB", (N, N), top), ramp).convert("RGBA")


def racket():
    """Racket head, lower left, handle running off the corner."""
    img = layer()
    d = ImageDraw.Draw(img)
    cx, cy, rx, ry = N * 0.5, N * 0.42, N * 0.27, N * 0.34
    box = (cx - rx, cy - ry, cx + rx, cy + ry)
    strings = layer()
    sd = ImageDraw.Draw(strings)
    for i in range(-6, 7):
        sd.line((cx + i * N * 0.045, 0, cx + i * N * 0.045, N), fill=(11, 27, 46, 120), width=int(N * 0.008))
        sd.line((0, cy + i * N * 0.05, N, cy + i * N * 0.05), fill=(11, 27, 46, 120), width=int(N * 0.008))
    hole = Image.new("L", (N, N), 0)
    ImageDraw.Draw(hole).ellipse(box, fill=255)
    img.paste(strings, (0, 0), ImageChops.multiply(hole, strings.getchannel("A")))
    d.ellipse(box, outline=NAVY, width=int(N * 0.05))
    d.rounded_rectangle((cx - N * 0.028, cy + ry - N * 0.02, cx + N * 0.028, N * 1.1), N * 0.02, fill=NAVY)
    return img.rotate(-42, center=(cx, cy), resample=Image.BICUBIC, translate=(-N * 0.1, N * 0.14))


def shuttle():
    """Drawn upright with the cork down, then tilted so it flies up and right."""
    img = layer()
    d = ImageDraw.Draw(img)
    cx, base = N * 0.5, N * 0.66
    length = N * 0.4
    for i in (-2, 2, -1, 1, 0):
        a = math.radians(i * 11.5)
        def at(along, across):
            x = math.sin(a) * along + math.cos(a) * across
            y = -math.cos(a) * along + math.sin(a) * across
            return (cx + i * N * 0.022 + x, base + y)
        w = N * 0.054
        blade = [at(0, -N * 0.02), at(length * 0.45, -w * 0.85), at(length * 0.88, -w)]
        blade += [at(length * 0.88 + math.sin(math.radians(t)) * w * 0.95, -math.cos(math.radians(t)) * w) for t in range(0, 181, 10)]
        blade += [at(length * 0.45, w * 0.85), at(0, N * 0.02)]
        d.polygon(blade, fill=WHITE if i % 2 == 0 else SHADE)
        d.line([at(0, 0), at(length * 0.86, 0)], fill=(140, 163, 188, 255), width=int(N * 0.008))
    for along, half in ((0.24, 0.115), (0.42, 0.155)):
        y = base - length * along
        d.arc((cx - N * half, y - N * 0.035, cx + N * half, y + N * 0.045), 8, 172, fill=ORANGE, width=int(N * 0.02))
    r = N * 0.098
    d.pieslice((cx - r, base - r + N * 0.03, cx + r, base + r + N * 0.03), 0, 180, fill=RED)
    d.rectangle((cx - r, base - N * 0.03, cx + r, base + N * 0.032), fill=WHITE)
    d.rectangle((cx - r, base + N * 0.004, cx + r, base + N * 0.032), fill=RED)
    d.arc((cx - r * 0.7, base - r * 0.4, cx + r * 0.7, base + r * 0.95), 100, 160, fill=(255, 190, 196, 255), width=int(N * 0.014))
    return img.rotate(138, center=(N * 0.5, N * 0.5), resample=Image.BICUBIC, translate=(N * 0.07, -N * 0.07))


def outlined(img, width):
    alpha = img.getchannel("A").filter(ImageFilter.GaussianBlur(width)).point(lambda a: min(255, max(0, (a - 20) * 40)))
    out = Image.new("RGBA", (N, N), NAVY)
    out.putalpha(alpha)
    out.alpha_composite(img)
    return out


def artwork():
    art = racket()
    art.alpha_composite(outlined(shuttle(), N * 0.017))
    return art


def fit(img, scale):
    """Shrinks artwork around the centre, for launchers that crop the edges."""
    size = int(N * scale)
    out = layer()
    out.alpha_composite(img.resize((size, size), Image.LANCZOS), ((N - size) // 2,) * 2)
    return out


def rounded(img, inset, radius):
    size = int(N * (1 - 2 * inset))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), size * radius, fill=255)
    out = layer()
    out.paste(img.resize((size, size), Image.LANCZOS), (int(N * inset),) * 2, mask)
    return out


def save(img, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path)


back, art = background(), artwork()
square = back.copy()
square.alpha_composite(art)
opaque = square.convert("RGB")
save(opaque, ROOT / "assets/logo.png", 1024)

res = ROOT / "android/app/src/main/res"
adaptive = fit(art, 0.72)
for name, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
    folder = res / f"mipmap-{name}"
    save(rounded(square, 0.03, 0.22), folder / "ic_launcher.png", int(48 * scale))
    save(adaptive, folder / "ic_launcher_foreground.png", int(108 * scale))
    save(back, folder / "ic_launcher_background.png", int(108 * scale))
    save(fit(shuttle(), 0.72), folder / "ic_launcher_monochrome.png", int(108 * scale))
xml = res / "mipmap-anydpi-v26/ic_launcher.xml"
xml.parent.mkdir(exist_ok=True)
xml.write_text("""<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
""")

for platform, image in (("ios", opaque), ("macos", rounded(square, 0.09, 0.225))):
    folder = ROOT / platform / "Runner/Assets.xcassets/AppIcon.appiconset"
    for entry in json.loads((folder / "Contents.json").read_text())["images"]:
        if "filename" in entry:
            points = float(entry["size"].split("x")[0])
            save(image, folder / entry["filename"], round(points * int(entry["scale"][0])))

web = ROOT / "web"
save(rounded(square, 0, 0.2), web / "favicon.png", 32)
for size in (192, 512):
    save(rounded(square, 0, 0.2), web / f"icons/Icon-{size}.png", size)
    maskable = back.copy()
    maskable.alpha_composite(fit(art, 0.82))
    save(maskable, web / f"icons/Icon-maskable-{size}.png", size)
rounded(square, 0.02, 0.2).resize((256, 256), Image.LANCZOS).save(
    ROOT / "windows/runner/resources/app_icon.ico", sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])
