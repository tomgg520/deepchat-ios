#!/usr/bin/env python3
"""Generate the DeepChat app icon set (opaque 1024 master plus iPhone sizes)."""

from pathlib import Path
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parent.parent
ICON_DIR = ROOT / "DeepChat" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"

# Render at 2x and downsample so curves and small sizes stay crisp.
FINAL = 1024
SCALE = 2
S = FINAL * SCALE


def background(size: int) -> Image.Image:
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    t = (xx + yy) / (2.0 * (size - 1))

    top = np.array([91, 119, 255], dtype=np.float32)
    bottom = np.array([56, 80, 232], dtype=np.float32)
    grid = top[None, None, :] * (1.0 - t[:, :, None]) + bottom[None, None, :] * t[:, :, None]

    # Soft highlight in the upper-left corner.
    cx, cy = size * 0.26, size * 0.20
    radius = size * 0.72
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / radius
    glow = np.clip(1.0 - dist, 0.0, 1.0) ** 2.2
    grid += glow[:, :, None] * np.array([70, 82, 155], dtype=np.float32)

    # Gentle light pool behind the bubble.
    cx2, cy2 = size * 0.60, size * 0.50
    dist2 = np.sqrt((xx - cx2) ** 2 + (yy - cy2) ** 2) / (size * 0.62)
    glow2 = np.clip(1.0 - dist2, 0.0, 1.0) ** 3.0
    grid += glow2[:, :, None] * np.array([20, 28, 80], dtype=np.float32)

    grid = np.clip(grid, 0, 255).astype(np.uint8)
    return Image.fromarray(grid, mode="RGB").convert("RGBA")


def draw_master() -> Image.Image:
    image = background(S)
    draw = ImageDraw.Draw(image)

    def p(value: float) -> int:
        return int(round(value * SCALE))

    # Bubble shadow, softly blurred.
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.rounded_rectangle(
        [p(190), p(228), p(850), p(700)],
        radius=p(170),
        fill=(24, 34, 100, 120),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(p(36)))
    image = Image.alpha_composite(image, shadow)
    draw = ImageDraw.Draw(image)

    bubble_fill = (255, 255, 255, 255)

    # Speech bubble body.
    draw.rounded_rectangle(
        [p(176), p(206), p(848), p(680)],
        radius=p(172),
        fill=bubble_fill,
    )

    # Tail: a white wedge hanging from the lower-left side.
    draw.polygon(
        [(p(322), p(612)), (p(300), p(772)), (p(468), p(668))],
        fill=bubble_fill,
    )
    # Cover the joint so the tail blends into the body.
    draw.polygon(
        [(p(322), p(560)), (p(322), p(700)), (p(420), p(650))],
        fill=bubble_fill,
    )

    # Three typing dots.
    dot_color = (67, 95, 255, 255)
    for x in (404, 512, 620):
        draw.ellipse(
            [p(x - 37), p(408), p(x + 37), p(482)],
            fill=dot_color,
        )

    # A soft four-point sparkle adds depth without competing with the bubble.
    center_x, center_y = 838, 188
    sparkle = []
    for index in range(8):
        angle = -math.pi / 2 + index * math.pi / 4
        radius = 40 if index % 2 == 0 else 12
        sparkle.append(
            (p(center_x + radius * math.cos(angle)), p(center_y + radius * math.sin(angle)))
        )
    draw.polygon(sparkle, fill=(210, 221, 255, 255))

    return image.resize((FINAL, FINAL), Image.Resampling.LANCZOS).convert("RGB")


def main() -> None:
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    master = draw_master()

    slots = [
        ("20x20", "2x", 40, "AppIcon-20x20@2x.png"),
        ("20x20", "3x", 60, "AppIcon-20x20@3x.png"),
        ("29x29", "2x", 58, "AppIcon-29x29@2x.png"),
        ("29x29", "3x", 87, "AppIcon-29x29@3x.png"),
        ("40x40", "2x", 80, "AppIcon-40x40@2x.png"),
        ("40x40", "3x", 120, "AppIcon-40x40@3x.png"),
        ("60x60", "2x", 120, "AppIcon-60x60@2x.png"),
        ("60x60", "3x", 180, "AppIcon-60x60@3x.png"),
        ("1024x1024", "1x", 1024, "AppIcon-1024x1024@1x.png"),
    ]

    for _, _, pixels, filename in slots:
        if pixels == FINAL:
            icon = master.copy()
        else:
            icon = master.resize((pixels, pixels), Image.Resampling.LANCZOS)
        icon.save(ICON_DIR / filename, "PNG", optimize=True)

    print(f"Wrote {len(slots)} icons to {ICON_DIR}")


if __name__ == "__main__":
    main()
