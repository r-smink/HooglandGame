"""Generates the seamless ground, brick and roof textures of the game.

Run `python -m mapgen.textures` after changing a color or pattern. The output is deterministic.
Base colors are sRGB values from 0 to 1, so they can be tuned in TEXTURES below.
"""

from __future__ import annotations

import zlib
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUTPUT = Path(__file__).resolve().parents[3] / "game" / "world" / "textures"


def _random(name: str) -> np.random.Generator:
    return np.random.default_rng(zlib.crc32(name.encode()))


def noise(rng, low: float, high: float, stretch: float = 1.0) -> np.ndarray:
    """Seamless noise with features between two frequencies (cycles per tile), mean 0, deviation 1."""
    spectrum = np.fft.fft2(rng.standard_normal((SIZE, SIZE)))
    fy, fx = np.meshgrid(np.fft.fftfreq(SIZE, 1 / SIZE), np.fft.fftfreq(SIZE, 1 / SIZE), indexing="ij")
    radius = np.hypot(fx * stretch, fy)
    band = (radius >= low) & (radius <= high)
    result = np.fft.ifft2(spectrum * band / np.maximum(radius, 1.0)).real
    return (result - result.mean()) / result.std()


def grid(meters: float) -> tuple[np.ndarray, np.ndarray]:
    axis = (np.arange(SIZE) + 0.5) / SIZE * meters
    return np.meshgrid(axis, axis)


def smooth(low: float, high: float, value: np.ndarray) -> np.ndarray:
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def paint(base, shade: np.ndarray) -> np.ndarray:
    return np.asarray(base)[None, None, :] * shade[..., None]


def mix(a: np.ndarray, b, weight: np.ndarray) -> np.ndarray:
    return a + (np.asarray(b) - a) * weight[..., None]


