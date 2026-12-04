"""Generate the legacy launcher PNGs from the Mindspace mark geometry.

The adaptive icon (mipmap-anydpi-v26) already carries the Mindspace mark, but
Android still falls back to the raster mipmap-* PNGs on older launchers and
for some OEM icon pickers. The stock scaffold ships Flutter's default logo
there, which contradicts the product the brief describes.

The geometry below mirrors android/app/src/main/res/drawable/mindspace_mark.xml
and ic_launcher_foreground.xml: a solid centre disc surrounded by four open
arcs, each a 101-degree sweep with a gap between.

Run:  python tool/generate_launcher_icons.py
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

RES_DIR = Path(__file__).resolve().parent.parent / "android/app/src/main/res"

# The mark's colours, matching the palette in lib/design_system.
BACKGROUND = (27, 36, 48, 255)  # #1B2430 - ic_launcher_background
MARK = (143, 180, 227, 255)  # #8FB4E3 - splash_mark / ic_launcher_foreground

# The densities Android expects for a launcher icon, and their pixel sizes.
DENSITIES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}

# Geometry, in the 108x108 viewport of the vector drawables.
#
# The launcher icon carries the mark inside a margin, because the launcher
# may crop or mask the icon — the adaptive icon's foreground is scaled to
# 72/108 of its viewport, so a mark that filled the viewport would be
# clipped by the mask. The mark here sits at 60% of the viewport.
VIEWPORT = 108.0
CENTER = 54.0
CENTER_RADIUS = 11.4
ARC_RADIUS = 45.0
STROKE_WIDTH = 9.2
ICON_MARK_SCALE = 0.62

# Each arc sweeps 0.62 rad, and the arcs are spaced 0.76 rad apart, so a
# 0.14 rad gap opens between one arc's end and the next arc's start. The
# whole ring is rotated 0.35 rad before three o'clock. This is the angular
# layout of the Flutter `MindspaceMark`, so the launcher icon and the app's
# own mark read as one identity.
ARC_SWEEP = 0.62
ARC_SPACING = 0.76
ARC_START_OFFSET = -0.35


def _stroke_mask(size: int, scale: float, arcs: list[tuple[float, float]]) -> Image.Image:
    """A mask of the stroked arcs, drawn as a distance field.

    Each arc is a circular arc with round caps. Rather than composing a
    band polygon and cap discs — which leaves notches where they meet — the
    mask marks every pixel whose distance to the arc's centreline is within
    half the stroke width. That gives true round caps and clean edges.
    """
    centre = CENTER * scale
    radius = ARC_RADIUS * scale * ICON_MARK_SCALE
    half_stroke = STROKE_WIDTH * scale * ICON_MARK_SCALE / 2.0

    mask = Image.new("L", (size, size), 0)
    pixels = mask.load()
    reach = half_stroke + 1.0

    for y in range(size):
        dy = y - centre
        for x in range(size):
            dx = x - centre
            distance = math.hypot(dx, dy)
            if abs(distance - radius) > reach:
                continue
            # The angle of this pixel around the centre.
            angle = math.atan2(dy, dx)
            for start_angle, sweep in arcs:
                # The angle relative to the arc's start, wrapped to [0, 2pi).
                offset = (angle - start_angle) % (2.0 * math.pi)
                if offset <= sweep:
                    # On the centreline: the distance to the curve is the
                    # radial difference.
                    pixels[x, y] = 255
                    break
                # Past the end of the arc: the nearest point on the curve is
                # the endpoint, so the distance is measured from there.
                endpoint = start_angle + sweep
                end_x = centre + radius * math.cos(endpoint)
                end_y = centre + radius * math.sin(endpoint)
                cap_distance = math.hypot(x - end_x, y - end_y)
                if cap_distance <= half_stroke:
                    pixels[x, y] = 255
                    break
                # Before the start of the arc: likewise from the start point.
                start_x = centre + radius * math.cos(start_angle)
                start_y = centre + radius * math.sin(start_angle)
                cap_distance = math.hypot(x - start_x, y - start_y)
                if cap_distance <= half_stroke:
                    pixels[x, y] = 255
                    break
    return mask


def draw_mark(size: int, round_icon: bool) -> Image.Image:
    """Draw the Mindspace launcher icon at `size` pixels square."""
    scale = size / VIEWPORT
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    # The background: a rounded square for the square icon, a circle for the
    # round variant.
    background = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    background_draw = ImageDraw.Draw(background)
    if round_icon:
        background_draw.ellipse((0, 0, size - 1, size - 1), fill=BACKGROUND)
    else:
        radius = int(round(size * 0.22))
        background_draw.rounded_rectangle(
            (0, 0, size - 1, size - 1), radius=radius, fill=BACKGROUND
        )
    image.alpha_composite(background)

    draw = ImageDraw.Draw(image)

    # The solid centre.
    centre_radius = CENTER_RADIUS * scale * ICON_MARK_SCALE
    draw.ellipse(
        (
            CENTER * scale - centre_radius,
            CENTER * scale - centre_radius,
            CENTER * scale + centre_radius,
            CENTER * scale + centre_radius,
        ),
        fill=MARK,
    )

    # The four open arcs, drawn as a stroked mask with round caps.
    arcs = [
        (index * ARC_SPACING + ARC_START_OFFSET, ARC_SWEEP) for index in range(4)
    ]
    mask = _stroke_mask(size, scale, arcs)
    stroke_layer = Image.new("RGBA", (size, size), MARK)
    stroke_layer.putalpha(mask)
    image.alpha_composite(stroke_layer)

    return image


def main() -> None:
    for density, size in DENSITIES.items():
        directory = RES_DIR / f"mipmap-{density}"
        directory.mkdir(parents=True, exist_ok=True)
        for name, round_icon in (
            ("ic_launcher.png", False),
            ("ic_launcher_round.png", True),
        ):
            icon = draw_mark(size, round_icon)
            path = directory / name
            icon.save(path)
            print(f"wrote {path.relative_to(RES_DIR.parent.parent.parent)} ({size}x{size})")


if __name__ == "__main__":
    main()
