"""Генерує іконки застосунку з одного логотипа (PNG/WebP з прозорим фоном).

Використання:  python tools/make_icons.py <logo.webp|png>

Створює:
  assets/icon/logo.png, splash.png             — логотип 1024 px і для екрана завантаження
  windows/runner/resources/app_icon.ico        — іконка Windows (16–256 px)
  android/app/src/main/res/mipmap-*/           — іконки лаунчера (звичайна й adaptive)
  android/app/src/main/res/drawable-*/ic_stat_kpi.png — біла іконка для рядка стану
  android/app/src/main/res/drawable-nodpi/     — логотип системного екрана запуску
  docs/img/logo.png, favicon.png               — сайт
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops

root = Path(__file__).resolve().parent.parent
src = Image.open(sys.argv[1]).convert("RGBA")

# Обрізаємо порожні поля навколо малюнка і робимо квадрат.
bbox = src.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
logo = src.crop(bbox)
side = max(logo.size)
square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
square.paste(logo, ((side - logo.width) // 2, (side - logo.height) // 2), logo)


def fit(img: Image.Image, size: int, content: float = 1.0, bg=None) -> Image.Image:
    """Вписує логотип у квадрат size×size; content — частка сторони, яку займає малюнок."""
    canvas = Image.new("RGBA", (size, size), bg or (0, 0, 0, 0))
    inner = max(1, round(size * content))
    scaled = img.resize((inner, inner), Image.LANCZOS)
    canvas.paste(scaled, ((size - inner) // 2, (size - inner) // 2), scaled)
    return canvas


# --- Загальний файл логотипа ---
(root / "assets/icon").mkdir(parents=True, exist_ok=True)
fit(square, 1024, 0.96).save(root / "assets/icon/logo.png")

def stencil(img: Image.Image) -> Image.Image:
    """Білі аркуш і шапка з прорізаними темними лініями: суцільний силует виглядав би плямою."""
    light = img.convert("L").point(lambda v: max(0, min(255, (v - 90) * 3)))
    white = Image.new("RGBA", img.size, (255, 255, 255, 0))
    white.putalpha(ImageChops.multiply(light, img.getchannel("A")))
    return white


# --- Windows ---
ico_sizes = [16, 24, 32, 48, 64, 128, 256]
base = fit(square, 256, 0.96)
base.save(root / "windows/runner/resources/app_icon.ico", sizes=[(s, s) for s in ico_sizes])

# --- Android ---
res = root / "android/app/src/main/res"
legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
adaptive = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
status = {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}

for d, px in legacy.items():
    # Звичайна іконка: логотип на білому тлі (для Android до 8.0)
    fit(square, px, 0.88, bg=(255, 255, 255, 255)).convert("RGBA").save(res / f"mipmap-{d}/ic_launcher.png")

for d, px in adaptive.items():
    # Adaptive-іконка: видима зона — центральні 72/108, малюнок усередині неї
    out = res / f"mipmap-{d}"
    fit(square, px, 0.5).save(out / "ic_launcher_foreground.png")
    fit(stencil(square), px, 0.5).save(out / "ic_launcher_monochrome.png")

(res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
(res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
    "</adaptive-icon>\n",
    encoding="utf-8",
)
(res / "values/ic_launcher_background.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
    '    <color name="ic_launcher_background">#FFFFFF</color>\n</resources>\n',
    encoding="utf-8",
)

# Іконка сповіщення в рядку стану: Android показує лише форму (альфа-канал), тож беремо трафарет малюнка.
for d, px in status.items():
    out = res / f"drawable-{d}"
    out.mkdir(exist_ok=True)
    fit(stencil(square), px, 0.96).save(out / "ic_stat_kpi.png")

# --- Екран завантаження: усередині Flutter і системний ---
nodpi = res / "drawable-nodpi"
fit(square, 360, 0.96).save(root / "assets/icon/splash.png")
fit(square, 420, 0.96).save(nodpi / "splash_logo.png")
# Android 12+ обрізає іконку колом у 2/3 сторони, тож малюнок має в нього вміститися.
fit(square, 768, 0.48).save(nodpi / "splash_icon_12.png")

# --- Сайт ---
fit(square, 512, 0.96).save(root / "docs/img/logo.png", optimize=True)
fit(square, 64, 1.0).save(root / "docs/img/favicon.png")

print("готово")