def cells(rng, count: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Seamless stones: distance to the nearest and second nearest point, and the stone index."""
    points = (np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2)
              + rng.uniform(0.1, 0.9, (count * count, 2))) / count
    x, y = grid(1.0)
    cx, cy = (x * count).astype(int), (y * count).astype(int)
    best = np.full((SIZE, SIZE), 9.0)
    second = best.copy()
    index = np.zeros((SIZE, SIZE), int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            which = (cy + dy) % count * count + (cx + dx) % count
            delta_x = np.abs(x - points[which, 0])
            delta_y = np.abs(y - points[which, 1])
            distance = np.hypot(np.minimum(delta_x, 1 - delta_x), np.minimum(delta_y, 1 - delta_y)) * count
            closer = distance < best
            second = np.where(closer, best, np.minimum(second, distance))
            index = np.where(closer, which, index)
            best = np.where(closer, distance, best)
    return best, second, index


def asphalt(rng, base) -> np.ndarray:
    grain = noise(rng, 60, 250)
    image = paint(base, 1 + 0.07 * grain + 0.03 * noise(rng, 2, 12))
    return mix(image, np.minimum(np.asarray(base) * 1.6 + 0.05, 1), smooth(1.9, 2.8, noise(rng, 70, 200)) * 0.5)


def herringbone(rng, base) -> np.ndarray:
    # 2 m of 20 x 10 cm stones. The pattern repeats every four stone widths.
    x, y = grid(20.0)
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    step = (ix - iy) % 4
    flat = step < 2
    left = np.where(flat, ix - step, ix)
    top = np.where(flat, iy, iy - (step == 2))
    u, v = x - left, y - top
    edge = np.where(flat, np.minimum.reduce([u, 2 - u, v, 1 - v]), np.minimum.reduce([u, 1 - u, v, 2 - v]))
    tone = rng.normal(0, 1, (20, 20, 2))[top % 20, left % 20]
    return _stones(rng, base, edge, tone)


def running_bond(rng, base, columns: int, rows: int, joint: float = 0.06, joint_color=0.55) -> np.ndarray:
    x, y = grid(1.0)
    row = np.floor(y * rows).astype(int)
    shifted = x * columns + (row % 2) * 0.5
    column = np.floor(shifted).astype(int)
    aspect = rows / columns
    u, v = (shifted - column) * aspect, y * rows - row
    edge = np.minimum.reduce([u, aspect - u, v, 1 - v])
    tone = rng.normal(0, 1, (rows, columns, 2))[row, column % columns]
    return _stones(rng, base, edge, tone, joint, joint_color)


def _stones(rng, base, edge, tone, joint: float = 0.06, joint_color=0.55) -> np.ndarray:
    image = paint(base, 1 + 0.1 * tone[..., 0] + 0.04 * noise(rng, 40, 200))
    image *= 1 + tone[..., 1:2] * np.array([0.03, -0.01, -0.03])
    return mix(image, np.asarray(base) * joint_color, 1 - smooth(joint * 0.4, joint * 1.6, edge))


def slabs(rng, base, count: int, joint: float = 0.012) -> np.ndarray:
    x, y = grid(float(count))
    ix, iy = x.astype(int), y.astype(int)
    u, v = x - ix, y - iy
    edge = np.minimum.reduce([u, 1 - u, v, 1 - v])
    tone = rng.normal(0, 1, (count, count))[iy, ix]
    image = paint(base, 1 + 0.045 * tone + 0.03 * noise(rng, 40, 220) + 0.02 * noise(rng, 2, 10))
    return mix(image, np.asarray(base) * 0.6, 1 - smooth(joint, joint * 3, edge))


def plants(rng, base, light, dark, contrast: float = 1.0) -> np.ndarray:
    """Grass like surface from fine blades and larger clumps."""
    blades = 0.7 * noise(rng, 40, 240, 0.45) + 0.7 * noise(rng, 30, 160)
    clumps = noise(rng, 3, 24)
    image = paint(base, 1 + contrast * (0.1 * blades + 0.05 * clumps))
    image = mix(image, light, smooth(0.6, 2.4, blades) * 0.55 * contrast)
    return mix(image, dark, smooth(0.5, 2.2, -blades + 0.4 * clumps) * 0.5 * contrast)


def litter(rng, base, light, dark) -> np.ndarray:
    """Forest floor or flower bed: earth with leaves."""
    _, second, index = cells(rng, 72)
    tone = rng.random(72 * 72)[index]
    image = paint(base, 1 + 0.12 * noise(rng, 8, 120))
    image = mix(image, light, smooth(0.72, 0.8, tone) * 0.7)
    image = mix(image, dark, smooth(0.25, 0.15, tone) * 0.6)
    return image * (0.82 + 0.18 * smooth(0.5, 0.9, second))[..., None]


def stones(rng, base, count: int) -> np.ndarray:
    best, second, index = cells(rng, count)
    tone = rng.normal(0, 1, count * count)[index]
    shade = (1 + 0.14 * tone) * (0.55 + 0.45 * smooth(0.0, 0.35, second - best))
    return paint(base, shade * (1.08 - 0.22 * best))


def soil(rng, base, strength: float = 0.1) -> np.ndarray:
    return paint(base, 1 + strength * (0.6 * noise(rng, 4, 30) + 0.7 * noise(rng, 40, 230)))


def furrows(rng, base, ridge) -> np.ndarray:
    _, y = grid(4.0)
    wave = 0.5 + 0.5 * np.cos((y + 0.04 * noise(rng, 2, 20)) * 2 * np.pi)
    image = paint(base, (0.75 + 0.35 * wave) * (1 + 0.12 * noise(rng, 20, 220)))
    return mix(image, ridge, smooth(0.72, 0.95, wave + 0.12 * noise(rng, 20, 120)) * 0.75)


def planks(rng, base) -> np.ndarray:
    x, _ = grid(8.0)
    plank = x.astype(int)
    edge = np.minimum(x - plank, 1 - x + plank)
    tone = rng.normal(0, 1, 8)[plank]
    image = paint(base, 1 + 0.08 * tone + 0.06 * noise(rng, 6, 200, 0.08))
    return mix(image, np.asarray(base) * 0.45, 1 - smooth(0.02, 0.05, edge))


def roof_tiles(rng, base) -> np.ndarray:
    # 8 x 8 tiles with the lower edge of each row casting a shadow. The top of the image is uphill.
    x, y = grid(8.0)
    ix, iy = x.astype(int), y.astype(int)
    u, v = x - ix, y - iy
    wave = 0.82 + 0.2 * np.sin((u + 0.1) * 2 * np.pi) * 0.7
    tone = rng.normal(0, 1, (8, 8))[iy, ix]
    shade = (wave + 0.05 * tone + 0.03 * noise(rng, 30, 200)) * (0.9 + 0.15 * v)
    shade *= 1 - 0.5 * (1 - smooth(0.0, 0.14, v)) - 0.25 * (1 - smooth(0.0, 0.06, np.minimum(u, 1 - u)))
    return paint(base, shade)


def macro(rng) -> np.ndarray:
    """Three independent soft noises, used for color variation over large distances."""
    return np.stack([np.clip(0.5 + 0.2 * noise(rng, 1, limit), 0, 1) for limit in (5, 9, 24)], -1)


def ripples(rng) -> np.ndarray:
    """Normal map of small waves."""
    height = noise(rng, 2, 14) + 0.35 * noise(rng, 14, 60)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.2
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.2
    normal = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    return normal / np.linalg.norm(normal, axis=-1, keepdims=True) * 0.5 + 0.5


TEXTURES = {
    "asphalt": lambda r: asphalt(r, (0.29, 0.295, 0.31)),
    "cycle_red": lambda r: asphalt(r, (0.49, 0.24, 0.20)),
    "klinker": lambda r: herringbone(r, (0.52, 0.36, 0.31)),
    "parking": lambda r: running_bond(r, (0.42, 0.40, 0.40), 10, 20),
    "tiles": lambda r: slabs(r, (0.55, 0.54, 0.52), 10),
    "concrete": lambda r: slabs(r, (0.59, 0.58, 0.55), 2, 0.004),
    "curb": lambda r: soil(r, (0.60, 0.59, 0.57), 0.04),
    "gravel": lambda r: stones(r, (0.60, 0.55, 0.47), 60),
    "ballast": lambda r: stones(r, (0.46, 0.42, 0.39), 34),
    "sand": lambda r: soil(r, (0.70, 0.62, 0.47), 0.05),
    "dirt": lambda r: soil(r, (0.36, 0.30, 0.22), 0.14),
    "grass": lambda r: plants(r, (0.32, 0.39, 0.20), (0.46, 0.50, 0.28), (0.19, 0.26, 0.12)),
    "meadow": lambda r: plants(r, (0.37, 0.44, 0.22), (0.54, 0.56, 0.32), (0.23, 0.32, 0.14), 1.1),
    "turf": lambda r: plants(r, (0.30, 0.40, 0.19), (0.39, 0.48, 0.25), (0.20, 0.31, 0.13), 0.6),
    "garden": lambda r: plants(r, (0.36, 0.42, 0.22), (0.54, 0.52, 0.32), (0.25, 0.24, 0.14), 1.2),
    "forest_floor": lambda r: litter(r, (0.31, 0.27, 0.17), (0.48, 0.36, 0.19), (0.20, 0.25, 0.11)),
    "shrub_floor": lambda r: litter(r, (0.27, 0.28, 0.16), (0.30, 0.42, 0.17), (0.19, 0.17, 0.11)),
    "farmland": lambda r: furrows(r, (0.43, 0.34, 0.24), (0.42, 0.50, 0.23)),
    "hedge": lambda r: litter(r, (0.20, 0.29, 0.14), (0.31, 0.40, 0.20), (0.11, 0.18, 0.08)),
    "wood": lambda r: planks(r, (0.47, 0.36, 0.26)),
    "brick_wall": lambda r: running_bond(r, (0.47, 0.30, 0.24), 8, 32, 0.12, 1.25),
    # Grey, the shader multiplies these with the color of the building.
    "brick_detail": lambda r: running_bond(r, (0.74, 0.74, 0.74), 8, 32, 0.12, 1.22),
    "roof_tile_detail": lambda r: roof_tiles(r, (0.95, 0.95, 0.95)),
    "macro_noise": macro,
    "water_normal": ripples,
}


def generate(folder: Path = OUTPUT) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    for name, build in TEXTURES.items():
        pixels = np.clip(build(_random(name)), 0, 1)
        Image.fromarray((pixels * 255 + 0.5).astype(np.uint8)).save(folder / f"{name}.png", optimize=True)


if __name__ == "__main__":
    generate()
