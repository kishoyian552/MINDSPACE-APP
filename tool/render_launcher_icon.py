"""Render the Mindspace launcher icon to PNG for the legacy densities.

The geometry matches the adaptive-icon vector and the Flutter `MindspaceMark`:
four open arcs around a solid centre, in the brand accent on a deep blue
ground.

Run from the project root:  python tool/render_launcher_icon.py
"""

from __future__ import annotations

import math
import pathlib

from PIL import Image, ImageDraw

BACKGROUND = (27, 36, 48, 255)
MARK = (143, 180, 227, 255)

# The legacy launcher icon is a square with slightly rounded corners.
CORNER_RADIUS_RATIO = 0.18

DENSITIES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

# The mark occupies the inner 62% of the canvas, matching the adaptive
# icon's safe zone.
MARK_SCALE = 0.62
STROKE_RATIO = 0.085
CORE_RATIO = 0.30
ARC_SPAN_DEGREES = 101.0
GAP_DEGREES = 25.2


def _draw_mark(draw: ImageDraw.ImageDraw, cx: float, cy: float, radius: float,
               stroke: float) -> None:
    """Draw the ring of four open arcs and the solid centre."""
    # The arcs are drawn as segments of the circle using arc() with a bounding
    # box, then the round caps are added as small circles at each end.
    for index in range(4):
        start = -90 + index * (ARC_SPAN_DEGREES + GAP_DEGREES) - 180
        end = start + ARC_SPAN_DEGREES
        box = (cx - radius, cy - radius, cx + radius, cy + radius)
        draw.arc(box, start, end, fill=MARK, width=int(round(stroke)))

        for angle in (start, end):
            rad = math.radians(angle)
            ex = cx + radius * math.cos(rad)
            ey = cy + radius * math.sin(rad)
            r = stroke / 2
            draw.ellipse((ex - r, ey - r, ex + r, ey + r), fill=MARK)

    core = radius * CORE_RATIO
    draw.ellipse((cx - core, cy - core, cx + core, cy + core), fill=MARK)


def render(size: int) -> Image.Image:
    """Render one launcher icon at the given pixel size."""
    scale = 8  # supersample, then downscale for smooth edges
    big = size * scale

    image = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    radius = int(big * CORNER_RADIUS_RATIO)
    draw.rounded_rectangle((0, 0, big - 1, big - 1), radius=radius, fill=BACKGROUND)

    mark_radius = (big * MARK_SCALE) / 2
    stroke = mark_radius * 2 * STROKE_RATIO
    _draw_mark(draw, big / 2, big / 2, mark_radius, stroke)

    return image.resize((size, size), Image.LANCZOS)


def main() -> None:
    res = pathlib.Path("android/app/src/main/res")
    for folder, size in DENSITIES.items():
        target = res / folder / "ic_launcher.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        render(size).save(target)
        print(f"wrote {target} ({size}x{size})")

        round_target = res / folder / "ic_launcher_round.png"
        render(size).save(round_target)
        print(f"wrote {round_target} ({size}x{size})")


if __name__ == "__main__":
    main()
