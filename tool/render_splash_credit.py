"""Render the creator credit as the Android 12+ splash branding image.

From API 31 the system reserves a band at the bottom of the splash screen for
`windowSplashScreenBrandingImage`. The image is scaled to fit that band and
its bottom third is masked on some launchers, so the credit is rendered
centred with generous vertical padding.

The exact wording "Designed & Built by Prize" is fixed (C8).

Run from the project root:  python tool/render_splash_credit.py
"""

from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw, ImageFont

CREDIT = "Designed & Built by Prize"

LIGHT_COLOR = (110, 104, 98, 255)
DARK_COLOR = (156, 150, 143, 255)

# The system scales the branding image to fit a band, so it is rendered wide
# and short with the text centred.
WIDTH = 1080
HEIGHT = 240


def _font(size: int) -> ImageFont.FreeTypeFont:
    """Find a light italic sans font on the machine."""
    candidates = [
        pathlib.Path("C:/Windows/Fonts/segoeuil.ttf"),
        pathlib.Path("C:/Windows/Fonts/segoeui.ttf"),
        pathlib.Path("C:/Windows/Fonts/arial.ttf"),
        pathlib.Path("C:/Windows/Fonts/calibri.ttf"),
    ]
    for path in candidates:
        if path.exists():
            return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def render(color: tuple[int, int, int, int]) -> Image.Image:
    """Render the credit at the given colour."""
    image = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    font = _font(34)
    # Measure and centre the text.
    left, top, right, bottom = draw.textbbox((0, 0), CREDIT, font=font)
    text_width = right - left
    text_height = bottom - top

    x = (WIDTH - text_width) / 2 - left
    y = (HEIGHT - text_height) / 2 - top

    draw.text((x, y), CREDIT, font=font, fill=color)
    return image


def main() -> None:
    res = pathlib.Path("android/app/src/main/res")

    light = res / "drawable" / "splash_credit.png"
    light.parent.mkdir(parents=True, exist_ok=True)
    render(LIGHT_COLOR).save(light)
    print(f"wrote {light}")

    dark = res / "drawable-night-v24" / "splash_credit.png"
    dark.parent.mkdir(parents=True, exist_ok=True)
    render(DARK_COLOR).save(dark)
    print(f"wrote {dark}")


if __name__ == "__main__":
    main()
