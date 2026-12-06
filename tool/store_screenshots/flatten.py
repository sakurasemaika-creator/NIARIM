"""Copy store screenshots as 24-bit PNG (no alpha), the format Google Play takes.

Usage: python3 tool/store_screenshots/flatten.py [build/store-screenshots] [store/aso/assets/screenshots]
"""

import sys
from pathlib import Path

from PIL import Image

STORE_LOCALES = {
    "ja": "ja-JP",
    "en": "en-US",
    "es": "es-ES",
    "fr": "fr-FR",
    "ko": "ko-KR",
    "zh": "zh-CN",
    "zh_Hant": "zh-TW",
}


def main() -> None:
    source = Path(sys.argv[1] if len(sys.argv) > 1 else "build/store-screenshots")
    target = Path(sys.argv[2] if len(sys.argv) > 2 else "store/aso/assets/screenshots")
    for lang, locale in STORE_LOCALES.items():
        shots = sorted((source / lang).glob("*.png"))
        if not shots:
            print(f"skip {lang}: no captures")
            continue
        out = target / locale
        out.mkdir(parents=True, exist_ok=True)
        for shot in shots:
            image = Image.open(shot)
            if image.size != (1080, 1920):
                raise SystemExit(f"{shot}: {image.size}, expected 1080x1920")
            flat = Image.new("RGB", image.size, (255, 255, 255))
            flat.paste(image.convert("RGBA"), mask=image.convert("RGBA").split()[3])
            flat.save(out / shot.name, optimize=True)
        print(f"{locale}: {len(shots)} screenshots")


if __name__ == "__main__":
    main()
